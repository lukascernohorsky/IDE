# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::syntax_ui {variable jobs {}}
proc ::ide::syntax_ui::schedule {tab} {
    # Editing and all programmatic text transforms already use this path.
    ::ide::ui::schedule_gutter $tab
    if {![::ide::profile::allows code]} {return}
    variable jobs
    if {[dict exists $jobs $tab]} {after cancel [dict get $jobs $tab]}
    dict set jobs $tab [after 150 [list ::ide::syntax_ui::refresh $tab]]
}
proc ::ide::syntax_ui::refresh {tab} {
    variable jobs
    if {[dict exists $jobs $tab]} {
        after cancel [dict get $jobs $tab]
        dict unset jobs $tab
    }
    if {![::ide::profile::allows code] || ![winfo exists $tab.text]} {return}
    set w $tab.text
    foreach {kind color} {keyword #3056a2 comment #54804e string #a34327 number #8b43a2} {
        $w tag configure ide-$kind -foreground $color
        $w tag remove ide-$kind 1.0 end
    }
    set lang [::ide::syntax::language [dict get $::ide::ui::documents $tab path]]
    if {[$w count -chars 1.0 end] > 262145} {return}
    foreach span [::ide::syntax::spans [$w get 1.0 end-1c] $lang] {
        lassign $span kind a b
        $w tag add ide-$kind "1.0 + $a chars" "1.0 + $b chars"
    }
    $w tag raise sel
}
