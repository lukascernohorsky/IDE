#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# External diagnostics for the isolated native macOS VCS test. The 30s
# delay only triggers a sample; CTest's existing 180s still decides timeout.
# Never sample arbitrary processes: verify the exact test-child relationship.
if [ "$#" -eq 0 ]; then
    echo "Missing native VCS executable" >&2
    exit 2
fi
if [ ! -x /usr/bin/sample ]; then
    echo "VCS diagnostic: native sample utility unavailable" >&2
    exec "$@"
fi
owner=$$
"$@" &
ide=$!
is_child() {
    parent="$(ps -p "$1" -o ppid= 2>/dev/null | tr -d '[:space:]')"
    [ "$parent" = "$2" ]
}
sample_child() {
    if ! is_child "$1" "$2"; then
        return
    fi
    sample_file="./ide-vcs-sample-$1.txt"
    sample_log="./ide-vcs-sample-$1.log"
    echo "VCS diagnostic: sampling owned process $1 (parent $2)" >&2
    ps -p "$1" -o pid=,ppid=,stat=,comm= >&2
    # Stack sampling is diagnostic only. Failure cannot pass or fail the
    # functional assertion on its own. Leave reports in the case directory.
    if /usr/bin/sample "$1" 1 1 -file "$sample_file" >"$sample_log" 2>&1; then
        cat "$sample_file" >&2
    else
        cat "$sample_log" >&2
        echo "VCS diagnostic: sample failed for process $1" >&2
    fi
}
(
    # Do not keep CTest output pipe open if the actual test finishes first.
    sleep 30 >/dev/null 2>&1
    if is_child "$ide" "$owner"; then
        echo "VCS diagnostic: case still active after 30 seconds" >&2
        sample_child "$ide" "$owner"
        # Include only immediate children of the owned IDE process. A
        # pre-exec fork child may still have the executable name 'ide'.
        for child in $(ps -axo pid=,ppid= | awk -v p="$ide" '$2 == p {print $1}'); do
            if is_child "$ide" "$owner"; then
                sample_child "$child" "$ide"
            fi
        done
    fi
) &
watch=$!
stop_watch() {
    if is_child "$watch" "$owner"; then
        kill "$watch" 2>/dev/null || true
        wait "$watch" 2>/dev/null || true
    fi
}
interrupt() {
    stop_watch
    if is_child "$ide" "$owner"; then
        kill "$ide" 2>/dev/null || true
    fi
    exit 1
}
trap interrupt HUP INT TERM
wait "$ide"
result=$?
stop_watch
exit "$result"
