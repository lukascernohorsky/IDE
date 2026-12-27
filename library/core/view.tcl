# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::view {}

# Tk uses positive point sizes and negative pixel sizes. Keep the original
# units, allow unusual platform defaults, and reset to the exact baseline.
proc ::ide::view::editor_font_size {current baseline action} {
    if {$baseline == 0} {error "Editor font baseline must be nonzero"}
    if {$action eq "reset"} {return $baseline}
    set magnitude [expr {abs($baseline)}]
    set sign [expr {$baseline < 0 ? -1 : 1}]
    set low [expr {min($magnitude, $sign < 0 ? 10 : 8)}]
    set high [expr {max($magnitude, $sign < 0 ? 64 : 40)}]
    switch -- $action {
        larger {set delta 2}
        smaller {set delta -2}
        default {error "Unknown editor font action"}
    }
    return [expr {$sign * max($low, min($high, abs($current) + $delta))}]
}

# Return only visible logical-line baselines. When scrolling into a wrapped
# continuation, the first logical line's initial display row may be absent.
# Its number is omitted; subsequent invisible rows terminate the scan.
proc ::ide::view::line_number_rows {first last height lineInfo} {
    set rows {}
    for {set line $first} {$line <= $last} {incr line} {
        set geometry [{*}$lineInfo $line]
        if {$geometry eq {}} {
            if {$line == $first} {continue}
            break
        }
        lassign $geometry x y width lineHeight baseline
        if {$y >= $height} {break}
        if {$y + $lineHeight > 0} {
            lappend rows [list $line [expr {$y + $baseline}]]
        }
    }
    return $rows
}

# Logical bookmark navigation: strict movement relative to the cursor line,
# wrapping at either end. Collapsed anchors on the same line count once.
proc ::ide::view::bookmark_target {lines current direction} {
    if {$direction ni {next previous}} {error "Unknown bookmark direction"}
    set lines [lsort -integer -unique $lines]
    if {![llength $lines]} {return {}}
    if {$direction eq "previous"} {set lines [lreverse $lines]}
    foreach line $lines {
        if {($direction eq "next" && $line > $current) ||
            ($direction eq "previous" && $line < $current)} {return $line}
    }
    return [lindex $lines 0]
}

# Snapshot logical bookmark groups by line, keeping private Tk mark names
# as identities. Multiple anchors may collapse onto a surviving line.
proc ::ide::view::bookmark_groups {anchors} {
    set byLine {}
    foreach anchor $anchors {
        lassign $anchor mark line
        dict lappend byLine $line $mark
    }
    set groups {}
    foreach line [lsort -integer [dict keys $byLine]] {
        lappend groups [dict create line $line marks [lsort -dictionary -unique [dict get $byLine $line]]]
    }
    return $groups
}
proc ::ide::view::bookmark_resolve {captured anchors} {
    set lines {}
    foreach anchor $anchors {
        lassign $anchor mark line
        if {$mark in $captured} {lappend lines $line}
    }
    set lines [lsort -integer -unique $lines]
    if {[llength $lines] != 1} {return {}}
    return [lindex $lines 0]
}
proc ::ide::view::bookmark_filter {entries query} {
    if {[string length $query] > 1024 || [regexp {[\x00\r\n]} $query]} {
        error "Enter a single-line bookmark filter (up to 1024 characters)."
    }
    set term [string tolower $query]
    set rows {}
    set total 0
    foreach entry $entries {
        set matched 0
        foreach key {title path excerpt} {
            if {$term eq {} || [string first $term [string tolower [dict get $entry $key]]] >= 0} {
                set matched 1
                break
            }
        }
        if {!$matched} {continue}
        incr total
        if {$total <= 500} {lappend rows $entry}
    }
    return [dict create rows $rows matches $total limited [expr {$total > 500}]]
}

