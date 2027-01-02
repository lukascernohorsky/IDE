/* SPDX-License-Identifier: Apache-2.0 */
/* openpty and related terminal declarations are extensions. */
#define _DEFAULT_SOURCE 1
#define _DARWIN_C_SOURCE 1
#define _NETBSD_SOURCE 1
#include "process.h"
#include "process_launch_wait.h"
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/resource.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <termios.h>
#include <unistd.h>
#include <pthread.h>
#if defined(__APPLE__) && defined(__clang__)
#include <AvailabilityMacros.h>
#include <spawn.h>
#if defined(POSIX_SPAWN_SETSID) && defined(POSIX_SPAWN_CLOEXEC_DEFAULT) && \
    defined(__MAC_OS_X_VERSION_MAX_ALLOWED) && __MAC_OS_X_VERSION_MAX_ALLOWED >= 101500
#define IDE_DARWIN_PIPE_SPAWN 1
#endif
#endif
#if defined(IDE_PTY_H)
#include <pty.h>
#elif defined(IDE_LIBUTIL_H)
#include <libutil.h>
#else
#include <util.h>
#endif

extern char **environ;

struct ide_process {
    pid_t pid;
    int input, output, terminal;
    ide_process_result status;
};

static void close_fd(int *fd)
{
    if (*fd >= 0) { close(*fd); *fd = -1; }
}

static int cloexec(int fd)
{
    return fcntl(fd, F_SETFD, FD_CLOEXEC);
}

static int nonblocking(int fd)
{
    int flags = fcntl(fd, F_GETFL);
    return flags < 0 ? -1 : fcntl(fd, F_SETFL, flags | O_NONBLOCK);
}

/* Avoid colliding with stdin/stdout/stderr even if the IDE inherited closed
 * standard descriptors. All descriptors outside the child stdio are closed. */
static int above_stdio(int *fd)
{
    if (*fd > 3) return cloexec(*fd);
    int n = fcntl(*fd, F_DUPFD, 4);
    if (n < 0) return -1;
    close(*fd);
    *fd = n;
    return cloexec(n);
}

static int make_pipe(int fds[2])
{
    if (pipe(fds) < 0) return -1;
    if (above_stdio(&fds[0]) < 0 || above_stdio(&fds[1]) < 0) return -1;
    return 0;
}

static void child_fail(int fd)
{
    int error = errno;
    /* The status pipe is empty, the write fits PIPE_BUF. */
    ssize_t n;
    do { n = write(fd, &error, sizeof(error)); } while (n < 0 && errno == EINTR);
    if (n != (ssize_t)sizeof(error)) _exit(126);
    _exit(127);
}

static void close_child_fds(long limit)
{
#if defined(IDE_HAVE_CLOSEFROM)
    (void)limit;
    closefrom(4);
#else
    for (long i = 4; i < limit; ++i) close((int)i);
#endif
}

#ifdef IDE_DARWIN_PIPE_SPAWN
static int darwin_pipe_spawn_available(void)
{
    if (__builtin_available(macOS 10.15, *)) return 1;
    return 0;
}

static int darwin_spawn_chdir(posix_spawn_file_actions_t *actions, const char *cwd)
{
#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 260000
    if (__builtin_available(macOS 26.0, *))
        return posix_spawn_file_actions_addchdir(actions, cwd);
#endif
    if (__builtin_available(macOS 10.15, *)) {
        /* Catalina through Sequoia use the extension spelling; macOS 26
         * headers deprecate it, but the older runtime still requires it. */
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        return posix_spawn_file_actions_addchdir_np(actions, cwd);
#pragma clang diagnostic pop
    }
    return ENOTSUP;
}

/* Ordinary macOS commands need neither a user-space fork child nor PTY
 * ioctl. Keep setsid, the exact cwd/argv and signal contract, and use
 * Darwin's close-on-exec-by-default flag to admit only stdio. This avoids
 * the fork/exec handshake in a process with Tcl/Tk or libcurl threads. */
