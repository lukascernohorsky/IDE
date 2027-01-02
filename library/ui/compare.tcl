# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::compare_ui {
    variable tab {}
    variable doc {}
    variable snapshot {}
    variable mode saved
}

proc ::ide::compare_ui::baseline_label {} {
    variable mode
    return [expr {$mode eq "disk" ? "Disk" : "Saved"}]
}

proc ::ide::compare_ui::show_text {w text} {
    $w configure -state normal
    $w delete 1.0 end
    $w insert 1.0 $text
    $w configure -state disabled
}

proc ::ide::compare_ui::clear {message} {
    variable doc {}
    variable snapshot {}
    if {![winfo exists .savedcompare.rows]} {return}
    .savedcompare.rows delete [.savedcompare.rows children {}]
    foreach pane {saved live} {
        show_text .savedcompare.$pane.text {}
        .savedcompare.$pane.label configure -text [expr {$pane eq "saved" ? [baseline_label] : "Live"}]
    }
    .savedcompare.jump state disabled
    .savedcompare.revert state disabled
    .savedcompare.status configure -text $message
}

proc ::ide::compare_ui::destroyed {w} {
    if {$w ne ".savedcompare"} {return}
    variable tab {}
    variable doc {}
    variable snapshot {}
}

proc ::ide::compare_ui::dismiss {} {
    if {[winfo exists .savedcompare]} {destroy .savedcompare}
    set w [::ide::ui::widget]
    if {[winfo exists $w]} {focus $w}
}

# Successful save/reload invalidates the remembered comparison immediately.
# Closing the source must not retain its discarded text in this window.
proc ::ide::compare_ui::source_changed {source {closed 0}} {
    variable tab
    if {$source ne $tab || ![winfo exists .savedcompare]} {return}
    if {$closed} {
        set tab {}
        .savedcompare.path configure -text {}
        .savedcompare.refresh state disabled
        clear "Source editor closed. Open a comparison from another saved editor."
    } else {
        .savedcompare.path configure -text [::ide::editors_ui::show_text [dict get $::ide::ui::documents $tab path]]
        clear "Saved snapshot changed. Refresh comparison."
    }
}

