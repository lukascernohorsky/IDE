# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::tasks_ui {
    variable build {}
    variable run {}
    variable root {}
    variable baseline {}
    variable active 0
    variable confirming 0
}
proc ::ide::tasks_ui::draft {} {
    return [list version 1 build $::ide::tasks_ui::build run $::ide::tasks_ui::run]
}
proc ::ide::tasks_ui::dirty {} {
    variable baseline
    if {$baseline eq {}} {return 0}
    set data [dict get $baseline data]
    expr {$::ide::tasks_ui::build ne [dict get $data build] ||
          $::ide::tasks_ui::run ne [dict get $data run]}
}
proc ::ide::tasks_ui::adopt {workspace snapshot} {
    variable root
    variable build
    variable run
    variable baseline
    set root $workspace
    set baseline $snapshot
    set build [dict get $snapshot data build]
    set run [dict get $snapshot data run]
}
proc ::ide::tasks_ui::prepare {} {
    variable root
    variable active
    variable baseline
    set workspace $::ide::files::root
    if {$workspace eq {}} {error "Open a folder first"}
    if {$active && $workspace ne $root} {error "Stop the active task first"}
    if {$root ne $workspace && [dirty]} {error "Review or discard the previous workspace task draft first"}
    if {$root ne $workspace && [winfo exists .tasks]} {error "Reload task settings for the selected workspace first"}
    set snapshot [::ide::tasks::snapshot $workspace]
    if {$workspace eq $root && $snapshot eq $baseline} {return}
    if {[dirty]} {error "Task file changed; reload settings before continuing"}
    adopt $workspace $snapshot
}
proc ::ide::tasks_ui::open {} {
    if {[winfo exists .tasks]} {raise .tasks; return}
    if {[catch {prepare} message]} {tk_messageBox -parent . -icon error -message $message; return}
    ::ide::appearance::toplevel_widget .tasks
    wm title .tasks "Project build settings"
    wm transient .tasks .
    ttk::label .tasks.workspace -textvariable ::ide::tasks_ui::root -wraplength 500
    ttk::label .tasks.buildlabel -text "Build command (Tcl argument list)"
    ttk::entry .tasks.build -textvariable ::ide::tasks_ui::build -width 65
    ttk::label .tasks.runlabel -text "Run command (Tcl argument list)"
    ttk::entry .tasks.run -textvariable ::ide::tasks_ui::run
    ttk::button .tasks.save -text Save -command ::ide::tasks_ui::save
    ttk::button .tasks.reload -text Reload -command ::ide::tasks_ui::reload
    ttk::button .tasks.close -text Close -command ::ide::tasks_ui::close
    wm protocol .tasks WM_DELETE_WINDOW ::ide::tasks_ui::close
    foreach w {workspace buildlabel build runlabel run save reload close} {pack .tasks.$w -fill x -padx 8 -pady 3}
}
proc ::ide::tasks_ui::reload {} {
    variable active
    variable root
    variable baseline
    if {$active} {
        tk_messageBox -parent .tasks -icon error -message "Stop the active task first"
        return 0
    }
    set workspace $::ide::files::root
    set before [draft]
    set oldRoot $root
    set oldBaseline $baseline
    if {[dirty] &&
        [tk_messageBox -parent .tasks -type yesno -icon warning -message "Discard unsaved task settings and reload?"] ne "yes"} {return 0}
    if {$workspace ne $::ide::files::root || $oldRoot ne $root || $before ne [draft] || $baseline ne $oldBaseline || $active} {return 0}
    if {[catch {::ide::tasks::snapshot $workspace} snapshot]} {
        tk_messageBox -parent .tasks -icon error -message $snapshot
        return 0
    }
    adopt $workspace $snapshot
    return 1
}
proc ::ide::tasks_ui::close {} {
    variable baseline
    variable root
    if {[dirty]} {
        set before [draft]
        set oldRoot $root
        set snapshot $baseline
        if {[tk_messageBox -parent .tasks -type yesno -icon warning -message "Discard unsaved task settings?"] ne "yes"} {return}
        if {$before ne [draft] || $oldRoot ne $root || $snapshot ne $baseline} {return}
        adopt $root $baseline
    }
    destroy .tasks
}
proc ::ide::tasks_ui::panel {} {
    ttk::frame .buildoutput
    ttk::label .buildoutput.title -text "Build Output"
    ttk::button .buildoutput.diagnostics -text Diagnostics -command ::ide::diagnostics_ui::open
    ttk::button .buildoutput.clear -text "Clear" -command ::ide::tasks_ui::clear_output
    ttk::button .buildoutput.hide -text "Hide" -command {pack forget .buildoutput}
    ::ide::appearance::text_widget .buildoutput.text -height 9 -wrap none -state disabled -font TkFixedFont \
        -yscrollcommand {.buildoutput.scroll set} -xscrollcommand {.buildoutput.xscroll set}
    ttk::scrollbar .buildoutput.scroll -orient vertical -command {.buildoutput.text yview}
    ttk::scrollbar .buildoutput.xscroll -orient horizontal -command {.buildoutput.text xview}
    grid .buildoutput.title .buildoutput.diagnostics .buildoutput.clear .buildoutput.hide -sticky ew
    grid .buildoutput.text -row 1 -column 0 -columnspan 3 -sticky nsew
    grid .buildoutput.scroll -row 1 -column 3 -sticky ns
    grid .buildoutput.xscroll -row 2 -column 0 -columnspan 3 -sticky ew
    grid columnconfigure .buildoutput 0 -weight 1
    grid rowconfigure .buildoutput 1 -weight 1
}
proc ::ide::tasks_ui::show {} {
    pack .buildoutput -side bottom -fill x -before .workspace
}
proc ::ide::tasks_ui::clear_output {} {
    if {![winfo exists .buildoutput.text]} {return}
    ::ide::diagnostics_ui::clear
    set w .buildoutput.text
    $w configure -state normal
    try {
        $w delete 1.0 end
    } finally {
        $w configure -state disabled
    }
}
proc ::ide::tasks_ui::path {} {
    variable root
    if {$root ne $::ide::files::root} {error "Workspace changed; reopen task dialog"}
    return [file join $root .idetasks]
}
proc ::ide::tasks_ui::save {} {
    variable baseline
    variable root
    if {[catch {
        set path [path]
        if {[::ide::tasks::snapshot $root] ne $baseline} {error "Task file changed; reload settings before saving"}
        set data [::ide::tasks::validate [draft]]
        set bytes [::ide::tasks::save $path $data [dict get $baseline original] [dict get $baseline existing]]
        set baseline [dict create data $data original $bytes existing 1]
    } result]} {
        tk_messageBox -parent . -icon error -message $result
        return 0
    }
    return 1
}
proc ::ide::tasks_ui::emit {kind value} {
    ::ide::diagnostics_ui::capture $kind $value
    variable active
    if {$kind eq "ended"} {set active 0; set value "\n$value\n"}
    if {![winfo exists .buildoutput.text]} {return}
    set w .buildoutput.text
    $w configure -state normal
    $w insert end $value
    set size [lindex [$w count -chars 1.0 end] 0]
    if {$size > 65536} {$w delete 1.0 "1.0 + [expr {$size-65536}] chars"}
    $w see end
    $w configure -state disabled
}
proc ::ide::tasks_ui::launch {kind} {
    variable root
    variable active
    variable build
    variable run
    variable baseline
    variable confirming
    if {$active || $confirming} {return}
    if {[catch {prepare} message]} {tk_messageBox -parent . -icon error -message $message; return}
    set command [expr {$kind eq "run" ? $run : $build}]
    if {$kind eq "clean"} {
        if {[llength $build]!=1 || [file rootname [file tail [lindex $build 0]]] ni {make gmake bmake}} {
            tk_messageBox -parent . -message "Clean requires a plain make command."
            return
        }
        lappend command clean
    }
    show
    if {[string trim $command] eq {}} {
        tk_messageBox -parent . -icon error -message "Configure the $kind command first."
        return
    }
    if {[catch {path; ::ide::process::validate $command} message]} {tk_messageBox -parent . -icon error -message $message; return}
    set approvedRoot $root
    set approvedDraft [draft]
    set approvedBaseline $baseline
    set confirming 1
    try {
        set answer [tk_messageBox -parent . -type yesno -icon warning -message "Run this command with your user permissions in $root?\n$command"]
    } finally {set confirming 0}
    if {$answer ne "yes"} {return}
    if {[catch {
        path
        if {$active || $root ne $approvedRoot || [draft] ne $approvedDraft ||
            $baseline ne $approvedBaseline || [::ide::tasks::snapshot $approvedRoot] ne $approvedBaseline} {
            error "Task settings changed; review and confirm the command again"
        }
        ::ide::process::start $command $approvedRoot ::ide::tasks_ui::emit
    } result]} {
        tk_messageBox -parent . -icon error -message $result
        return
    }
    set active $result
    emit output "\n--- $kind ---\n"
    ::ide::diagnostics_ui::begin $root
}
