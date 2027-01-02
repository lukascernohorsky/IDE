# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::open_search {
    variable query {}
    variable matchCase 1
    variable snapshots {}
    variable identities {}
    variable lastTab {}
}
proc ::ide::open_search::clear {{message {}}} {
    ::ide::open_replace::invalidate
    variable snapshots {}
    variable identities {}
    variable lastTab {}
    if {![winfo exists .opensearch.rows]} {return}
    .opensearch.rows delete [.opensearch.rows children {}]
    .opensearch.jump state disabled
    .opensearch.review state disabled
    if {$message ne {}} {.opensearch.status configure -text $message}
}
proc ::ide::open_search::changed {args} {
    if {[winfo exists .opensearch.rows]} {clear "Query changed. Search again."}
}
trace add variable ::ide::open_search::query write ::ide::open_search::changed
trace add variable ::ide::open_search::matchCase write ::ide::open_search::changed
proc ::ide::open_search::destroyed {w} {
    if {$w ne ".opensearch"} {return}
    ::ide::open_replace::invalidate
    variable snapshots {}
    variable identities {}
    variable lastTab {}
}
proc ::ide::open_search::open {} {
    variable query
    variable snapshots
    if {[winfo exists .opensearch]} {
        raise .opensearch
        focus .opensearch.query
        return 1
    }
    set snapshots {}
    set query {}
    set ::ide::open_replace::replacement {}
    ::ide::appearance::toplevel_widget .opensearch
    wm title .opensearch "Find in Open Editors"
    wm transient .opensearch .
    ttk::label .opensearch.prompt -text "Find literal text in open editor buffers (not files on disk)"
    ttk::entry .opensearch.query -textvariable ::ide::open_search::query -exportselection 0
    ttk::checkbutton .opensearch.case -text "Match case" -variable ::ide::open_search::matchCase
    ttk::button .opensearch.search -text Search -command ::ide::open_search::scan
    ttk::treeview .opensearch.rows -show {tree headings} -columns {path position preview} \
        -selectmode browse -height 12 -yscrollcommand {.opensearch.y set} -xscrollcommand {.opensearch.x set}
    foreach {column title width} {#0 Editor 145 path {Saved path} 220 position Position 85 preview {Line excerpt} 300} {
        .opensearch.rows heading $column -text $title
        .opensearch.rows column $column -width $width -stretch [expr {$column eq "preview"}]
    }
    ttk::scrollbar .opensearch.y -orient vertical -command {.opensearch.rows yview}
    ttk::scrollbar .opensearch.x -orient horizontal -command {.opensearch.rows xview}
    ttk::label .opensearch.status -text ""
    ttk::button .opensearch.jump -text "Go to Selected Match" -command ::ide::open_search::activate
    ttk::button .opensearch.clear -text "Clear Results" -command {::ide::open_search::clear "Results cleared."}
    ttk::label .opensearch.replaceLabel -text "Replace with (literal):"
    ttk::entry .opensearch.replace -textvariable ::ide::open_replace::replacement -exportselection 0
    ttk::button .opensearch.review -text "Preview Replace Listed Matches..." -command ::ide::open_replace::open
    ttk::button .opensearch.close -text Close -command ::ide::open_search::dismiss
    grid .opensearch.prompt -row 0 -column 0 -columnspan 3 -sticky w -padx 8 -pady 3
    grid .opensearch.query -row 1 -column 0 -sticky ew -padx 8 -pady 3
    grid .opensearch.case -row 1 -column 1 -sticky w
    grid .opensearch.search -row 1 -column 2 -sticky ew -padx 4
    grid .opensearch.rows -row 2 -column 0 -columnspan 3 -sticky nsew
    grid .opensearch.y -row 2 -column 3 -sticky ns
    grid .opensearch.x -row 3 -column 0 -columnspan 3 -sticky ew
    grid .opensearch.status -row 4 -column 0 -columnspan 3 -sticky ew -padx 8 -pady 3
    grid .opensearch.jump .opensearch.clear .opensearch.close -row 5 -sticky ew -padx 4 -pady 4
    grid .opensearch.replaceLabel -row 6 -column 0 -sticky w -padx 8 -pady 4
    grid .opensearch.replace -row 6 -column 1 -sticky ew -padx 4
    grid .opensearch.review -row 6 -column 2 -sticky ew -padx 4
    grid rowconfigure .opensearch 2 -weight 1
    grid columnconfigure .opensearch 0 -weight 1
    grid columnconfigure .opensearch 1 -weight 1
    grid columnconfigure .opensearch 2 -weight 1
    bind .opensearch.query <Return> {::ide::open_search::scan; break}
    bind .opensearch.rows <Return> {::ide::open_search::activate; break}
    bind .opensearch.rows <Double-1> {::ide::open_search::click %x %y; break}
    bind .opensearch <Escape> {::ide::open_search::dismiss; break}
    bind .opensearch <Destroy> {::ide::open_search::destroyed %W}
    wm protocol .opensearch WM_DELETE_WINDOW ::ide::open_search::dismiss
    ::ide::appearance::paint .opensearch
    clear
    focus .opensearch.query
    return 1
}
proc ::ide::open_search::dismiss {} {
    if {[winfo exists .opensearch]} {destroy .opensearch}
    set w [::ide::ui::widget]
    if {[winfo exists $w]} {focus $w}
}
# A notebook switch initiated by a result should not steal keyboard focus
# from the result list. Ordinary selection from any other widget is unchanged.
proc ::ide::open_search::retains_focus {tab} {
    variable lastTab
    expr {$lastTab eq $tab && [winfo exists .opensearch.rows] &&
        [focus] eq ".opensearch.rows"}
}
proc ::ide::open_search::scan {} {
    variable query
    variable matchCase
    variable snapshots
    variable identities
    clear
    if {![winfo exists .opensearch]} {return 0}
    if {[catch {::ide::search::document_query $query} needle]} {
        .opensearch.status configure -text $needle
        focus .opensearch.query
        return 0
    }
    set tree .opensearch.rows
    set seen 0
    set scanned 0
    set total 0
    set count 0
    set skipped 0
    set limited 0
    foreach tab [.editor tabs] {
        if {$seen >= 64 || $count >= 500} {set limited 1; break}
        incr seen
        if {![dict exists $::ide::ui::documents $tab] || ![winfo exists $tab.text]} {
            incr skipped
            continue
        }
        set w $tab.text
        set size [$w count -chars 1.0 end-1c]
        set decision [::ide::search::open_result_budget [expr {$seen-1}] $size $total $count]
        if {$decision ne "scan"} {incr skipped; set limited 1; continue}
        if {$size ne {}} {incr total $size}
        incr scanned
        if {[catch {::ide::find_results::ranges $w $needle $matchCase [expr {500-$count}]} result]} {
            incr skipped
            continue
        }
        set ranges [dict get $result ranges]
        if {[llength $ranges]} {
            set path [dict get $::ide::ui::documents $tab path]
            set title [::ide::ui::label $tab]
            if {$path eq {}} {append title " (tab [expr {[.editor index $tab]+1}])"}
            dict set snapshots $tab [dict create tab $tab path $path needle $needle matchCase $matchCase \
                text [$w get 1.0 end-1c]]
            foreach range $ranges {
                lassign $range found finish
                lassign [split $found .] line column
                set item [$tree insert {} end -text [::ide::editors_ui::show_text $title] \
                    -values [list [::ide::editors_ui::show_text $path] "$line:[expr {$column+1}]" \
                        [::ide::find_results::preview $w $found]]]
                dict set identities $item [list $tab $found $finish]
                incr count
            }
        }
        if {[dict get $result truncated]} {set limited 1; break}
    }
    set status "$count matches in [dict size $snapshots] editors; $scanned editors scanned"
    if {$skipped} {append status "; $skipped skipped"}
    if {$limited} {append status "; search limits reached"}
    if {$count} {append status ". Refresh after editing."}
    .opensearch.status configure -text $status
    if {!$count} {focus .opensearch.query; return 0}
    .opensearch.jump state !disabled
    .opensearch.review state !disabled
    set first [lindex [$tree children {}] 0]
    $tree selection set $first
    $tree focus $first
    update idletasks
    if {[winfo ismapped $tree] && [dict exists $identities $first]} {focus $tree}
    return $count
}
proc ::ide::open_search::click {x y} {
    set tree .opensearch.rows
    set item [$tree identify item $x $y]
    if {$item eq {}} {return}
    $tree selection set $item
    activate
}
proc ::ide::open_search::stale {} {
    clear "Editor or search changed. Search again."
    focus .opensearch.query
    return 0
}
proc ::ide::open_search::activate {} {
    variable snapshots
    variable identities
    variable query
    variable matchCase
    variable lastTab
    if {![winfo exists .opensearch]} {return 0}
    set tree .opensearch.rows
    set item [lindex [$tree selection] 0]
    if {![dict exists $identities $item]} {return 0}
    lassign [dict get $identities $item] tab found finish
    if {$tab ni [.editor tabs] || ![dict exists $::ide::ui::documents $tab] ||
        ![winfo exists $tab.text] || ![dict exists $snapshots $tab]} {return [stale]}
    set w $tab.text
    set saved [dict get $snapshots $tab]
    if {[catch {::ide::search::document_result_size [$w count -chars 1.0 end-1c]}] ||
        ![::ide::search::open_result_current $saved $tab [dict get $::ide::ui::documents $tab path] \
            $query $matchCase [$w get 1.0 end-1c]] ||
        ![::ide::search::document_matches [$w get $found $finish] $query $matchCase]} {
        return [stale]
    }
    set lastTab $tab
    focus $tree
    set navigationBefore [::ide::navigation_ui::capture]
    .editor select $tab
    ::ide::ui::selected
    $w tag remove sel 1.0 end
    $w tag add sel $found $finish
    $w mark set insert $finish
    $w see $found
    ::ide::ui::update_status
    .opensearch.status configure -text "Match selected in [::ide::editors_ui::show_text [::ide::ui::label $tab]]. Refresh after editing."
    ::ide::navigation_ui::record $navigationBefore
    return 1
}
