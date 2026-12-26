# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::navigation_ui {
    variable trail [::ide::view::trail_empty]
}
proc ::ide::navigation_ui::resolve {point} {
    if {[llength $point] != 2 || ![winfo exists .editor]} {return {}}
    lassign $point tab index
    if {$tab ni [.editor tabs] || ![dict exists $::ide::ui::documents $tab] ||
        ![winfo exists $tab.text] || ![regexp {^[0-9]+\.[0-9]+$} $index]} {return {}}
    set w $tab.text
    if {[catch {$w index $index} index]} {return {}}
    if {[$w compare $index > end-1c]} {set index [$w index end-1c]}
    return [list $tab $index]
}
proc ::ide::navigation_ui::capture {} {
    if {![winfo exists .editor]} {return {}}
    set tab [.editor select]
    if {$tab eq {} || ![winfo exists $tab.text]} {return {}}
    return [resolve [list $tab [$tab.text index insert]]]
}
proc ::ide::navigation_ui::sync {} {
    variable trail
    if {![winfo exists .menubar.navigate]} {return}
    foreach {direction label} {back {Navigation Back} forward {Navigation Forward}} {
        .menubar.navigate entryconfigure $label -state [expr {[llength [dict get $trail $direction]] ? "normal" : "disabled"}]
    }
    .menubar.navigate entryconfigure {Clear Navigation History} -state \
        [expr {[llength [dict get $trail back]] || [llength [dict get $trail forward]] ? "normal" : "disabled"}]
}
proc ::ide::navigation_ui::record {before} {
    variable trail
    set trail [::ide::view::trail_record $trail [resolve $before] [capture]]
    sync
}
proc ::ide::navigation_ui::forget {tab} {
    variable trail
    set trail [::ide::view::trail_forget $trail $tab]
    sync
}
proc ::ide::navigation_ui::clear {} {
    variable trail
    set trail [::ide::view::trail_empty]
    sync
}
proc ::ide::navigation_ui::move {direction} {
    variable trail
    lassign [::ide::view::trail_move $trail [capture] $direction ::ide::navigation_ui::resolve] trail target
    sync
    if {$target eq {}} {return 0}
    lassign $target tab index
    .editor select $tab
    ::ide::ui::selected
    # Nothing here edits text, resets undo, changes selection tags, or opens
    # paths. The current caret is captured lazily for the opposite direction.
    $tab.text mark set insert $index
    $tab.text see insert
    focus $tab.text
    ::ide::ui::update_status
    return 1
}
