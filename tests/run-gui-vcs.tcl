# SPDX-License-Identifier: Apache-2.0
# Run the complete GUI VCS inventory in separate real IDE processes.
# CTest can interrupt a blocked process even when its Tcl event loop cannot.
if {[llength $argv] != 1} {error "Usage: run-gui-vcs.tcl path-to-IDE"}
set binary [file normalize [lindex $argv 0]]
set source [file join [file dirname [file normalize [info script]]] gui-vcs-runner]
set ch [file tempfile work]
close $ch
file delete $work
file mkdir $work
try {
    exec cmake -S $source -B $work -DIDE_GUI_VCS_BINARY=$binary >@stdout 2>@stderr
    exec ctest --test-dir $work --output-on-failure --verbose --no-tests=error >@stdout 2>@stderr
} finally {
    file delete -force -- $work
}
