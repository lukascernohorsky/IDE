# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::tasks {}
proc ::ide::tasks::validate {data} {
    if {[llength $data] != 6} {error "Invalid task configuration"}
    set d {}
    foreach {k v} $data {
        if {$k ni {version build run} || [dict exists $d $k]} {error "Invalid task key"}
        dict set d $k $v
    }
    if {[dict get $d version] ne "1"} {error "Unsupported task version"}
    foreach k {build run} {
        set args [dict get $d $k]
        if {[llength $args] > 128} {error "Too many arguments"}
        foreach arg $args {
            if {[string length $arg] > 4096 || [regexp {[\x00\r\n]} $arg]} {error "Invalid argument"}
        }
    }
    if {[string length [encoding convertto utf-8 $data]] > 16384} {error "Task file too large"}
    return $d
}
proc ::ide::tasks::load {path} {
    if {[file type $path] ne "file" || [file size $path] > 16384} {error "Invalid task file"}
    set doc [::ide::search::read_file $path 16384]
    return [dict create data [validate [dict get $doc text]] original [dict get $doc original]]
}
proc ::ide::tasks::save {path data {original {}} {existing 0}} {
    set data [validate $data]
    if {$existing} {return [::ide::document::save $path $data "\n" 0 $original 1]}
    set c [open $path {WRONLY CREAT EXCL} 0600]
    set bytes [encoding convertto utf-8 $data]
    try {fconfigure $c -translation binary; puts -nonewline $c $bytes} finally {close $c}
    return $bytes
}
# Capture exact saved bytes, or the effective default for a missing file.
# A broken link is not a missing configuration; do not silently use make.
proc ::ide::tasks::snapshot {root} {
    if {$root eq {} || ![file isdirectory $root]} {error "Open a folder first"}
    set path [file join $root .idetasks]
    if {[catch {file lstat $path stat} message options]} {
        if {[lrange [dict get $options -errorcode] 0 1] ne {POSIX ENOENT}} {
            return -options $options $message
        }
        set build {}
        foreach name {Makefile makefile GNUmakefile} {
            if {[file isfile [file join $root $name]]} {
                set exe [auto_execok make]
                if {[llength $exe] == 1 && [file pathtype [lindex $exe 0]] eq "absolute"} {set build $exe}
                break
            }
        }
        return [dict create existing 0 original {} data [dict create version 1 build $build run {}]]
    }
    return [dict merge [load $path] [dict create existing 1]]
}
