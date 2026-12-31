# SPDX-License-Identifier: Apache-2.0
# Execute the actual three window modes and two ordinary command-line file tabs.
if {[llength $argv] != 1} {error "Usage: run-gui-profiles.tcl path-to-IDE"}
set exe [file normalize [lindex $argv 0]]
set fixture [file join [file dirname [file normalize [info script]]] gui-profiles.test]
set ch [file tempfile tmp]
close $ch
file delete $tmp
file mkdir $tmp
set prior [pwd]
set savedEnv [expr {[info exists ::env(IDE_TEST_PROFILE_EXPECT)] ? [list $::env(IDE_TEST_PROFILE_EXPECT)] : {}}]
try {
    cd $tmp
    set ch [open ./-literal\ file.txt wb]
    try {puts -nonewline $ch [binary format H* efbbbf66697273740d0a]} finally {close $ch}
    set ch [open {second file.c} w]
    try {puts $ch {int value = 42;}} finally {close $ch}
    foreach mode {notepad editor ide} {
        set ::env(IDE_TEST_PROFILE_EXPECT) $mode
        puts "Qualifying actual GUI mode $mode"
        exec $exe --mode=$mode --script $fixture -- {-literal file.txt} {second file.c} {-literal file.txt} >@stdout 2>@stderr
    }
} finally {
    cd $prior
    file delete -force $tmp
    if {[llength $savedEnv]} {set ::env(IDE_TEST_PROFILE_EXPECT) [lindex $savedEnv 0]
    } else {unset -nocomplain ::env(IDE_TEST_PROFILE_EXPECT)}
}
