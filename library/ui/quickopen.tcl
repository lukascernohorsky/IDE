# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::quickopen_ui {
    variable root {}
    variable snapshot {}
    variable matches {}
    variable query {}
}
proc ::ide::quickopen_ui::query_changed {args} {filter}
trace add variable ::ide::quickopen_ui::query write ::ide::quickopen_ui::query_changed

proc ::ide::quickopen_ui::open {} {
    variable root
    variable query
    if {[winfo exists .quickopen]} {destroy .quickopen}
    if {$::ide::files::root eq {}} {
        .status configure -text "Quick Open: choose a project folder first."
        return 0
    }
    set root $::ide::files::root
    set query {}
    ::ide::appearance::toplevel_widget .quickopen
    wm title .quickopen "Quick Open"
    wm transient .quickopen .
    ttk::label .quickopen.prompt -text "Filename or relative path"
    ttk::entry .quickopen.query -textvariable ::ide::quickopen_ui::query
    ttk::treeview .quickopen.results -show tree -selectmode browse -height 12 \
        -yscrollcommand {.quickopen.y set} -xscrollcommand {.quickopen.x set}
    ttk::scrollbar .quickopen.y -orient vertical -command {.quickopen.results yview}
    ttk::scrollbar .quickopen.x -orient horizontal -command {.quickopen.results xview}
    ttk::label .quickopen.status -text ""
    ttk::button .quickopen.refresh -text Refresh -command ::ide::quickopen_ui::refresh
    ttk::button .quickopen.open -text Open -command ::ide::quickopen_ui::activate
    ttk::button .quickopen.cancel -text Cancel -command ::ide::quickopen_ui::dismiss
    grid .quickopen.prompt -row 0 -column 0 -columnspan 3 -sticky w -padx 8 -pady 3
    grid .quickopen.query -row 1 -column 0 -columnspan 3 -sticky ew -padx 8 -pady 3
    grid .quickopen.results -row 2 -column 0 -columnspan 3 -sticky nsew
    grid .quickopen.y -row 2 -column 3 -sticky ns
    grid .quickopen.x -row 3 -column 0 -columnspan 3 -sticky ew
    grid .quickopen.status -row 4 -column 0 -columnspan 3 -sticky ew -padx 8 -pady 3
    grid .quickopen.refresh .quickopen.open .quickopen.cancel -row 5 -sticky ew -padx 4 -pady 4
    grid rowconfigure .quickopen 2 -weight 1
    grid columnconfigure .quickopen 0 -weight 1
    grid columnconfigure .quickopen 1 -weight 1
    grid columnconfigure .quickopen 2 -weight 1
    bind .quickopen.query <Down> {::ide::quickopen_ui::move 1; break}
    bind .quickopen.query <Up> {::ide::quickopen_ui::move -1; break}
    bind .quickopen.query <Return> {::ide::quickopen_ui::activate; break}
    bind .quickopen.results <Return> {::ide::quickopen_ui::activate; break}
    bind .quickopen.results <Double-1> {::ide::quickopen_ui::click %x %y; break}
    bind .quickopen <Escape> {::ide::quickopen_ui::dismiss; break}
    refresh
    focus .quickopen.query
    return 1
}
proc ::ide::quickopen_ui::dismiss {} {
    if {[winfo exists .quickopen]} {destroy .quickopen}
    set w [::ide::ui::widget]
    if {$w ne {} && [winfo exists $w]} {focus $w}
}
proc ::ide::quickopen_ui::refresh {} {
    variable root
    variable snapshot
    set snapshot {}
    if {$root ne $::ide::files::root} {
        filter
        return
    }
    if {[catch {::ide::quickopen::scan $root} snapshot]} {
        set message $snapshot
        set snapshot {}
        filter
        .quickopen.status configure -text $message
        return
    }
    filter 1
}
proc ::ide::quickopen_ui::filter {{preserve 0}} {
    variable root
    variable snapshot
    variable matches
    variable query
    if {![winfo exists .quickopen.results] || ![winfo exists .quickopen.open] || ![winfo exists .quickopen.status]} {return}
    set tree .quickopen.results
    set selected {}
    if {$preserve} {
        set at [lsearch -exact [$tree children {}] [lindex [$tree selection] 0]]
        if {$at >= 0 && $at < [llength $matches]} {
            set selected [lindex $matches $at]
        }
    }
    set matches {}
    $tree delete [$tree children {}]
    .quickopen.open state disabled
    if {$root ne $::ide::files::root} {
        .quickopen.status configure -text "Project folder changed; reopen Quick Open."
        return
    }
    if {$snapshot eq {}} {return}
    if {[catch {::ide::quickopen::filter [dict get $snapshot paths] $query} result]} {
        .quickopen.status configure -text $result
        return
    }
    set matches [dict get $result matches]
    set width 250
    foreach entry $matches {
        # Escape control characters for display only, leaving activation
        # attached to the original path components (never the displayed text).
        set label [string map [list "\n" {\n} "\r" {\r} "\t" {\t}] [lindex $entry 0]]
        $tree insert {} end -text $label
        set width [expr {max($width, [font measure TkDefaultFont $label] + 30)}]
    }
    $tree column #0 -width $width -minwidth $width -stretch 1
    if {[llength $matches]} {
        set at [lsearch -exact $matches $selected]
        if {$at < 0} {set at 0}
        set item [lindex [$tree children {}] $at]
        $tree selection set $item
        $tree focus $item
        $tree see $item
        .quickopen.open state !disabled
    }
    set status "Showing [llength $matches] of [dict get $result count] matches"
    if {[dict get $snapshot truncated]} {append status "; workspace index limited"}
    if {[dict get $snapshot skipped]} {append status "; [dict get $snapshot skipped] entries skipped"}
    .quickopen.status configure -text $status
}
proc ::ide::quickopen_ui::move {delta} {
    set tree .quickopen.results
    set children [$tree children {}]
    if {$children eq {}} {return}
    set at [lsearch -exact $children [lindex [$tree selection] 0]]
    set at [expr {max(0, min([llength $children]-1, $at+$delta))}]
    set item [lindex $children $at]
    $tree selection set $item
    $tree focus $item
    $tree see $item
}
proc ::ide::quickopen_ui::click {x y} {
    set tree .quickopen.results
    set item [$tree identify item $x $y]
    if {$item eq {}} {return}
    $tree selection set $item
    activate
}
proc ::ide::quickopen_ui::activate {} {
    variable root
    variable matches
    if {$root ne $::ide::files::root} {filter; return 0}
    set tree .quickopen.results
    set selected [lindex [$tree selection] 0]
    set index [lsearch -exact [$tree children {}] $selected]
    if {$index < 0 || $index >= [llength $matches]} {return 0}
    if {[catch {::ide::quickopen::resolve $root [lindex [lindex $matches $index] 1]} path]} {
        .quickopen.status configure -text $path
        return 0
    }
    # Reuse the normal document-opening path, including open-tab detection
    # and document decoding/size guards. Do not reload or discard dirty tabs.
    set navigationBefore [::ide::navigation_ui::capture]
    if {[::ide::ui::open_file $path] eq {}} {return 0}
    dismiss
    ::ide::navigation_ui::record $navigationBefore
    return 1
}
