# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::search_ui {
    variable needle {}
    variable matchCase 1
    variable replacement {}
    variable results {}
    variable lastNeedle {}
    variable lastMatchCase 1
    variable root {}
}
# Display paths relative to the selected root, without changing the absolute
# paths used by activation. Compare whole path components, not string prefixes.
proc ::ide::search_ui::result_label {root hit} {
    set path [dict get $hit path]
    set parts [file split $path]
    set rootParts [file split $root]
    set depth [llength $rootParts]
    if {$depth > 0 && [llength $parts] > $depth &&
        [lrange $parts 0 [expr {$depth-1}]] eq $rootParts} {
        set path [join [lrange $parts $depth end] /]
    }
    return "[dict get $hit count] — $path:[dict get $hit first_line]"
}
proc ::ide::search_ui::open {} {
    if {[winfo exists .search]} {
        wm deiconify .search
        raise .search
        focus .search.q
        return
    }
    toplevel .search
    wm title .search "Project search"
    ttk::label .search.l -text "Find literal text"
    ttk::entry .search.q -textvariable ::ide::search_ui::needle
    ttk::checkbutton .search.case -text "Match case" -variable ::ide::search_ui::matchCase
    ttk::button .search.go -text Search -command ::ide::search_ui::run
    listbox .search.results -width 75 -height 15 -exportselection 0 \
        -xscrollcommand {.search.xscroll set} -yscrollcommand {.search.yscroll set}
    ttk::scrollbar .search.xscroll -orient horizontal -command {.search.results xview}
    ttk::scrollbar .search.yscroll -orient vertical -command {.search.results yview}
    ttk::label .search.status -text "Uses current folder; searches saved files."
    ttk::label .search.rl -text "Replace with"
    ttk::entry .search.r -textvariable ::ide::search_ui::replacement
    ttk::button .search.open -text "Open result" -command ::ide::search_ui::activate
    ttk::button .search.replace -text "Replace in selected editor (unsaved)" -command ::ide::search_ui::replace
    foreach {row w} {0 l 1 q 2 case 3 go 6 status 7 rl 8 r 9 open 10 replace} {
        grid .search.$w -row $row -column 0 -columnspan 2 -sticky ew -padx 8 -pady 3
    }
    grid .search.results -row 4 -column 0 -sticky nsew -padx {8 0}
    grid .search.yscroll -row 4 -column 1 -sticky ns -padx {0 8}
    grid .search.xscroll -row 5 -column 0 -sticky ew -padx {8 0}
    grid columnconfigure .search 0 -weight 1
    grid rowconfigure .search 4 -weight 1
    bind .search.q <Return> {::ide::search_ui::run; break}
    bind .search.results <Return> {::ide::search_ui::activate; break}
    bind .search.results <Double-Button-1> {::ide::search_ui::activate_at %y; break}
    bind .search <Escape> {destroy .search; break}
    focus .search.q
}
proc ::ide::search_ui::run {} {
    variable needle
    variable lastNeedle
    variable matchCase
    variable lastMatchCase
    variable results
    variable root
    set root $::ide::files::root
    set results {}
    .search.results delete 0 end
    if {$root eq {}} {.search.status configure -text "Open a folder first"; return}
    if {[catch {::ide::search::scan $root $needle $matchCase} result]} {
        .search.status configure -text $result
        return
    }
    set lastNeedle $needle
    set lastMatchCase $matchCase
    set results [dict get $result hits]
    foreach hit $results {.search.results insert end [result_label $root $hit]}
    .search.status configure -text "[llength $results] files; skipped [dict get $result skipped]; limited [dict get $result truncated]"
}
# The nearest listbox row can be returned even for blank space below it.
# Only an actual row hit should select and activate a search result.
proc ::ide::search_ui::row_contains {box y} {
    if {$box eq {}} {return 0}
    lassign $box x top width height
    expr {$y >= $top && $y < $top+$height}
}
proc ::ide::search_ui::activate_at {y} {
    set w .search.results
    if {[$w size] == 0} {return {}}
    set row [$w nearest $y]
    if {![row_contains [$w bbox $row] $y]} {return {}}
    $w selection clear 0 end
    $w selection set $row
    $w activate $row
    return [activate]
}
proc ::ide::search_ui::activate {{locate 1}} {
    variable results
    variable root
    variable lastNeedle
    variable lastMatchCase
    set selected [.search.results curselection]
    if {$selected eq {} || $root ne $::ide::files::root} {return {}}
    set path [dict get [lindex $results [lindex $selected 0]] path]
    if {[catch {::ide::search::read_file $path}]} {return {}}
    set tab [::ide::ui::open_file $path]
    if {$tab eq {} || !$locate} {return $tab}
    set w $tab.text
    # Saved-file results may no longer correspond to an already-open editor.
    # Recompute the position from the current buffer without changing its text.
    set line [::ide::search::first_match_line [$w get 1.0 end-1c] $lastNeedle $lastMatchCase]
    if {$line > 0} {
        $w mark set insert $line.0
        $w see insert
        ::ide::ui::update_status
        .search.status configure -text "First match in current editor: line $line"
    } else {
        .search.status configure -text "Match no longer found in current editor."
    }
    return $tab
}
proc ::ide::search_ui::replace {} {
    variable lastNeedle
    variable matchCase
    variable lastMatchCase
    variable needle
    variable replacement
    if {$needle ne $lastNeedle || $needle eq {} || $matchCase != $lastMatchCase} {return}
    set tab [activate 0]
    if {$tab eq {}} {return}
    set w $tab.text
    set text [$w get 1.0 end-1c]
    # Do not silently replace unsaved work or data changed since opening.
    if {[$w edit modified]} {tk_messageBox -message "Save or review existing editor changes first."; return}
    set count [::ide::search::matches $text $needle $matchCase]
    if {!$count} {return}
    if {[tk_messageBox -type yesno -icon question -message "Replace $count literal matches in [::ide::ui::label $tab]? Changes remain unsaved."] ne "yes"} {return}
    if {![winfo exists $w] || [$w edit modified] || [$w get 1.0 end-1c] ne $text} {return}
    $w edit separator
    $w replace 1.0 end-1c [::ide::search::replace_text $text $needle $replacement $matchCase]
    $w edit separator
    ::ide::syntax_ui::schedule $tab
}
