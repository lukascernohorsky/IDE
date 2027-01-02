# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::diagnostics_ui {
    variable root {}; variable revision 0; variable log {text {} dropping 0 truncated 0}
    variable complete 1; variable shownRevision -1; variable entries {}
}
proc ::ide::diagnostics_ui::begin {path} {
    variable root; variable revision; variable log; variable complete
    set root $path; set log {text {} dropping 0 truncated 0}; set complete 0; incr revision
}
proc ::ide::diagnostics_ui::capture {kind value} {
    variable root; variable revision; variable log; variable complete
    if {$root eq {} || $complete} {return}
    if {$kind eq "output"} {
        set log [::ide::diagnostics::append_log $log $value]
    } elseif {$kind eq "ended"} {set complete 1} else {return}
    incr revision
}
proc ::ide::diagnostics_ui::clear {} {
    variable revision; variable log; variable complete
    set dropping [expr {!$complete && ([dict get $log dropping] || ([dict get $log text] ne {} && [string index [dict get $log text] end] ne "\n"))}]
    set log [dict create text {} dropping $dropping truncated 0]; incr revision
}
proc ::ide::diagnostics_ui::open {} {
    if {[winfo exists .diagnostics]} {refresh; raise .diagnostics; return 1}
    ::ide::appearance::toplevel_widget .diagnostics; wm title .diagnostics "Build Diagnostics"; wm transient .diagnostics .
    ttk::treeview .diagnostics.rows -columns {path line col level msg} -show headings -selectmode browse -height 12 -yscrollcommand {.diagnostics.y set} -xscrollcommand {.diagnostics.x set}
    foreach {id title width} {path Source 220 line Line 55 col Column 65 level Severity 100 msg Message 420} {
        .diagnostics.rows heading $id -text $title
        .diagnostics.rows column $id -width $width -stretch [expr {$id in {path msg}}]
    }
    ttk::scrollbar .diagnostics.y -orient vertical -command {.diagnostics.rows yview}
    ttk::scrollbar .diagnostics.x -orient horizontal -command {.diagnostics.rows xview}
    ttk::label .diagnostics.status -text {}
    ttk::button .diagnostics.refresh -text Refresh -command ::ide::diagnostics_ui::refresh
    ttk::button .diagnostics.open -text "Open Source" -command ::ide::diagnostics_ui::activate
    ttk::button .diagnostics.close -text Close -command {destroy .diagnostics}
    grid .diagnostics.rows -row 0 -column 0 -columnspan 3 -sticky nsew
    grid .diagnostics.y -row 0 -column 3 -sticky ns
    grid .diagnostics.x -row 1 -column 0 -columnspan 3 -sticky ew
    grid .diagnostics.status -row 2 -column 0 -columnspan 3 -sticky ew -padx 8
    grid .diagnostics.refresh .diagnostics.open .diagnostics.close -row 3 -sticky ew -padx 4 -pady 4
    grid rowconfigure .diagnostics 0 -weight 1
    foreach i {0 1 2} {grid columnconfigure .diagnostics $i -weight 1}
    bind .diagnostics.rows <Return> {::ide::diagnostics_ui::activate; break}
    bind .diagnostics.rows <Double-1> {::ide::diagnostics_ui::click %x %y; break}
    bind .diagnostics <Escape> {destroy .diagnostics; break}
    refresh; after idle {if {[winfo exists .diagnostics.rows]} {focus .diagnostics.rows}}; return 1
}
proc ::ide::diagnostics_ui::refresh {} {
    variable root; variable revision; variable shownRevision; variable log; variable complete; variable entries
    if {![winfo exists .diagnostics.rows]} {return 0}
    set t .diagnostics.rows; $t delete [$t children {}]; set entries {}; set shownRevision -1
    .diagnostics.open state disabled
    if {$root eq {} || $root ne $::ide::files::root} {.diagnostics.status configure -text "No diagnostics for this workspace. Run a task first."; return 0}
    set results [::ide::diagnostics::parse [dict get $log text] $complete]
    set entries [dict get $results entries]; set shownRevision $revision
    foreach e $entries {$t insert {} end -values [list [dict get $e path] [dict get $e line] [dict get $e column] [dict get $e severity] [dict get $e message]]}
    if {[llength $entries]} {
        set first [lindex [$t children {}] 0]; $t selection set $first; $t focus $first
        .diagnostics.open state !disabled
    }
    set label "Showing [llength $entries] of [dict get $results count] diagnostics"
    if {[dict get $log truncated]} {append label "; output limited"}; if {!$complete} {append label "; task running, refresh for updates"}
    .diagnostics.status configure -text $label; return 1
}
proc ::ide::diagnostics_ui::click {x y} {
    set t .diagnostics.rows; set id [$t identify item $x $y]
    if {$id eq {}} {return 0}; $t selection set $id; return [activate]
}
proc ::ide::diagnostics_ui::activate {} {
    variable root; variable revision; variable shownRevision; variable entries
    if {![winfo exists .diagnostics.rows]} {return 0}
    if {$root eq {} || $root ne $::ide::files::root || $revision != $shownRevision} {.diagnostics.status configure -text "Diagnostics changed; refresh before opening."; return 0}
    set t .diagnostics.rows; set i [lsearch -exact [$t children {}] [lindex [$t selection] 0]]
    if {$i < 0 || $i >= [llength $entries]} {return 0}
    set e [lindex $entries $i]
    if {[catch {::ide::diagnostics::resolve $root [dict get $e path]} path]} {.diagnostics.status configure -text $path; return 0}
    if {[::ide::ui::find_path $path] eq {} && ([catch {file size $path} bytes] || $bytes > 1048576)} {.diagnostics.status configure -text "Source file unavailable or larger than 1 MiB."; return 0}
    set before [::ide::navigation_ui::capture]; set tab [::ide::ui::open_file $path]
    if {$tab eq {}} {return 0}
    if {$root ne $::ide::files::root || $revision != $shownRevision} {return 0}
    set w $tab.text; set last [lindex [split [$w index end-1c] .] 0]
    if {[catch {::ide::document::line_number [dict get $e line] $last} line]} {.diagnostics.status configure -text "Source line no longer exists."; return 0}
    $w mark set insert $line.0; $w see insert; focus $w; ::ide::ui::update_status
    ::ide::navigation_ui::record $before
    return 1
}
