# SPDX-License-Identifier: Apache-2.0
# Line-oriented subprocess console; deliberately not an ANSI/PTY emulator.
namespace eval ::ide::terminal {
    variable id {}
    variable command {}
    variable input {}
    variable root {}
}
proc ::ide::terminal::open {} {
    variable root
    if {[winfo exists .terminal]} {wm deiconify .terminal; raise .terminal; return}
    set root $::ide::files::root
    if {$root eq {}} {tk_messageBox -message "Open a folder first"; return}
    toplevel .terminal
    wm title .terminal "Interactive console (line mode)"
    ttk::label .terminal.root -text $root
    ttk::label .terminal.help -text "Absolute executable and Tcl-list arguments; no PTY or terminal escape handling."
    ttk::entry .terminal.command -textvariable ::ide::terminal::command
    ttk::button .terminal.start -text Start -command ::ide::terminal::start
    text .terminal.output -height 18 -width 80 -font TkFixedFont -state disabled
    ttk::entry .terminal.input -textvariable ::ide::terminal::input
    ttk::button .terminal.send -text "Send line" -command ::ide::terminal::send
    ttk::button .terminal.eof -text "Close stdin" -command ::ide::terminal::eof
    foreach w {root help command start output input send eof} {pack .terminal.$w -fill x -padx 8 -pady 3}
    bind .terminal.input <Return> {::ide::terminal::send; break}
    wm protocol .terminal WM_DELETE_WINDOW ::ide::terminal::close
}
proc ::ide::terminal::close {} {
    variable id
    if {$id ne {}} {wm withdraw .terminal} else {destroy .terminal}
}
proc ::ide::terminal::event {kind value} {
    variable id
    if {$kind eq "ended"} {set id {}; set value "\n$value\n"}
    if {![winfo exists .terminal.output]} {return}
    set w .terminal.output
    $w configure -state normal
    # Plain text, never evaluate output or interpret control sequences.
    $w insert end $value
    set size [lindex [$w count -chars 1.0 end] 0]
    if {$size > 65536} {$w delete 1.0 "1.0 + [expr {$size-65536}] chars"}
    $w see end
    $w configure -state disabled
}
proc ::ide::terminal::start {} {
    variable id
    variable command
    variable root
    if {$id ne {}} {return}
    if {$root ne $::ide::files::root} {tk_messageBox -message "Reopen console after switching workspace"; return}
    if {[catch {::ide::process::validate $command} message]} {tk_messageBox -icon error -message $message; return}
    if {[tk_messageBox -type yesno -icon warning -message "Start with your user permissions in $root?\n$command"] ne "yes"} {return}
    if {$root ne $::ide::files::root} {return}
    if {[catch {::ide::process::start $command $root ::ide::terminal::event 1} result]} {
        tk_messageBox -icon error -message $result
        return
    }
    set id $result
    event output "\n--- interactive session ---\n"
}
proc ::ide::terminal::send {} {
    variable id
    variable input
    if {[catch {::ide::process::send $id $input} message]} {tk_messageBox -icon error -message $message; return}
    set input {}
}
proc ::ide::terminal::eof {} {
    variable id
    if {[catch {::ide::process::eof_input $id} message]} {tk_messageBox -icon error -message $message}
}