proc ::ide::compare_ui::open {{newMode saved} {sourceTab {}}} {
    variable tab
    variable mode
    if {$newMode ni {saved disk}} {error "Invalid comparison mode"}
    set active [expr {$sourceTab eq {} ? [::ide::ui::active] : $sourceTab}]
    if {![dict exists $::ide::ui::documents $active] ||
        [dict get $::ide::ui::documents $active path] eq {}} {
        .status configure -text "Save this document before comparing."
        return 0
    }
    if {![winfo exists .savedcompare]} {
        ::ide::appearance::toplevel_widget .savedcompare
        wm title .savedcompare "Compare with Saved Snapshot"
        wm transient .savedcompare .
        ttk::label .savedcompare.path -text {} -wraplength 580
        ttk::label .savedcompare.note -text "Last opened/saved snapshot vs. current editor (not a disk re-read)"
        ttk::treeview .savedcompare.rows -show headings -columns {saved live} -selectmode browse \
            -height 5 -yscrollcommand {.savedcompare.y set}
        foreach {column title} {saved {Saved lines} live {Editor lines}} {
            .savedcompare.rows heading $column -text $title
            .savedcompare.rows column $column -width 160
        }
        ttk::scrollbar .savedcompare.y -orient vertical -command {.savedcompare.rows yview}
        ttk::panedwindow .savedcompare.panes -orient horizontal
        foreach pane {saved live} {
            ttk::frame .savedcompare.$pane
            set p .savedcompare.$pane
            ttk::label $p.label -text [string totitle $pane] -wraplength 260
            ::ide::appearance::text_widget $p.text -state disabled -undo 0 -wrap none -font ::ide::ui::EditorFont \
                -width 30 -height 10 -exportselection 0 \
                -yscrollcommand [list $p.y set] -xscrollcommand [list $p.x set]
            ttk::scrollbar $p.y -orient vertical -command [list $p.text yview]
            ttk::scrollbar $p.x -orient horizontal -command [list $p.text xview]
            grid $p.label -columnspan 2 -sticky ew
            grid $p.text $p.y -sticky nsew
            grid $p.x -sticky ew
            grid rowconfigure $p 1 -weight 1
            grid columnconfigure $p 0 -weight 1
            .savedcompare.panes add $p -weight 1
        }
        ttk::label .savedcompare.status -text {} -wraplength 580
        ttk::button .savedcompare.jump -text "Go to Change" -command ::ide::compare_ui::activate
        ttk::button .savedcompare.revert -text "Revert Saved Change" -command ::ide::compare_ui::revert -state disabled
        ttk::button .savedcompare.refresh -text Refresh -command ::ide::compare_ui::refresh
        ttk::button .savedcompare.close -text Close -command ::ide::compare_ui::dismiss
        grid .savedcompare.path -row 0 -columnspan 4 -sticky ew -padx 8 -pady 3
        grid .savedcompare.note -row 1 -columnspan 4 -sticky ew -padx 8
        grid .savedcompare.rows -row 2 -column 0 -columnspan 3 -sticky nsew
        grid .savedcompare.y -row 2 -column 3 -sticky ns
        grid .savedcompare.panes -row 3 -column 0 -columnspan 4 -sticky nsew
        grid .savedcompare.status -row 4 -columnspan 4 -sticky ew -padx 8 -pady 4
        grid .savedcompare.jump .savedcompare.revert .savedcompare.refresh .savedcompare.close -row 5 -sticky ew -padx 4 -pady 4
        grid rowconfigure .savedcompare 3 -weight 1
        foreach column {0 1 2 3} {grid columnconfigure .savedcompare $column -weight 1}
        bind .savedcompare.rows <<TreeviewSelect>> ::ide::compare_ui::select_change
        bind .savedcompare.rows <Return> {::ide::compare_ui::activate; break}
        bind .savedcompare.rows <Double-1> {::ide::compare_ui::click %x %y; break}
        bind .savedcompare <Escape> {::ide::compare_ui::dismiss; break}
        bind .savedcompare <Destroy> {::ide::compare_ui::destroyed %W}
        wm protocol .savedcompare WM_DELETE_WINDOW ::ide::compare_ui::dismiss
        ::ide::appearance::paint .savedcompare
    }
    set tab $active
    set mode $newMode
    if {$mode eq "disk"} {
        wm title .savedcompare "Compare with Current Disk"
        .savedcompare.note configure -text "Current disk snapshot vs. live editor; reread only for explicit refresh/navigation"
        .savedcompare.rows heading saved -text "Disk lines"
    } else {
        wm title .savedcompare "Compare with Saved Snapshot"
        .savedcompare.note configure -text "Last opened/saved snapshot vs. current editor (not a disk re-read)"
        .savedcompare.rows heading saved -text "Saved lines"
    }
    .savedcompare.refresh state !disabled
    refresh
    raise .savedcompare
    focus .savedcompare.rows
    return 1
}

proc ::ide::compare_ui::range_label {start count} {
    if {!$count} {return "Before $start (0 lines)"}
    if {$count == 1} {return "${start} (1 line)"}
    return "$start–[expr {$start+$count-1}] ($count lines)"
}

proc ::ide::compare_ui::format_label {format text} {
    set final [expr {[string index $text end] eq "\n" ? "yes" : "no"}]
    return "$format | Final newline: $final"
}

