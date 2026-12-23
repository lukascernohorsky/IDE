# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::tasks_ui {
    variable build {}
    variable run {}
    variable root {}
    variable original {}
    variable existing 0
    variable active 0
}
proc ::ide::tasks_ui::open {} {
    variable root
    variable build
    variable run
    variable existing
    variable original
    if {$::ide::files::root eq {}} {tk_messageBox -parent . -message "Open a folder first"; return}
    if {[winfo exists .tasks]} {wm deiconify .tasks; raise .tasks; return}
    set build {}; set run {}; set existing 0; set original {}
    set root $::ide::files::root
    toplevel .tasks
    wm title .tasks "Build and run"
    wm transient .tasks .
    ttk::label .tasks.root -text $root
    ttk::label .tasks.help -text "Enter Tcl lists: absolute executable followed by arguments. No shell expansion."
    ttk::label .tasks.buildlabel -text "Build command"
    ttk::entry .tasks.build -textvariable ::ide::tasks_ui::build
    ttk::label .tasks.runlabel -text "Run command"
    ttk::entry .tasks.run -textvariable ::ide::tasks_ui::run
    ttk::button .tasks.b -text Build -command {::ide::tasks_ui::launch build}
    ttk::button .tasks.r -text Run -command {::ide::tasks_ui::launch run}
    ttk::button .tasks.stop -text Stop -command {::ide::process::stop $::ide::tasks_ui::active}
    ttk::button .tasks.load -text "Load project tasks" -command ::ide::tasks_ui::load
    ttk::button .tasks.save -text "Save project tasks" -command ::ide::tasks_ui::save
    text .tasks.output -width 80 -height 16 -state disabled -font TkFixedFont
    foreach w {root help buildlabel build b runlabel run r stop load save output} {pack .tasks.$w -fill x -padx 8 -pady 3}
    wm protocol .tasks WM_DELETE_WINDOW ::ide::tasks_ui::close
    if {[file exists [file join $root .idetasks]]} {
        load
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
proc ::ide::tasks_ui::close {} {
    variable active
    if {$active} {wm withdraw .tasks} else {destroy .tasks}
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
    if {[catch {::ide::tasks::load [path]} result]} {tk_messageBox -parent .tasks -icon error -message $result; return}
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
        tk_messageBox -parent .tasks -icon error -message $result
        return
    }
    set original $result
    set existing 1
}
proc ::ide::tasks_ui::emit {kind value} {
    variable active
    if {$kind eq "ended"} {set active 0; set value "\n$value\n"}
    if {![winfo exists .tasks.output]} {return}
    set w .tasks.output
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
    set command [expr {$kind eq "build" ? $build : $run}]
    if {[string trim $command] eq {}} {
        tk_messageBox -parent .tasks -icon error -message "Configure the $kind command first."
        return
    }
    if {[catch {path; ::ide::process::validate $command} message]} {tk_messageBox -parent .tasks -icon error -message $message; return}
    if {[tk_messageBox -parent .tasks -type yesno -icon warning -message "Run this command with your user permissions in $root?\n$command"] ne "yes"} {return}
    if {[catch {path; ::ide::process::start $command $root ::ide::tasks_ui::emit} result]} {
        tk_messageBox -parent .tasks -icon error -message $result
        return
    }
    set active $result
    emit output "\n--- $kind ---\n"
}
