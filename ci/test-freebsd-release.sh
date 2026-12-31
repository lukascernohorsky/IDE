#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Exercise the exact gate with deterministic version output on any test host.
# This does not claim that a real FreeBSD guest is available or booted.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/ide-freebsd-gate.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
cat > "$tmp/freebsd-version" <<'STUB'
#!/bin/sh
case "$1" in
    -r) [ "$TEST_KERNEL" != __ERROR__ ] || exit 7; printf '%s\n' "$TEST_KERNEL";;
    -u) [ "$TEST_USERLAND" != __ERROR__ ] || exit 7; printf '%s\n' "$TEST_USERLAND";;
    *) exit 2;;
esac
STUB
chmod +x "$tmp/freebsd-version"
PATH="$tmp:$PATH"
export PATH
count=0
expect()
{
    expected=$1
    TEST_KERNEL=$2
    TEST_USERLAND=$3
    export TEST_KERNEL TEST_USERLAND
    if sh "$root/check-freebsd-release.sh" >"$tmp/output" 2>&1; then
        actual=pass
    else
        actual=fail
    fi
    if [ "$actual" != "$expected" ]; then
        printf 'Expected %s for %s / %s, got %s\n' "$expected" "$TEST_KERNEL" "$TEST_USERLAND" "$actual" >&2
        cat "$tmp/output" >&2
        exit 1
    fi
    count=$((count+1))
}
expect pass 15.2-RELEASE 15.2-RELEASE
expect pass 15.2-RELEASE-p1 15.2-RELEASE-p2
expect pass 15.10-RELEASE 16.0-RELEASE
expect fail 15.1-RELEASE 15.2-RELEASE
expect fail 15.2-RELEASE 15.1-RELEASE-p99
expect fail 14.9-RELEASE 16.0-RELEASE
expect pass 15.2-STABLE 15.2-RELEASE
expect pass 15.2-RELEASE 16.0-CURRENT
expect pass 15.2-STABLE 15.2-STABLE
expect pass 16.0-CURRENT 16.0-CURRENT
expect pass 15.10-STABLE 15.2-CURRENT
expect fail 15.1-STABLE 16.0-CURRENT
expect fail 16.0-CURRENT 15.1-STABLE
expect fail 15.2-STABLE-p1 15.2-RELEASE
expect fail 15.2-RELEASE 16.0-CURRENT-p1
expect pass 15.2-BETA1 15.2-RELEASE
expect pass 15.2-RELEASE 16.0-RC1
expect pass 15.2-BETA1 15.2-RC1
expect pass 16.0-RC2 16.0-BETA10
expect fail 15.1-BETA9 16.0-RC1
expect fail 16.0-BETA2 15.1-RC9
expect fail 15.2-BETA 15.2-RELEASE
expect fail 15.2-RELEASE 15.2-RC0
expect fail 15.2-BETA01 15.2-RELEASE
expect fail 15.2-RELEASE 15.2-RC1-p1
expect fail 15.2-RELEASEfoo 15.2-RELEASE
expect fail 15.02-RELEASE 15.2-RELEASE
expect fail "" 15.2-RELEASE
expect fail 15.2-RELEASE ""
expect fail __ERROR__ 15.2-RELEASE
expect fail 15.2-RELEASE __ERROR__
expect fail "$(printf '15.2-RELEASE\n15.1-RELEASE')" 15.2-RELEASE
printf 'FreeBSD release gate: %s/%s fixtures passed\n' "$count" "$count"
