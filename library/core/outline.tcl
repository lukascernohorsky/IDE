# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::outline {}
proc ::ide::outline::mode {path} {
    switch -nocase -- [file extension $path] {
        .md - .markdown {return markdown}
        .tcl - .tk {return tcl}
        .c - .h - .cc - .cpp - .cxx - .c++ - .hh - .hpp - .hxx - .h++ {return c}
        default {return none}
    }
}
proc ::ide::outline::markdown {text} {
    set rows {}; set line 0; set fence {}; set n 0
    foreach s [split $text \n] {
        incr line
        if {[regexp {^ {0,3}(`{3,}|~{3,})(.*)$} $s -> marker rest]} {
            set ch [string index $marker 0]
            if {$fence eq {}} {
                if {$ch ne "`" || [string first ` $rest] < 0} {set fence $ch; set n [string length $marker]; continue}
            } elseif {$ch eq $fence && [string length $marker] >= $n && [string trim $rest] eq {}} {set fence {}; continue}
        }
        if {$fence ne {}} {continue}
        if {[regexp {^ {0,3}(#{1,6})(?:[ \t]+|$)(.*)$} $s -> marker title]} {
            set title [string trim $title]
            regsub {[ \t]+#+[ \t]*$} $title {} title
            if {$title eq {} || [regexp {^#+$} $title]} {continue}
            lappend rows [list $line H[string length $marker] [string range $title 0 239]]
        }
    }
    return $rows
}
proc ::ide::outline::tcl_procs {text} {
    set rows {}; set line 0
    foreach s [split $text \n] {
        incr line
        if {[regexp {^[ \t]*proc[ \t]+([[:alnum:]_:.]+)[ \t]+\{} $s -> name] && [string length $name] <= 240} {lappend rows [list $line proc $name]}
    }
    return $rows
}
proc ::ide::outline::c_mask {text} {
    set chars [split $text {}]; set n [llength $chars]; set out {}
    for {set i 0} {$i < $n} {incr i} {
        set after [::ide::syntax::delimiter_c_skip $chars $i]
        if {$after > $i} {
            for {set j $i} {$j < $after} {incr j} {if {[lindex $chars $j] eq "\n"} {lappend out \n} else {lappend out { }}}
            set i [expr {$after-1}]
        } else {lappend out [lindex $chars $i]}
    }
    set lines {}; set directive 0
    foreach line [split [join $out {}] \n] {
        if {$directive || [regexp {^[ \t]*#} $line]} {
            set directive [expr {[string index $line end] eq "\\"}]; lappend lines {}
        } else {lappend lines $line}
    }
    return [join $lines \n]
}
proc ::ide::outline::c_header {header line} {
    if {![regexp -indices {^[ \t\n\r]*[A-Za-z_][A-Za-z0-9_ \t\n\r*]*[ \t\n\r*]+([A-Za-z_][A-Za-z0-9_]*)[ \t\n\r]*\(} $header match name]} {return {}}
    set label [string range $header {*}$name]
    if {$label in {if for while switch return sizeof alignof} || [string length $label]>240 || [regexp {\mtypedef\M} [string range $header 0 [lindex $name 0]]]} {return {}}
    set depth 1
    for {set i [expr {[lindex $match 1]+1}]} {$i < [string length $header]} {incr i} {
        set ch [string index $header $i]
        if {$ch eq "("} {incr depth} elseif {$ch eq ")"} {incr depth -1}
        if {!$depth} {break}
    }
    if {$depth || [string trim [string range $header [expr {$i+1}] end]] ne {}} {return {}}
    set row [expr {$line+[regexp -all {\n} [string range $header 0 [expr {[lindex $name 0]-1}]]]}]
    return [list $row function $label]
}
proc ::ide::outline::c_functions {text} {
    set rows {}; set line 1; set headerLine 1; set header {}; set depth 0; set overflow 0
    foreach ch [split [c_mask $text] {}] {
        if {$ch eq "\{"} {
            if {!$depth && !$overflow} {set entry [c_header $header $headerLine]; if {$entry ne {}} {lappend rows $entry}}
            incr depth; set header {}; set overflow 0
        } elseif {$ch eq "\}"} {
            if {$depth} {incr depth -1}; set header {}; set overflow 0; set headerLine $line
        } elseif {!$depth} {
            if {$ch eq ";"} {set header {}; set overflow 0; set headerLine $line} elseif {!$overflow} {
                append header $ch
                if {[string length $header] > 4096} {set header {}; set overflow 1}
            }
        }
        if {$ch eq "\n"} {incr line}
    }
    return $rows
}
proc ::ide::outline::scan {text mode {limit 500}} {
    if {[string length $text] > 262144} {error "Outline is limited to 262,144 characters."}
    if {![string is integer -strict $limit] || $limit < 1 || $limit > 500} {error "Invalid outline limit"}
    switch -- $mode {markdown {set rows [markdown $text]} tcl {set rows [tcl_procs $text]} c {set rows [c_functions $text]} none {set rows {}} default {error "Unknown outline mode"}}
    return [dict create count [llength $rows] rows [lrange $rows 0 [expr {$limit-1}]]]
}
proc ::ide::outline::filter {rows query} {
    if {[string length $query]>1024 || [regexp {[\x00\r\n]} $query]} {error "Enter a single-line filter (up to 1024 characters)."}
    # Tcl string first returns -1 for an empty needle; empty filter must show all rows.
    if {$query eq {}} {return $rows}
    set query [string tolower $query]; set result {}
    foreach row $rows {if {[string first $query [string tolower [join $row { }]]] >= 0} {lappend result $row}}
    return $result
}
