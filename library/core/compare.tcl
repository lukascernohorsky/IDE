# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::compare {
    variable maxBytes 1048576
    variable maxLines 10000
    variable maxCells 100000
}

# One-based logical positions refer to the unmodified normalized snapshots.
# Keep a final empty logical line (if present) distinct from no final newline.
proc ::ide::compare::lines {text} {
    variable maxLines
    variable maxBytes
    if {[string length $text] > $maxBytes ||
        [regexp -all {\n} $text] >= $maxLines} {
        error "Comparison is limited to 1 MiB and 10,000 logical lines per version."
    }
    if {$text eq {}} {return {}}
    return [split $text "\n"]
}

proc ::ide::compare::hunk {oldStart oldEnd newStart newEnd} {
    list [expr {$oldStart+1}] [expr {$oldEnd-$oldStart}] \
        [expr {$newStart+1}] [expr {$newEnd-$newStart}]
}

# A bounded exact line-level longest-common-subsequence comparison. Trim
# identical ends first, then compute only the changed middle. Oversized
# matrices are reported explicitly as one coarse differing region instead
# of claiming that its unchanged interior is known to have changed.
proc ::ide::compare::diff {before after} {
    variable maxCells
    set old [lines $before]
    set new [lines $after]
    set n [llength $old]
    set m [llength $new]
    set prefix 0
    while {$prefix < min($n,$m) &&
           [lindex $old $prefix] eq [lindex $new $prefix]} {
        incr prefix
    }
    while {$n > $prefix && $m > $prefix &&
           [lindex $old [expr {$n-1}]] eq [lindex $new [expr {$m-1}]]} {
        incr n -1
        incr m -1
    }
    set a [expr {$n-$prefix}]
    set b [expr {$m-$prefix}]
    if {!$a && !$b} {return [dict create hunks {} coarse 0]}
    if {!$a || !$b || ($a+1)*($b+1) > $maxCells} {
        return [dict create hunks [list [hunk $prefix $n $prefix $m]] \
            coarse [expr {$a && $b}]]
    }
    set next [lrepeat [expr {$b+1}] 0]
    set reverseRows [list $next]
    for {set i [expr {$n-1}]} {$i >= $prefix} {incr i -1} {
        set reverseRow {0}
        set right 0
        set oldLine [lindex $old $i]
        for {set j [expr {$b-1}]} {$j >= 0} {incr j -1} {
            if {$oldLine eq [lindex $new [expr {$j+$prefix}]]} {
                set right [expr {1+[lindex $next [expr {$j+1}]]}]
            } else {
                set right [expr {max($right,[lindex $next $j])}]
            }
            lappend reverseRow $right
        }
        set next [lreverse $reverseRow]
        lappend reverseRows $next
    }
    set table [lreverse $reverseRows]
    set hunks {}
    set i $prefix
    set j $prefix
    set start {}
    while {$i < $n || $j < $m} {
        if {$i < $n && $j < $m && [lindex $old $i] eq [lindex $new $j]} {
            if {$start ne {}} {
                lappend hunks [hunk [lindex $start 0] $i [lindex $start 1] $j]
                set start {}
            }
            incr i
            incr j
        } else {
            if {$start eq {}} {set start [list $i $j]}
            if {$i < $n && ($j == $m ||
                [lindex $table [expr {$i-$prefix+1}] [expr {$j-$prefix}]] >=
                [lindex $table [expr {$i-$prefix}] [expr {$j-$prefix+1}]])} {
                incr i
            } else {
                incr j
            }
        }
    }
    if {$start ne {}} {
        lappend hunks [hunk [lindex $start 0] $i [lindex $start 1] $j]
    }
    return [dict create hunks $hunks coarse 0]
}

