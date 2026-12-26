# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::find_results {
    variable snapshot {}
}
proc ::ide::find_results::clear {{message {}}} {
    variable snapshot
    set snapshot {}
    if {![winfo exists .find.results]} {return}
    .find.results.rows delete [.find.results.rows children {}]
    pack forget .find.results
    if {$message ne {} && [winfo exists .find.status]} {
        .find.status configure -text $message
    }
}
proc ::ide::find_results::changed {args} {
    variable snapshot
    if {$snapshot ne {}} {clear "Find query changed. Run Find All again."}
}
trace add variable ::ide::ui::findNeedle write ::ide::find_results::changed
trace add variable ::ide::ui::findMatchCase write ::ide::find_results::changed
proc ::ide::find_results::destroyed {w} {
    if {$w eq ".find"} {variable snapshot {}}
}
proc ::ide::find_results::prepare {} {
    variable snapshot {}
    ttk::button .find.findAll -text "Find All Matches" -command ::ide::find_results::scan
    ttk::frame .find.results
    ttk::treeview .find.results.rows -show {tree headings} -columns preview -selectmode browse -height 7 \
        -yscrollcommand {.find.results.y set} -xscrollcommand {.find.results.x set}
    .find.results.rows heading #0 -text Position
    .find.results.rows heading preview -text "Line excerpt"
    .find.results.rows column #0 -width 100 -stretch 0
    .find.results.rows column preview -width 375
    ttk::scrollbar .find.results.y -orient vertical -command {.find.results.rows yview}
    ttk::scrollbar .find.results.x -orient horizontal -command {.find.results.rows xview}
    ttk::button .find.results.jump -text "Go to Selected Match" -command ::ide::find_results::activate
    ttk::button .find.results.clear -text "Clear Results" -command {::ide::find_results::clear "Results cleared."}
    grid .find.results.rows -row 0 -column 0 -columnspan 2 -sticky nsew
    grid .find.results.y -row 0 -column 2 -sticky ns
    grid .find.results.x -row 1 -column 0 -columnspan 2 -sticky ew
    grid .find.results.jump .find.results.clear -row 2 -sticky ew
    grid rowconfigure .find.results 0 -weight 1
    grid columnconfigure .find.results 0 -weight 1
    grid columnconfigure .find.results 1 -weight 1
    bind .find.results.rows <Return> {::ide::find_results::activate; break}
    bind .find.results.rows <Double-1> {::ide::find_results::click %x %y; break}
    bind .find <Destroy> {::ide::find_results::destroyed %W}
}
proc ::ide::find_results::preview {w found} {
    set lineStart [$w index "$found linestart"]
    set lineEnd [$w index "$found lineend"]
    set start [$w index "$found - 40 chars"]
    if {[$w compare $start < $lineStart]} {set start $lineStart}
    set finish [$w index "$start + 160 chars"]
    if {[$w compare $finish > $lineEnd]} {set finish $lineEnd}
    return [::ide::search::document_result_preview [$w get $start $finish] \
        [$w compare $start > $lineStart] [$w compare $finish < $lineEnd]]
}
# Tk's search count and text index arithmetic may differ in their treatment
# of supplementary Unicode. Verify the content fast path, then use a bounded
# binary search for an exact end as in the transcript UI.
proc ::ide::find_results::match_end {w start count needle matchCase} {
    set finish [$w index "$start + $count chars"]
    if {[$w compare $finish <= end-1c] &&
        [::ide::search::document_matches [$w get $start $finish] $needle $matchCase]} {
        return $finish
    }
    set target [string length $needle]
    set low 1
    set high [expr {max($count, $target)}]
    while {$low <= $high} {
        set step [expr {($low+$high)/2}]
        set finish [$w index "$start + $step chars"]
        if {[$w compare $finish > end-1c]} {
            set high [expr {$step-1}]
            continue
        }
        set text [$w get $start $finish]
        if {[::ide::search::document_matches $text $needle $matchCase]} {return $finish}
        set length [string length $text]
        if {$length < $target} {
            set low [expr {$step+1}]
        } elseif {$length > $target} {
            set high [expr {$step-1}]
        } else {
            return {}
        }
    }
    return {}
}
# Shared, bounded nonoverlapping native range enumeration. Look one
# match beyond the supplied cap to distinguish exact from truncated.
proc ::ide::find_results::ranges {w needle matchCase limit} {
    set opts [list -exact -count matched -forwards]
    if {!$matchCase} {lappend opts -nocase}
    set ranges {}
    set from 1.0
    set truncated 0
    while {[$w compare $from < end-1c]} {
        set found [$w search {*}$opts -- $needle $from end-1c]
        if {$found eq {} || $matched <= 0} {break}
        set finish [match_end $w $found $matched $needle $matchCase]
        if {$finish eq {} || [$w compare $finish <= $found]} {
            error "Cannot represent this match accurately."
        }
        if {[llength $ranges] == $limit} {set truncated 1; break}
        lappend ranges [list $found $finish]
        set from $finish
    }
    return [dict create ranges $ranges truncated $truncated]
}
proc ::ide::find_results::scan {} {
    variable snapshot
    if {![winfo exists .find]} {return 0}
    clear
    set tab $::ide::ui::findTab
    if {[::ide::ui::active] ne $tab || ![winfo exists $tab.text]} {
        .find.status configure -text "Active document changed; reopen Find."
        return 0
    }
    set w $tab.text
    if {[catch {
        set needle [::ide::search::document_query $::ide::ui::findNeedle]
        ::ide::search::document_result_size [$w count -chars 1.0 end-1c]
    } message]} {
        .find.status configure -text $message
        focus .find.query
        return 0
    }
    set matchCase $::ide::ui::findMatchCase
    if {[catch {ranges $w $needle $matchCase 500} result]} {
        clear $result
        return 0
    }
    set tree .find.results.rows
    set ranges {}
    set truncated [dict get $result truncated]
    foreach range [dict get $result ranges] {
        lassign $range found finish
        lassign [split $found .] line column
        set item [$tree insert {} end -text "$line:[expr {$column+1}]" \
            -values [list [preview $w $found]]]
        dict set ranges $item $range
    }
    if {![dict size $ranges]} {
        .find.status configure -text "No match."
        focus .find.query
        return 0
    }
    set snapshot [dict create tab $tab needle $needle matchCase $matchCase \
        text [$w get 1.0 end-1c] ranges $ranges]
    pack .find.results -before .find.status -fill both -expand 1 -padx 8 -pady 3
    set first [lindex [$tree children {}] 0]
    $tree selection set $first
    $tree focus $first
    set n [dict size $ranges]
    if {$truncated} {
        .find.status configure -text "First $n matches shown; more exist. Refresh after editing."
    } else {
        .find.status configure -text "$n matches listed. Refresh after editing."
    }
    # Map the newly packed result pane before offering keyboard navigation.
    # This is ordinary focus within Find, never a forced window activation.
    update idletasks
    if {[winfo ismapped $tree] && [dict exists $snapshot ranges $first]} {focus $tree}
    return $n
}
proc ::ide::find_results::click {x y} {
    set tree .find.results.rows
    set item [$tree identify item $x $y]
    if {$item eq {}} {return}
    $tree selection set $item
    activate
}
proc ::ide::find_results::activate {} {
    variable snapshot
    if {$snapshot eq {} || ![winfo exists .find]} {return 0}
    set tree .find.results.rows
    set item [lindex [$tree selection] 0]
    if {![dict exists $snapshot ranges $item]} {return 0}
    set tab [dict get $snapshot tab]
    if {[::ide::ui::active] ne $tab || ![winfo exists $tab.text]} {
        clear "Active document changed; reopen Find."
        return 0
    }
    set w $tab.text
    if {[catch {::ide::search::document_result_size [$w count -chars 1.0 end-1c]}] ||
        ![::ide::search::document_result_current $snapshot $tab $::ide::ui::findNeedle \
            $::ide::ui::findMatchCase [$w get 1.0 end-1c]]} {
        clear "Document or query changed. Run Find All again."
        return 0
    }
    lassign [dict get $snapshot ranges $item] found finish
    if {![::ide::search::document_matches [$w get $found $finish] \
        [dict get $snapshot needle] [dict get $snapshot matchCase]]} {
        clear "Document or query changed. Run Find All again."
        return 0
    }
    set navigationBefore [::ide::navigation_ui::capture]
    $w tag remove sel 1.0 end
    $w tag add sel $found $finish
    $w mark set insert $finish
    $w see $found
    ::ide::ui::update_status
    .find.status configure -text "Match selected. Refresh after editing."
    ::ide::navigation_ui::record $navigationBefore
    return 1
}
