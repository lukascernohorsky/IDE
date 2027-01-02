# SPDX-License-Identifier: Apache-2.0
# Explicit, reviewed replacement of listed live-buffer results only.
namespace eval ::ide::open_replace {
    variable replacement {}
    variable generation 0
    variable review {}
    variable rows {}
}
proc ::ide::open_replace::invalidate {args} {
    variable generation
    variable review {}
    variable rows {}
    incr generation
    if {[winfo exists .openreplace]} {destroy .openreplace}
}
proc ::ide::open_replace::destroyed {w} {
    if {$w ne ".openreplace"} {return}
    variable generation
    variable review {}
    variable rows {}
    incr generation
}
trace add variable ::ide::open_replace::replacement write ::ide::open_replace::invalidate
proc ::ide::open_replace::source_changed {tab} {
    variable review
    if {$review ne {} && [dict exists $review snapshots $tab]} {
        ::ide::open_search::clear "Editor changed. Search again to preview replacement."
    }
}
proc ::ide::open_replace::selected {} {
    set selected {}
    if {![winfo exists .openreplace.rows]} {return $selected}
    set tree .openreplace.rows
    set ids [$tree selection]
    foreach id [$tree children {}] {if {$id in $ids} {lappend selected $id}}
    return $selected
}
proc ::ide::open_replace::select_all {} {
    .openreplace.rows selection set [.openreplace.rows children {}]
}
# Validate identity, complete source text, live widget range, and literal
# matching before obtaining a plan. The same check runs again after the
# confirmation dialog, whose nested event loop may change the buffers.
proc ::ide::open_replace::preflight {ids {validateOnly 0}} {
    variable review
    variable rows
    variable replacement
    if {$review eq {} || ![winfo exists .opensearch.rows] ||
        [dict get $review needle] ne $::ide::open_search::query ||
        [dict get $review matchCase] ne $::ide::open_search::matchCase ||
        [dict get $review replacement] ne $replacement ||
        [dict get $review snapshots] ne $::ide::open_search::snapshots} {
        error "Search or replacement changed. Search and preview again."
    }
    set records {}; set sizes {}
    foreach id $ids {
        if {![dict exists $rows $id]} {error "Replacement selection changed."}
        lassign [dict get $rows $id] tab found finish matched
        set w $tab.text
        if {$tab ni [.editor tabs] || ![dict exists $::ide::ui::documents $tab] ||
            ![winfo exists $w] || [$w cget -state] ne "normal" || ![$w cget -undo]} {
            error "An editor is no longer available for replacement."
        }
        if {![dict exists $sizes $tab]} {
            ::ide::search::document_result_size [$w count -chars 1.0 end-1c]
            set text [$w get 1.0 end-1c]
            set saved [dict get $review snapshots $tab]
            if {![::ide::search::open_result_current $saved $tab [dict get $::ide::ui::documents $tab path] \
                [dict get $review needle] [dict get $review matchCase] $text]} {
                error "An editor changed. Search and preview again."
            }
            dict set sizes $tab [string length $text]
        }
        if {[$w index $found] ne $found || [$w index $finish] ne $finish ||
            ![$w compare $found < $finish] || [$w compare $finish > end-1c] ||
            [$w get $found $finish] ne $matched ||
            ![::ide::search::document_matches $matched [dict get $review needle] [dict get $review matchCase]]} {
            error "A listed match changed. Search and preview again."
        }
        lappend records [list $tab $found $finish $matched]
    }
    if {$validateOnly} {return 1}
    return [::ide::search::reviewed_replace_plan $records $sizes $replacement]
}
proc ::ide::open_replace::open {} {
    variable replacement
    variable review
    variable rows
    invalidate
    if {![winfo exists .opensearch.rows] || $::ide::open_search::identities eq {}} {return 0}
    if {[catch {
        ::ide::search::document_replacement $replacement
        set review [dict create needle $::ide::open_search::query matchCase $::ide::open_search::matchCase \
            replacement $replacement snapshots $::ide::open_search::snapshots]
        foreach id [.opensearch.rows children {}] {
            lassign [dict get $::ide::open_search::identities $id] tab found finish
            # Read the small candidate range, then validate all snapshots
            # in preflight before exposing or applying the review.
            dict set rows $id [list $tab $found $finish [$tab.text get $found $finish]]
        }
        preflight [.opensearch.rows children {}] 1
    } message]} {
        invalidate
        .opensearch.status configure -text $message
        return 0
    }
    ::ide::appearance::toplevel_widget .openreplace
    wm title .openreplace "Review Listed Replacements"
    wm transient .openreplace .opensearch
    ttk::label .openreplace.notice -text "Listed matches only; limits or skipped editors may omit others. No files are saved." -wraplength 750
    ttk::treeview .openreplace.rows -show {tree headings} -columns {path position before after change} \
        -selectmode extended -height 12 -yscrollcommand {.openreplace.y set} -xscrollcommand {.openreplace.x set}
    foreach {column title width} {#0 Editor 125 path {Saved path} 180 position Position 85 before Match 170 after Replacement 170 change Change 100} {
        .openreplace.rows heading $column -text $title
        .openreplace.rows column $column -width $width -stretch [expr {$column in {before after}}]
    }
    ttk::scrollbar .openreplace.y -orient vertical -command {.openreplace.rows yview}
    ttk::scrollbar .openreplace.x -orient horizontal -command {.openreplace.rows xview}
    ttk::label .openreplace.status -text "Select the rows to replace. Unchanged rows are skipped."
    ttk::button .openreplace.all -text "Select All" -command ::ide::open_replace::select_all
    ttk::button .openreplace.none -text "Select None" -command {.openreplace.rows selection remove [.openreplace.rows selection]}
    ttk::button .openreplace.apply -text "Apply Selected (Unsaved)" -command ::ide::open_replace::apply
    ttk::button .openreplace.close -text Close -command ::ide::open_replace::invalidate
    grid .openreplace.notice -row 0 -column 0 -columnspan 4 -sticky w -padx 5
    grid .openreplace.rows -row 1 -column 0 -columnspan 4 -sticky nsew
    grid .openreplace.y -row 1 -column 4 -sticky ns
    grid .openreplace.x -row 2 -column 0 -columnspan 4 -sticky ew
    grid .openreplace.status -row 3 -column 0 -columnspan 4 -sticky ew -padx 5
    grid .openreplace.all .openreplace.none .openreplace.apply .openreplace.close -row 4 -sticky ew -padx 4 -pady 5
    grid rowconfigure .openreplace 1 -weight 1
    foreach column {0 1 2 3} {grid columnconfigure .openreplace $column -weight 1}
    set chosen {}
    dict for {id record} $rows {
        lassign $record tab found finish matched
        lassign [split $found .] line column
        set change [expr {$matched eq $replacement ? "Unchanged" : "Replace"}]
        set title [::ide::ui::label $tab]
        if {[dict get $review snapshots $tab path] eq {}} {append title " (tab [expr {[.editor index $tab]+1}])"}
        .openreplace.rows insert {} end -id $id -text [::ide::editors_ui::show_text $title] \
            -values [list [::ide::editors_ui::show_text [dict get $review snapshots $tab path]] "$line:[expr {$column+1}]" \
                [::ide::editors_ui::show_text $matched] [::ide::editors_ui::show_text $replacement] $change]
        if {$change eq "Replace"} {lappend chosen $id}
    }
    if {[llength $chosen]} {.openreplace.rows selection set $chosen}
    bind .openreplace <Escape> {::ide::open_replace::invalidate; break}
    bind .openreplace <Destroy> {::ide::open_replace::destroyed %W}
    wm protocol .openreplace WM_DELETE_WINDOW ::ide::open_replace::invalidate
    ::ide::appearance::paint .openreplace
    focus .openreplace.rows
    return 1
}
proc ::ide::open_replace::apply {} {
    variable generation
    variable replacement
    set ids [selected]
    set token $generation
    if {[catch {preflight $ids} plan]} {
        if {[winfo exists .openreplace.status]} {.openreplace.status configure -text $plan}
        return 0
    }
    set count [dict get $plan changed]
    set groups [dict get $plan groups]
    if {!$count} {.openreplace.status configure -text "No selected changes."; return 0}
    if {[tk_messageBox -parent .openreplace -type yesno -icon question \
        -message "Replace $count listed matches in [dict size $groups] editors? Changes remain unsaved."] ne "yes"} {return 0}
    if {$token != $generation || [selected] ne $ids || [catch {preflight $ids} confirmed] || $confirmed ne $plan} {
        if {[winfo exists .openreplace.status]} {.openreplace.status configure -text "Review changed. Search and preview again."}
        return 0
    }
    set done 0
    set touched {}
    set failure [catch {
        dict for {tab ranges} $groups {
            set w $tab.text
            set auto [$w cget -autoseparators]
            $w edit separator
            $w configure -autoseparators 0
            try {
                foreach range [lreverse $ranges] {
                    lassign $range found finish matched
                    $w replace $found $finish $replacement
                    incr done
                    dict set touched $tab 1
                }
            } finally {
                try {$w edit separator} finally {$w configure -autoseparators $auto}
            }
        }
    } message]
    foreach tab [dict keys $touched] {
        if {[winfo exists $tab.text]} {
            ::ide::ui::modified $tab
            ::ide::ui::schedule_gutter $tab
            ::ide::syntax_ui::schedule $tab
            ::ide::bookmarks_ui::invalidate $tab
        }
    }
    ::ide::ui::update_status
    set changedTabs [dict size $touched]
    if {$failure} {
        ::ide::open_search::clear "Replacement stopped after $done completed ranges in $changedTabs editors. Review changes and Undo as needed."
        return 0
    }
    ::ide::open_search::clear "Replaced $done listed matches in $changedTabs editors (unsaved)."
    return $done
}
