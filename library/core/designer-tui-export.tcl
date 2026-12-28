# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::designer_tui_export {}
proc ::ide::designer_tui_export::source_code {model} {
    set plan [::ide::designer_tui::plan $model]
    if {[dict get $plan clipped]} {error "Resize clipped terminal fields before export"}
    set w [dict get $plan width]; set h [dict get $plan height]
    set result "/* Generated static C17/ncursesw form. Keep behavior in separate code. */\n"
    append result [format "#define FORM_WIDTH %d\n#define FORM_HEIGHT %d\n" $w $h]
    append result "static const char form_rows\[FORM_HEIGHT\]\[FORM_WIDTH + 1\] = {\n"
    # Octal bytes are unambiguous in C and cannot generate C syntax.
    foreach row [dict get $plan rows] {
        set escaped {}
        foreach c [split $row {}] {scan $c %c v; append escaped [format {\%03o} $v]}
        append result "    \"$escaped\",\n"
    }
    append result "};\n"
    append result {
#include <stdio.h>
#include <string.h>
#ifndef IDE_TUI_DUMP_ONLY
#include <locale.h>
#include <curses.h>
#if !defined(_WIN32)
#include <errno.h>
#include <poll.h>
#include <sys/ioctl.h>
#include <unistd.h>
#endif
#if defined(TIOCGWINSZ) && !defined(_WIN32)
#define IDE_TUI_CHECK_SIZE 1
/* Observe real terminal dimensions even if SIGWINCH is not delivered. */
static int sync_size(void)
{
    struct winsize size;
    int height, width;
    if (ioctl(STDIN_FILENO, TIOCGWINSZ, &size) == -1 ||
        !size.ws_row || !size.ws_col) return 0;
    getmaxyx(stdscr, height, width);
    if (height == size.ws_row && width == size.ws_col) return 0;
    return resizeterm(size.ws_row, size.ws_col) == ERR ? -1 : 1;
}
static int input_closed(void)
{
    struct pollfd fd = {STDIN_FILENO, POLLIN, 0};
    int result = poll(&fd, 1, 0);
    return result < 0 ? errno != EINTR :
        (fd.revents & (POLLERR | POLLHUP | POLLNVAL)) != 0;
}
#endif
static int draw(void)
{
    int height, width;
    getmaxyx(stdscr, height, width);
    if (erase() == ERR) return ERR;
    if (height < FORM_HEIGHT || width < FORM_WIDTH) {
        const char notice[] = "Terminal too small; resize or press q";
        if (height > 0 && width > 1 &&
            mvaddnstr(0, 0, notice, width - 1) == ERR) return ERR;
    } else {
        for (int y = 0; y < FORM_HEIGHT; ++y) {
            /* Avoid wrap/error at the actual bottom-right corner. */
            int n = (y == height - 1 && FORM_WIDTH == width)
                ? FORM_WIDTH - 1 : FORM_WIDTH;
            if (mvaddnstr(y, 0, form_rows[y], n) == ERR) return ERR;
            if (n != FORM_WIDTH && mvinsch(y, n, form_rows[y][n]) == ERR)
                return ERR;
        }
    }
    return refresh();
}
#endif
int main(int argc, char **argv)
{
    if (argc == 2 && strcmp(argv[1], "--dump") == 0) {
        for (int y = 0; y < FORM_HEIGHT; ++y) {
            if (fwrite(form_rows[y], 1, FORM_WIDTH, stdout) != FORM_WIDTH ||
                putchar('\n') == EOF) return 1;
        }
        return fflush(stdout) == EOF;
    }
    if (argc != 1) return 2;
#ifdef IDE_TUI_DUMP_ONLY
    fputs("Terminal backend not compiled; use --dump\n", stderr);
    return 2;
#else
    (void)setlocale(LC_ALL, "");
    if (initscr() == NULL) return 1;
    int status = 0;
    if (cbreak() == ERR || noecho() == ERR || keypad(stdscr, TRUE) == ERR) status = 1;
#ifdef IDE_TUI_CHECK_SIZE
    if (!status && sync_size() < 0) status = 1;
    wtimeout(stdscr, 100);
#endif
    if (!status && draw() == ERR) status = 1;
    while (!status) {
        int ch = getch();
        if (ch == 'q' || ch == 'Q' || ch == 27) break;
        int redraw = ch == KEY_RESIZE;
#ifdef IDE_TUI_CHECK_SIZE
        if (ch == ERR && input_closed()) {status = 1; break;}
        int changed = sync_size();
        if (changed < 0) {status = 1; break;}
        redraw = redraw || changed;
#else
        if (ch == ERR) {status = 1; break;}
#endif
        if (redraw) {
            /* The previous physical screen no longer describes the terminal. */
            if (clearok(stdscr, TRUE) == ERR || draw() == ERR) status = 1;
        }
    }
    if (endwin() == ERR) status = 1;
    return status;
#endif
}
}
    return $result
}
proc ::ide::designer_tui_export::write {model path {previous {}}} {
    return [::ide::designer_tk_export::write_output $path .c [encoding convertto utf-8 [source_code $model]] $previous]
}