proc ::ide::compare_ui::refresh {} {
    variable tab
    variable doc
    variable snapshot
    variable mode
    clear {}
    if {![dict exists $::ide::ui::documents $tab] || ![winfo exists $tab.text]} {
        clear "Source editor unavailable."
        return 0
    }
    set source [dict get $::ide::ui::documents $tab]
    .savedcompare.path configure -text [::ide::editors_ui::show_text [dict get $source path]]
    set w $tab.text
    set count [$w count -chars 1.0 end-1c]
    if {$count ne {} && $count > $::ide::compare::maxBytes} {
        clear "Comparison is limited to 1 MiB and 10,000 logical lines per version."
        return 0
    }
    if {$mode eq "disk"} {
        set observed [::ide::disk_review::probe [dict get $source path] [expr {$::ide::disk_review::maxBytes+1}]]
        if {[dict get $observed status] ne "read"} {
            clear "Disk comparison unavailable: [::ide::disk_review::label [dict get $observed status]]."
            return 0
        }
        set command [list ::ide::compare::disk_snapshot $source [$w get 1.0 end-1c] [dict get $observed bytes]]
    } else {
        set command [list ::ide::compare::snapshot $source [$w get 1.0 end-1c]]
    }
    if {[catch { {*}$command } result]} {
        clear $result
        return 0
    }
    set doc $source
    set snapshot $result
    foreach {pane which format} {saved before savedFormat live after liveFormat} {
        set text [dict get $result $which]
        show_text .savedcompare.$pane.text $text
        set name [expr {$pane eq "saved" ? [baseline_label] : "Live"}]
        .savedcompare.$pane.label configure -text "$name: [format_label [dict get $result $format] $text]"
    }
    set tree .savedcompare.rows
    set n 0
    foreach h [dict get $result hunks] {
        lassign $h oldStart oldCount newStart newCount
        $tree insert {} end -id h[incr n] -values [list \
            [range_label $oldStart $oldCount] [range_label $newStart $newCount]]
    }
    set prefix {}
    if {$mode eq "disk"} {
        set prefix "Disk vs. last opened/saved snapshot: [::ide::disk_review::label [dict get $result diskState]]. "
    }
    if {!$n} {
        set message [expr {$mode eq "disk" ? "No text differences against current disk." : "No text differences against the saved snapshot."}]
        if {$mode eq "disk" && [dict get $result savedFormat] ne [dict get $result liveFormat]} {append message " Formats differ."}
        .savedcompare.status configure -text "$prefix$message"
    } elseif {[dict get $result coarse]} {
        .savedcompare.status configure -text "${prefix}One coarse differing region: exact line alignment exceeds comparison budget."
    } else {
        .savedcompare.status configure -text "$prefix$n changed region(s). Select a region to view both versions."
    }
    if {$n} {
        $tree selection set h1
        $tree focus h1
        select_change
    }
    return $n
}

proc ::ide::compare_ui::selected_hunk {} {
    variable snapshot
    if {$snapshot eq {} || ![winfo exists .savedcompare.rows]} {return {}}
    set row [.savedcompare.rows selection]
    if {[llength $row] != 1 || ![regexp {^h([1-9][0-9]*)$} $row -> n]} {return {}}
    return [lindex [dict get $snapshot hunks] [expr {$n-1}]]
}

proc ::ide::compare_ui::clamp {w line} {
    set index [$w index "$line.0"]
    if {[$w compare $index > end-1c]} {return [$w index end-1c]}
    return $index
}

proc ::ide::compare_ui::select_change {} {
    variable mode
    variable snapshot
    set h [selected_hunk]
    if {$h eq {}} {
        if {[winfo exists .savedcompare.jump]} {.savedcompare.jump state disabled}
        if {[winfo exists .savedcompare.revert]} {.savedcompare.revert state disabled}
        return
    }
    lassign $h oldStart oldCount newStart newCount
    lassign [dict get $::ide::appearance::palettes $::ide::appearance::current] bg panel bar fg accent
    foreach {pane start count} [list saved $oldStart $oldCount live $newStart $newCount] {
        set w .savedcompare.$pane.text
        $w tag remove changed 1.0 end
        $w tag configure changed -background $accent -foreground [lindex [::ide::appearance::selection_colors $accent] 0]
        set index [clamp $w $start]
        if {$count} {$w tag add changed $index [clamp $w [expr {$start+$count}]]}
        $w see $index
    }
    .savedcompare.jump state !disabled
    .savedcompare.revert state [expr {$mode eq "saved" && ![dict get $snapshot coarse] ? "!disabled" : "disabled"}]
}

