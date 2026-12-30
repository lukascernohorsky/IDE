# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::designer_tk_export {
    variable limit 2097152
}
proc ::ide::designer_tk_export::script {model} {
    variable limit
    set plan [::ide::designer_tk::plan $model]
    set path [file join $::ide::library core designer-tk-runtime.tcl]
    set c [open $path rb]
    try {set runtime [read $c 65537]} finally {close $c}
    if {[string length $runtime]>65536} {error "Native runtime template exceeds limit"}
    # Portable ASCII source: model values are encoded UTF-8 data, never Tcl
    # script interpolation. Decoding the canonical plan does not evaluate it.
    set encoded [binary encode base64 -maxlen 76 [encoding convertto utf-8 $plan]]
    set result "# Generated Tcl/Tk form. Edit the .ideui model; keep application code separate.\n"
    # Match LF output even when a Windows checkout uses CRLF.
    append result [string map [list "\r\n" "\n" "\r" "\n"] [encoding convertfrom utf-8 $runtime]] "\n"
    append result {namespace eval ::ide_generated_form {variable plan {}; variable widgets {}}} "\n"
    append result [list set ::ide_generated_form::encoded $encoded] "\n"
    append result {set ::ide_generated_form::plan [encoding convertfrom utf-8 [binary decode base64 $::ide_generated_form::encoded]]
unset ::ide_generated_form::encoded
proc ::ide_generated_form::build {{parent .}} {
    variable plan
    variable widgets
    set version [package require Tk]
    if {[package vcompare $version 8.6]<0} {error "Tk 8.6 or newer is required"}
    if {![winfo exists $parent]} {error "Form parent does not exist"}
    if {$parent eq "."} {set container .ideform} else {set container $parent.ideform}
    if {[winfo exists $container]} {error "Form is already built in this parent"}
    ttk::frame $container
    if {[catch {::ide_tk_runtime::render $container $plan} result options]} {
        destroy $container
        ::ide_tk_runtime::forget $container
        return -options $options $result
    }
    pack $container -fill both -expand 1
    set widgets $result
    return $widgets
}
# Sourcing this module defines the UI but does not build it. Application
# code may explicitly build and attach its own callbacks via the ID map.
if {[info exists ::argv0] && [file normalize [info script]] eq [file normalize $::argv0]} {
    ::ide_generated_form::build .
    set root [lindex $::ide_generated_form::plan 0]
    wm title . [::ide_tk_runtime::get [dict get $root properties] title {GUI form}]
}
}
    if {[string length [encoding convertto utf-8 $result]]>$limit} {error "Generated source exceeds limit"}
    return $result
}
proc ::ide::designer_tk_export::read_bytes {path} {
    variable limit
    if {[catch {file type $path} type] || $type ne "file"} {
        error "Expected a regular generated file"
    }
    set c [open $path rb]
    try {set bytes [read $c [expr {$limit+1}]]} finally {close $c}
    if {[string length $bytes]>$limit} {error "Existing output exceeds limit"}
    return $bytes
}
proc ::ide::designer_tk_export::write {model path {previous {}}} {
    return [write_output $path .tcl [encoding convertto utf-8 [script $model]] $previous]
}
proc ::ide::designer_tk_export::write_output {path extension bytes previous} {
    if {![catch {file type $path} type] && $type ne "file"} {error "Choose a regular $extension filename"}
    set path [file normalize $path]
    if {[file extension $path] ne $extension} {error "Choose a $extension filename"}
    set exists [expr {![catch {file type $path}]}]
    set replace 0
    if {$exists} {
        set before [read_bytes $path]
        if {$before eq $bytes} {return [dict create path $path bytes $bytes]}
        if {$previous ne {} && [::ide::designer_editor::same_path $path [dict get $previous path]] &&
            $before eq [dict get $previous bytes]} {
            set replace 1
        } else {
            error "Output exists or changed; choose a new $extension filename"
        }
    }
    set c [file tempfile tmp [file join [file dirname $path] .ide-form-export-XXXXXX]]
    try {
        fconfigure $c -translation binary -encoding binary
        puts -nonewline $c $bytes
        close $c; set c {}
        if {$replace} {
            if {[read_bytes $path] ne [dict get $previous bytes]} {error "Output changed; choose a new filename"}
            if {$::tcl_platform(platform) eq "unix"} {
                file attributes $tmp -permissions [file attributes $path -permissions]
            }
            file rename -force -- $tmp $path
        } else {
            if {![catch {file type $path}]} {error "Choose a new $extension filename"}
            file rename -- $tmp $path
        }
    } finally {
        if {$c ne {}} {catch {close $c}}
        if {[file exists $tmp]} {file delete -- $tmp}
    }
    return [dict create path $path bytes $bytes]
}
