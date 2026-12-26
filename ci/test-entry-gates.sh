#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Model the actual Make check recipe and CTest fixture on any POSIX test
# host. Only a disposable copy is forced into deliberately rejecting
# policy. This is not a FreeBSD version or native FreeBSD result.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/ide-entry-gates.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
trap 'exit 1' HUP INT TERM
mkdir -p "$work/make/ci" "$work/make/src" "$work/make/library" "$work/make/native-build" "$work/cmake/ci"
cat > "$work/reject.sh" <<'MODEL'
#!/bin/sh
echo "MODEL gate rejected" >&2
exit 23
MODEL
cp "$work/reject.sh" "$work/make/ci/check-freebsd-release.sh"
cp "$work/reject.sh" "$work/cmake/ci/check-freebsd-release.sh"
cp "$root/Makefile.native" "$work/make/Makefile.native"
sed 's/if \[ "$host" = FreeBSD \]; then/if true; then/' \
    "$root/ci/check-native-test-host.sh" > "$work/make/ci/check-native-test-host.sh"
grep -Fx 'if true; then' "$work/make/ci/check-native-test-host.sh" >/dev/null
cat > "$work/make/Makefile.config" <<'CONFIG'
CC = false
EXE_SUFFIX =
PLATFORM_SOURCES = src/process_posix.c
CONFIG
cat "$work/make/Makefile.config" "$work/make/Makefile.native" > "$work/make/Makefile"
touch "$work/make/configure.tcl" "$work/make/src/main.c" "$work/make/src/process_bridge.c" \
    "$work/make/src/process_posix.c" "$work/make/src/stub.h"
cat > "$work/make/native-build/ide" <<'SENTINEL'
#!/bin/sh
echo "MODEL test entry executed"
exit 88
SENTINEL
chmod +x "$work/make/native-build/ide"
mk=${MAKE:-make}
"$mk" -C "$work/make" all > "$work/build.log" 2>&1 || { cat "$work/build.log"; exit 1; }
if "$mk" -C "$work/make" check > "$work/check.log" 2>&1; then
    echo "Make check unexpectedly succeeded with rejected policy" >&2; exit 1
fi
grep -F 'MODEL gate rejected' "$work/check.log" >/dev/null
if grep -F 'MODEL test entry executed' "$work/check.log"; then
    echo "Make executed a test after rejection" >&2; exit 1
fi
echo "PASS modeled Make build-only unaffected and check stopped before tests"
cp "$root/ci/freebsd-test-gate.cmake" "$work/cmake/ci/"
cat > "$work/cmake/CMakeLists.txt" <<'MODEL'
cmake_minimum_required(VERSION 3.20)
project(IDE_gate_model NONE)
include(CTest)
add_test(NAME first COMMAND "${CMAKE_COMMAND}" -E echo "MODEL test entry executed")
add_test(NAME second COMMAND "${CMAKE_COMMAND}" -E echo "MODEL test entry executed")
# Deliberately include the exact production fixture module on the model host.
include(ci/freebsd-test-gate.cmake)
MODEL
cm=${CMAKE:-cmake}
ct=${CTEST:-ctest}
"$cm" -S "$work/cmake" -B "$work/cmake-build" > "$work/cmake-config.log"
"$cm" --build "$work/cmake-build"
for selected in first second; do
    if "$ct" --test-dir "$work/cmake-build" -R "^$selected$" --output-on-failure > "$work/ctest.log" 2>&1; then
        echo "CTest unexpectedly succeeded with rejected policy" >&2; exit 1
    fi
    grep -F 'MODEL gate rejected' "$work/ctest.log" >/dev/null
    grep -E "$selected.*Not Run" "$work/ctest.log" >/dev/null
    if grep -F 'MODEL test entry executed' "$work/ctest.log"; then
        echo "CTest executed a test after rejection" >&2; exit 1
    fi
done
echo "PASS modeled CMake build-only unaffected and both selected CTest cases gated"