# A closed-file history contains paths and logical cursors only. Never retain
# document text, undo records, bookmarks, or discarded changes. Path
# comparison is exact (including numeric-looking filenames).
proc ::ide::view::closed_forget {history path} {
    set result {}
    foreach entry $history {
        if {[dict get $entry path] ne $path} {lappend result $entry}
    }
    return $result
}
proc ::ide::view::closed_remember {history path cursor} {
    if {$path eq {}} {return $history}
    set entry [dict create path $path cursor $cursor]
    return [lrange [linsert [closed_forget $history $path] 0 $entry] 0 31]
}
proc ::ide::view::closed_find {history path} {
    foreach entry $history {
        if {[dict get $entry path] eq $path} {return $entry}
    }
    return {}
}

# Keep only live notebook identities, most recently activated first. This
# is a session view operation: no file path or editor text is retained.
proc ::ide::view::editor_history {history live current} {
    set result {}
    if {$current in $live} {lappend result $current}
    foreach tab $history {
        if {$tab in $live && $tab ni $result} {lappend result $tab}
    }
    return $result
}
proc ::ide::view::editor_previous {history live current} {
    return [lindex [editor_history $history $live $current] 1]
}

# Entries are dicts of tab identity, title and full path. Retain notebook
# order and match literally, even numeric or glob-looking filenames.
proc ::ide::view::editor_filter {entries query} {
    if {[string length $query] > 1024 || [regexp {[\x00\r\n]} $query]} {
        error "Enter a single-line tab title or path (up to 1024 characters)."
    }
    set term [string tolower $query]
    set result {}
    foreach entry $entries {
        if {$term eq {} ||
            [string first $term [string tolower [dict get $entry title]]] >= 0 ||
            [string first $term [string tolower [dict get $entry path]]] >= 0} {
            lappend result $entry
        }
    }
    return $result
}

# Session-only explicit navigation points, not editor MRU history. Store
# live tab identities and canonical logical text indices, never file paths.
proc ::ide::view::trail_empty {} {
    return [dict create back {} forward {}]
}
proc ::ide::view::trail_push {stack point} {
    if {$point eq {} || [lindex $stack end] eq $point} {return $stack}
    return [lrange [linsert $stack end $point] end-63 end]
}
proc ::ide::view::trail_record {state before after} {
    if {$before eq {} || $after eq {} || $before eq $after} {return $state}
    dict set state back [trail_push [dict get $state back] $before]
    dict set state forward {}
    return $state
}
proc ::ide::view::trail_forget {state tab} {
    foreach direction {back forward} {
        set keep {}
        foreach point [dict get $state $direction] {
            if {[lindex $point 0] ne $tab} {lappend keep $point}
        }
        dict set state $direction $keep
    }
    return $state
}
# The UI supplies a resolver that rejects a closed identity and clamps a
# remembered logical location in its live widget. Skip invalid and same-
# position entries without manufacturing history or losing the other stack.
proc ::ide::view::trail_move {state current direction resolve} {
    if {$direction ni {back forward}} {error "Unknown navigation direction"}
    set opposite [expr {$direction eq "back" ? "forward" : "back"}]
    set stack [dict get $state $direction]
    while {[llength $stack]} {
        set point [lindex $stack end]
        set stack [lrange $stack 0 end-1]
        set target [{*}$resolve $point]
        if {$target eq {} || $target eq $current} {continue}
        dict set state $direction $stack
        dict set state $opposite [trail_push [dict get $state $opposite] $current]
        return [list $state $target]
    }
    dict set state $direction {}
    return [list $state {}]
}

