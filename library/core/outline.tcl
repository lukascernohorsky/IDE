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

# Bounded lexical project index. Existing live editors take precedence;
# liveReader receives the path and remaining character allowance and returns
# either an exact {tab ... text ...} snapshot or {} for an unopened file.
# The callback must check its size before copying widget text.
proc ::ide::outline::project_scan {root {liveReader {}}} {
    set index [::ide::quickopen::scan $root]
    set skipped [dict get $index skipped]
    set limited [dict get $index truncated]
    set rows {}; set snapshots {}; set attempts 0; set scanned 0; set total 0
    foreach entry [dict get $index paths] {
        lassign $entry display parts
        set mode [mode [lindex $parts end]]
        if {$mode eq "none"} {continue}
        if {$attempts >= 100 || [llength $rows] >= 500 || $total >= 2097152} {
            set limited 1; break
        }
        incr attempts
        if {[catch {::ide::quickopen::resolve $root $parts} path]} {incr skipped; continue}
        set remaining [expr {2097152-$total}]
        set snapshot {}
        if {$liveReader ne {}} {
            if {[catch {{*}$liveReader $path [expr {min(262144,$remaining)}]} snapshot]} {
                incr skipped; set limited 1; continue
            }
        }
        if {$snapshot ne {}} {
            set text [dict get $snapshot text]
            set size [string length $text]
            if {$size > 262144 || $size > $remaining} {incr skipped; set limited 1; continue}
            incr total $size
            dict set snapshot source live
        } else {
            if {[catch {file size $path} size]} {incr skipped; continue}
            if {$size > 262144 || $size+1 > $remaining} {incr skipped; set limited 1; continue}
            # Charge the entire bounded attempted read plus growth sentinel,
            # even if decoding or a concurrent size change fails.
            incr total [expr {$size+1}]
            if {[catch {::ide::search::read_file $path $size} doc] ||
                [string length [dict get $doc original]] != $size} {incr skipped; continue}
            set text [dict get $doc text]
            set snapshot [dict create source saved doc $doc]
        }
        if {[catch {scan $text $mode [expr {500-[llength $rows]}]} result]} {incr skipped; continue}
        incr scanned
        set entries [dict get $result rows]
        if {[llength $entries]} {
            dict set snapshot parts $parts
            dict set snapshots $path $snapshot
            foreach row $entries {
                lassign $row line kind name
                lappend rows [list $path $display [dict get $snapshot source] $line $kind $name]
            }
        }
        if {[dict get $result count] > [llength $entries]} {set limited 1; break}
    }
    return [dict create rows $rows snapshots $snapshots scanned $scanned attempted $attempts \
        charged $total skipped $skipped truncated $limited]
}
proc ::ide::outline::project_filter {rows query} {
    if {[llength $rows] > 500 || [string length $query] > 256 || [regexp {[\x00\r\n]} $query]} {
        error "Enter a single-line symbol filter (up to 256 characters)."
    }
    set term [string tolower $query]
    set visible {}
    foreach row $rows {
        lassign $row path display source line kind name
        foreach field [list $display $source $kind $name] {
            if {$term eq {} || [string first $term [string tolower $field]] >= 0} {
                lappend visible $row; break
            }
        }
    }
    return $visible
}
# Always resolve the original components. A saved result is reopened only
# from the identical bounded bytes reviewed by the index; a live result is
# valid only while the same editor identity and exact text survive.
proc ::ide::outline::project_current {root path snapshot live} {
    if {[::ide::quickopen::resolve $root [dict get $snapshot parts]] ne $path} {error "Symbol source changed"}
    if {[dict get $snapshot source] eq "live"} {
        if {$live eq {} || [dict get $live tab] ne [dict get $snapshot tab] ||
            [dict get $live text] ne [dict get $snapshot text]} {error "Live symbol source changed"}
        return {}
    }
    set old [dict get $snapshot doc]
    set doc [::ide::search::read_file $path [string length [dict get $old original]]]
    if {[dict get $doc original] ne [dict get $old original] ||
        ($live ne {} && [dict get $live text] ne [dict get $doc text])} {error "Saved symbol source changed"}
    return $doc
}
