# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::editors_ui {
    variable query {}
    variable history {}
    variable identities {}
}
proc ::ide::editors_ui::note {tab} {
    variable history
    set history [::ide::view::editor_history $history [.editor tabs] $tab]
}
proc ::ide::editors_ui::previous {} {
    variable history
    set tab [::ide::view::editor_previous $history [.editor tabs] [.editor select]]
    if {$tab eq {}} {return 0}
    .editor select $tab
    ::ide::ui::selected
    return 1
}
proc ::ide::editors_ui::entries {} {
    set entries {}
    set active [.editor select]
    set ordinal 0
    foreach tab [.editor tabs] {
        incr ordinal
        if {![dict exists $::ide::ui::documents $tab] || ![winfo exists $tab.text]} {continue}
        set path [dict get $::ide::ui::documents $tab path]
        set title [::ide::ui::label $tab]
        if {$path eq {}} {append title " (tab $ordinal)"}
        lappend entries [dict create tab $tab title $title path $path current [expr {$tab eq $active}]]
    }
    return $entries
}
proc ::ide::editors_ui::show_text {text} {
    return [string map [list "\n" {\n} "\r" {\r} "\t" {\t}] $text]
}
proc ::ide::editors_ui::query_changed {args} {filter}
trace add variable ::ide::editors_ui::query write ::ide::editors_ui::query_changed

proc ::ide::editors_ui::open {} {
    variable query
    if {[winfo exists .openeditors]} {destroy .openeditors}
    set query {}
    ::ide::appearance::toplevel_widget .openeditors
    wm title .openeditors "Open Editors"
    wm transient .openeditors .
    ttk::label .openeditors.prompt -text "Search titles or paths of open editors"
    ttk::entry .openeditors.query -textvariable ::ide::editors_ui::query
    ttk::treeview .openeditors.results -show {tree headings} -columns {path} -selectmode browse -height 12 \
        -yscrollcommand {.openeditors.y set} -xscrollcommand {.openeditors.x set}
    .openeditors.results heading #0 -text Editor
    .openeditors.results heading path -text "Saved path"
    .openeditors.results column #0 -width 180 -stretch 0
    .openeditors.results column path -width 380
    ttk::scrollbar .openeditors.y -orient vertical -command {.openeditors.results yview}
    ttk::scrollbar .openeditors.x -orient horizontal -command {.openeditors.results xview}
    ttk::label .openeditors.status -text ""
    ttk::button .openeditors.refresh -text Refresh -command ::ide::editors_ui::filter
    ttk::button .openeditors.activate -text Switch -command ::ide::editors_ui::activate
    ttk::button .openeditors.cancel -text Cancel -command ::ide::editors_ui::dismiss
    grid .openeditors.prompt -row 0 -column 0 -columnspan 3 -sticky w -padx 8 -pady 3
    grid .openeditors.query -row 1 -column 0 -columnspan 3 -sticky ew -padx 8 -pady 3
    grid .openeditors.results -row 2 -column 0 -columnspan 3 -sticky nsew
    grid .openeditors.y -row 2 -column 3 -sticky ns
    grid .openeditors.x -row 3 -column 0 -columnspan 3 -sticky ew
    grid .openeditors.status -row 4 -column 0 -columnspan 3 -sticky ew -padx 8 -pady 3
    grid .openeditors.refresh .openeditors.activate .openeditors.cancel -row 5 -sticky ew -padx 4 -pady 4
    grid rowconfigure .openeditors 2 -weight 1
    foreach column {0 1 2} {grid columnconfigure .openeditors $column -weight 1}
    bind .openeditors.query <Down> {::ide::editors_ui::move 1; break}
    bind .openeditors.query <Up> {::ide::editors_ui::move -1; break}
    bind .openeditors.query <Return> {::ide::editors_ui::activate; break}
    bind .openeditors.results <Return> {::ide::editors_ui::activate; break}
    bind .openeditors.results <Double-1> {::ide::editors_ui::click %x %y; break}
    bind .openeditors <Escape> {::ide::editors_ui::dismiss; break}
    wm protocol .openeditors WM_DELETE_WINDOW ::ide::editors_ui::dismiss
    ::ide::appearance::paint .openeditors
    filter
    focus .openeditors.query
    return 1
}
proc ::ide::editors_ui::dismiss {} {
    if {[winfo exists .openeditors]} {destroy .openeditors}
    set w [::ide::ui::widget]
    if {[winfo exists $w]} {focus $w}
}
proc ::ide::editors_ui::filter {} {
    variable query
    variable identities
    if {![winfo exists .openeditors.status]} {return}
    set tree .openeditors.results
    set selected [lindex [$tree selection] 0]
    set preferred {}
    if {[dict exists $identities $selected]} {set preferred [dict get $identities $selected]}
    set identities {}
    $tree delete [$tree children {}]
    .openeditors.activate state disabled
    set all [entries]
    if {[catch {::ide::view::editor_filter $all $query} matches]} {
        .openeditors.status configure -text $matches
        return
    }
    set selectItem {}
    foreach entry $matches {
        set tab [dict get $entry tab]
        set title [show_text [dict get $entry title]]
        if {[dict get $entry current]} {append title " (active)"}
        set item [$tree insert {} end -text $title -values [list [show_text [dict get $entry path]]]]
        dict set identities $item $tab
        if {$tab eq $preferred} {set selectItem $item}
    }
    if {$selectItem eq {}} {set selectItem [lindex [$tree children {}] 0]}
    if {$selectItem ne {}} {
        $tree selection set $selectItem
        $tree focus $selectItem
        $tree see $selectItem
        .openeditors.activate state !disabled
    }
    .openeditors.status configure -text "Showing [llength $matches] of [llength $all] open editors"
}
proc ::ide::editors_ui::move {delta} {
    set tree .openeditors.results
    set children [$tree children {}]
    if {$children eq {}} {return}
    set at [lsearch -exact $children [lindex [$tree selection] 0]]
    set at [expr {max(0, min([llength $children]-1, $at+$delta))}]
    set item [lindex $children $at]
    $tree selection set $item
    $tree focus $item
    $tree see $item
}
proc ::ide::editors_ui::click {x y} {
    set tree .openeditors.results
    set item [$tree identify item $x $y]
    if {$item eq {}} {return}
    $tree selection set $item
    activate
}
proc ::ide::editors_ui::activate {} {
    variable identities
    set item [lindex [.openeditors.results selection] 0]
    if {![dict exists $identities $item]} {return 0}
    set tab [dict get $identities $item]
    if {$tab ni [.editor tabs] || ![dict exists $::ide::ui::documents $tab] || ![winfo exists $tab.text]} {
        filter
        .openeditors.status configure -text "Editor is no longer open. Choose another tab."
        return 0
    }
    set navigationBefore [::ide::navigation_ui::capture]
    .editor select $tab
    ::ide::ui::selected
    dismiss
    ::ide::navigation_ui::record $navigationBefore
    return 1
}
