/* SPDX-License-Identifier: Apache-2.0 */
/* Native argv and byte-output regression used by VCS NUL framing. */
#define _XOPEN_SOURCE 700
#define _DARWIN_C_SOURCE 1
#include "../src/process.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#include <windows.h>
#include <fcntl.h>
#include <io.h>
static char *executable(const char *arg)
{
    (void)arg;
    wchar_t path[32768];
    DWORD n=GetModuleFileNameW(NULL,path,32768);
    if (!n || n>=32768) return NULL;
    int size=WideCharToMultiByte(CP_UTF8,0,path,-1,NULL,0,NULL,NULL);
    char *result=size>0?malloc((size_t)size):NULL;
    if (result && !WideCharToMultiByte(CP_UTF8,0,path,-1,result,size,NULL,NULL)) {
        free(result); return NULL;
    }
    return result;
}
static void pause_poll(void) {Sleep(10);}
#else
#include <time.h>
#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <signal.h>
#include <sys/wait.h>
#include <unistd.h>
#include "../src/process_launch_wait.h"
#if defined(__APPLE__) && defined(__clang__)
#include <AvailabilityMacros.h>
#include <spawn.h>
#if defined(POSIX_SPAWN_SETSID) && defined(POSIX_SPAWN_CLOEXEC_DEFAULT) && \
    defined(__MAC_OS_X_VERSION_MAX_ALLOWED) && __MAC_OS_X_VERSION_MAX_ALLOWED >= 101500
#define TEST_DARWIN_PIPE_SPAWN 1
#endif
#endif
static int fork_preparations;
static void count_fork(void) { ++fork_preparations; }

static int launch_wait_fixture(void)
{
    int fds[2];
    if (pipe(fds) < 0) {
        perror("launch-wait timeout pipe");
        return 0;
    }
    int64_t start = ide_launch_monotonic_ms();
    int timeout_rc = ide_wait_launch_ready(fds[0], 40);
    int timeout_error = errno;
    int timed = timeout_rc == -1 && timeout_error == ETIMEDOUT;
    int64_t elapsed = ide_launch_monotonic_ms() - start;
    close(fds[1]);
    int eof_rc = ide_wait_launch_ready(fds[0], 100);
    int eof_error = errno;
    int eof = eof_rc == 0;
    close(fds[0]);
    if (pipe(fds) < 0) {
        perror("launch-wait error pipe");
        return 0;
    }
    int error = ENOENT;
    int wrote = write(fds[1], &error, sizeof(error)) == (ssize_t)sizeof(error);
    close(fds[1]);
    int reported_rc = ide_wait_launch_ready(fds[0], 100);
    int reported_error = errno;
    int reported = reported_rc == -1 && reported_error == ENOENT;
    close(fds[0]);
    int good = timed && elapsed >= 40 && elapsed < 2000 && eof && wrote && reported;
    fprintf(stderr, "launch-wait %s: timeout rc=%d errno=%d elapsed=%lldms; "
            "EOF rc=%d errno=%d; error write=%d rc=%d errno=%d\n",
            good ? "passed" : "failed", timeout_rc, timeout_error,
            (long long)elapsed, eof_rc, eof_error, wrote, reported_rc, reported_error);
    return good;
}

/* This standalone harness owns all its children. Never accept or silently
 * reap an unexpected child: either state indicates a lifetime defect. */
static int no_children(const char *phase)
{
    pid_t left;
    do { left = waitpid(-1, NULL, WNOHANG); } while (left < 0 && errno == EINTR);
    int error = errno;
    int good = left < 0 && error == ECHILD;
    fprintf(stderr, "child ownership %s: %s waitpid=%ld errno=%d\n",
            phase, good ? "passed" : "failed", (long)left, error);
    return good;
}

static int rejected_launch(const char *phase, const char *const *args,
                           const char *cwd, ide_process_mode mode)
{
    ide_process *p = NULL;
    int rc = ide_process_start(&p, args, cwd, mode, 80, 24);
    int error = errno;
    int good = rc != 0 && p == NULL && error == ENOENT;
    fprintf(stderr, "launch rejection %s: %s rc=%d errno=%d process=%s\n",
            phase, good ? "passed" : "failed", rc, error, p ? "present" : "none");
    ide_process_destroy(p);
    return good;
}

