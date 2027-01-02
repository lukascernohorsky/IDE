# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::project_matches {
    variable root {}
    variable query {}
    variable matchCase 1
    variable include {}
    variable exclude {}
    variable snapshots {}
    variable identities {}
    variable lastTab {}
    variable creating 0
    variable resultFilter {}
    variable resultRows {}
    variable visible {}
    variable scanStatus {}
}
proc ::ide::project_matches::clear {{message {}}} {
    variable snapshots {}
    variable identities
    variable lastTab {}
    variable resultRows {}
    variable visible {}
    variable scanStatus {}
    set all [dict keys $identities]
    set identities {}
    if {![winfo exists .projectmatches.rows]} {return}
    # Detached filter rows are still owned by this tree; release every row.
    if {[llength $all]} {.projectmatches.rows delete $all}
    foreach action {jump previous next} {.projectmatches.$action state disabled}
    if {$message ne {}} {.projectmatches.status configure -text $message}
}
proc ::ide::project_matches::changed {args} {
    if {[winfo exists .projectmatches.rows]} {clear "Query changed. Search again."}
}
trace add variable ::ide::project_matches::query write ::ide::project_matches::changed
trace add variable ::ide::project_matches::matchCase write ::ide::project_matches::changed
trace add variable ::ide::project_matches::include write ::ide::project_matches::changed
trace add variable ::ide::project_matches::exclude write ::ide::project_matches::changed
proc ::ide::project_matches::destroyed {w} {
    if {$w ne ".projectmatches"} {return}
    variable snapshots {}
    variable identities {}
    variable lastTab {}
    variable resultRows {}
    variable visible {}
    variable scanStatus {}
}
proc ::ide::project_matches::open {} {
    variable include
    variable exclude
    variable root
    variable query
    variable resultFilter
    if {[winfo exists .projectmatches]} {
        raise .projectmatches
        focus .projectmatches.query
        return 1
    }
    if {$::ide::files::root eq {}} {
        .status configure -text "Open a project folder first."
        return 0
    }
    set root $::ide::files::root
    set query {}
    set include {}
    set exclude {}
    set resultFilter {}
    ::ide::appearance::toplevel_widget .projectmatches
    wm title .projectmatches "Find Matches in Project"
    wm transient .projectmatches .
    ttk::label .projectmatches.prompt -text "Find literal text in this project folder"
    ttk::label .projectmatches.root -text [::ide::editors_ui::show_text $root]
    ttk::entry .projectmatches.query -textvariable ::ide::project_matches::query -exportselection 0
    ttk::checkbutton .projectmatches.case -text "Match case" -variable ::ide::project_matches::matchCase
    ttk::button .projectmatches.search -text Search -command ::ide::project_matches::scan
    ttk::label .projectmatches.includeLabel -text "Include files (; separated)"
    ttk::entry .projectmatches.include -textvariable ::ide::project_matches::include -exportselection 0
    ttk::label .projectmatches.excludeLabel -text "Exclude files (; separated)"
    ttk::entry .projectmatches.exclude -textvariable ::ide::project_matches::exclude -exportselection 0
    ttk::treeview .projectmatches.rows -show {tree headings} -columns {source position preview} \
        -selectmode browse -height 12 -yscrollcommand {.projectmatches.y set} -xscrollcommand {.projectmatches.x set}
    foreach {column title width} {#0 {Relative path} 215 source Source 125 position Position 85 preview {Line excerpt} 300} {
        .projectmatches.rows heading $column -text $title
        .projectmatches.rows column $column -width $width -stretch [expr {$column eq "preview"}]
    }
    ttk::scrollbar .projectmatches.y -orient vertical -command {.projectmatches.rows yview}
    ttk::scrollbar .projectmatches.x -orient horizontal -command {.projectmatches.rows xview}
    ttk::label .projectmatches.status -text "Opened editors use their live text instead of disk."
    ttk::label .projectmatches.filterLabel -text "Filter listed results"
    ttk::entry .projectmatches.filter -textvariable ::ide::project_matches::resultFilter -exportselection 0
    ttk::button .projectmatches.previous -text "Previous Match" -command {::ide::project_matches::step -1}
    ttk::button .projectmatches.next -text "Next Match" -command {::ide::project_matches::step 1}
    ttk::button .projectmatches.jump -text "Go to Selected Match" -command ::ide::project_matches::activate
    ttk::button .projectmatches.clear -text "Clear Results" -command {::ide::project_matches::clear "Results cleared."}
    ttk::button .projectmatches.close -text Close -command ::ide::project_matches::dismiss
    # Reuse the qualified native Unicode range matcher for saved files
    # using one unmapped scratch text widget; never create hidden editor tabs.
    ::ide::appearance::text_widget .projectmatches.scratch -undo 0 -wrap none -exportselection 0
    grid .projectmatches.prompt -row 0 -column 0 -columnspan 3 -sticky w -padx 8 -pady 3
    grid .projectmatches.root -row 1 -column 0 -columnspan 3 -sticky ew -padx 8
    grid .projectmatches.query -row 2 -column 0 -sticky ew -padx 8 -pady 3
    grid .projectmatches.case -row 2 -column 1 -sticky w
    grid .projectmatches.search -row 2 -column 2 -sticky ew -padx 4
    grid .projectmatches.includeLabel -row 3 -column 0 -sticky w -padx 8
    grid .projectmatches.include -row 3 -column 1 -columnspan 2 -sticky ew -padx 4
    grid .projectmatches.excludeLabel -row 4 -column 0 -sticky w -padx 8
    grid .projectmatches.exclude -row 4 -column 1 -columnspan 2 -sticky ew -padx 4
    grid .projectmatches.filterLabel -row 5 -column 0 -sticky w -padx 8
    grid .projectmatches.filter -row 5 -column 1 -columnspan 2 -sticky ew -padx 4
    grid .projectmatches.rows -row 6 -column 0 -columnspan 3 -sticky nsew
    grid .projectmatches.y -row 6 -column 3 -sticky ns
    grid .projectmatches.x -row 7 -column 0 -columnspan 3 -sticky ew
    grid .projectmatches.status -row 8 -column 0 -columnspan 3 -sticky ew -padx 8 -pady 3
    grid .projectmatches.previous .projectmatches.jump .projectmatches.next -row 9 -sticky ew -padx 4 -pady 4
    grid .projectmatches.clear .projectmatches.close -row 10 -sticky ew -padx 4 -pady 4
    grid rowconfigure .projectmatches 6 -weight 1
    foreach column {0 1 2} {grid columnconfigure .projectmatches $column -weight 1}
    bind .projectmatches.query <Return> {::ide::project_matches::scan; break}
    foreach field {include exclude} {bind .projectmatches.$field <Return> {::ide::project_matches::scan; break}}
    bind .projectmatches.filter <Return> {::ide::project_matches::activate; break}
    bind .projectmatches.rows <Return> {::ide::project_matches::activate; break}
    bind .projectmatches.rows <Double-1> {::ide::project_matches::click %x %y; break}
    bind .projectmatches <Escape> {::ide::project_matches::dismiss; break}
    bind .projectmatches <Destroy> {::ide::project_matches::destroyed %W}
    wm protocol .projectmatches WM_DELETE_WINDOW ::ide::project_matches::dismiss
    ::ide::appearance::paint .projectmatches
    clear
    focus .projectmatches.query
    return 1
}
proc ::ide::project_matches::dismiss {} {
    if {[winfo exists .projectmatches]} {destroy .projectmatches}
    set w [::ide::ui::widget]
    if {[winfo exists $w]} {focus $w}
}
proc ::ide::project_matches::retains_focus {tab} {
    variable lastTab
    variable creating
    expr {($lastTab eq $tab || $creating) && [winfo exists .projectmatches.rows] &&
        [focus] eq ".projectmatches.rows"}
}
proc ::ide::project_matches::scan {} {
    variable include
    variable exclude
    variable root
    variable query
    variable matchCase
    variable snapshots
    variable identities
    variable resultFilter
    variable resultRows
    variable scanStatus
    clear
    set resultFilter {}
    if {![winfo exists .projectmatches]} {return 0}
    if {$root ne $::ide::files::root} {
        .projectmatches.status configure -text "Project folder changed; reopen Find Matches."
        return 0
    }
    if {[catch {
        set needle [::ide::search::document_query $query]
        set includes [::ide::search::path_patterns $include]
        set excludes [::ide::search::path_patterns $exclude]
        set index [::ide::quickopen::scan $root]
    } message]} {
        .projectmatches.status configure -text $message
        focus .projectmatches.query
        return 0
    }
    set tree .projectmatches.rows
    set scratch .projectmatches.scratch
    set seen 0
    set scanned 0
    set liveTotal 0
    set savedTotal 0
    set count 0
    set skipped [dict get $index skipped]
    set limited [dict get $index truncated]
    # Scope the bounded name index before consuming any content-read budget.
    set scoped {}
    set filtered 0
    foreach entry [dict get $index paths] {
        if {[::ide::search::path_allowed $includes $excludes [lindex $entry 1]]} {
            lappend scoped $entry
        } else {incr filtered}
    }
    foreach entry $scoped {
        if {$seen >= 200 || $count >= 500} {set limited 1; break}
        incr seen
        lassign $entry display parts
        if {[catch {::ide::quickopen::resolve $root $parts} path]} {incr skipped; continue}
        set tab [::ide::ui::find_path $path]
        set source saved
        if {$tab ne {} && [winfo exists $tab.text]} {
            set source live
            set w $tab.text
            set size [$w count -chars 1.0 end-1c]
            set decision [::ide::search::project_match_budget [expr {$seen-1}] live $size $liveTotal $count]
            if {$decision ne "scan"} {incr skipped; set limited 1; continue}
            if {$size ne {}} {incr liveTotal $size}
            set label "Live editor"
            if {[$w edit modified]} {append label " (modified)"}
            set snapshot [dict create source live tab $tab path $path parts $parts needle $needle matchCase $matchCase include $include exclude $exclude \
                text [$w get 1.0 end-1c]]
        } else {
            if {[catch {file size $path} size]} {incr skipped; continue}
            set decision [::ide::search::project_match_budget [expr {$seen-1}] saved $size $savedTotal $count]
            if {$decision ne "scan"} {incr skipped; set limited 1; continue}
            # Charge the exact bounded read plus its one-byte size-change
            # sentinel, including unsuccessful decoding attempts.
            incr savedTotal [expr {$size+1}]
            if {[catch {::ide::search::read_file $path $size} doc] ||
                [string length [dict get $doc original]] != $size} {incr skipped; continue}
            set w $scratch
            $scratch delete 1.0 end
            $scratch insert 1.0 [dict get $doc text]
            set label "Saved file"
            set snapshot [dict create source saved path $path parts $parts needle $needle matchCase $matchCase include $include exclude $exclude \
                doc $doc]
        }
        incr scanned
        try {
            if {[catch {::ide::find_results::ranges $w $needle $matchCase [expr {500-$count}]} result]} {
                incr skipped
                continue
            }
            set ranges [dict get $result ranges]
            if {[llength $ranges]} {
                dict set snapshots $path $snapshot
                foreach range $ranges {
                    lassign $range found finish
                    lassign [split $found .] line column
                    set displayPath [::ide::editors_ui::show_text $display]
                    set values [list $label "$line:[expr {$column+1}]" [::ide::find_results::preview $w $found]]
                    set item [$tree insert {} end -text $displayPath -values $values]
                    dict set identities $item [list $path $found $finish]
                    lappend resultRows [list $item $displayPath {*}$values]
                    incr count
                }
            }
            if {[dict get $result truncated]} {set limited 1; break}
        } finally {
            if {$source eq "saved"} {$scratch delete 1.0 end}
        }
    }
    set status "$count matches in [dict size $snapshots] files; $scanned scanned"
    if {$filtered} {append status "; $filtered filtered"}
    if {$skipped} {append status "; $skipped skipped"}
    if {$limited} {append status "; search limits reached"}
    if {$count} {append status ". Refresh after changes."}
    set scanStatus $status
    filter_results
    if {!$count} {focus .projectmatches.query; return 0}
    set first [lindex [$tree children {}] 0]
    update idletasks
    if {[winfo ismapped $tree] && [dict exists $identities $first]} {focus $tree}
    return $count
}
proc ::ide::project_matches::filter_results {args} {
    variable resultRows
    variable resultFilter
    variable visible
    variable scanStatus
    if {![winfo exists .projectmatches.rows] || $scanStatus eq {}} {return 0}
    set tree .projectmatches.rows
    set selected [lindex [$tree selection] 0]
    # Retain exact row IDs, even when detached. Do not rescan or rebuild the
    # snapshot, and never let a hidden result remain actionable.
    if {[$tree selection] ne {}} {$tree selection remove [$tree selection]}
    $tree focus {}
    foreach id [$tree children {}] {$tree detach $id}
    set visible {}
    foreach action {jump previous next} {.projectmatches.$action state disabled}
    if {[catch {::ide::search::filter_result_rows $resultRows $resultFilter} filtered]} {
        .projectmatches.status configure -text $filtered
        return 0
    }
    set visible $filtered
    foreach id $visible {$tree move $id {} end}
    if {[llength $visible]} {
        if {$selected ni $visible} {set selected [lindex $visible 0]}
        $tree selection set $selected
        $tree focus $selected
        $tree see $selected
        foreach action {jump previous next} {.projectmatches.$action state !disabled}
    }
    set status $scanStatus
    if {$resultFilter ne {}} {append status " Showing [llength $visible] of [llength $resultRows] listed matches."}
    .projectmatches.status configure -text $status
    return [llength $visible]
}
trace add variable ::ide::project_matches::resultFilter write ::ide::project_matches::filter_results
proc ::ide::project_matches::step {direction} {
    variable visible
    if {![winfo exists .projectmatches.rows]} {return 0}
    set tree .projectmatches.rows
    set target [::ide::search::step_result $visible [lindex [$tree selection] 0] $direction]
    if {$target eq {}} {return 0}
    $tree selection set $target
    $tree focus $target
    $tree see $target
    return [activate]
}
proc ::ide::project_matches::click {x y} {
    set tree .projectmatches.rows
    set item [$tree identify item $x $y]
    if {$item eq {}} {return}
    $tree selection set $item
    activate
}
proc ::ide::project_matches::stale {} {
    clear "Project, file or editor changed. Search again."
    focus .projectmatches.query
    return 0
}
proc ::ide::project_matches::activate {} {
    variable include
    variable exclude
    variable root
    variable query
    variable matchCase
    variable snapshots
    variable identities
    variable lastTab
    variable creating
    variable visible
    if {![winfo exists .projectmatches]} {return 0}
    set tree .projectmatches.rows
    set item [lindex [$tree selection] 0]
    if {$item ni $visible || ![dict exists $identities $item]} {return 0}
    lassign [dict get $identities $item] path found finish
    if {![dict exists $snapshots $path] || $root ne $::ide::files::root} {return [stale]}
    set snapshot [dict get $snapshots $path]
    if {[catch {::ide::quickopen::resolve $root [dict get $snapshot parts]} resolved] ||
        $resolved ne $path || $query ne [dict get $snapshot needle] ||
        $matchCase ne [dict get $snapshot matchCase] ||
        $include ne [dict get $snapshot include] || $exclude ne [dict get $snapshot exclude]} {return [stale]}
    set navigationBefore [::ide::navigation_ui::capture]
    set tab [::ide::ui::find_path $path]
    if {[dict get $snapshot source] eq "live"} {
        if {$tab ne [dict get $snapshot tab] || $tab ni [.editor tabs] || ![winfo exists $tab.text]} {
            return [stale]
        }
        set w $tab.text
        if {[catch {::ide::search::document_result_size [$w count -chars 1.0 end-1c]}] ||
            ![::ide::search::open_result_current $snapshot $tab $path $query $matchCase [$w get 1.0 end-1c]]} {
            return [stale]
        }
    } else {
        set prior [dict get $snapshot doc]
        set expected [string length [dict get $prior original]]
        if {[catch {::ide::search::read_file $path $expected} doc] ||
            [dict get $doc original] ne [dict get $prior original]} {return [stale]}
        if {$tab ne {}} {
            if {$tab ni [.editor tabs] || ![winfo exists $tab.text]} {return [stale]}
            set w $tab.text
            if {[catch {::ide::search::document_result_size [$w count -chars 1.0 end-1c]}] ||
                [$w get 1.0 end-1c] ne [dict get $doc text]} {return [stale]}
        } else {
            # Verify the range before opening anything, then use the exact
            # bounded document through the ordinary editor creation path.
            set scratch .projectmatches.scratch
            $scratch delete 1.0 end
            $scratch insert 1.0 [dict get $doc text]
            try {
                set valid [::ide::search::document_matches [$scratch get $found $finish] $query $matchCase]
            } finally {$scratch delete 1.0 end}
            if {!$valid} {return [stale]}
            focus $tree
            set creating 1
            try {
                set tab [::ide::ui::create $path $doc]
            } finally {set creating 0}
            ::ide::recent_ui::forget $path
            set w $tab.text
        }
    }
    if {![::ide::search::document_matches [$w get $found $finish] $query $matchCase]} {return [stale]}
    set lastTab $tab
    focus $tree
    .editor select $tab
    ::ide::ui::selected
    $w tag remove sel 1.0 end
    $w tag add sel $found $finish
    $w mark set insert $finish
    $w see $found
    ::ide::ui::update_status
    variable scanStatus
    variable resultFilter
    variable resultRows
    set notice "Match selected in [::ide::editors_ui::show_text [::ide::ui::label $tab]]. $scanStatus"
    if {$resultFilter ne {}} {append notice " Showing [llength $visible] of [llength $resultRows] listed matches."}
    .projectmatches.status configure -text $notice
    ::ide::navigation_ui::record $navigationBefore
    return 1
}
