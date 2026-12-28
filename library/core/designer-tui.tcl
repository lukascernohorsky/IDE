# SPDX-License-Identifier: Apache-2.0
# A bounded, literal, fixed-cell plan shared by Tk preview and C export.
namespace eval ::ide::designer_tui {}
proc ::ide::designer_tui::get {d k default} {
    if {[dict exists $d $k]} {return [dict get $d $k]}
    return $default
}
proc ::ide::designer_tui::text {s} {
    # A deliberately bounded one-cell alphabet. Precomposed Latin letters
    # are supported; combining marks, controls, CJK and emoji are not yet.
    # The exported runtime also verifies the platform's actual wcwidth.
    if {![regexp {^[\x20-\x7e\u00c0-\u00d6\u00d8-\u00f6\u00f8-\u017f]*$} $s]} {
        error "Terminal display text requires printable ASCII or precomposed Latin letters"
    }
    return $s
}
proc ::ide::designer_tui::paint {rowsVar x y width value clippedVar} {
    upvar 1 $rowsVar rows $clippedVar clipped
    if {[string length $value]>$width} {incr clipped}
    set piece [string range $value 0 [expr {$width-1}]]
    if {$piece eq {}} {return}
    lset rows $y [string replace [lindex $rows $y] $x [expr {$x+[string length $piece]-1}] $piece]
}
# Fixed-width, inert table rows; no callbacks, selection or scrolling.
# The width is the largest literal cell in each column, including headings.
proc ::ide::designer_tui::table_lines {p} {
    set data [::ide::designer::table_data $p]
    set columns [dict get $data columns]
    set body [dict get $data rows]
    set widths [lmap heading $columns {string length [text $heading]}]
    foreach row $body {
        set i 0
        foreach cell $row {
            lset widths $i [expr {max([lindex $widths $i],[string length [text $cell]])}]
            incr i
        }
    }
    set lines {}; set rowNumber 0
    foreach row [linsert $body 0 $columns] {
        set parts {}
        foreach cell $row width $widths {lappend parts [format %-*s $width $cell]}
        lappend lines [join $parts { | }]
        if {!$rowNumber} {lappend lines [join [lmap width $widths {string repeat - $width}] {-+-}]}
        incr rowNumber
    }
    return $lines
}
proc ::ide::designer_tui::axis {layout primary alternate default} {
    if {[dict exists $layout $primary] && [dict exists $layout $alternate]} {
        error "Conflicting terminal cell coordinates: $primary and $alternate"
    }
    return [get $layout $primary [get $layout $alternate $default]]
}
proc ::ide::designer_tui::plan {model} {
    set m [::ide::designer::normalize $model]
    if {[dict get $m target] ne "tui"} {error "Terminal cell preview requires a TUI form"}
    set nodes [dict get $m nodes]
    if {[llength $nodes]>128} {error "Terminal preview limit is 128 widgets"}
    set root [lindex $nodes 0]; set rootId [dict get $root id]
    set p [dict get $root properties]
    set w [get $p width 80]; set h [get $p height 24]
    if {$w<20 || $w>200 || $h<5 || $h>80} {error "Terminal size must be 20-200 columns by 5-80 rows"}
    set rows [lrepeat $h [string repeat " " $w]]
    set clipped 0
    set ignored [expr {[dict size [dict get $m resources]]+[dict size [dict get $m metadata]]}]
    set shown [get $p visible 1]
    set title [get $p title [get $p text {}]]
    set reserved 0
    if {$shown && $title ne {}} {
        paint rows 0 0 $w [text $title] clipped
        set reserved 1
    }
    set regions [dict create $rootId [dict create x 0 y $reserved w $w h [expr {$h-$reserved}] visible $shown enabled [get $p enabled 1] cursor 0]]
    set boxes {}; set occupied {}; set controls {}; set selectedRadios {}; set radioGroups {}
    foreach n $nodes {
        set id [dict get $n id]; set p [dict get $n properties]; set l [dict get $n layout]
        set type [dict get $n type]
        incr ignored [expr {[dict size [dict get $n events]]+[dict size [dict get $n metadata]]}]
        dict for {k v} $l {if {$k ni {manager row column x y width height padx pady}} {incr ignored}}
        dict for {k v} $p {
            if {$k eq "items" && $type eq "list"} {continue}
            if {$k in {columns rows} && $type eq "table"} {continue}
            if {$k ni {title text value placeholder visible enabled width height}} {incr ignored}
        }
        if {$id eq $rootId} {
            foreach k [dict keys $l] {if {$k in {manager row column x y width height padx pady}} {incr ignored}}
            continue
        }
        set parent [dict get $n parent]; set r [dict get $regions $parent]
        if {![dict get $r visible] || ![get $p visible 1]} {
            dict set regions $id [dict create visible 0]
            continue
        }
        set enabled [expr {[dict get $r enabled] && [get $p enabled 1]}]
        set container [expr {$type in {panel form}}]
        set choices {}
        set tableLines {}
        if {$type eq "table" && ([dict exists $p columns] || [dict exists $p rows])} {
            set tableLines [table_lines $p]
        }
        if {$type eq "list" && [dict exists $p items]} {
            set choice [::ide::designer::choices $p]
            set choices [dict get $choice items]
            set selected [dict get $choice selected]
            foreach item $choices {text $item}
        }
        set px [get $l padx 0]; set py [get $l pady 0]
        set x [axis $l x column 0]
        set y [axis $l y row [dict get $r cursor]]
        set bw [get $l width [get $p width [expr {[dict get $r w]-$x-2*$px}]]]
        set bh [get $l height [get $p height [expr {$container ? 5 : 1+[llength $choices]+[llength $tableLines]}]]]
        if {$bw<1 || $bh<1 || ($container && ($bw<3 || $bh<3)) ||
            ([llength $choices] && ($bw<3 || $bh<2)) ||
            ([llength $tableLines] && $bh<1+[llength $tableLines]) ||
            $x+2*$px+$bw>[dict get $r w] || $y+2*$py+$bh>[dict get $r h]} {
            error "Widget $id does not fit its terminal parent"
        }
        # Margins reserve their space too: siblings must not overlap.
        set outer [list $x $y [expr {$x+2*$px+$bw}] [expr {$y+2*$py+$bh}]]
        foreach b [get $occupied $parent {}] {
            lassign $b x1 y1 x2 y2; lassign $outer a1 b1 a2 b2
            if {$x1<$a2 && $a1<$x2 && $y1<$b2 && $b1<$y2} {
                error "Widget $id overlaps a terminal sibling"
            }
        }
        dict lappend occupied $parent $outer
        dict set regions $parent cursor [expr {max([dict get $r cursor],$y+2*$py+$bh)}]
        set ax [expr {[dict get $r x]+$x+$px}]; set ay [expr {[dict get $r y]+$y+$py}]
        dict set boxes $id [list $ax $ay $bw $bh]
        set label [text [get $p text [get $p title $id]]]
        set value [text [get $p value [get $p placeholder {}]]]
        if {$container} {
            set line "+[string repeat - [expr {$bw-2}]]+"
            paint rows $ax $ay $bw $line clipped
            paint rows $ax [expr {$ay+$bh-1}] $bw $line clipped
            for {set k 1} {$k<$bh-1} {incr k} {
                paint rows $ax [expr {$ay+$k}] 1 | clipped
                paint rows [expr {$ax+$bw-1}] [expr {$ay+$k}] 1 | clipped
            }
            if {$label ne {}} {paint rows [expr {$ax+1}] $ay [expr {$bw-2}] $label clipped}
            dict set regions $id [dict create x [expr {$ax+1}] y [expr {$ay+1}] w [expr {$bw-2}] h [expr {$bh-2}] visible 1 enabled $enabled cursor 0]
            continue
        }
        if {$type in {checkbox radio} && $value ni {{} 0 1}} {error "Widget $id requires a 0 or 1 terminal selection value"}
        switch -- $type {
            button {set label "\[ $label \]"}
            entry {set label "> $value"}
            checkbox {set label "\[[expr {$value eq "1" ? "x" : " "}]\] $label"}
            radio {set label "([expr {$value eq "1" ? "*" : " "}]) $label"}
            list {if {![llength $choices]} {set label "$type: $label"}}
            table {if {![llength $tableLines]} {set label "$type: $label"}}
            menu {set label "$type: $label"}
            progress {set label "$label: $value"}
            label - status {}
            default {error "Unsupported terminal widget $type"}
        }
        if {!$enabled} {append label " (disabled)"}
        if {$type in {button entry checkbox radio}} {
            set group -1
            if {$type eq "radio"} {
                if {![dict exists $radioGroups $parent]} {dict set radioGroups $parent [dict size $radioGroups]}
                set group [dict get $radioGroups $parent]
                if {$value eq "1"} {
                    if {[dict exists $selectedRadios $parent]} {error "Multiple selected radio controls in terminal parent $parent"}
                    dict set selectedRadios $parent $id
                }
            }
            lappend controls [dict create id $id type $type x $ax y $ay width $bw enabled $enabled group $group value $value count 0 selected -1]
        }
        if {[llength $choices]} {
            # An explicitly shorter height is a viewport, not truncation.
            # Validate every item, even ones not initially visible.
            set count [llength $choices]
            set visible [expr {min($bh-1,$count)}]
            set top [expr {max(0,$selected-$visible+1)}]
            foreach item $choices {
                if {[string length $item]>$bw-2} {incr clipped}
            }
            lappend controls [dict create id $id type list x $ax y $ay width $bw enabled $enabled group -1 value {} count $count selected $selected visible $visible top $top items $choices]
            set row [expr {$ay+1}]
            set i $top
            set visibleClipped 0
            foreach item [lrange $choices $top [expr {$top+$visible-1}]] {
                set marker [expr {$i==$selected ? ">" : " "}]
                paint rows $ax $row $bw "$marker $item" visibleClipped
                incr row
                incr i
            }
        }
        if {[llength $tableLines]} {
            set lineY [expr {$ay+1}]
            foreach line $tableLines {
                if {[string length $line]>$bw} {error "Table $id does not fit its terminal columns"}
                paint rows $ax $lineY $bw $line clipped
                incr lineY
            }
        }
        paint rows $ax $ay $bw $label clipped
        dict set regions $id [dict create visible 1 enabled $enabled]
    }
    return [dict create width $w height $h rows $rows boxes $boxes controls $controls clipped $clipped ignored $ignored]
}
