#!/bin/sh
# Real native build and PTY qualification of the fixed test fixture on Linux.
set -eu
test "$#" -eq 1
command -v pkg-config >/dev/null
pkg-config --exists ncursesw
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
IDE_TUI_FIXTURE="$tmp/form.c" "$1" --headless --script tests/designer-tui-fixture.tcl
# pkg-config outputs trusted system build flags; split into separate arguments.
# shellcheck disable=SC2046
cc -std=c17 -Wall -Wextra -Wpedantic -Werror $(pkg-config --cflags ncursesw) \
    "$tmp/form.c" -o "$tmp/form" $(pkg-config --libs ncursesw)
"$tmp/form" --dump > "$tmp/actual.txt"
cmp "$tmp/form.txt" "$tmp/actual.txt"
cc -std=c17 -Wall -Wextra -Wpedantic -Werror -I"$tmp" \
    tests/designer-tui-state.c -o "$tmp/state-test"
"$tmp/state-test"
for variant in empty disabled-only; do
    cc -std=c17 -Wall -Wextra -Wpedantic -Werror -DIDE_TUI_NO_FOCUS_FIXTURE \
        -I"$tmp/$variant" tests/designer-tui-state.c -o "$tmp/state-$variant"
    "$tmp/state-$variant"
done
cc -std=c17 -Wall -Wextra -Wpedantic -Werror -D_DEFAULT_SOURCE=1 \
    tests/designer-tui-pty.c -o "$tmp/pty-test" -lutil
"$tmp/pty-test" "$tmp/form"
# Verify literal UTF-8 dump even in a non-Unicode locale, then actually
# exercise wide curses input and screen output in a UTF-8 terminal.
# shellcheck disable=SC2046
cc -std=c17 -Wall -Wextra -Wpedantic -Werror $(pkg-config --cflags ncursesw) \
    "$tmp/unicode/form.c" -o "$tmp/unicode/form" $(pkg-config --libs ncursesw)
LC_ALL=C "$tmp/unicode/form" --dump > "$tmp/unicode/actual.txt"
cmp "$tmp/unicode/form.txt" "$tmp/unicode/actual.txt"
status=0
LC_ALL=C "$tmp/unicode/form" > "$tmp/unicode/incompatible.log" 2>&1 || status=$?
test "$status" -eq 2
grep -F 'cannot render all form cells at width one' "$tmp/unicode/incompatible.log"
"$tmp/pty-test" "$tmp/unicode/form" unicode
# A real standalone choice list with disabled sibling, initial selection,
# keyboard movement and retained state through a real terminal resize.
# shellcheck disable=SC2046
cc -std=c17 -Wall -Wextra -Wpedantic -Werror $(pkg-config --cflags ncursesw) \
    "$tmp/choices/form.c" -o "$tmp/choices/form" $(pkg-config --libs ncursesw)
"$tmp/choices/form" --dump > "$tmp/choices/actual.txt"
cmp "$tmp/choices/form.txt" "$tmp/choices/actual.txt"
cc -std=c17 -Wall -Wextra -Wpedantic -Werror -DIDE_TUI_CHOICE_FIXTURE \
    -I"$tmp/choices" tests/designer-tui-state.c -o "$tmp/state-choices"
"$tmp/state-choices"
"$tmp/pty-test" "$tmp/choices/form" choices
# The first (off-screen) item requires a compatible locale even when the
# initial viewport is entirely ASCII. Test the real scroll state and PTY.
# shellcheck disable=SC2046
cc -std=c17 -Wall -Wextra -Wpedantic -Werror $(pkg-config --cflags ncursesw) \
    "$tmp/scroll/form.c" -o "$tmp/scroll/form" $(pkg-config --libs ncursesw)
LC_ALL=C "$tmp/scroll/form" --dump > "$tmp/scroll/actual.txt"
cmp "$tmp/scroll/form.txt" "$tmp/scroll/actual.txt"
status=0
LC_ALL=C "$tmp/scroll/form" > "$tmp/scroll/incompatible.log" 2>&1 || status=$?
test "$status" -eq 2
grep -F 'cannot render all form cells at width one' "$tmp/scroll/incompatible.log"
cc -std=c17 -Wall -Wextra -Wpedantic -Werror -DIDE_TUI_SCROLL_FIXTURE \
    -I"$tmp/scroll" tests/designer-tui-state.c -o "$tmp/state-scroll"
"$tmp/state-scroll"
"$tmp/pty-test" "$tmp/scroll/form" scroll
# The actual generated static table must retain columns, accents and
# padding independently of the terminal locale in --dump mode.
# shellcheck disable=SC2046
cc -std=c17 -Wall -Wextra -Wpedantic -Werror $(pkg-config --cflags ncursesw) \
    "$tmp/table/form.c" -o "$tmp/table/form" $(pkg-config --libs ncursesw)
LC_ALL=C "$tmp/table/form" --dump > "$tmp/table/actual.txt"
cmp "$tmp/table/form.txt" "$tmp/table/actual.txt"
echo STANDALONE_TUI_TABLE_OK