static int child_contract(const char *cwd, const char *fd_text)
{
    char *actual = realpath(".", NULL), *expected = realpath(cwd, NULL);
    int directory = actual && expected && !strcmp(actual, expected);
    free(actual); free(expected);
    int inherited = atoi(fd_text);
    int closed = inherited >= 32 && fcntl(inherited, F_GETFD) < 0 && errno == EBADF;
    sigset_t mask;
    struct sigaction action;
    int signals = sigprocmask(SIG_SETMASK, NULL, &mask) == 0 &&
                  sigismember(&mask, SIGINT) == 0 &&
                  sigaction(SIGPIPE, NULL, &action) == 0 && action.sa_handler == SIG_DFL;
    if (!directory) return 21;
    if (!closed) return 22;
    if (!signals) return 23;
    if (getsid(0) != getpid() || getpgrp() != getpid()) return 24;
    return 0;
}

static char *executable(const char *arg) {return realpath(arg,NULL);}
static void pause_poll(void) {struct timespec t={0,10000000}; (void)nanosleep(&t,NULL);}
#endif
static const unsigned char expected[]={0x52,0x20,0x20,0x00,0xff,0x01,0x00,0xc4,0x8c,0x00};
static int read_fixture(const char *const *args, const char *cwd, ide_process_mode mode)
{
    ide_process *p=NULL;
    if (ide_process_start(&p,args,cwd,mode,80,24)) {
        fprintf(stderr,"Native fixture launch failed mode=%d errno=%d\n",(int)mode,errno);
        return 0;
    }
    if (mode == IDE_PROCESS_PIPE && ide_process_close_input(p)) {
        fprintf(stderr,"Native fixture close-input failed mode=%d\n",(int)mode);
        ide_process_destroy(p);
        return 0;
    }
    unsigned char data[128]; size_t used=0;
    int good=0,quiet=0;
    ide_process_result r={IDE_PROCESS_RUNNING,0};
    for (int i=0;i<1000;i++) {
        r=ide_process_status(p);
        int n=ide_process_read(p,data+used,sizeof data-used);
        if (n<0 || (size_t)n>sizeof data-used) break;
        used+=(size_t)n;
        if (used>sizeof expected) break;
        if (r.kind!=IDE_PROCESS_RUNNING) {
            quiet=n?0:quiet+1;
            if (quiet>=5) {
                good=r.kind==IDE_PROCESS_EXIT && r.code==0 && used==sizeof expected && !memcmp(data,expected,used);
                break;
            }
        }
        pause_poll();
    }
    fprintf(stderr,"Native fixture %s mode=%d kind=%d code=%lu bytes=%zu\n",
            good ? "passed" : "failed",(int)mode,(int)r.kind,r.code,used);
    ide_process_destroy(p);
    return good;
}

