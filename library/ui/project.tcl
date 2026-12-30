# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::project_ui {}
proc ::ide::project_ui::open {{path {}}} {
    if {$path eq {}} {
        set path [tk_getOpenFile -filetypes {{{IDE projects} {.ideproject}} {{All files} *}}]
    }
    if {$path eq {}} {return 0}
    if {[catch {::ide::project::select $path} data]} {
        tk_messageBox -icon error -message $data
        return 0
    }
    ::ide::files::set_root [dict get $data root]
    ::ide::ui::title
    return 1
}
proc ::ide::project_ui::new {} {
    set root [tk_chooseDirectory -mustexist 1]
    if {$root eq {}} {return}
    set path [file join $root project.ideproject]
    if {[catch {::ide::project::create $path [file tail $root]} message]} {
        tk_messageBox -icon error -message $message
        return
    }
    open $path
}
proc ::ide::project_ui::close {} {
    ::ide::project::clear
    set ::ide::files::root {}
    ::ide::files::refresh
    ::ide::ui::title
}

proc ::ide::project_ui::repository_info {} {
    if {[catch {::ide::project::repository_info $::ide::files::root} info]} {
        tk_messageBox -icon info -type ok -title "Repository Information" -message $info
        return 0
    }
    tk_messageBox -icon info -type ok -title "Repository Information" \
        -message [::ide::project::repository_info_text $info]
    return 1
}
