#!/usr/bin/env tclsh
# GCC .su reports for the actual IDE CMake target (Linux, AI off).
# A frame budget is not a bound on a recursive call chain or thread stack.
if {$argc != 2} {
    puts stderr "usage: check-stack-usage.tcl BUILD_DIRECTORY FRAME_BUDGET_BYTES"
    exit 2
}
lassign $argv build budget
if {![string is entier -strict $budget] || $budget < 1} {
    puts stderr "invalid frame budget"
    exit 2
}
set files [lsort [glob -nocomplain -types f -directory [file join $build CMakeFiles ide.dir src] *.su]]
# These are the current production Linux AI-off C translation units.
# Additional production reports are checked as well.
foreach unit {main fs_create designer_json json process_bridge process_posix} {
    if {[lsearch -exact $files [file join $build CMakeFiles ide.dir src $unit.c.su]] < 0} {
        puts stderr "missing production stack report: $unit"
        exit 1
    }
}
set count 0
set largest 0
set failures 0
puts "source/function\tbytes\tclassification"
foreach file $files {
    set fd [open $file r]
    set rows 0
    while {[gets $fd line] >= 0} {
        set fields [split $line \t]
        if {[llength $fields] != 3} {
            incr failures
            puts stderr "invalid stack report row in [file tail $file]"
            continue
        }
        lassign $fields location bytes kind
        if {$location eq "" || ![string is entier -strict $bytes] || $bytes < 0 ||
            $kind ni {static dynamic,bounded}} {
            incr failures
            puts stderr "unbounded or invalid stack report in [file tail $file]"
            continue
        }
        # The first column is a compiler-generated source location.
        # Remove the build host's absolute source directory from the report.
        puts "[file tail $location]\t$bytes\t$kind"
        incr rows
        incr count
        set largest [expr {max($largest,$bytes)}]
        if {$bytes > $budget} {
            incr failures
            puts stderr "frame budget exceeded: [file tail $location] ($bytes > $budget)"
        }
    }
    close $fd
    if {!$rows} {
        incr failures
        puts stderr "empty production stack report: [file tail $file]"
    }
}
puts "Stack records: $count; maximum frame: $largest bytes; budget: $budget bytes"
if {$failures || !$count} { exit 1 }
