# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::diagnostics {}
proc ::ide::diagnostics::number {s} {
    if {![regexp {^[0-9]+$} $s] || [string length $s] > 9} {return {}}
    return [string trimleft $s 0]
}
proc ::ide::diagnostics::parse_line {line} {
    set line [string trimright $line \r]
    if {[string length $line] > 4096 || [regexp {[\x00-\x08\x0b-\x1f\x7f]} $line]} {return {}}
    # Plain diagnostic syntax only. ANSI escape/control lines are not parsed.
    if {[regexp {^(.+?):([0-9]+):([0-9]+):[ \t]*(fatal error|error|warning|note):[ \t]*(.*)$} $line -> path row col severity message]} {
    } elseif {[regexp {^(.+?):([0-9]+):[ \t]*(fatal error|error|warning|note):[ \t]*(.*)$} $line -> path row severity message]} {
        set col {}
    } elseif {[regexp {^(.+)\(([0-9]+)(?:,([0-9]+))?\):[ \t]*(fatal error|error|warning|note)(?:[ \t]+[A-Za-z][A-Za-z0-9]*[0-9]+)?:[ \t]*(.*)$} $line -> path row col severity message]} {
    } else {return {}}
    set row [number $row]
    if {$row eq {} || [string length $path] > 1024 || [regexp {[\x00-\x1f\x7f]} $path]} {return {}}
    if {$col ne {}} {set col [number $col]; if {$col eq {}} {return {}}}
    return [dict create path $path line $row column $col severity $severity message $message]
}
# Bounded suffix of the latest task, dropping partial leading lines even
# when the remainder of an oversized line arrives in later chunks.
proc ::ide::diagnostics::append_log {state chunk {limit 65536}} {
    if {[dict get $state dropping]} {
        set newline [string first "\n" $chunk]
        if {$newline < 0} {return $state}
        set chunk [string range $chunk [expr {$newline+1}] end]
        dict set state dropping 0
    }
    set combined "[dict get $state text]$chunk"
    set start [expr {[string length $combined]-$limit}]
    if {$start <= 0} {dict set state text $combined; return $state}
    dict set state truncated 1
    if {[string index $combined [expr {$start-1}]] ne "\n"} {
        set newline [string first "\n" $combined $start]
        if {$newline < 0} {dict set state text {}; dict set state dropping 1; return $state}
        set start [expr {$newline+1}]
    }
    dict set state text [string range $combined $start end]
    return $state
}
proc ::ide::diagnostics::parse {log complete {limit 200}} {
    set lines [split $log \n]
    if {!$complete} {set lines [lrange $lines 0 end-1]}
    set entries {}; set count 0
    foreach line $lines {
        set entry [parse_line $line]
        if {$entry eq {}} {continue}
        incr count
        if {[llength $entries] < $limit} {lappend entries $entry}
    }
    return [dict create entries $entries count $count]
}
# Convert a literal diagnostic path into workspace components. Do not
# normalize traversal or links away before the existing component guard.
proc ::ide::diagnostics::parts {root path} {
    if {[file pathtype $root] ne "absolute" || $path eq {} || [regexp {[\x00-\x1f\x7f]} $path]} {error "Invalid diagnostic path"}
    set parts [file split $path]
    switch -- [file pathtype $path] {
        absolute {
            set base [file split $root]
            set n [llength $base]
            if {[lrange $parts 0 [expr {$n-1}]] ne $base} {error "Diagnostic path is outside the project"}
            set parts [lrange $parts $n end]
        }
        relative {while {[lindex $parts 0] eq "."} {set parts [lrange $parts 1 end]}}
        default {error "Unsupported diagnostic path"}
    }
    if {$parts eq {}} {error "Invalid diagnostic path"}
    foreach part $parts {if {[string tolower $part] in {{} . .. .git bitkeeper sccs}} {error "Invalid diagnostic path"}}
    return $parts
}
proc ::ide::diagnostics::resolve {root path} {
    return [::ide::quickopen::resolve $root [parts $root $path]]
}
