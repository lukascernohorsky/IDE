# SPDX-License-Identifier: Apache-2.0
# Explicit argv-only process channel. No shell expansion, no AI access.
namespace eval ::ide::process {
    variable jobs {}
    variable serial 0
}
proc ::ide::process::validate {argv} {
    if {[llength $argv] < 1 || [llength $argv] > 128} {error "Invalid argument count"}
    set exe [lindex $argv 0]
    if {[file pathtype $exe] ne "absolute" || ![file isfile $exe] ||
        ![file executable $exe]} {error "Choose an absolute executable path"}
    if {$::tcl_platform(platform) eq "windows" &&
        [string tolower [file extension $exe]] ne ".exe"} {error "Choose a native .exe executable"}
    foreach arg $argv {
        # Tcl exec/open treats redirection and pipeline syntax specially even
        # inside a list. Refuse these tokens rather than claiming they are literal.
        if {[string length $arg] > 4096 || [regexp {[\x00\r\n]} $arg] ||
            $arg in {| |& &} || [regexp {^(<|>|2>)} $arg]} {
            error "Unsupported process argument"
        }
    }
    return $argv
}
proc ::ide::process::running {} {
    variable jobs
    return [dict size $jobs]
}
proc ::ide::process::start {argv cwd callback {interactive 0}} {
    variable jobs
    variable serial
    validate $argv
    if {[dict size $jobs] >= 4} {error "At most four processes may run at once"}
    set cwd [file normalize $cwd]
    if {![file isdirectory $cwd]} {error "Invalid working directory"}
    set old [pwd]
    # No event-loop entry while cwd is changed; restore immediately after spawn.
    try {
        cd $cwd
        set mode [expr {$interactive ? "r+" : "r"}]
        set pipeline [list | {*}$argv]
        if {!$interactive} {lappend pipeline << {}}
        lappend pipeline 2>@1
        set ch [open $pipeline $mode]
    } finally {cd $old}
    fconfigure $ch -blocking 0 -encoding utf-8 -translation lf -buffering none
    set id [incr serial]
    dict set jobs $id [dict create channel $ch callback $callback interactive $interactive]
    fileevent $ch readable [list ::ide::process::readable $id]
    return $id
}
proc ::ide::process::notify {callback type value} {
    # Only trusted internal callbacks are passed to this API.
    if {[catch {{*}$callback $type $value} message]} {puts stderr "Process callback failed"}
}
proc ::ide::process::finish {id reason} {
    variable jobs
    if {![dict exists $jobs $id]} {return}
    set job [dict get $jobs $id]
    set ch [dict get $job channel]
    dict unset jobs $id
    fileevent $ch readable {}
    # A nonblocking close avoids waiting for a child that closed its output
    # early. Its exit status may not be available: never report success.
    if {[catch {close $ch} message]} {set reason "Channel close failed: $message"}
    notify [dict get $job callback] ended $reason
}
proc ::ide::process::readable {id} {
    variable jobs
    if {![dict exists $jobs $id]} {return}
    set job [dict get $jobs $id]
    set ch [dict get $job channel]
    if {[catch {read $ch 4096} data]} {finish $id "Read failed"; return}
    if {$data ne {}} {notify [dict get $job callback] output $data}
    if {[dict exists $jobs $id] && [eof $ch]} {finish $id "Output ended; exit status unverified"}
}
proc ::ide::process::send {id line} {
    variable jobs
    if {![dict exists $jobs $id] || ![dict get $jobs $id interactive]} {error "No interactive process"}
    if {[string length $line] > 4096 || [regexp {[\x00\r\n]} $line]} {error "Invalid input line"}
    set ch [dict get $jobs $id channel]
    if {[chan pending output $ch] > 16384} {error "Process input buffer is full"}
    puts $ch $line
}
proc ::ide::process::eof_input {id} {
    variable jobs
    if {![dict exists $jobs $id] || ![dict get $jobs $id interactive]} {error "No interactive process"}
    set ch [dict get $jobs $id channel]
    chan close $ch write
    dict set jobs $id interactive 0
}