proc ::ide::compare_ui::click {x y} {
    set tree .savedcompare.rows
    set row [$tree identify item $x $y]
    if {$row eq {}} {return 0}
    $tree selection set $row
    return [activate]
}

proc ::ide::compare_ui::activate {} {
    variable tab
    variable doc
    variable snapshot
    variable mode
    set h [selected_hunk]
    if {$h eq {}} {return 0}
    if {![dict exists $::ide::ui::documents $tab] || ![winfo exists $tab.text]} {
        source_changed $tab 1
        return 0
    }
    set w $tab.text
    set count [$w count -chars 1.0 end-1c]
    if {[dict get $::ide::ui::documents $tab] ne $doc ||
        ($count ne {} && $count > $::ide::compare::maxBytes) ||
        [$w get 1.0 end-1c] ne [dict get $snapshot after]} {
        clear "Editor changed. Refresh comparison before navigation."
        return 0
    }
    if {$mode eq "disk"} {
        set observed [::ide::disk_review::probe [dict get $doc path] [expr {$::ide::disk_review::maxBytes+1}]]
        if {[dict get $observed status] ne "read" ||
            [dict get $observed bytes] ne [dict get $snapshot diskBytes]} {
            clear "Disk changed or unavailable. Refresh comparison."
            return 0
        }
    }
    lassign $h oldStart oldCount newStart newCount
    set navigationBefore [::ide::navigation_ui::capture]
    .editor select $tab
    ::ide::ui::selected
    $w tag remove sel 1.0 end
    $w mark set insert [clamp $w $newStart]
    $w see insert
    focus $w
    ::ide::ui::update_status
    ::ide::navigation_ui::record $navigationBefore
    return 1
}

# Direct navigation is deliberately recomputed from the active document
# and its remembered saved bytes on every invocation. It does not depend
# on the separate comparison window, read disk, or cache a live snapshot.
proc ::ide::compare_ui::jump_saved {direction} {
    set active [::ide::ui::active]
    if {$active eq {} || ![dict exists $::ide::ui::documents $active] ||
        ![winfo exists $active.text]} {return 0}
    set source [dict get $::ide::ui::documents $active]
    if {[dict get $source path] eq {}} {
        .status configure -text "Save this document before navigating saved changes."
        return 0
    }
    set w $active.text
    set count [$w count -chars 1.0 end-1c]
    if {$count ne {} && $count > $::ide::compare::maxBytes} {
        .status configure -text "Comparison is limited to 1 MiB and 10,000 logical lines per version."
        return 0
    }
    if {[catch {::ide::compare::snapshot $source [$w get 1.0 end-1c]} result]} {
        .status configure -text $result
        return 0
    }
    set anchors {}
    foreach h [dict get $result hunks] {
        lassign $h oldStart oldCount newStart newCount
        lappend anchors [clamp $w $newStart]
    }
    if {![llength $anchors]} {
        .status configure -text "No text differences against the saved snapshot."
        return 0
    }
    set cursor [$w index insert]
    if {[$w compare $cursor > end-1c]} {set cursor [$w index end-1c]}
    set choice [::ide::compare::change_target $anchors $cursor $direction]
    if {$choice eq {}} {
        .status configure -text [expr {[dict get $result coarse] ?
            "Already at the coarse differing region (exact line alignment exceeds comparison budget)." :
            "Already at the only changed region."}]
        return 0
    }
    set before [::ide::navigation_ui::capture]
    $w mark set insert [dict get $choice index]
    $w see insert
    focus $w
    ::ide::ui::update_status
    if {[dict get $result coarse]} {
        set message "Coarse differing region (exact line alignment exceeds comparison budget)"
    } else {
        set message "Saved change [dict get $choice ordinal]/[dict get $choice count]"
    }
    if {[dict get $choice wrapped]} {append message " (wrapped)"}
    .status configure -text "[.status cget -text] | $message"
    ::ide::navigation_ui::record $before
    return 1
}

