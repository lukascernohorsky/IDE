#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Test entry point only; building and installing the IDE do not require
# qualifying a host as a FreeBSD test environment.
set -eu
host=$(uname -s)
if [ "$host" = FreeBSD ]; then
    root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
    exec sh "$root/check-freebsd-release.sh"
fi
