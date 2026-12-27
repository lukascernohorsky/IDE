# SPDX-License-Identifier: Apache-2.0
# Pure editor state: bounded undo/redo and exact saved-file snapshots.
namespace eval ::ide::designer_editor {
    variable historyLimit 32
}
proc ::ide::designer_editor::canonical {model} {
    set model [::ide::designer::normalize $model]
    ::ide::designer::serialize_json $model
    return $model
}
proc ::ide::designer_editor::new {target} {
    dict create model [canonical [::ide::designer::new $target]] saved {} path {} bytes {} undo {} redo {}
}
proc ::ide::designer_editor::read_bytes {path} {
    set path [file normalize $path]
    if {[file extension $path] ne ".ideui" || [catch {file type $path} type] || $type ne "file"} {
        error "Expected a regular .ideui file"
    }
    set c [::open $path rb]
    try {set bytes [read $c 1048577]} finally {close $c}
    if {[string length $bytes] > 1048576} {error "Form file is too large"}
    return $bytes
}
proc ::ide::designer_editor::open {path} {
    set path [file normalize $path]
    set bytes [read_bytes $path]
    set model [::ide::designer::parse_bytes $bytes]
    dict create model $model saved $model path $path bytes $bytes undo {} redo {}
}
proc ::ide::designer_editor::dirty {state} {
    expr {[dict get $state model] ne [dict get $state saved]}
}
proc ::ide::designer_editor::retain {history model} {
    variable historyLimit
    lappend history $model
    if {[llength $history] > $historyLimit} {set history [lrange $history end-[expr {$historyLimit-1}] end]}
    return $history
}
proc ::ide::designer_editor::commit {state model} {
    set model [canonical $model]
    set old [dict get $state model]
    if {$model eq $old} {return $state}
    dict set state undo [retain [dict get $state undo] $old]
    dict set state redo {}
    dict set state model $model
    return $state
}
proc ::ide::designer_editor::step {state direction} {
    if {$direction ni {undo redo}} {error "Invalid history direction"}
    set source [dict get $state $direction]
    if {![llength $source]} {return $state}
    set opposite [expr {$direction eq "undo" ? "redo" : "undo"}]
    dict set state $opposite [retain [dict get $state $opposite] [dict get $state model]]
    dict set state model [lindex $source end]
    dict set state $direction [lrange $source 0 end-1]
    return $state
}
proc ::ide::designer_editor::same_path {a b} {
    if {$::tcl_platform(platform) eq "windows"} {return [string equal -nocase $a $b]}
    return [string equal $a $b]
}
proc ::ide::designer_editor::save {state path} {
    set path [file normalize $path]
    if {[file extension $path] ne ".ideui"} {error "Expected .ideui filename"}
    set existing [same_path $path [dict get $state path]]
    set bytes [encoding convertto utf-8 [::ide::designer::serialize_json [dict get $state model]]]
    set c [file tempfile tmp [file join [file dirname $path] .ideui-editor-XXXXXX]]
    try {
        fconfigure $c -translation binary -encoding binary
        puts -nonewline $c $bytes
        close $c; set c {}
        if {$existing} {
            if {[read_bytes $path] ne [dict get $state bytes]} {
                error "Form changed on disk; save to a new filename"
            }
            if {$::tcl_platform(platform) eq "unix"} {
                file attributes $tmp -permissions [file attributes $path -permissions]
            }
            file rename -force -- $tmp $path
        } else {
            # No overwrite on Save As, even if a file appears during editing.
            if {![catch {file type $path}]} {error "Choose a new .ideui filename"}
            file rename -- $tmp $path
        }
    } finally {
        if {$c ne {}} {catch {close $c}}
        if {[file exists $tmp]} {file delete -- $tmp}
    }
    dict set state path $path
    dict set state bytes $bytes
    dict set state saved [dict get $state model]
    return $state
}
