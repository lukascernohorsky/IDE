# SPDX-License-Identifier: Apache-2.0
# Run in the real IDE executable with initialized Tk, not plain tclsh.
if {![info exists ::env(IDE_TEST_EXPECT_AI)] || $::env(IDE_TEST_EXPECT_AI) ni {on off}} {
    error "Expected explicit AI profile"
}
if {![info exists ::env(IDE_TEST_TCL_MAJOR)] || [lindex [split [info patchlevel] .] 0] ne $::env(IDE_TEST_TCL_MAJOR)} {
    error "Unexpected embedded Tcl major version"
}
set tk [package provide Tk]
if {$tk eq {} || [lrange [split $tk .] 0 1] ne [lrange [split [info patchlevel] .] 0 1]} {
    error "Actual Tk runtime does not match Tcl"
}
if {![info exists ::ide::ai_enabled] || [expr {$::ide::ai_enabled ? "on" : "off"}] ne $::env(IDE_TEST_EXPECT_AI)} {
    error "Actual IDE AI feature differs from selected profile"
}
puts [list IDE_ACTUAL_RUNTIME os $::tcl_platform(os) machine $::tcl_platform(machine) tcl [info patchlevel] tk $tk ai $::env(IDE_TEST_EXPECT_AI) exe [info nameofexecutable]]
after 0 {destroy .}
