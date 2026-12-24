# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::search {}
proc ::ide::search::read_file {path} {
    if {[file type $path] ne "file"} {error "Not a regular file"}
    set c [open $path rb]
    try {set bytes [read $c 1048577]} finally {close $c}
    if {[string length $bytes] > 1048576} {error "File too large"}
    return [::ide::document::decode $bytes]
}
proc ::ide::search::matches {text needle} {
    if {$needle eq {}} {error "Search term is empty"}
    set n 0
    set from 0
    while {[set at [string first $needle $text $from]] >= 0} {
        incr n
        set from [expr {$at+[string length $needle]}]
    }
    return $n
}
proc ::ide::search::scan {root needle} {
    if {$needle eq {} || [string length $needle] > 1024} {error "Invalid search term"}
    set queue [list [list [file normalize $root] 0]]
    set hits {}
    set examined 0
    set truncated 0
    set skipped 0
    set stop 0
    while {[llength $queue]} {
        lassign [lindex $queue 0] dir depth
        set queue [lrange $queue 1 end]
        if {[catch {
            if {[file type $dir] ne "directory"} {error "Not a directory"}
            set names [glob -nocomplain -tails -directory $dir -- * .*]
        }]} {incr skipped; continue}
        foreach name [lsort -dictionary -unique $names] {
            if {$name in {. .. .git BitKeeper SCCS}} {continue}
            if {$examined >= 5000} {
                set truncated 1
                set stop 1
                break
            }
            incr examined
            set path [file join $dir $name]
            if {[catch {file type $path} kind]} {incr skipped; continue}
            if {$kind eq "directory"} {
                if {$depth < 24} {
                    lappend queue [list $path [expr {$depth+1}]]
                } else {set truncated 1}
                continue
            }
            if {$kind ne "file"} {incr skipped; continue}
            if {[catch {read_file $path} doc]} {incr skipped; continue}
            set text [dict get $doc text]
            set count [matches $text $needle]
            if {$count} {
                if {[llength $hits] >= 200} {
                    set truncated 1
                    set stop 1
                    break
                }
                lappend hits [dict create path $path count $count]
            }
        }
        if {$stop} {break}
    }
    return [dict create hits $hits examined $examined skipped $skipped truncated $truncated]
}
proc ::ide::search::replace_text {text needle replacement} {
    if {$needle eq {}} {error "Search term is empty"}
    return [string map [list $needle $replacement] $text]
}
