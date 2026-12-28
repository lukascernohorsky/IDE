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
cc -std=c17 -Wall -Wextra -Wpedantic -Werror -D_DEFAULT_SOURCE=1 \
    tests/designer-tui-pty.c -o "$tmp/pty-test" -lutil
"$tmp/pty-test" "$tmp/form"
