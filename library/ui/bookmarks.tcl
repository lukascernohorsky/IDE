# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::bookmarks_ui {
    variable query {}
    variable cached {}
    variable identities {}
    variable tabLimited 0
    variable refreshNeeded 0
}
proc ::ide::bookmarks_ui::anchors {w} {
    return [lmap mark [::ide::ui::bookmark_marks $w] {
        list $mark [::ide::ui::bookmark_line $w $mark]
    }]
}
proc ::ide::bookmarks_ui::entries {} {
    variable tabLimited
    set entries {}
    set tabs [.editor tabs]
    set tabLimited [expr {[llength $tabs] > 64}]
    set ordinal 0
    foreach tab [lrange $tabs 0 63] {
        incr ordinal
        set w $tab.text
        if {![dict exists $::ide::ui::documents $tab] || ![winfo exists $w]} {continue}
        set path [dict get $::ide::ui::documents $tab path]
        set title [::ide::ui::label $tab]
        if {$path eq {}} {append title " (tab $ordinal)"}
        foreach group [::ide::view::bookmark_groups [anchors $w]] {
            set line [dict get $group line]
            set end [$w index "$line.0 + 120 chars"]
            if {[$w compare $end > $line.end]} {set end $line.end}
            set excerpt [$w get $line.0 $end]
            lappend entries [dict create tab $tab path $path title $title line $line \
                marks [dict get $group marks] excerpt $excerpt]
        }
    }
    return $entries
}
proc ::ide::bookmarks_ui::query_changed {args} {filter}
trace add variable ::ide::bookmarks_ui::query write ::ide::bookmarks_ui::query_changed

