# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::outline_ui {
    variable tab {}; variable path {}; variable snapshot {}; variable result {}; variable visible {}; variable query {}
}
proc ::ide::outline_ui::ensure_focus {} {
    if {[winfo exists .outline.query]} {focus .outline.query}
}
proc ::ide::outline_ui::open {} {
    if {[winfo exists .outline]} {refresh; raise .outline; after idle ::ide::outline_ui::ensure_focus; return 1}
    ::ide::appearance::toplevel_widget .outline; wm title .outline "Document Outline"; wm transient .outline .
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

# Separate project symbol picker: no dependency on editor tab order, no
# automatic reads on filter changes, no parsing/evaluation as a script.
# Project symbols require the full workspace profile.
if {[::ide::profile::allows workspace]} {
namespace eval ::ide::project_symbols {
    variable root {}; variable query {}; variable snapshot {}; variable visible {}
}
proc ::ide::project_symbols::live {path limit} {
    set tab [::ide::ui::find_path $path]
    if {$tab eq {}} {return {}}
    if {$tab ni [.editor tabs] || ![winfo exists $tab.text]} {error "Editor unavailable"}
    set count [$tab.text count -chars 1.0 end-1c]
    if {$count ne {} && $count > $limit} {error "Editor exceeds outline budget"}
    return [dict create tab $tab text [$tab.text get 1.0 end-1c]]
}
proc ::ide::project_symbols::release {} {
    variable snapshot {}; variable visible {}
}
proc ::ide::project_symbols::open {} {
    variable root; variable query
    if {[winfo exists .projectsymbols]} {destroy .projectsymbols}
    if {$::ide::files::root eq {}} {.status configure -text "Choose a project folder first."; return 0}
    set root $::ide::files::root
    set query {}
    ::ide::appearance::toplevel_widget .projectsymbols
    wm title .projectsymbols "Project Symbols"
    wm transient .projectsymbols .
    ttk::label .projectsymbols.root -text [::ide::editors_ui::show_text $root]
    ttk::entry .projectsymbols.query -textvariable ::ide::project_symbols::query -exportselection 0
    ttk::treeview .projectsymbols.rows -show headings -columns {name path line kind source} -selectmode browse -height 15 \
        -yscrollcommand {.projectsymbols.y set} -xscrollcommand {.projectsymbols.x set}
    foreach {column title width} {name Symbol 220 path Path 245 line Line 55 kind Kind 80 source Source 70} {
        .projectsymbols.rows heading $column -text $title
        .projectsymbols.rows column $column -width $width -stretch [expr {$column eq "name" || $column eq "path"}]
    }
    ttk::scrollbar .projectsymbols.y -orient vertical -command {.projectsymbols.rows yview}
    ttk::scrollbar .projectsymbols.x -orient horizontal -command {.projectsymbols.rows xview}
    ttk::label .projectsymbols.status -text "Lexical symbols, not a language server."
    ttk::button .projectsymbols.refresh -text "Refresh Project Symbols" -command ::ide::project_symbols::refresh
    ttk::button .projectsymbols.go -text Go -command ::ide::project_symbols::activate
    ttk::button .projectsymbols.close -text Close -command ::ide::project_symbols::dismiss
    grid .projectsymbols.root -row 0 -column 0 -columnspan 3 -sticky ew -padx 8
    grid .projectsymbols.query -row 1 -column 0 -columnspan 3 -sticky ew -padx 8
    grid .projectsymbols.rows -row 2 -column 0 -columnspan 3 -sticky nsew
    grid .projectsymbols.y -row 2 -column 3 -sticky ns
    grid .projectsymbols.x -row 3 -column 0 -columnspan 3 -sticky ew
    grid .projectsymbols.status -row 4 -column 0 -columnspan 3 -sticky ew -padx 8
    grid .projectsymbols.refresh .projectsymbols.go .projectsymbols.close -row 5 -sticky ew -padx 4 -pady 4
    grid rowconfigure .projectsymbols 2 -weight 1
    foreach column {0 1 2} {grid columnconfigure .projectsymbols $column -weight 1}
    bind .projectsymbols.query <Return> {::ide::project_symbols::activate; break}
    bind .projectsymbols.rows <Return> {::ide::project_symbols::activate; break}
    bind .projectsymbols.rows <Double-1> {::ide::project_symbols::click %x %y; break}
    bind .projectsymbols <Escape> {::ide::project_symbols::dismiss; break}
    bind .projectsymbols <Destroy> {if {"%W" eq ".projectsymbols"} {::ide::project_symbols::release}}
    wm protocol .projectsymbols WM_DELETE_WINDOW ::ide::project_symbols::dismiss
    ::ide::appearance::paint .projectsymbols
    refresh
    focus .projectsymbols.query
    return 1
}
proc ::ide::project_symbols::dismiss {} {
    release
    if {[winfo exists .projectsymbols]} {destroy .projectsymbols}
    set w [::ide::ui::widget]
    if {$w ne {} && [winfo exists $w]} {focus $w}
}
proc ::ide::project_symbols::stale {{message "Project or symbol source changed; refresh the index."}} {
    release
    if {[winfo exists .projectsymbols.rows]} {
        .projectsymbols.rows delete [.projectsymbols.rows children {}]
        .projectsymbols.go state disabled
        .projectsymbols.status configure -text $message
    }
    return 0
}
proc ::ide::project_symbols::refresh {} {
    variable root; variable snapshot
    if {![winfo exists .projectsymbols.rows]} {return 0}
    if {$root ne $::ide::files::root} {return [stale "Project folder changed; reopen Project Symbols."]}
    if {[catch {::ide::outline::project_scan $root ::ide::project_symbols::live} result]} {return [stale $result]}
    set snapshot $result
    filter
    return [llength [dict get $snapshot rows]]
}
proc ::ide::project_symbols::filter {args} {
    variable root; variable query; variable snapshot; variable visible
    if {![winfo exists .projectsymbols.rows]} {return 0}
    if {$root ne $::ide::files::root} {return [stale "Project folder changed; reopen Project Symbols."]}
    set t .projectsymbols.rows
    $t delete [$t children {}]
    set visible {}
    .projectsymbols.go state disabled
    if {$snapshot eq {}} {return 0}
    if {[catch {::ide::outline::project_filter [dict get $snapshot rows] $query} rows]} {
        .projectsymbols.status configure -text $rows; return 0
    }
    set visible $rows
    foreach row $visible {
        lassign $row path display source line kind name
        $t insert {} end -values [list [::ide::editors_ui::show_text $name] [::ide::editors_ui::show_text $display] $line $kind $source]
    }
    if {[llength $visible]} {
        set first [lindex [$t children {}] 0]; $t selection set $first; $t focus $first
        .projectsymbols.go state !disabled
    }
    set status "Showing [llength $visible] of [llength [dict get $snapshot rows]] symbols; [dict get $snapshot scanned] files scanned; [dict get $snapshot skipped] skipped"
    if {[dict get $snapshot truncated]} {append status "; index limits reached"}
    .projectsymbols.status configure -text $status
    return [llength $visible]
}
trace add variable ::ide::project_symbols::query write ::ide::project_symbols::filter
proc ::ide::project_symbols::click {x y} {
    set t .projectsymbols.rows; set id [$t identify item $x $y]
    if {$id eq {}} {return 0}; $t selection set $id; return [activate]
}
proc ::ide::project_symbols::activate {} {
    variable root; variable snapshot; variable visible
    if {![winfo exists .projectsymbols.rows]} {return 0}
    if {$root ne $::ide::files::root} {return [stale "Project folder changed; reopen Project Symbols."]}
    set t .projectsymbols.rows
    set i [lsearch -exact [$t children {}] [lindex [$t selection] 0]]
    if {$i < 0 || $i >= [llength $visible]} {return 0}
    lassign [lindex $visible $i] path display source line kind name
    if {[catch {
        set live [live $path 262144]
        set doc [::ide::outline::project_current $root $path [dict get $snapshot snapshots $path] $live]
    }]} {return [stale]}
    set before [::ide::navigation_ui::capture]
    if {$live eq {}} {
        set tab [::ide::ui::create $path $doc]
        ::ide::recent_ui::forget $path
    } else {set tab [dict get $live tab]}
    .editor select $tab
    ::ide::ui::selected
    $tab.text mark set insert $line.0
    $tab.text see insert
    ::ide::ui::update_status
    ::ide::navigation_ui::record $before
    dismiss
    return 1
}
}
