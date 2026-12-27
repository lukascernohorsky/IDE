# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::tasks_ui {
    variable build {}
    variable run {}
    variable root {}
    variable original {}
    variable existing 0
    variable active 0
}
proc ::ide::tasks_ui::prepare {} {
    variable root
    variable build
    variable run
    variable existing
    variable original
    variable active
    if {$::ide::files::root eq {}} {error "Open a folder first"}
    if {$root eq $::ide::files::root} {return}
    if {$active} {error "Stop the active task first"}
    set root $::ide::files::root
    set build {}; set run {}; set existing 0; set original {}
    if {[file exists [file join $root .idetasks]]} {
        if {[catch {load} message options]} {
            set root {}
            return -options $options $message
        }
    } else {
        foreach name {Makefile makefile GNUmakefile} {
            if {[file isfile [file join $root $name]]} {
                set exe [auto_execok make]
                if {[llength $exe]==1 && [file pathtype [lindex $exe 0]] eq "absolute"} {set build $exe}
                break
            }
        }
    }
}
proc ::ide::tasks_ui::open {} {
    if {[catch {prepare} message]} {tk_messageBox -parent . -icon error -message $message; return}
    if {[winfo exists .tasks]} {raise .tasks; return}
    toplevel .tasks
    wm title .tasks "Project build settings"
    wm transient .tasks .
    ttk::label .tasks.buildlabel -text "Build command (Tcl argument list)"
    ttk::entry .tasks.build -textvariable ::ide::tasks_ui::build -width 65
    ttk::label .tasks.runlabel -text "Run command (Tcl argument list)"
    ttk::entry .tasks.run -textvariable ::ide::tasks_ui::run
    ttk::button .tasks.save -text Save -command ::ide::tasks_ui::save
    ttk::button .tasks.close -text Close -command {destroy .tasks}
    foreach w {buildlabel build runlabel run save close} {pack .tasks.$w -fill x -padx 8 -pady 3}
}
proc ::ide::tasks_ui::panel {} {
    ttk::frame .buildoutput
    ttk::label .buildoutput.title -text "Build Output"
    ttk::button .buildoutput.diagnostics -text Diagnostics -command ::ide::diagnostics_ui::open
    ttk::button .buildoutput.clear -text "Clear" -command ::ide::tasks_ui::clear_output
    ttk::button .buildoutput.hide -text "Hide" -command {pack forget .buildoutput}
    text .buildoutput.text -height 9 -wrap none -state disabled -font TkFixedFont \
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
proc ::ide::tasks_ui::load {} {
    variable build
    variable run
    variable original
    variable existing
    set result [::ide::tasks::load [path]]
    set data [dict get $result data]
    set build [dict get $data build]
    set run [dict get $data run]
    set original [dict get $result original]
    set existing 1
}
proc ::ide::tasks_ui::save {} {
    variable build
    variable run
    variable original
    variable existing
    if {[catch {::ide::tasks::save [path] [list version 1 build $build run $run] $original $existing} result]} {
        tk_messageBox -parent . -icon error -message $result
        return
    }
    set original $result
    set existing 1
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
    if {$active} {return}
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
    if {[tk_messageBox -parent . -type yesno -icon warning -message "Run this command with your user permissions in $root?\n$command"] ne "yes"} {return}
    if {[catch {path; ::ide::process::start $command $root ::ide::tasks_ui::emit} result]} {
        tk_messageBox -parent . -icon error -message $result
        return
    }
    set active $result
    emit output "\n--- $kind ---\n"
    ::ide::diagnostics_ui::begin $root
}