# The baseline is the document's remembered original bytes, not whatever
# may currently exist on disk. Neither this helper nor the UI reads files.
proc ::ide::compare::snapshot {doc live} {
    variable maxBytes
    if {[dict get $doc path] eq {}} {error "Save this document before comparing."}
    set bytes [dict get $doc original]
    if {[string length $bytes] > $maxBytes || [string length $live] > $maxBytes} {
        error "Comparison is limited to 1 MiB and 10,000 logical lines per version."
    }
    set saved [::ide::document::decode $bytes]
    set before [dict get $saved text]
    # The normalized UTF-8 editor content also has a byte bound.
    if {[string length [encoding convertto utf-8 $live]] > $maxBytes} {
        error "Comparison is limited to 1 MiB and 10,000 logical lines per version."
    }
    return [dict merge [diff $before $live] [dict create before $before after $live \
        savedFormat [::ide::document::format_label $saved] \
        liveFormat [::ide::document::format_label $doc]]]
}
proc ::ide::compare::disk_snapshot {doc live bytes} {
    variable maxBytes
    if {[string length [dict get $doc original]] > $maxBytes} {
        error "Comparison is limited to 1 MiB and 10,000 logical lines per version."
    }
    set result [snapshot [dict replace $doc original $bytes] $live]
    dict set result diskBytes $bytes
    dict set result diskState [::ide::disk_review::classify [dict get $doc original] $bytes]
    return $result
}

# Compare canonical Tk logical index strings numerically, not lexically
# (e.g. 10.0 follows 2.0). Both fields use decimal scan.
proc ::ide::compare::position_order {a b} {
    if {[scan $a %d.%d al ac] != 2 || [scan $b %d.%d bl bc] != 2} {
        error "Invalid logical editor position."
    }
    if {$al != $bl} {return [expr {$al < $bl ? -1 : 1}]}
    return [expr {$ac == $bc ? 0 : ($ac < $bc ? -1 : 1)}]
}

# Anchors have already been clamped to real live editor positions. A
# deletion after the last live line may land at end-1c (nonzero column).
# Repeated/clamped anchors must not create no-op navigation steps.
proc ::ide::compare::change_target {anchors cursor direction} {
    if {$direction ni {next previous}} {error "Invalid change direction."}
    set anchors [lsort -unique -command ::ide::compare::position_order $anchors]
    if {![llength $anchors]} {return {}}
    set ordered $anchors
    if {$direction eq "previous"} {set ordered [lreverse $anchors]}
    set sign [expr {$direction eq "next" ? 1 : -1}]
    set chosen {}
    set wrapped 0
    foreach index $ordered {
        if {[position_order $index $cursor] == $sign} {
            set chosen $index
            break
        }
    }
    if {$chosen eq {}} {
        set chosen [lindex $ordered 0]
        if {[position_order $chosen $cursor] == 0} {return {}}
        set wrapped 1
    }
    return [dict create index $chosen ordinal [expr {1+[lsearch -exact $anchors $chosen]}] \
        count [llength $anchors] wrapped $wrapped]
}

# Derive one local Tk edit from an exact, displayed saved-snapshot hunk.
# Do not replace the entire document: prefix/suffix content, unrelated
# edits and their live text marks must survive. Logical ends require
# special care because Tk has an implicit sentinel newline.
proc ::ide::compare::revert_plan {snapshot h} {
    if {[dict get $snapshot coarse] || [lsearch -exact [dict get $snapshot hunks] $h] < 0} {
        error "Only an exact selected saved change can be reverted."
    }
    lassign $h os oc ns nc
    set old [lines [dict get $snapshot before]]
    set live [lines [dict get $snapshot after]]
    set op [expr {$os-1}]
    set np [expr {$ns-1}]
    set end [expr {$np+$nc}]
    if {$op < 0 || $np < 0 || $oc < 0 || $nc < 0 ||
        (!$oc && !$nc) || $op+$oc > [llength $old] || $end > [llength $live]} {
        error "Invalid saved change range."
    }
    set original [join [lrange $live $np [expr {$end-1}]] "\n"]
    set replacement [join [lrange $old $op [expr {$op+$oc-1}]] "\n"]
    if {$end < [llength $live]} {
        # The unchanged suffix begins at a surviving logical line.
        # Include the following real newline in a nonempty changed part.
        set start $ns.0
        set finish [expr {$end+1}].0
        if {$nc} {append original "\n"}
        if {$oc} {append replacement "\n"}
    } else {
        # At EOF the preceding newline belongs to the changed part.
        # A deletion after the last live line is an insertion at its end.
        set start [expr {$np ? "$np.end" : "1.0"}]
        set finish end-1c
        if {$np && $nc} {set original "\n$original"}
        if {$np && $oc} {set replacement "\n$replacement"}
    }
    return [dict create start $start finish $finish original $original replacement $replacement]
}
