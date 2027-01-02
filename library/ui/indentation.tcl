# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::indentation_ui {variable settings {}; variable auto 0; variable spaces 0; variable size 4}
proc ::ide::indentation_ui::get {tab} {
    variable settings
    if {[dict exists $settings $tab]} {return [dict get $settings $tab]}
    return [::ide::document::indent_settings 0 0 4]
}
proc ::ide::indentation_ui::width {tab} {return [dict get [get $tab] width]}
proc ::ide::indentation_ui::is_make {tab} {
    return [expr {[dict exists $::ide::ui::documents $tab] && [::ide::syntax::language [dict get $::ide::ui::documents $tab path]] eq "make"}]
}
proc ::ide::indentation_ui::effective_spaces {tab} {return [expr {![is_make $tab] && [dict get [get $tab] spaces]}]}
proc ::ide::indentation_ui::apply_tabs {tab} {
    if {![winfo exists $tab.text]} {return}
    set stops {}
    if {[effective_spaces $tab]} {set stops [font measure [$tab.text cget -font] [string repeat { } [width $tab]]]}
    $tab.text configure -tabs $stops
    ::ide::ui::schedule_gutter $tab
}
proc ::ide::indentation_ui::sync {} {
    variable auto; variable spaces; variable size
    set tab {}
    if {[winfo exists .editor]} {set tab [::ide::ui::active]}
    set options [get $tab]
    set auto [dict get $options auto]; set spaces [effective_spaces $tab]; set size [dict get $options width]
    if {[winfo exists .menubar.edit.indentation]} {
        .menubar.edit.indentation entryconfigure 0 -state [expr {$tab eq {} ? "disabled" : "normal"}]
        .menubar.edit.indentation entryconfigure 1 -state [expr {$tab eq {} || [is_make $tab] ? "disabled" : "normal"}]
        foreach index {3 4 5} {.menubar.edit.indentation entryconfigure $index -state [expr {$tab eq {} ? "disabled" : "normal"}]}
    }
}
proc ::ide::indentation_ui::set_option {key value} {
    variable settings
    set tab [::ide::ui::active]
    if {$tab eq {} || ![dict exists $::ide::ui::documents $tab] || ($key eq "spaces" && [is_make $tab])} {sync; return 0}
    if {$key ni {auto spaces width}} {error "Invalid indentation preference"}
    set options [dict replace [get $tab] $key $value]
    dict set settings $tab [::ide::document::indent_settings [dict get $options auto] [dict get $options spaces] [dict get $options width]]
    apply_tabs $tab
    sync
    return 1
}
proc ::ide::indentation_ui::forget {tab} {variable settings; dict unset settings $tab}
proc ::ide::indentation_ui::source_changed {tab} {apply_tabs $tab; sync}
proc ::ide::indentation_ui::menu {} {
    set m .menubar.edit.indentation
    ::ide::appearance::menu_widget $m -tearoff 0
    .menubar.edit add cascade -label "Indentation Settings" -menu $m
    $m add checkbutton -label "Copy Indentation on Enter" -variable ::ide::indentation_ui::auto -command {::ide::indentation_ui::set_option auto $::ide::indentation_ui::auto}
    $m add checkbutton -label "Spaces on Tab" -variable ::ide::indentation_ui::spaces -command {::ide::indentation_ui::set_option spaces $::ide::indentation_ui::spaces}
    $m add separator
    foreach n {2 4 8} {$m add radiobutton -label "$n Spaces per Indent" -variable ::ide::indentation_ui::size -value $n -command [list ::ide::indentation_ui::set_option width $n]}
    sync
}
proc ::ide::indentation_ui::editable {tab} {
    return [expr {$tab eq [::ide::ui::active] && [dict exists $::ide::ui::documents $tab] && [winfo exists $tab.text] && [$tab.text cget -state] eq "normal" && [$tab.text cget -undo]}]
}
proc ::ide::indentation_ui::prefix_before {w index} {
    set start [$w index "$index linestart"]
    if {[$w compare "$start + 4096 chars" < $index]} {return [string repeat x 4097]}
    return [$w get $start $index]
}
proc ::ide::indentation_ui::insert_edit {tab start finish text consumed} {
    set w $tab.text
    $w mark set ideIndentEnd $finish
    $w mark gravity ideIndentEnd right
    try {
        $w edit separator
        $w replace $start $finish $text
        $w edit separator
        $w mark set insert ideIndentEnd
        if {$consumed} {$w tag remove sel 1.0 end}
        $w see insert
    } finally {$w mark unset ideIndentEnd}
    ::ide::ui::update_status
    ::ide::syntax_ui::schedule $tab
    return 1
}
proc ::ide::indentation_ui::newline {tab} {
    if {![editable $tab] || ![dict get [get $tab] auto]} {return 0}
    set w $tab.text
    set start [$w index insert]
    if {[$w compare $start > end-1c]} {set start [$w index end-1c]}
    set finish $start; set consumed 0
    set ranges [$w tag ranges sel]
    if {[llength $ranges] > 2} {return 0}
    if {[llength $ranges] == 2} {
        lassign $ranges first last
        if {[$w compare $first <= $start] && [$w compare $start <= $last]} {
            set start $first; set finish $last; set consumed 1
            if {[$w compare $finish > end-1c]} {set finish [$w index end-1c]}
        }
    }
    set result [::ide::document::copy_indent_newline [prefix_before $w $start]]
    if {$result eq {}} {return 0}
    return [insert_edit $tab $start $finish $result $consumed]
}
proc ::ide::indentation_ui::tab_key {tab direction} {
    if {![editable $tab] || ![effective_spaces $tab]} {return 0}
    set w $tab.text
    set span [::ide::ui::logical_selection $w]
    if {[dict get $span state] eq "invalid"} {return 1}
    if {$direction eq "outdent" || [dict get $span state] eq "valid"} {::ide::ui::transform_lines $direction; return 1}
    set at [$w index insert]
    if {[$w compare $at > end-1c]} {set at [$w index end-1c]}
    set result [::ide::document::spaces_for_indent_tab [prefix_before $w $at] [width $tab]]
    if {$result eq {}} {return 0}
    return [insert_edit $tab $at $at $result 0]
}
proc ::ide::indentation_ui::bind_editor {tab} {
    set w $tab.text
    bind $w <Return> "if {\[[list ::ide::indentation_ui::newline $tab]\]} {break}"
    bind $w <Tab> "if {\[[list ::ide::indentation_ui::tab_key $tab indent]\]} {break}"
    foreach key {Shift-Tab ISO_Left_Tab} {bind $w <$key> "if {\[[list ::ide::indentation_ui::tab_key $tab outdent]\]} {break}"}
    # More-specific patterns never intercept class modifier shortcuts.
    set modifiers {Control Alt Meta}
    if {[tk windowingsystem] eq "aqua"} {lappend modifiers Command Option}
    foreach mod $modifiers {foreach key {Return Tab Shift-Tab ISO_Left_Tab} {bind $w <$mod-$key> {# use native class binding}}}
    bind $w <Shift-Return> {# use native class binding}
}
