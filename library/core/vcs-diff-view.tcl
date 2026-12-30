# SPDX-License-Identifier: Apache-2.0
# Presentation only: preserve the original patch; align changed runs, not
# reconstructed files. A blank side represents a missing line, not content.
namespace eval ::ide::vcs {}
proc ::ide::vcs::diff_flush {rowsVar minusVar plusVar} {
    upvar 1 $rowsVar rows $minusVar minus $plusVar plus
    for {set i 0} {$i < max([llength $minus],[llength $plus])} {incr i} {
        lassign [lindex $minus $i] ln left
        lassign [lindex $plus $i] rn right
        lappend rows [list change $ln $left $rn $right]
    }
    set minus {}; set plus {}
}
proc ::ide::vcs::diff_sections {patch} {
    set result {}; set title {}; set rows {}; set hunks {}
    set minus {}; set plus {}; set inHunk 0
    set old 0; set new 0
    foreach line [split [string trimright $patch \n] \n] {
        if {[string match {diff --git *} $line]} {
            diff_flush rows minus plus
            if {$title ne {} || [llength $rows]} {lappend result [dict create title $title rows $rows hunks $hunks]}
            set title [string range $line 11 end]
            set rows {}; set hunks {}; set inHunk 0
        } elseif {[regexp {^@@ -([0-9]+)(?:,[0-9]+)? \+([0-9]+)(?:,[0-9]+)? @@} $line -> old new]} {
            diff_flush rows minus plus
            lappend hunks [expr {[llength $rows]+1}]
            lappend rows [list hunk {} $line {} $line]
            # Scan as decimal, never interpret leading zeroes as octal.
            scan $old %d old; scan $new %d new
            set inHunk 1
        } elseif {$inHunk && [string index $line 0] eq "-"} {
            lappend minus [list $old [string range $line 1 end]]
            incr old
        } elseif {$inHunk && [string index $line 0] eq "+"} {
            lappend plus [list $new [string range $line 1 end]]
            incr new
        } elseif {$inHunk && [string index $line 0] eq " "} {
            diff_flush rows minus plus
            set body [string range $line 1 end]
            lappend rows [list context $old $body $new $body]
            incr old; incr new
        } else {
            diff_flush rows minus plus
            if {$line ne {}} {lappend rows [list meta {} $line {} $line]}
        }
    }
    diff_flush rows minus plus
    if {$title ne {} || [llength $rows]} {lappend result [dict create title $title rows $rows hunks $hunks]}
    return $result
}
