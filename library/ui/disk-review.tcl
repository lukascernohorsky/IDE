# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::disk_review_ui {variable identities {}}
proc ::ide::disk_review_ui::destroyed {w} {
    if {$w eq ".diskreview"} {variable identities {}}
}
proc ::ide::disk_review_ui::dismiss {} {
    if {[winfo exists .diskreview]} {destroy .diskreview}
    set w [::ide::ui::widget]
    if {[winfo exists $w]} {focus $w}
}
proc ::ide::disk_review_ui::sync {} {
    variable identities
    if {![winfo exists .diskreview.rows]} {return}
    set row [lindex [.diskreview.rows selection] 0]
    .diskreview.compare state [expr {[dict exists $identities $row] ? "!disabled" : "disabled"}]
}
proc ::ide::disk_review_ui::scan {} {
    variable identities
    set identities {}
    set tree .diskreview.rows
    $tree delete [$tree children {}]
    set remaining $::ide::disk_review::budget
    set named 0
    set changed 0
    set unknown 0
    set limited 0
    foreach tab [.editor tabs] {
        if {![dict exists $::ide::ui::documents $tab] || ![winfo exists $tab.text]} {continue}
        set doc [dict get $::ide::ui::documents $tab]
        set path [dict get $doc path]
        if {$path eq {}} {continue}
        if {$named >= 64} {set limited 1; break}
        incr named
        set result [::ide::disk_review::inspect $doc $remaining]
        incr remaining -[dict get $result charge]
        set status [dict get $result status]
        if {$status in {changed format-only changed-unsupported}} {
            incr changed
        } elseif {$status ne "unchanged"} {incr unknown}
        set row [$tree insert {} end -text [::ide::editors_ui::show_text [::ide::ui::label $tab]] \
            -values [list [::ide::editors_ui::show_text $path] [::ide::disk_review::label $status]]]
        dict set identities $row [list $tab $path]
    }
    set status "$named named editors checked: $changed changed, $unknown unavailable or limited. Refresh explicitly for current status."
    if {$limited} {append status " (first 64 named tabs)"}
    .diskreview.status configure -text $status
    set row [lindex [$tree children {}] 0]
    if {$row ne {}} {$tree selection set $row; $tree focus $row}
    sync
    return $named
}
proc ::ide::disk_review_ui::compare {} {
    variable identities
    set row [lindex [.diskreview.rows selection] 0]
    if {![dict exists $identities $row]} {return 0}
    lassign [dict get $identities $row] tab path
    if {$tab ni [.editor tabs] || ![dict exists $::ide::ui::documents $tab] ||
        ![winfo exists $tab.text] || [dict get $::ide::ui::documents $tab path] ne $path} {
        source_changed $tab
        return 0
    }
    return [::ide::compare_ui::open disk $tab]
}
proc ::ide::disk_review_ui::click {x y} {
    set row [.diskreview.rows identify item $x $y]
    if {$row eq {}} {return 0}
    .diskreview.rows selection set $row
    return [compare]
}
proc ::ide::disk_review_ui::source_changed {tab} {
    variable identities
    if {![winfo exists .diskreview.rows]} {return}
    set removed 0
    dict for {row identity} $identities {
        if {[lindex $identity 0] eq $tab} {
            .diskreview.rows delete $row
            dict unset identities $row
            set removed 1
        }
    }
    if {$removed} {.diskreview.status configure -text "Editor changed. Refresh list."; sync}
}
proc ::ide::disk_review_ui::open {} {
    if {[winfo exists .diskreview]} {destroy .diskreview}
    ::ide::appearance::toplevel_widget .diskreview
    wm title .diskreview "Review Open File Changes"
    wm transient .diskreview .
    ttk::label .diskreview.prompt -text "Compare current disk bytes to last opened/saved snapshots. No buffer or file changes." -wraplength 720
    ttk::treeview .diskreview.rows -show {tree headings} -columns {path status} -selectmode browse \
        -height 12 -yscrollcommand {.diskreview.y set} -xscrollcommand {.diskreview.x set}
    foreach {column title width} {#0 Editor 145 path {Saved path} 330 status {Disk status} 230} {
        .diskreview.rows heading $column -text $title
        .diskreview.rows column $column -width $width
    }
    ttk::scrollbar .diskreview.y -orient vertical -command {.diskreview.rows yview}
    ttk::scrollbar .diskreview.x -orient horizontal -command {.diskreview.rows xview}
    ttk::label .diskreview.status -text {} -wraplength 720
    ttk::button .diskreview.refresh -text Refresh -command ::ide::disk_review_ui::scan
    ttk::button .diskreview.compare -text "Compare Selected with Disk" -command ::ide::disk_review_ui::compare
    ttk::button .diskreview.close -text Close -command ::ide::disk_review_ui::dismiss
    grid .diskreview.prompt -row 0 -column 0 -columnspan 3 -sticky ew -padx 8 -pady 3
    grid .diskreview.rows -row 1 -column 0 -columnspan 3 -sticky nsew
    grid .diskreview.y -row 1 -column 3 -sticky ns
    grid .diskreview.x -row 2 -column 0 -columnspan 3 -sticky ew
    grid .diskreview.status -row 3 -column 0 -columnspan 3 -sticky ew -padx 8 -pady 3
    grid .diskreview.refresh .diskreview.compare .diskreview.close -row 4 -sticky ew -padx 4 -pady 4
    grid rowconfigure .diskreview 1 -weight 1
    foreach c {0 1 2} {grid columnconfigure .diskreview $c -weight 1}
    bind .diskreview.rows <<TreeviewSelect>> {::ide::disk_review_ui::sync}
    bind .diskreview.rows <Return> {::ide::disk_review_ui::compare; break}
    bind .diskreview.rows <Double-1> {::ide::disk_review_ui::click %x %y; break}
    bind .diskreview <Escape> {::ide::disk_review_ui::dismiss; break}
    bind .diskreview <Destroy> {::ide::disk_review_ui::destroyed %W}
    wm protocol .diskreview WM_DELETE_WINDOW ::ide::disk_review_ui::dismiss
    ::ide::appearance::paint .diskreview
    scan
    focus .diskreview.rows
    return 1
}
