# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::outline_ui {
    variable tab {}; variable path {}; variable snapshot {}; variable result {}; variable visible {}; variable query {}
}
proc ::ide::outline_ui::ensure_focus {} {
    if {[winfo exists .outline.query]} {focus .outline.query}
}
proc ::ide::outline_ui::open {} {
    if {[winfo exists .outline]} {refresh; raise .outline; after idle ::ide::outline_ui::ensure_focus; return 1}
    toplevel .outline; wm title .outline "Document Outline"; wm transient .outline .
    ttk::label .outline.source -text {}
    ttk::entry .outline.query -textvariable ::ide::outline_ui::query
    ttk::treeview .outline.rows -columns {line kind title} -show headings -selectmode browse -height 15 -yscrollcommand {.outline.y set} -xscrollcommand {.outline.x set}
    foreach {id title width} {line Line 60 kind Kind 90 title Name 340} {
        .outline.rows heading $id -text $title
        .outline.rows column $id -width $width -stretch [expr {$id eq "title"}]
    }
    ttk::scrollbar .outline.y -orient vertical -command {.outline.rows yview}
    ttk::scrollbar .outline.x -orient horizontal -command {.outline.rows xview}
    ttk::label .outline.status -text {}
    ttk::button .outline.refresh -text "Refresh Current Editor" -command ::ide::outline_ui::refresh
    ttk::button .outline.go -text Go -command ::ide::outline_ui::activate
    ttk::button .outline.close -text Close -command ::ide::outline_ui::dismiss
    grid .outline.source -row 0 -column 0 -columnspan 3 -sticky ew -padx 8
    grid .outline.query -row 1 -column 0 -columnspan 3 -sticky ew -padx 8
    grid .outline.rows -row 2 -column 0 -columnspan 3 -sticky nsew
    grid .outline.y -row 2 -column 3 -sticky ns
    grid .outline.x -row 3 -column 0 -columnspan 3 -sticky ew
    grid .outline.status -row 4 -column 0 -columnspan 3 -sticky ew -padx 8
    grid .outline.refresh -row 5 -column 0 -sticky ew -padx 3
    grid .outline.go -row 5 -column 1 -sticky ew -padx 3
    grid .outline.close -row 5 -column 2 -sticky ew -padx 3
    grid rowconfigure .outline 2 -weight 1
    foreach i {0 1 2} {grid columnconfigure .outline $i -weight 1}
    bind .outline.query <Return> {::ide::outline_ui::activate; break}
    bind .outline.rows <Return> {::ide::outline_ui::activate; break}
    bind .outline.rows <Double-1> {::ide::outline_ui::click %x %y; break}
    bind .outline <Escape> {::ide::outline_ui::dismiss; break}
    bind .outline <Destroy> {if {"%W" eq ".outline"} {::ide::outline_ui::release}}
    wm protocol .outline WM_DELETE_WINDOW ::ide::outline_ui::dismiss
    refresh; after idle ::ide::outline_ui::ensure_focus; return 1
}
proc ::ide::outline_ui::release {} {
    variable tab; variable path; variable snapshot; variable result; variable visible
    set tab {}; set path {}; set snapshot {}; set result {}; set visible {}
}
proc ::ide::outline_ui::reset {} {
    release
    if {[winfo exists .outline.rows]} {.outline.rows delete [.outline.rows children {}]; .outline.go state disabled}
}
proc ::ide::outline_ui::dismiss {} {reset; if {[winfo exists .outline]} {destroy .outline}}
proc ::ide::outline_ui::invalidate {changed} {
    variable tab
    if {$tab ne {} && $tab eq $changed} {
        reset
        if {[winfo exists .outline.status]} {.outline.status configure -text "Document changed; refresh the current editor."}
    }
}
proc ::ide::outline_ui::refresh {} {
    variable tab; variable path; variable snapshot; variable result; variable query
    reset
    if {![winfo exists .outline.rows]} {return 0}
    set query {}
    set selected [::ide::ui::active]
    if {$selected eq {} || ![dict exists $::ide::ui::documents $selected] || ![winfo exists $selected.text]} {
        .outline.source configure -text {}; .outline.status configure -text "No current editor."; return 0
    }
    set w $selected.text; set p [dict get $::ide::ui::documents $selected path]; set mode [::ide::outline::mode $p]
    .outline.source configure -text "[::ide::ui::label $selected] ($mode)"
    if {$mode eq "none"} {.outline.status configure -text "Outline supports named Markdown, Tcl/Tk, and C/C++ documents."; return 0}
    set count [$w count -chars 1.0 end-1c]
    if {$count ne {} && $count > 262144} {.outline.status configure -text "Outline is limited to 262,144 characters."; return 0}
    set text [$w get 1.0 end-1c]
    if {[catch {::ide::outline::scan $text $mode} scanned]} {.outline.status configure -text $scanned; return 0}
    set tab $selected; set path $p; set snapshot $text; set result $scanned
    filter; return 1
}
proc ::ide::outline_ui::filter {} {
    variable result; variable visible; variable query
    if {![winfo exists .outline.rows]} {return 0}
    set t .outline.rows; $t delete [$t children {}]; set visible {}; .outline.go state disabled
    if {$result eq {}} {return 0}
    if {[catch {::ide::outline::filter [dict get $result rows] $query} rows]} {.outline.status configure -text $rows; return 0}
    set visible $rows
    foreach row $visible {$t insert {} end -values $row}
    if {[llength $visible]} {set first [lindex [$t children {}] 0]; $t selection set $first; $t focus $first; .outline.go state !disabled}
    set n [llength [dict get $result rows]]
    .outline.status configure -text "Showing [llength $visible] of $n indexed ([dict get $result count] detected); lexical outline"
    return 1
}
proc ::ide::outline_ui::query_changed {args} {filter}
trace add variable ::ide::outline_ui::query write ::ide::outline_ui::query_changed
proc ::ide::outline_ui::click {x y} {
    set t .outline.rows; set id [$t identify item $x $y]
    if {$id eq {}} {return 0}; $t selection set $id; return [activate]
}
proc ::ide::outline_ui::activate {} {
    variable tab; variable path; variable snapshot; variable visible
    if {![winfo exists .outline.rows]} {return 0}
    if {$tab eq {} || $tab ne [::ide::ui::active] || ![dict exists $::ide::ui::documents $tab] || ![winfo exists $tab.text] || [dict get $::ide::ui::documents $tab path] ne $path} {
        .outline.status configure -text "Editor changed; refresh before navigating."; return 0
    }
    set w $tab.text; set count [$w count -chars 1.0 end-1c]
    if {($count ne {} && $count > 262144) || [$w get 1.0 end-1c] ne $snapshot} {
        .outline.status configure -text "Document changed; refresh before navigating."; return 0
    }
    set t .outline.rows; set i [lsearch -exact [$t children {}] [lindex [$t selection] 0]]
    if {$i < 0 || $i >= [llength $visible]} {return 0}
    set before [::ide::navigation_ui::capture]; set line [lindex [lindex $visible $i] 0]
    $w mark set insert $line.0; $w see insert; focus $w; ::ide::ui::update_status
    ::ide::navigation_ui::record $before; return 1
}
