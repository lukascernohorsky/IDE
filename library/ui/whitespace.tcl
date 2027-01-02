# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::whitespace_ui {
    variable tab {}; variable path {}; variable snapshot {}; variable rows {}
    variable kind all; variable limit 100
}
proc ::ide::whitespace_ui::open {} {
    if {[winfo exists .whitespace]} {refresh; raise .whitespace; return 1}
    ::ide::appearance::toplevel_widget .whitespace
    wm title .whitespace "Review Whitespace"
    wm transient .whitespace .
    ttk::label .whitespace.source -text {}
    ttk::label .whitespace.kindlabel -text "Finding:"
    ttk::combobox .whitespace.kind -state readonly -width 10 -values {all trailing mixed long} -textvariable ::ide::whitespace_ui::kind
    ttk::label .whitespace.limitlabel -text "Line length:"
    ttk::combobox .whitespace.limit -state readonly -width 5 -values {80 100 120 160} -textvariable ::ide::whitespace_ui::limit
    ttk::treeview .whitespace.rows -columns {line col kind detail} -show headings -height 15 -selectmode browse -yscrollcommand {.whitespace.y set}
    foreach {id name width} {line Line 60 col Column 70 kind Finding 100 detail Detail 260} {
        .whitespace.rows heading $id -text $name
        .whitespace.rows column $id -width $width -stretch [expr {$id eq "detail"}]
    }
    ttk::scrollbar .whitespace.y -orient vertical -command {.whitespace.rows yview}
    ttk::label .whitespace.status -text {} -wraplength 450
    ttk::button .whitespace.refresh -text "Refresh Current Editor" -command ::ide::whitespace_ui::refresh
    ttk::button .whitespace.go -text Go -command ::ide::whitespace_ui::activate
    ttk::button .whitespace.close -text Close -command {destroy .whitespace}
    grid .whitespace.source -row 0 -column 0 -columnspan 4 -sticky ew -padx 8
    grid .whitespace.kindlabel -row 1 -column 0 -sticky e
    grid .whitespace.kind -row 1 -column 1 -sticky w
    grid .whitespace.limitlabel -row 1 -column 2 -sticky e
    grid .whitespace.limit -row 1 -column 3 -sticky w
    grid .whitespace.rows -row 2 -column 0 -columnspan 4 -sticky nsew
    grid .whitespace.y -row 2 -column 4 -sticky ns
    grid .whitespace.status -row 3 -column 0 -columnspan 4 -sticky ew -padx 8
    grid .whitespace.refresh -row 4 -column 0 -columnspan 2 -sticky ew
    grid .whitespace.go -row 4 -column 2 -sticky ew
    grid .whitespace.close -row 4 -column 3 -sticky ew
    grid rowconfigure .whitespace 2 -weight 1
    foreach i {0 1 2 3} {grid columnconfigure .whitespace $i -weight 1}
    foreach field {kind limit} {
        bind .whitespace.$field <<ComboboxSelected>> {::ide::whitespace_ui::refresh}
    }
    bind .whitespace.rows <Return> {::ide::whitespace_ui::activate; break}
    bind .whitespace.rows <Double-1> {::ide::whitespace_ui::click %x %y; break}
    bind .whitespace <Escape> {destroy .whitespace; break}
    bind .whitespace <Destroy> {if {"%W" eq ".whitespace"} {::ide::whitespace_ui::release}}
    refresh
    return 1
}
proc ::ide::whitespace_ui::release {} {
    variable tab; variable path; variable snapshot; variable rows
    set tab {}; set path {}; set snapshot {}; set rows {}
}
proc ::ide::whitespace_ui::reset {} {
    release
    if {[winfo exists .whitespace.rows]} {
        .whitespace.rows delete [.whitespace.rows children {}]
        .whitespace.go state disabled
    }
}
proc ::ide::whitespace_ui::invalidate {changed} {
    variable tab
    if {$tab ne {} && $tab eq $changed} {
        reset
        if {[winfo exists .whitespace.status]} {
            .whitespace.status configure -text "Document changed; refresh the current editor."
        }
    }
}
proc ::ide::whitespace_ui::refresh {} {
    variable tab; variable path; variable snapshot; variable rows; variable kind; variable limit
    reset
    if {![winfo exists .whitespace.rows]} {return 0}
    set selected [::ide::ui::active]
    if {$selected eq {} || ![dict exists $::ide::ui::documents $selected] || ![winfo exists $selected.text]} {
        .whitespace.source configure -text {}
        .whitespace.status configure -text "No current editor."
        return 0
    }
    set w $selected.text
    .whitespace.source configure -text [::ide::ui::label $selected]
    set n [$w count -chars 1.0 end-1c]
    if {$n ne {} && $n > 262144} {
        .whitespace.status configure -text "Review is limited to 262,144 characters."
        return 0
    }
    set text [$w get 1.0 end-1c]
    if {[catch {::ide::view::whitespace_review $text $limit $kind} result]} {
        .whitespace.status configure -text $result
        return 0
    }
    set tab $selected; set path [dict get $::ide::ui::documents $selected path]; set snapshot $text
    set rows [dict get $result rows]
    set t .whitespace.rows
    foreach row $rows {$t insert {} end -values $row}
    if {[llength $rows]} {
        set first [lindex [$t children {}] 0]
        $t selection set $first; $t focus $first; .whitespace.go state !disabled
    }
    .whitespace.status configure -text "Showing [llength $rows] of [dict get $result count] findings; lexical review (not syntax errors)."
    return 1
}
proc ::ide::whitespace_ui::activate {} {
    variable tab; variable path; variable snapshot; variable rows
    if {![winfo exists .whitespace.rows]} {return 0}
    if {$tab eq {} || $tab ne [::ide::ui::active] || ![dict exists $::ide::ui::documents $tab] ||
        ![winfo exists $tab.text] || [dict get $::ide::ui::documents $tab path] ne $path} {
        .whitespace.status configure -text "Editor changed; refresh before navigating."
        return 0
    }
    set w $tab.text; set count [$w count -chars 1.0 end-1c]
    if {($count ne {} && $count > 262144) || [$w get 1.0 end-1c] ne $snapshot} {
        .whitespace.status configure -text "Document changed; refresh before navigating."
        return 0
    }
    set t .whitespace.rows; set i [lsearch -exact [$t children {}] [lindex [$t selection] 0]]
    if {$i < 0 || $i >= [llength $rows]} {return 0}
    lassign [lindex $rows $i] line col
    set before [::ide::navigation_ui::capture]
    $w mark set insert $line.[expr {$col-1}]
    $w see insert; focus $w; ::ide::ui::update_status
    ::ide::navigation_ui::record $before
    return 1
}
proc ::ide::whitespace_ui::click {x y} {
    set t .whitespace.rows; set id [$t identify item $x $y]
    if {$id eq {}} {return 0}
    $t selection set $id
    return [activate]
}