static int darwin_pipe_spawn(pid_t *pid, const char *const *argv,
                            const char *cwd, int input, int output)
{
    posix_spawn_file_actions_t actions;
    posix_spawnattr_t attrs;
    int rc = posix_spawn_file_actions_init(&actions);
    if (rc) return rc;
    rc = posix_spawnattr_init(&attrs);
    if (rc) { posix_spawn_file_actions_destroy(&actions); return rc; }
    sigset_t empty, defaults;
    if (sigemptyset(&empty) < 0 || sigemptyset(&defaults) < 0 ||
        sigaddset(&defaults, SIGPIPE) < 0 || sigaddset(&defaults, SIGINT) < 0 ||
        sigaddset(&defaults, SIGQUIT) < 0 || sigaddset(&defaults, SIGTERM) < 0 ||
        sigaddset(&defaults, SIGHUP) < 0) {
        rc = errno;
    }
    if (!rc) rc = posix_spawnattr_setsigmask(&attrs, &empty);
    if (!rc) rc = posix_spawnattr_setsigdefault(&attrs, &defaults);
    if (!rc) rc = posix_spawnattr_setflags(&attrs, POSIX_SPAWN_SETSID |
        POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK);
    if (!rc) rc = darwin_spawn_chdir(&actions, cwd);
    if (!rc) rc = posix_spawn_file_actions_adddup2(&actions, input, 0);
    if (!rc) rc = posix_spawn_file_actions_adddup2(&actions, output, 1);
    if (!rc) rc = posix_spawn_file_actions_adddup2(&actions, output, 2);
    if (!rc) rc = posix_spawn_file_actions_addclose(&actions, input);
    if (!rc) rc = posix_spawn_file_actions_addclose(&actions, output);
    if (!rc) {
        pid_t child;
        rc = posix_spawn(&child, argv[0], &actions, &attrs,
                         (char *const *)argv, environ);
        if (!rc) *pid = child;
    }
    posix_spawnattr_destroy(&attrs);
    posix_spawn_file_actions_destroy(&actions);
    return rc;
}
#endif

