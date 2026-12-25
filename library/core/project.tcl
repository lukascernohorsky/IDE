# SPDX-License-Identifier: Apache-2.0
# A project file is a bounded, versioned Tcl list of data, never a script.
namespace eval ::ide::project {
    variable current {}
}
proc ::ide::project::validate {value} {
    if {[llength $value] != 4} {error "Invalid project metadata"}
    set d {}
    foreach {k v} $value {
        if {$k ni {version name} || [dict exists $d $k]} {error "Invalid project key"}
        dict set d $k $v
    }
    if {[dict get $d version] ne "1"} {error "Unsupported project version"}
    set name [dict get $d name]
    if {[string trim $name] eq {} || [string length $name] > 128 ||
        [regexp {[\x00-\x1f\x7f]} $name]} {error "Invalid project name"}
    return [list version 1 name $name]
}
proc ::ide::project::load {path} {
    if {[file type $path] ne "file"} {error "Not a regular project file"}
    set ch [open $path rb]
    try {set bytes [read $ch 16385]} finally {close $ch}
    if {[string length $bytes] > 16384} {error "Project file too large"}
    set data [encoding convertfrom utf-8 $bytes]
    if {[encoding convertto utf-8 $data] ne $bytes} {error "Invalid UTF-8"}
    return [validate $data]
}
proc ::ide::project::create {path name} {
    set data [validate [list version 1 name $name]]
    # EXCL prevents overwriting any preexisting project.
    set ch [open $path {WRONLY CREAT EXCL} 0600]
    try {
        fconfigure $ch -translation binary
        puts -nonewline $ch [encoding convertto utf-8 $data]
    } finally {close $ch}
}
proc ::ide::project::select {path} {
    variable current
    set data [load $path]
    set path [file normalize $path]
    set current [dict merge $data [dict create file $path root [file dirname $path]]]
    return $current
}
# Both the folder selection and open editor paths are normalized absolute
# paths; compare whole components so a sibling named project-old is not
# mistaken for a descendant of project.
proc ::ide::project::relative_components {root path} {
    if {$root eq {} || $path eq {} ||
        [file pathtype $root] ne "absolute" || [file pathtype $path] ne "absolute"} {return {}}
    set rootParts [file split $root]
    set parts [file split $path]
    set depth [llength $rootParts]
    if {[llength $parts] <= $depth ||
        [lrange $parts 0 [expr {$depth-1}]] ne $rootParts} {return {}}
    return [lrange $parts $depth end]
}
proc ::ide::project::clear {} {
    variable current
    set current {}
}