# Called before and after the confirmation: a native modal dialog runs
# its own event loop. Never retarget a stale comparison or a different
# selected editor, even if it happens to contain identical text.
proc ::ide::compare_ui::revert_current {source saved comparison h} {
    variable tab
    variable doc
    variable snapshot
    variable mode
    if {![winfo exists .savedcompare.rows]} {return 0}
    if {$mode ne "saved" || $tab ne $source || $doc ne $saved ||
        $snapshot ne $comparison || [selected_hunk] ne $h} {
        .savedcompare.status configure -text "Comparison or selected change changed; select an exact saved change again."
        return 0
    }
    if {$source ne [::ide::ui::active] || ![dict exists $::ide::ui::documents $source] ||
        ![winfo exists $source.text]} {
        .savedcompare.status configure -text "Select the source editor before reverting its saved change."
        return 0
    }
    set w $source.text
    set count [$w count -chars 1.0 end-1c]
    if {[dict get $::ide::ui::documents $source] ne $saved ||
        ($count ne {} && $count > $::ide::compare::maxBytes) ||
        [$w get 1.0 end-1c] ne [dict get $comparison after]} {
        clear "Editor changed. Refresh comparison before reverting."
        return 0
    }
    if {[$w cget -state] ne "normal"} {
        .savedcompare.status configure -text "Source editor is not editable."
        return 0
    }
    return 1
}

proc ::ide::compare_ui::revert {} {
    variable mode
    variable tab
    variable doc
    variable snapshot
    if {![winfo exists .savedcompare.rows]} {return 0}
    set h [selected_hunk]
    if {$mode ne "saved" || $h eq {} || [dict get $snapshot coarse]} {
        .savedcompare.status configure -text "Only an exact selected saved change can be reverted."
        return 0
    }
    set source $tab
    set saved $doc
    set comparison $snapshot
    if {![revert_current $source $saved $comparison $h]} {return 0}
    if {[catch {::ide::compare::revert_plan $comparison $h} plan]} {
        .savedcompare.status configure -text $plan
        return 0
    }
    lassign $h os oc ns nc
    set w $source.text
    set start [dict get $plan start]
    set finish [dict get $plan finish]
    set original [dict get $plan original]
    set replacement [dict get $plan replacement]
    if {$original eq $replacement || [$w get $start $finish] ne $original} {
        clear "Saved change range no longer matches the editor. Refresh comparison."
        return 0
    }
    if {[tk_messageBox -parent .savedcompare -type yesno -icon question \
        -message "Restore this exact saved change in [::ide::ui::label $source]? Only the selected region is changed. The edit remains unsaved and can be undone."] ne "yes"} {
        return 0
    }
    if {![revert_current $source $saved $comparison $h]} {return 0}
    if {[$w get $start $finish] ne $original} {
        clear "Saved change range no longer matches the editor. Refresh comparison."
        return 0
    }
    $w edit separator
    $w replace $start $finish $replacement
    $w edit separator
    $w mark set insert [clamp $w $ns]
    $w see insert
    ::ide::ui::update_status
    ::ide::syntax_ui::schedule $source
    refresh
    set message "Restored one selected saved change (unsaved). Undo in the source editor restores the previous text."
    if {$snapshot eq {}} {append message " [.savedcompare.status cget -text]"}
    .savedcompare.status configure -text $message
    return 1
}
