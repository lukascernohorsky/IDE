# SPDX-License-Identifier: Apache-2.0
# Presentation only: preserve the Git patch; align changed runs, not
# reconstructed files. A blank side represents a missing line, not content.
namespace eval ::ide::vcs {}
proc ::ide::vcs::diff_flush {rowsVar minusVar plusVar marksVar} {
    upvar 1 $rowsVar rows $minusVar minus $plusVar plus $marksVar marks
    for {set i 0} {$i < max([llength $minus],[llength $plus])} {incr i} {
        lassign [lindex $minus $i] ln left
        lassign [lindex $plus $i] rn right
        lappend rows [list change $ln $left $rn $right]
    }
    lappend rows {*}$marks
    set minus {}; set plus {}; set marks {}
}
proc ::ide::vcs::diff_sections {patch} {
    set result {}; set title {}; set rows {}; set hunks {}
    set minus {}; set plus {}; set marks {}; set inHunk 0; set previous {}
    set old 0; set new 0
    set lines [split [string trimright $patch \n] \n]
    # A byte-bounded patch can still contain hundreds of thousands of tiny
    # lines. Keep native Tk rendering bounded independently of byte count.
    if {[llength $lines]>16000} {error "Too many lines for the aligned view; use the raw patch or select a smaller file"}
    foreach line $lines {
        if {[regexp {^diff --(?:git|cc|combined) (.*)$} $line -> nextTitle]} {
            diff_flush rows minus plus marks
            if {$title ne {} || [llength $rows]} {lappend result [dict create title $title rows $rows hunks $hunks]}
            set title $nextTitle
            set rows {}; set hunks {}; set inHunk 0; set previous {}
        } elseif {[regexp {^@@ -([0-9]+)(?:,[0-9]+)? \+([0-9]+)(?:,[0-9]+)? @@} $line -> old new]} {
            diff_flush rows minus plus marks
            lappend hunks [expr {[llength $rows]+1}]
            lappend rows [list hunk {} $line {} $line]
            # Scan as decimal, never interpret leading zeroes as octal.
            scan $old %d old; scan $new %d new
            set inHunk 1; set previous {}
        } elseif {$inHunk && [string index $line 0] eq "-"} {
            lappend minus [list $old [string range $line 1 end]]
            incr old
            set previous -
        } elseif {$inHunk && [string index $line 0] eq "+"} {
            lappend plus [list $new [string range $line 1 end]]
            incr new
            set previous +
        } elseif {$inHunk && [string index $line 0] eq " "} {
            diff_flush rows minus plus marks
            set body [string range $line 1 end]
            lappend rows [list context $old $body $new $body]
            incr old; incr new
            set previous { }
        } elseif {$inHunk && $line eq "\\ No newline at end of file" && $previous ne {}} {
            # Git puts this marker immediately after the affected side.
            # Keep the actual old/new lines aligned even if the old marker
            # appears between a deletion and its corresponding addition.
            lappend marks [list meta {} [expr {$previous eq "+" ? "" : $line}] {} [expr {$previous eq "-" ? "" : $line}]]
        } else {
            diff_flush rows minus plus marks
            if {$line ne {}} {lappend rows [list meta {} $line {} $line]}
        }
    }
    diff_flush rows minus plus marks
    if {$title ne {} || [llength $rows]} {lappend result [dict create title $title rows $rows hunks $hunks]}
    return $result
}
# Full-context patches normally have only one hunk per file. Navigate
# consecutive changed runs instead of treating the complete file as one
# difference. The one-based numbers refer to the displayed aligned rows.
proc ::ide::vcs::diff_locations {rows} {
    set result {}; set line 0; set changing 0
    foreach row $rows {
        incr line
        set changed [expr {[lindex $row 0] eq "change"}]
        if {$changed && !$changing} {lappend result $line}
        set changing $changed
    }
    return $result
}
# Literal search in actual file lines, never in the rendered line-number
# prefix, hunk headers, or missing-side placeholders. Order by visual row,
# then side, then column. Bound retained matches rather than changing data.
proc ::ide::vcs::diff_matches {rows needle side matchCase} {
    if {$side ni {both left right}} {error "Invalid search side"}
    if {$needle eq {} || [string length $needle]>256 || [string first \n $needle]>=0} {return [dict create matches {} limited 0]}
    if {!$matchCase} {set needle [string tolower $needle]}
    set size [string length $needle]
    set hits {}; set line 0
    foreach row $rows {
        incr line
        lassign $row kind ln left rn right
        if {$kind ni {context change}} continue
        foreach s {left right} number [list $ln $rn] body [list $left $right] {
            if {$number eq {} || ($side ne "both" && $side ne $s)} continue
            if {!$matchCase} {set body [string tolower $body]}
            set at 0
            while {[set at [string first $needle $body $at]]>=0} {
                if {[llength $hits]>=2000} {return [dict create matches $hits limited 1]}
                lappend hits [list $s $line $at $size]
                incr at $size
            }
        }
    }
    return [dict create matches $hits limited 0]
}
