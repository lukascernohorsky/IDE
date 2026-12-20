# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::search_ui {
    variable needle {}
    variable replacement {}
    variable results {}
    variable lastNeedle {}
    variable root {}
}
proc ::ide::search_ui::open {} {
    if {[winfo exists .search]} {raise .search; return}
    toplevel .search
    wm title .search "Project search"
    ttk::label .search.l -text "Find literal text"
    ttk::entry .search.q -textvariable ::ide::search_ui::needle
    ttk::button .search.go -text Search -command ::ide::search_ui::run
    listbox .search.results -width 75 -height 15 -exportselection 0
    ttk::label .search.status -text "Uses current folder; searches saved files."
    ttk::label .search.rl -text "Replace with"
    ttk::entry .search.r -textvariable ::ide::search_ui::replacement
    ttk::button .search.open -text "Open result" -command ::ide::search_ui::activate
    ttk::button .search.replace -text "Replace in selected editor (unsaved)" -command ::ide::search_ui::replace
    foreach w {l q go results status rl r open replace} {pack .search.$w -fill x -padx 8 -pady 3}
}
proc ::ide::search_ui::run {} {
    variable needle
    variable lastNeedle
    variable results
    variable root
    set root $::ide::files::root
    set results {}
    .search.results delete 0 end
    if {$root eq {}} {.search.status configure -text "Open a folder first"; return}
    if {[catch {::ide::search::scan $root $needle} result]} {
        .search.status configure -text $result
        return
    }
    set lastNeedle $needle
    set results [dict get $result hits]
    foreach hit $results {.search.results insert end "[dict get $hit count] — [dict get $hit path]"}
    .search.status configure -text "[llength $results] files; skipped [dict get $result skipped]; limited [dict get $result truncated]"
}
proc ::ide::search_ui::activate {} {
    variable results
    variable root
    set selected [.search.results curselection]
    if {$selected eq {} || $root ne $::ide::files::root} {return {}}
    set path [dict get [lindex $results [lindex $selected 0]] path]
    if {[catch {::ide::search::read_file $path}]} {return {}}
    return [::ide::ui::open_file $path]
}
proc ::ide::search_ui::replace {} {
    variable lastNeedle
    variable needle
    variable replacement
    if {$needle ne $lastNeedle || $needle eq {}} {return}
    set tab [activate]
    if {$tab eq {}} {return}
    set w $tab.text
    set text [$w get 1.0 end-1c]
    # Do not silently replace unsaved work or data changed since opening.
    if {[$w edit modified]} {tk_messageBox -message "Save or review existing editor changes first."; return}
    set count [::ide::search::matches $text $needle]
    if {!$count} {return}
    if {[tk_messageBox -type yesno -icon question -message "Replace $count literal matches in [::ide::ui::label $tab]? Changes remain unsaved."] ne "yes"} {return}
    if {![winfo exists $w] || [$w edit modified] || [$w get 1.0 end-1c] ne $text} {return}
    $w edit separator
    $w replace 1.0 end-1c [::ide::search::replace_text $text $needle $replacement]
    $w edit separator
    ::ide::syntax_ui::schedule $tab
}
