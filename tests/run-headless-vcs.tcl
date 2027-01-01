# SPDX-License-Identifier: Apache-2.0
# Execute the full native Make-built VCS inventory using the same case
# selector and external deadline as the existing macOS CMake VCS suite.
if {[llength $argv] != 1} {error "Usage: run-headless-vcs.tcl path-to-IDE"}
set binary [file normalize [lindex $argv 0]]
set source [file join [file dirname [file normalize [info script]]] gui-vcs-runner]
set ch [file tempfile work]
close $ch
file delete $work
file mkdir $work
try {
    exec cmake -S $source -B $work -DIDE_GUI_VCS_BINARY=$binary -DIDE_HEADLESS_VCS=ON >@stdout 2>@stderr
    exec ctest --test-dir $work --output-on-failure --verbose --no-tests=error >@stdout 2>@stderr
} finally {
    file delete -force -- $work
}
