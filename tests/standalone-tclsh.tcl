# SPDX-License-Identifier: Apache-2.0
# Designer exports must run in a plain, separate Tcl interpreter, not IDE.
proc qaStandaloneTclsh {} {
    set version [info tclversion]
    set explicit [info exists ::env(IDE_TEST_TCLSH)]
    if {$explicit} {
        # CI supplies the actual shell used by the selected toolkit lane.
        # Treat its path as one argument even when it contains spaces.
        set candidates [list [list $::env(IDE_TEST_TCLSH)]]
    } else {
        set candidates {}
        foreach name [list tclsh$version tclsh] {
            set command [auto_execok $name]
            if {$command ne {} && $command ni $candidates} {lappend candidates $command}
        }
    }
    foreach command $candidates {
        if {[lindex $command 0] eq {}} {continue}
        # Probe the actual subprocess, not its filename. Do not select Tcl
        # from another toolkit lane or a GUI interpreter in place of tclsh.
        if {![catch {exec {*}$command << {puts [list [info tclversion] [llength [info commands tk]] ]}} proof]
                && $proof eq [list $version 0]} {
            return $command
        }
    }
    if {$explicit} {
        error "IDE_TEST_TCLSH must point to a plain Tcl $version shell"
    }
    error "standalone Tcl $version shell missing (tried tclsh$version and tclsh)"
}
