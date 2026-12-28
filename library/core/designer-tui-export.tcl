# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::designer_tui_export {}
proc ::ide::designer_tui_export::source_code {model} {
    set plan [::ide::designer_tui::plan $model]
    if {[dict get $plan clipped]} {error "Resize clipped terminal fields before export"}
    set w [dict get $plan width]; set h [dict get $plan height]
    set result "/* Generated C17/ncursesw form. Keep application behavior in separate code. */\n"
    append result {
#if !defined(_WIN32) && !defined(_XOPEN_SOURCE)
#define _XOPEN_SOURCE 700
#endif
#ifndef _XOPEN_SOURCE_EXTENDED
#define _XOPEN_SOURCE_EXTENDED 1
#endif
#include <stdio.h>
#include <string.h>
#include <wchar.h>
}
    append result [format "#define FORM_WIDTH %d\n#define FORM_HEIGHT %d\n" $w $h]
    append result "static const wchar_t form_rows\[FORM_HEIGHT\]\[FORM_WIDTH + 1\] = {\n"
    # Numeric code points are unambiguous in C, including under non-UTF-8
    # compilation settings. Every allowed code point fits wchar_t on Windows.
    foreach row [dict get $plan rows] {
        set values {}
        foreach c [split $row {}] {scan $c %c v; lappend values [format 0x%04x $v]}
        append result "    {[join $values {, }]},\n"
    }
    append result "};\n"
    set controls [dict get $plan controls]
    append result [format "#define CONTROL_COUNT %d\n#define CONTROL_CAPACITY %d\n" [llength $controls] [expr {max(1,[llength $controls])}]]
    append result {
/* Dump output is UTF-8 independent of the process locale. The allowed
 * alphabet is below U+0800 and excludes NUL, controls and surrogates. */
static int dump_cell(wchar_t c)
{
    unsigned int u = (unsigned int)c;
    if (u < 0x80) return putchar((int)u) == EOF;
    return putchar((int)(0xc0 | (u >> 6))) == EOF ||
        putchar((int)(0x80 | (u & 0x3f))) == EOF;
}
#if !defined(IDE_TUI_DUMP_ONLY) || defined(IDE_TUI_STATE_TEST)
static int supported_cell(int ch)
{
    return (ch >= 0x20 && ch <= 0x7e) ||
        (ch >= 0xc0 && ch <= 0xd6) ||
        (ch >= 0xd8 && ch <= 0xf6) ||
        (ch >= 0xf8 && ch <= 0x17f);
}
enum kind {BUTTON, ENTRY, CHECKBOX, RADIO, LIST};
struct control {int x, y, width, enabled, group, length, count, selected, visible, top, offset; enum kind kind;};
}
    append result "static const struct control controls\[CONTROL_CAPACITY\] = {\n"
    set items {}
    foreach c $controls {
        set listControl [expr {[dict get $c type] eq "list"}]
        set visible [expr {$listControl ? [dict get $c visible] : 0}]
        set top [expr {$listControl ? [dict get $c top] : 0}]
        append result [format "    {%d, %d, %d, %d, %d, %d, %d, %d, %d, %d, %d, %s},\n" \
            [dict get $c x] [dict get $c y] [dict get $c width] [dict get $c enabled] \
            [dict get $c group] [string length [dict get $c value]] [dict get $c count] [dict get $c selected] \
            $visible $top [llength $items] [string toupper [dict get $c type]]]
        if {$listControl} {lappend items {*}[dict get $c items]}
    }
    if {![llength $controls]} {append result "    {0, 0, 0, 0, -1, 0, 0, -1, 0, 0, 0, BUTTON},\n"}
    append result "};\n"
    append result [format "#define CHOICE_COUNT %d\n#define CHOICE_CAPACITY %d\n" [llength $items] [expr {max(1,[llength $items])}]]
    append result "static const wchar_t choice_items\[CHOICE_CAPACITY\]\[121\] = {\n"
    foreach item $items {
        set cells {}
        foreach c [split $item {}] {scan $c %c v; lappend cells [format 0x%04x $v]}
        append result "    {[join $cells {, }], 0},\n"
    }
    if {![llength $items]} {append result "    {0},\n"}
    append result "};\n"
    append result {
struct form_state {
    wchar_t rows[FORM_HEIGHT][FORM_WIDTH + 1];
    int lengths[CONTROL_CAPACITY];
    int selections[CONTROL_CAPACITY];
    int tops[CONTROL_CAPACITY];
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
    for (int i = 0; i < CONTROL_COUNT; ++i) {
        s->lengths[i] = controls[i].length;
        s->selections[i] = controls[i].selected;
        s->tops[i] = controls[i].top;
    }
    s->focus = -1;
    (void)navigate(s, 1);
}
static int entry_focused(const struct form_state *s)
{
    return s->focus >= 0 && controls[s->focus].kind == ENTRY;
}
static int move_choice(struct form_state *s, int direction)
{
    if (s->focus < 0 || (direction != -1 && direction != 1)) return 0;
    const struct control *c = &controls[s->focus];
    if (c->kind != LIST || !c->enabled) return 0;
    int *selected = &s->selections[s->focus];
    int next = *selected + direction;
    if (next < 0 || next >= c->count) return 0;
    int *top = &s->tops[s->focus];
    *selected = next;
    if (next < *top) *top = next;
    else if (next >= *top + c->visible) *top = next - c->visible + 1;
    for (int i = 0; i < c->visible; ++i) {
        wchar_t *row = &s->rows[c->y + 1 + i][c->x];
        int index = *top + i;
        const wchar_t *item = choice_items[c->offset + index];
        wmemset(row, L' ', (size_t)c->width);
        row[0] = index == next ? L'>' : L' ';
        wmemcpy(row + 2, item, wcslen(item));
    }
    return 1;
}
static int activate(struct form_state *s)
{
    if (s->focus < 0) return 0;
    const struct control *c = &controls[s->focus];
    if (c->kind == CHECKBOX) {
        wchar_t *mark = &s->rows[c->y][c->x + 1];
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
    wchar_t *value = &s->rows[c->y][c->x + 2];
    if (ch == 8 || ch == 127) {
        if (!*len) return 0;
        value[--*len] = ' ';
        return 1;
    }
    if (supported_cell(ch) && *len < c->width - 2) {
        value[(*len)++] = (wchar_t)ch;
        return 1;
    }
    return 0;
}
#endif
}
    append result {
#ifndef IDE_TUI_DUMP_ONLY
#include <locale.h>
#include <limits.h>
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
static int terminal_cell(int ch)
{
    if (!supported_cell(ch)) return 0;
#if defined(_WIN32)
    /* No qualified Windows wide-cell implementation yet. */
    return ch <= 0x7e;
#else
    return wcwidth((wchar_t)ch) == 1;
#endif
}
static int form_widths_valid(void)
{
    for (int y = 0; y < FORM_HEIGHT; ++y)
        for (int x = 0; x < FORM_WIDTH; ++x)
            if (!terminal_cell((int)form_rows[y][x])) return 0;
    /* Validate off-screen choices before entering the terminal as well. */
    for (int i = 0; i < CHOICE_COUNT; ++i)
        for (const wchar_t *item = choice_items[i]; *item; ++item)
            if (!terminal_cell((int)*item)) return 0;
    return 1;
}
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
            if (mvaddnwstr(y, 0, s->rows[y], n) == ERR) return ERR;
            if (n != FORM_WIDTH && mvins_nwstr(y, n, &s->rows[y][n], 1) == ERR)
                return ERR;
        }
        if (s->focus >= 0) {
            const struct control *c = &controls[s->focus];
            int row = c->kind == LIST ? c->y + 1 + s->selections[s->focus] - s->tops[s->focus] : c->y;
            if (mvchgat(row, c->x, c->width, A_REVERSE, 0, NULL) == ERR)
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
            for (int x = 0; x < FORM_WIDTH; ++x)
                if (dump_cell(form_rows[y][x])) return 1;
            if (putchar('\n') == EOF) return 1;
        }
        return fflush(stdout) == EOF;
    }
    if (argc != 1) return 2;
#ifdef IDE_TUI_DUMP_ONLY
    fputs("Terminal backend not compiled; use --dump\n", stderr);
    return 2;
#else
    (void)setlocale(LC_ALL, "");
    /* Refuse incompatible locale/widths before taking over the terminal. */
    if (!form_widths_valid()) {
        fputs("Terminal locale/backend cannot render all form cells at width one\n", stderr);
        return 2;
    }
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
        wint_t input = 0;
        int rc = get_wch(&input);
        int ch = rc != ERR && (unsigned long)input <= INT_MAX ? (int)input : -1;
        int special = rc == KEY_CODE_YES;
        if (!special && (ch == 27 || ((ch == 'q' || ch == 'Q') &&
            (!fits() || !entry_focused(&state))))) break;
        int redraw = special && ch == KEY_RESIZE;
#ifdef IDE_TUI_CHECK_SIZE
        if (rc == ERR && input_closed()) {status = 1; break;}
        int changed = sync_size();
        if (changed < 0) {status = 1; break;}
        redraw = redraw || changed;
#else
        if (rc == ERR) {status = 1; break;}
#endif
        if (fits()) {
            if (!special && ch == '\t') redraw |= navigate(&state, 1);
            else if (special && ch == KEY_BTAB) redraw |= navigate(&state, -1);
            else if (special && ch == KEY_UP) redraw |= move_choice(&state, -1);
            else if (special && ch == KEY_DOWN) redraw |= move_choice(&state, 1);
            else if (entry_focused(&state)) {
                if ((special && ch == KEY_BACKSPACE) ||
                    (!special && (ch == 8 || ch == 127)))
                    redraw |= edit_entry(&state, 127);
                else if (!special && terminal_cell(ch))
                    redraw |= edit_entry(&state, ch);
            } else if ((!special && (ch == ' ' || ch == '\n')) ||
                (special && ch == KEY_ENTER))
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
