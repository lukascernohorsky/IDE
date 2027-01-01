# SPDX-License-Identifier: Apache-2.0
# Runtime launch profiles; ordinary application capability selection, not a sandbox.
namespace eval ::ide::profile {
    variable selected $::ide::mode
    variable capabilities {
        notepad {document}
        editor {document code folders}
        ide {document code folders workspace}
    }
    if {![dict exists $capabilities $selected]} {error "Unknown IDE launch profile"}
}
proc ::ide::profile::name {} {
    variable selected
    return $selected
}
proc ::ide::profile::allows {capability} {
    variable selected
    variable capabilities
    expr {$capability in [dict get $capabilities $selected]}
}
proc ::ide::profile::label {} {
    return [dict get {notepad Notepad editor Editor ide IDE} [name]]
}
