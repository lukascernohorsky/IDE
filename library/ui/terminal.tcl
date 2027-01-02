# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::terminal {
    variable id {}
    variable command {}
    variable root {}
}
proc ::ide::terminal::open {} {
    variable root
    if {[winfo exists .terminal]} {wm deiconify .terminal; raise .terminal; return}
    set root $::ide::files::root
    if {$root eq {}} {tk_messageBox -message "Open a folder first"; return}
    ::ide::appearance::toplevel_widget .terminal
    wm title .terminal "Terminal"
    ttk::label .terminal.root -text $root
    ttk::label .terminal.help -text "Absolute executable and Tcl-list arguments; press Ctrl-C to interrupt."
    ttk::entry .terminal.command -textvariable ::ide::terminal::command
    ttk::button .terminal.start -text Start -command ::ide::terminal::start
    ::ide::appearance::text_widget .terminal.output -height 24 -width 80 -font TkFixedFont -state disabled -wrap none
    ttk::button .terminal.stop -text Stop -command {::ide::process::stop $::ide::terminal::id}
    ttk::button .terminal.interrupt -text "Ctrl-C" -command {::ide::terminal::key c "\x03"}
    ttk::label .terminal.status -text Ready
    foreach w {root help command start stop interrupt status} {pack .terminal.$w -fill x -padx 8 -pady 2}
    pack .terminal.output -fill both -expand 1
    bind .terminal.output <Configure> ::ide::terminal::resize
    bind .terminal.output <Button-1> {focus %W}
    bind .terminal.output <KeyPress> {::ide::terminal::key %K %A; break}
    bind .terminal.output <Control-c> {::ide::terminal::key c "\x03"; break}
    bind .terminal.output <Control-d> {::ide::terminal::key d "\x04"; break}
    wm protocol .terminal WM_DELETE_WINDOW ::ide::terminal::close
}
proc ::ide::terminal::close {} {
    variable id
    if {$id ne {}} {wm withdraw .terminal} else {destroy .terminal}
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
    if {[catch {::ide::process::start $command $root ::ide::terminal::event 2} result]} {
        tk_messageBox -icon error -message $result
        return
    }
    set id $result
    ::ide::screen::init
    .terminal.status configure -text Running
    focus .terminal.output
    resize
}
proc ::ide::terminal::key {key char} {
    variable id
    if {$id eq {}} return
    set keys [dict create Return "\r" KP_Enter "\r" BackSpace "\x7f" Tab "\t" Escape "\x1b" \
        Up "\x1b\[A" Down "\x1b\[B" Right "\x1b\[C" Left "\x1b\[D" \
        Home "\x1b\[H" End "\x1b\[F" Delete "\x1b\[3~"]
    if {[dict exists $keys $key]} {set char [dict get $keys $key]}
    if {$char ne {} && [catch {::ide::process::raw $id $char} err]} {.terminal.status configure -text $err}
}
proc ::ide::terminal::resize {} {
    variable id
    if {$id eq {}} return
    set w .terminal.output
    set cols [expr {min(500,max(2,([winfo width $w]-8)/[font measure TkFixedFont M]))}]
    set rows [expr {min(200,max(2,([winfo height $w]-8)/[font metrics TkFixedFont -linespace]))}]
    if {[catch {::ide::process::resize $id $cols $rows} err]} {.terminal.status configure -text $err; return}
    ::ide::screen::resize $cols $rows
    draw
}
proc ::ide::terminal::draw {} {
    set w .terminal.output
    $w configure -state normal
    $w delete 1.0 end
    $w insert end [join $::ide::screen::lines "\n"]
    set i 0
    set palette [::ide::appearance::terminal_palette]
    foreach color [dict get $palette ansi] {
        $w tag configure fg$i -foreground $color
        incr i
    }
    set row 0
    foreach colors $::ide::screen::colors {
        incr row
        foreach range [regexp -all -inline -indices {0+|1+|2+|3+|4+|5+|6+|7+} $colors] {
            lassign $range a b
            $w tag add fg[string index $colors $a] $row.$a $row.[incr b]
        }
    }
    if {$::ide::screen::visible} {
        set cursor [expr {$::ide::screen::y+1}].[expr {min($::ide::screen::x,$::ide::screen::w-1)}]
        $w tag configure caret -background [dict get $palette caret] -foreground [dict get $palette bg]
        $w tag add caret $cursor "$cursor +1c"
    }
    $w tag raise sel
    $w configure -state disabled
}
proc ::ide::terminal::event {kind value} {
    variable id
    if {$kind eq "ended"} {set id {}; .terminal.status configure -text $value; return}
    ::ide::screen::feed $value
    draw
}
