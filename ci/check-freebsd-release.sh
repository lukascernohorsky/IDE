#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Qualify the actual running kernel and installed userland, not only the
# VM action's requested image. Accept eligible STABLE/CURRENT/BETA/RC without
# relabeling them as RELEASE evidence.
set -eu

check_release()
{
    label=$1
    version=$2
    printf 'FreeBSD %s: %s\n' "$label" "$version"
    if ! printf '%s\n' "$version" | awk '
        NR == 1 && $0 ~ /^[1-9][0-9]*\.(0|[1-9][0-9]*)-(RELEASE(-p(0|[1-9][0-9]*))?|STABLE|CURRENT|BETA[1-9][0-9]*|RC[1-9][0-9]*)$/ {
            split($0, parts, /[.-]/)
            major = parts[1] + 0
            minor = parts[2] + 0
            valid = (major > 15 || (major == 15 && minor >= 2))
        }
        END { exit !(NR == 1 && valid) }
    '; then
        printf 'FreeBSD %s must be 15.2 or newer (RELEASE, STABLE, CURRENT, BETA or RC).\n' "$label" >&2
        return 1
    fi
}

kernel=$(freebsd-version -r)
check_release kernel "$kernel"
userland=$(freebsd-version -u)
check_release userland "$userland"
