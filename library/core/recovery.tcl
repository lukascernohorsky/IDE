# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::recovery {}
proc ::ide::recovery::validate {data} {
    if {[llength $data] != 4 || [lindex $data 0] ne "version" ||
        [lindex $data 1] ne "1" || [lindex $data 2] ne "documents"} {
        error "Invalid recovery data"
    }
    set docs [lindex $data 3]
    if {[llength $docs] > 64} {error "Too many recovery documents"}
    foreach entry $docs {
        if {[llength $entry] != 4} {error "Invalid recovery entry"}
        lassign $entry path text eol bom
        if {[string length $path] > 4096 || [string first "\x00" $path] >= 0 ||
            [string first "\x00" $text] >= 0 || $eol ni {"\n" "\r\n" "\r"} ||
            $bom ni {0 1}} {error "Invalid recovery document"}
    }
    if {[string length [encoding convertto utf-8 $data]] > 2097152} {error "Recovery data too large"}
    return $data
}
proc ::ide::recovery::load {path} {
    if {[file type $path] ne "file"} {error "Invalid recovery file"}
    set ch [open $path rb]
    try {set bytes [read $ch 2097153]} finally {close $ch}
    if {[string length $bytes] > 2097152} {error "Recovery file too large"}
    set data [encoding convertfrom utf-8 $bytes]
    if {[encoding convertto utf-8 $data] ne $bytes} {error "Invalid recovery UTF-8"}
    return [validate $data]
}
proc ::ide::recovery::create {path data} {
    set bytes [encoding convertto utf-8 [validate $data]]
    set c [open $path {WRONLY CREAT EXCL} 0600]
    try {fconfigure $c -translation binary; puts -nonewline $c $bytes} finally {close $c}
    return $bytes
}
proc ::ide::recovery::update {path data expected} {
    validate $data
    # Recovery is a separate file. Unlike source files, content is Tcl list data
    # and may contain mixed line endings as values; compare raw bytes.
    if {[file type $path] ne "file" || [file size $path] > 2097152} {error "Recovery file changed"}
    set c [open $path rb]
    try {set old [read $c 2097153]} finally {close $c}
    if {$old ne $expected} {error "Recovery file changed"}
    # Tcl list serialization is not an executable script.
    set bytes [encoding convertto utf-8 $data]
    set c [file tempfile tmp [file join [file dirname $path] .ide-recovery-XXXXXX]]
    try {
        fconfigure $c -translation binary
        puts -nonewline $c $bytes
        close $c
        set c {}
        if {$::tcl_platform(platform) eq "unix"} {file attributes $tmp -permissions 0600}
        file rename -force -- $tmp $path
    } finally {
        if {$c ne {}} {catch {close $c}}
        if {[file exists $tmp]} {file delete -- $tmp}
    }
    return $bytes
}

# Restore only validated data; duplicate named documents are ambiguous.
proc ::ide::recovery::restore_plan {data} {
    set seen {}
    set docs [lindex [validate $data] 3]
    foreach entry $docs {
        set path [lindex $entry 0]
        if {$path eq {}} continue
        set key [file normalize $path]
        if {$::tcl_platform(platform) eq "windows"} {set key [string tolower $key]}
        if {[dict exists $seen $key]} {error "Duplicate recovery document"}
        dict set seen $key 1
    }
    return $docs
}