proc ::ide::bookmarks_ui::open {} {
    variable query
    if {[winfo exists .bookmarknav]} {destroy .bookmarknav}
    set query {}
    ::ide::appearance::toplevel_widget .bookmarknav
    wm title .bookmarknav "Open Editor Bookmarks"
    wm transient .bookmarknav .
    ttk::label .bookmarknav.prompt -text "Search titles, paths or short bookmarked line excerpts"
    ttk::entry .bookmarknav.query -textvariable ::ide::bookmarks_ui::query
    ttk::treeview .bookmarknav.results -show {tree headings} -columns {path line excerpt} -selectmode browse -height 12 \
        -yscrollcommand {.bookmarknav.y set} -xscrollcommand {.bookmarknav.x set}
    .bookmarknav.results heading #0 -text Editor
    .bookmarknav.results heading path -text "Saved path"
    .bookmarknav.results heading line -text Line
    .bookmarknav.results heading excerpt -text "Retained excerpt"
    .bookmarknav.results column #0 -width 140 -stretch 0
    .bookmarknav.results column path -width 220
    .bookmarknav.results column line -width 55 -stretch 0
    .bookmarknav.results column excerpt -width 250
    ttk::scrollbar .bookmarknav.y -orient vertical -command {.bookmarknav.results yview}
    ttk::scrollbar .bookmarknav.x -orient horizontal -command {.bookmarknav.results xview}
    ttk::label .bookmarknav.status -text ""
    ttk::button .bookmarknav.refresh -text Refresh -command ::ide::bookmarks_ui::refresh
    ttk::button .bookmarknav.jump -text Jump -command ::ide::bookmarks_ui::jump
    ttk::button .bookmarknav.remove -text Remove -command ::ide::bookmarks_ui::remove
    ttk::button .bookmarknav.close -text Close -command ::ide::bookmarks_ui::dismiss
    grid .bookmarknav.prompt -row 0 -column 0 -columnspan 4 -sticky w -padx 8 -pady 3
    grid .bookmarknav.query -row 1 -column 0 -columnspan 4 -sticky ew -padx 8 -pady 3
    grid .bookmarknav.results -row 2 -column 0 -columnspan 4 -sticky nsew
    grid .bookmarknav.y -row 2 -column 4 -sticky ns
    grid .bookmarknav.x -row 3 -column 0 -columnspan 4 -sticky ew
    grid .bookmarknav.status -row 4 -column 0 -columnspan 4 -sticky ew -padx 8 -pady 3
    grid .bookmarknav.refresh .bookmarknav.jump .bookmarknav.remove .bookmarknav.close -row 5 -sticky ew -padx 4 -pady 4
    grid rowconfigure .bookmarknav 2 -weight 1
    foreach column {0 1 2 3} {grid columnconfigure .bookmarknav $column -weight 1}
    bind .bookmarknav.query <Down> {::ide::bookmarks_ui::move 1; break}
    bind .bookmarknav.query <Up> {::ide::bookmarks_ui::move -1; break}
    bind .bookmarknav.query <Return> {::ide::bookmarks_ui::jump; break}
    bind .bookmarknav.results <Return> {::ide::bookmarks_ui::jump; break}
    bind .bookmarknav.results <Double-1> {::ide::bookmarks_ui::click %x %y; break}
    bind .bookmarknav.results <<TreeviewSelect>> {::ide::bookmarks_ui::update_buttons}
    bind .bookmarknav <Escape> {::ide::bookmarks_ui::dismiss; break}
    bind .bookmarknav <Destroy> {::ide::bookmarks_ui::destroyed %W}
    wm protocol .bookmarknav WM_DELETE_WINDOW ::ide::bookmarks_ui::dismiss
    ::ide::appearance::paint .bookmarknav
    refresh
    focus .bookmarknav.query
    return 1
}
proc ::ide::bookmarks_ui::destroyed {w} {
    if {$w ne ".bookmarknav"} {return}
    variable cached
    variable identities
    variable refreshNeeded
    set cached {}
    set identities {}
    set refreshNeeded 0
}
proc ::ide::bookmarks_ui::dismiss {} {
    if {[winfo exists .bookmarknav]} {destroy .bookmarknav}
    set w [::ide::ui::widget]
    if {[winfo exists $w]} {focus $w}
}
proc ::ide::bookmarks_ui::refresh {{chooseFirst 1}} {
    variable cached
    variable refreshNeeded
    if {![winfo exists .bookmarknav.status]} {return}
    set cached [entries]
    set refreshNeeded 0
    filter $chooseFirst
}
proc ::ide::bookmarks_ui::update_buttons {} {
    variable identities
    if {![winfo exists .bookmarknav.results]} {return}
    set item [lindex [.bookmarknav.results selection] 0]
    set state [expr {[dict exists $identities $item] ? "!disabled" : "disabled"}]
    foreach button {jump remove} {.bookmarknav.$button state $state}
}
proc ::ide::bookmarks_ui::filter {{chooseFirst 1}} {
    variable query
    variable cached
    variable identities
    variable tabLimited
    variable refreshNeeded
    if {![winfo exists .bookmarknav.status]} {return}
    set tree .bookmarknav.results
    set selected [lindex [$tree selection] 0]
    set preferred {}
    if {[dict exists $identities $selected]} {
        set previous [dict get $identities $selected]
        set preferred [list [dict get $previous tab] [dict get $previous marks]]
    }
    set identities {}
    $tree delete [$tree children {}]
    if {[catch {::ide::view::bookmark_filter $cached $query} result]} {
        .bookmarknav.status configure -text $result
        update_buttons
        return
    }
    set selected {}
    foreach entry [dict get $result rows] {
        set title [::ide::editors_ui::show_text [dict get $entry title]]
        set path [::ide::editors_ui::show_text [dict get $entry path]]
        set excerpt [::ide::editors_ui::show_text [dict get $entry excerpt]]
        set item [$tree insert {} end -text $title -values [list $path [dict get $entry line] $excerpt]]
        dict set identities $item $entry
        if {[list [dict get $entry tab] [dict get $entry marks]] eq $preferred} {set selected $item}
    }
    if {$selected eq {} && $chooseFirst} {set selected [lindex [$tree children {}] 0]}
    if {$selected ne {}} {
        $tree selection set $selected
        $tree focus $selected
        $tree see $selected
    }
    set status "Showing [llength [dict get $result rows]] of [dict get $result matches] matching bookmarks"
    if {$tabLimited} {append status " (first 64 open tabs)"}
    if {$refreshNeeded} {append status "; refresh for changed editors"}
    .bookmarknav.status configure -text $status
    update_buttons
}
proc ::ide::bookmarks_ui::move {delta} {
    set tree .bookmarknav.results
    set children [$tree children {}]
    if {$children eq {}} {return}
    set at [lsearch -exact $children [lindex [$tree selection] 0]]
    set at [expr {max(0,min([llength $children]-1,$at+$delta))}]
    set item [lindex $children $at]
    $tree selection set $item
    $tree focus $item
    $tree see $item
    update_buttons
}
proc ::ide::bookmarks_ui::click {x y} {
    set tree .bookmarknav.results
    set item [$tree identify item $x $y]
    if {$item eq {}} {return 0}
    $tree selection set $item
    return [jump]
}
proc ::ide::bookmarks_ui::invalidate {tab {markChanged 0}} {
    variable cached
    variable refreshNeeded
    if {![winfo exists .bookmarknav.status]} {return}
    set remaining {}
    foreach entry $cached {
        if {[dict get $entry tab] ne $tab} {lappend remaining $entry}
    }
    if {$remaining eq $cached && !$markChanged} {return}
    set cached $remaining
    set refreshNeeded 1
    filter 0
}
proc ::ide::bookmarks_ui::resolve {} {
    variable identities
    if {![winfo exists .bookmarknav.results]} {return {}}
    set item [lindex [.bookmarknav.results selection] 0]
    if {![dict exists $identities $item]} {return {}}
    set entry [dict get $identities $item]
    set tab [dict get $entry tab]
    if {$tab in [.editor tabs] && [dict exists $::ide::ui::documents $tab] && [winfo exists $tab.text]} {
        set line [::ide::view::bookmark_resolve [dict get $entry marks] [anchors $tab.text]]
        if {$line ne {}} {return [list $tab $line]}
    }
    refresh 0
    .bookmarknav.status configure -text "Bookmark no longer identifies one current line. Refresh and choose again."
    return {}
}
proc ::ide::bookmarks_ui::jump {} {
    set target [resolve]
    if {$target eq {}} {return 0}
    lassign $target tab line
    set navigationBefore [::ide::navigation_ui::capture]
    .editor select $tab
    ::ide::ui::selected
    $tab.text mark set insert $line.0
    $tab.text see insert
    ::ide::ui::update_status
    dismiss
    ::ide::navigation_ui::record $navigationBefore
    return 1
}
proc ::ide::bookmarks_ui::remove {} {
    set target [resolve]
    if {$target eq {}} {return 0}
    lassign $target tab line
    set w $tab.text
    foreach mark [::ide::ui::bookmark_marks $w] {
        if {[::ide::ui::bookmark_line $w $mark] == $line} {$w mark unset $mark}
    }
    ::ide::ui::schedule_gutter $tab
    if {$tab eq [::ide::ui::active]} {::ide::ui::update_status}
    refresh 0
    return 1
}