int main(int argc,char **argv)
{
    if (argc>1) {
#ifdef _WIN32
        if (argc!=3) return 3;
#else
        if (argc!=5) return 3;
        int contract = child_contract(argv[3], argv[4]);
        if (contract) return contract;
#endif
        if (strcmp(argv[1],"fixture") || strcmp(argv[2],"literal | & [x] \"quoted\"")) return 3;
#ifdef _WIN32
        if (_setmode(_fileno(stdout),_O_BINARY)<0) return 4;
#endif
        return fwrite(expected,1,sizeof expected,stdout)==sizeof expected?0:5;
    }
    char *exe=executable(argv[0]);
    if (!exe) return 6;
    char *cwd=malloc(strlen(exe)+1);
    if (!cwd) {free(exe);return 7;}
    strcpy(cwd,exe);
    char *slash=strrchr(cwd,'/');
#ifdef _WIN32
    char *back=strrchr(cwd,'\\');
    if (back && (!slash || back>slash)) slash=back;
#endif
    if (!slash) {free(cwd);free(exe);return 8;}
    slash[1]='\0';
#ifdef _WIN32
    const char *args[]={exe,"fixture","literal | & [x] \"quoted\"",NULL};
    int good = read_fixture(args, cwd, IDE_PROCESS_BATCH);
#else
    /* A benign non-CLOEXEC descriptor in our own process must not be
     * inherited. The child also checks exact cwd, new session/group and
     * normal signal defaults, with both ordinary launch modes. */
    int base = open("/dev/null", O_RDONLY);
    int probe = base < 0 ? -1 : fcntl(base, F_DUPFD, 64);
    if (base >= 0) close(base);
    if (probe < 0) {free(cwd);free(exe);return 9;}
    char fd_text[32];
    snprintf(fd_text,sizeof fd_text,"%d",probe);
    const char *args[]={exe,"fixture","literal | & [x] \"quoted\"",cwd,fd_text,NULL};
    struct sigaction ignored = {0}, previous;
    ignored.sa_handler = SIG_IGN;
    sigemptyset(&ignored.sa_mask);
    sigset_t blocked, previous_mask;
    sigemptyset(&blocked); sigaddset(&blocked, SIGINT);
    if (sigaction(SIGPIPE, &ignored, &previous) < 0 ||
        pthread_sigmask(SIG_BLOCK,&blocked,&previous_mask) ||
        pthread_atfork(count_fork, NULL, NULL)) {
        close(probe);free(cwd);free(exe);return 10;
    }
    char *parent_cwd = realpath(".", NULL);
    int good = parent_cwd != NULL;
    if (!good) perror("fixture parent cwd");
    if (!launch_wait_fixture()) good = 0;
    if (!no_children("before launches")) good = 0;
    for (int i=0;i<6;i++) {
        fprintf(stderr,"Native ordinary iteration=%d\n", i+1);
        if (!read_fixture(args, cwd, i%2 ? IDE_PROCESS_PIPE : IDE_PROCESS_BATCH)) good = 0;
    }
    if (!no_children("after ordinary launches")) good = 0;
    char *after = realpath(".", NULL);
    int same_cwd = parent_cwd && after && !strcmp(parent_cwd, after);
    fprintf(stderr, "parent cwd %s\n", same_cwd ? "passed" : "failed");
    if (!same_cwd) good = 0;
    free(after);
    char *missing = malloc(strlen(cwd)+64);
    if (missing) {
        snprintf(missing,strlen(cwd)+64,"%s.ide-missing-launch-%ld",cwd,(long)getpid());
        const char *bad_args[]={missing,NULL};
        if (access(missing,F_OK) == 0 || errno != ENOENT) {
            fputs("missing-path fixture unavailable\n", stderr);
            good=0; /* Never execute an existing arbitrary fixture path. */
        } else {
            if (!rejected_launch("executable",bad_args,cwd,IDE_PROCESS_BATCH)) good = 0;
            if (!no_children("after missing executable")) good = 0;
            if (!rejected_launch("cwd",args,missing,IDE_PROCESS_PIPE)) good = 0;
            if (!no_children("after missing cwd")) good = 0;
        }
        free(missing);
    } else {
        fputs("missing-path fixture allocation failed\n", stderr);
        good=0;
    }
    /* Parent descriptor ownership and reaping of our own fixture children
     * must survive both successful and rejected launches. */
    after = realpath(".", NULL);
    same_cwd = parent_cwd && after && !strcmp(parent_cwd, after);
    fprintf(stderr, "parent cwd after rejections %s\n", same_cwd ? "passed" : "failed");
    if (!same_cwd) good = 0;
    free(parent_cwd); free(after);
    int parent_fd = fcntl(probe, F_GETFD);
    fprintf(stderr, "parent descriptor %s flags=%d\n", parent_fd >= 0 ? "passed" : "failed", parent_fd);
    if (parent_fd < 0) good = 0;
    if (!no_children("final")) good = 0;
#ifdef TEST_DARWIN_PIPE_SPAWN
    if (__builtin_available(macOS 10.15, *)) {
        /* No application atfork handler may run for ordinary commands
         * when the native Darwin spawn implementation is available. */
        fprintf(stderr, "Darwin ordinary spawn handlers=%d\n", fork_preparations);
        if (fork_preparations != 0) good = 0;
        else puts("Darwin ordinary spawn bypassed fork handlers");
    }
#else
    fprintf(stderr, "ordinary fork handlers=%d\n", fork_preparations);
#endif
    /* Positive control: the same atfork callback must run for an actual
     * fork in this standalone test (not in the IDE's threaded process). */
    int count_before = fork_preparations;
    pid_t control = fork();
    if (control == 0) _exit(0);
    int control_status = 0;
    pid_t controlled = -1;
    if (control > 0) {
        do { controlled = waitpid(control, &control_status, 0); }
        while (controlled < 0 && errno == EINTR);
    }
    int control_ok = control > 0 && controlled == control &&
                     WIFEXITED(control_status) && WEXITSTATUS(control_status) == 0 &&
                     fork_preparations == count_before + 1;
    fprintf(stderr, "atfork positive control %s count=%d delta=%d\n",
            control_ok ? "passed" : "failed", fork_preparations,
            fork_preparations - count_before);
    if (!control_ok || !no_children("after atfork control")) good = 0;
    (void)pthread_sigmask(SIG_SETMASK,&previous_mask,NULL);
    (void)sigaction(SIGPIPE,&previous,NULL);
    close(probe);
    if (good) puts("POSIX launch acknowledgement, session, cwd, signals and descriptor contract passed");
#endif
    free(exe);free(cwd);
    if (!good) {fputs("VCS native argv/byte output failure\n",stderr);return 1;}
    puts("VCS native argv/byte output passed");return 0;
}