# Pinned tabs are live widget identities, never document paths or persisted data.
proc ::ide::view::tab_pins {tabs pinned} {
    set live {}
    foreach tab $tabs {if {$tab in $pinned} {lappend live $tab}}
    return $live
}
proc ::ide::view::tab_pin_toggle {tabs pinned tab} {
    set pinned [tab_pins $tabs $pinned]
    if {$tab ni $tabs} {return [dict create order $tabs pinned $pinned changed 0]}
    set pin [expr {$tab ni $pinned}]
    set left {}; set right {}
    foreach other $tabs {
        if {$other eq $tab} {continue}
        if {$other in $pinned} {lappend left $other} else {lappend right $other}
    }
    set order [list {*}$left $tab {*}$right]
    if {$pin} {lappend left $tab}
    return [dict create order $order pinned $left changed 1]
}
proc ::ide::view::tab_drag_allowed {tabs pinned from to} {
    expr {$from ne $to && $from in $tabs && $to in $tabs && ($from in $pinned) == ($to in $pinned)}
}
proc ::ide::view::tab_close_targets {tabs pinned mode {source {}}} {
    if {$mode ni {others right unpinned all}} {error "Unknown tab close scope"}
    if {$mode in {others right} && $source ni $tabs} {return {}}
    set result {}; set sourceIndex [lsearch -exact $tabs $source]; set index 0
    foreach tab $tabs {
        set include 1
        switch -- $mode {
            others {set include [expr {$tab ne $source}]}
            right {set include [expr {$index > $sourceIndex}]}
        }
        if {$include && ($mode eq "all" || $tab ni $pinned)} {lappend result $tab}
        incr index
    }
    return $result
}
# Only an explicitly named, unmodified buffer matching its remembered
# saved text is eligible for the non-discarding cleanup command.
proc ::ide::view::tab_saved_clean {doc dirty text} {
    if {$dirty || ![dict exists $doc path] || [dict get $doc path] eq {} ||
        ![dict exists $doc original]} {return 0}
    # original is the actual encoded disk snapshot, not normalized text.
    if {[catch {::ide::document::decode [dict get $doc original]} saved]} {return 0}
    return [expr {[dict get $saved text] eq $text}]
}
proc ::ide::view::tab_pin_conflict {targets pinned} {
    foreach tab $targets {if {$tab in $pinned} {return $tab}}
    return {}
}

# Bounded statistics for a normalized live editor snapshot, never the disk.
# Counts are Tcl logical characters, whitespace-delimited tokens, and UTF-8
# bytes of the normalized text (not the encoded on-disk representation).
proc ::ide::view::document_statistics {text} {
    set chars [string length $text]
    if {$chars > 262144} {error "Statistics are limited to 262,144 characters."}
    set rows [split $text "\n"]
    if {$text eq {}} {set rows [list {}]}
    set blank 0
    set trailing 0
    set longest 0
    foreach row $rows {
        if {[string trim $row " \t"] eq {}} {incr blank}
        if {[regexp {[ \t]$} $row]} {incr trailing}
        set longest [expr {max($longest, [string length $row])}]
    }
    return [dict create characters $chars utf8 [string length [encoding convertto utf-8 $text]] \
        lines [llength $rows] blank $blank trailing $trailing longest $longest \
        words [regexp -all {\S+} $text] final_newline [string match "*\n" $text]]
}

# Individual whitespace findings in logical character coordinates. This is
# a lexical review, not a syntax checker: mixed indentation and line length
# may be intentional. The returned list is capped without hiding the count.
proc ::ide::view::whitespace_review {text limit kind} {
    if {[string length $text] > 262144} {error "Review is limited to 262,144 characters."}
    if {$limit ni {80 100 120 160}} {error "Unsupported line length."}
    if {$kind ni {all trailing mixed long}} {error "Unsupported finding filter."}
    set rows {}; set count 0; set line 0
    foreach row [split $text "\n"] {
        incr line
        set found {}
        if {$kind in {all trailing} && [regexp -indices {[ \t]+$} $row trailing]} {
            lappend found [list $line [expr {[lindex $trailing 0]+1}] trailing "Trailing space/tab"]
        }
        if {$kind in {all mixed} && [regexp {^[ \t]+} $row leading] &&
            [string first " " $leading] >= 0 && [string first "\t" $leading] >= 0} {
            lappend found [list $line 1 mixed "Mixed leading space/tab"]
        }
        if {$kind in {all long} && [string length $row] > $limit} {
            lappend found [list $line [expr {$limit+1}] long "[string length $row] characters (limit $limit)"]
        }
        foreach finding $found {
            incr count
            if {[llength $rows] < 500} {lappend rows $finding}
        }
    }
    return [dict create rows $rows count $count]
}