int ide_process_start(ide_process **out, const char *const *argv, const char *cwd,
                      ide_process_mode mode, int columns, int rows)
{
    int in[2] = {-1,-1}, output[2] = {-1,-1}, ready[2] = {-1,-1};
    int master = -1, slave = -1, spawned = 0, saved_error;
    pid_t pid = -1;
    char **child_env = NULL;
    *out = NULL;
    if (!argv || !argv[0] || argv[0][0] != '/' || !cwd || cwd[0] != '/' ||
        mode < IDE_PROCESS_BATCH || mode > IDE_PROCESS_TERMINAL ||
        columns < 1 || columns > 500 || rows < 1 || rows > 200) return -1;
    ide_process *p = calloc(1,sizeof(*p));
    if (!p) return -1;
    p->input = p->output = -1;
    p->terminal = mode == IDE_PROCESS_TERMINAL;
    long limit = sysconf(_SC_OPEN_MAX);
    if (limit < 4) limit = 1024;
    if (limit > INT_MAX) limit = INT_MAX;
    if (p->terminal) {
        struct winsize size = {0};
        size.ws_col = (unsigned short)columns;
        size.ws_row = (unsigned short)rows;
        if (openpty(&master,&slave,NULL,NULL,&size) < 0 ||
            above_stdio(&master) < 0 || above_stdio(&slave) < 0 ||
            nonblocking(master) < 0) goto fail;
    } else {
        if (make_pipe(in) < 0 || make_pipe(output) < 0 ||
            nonblocking(in[1]) < 0 || nonblocking(output[0]) < 0) goto fail;
    }
    if (p->terminal) {
        size_t count = 0, used = 0;
        while (environ[count]) ++count;
        child_env = calloc(count+2,sizeof(*child_env));
        if (!child_env) goto fail;
        for (size_t i=0;i<count;++i)
            if (strncmp(environ[i],"TERM=",5) != 0 && strncmp(environ[i],"COLORTERM=",10) != 0)
                child_env[used++]=environ[i];
        child_env[used++]="TERM=vt100";
        child_env[used]=NULL;
    }
#ifdef IDE_DARWIN_PIPE_SPAWN
    if (!p->terminal && darwin_pipe_spawn_available()) {
        int rc = darwin_pipe_spawn(&pid, argv, cwd, in[0], output[1]);
        if (rc) { errno = rc; goto fail; }
        spawned = 1;
    }
#endif
    if (!spawned) {
        if (make_pipe(ready) < 0 || nonblocking(ready[0]) < 0) goto fail;
        /* Fork child only executes async-signal-safe operations before exec.
         * Pre-opened PTY and pipes avoid allocation in the multi-threaded IDE. */
        pid = fork();
        if (pid < 0) goto fail;
        if (pid == 0) {
            close(ready[0]);
            if (dup2(ready[1],3) < 0) child_fail(ready[1]);
            if (cloexec(3) < 0 || setsid() < 0 || chdir(cwd) < 0) child_fail(3);
            if (p->terminal) {
                if (ioctl(slave,TIOCSCTTY,0) < 0 ||
                    dup2(slave,0) < 0 || dup2(slave,1) < 0 || dup2(slave,2) < 0)
                    child_fail(3);
            } else if (dup2(in[0],0) < 0 || dup2(output[1],1) < 0 ||
                       dup2(output[1],2) < 0) child_fail(3);
            close_child_fds(limit);
            /* A host library may change signal masks/dispositions; child commands
             * need ordinary terminal and pipe semantics. */
            sigset_t empty;
            struct sigaction sa;
            memset(&sa,0,sizeof(sa));
            sa.sa_handler = SIG_DFL;
            sigemptyset(&sa.sa_mask);
            sigemptyset(&empty);
            (void)sigprocmask(SIG_SETMASK,&empty,NULL);
            (void)sigaction(SIGPIPE,&sa,NULL);
            (void)sigaction(SIGINT,&sa,NULL);
            (void)sigaction(SIGQUIT,&sa,NULL);
            (void)sigaction(SIGTERM,&sa,NULL);
            (void)sigaction(SIGHUP,&sa,NULL);
            execve(argv[0],(char *const *)argv,child_env ? child_env : environ);
            child_fail(3);
        }
    }
    free(child_env); child_env=NULL;
    close_fd(&ready[1]);
    close_fd(&slave);
    close_fd(&in[0]);
    close_fd(&output[1]);
    /* Fork fallback and actual PTY still use the close-on-exec status
     * pipe. Never wait indefinitely for a pre-exec child: fail and reap
     * only our own child if its acknowledgement does not arrive. */
    if (!spawned) {
        int rc = ide_wait_launch_ready(ready[0], 10000);
        int launch_error = errno;
        close_fd(&ready[0]);
        if (rc < 0) { errno = launch_error; goto fail; }
    }
    p->pid = pid;
    if (p->terminal) {
        p->input = p->output = master;
    } else {
        p->input = in[1]; p->output = output[0];
        if (mode == IDE_PROCESS_BATCH) close_fd(&p->input);
    }
    *out = p;
    return 0;
fail:
    saved_error = errno;
    free(child_env);
    if (pid > 0) {
        (void)kill(pid,SIGKILL);
        while (waitpid(pid,NULL,0) < 0 && errno == EINTR) {}
    }
    close_fd(&ready[0]); close_fd(&ready[1]);
    close_fd(&in[0]); close_fd(&in[1]);
    close_fd(&output[0]); close_fd(&output[1]);
    close_fd(&master); close_fd(&slave);
    free(p);
    errno = saved_error;
    return -1;
}

