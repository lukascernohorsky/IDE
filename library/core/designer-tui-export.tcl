# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::designer_tui_export {}
proc ::ide::designer_tui_export::source_code {model} {
    set plan [::ide::designer_tui::plan $model]
    if {[dict get $plan clipped]} {error "Resize clipped terminal fields before export"}
    set w [dict get $plan width]; set h [dict get $plan height]
    set result "/* Generated C17/ncursesw form. Keep application behavior in separate code. */\n"
    append result [format "#define FORM_WIDTH %d\n#define FORM_HEIGHT %d\n" $w $h]
    append result "static const char form_rows\[FORM_HEIGHT\]\[FORM_WIDTH + 1\] = {\n"
    # Octal bytes are unambiguous in C and cannot generate C syntax.
    foreach row [dict get $plan rows] {
        set escaped {}
        foreach c [split $row {}] {scan $c %c v; append escaped [format {\%03o} $v]}
        append result "    \"$escaped\",\n"
    }
    append result "};\n"
    set controls [dict get $plan controls]
    append result [format "#define CONTROL_COUNT %d\n#define CONTROL_CAPACITY %d\n" [llength $controls] [expr {max(1,[llength $controls])}]]
    append result {
#include <stdio.h>
#include <string.h>
#if !defined(IDE_TUI_DUMP_ONLY) || defined(IDE_TUI_STATE_TEST)
enum kind {BUTTON, ENTRY, CHECKBOX, RADIO};
struct control {int x, y, width, enabled, group, length; enum kind kind;};
}
    append result "static const struct control controls\[CONTROL_CAPACITY\] = {\n"
    foreach c $controls {
        append result [format "    {%d, %d, %d, %d, %d, %d, %s},\n" \
            [dict get $c x] [dict get $c y] [dict get $c width] [dict get $c enabled] \
            [dict get $c group] [string length [dict get $c value]] [string toupper [dict get $c type]]]
    }
    if {![llength $controls]} {append result "    {0, 0, 0, 0, -1, 0, BUTTON},\n"}
    append result "};\n"
    append result {
struct form_state {
    char rows[FORM_HEIGHT][FORM_WIDTH + 1];
    int lengths[CONTROL_CAPACITY];
    int focus;
};
static int navigate(struct form_state *s, int direction)
{
    int n = s->focus;
    for (int i = 0; i < CONTROL_COUNT; ++i) {
        n += direction;
        if (n < 0) n = CONTROL_COUNT - 1;
        if (n >= CONTROL_COUNT) n = 0;
        if (controls[n].enabled) {
            int change = s->focus != n;
            s->focus = n;
            return change;
        }
    }
    return 0;
}
static void init_state(struct form_state *s)
{
    memcpy(s->rows, form_rows, sizeof(s->rows));
    for (int i = 0; i < CONTROL_COUNT; ++i) s->lengths[i] = controls[i].length;
    s->focus = -1;
    (void)navigate(s, 1);
}
static int entry_focused(const struct form_state *s)
{
    return s->focus >= 0 && controls[s->focus].kind == ENTRY;
}
static int activate(struct form_state *s)
{
    if (s->focus < 0) return 0;
    const struct control *c = &controls[s->focus];
    if (c->kind == CHECKBOX) {
        char *mark = &s->rows[c->y][c->x + 1];
        *mark = *mark == 'x' ? ' ' : 'x';
        return 1;
    }
    if (c->kind == RADIO) {
        for (int i = 0; i < CONTROL_COUNT; ++i) {
            const struct control *other = &controls[i];
            if (other->kind == RADIO && other->group == c->group)
                s->rows[other->y][other->x + 1] = i == s->focus ? '*' : ' ';
        }
        return 1;
    }
    return 0; /* Buttons have no generated application callback. */
}
static int edit_entry(struct form_state *s, int ch)
{
    if (!entry_focused(s)) return 0;
    const struct control *c = &controls[s->focus];
    int *len = &s->lengths[s->focus];
    char *value = &s->rows[c->y][c->x + 2];
    if (ch == 8 || ch == 127) {
        if (!*len) return 0;
        value[--*len] = ' ';
        return 1;
    }
    if (ch >= 32 && ch <= 126 && *len < c->width - 2) {
        value[(*len)++] = (char)ch;
        return 1;
    }
    return 0;
}
#endif
}
    append result {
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
static int fits(void)
{
    int height, width;
    getmaxyx(stdscr, height, width);
    return height >= FORM_HEIGHT && width >= FORM_WIDTH;
}
static int draw(const struct form_state *s)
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
            if (mvaddnstr(y, 0, s->rows[y], n) == ERR) return ERR;
            if (n != FORM_WIDTH && mvinsch(y, n, s->rows[y][n]) == ERR)
                return ERR;
        }
        if (s->focus >= 0) {
            const struct control *c = &controls[s->focus];
            if (mvchgat(c->y, c->x, c->width, A_REVERSE, 0, NULL) == ERR)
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
    struct form_state state;
    init_state(&state);
    if (cbreak() == ERR || noecho() == ERR || keypad(stdscr, TRUE) == ERR) status = 1;
    (void)curs_set(0);
#ifdef IDE_TUI_CHECK_SIZE
    if (!status && sync_size() < 0) status = 1;
    wtimeout(stdscr, 100);
#endif
    if (!status && draw(&state) == ERR) status = 1;
    while (!status) {
        int ch = getch();
        if (ch == 27 || ((ch == 'q' || ch == 'Q') &&
            (!fits() || !entry_focused(&state)))) break;
        int redraw = ch == KEY_RESIZE;
#ifdef IDE_TUI_CHECK_SIZE
        if (ch == ERR && input_closed()) {status = 1; break;}
        int changed = sync_size();
        if (changed < 0) {status = 1; break;}
        redraw = redraw || changed;
#else
        if (ch == ERR) {status = 1; break;}
#endif
        if (fits()) {
            if (ch == '\t') redraw |= navigate(&state, 1);
            else if (ch == KEY_BTAB) redraw |= navigate(&state, -1);
            else if (entry_focused(&state))
                redraw |= edit_entry(&state, ch == KEY_BACKSPACE ? 127 : ch);
            else if (ch == ' ' || ch == '\n' || ch == KEY_ENTER)
                redraw |= activate(&state);
        }
        if (redraw) {
            /* The previous physical screen no longer describes the terminal. */
            if (clearok(stdscr, TRUE) == ERR || draw(&state) == ERR) status = 1;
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
