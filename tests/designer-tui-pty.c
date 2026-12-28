/* SPDX-License-Identifier: Apache-2.0 */
/* Linux qualification of the generated, inert terminal fixture. */
#include <errno.h>
#include <poll.h>
#include <pty.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>
#include <utmp.h>

static int wait_text(int fd, const char *needle)
{
    char bytes[32768];
    size_t n = 0;
    for (int i = 0; i < 50; ++i) {
        struct pollfd p = {fd, POLLIN, 0};
        int r = poll(&p, 1, 100);
        if (r < 0 && errno == EINTR) continue;
        if (r < 0) return 0;
        if (!r) continue;
        if (!(p.revents & POLLIN) || n == sizeof(bytes)-1) return 0;
        ssize_t got = read(fd, bytes+n, sizeof(bytes)-1-n);
        if (got < 0 && errno == EINTR) continue;
        if (got <= 0) return 0;
        n += (size_t)got;
        bytes[n] = '\0';
        if (strstr(bytes, needle)) return 1;
    }
    fprintf(stderr, "Timed out waiting for %s; observed %zu bytes:", needle, n);
    for (size_t j = 0; j < n && j < 256; ++j)
        fprintf(stderr, " %02x", (unsigned char)bytes[j]);
    fputc('\n', stderr);
    return 0;
}
static int resize_tty(int master, const struct winsize *size)
{
    struct winsize actual;
    return ioctl(master, TIOCSWINSZ, size) == 0 &&
        ioctl(master, TIOCGWINSZ, &actual) == 0 &&
        actual.ws_row == size->ws_row && actual.ws_col == size->ws_col;
}
static int same_tty(const struct termios *a, const struct termios *b)
{
    return a->c_iflag == b->c_iflag && a->c_oflag == b->c_oflag &&
        a->c_cflag == b->c_cflag && a->c_lflag == b->c_lflag &&
        !memcmp(a->c_cc, b->c_cc, sizeof(a->c_cc)) &&
        cfgetispeed(a) == cfgetispeed(b) && cfgetospeed(a) == cfgetospeed(b);
}
int main(int argc, char **argv)
{
    if (argc != 2 && !(argc == 3 && (!strcmp(argv[2], "unicode") ||
        !strcmp(argv[2], "choices") || !strcmp(argv[2], "scroll")))) return 2;
    int unicode = argc == 3 && !strcmp(argv[2], "unicode");
    int choices = argc == 3 && !strcmp(argv[2], "choices");
    int scroll = argc == 3 && !strcmp(argv[2], "scroll");
    const char *initial = scroll ? "SCROLL_FORM_OK" : unicode ? "UNICODE_FORM \xc4\x8c\xc5\x99\xc5\xbe" :
        choices ? "LIST_FORM_OK" : "TERMINAL_FORM_OK";
    const char *edited = scroll ? "> Epsilon" : unicode ? "> \xc4\x9b\xc5\xbd" : choices ? "> Gamma" : "> qB";
    int master, slave, status = 0;
    struct winsize size = {12, 40, 0, 0};
    struct termios before, after;
    if (openpty(&master, &slave, NULL, NULL, &size) == -1) return 1;
    if (tcgetattr(slave, &before) == -1) return 1;
    pid_t pid = fork();
    if (pid < 0) return 1;
    if (pid == 0) {
        close(master);
        if (login_tty(slave) == -1 || setenv("TERM", "xterm", 1) == -1 ||
            unsetenv("LINES") == -1 || unsetenv("COLUMNS") == -1 ||
            setenv("LC_ALL", "C.UTF-8", 1) == -1)
            _exit(125);
        execl(argv[1], argv[1], (char *)NULL);
        _exit(126);
    }
    int ok = 0, reaped = 0;
    if (!wait_text(master, initial)) {
        fputs("Initial terminal render missing\n", stderr);
        goto done;
    }
    if (unicode) {
        /* U+0104 numerically overlaps curses KEY_LEFT: printable input
         * must be distinguished from actual KEY_CODE_YES events. */
        if (write(master, "\xc4\x84", 2) != 2 ||
            !wait_text(master, "> \xc4\x9b\xc4\x84") ||
            write(master, "\177\xc5\xbd", 3) != 3 ||
            !wait_text(master, edited)) {
            fputs("Wide literal input or single-cell backspace missing\n", stderr);
            goto done;
        }
    } else if (scroll) {
        if (write(master, "\033OB", 3) != 3 || !wait_text(master, "> D") ||
            write(master, "\033OB", 3) != 3 || !wait_text(master, "> Epsilon") ||
            write(master, "\033OA", 3) != 3 || !wait_text(master, "> D") ||
            write(master, "\033OB", 3) != 3 || !wait_text(master, edited)) {
            fputs("Scrollable viewport movement missing\n", stderr);
            goto done;
        }
    } else if (choices) {
        /* xterm application cursor keys select literal list rows. */
        if (write(master, "\033OB", 3) != 3 || !wait_text(master, "> Gamma") ||
            write(master, "\033OA", 3) != 3 || !wait_text(master, "> Beta two") ||
            write(master, "\tqB", 3) != 3 || !wait_text(master, "> qB") ||
            write(master, "\033[Z\033OB", 6) != 6 || !wait_text(master, edited)) {
            fputs("Choice movement, disabled-list skip or retained selection missing\n", stderr);
            goto done;
        }
    } else {
        if (write(master, "\t ", 2) != 2 || !wait_text(master, "[x] Enable")) {
            fputs("Tab did not skip disabled control or checkbox did not toggle\n", stderr);
            goto done;
        }
        if (write(master, "\t\t ", 3) != 3 || !wait_text(master, "(*) Second")) {
            fputs("Radio group navigation/selection missing\n", stderr);
            goto done;
        }
        if (write(master, "\tqA\177B", 5) != 5 || !wait_text(master, "> qB")) {
            fputs("Literal entry editing or backspace missing\n", stderr);
            goto done;
        }
        if (write(master, "\033[Z\033[Z ", 7) != 7 ||
            !wait_text(master, "(*) First")) {
            fputs("Reverse Tab navigation did not select the previous option\n", stderr);
            goto done;
        }
    }
    size.ws_row = 5;
    if (!resize_tty(master, &size) ||
        !wait_text(master, "Terminal too small")) {
        fputs("Small terminal redraw missing\n", stderr);
        goto done;
    }
    size.ws_row = unicode ? 9 : 12;
    size.ws_col = unicode ? 24 : 40;
    if (!resize_tty(master, &size) ||
        !wait_text(master, edited)) {
        fputs("Expanded terminal redraw lost the edited state\n", stderr);
        goto done;
    }
    if (write(master, unicode ? "\033" : "q", 1) != 1) goto done;
    for (int i = 0; i < 50; ++i) {
        pid_t result = waitpid(pid, &status, WNOHANG);
        if (result == pid) { reaped = 1; break; }
        if (result < 0 && errno != EINTR) break;
        struct timespec delay = {0, 100000000};
        (void)nanosleep(&delay, NULL);
    }
    if (!reaped || !WIFEXITED(status) || WEXITSTATUS(status)) {
        fputs("Terminal fixture did not exit cleanly\n", stderr);
        goto done;
    }
    if (tcgetattr(slave, &after) == -1 || !same_tty(&before, &after)) {
        fputs("Terminal attributes were not restored\n", stderr);
        goto done;
    }
    ok = 1;
done:
    if (!reaped) { (void)kill(pid, SIGKILL); (void)waitpid(pid, &status, 0); }
    close(master);
    close(slave);
    if (ok) puts(unicode ? "STANDALONE_TUI_UNICODE_PTY_OK" :
        scroll ? "STANDALONE_TUI_SCROLL_PTY_OK" : choices ? "STANDALONE_TUI_CHOICE_PTY_OK" : "STANDALONE_TUI_PTY_OK");
    return !ok;
}