int ide_process_read(ide_process *p, unsigned char *buf, size_t size)
{
    if (p->output < 0 || !size) return 0;
    if (size > 65536) size = 65536;
    ssize_t n = read(p->output,buf,size);
    if (n >= 0) return (int)n;
    /* Linux PTY master may report EIO when the slave closes. */
    if (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR ||
        (p->terminal && errno == EIO)) return 0;
    return -1;
}

int ide_process_write(ide_process *p, const unsigned char *buf, size_t size)
{
    if (p->input < 0) return -1;
    if (size > 65536) size = 65536;
    /* A closed pipe must not kill the IDE. Block SIGPIPE only in this thread,
     * consume the signal produced by our failed write, restore caller mask. */
    sigset_t set, old, pending;
    sigemptyset(&set); sigaddset(&set,SIGPIPE);
    if (pthread_sigmask(SIG_BLOCK,&set,&old) != 0) return -1;
    if (sigpending(&pending) < 0) {
        (void)pthread_sigmask(SIG_SETMASK,&old,NULL);
        return -1;
    }
    int already = sigismember(&pending,SIGPIPE);
    ssize_t n = write(p->input,buf,size);
    int error = errno;
    if (n < 0 && error == EPIPE && !already &&
        sigpending(&pending) == 0 && sigismember(&pending,SIGPIPE)) {
        int signo;
        (void)sigwait(&set,&signo);
    }
    (void)pthread_sigmask(SIG_SETMASK,&old,NULL);
    if (n >= 0) return (int)n;
    if (error == EAGAIN || error == EWOULDBLOCK || error == EINTR) return 0;
    return -1;
}

int ide_process_close_input(ide_process *p)
{
    if (p->terminal) return -1; /* terminal EOF is the line-discipline key */
    close_fd(&p->input);
    return 0;
}

int ide_process_resize(ide_process *p, int columns, int rows)
{
    if (!p->terminal || columns < 1 || columns > 500 || rows < 1 || rows > 200)
        return -1;
    struct winsize size = {0};
    size.ws_col=(unsigned short)columns; size.ws_row=(unsigned short)rows;
    return ioctl(p->output,TIOCSWINSZ,&size);
}

ide_process_result ide_process_status(ide_process *p)
{
    if (p->status.kind != IDE_PROCESS_RUNNING) return p->status;
    int status;
    pid_t r = waitpid(p->pid,&status,WNOHANG);
    if (r == 0 || (r < 0 && errno == EINTR)) return p->status;
    if (r < 0) p->status=(ide_process_result){IDE_PROCESS_ERROR,(unsigned long)errno};
    else if (WIFEXITED(status)) p->status=(ide_process_result){IDE_PROCESS_EXIT,(unsigned long)WEXITSTATUS(status)};
    else if (WIFSIGNALED(status)) p->status=(ide_process_result){IDE_PROCESS_SIGNAL,(unsigned long)WTERMSIG(status)};
    return p->status;
}

int ide_process_stop(ide_process *p, int force)
{
    if (ide_process_status(p).kind != IDE_PROCESS_RUNNING) return 0;
    int sig = force ? SIGKILL : SIGTERM;
    /* A terminal job-controlled foreground group may differ from the shell.
     * Never signal the IDE's own group. */
    if (p->terminal) {
        pid_t fg=tcgetpgrp(p->output);
        if (fg > 1 && fg != p->pid && fg != getpgrp()) (void)kill(-fg,sig);
    }
    int r=kill(-p->pid,sig);
    return r == 0 || errno == ESRCH ? 0 : -1;
}

void ide_process_destroy(ide_process *p)
{
    if (!p) return;
    if (ide_process_status(p).kind == IDE_PROCESS_RUNNING) {
        (void)ide_process_stop(p,1);
        while (waitpid(p->pid,NULL,0) < 0 && errno == EINTR) {}
    }
    if (p->input == p->output) p->input=-1;
    close_fd(&p->input); close_fd(&p->output);
    free(p);
}
