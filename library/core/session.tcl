# SPDX-License-Identifier: Apache-2.0
# Explicit metadata-only layout snapshots; no executable data or contents.
namespace eval ::ide::session {}
proc ::ide::session::components {parts} {
    if {![llength $parts] || [llength $parts] > 25 ||
        [string length [encoding convertto utf-8 $parts]] > 4096} {
        error "Invalid session path"
    }
    foreach part $parts {
        if {$part in {{} . ..} ||
            [string tolower $part] in {.git bitkeeper sccs} ||
            [regexp {[\x00-\x1f\x7f]} $part] ||
            ($::tcl_platform(platform) eq "windows" && [string first : $part] >= 0) ||
            [llength [file split ./$part]] != 2 ||
            [lindex [file split ./$part] 1] ni [list $part ./$part]} {
            error "Invalid session path"
        }
    }
    return [list {*}$parts]
}
proc ::ide::session::validate {data} {
    if {[string length $data] > 65536 ||
        [string length [encoding convertto utf-8 $data]] > 65536 ||
        [llength $data] != 6 || [lindex $data 0] ne "version" ||
        [lindex $data 1] ne "1" || [lindex $data 2] ne "files" ||
        [lindex $data 4] ne "active"} {error "Invalid session data"}
    set files [lindex $data 3]
    set active [lindex $data 5]
    if {[llength $files] > 64 || ![regexp {^(0|[1-9][0-9]?)$} $active] ||
        $active > [llength $files]} {error "Invalid session file count or active selection"}
    set seen {}; set entries {}
    foreach entry $files {
        if {[llength $entry] != 3} {error "Invalid session entry"}
        lassign $entry parts cursor pin
        set parts [components $parts]
        if {![regexp {^([1-9][0-9]{0,6})\.(0|[1-9][0-9]{0,6})$} $cursor -> line col] ||
            $line > 1048576 || $col > 1048576 || $pin ni {0 1}} {
            error "Invalid session cursor or pin"
        }
        set key $parts
        if {$::tcl_platform(platform) eq "windows"} {set key [string tolower $key]}
        if {[dict exists $seen $key]} {error "Duplicate session file"}
        dict set seen $key 1
        lappend entries [list $parts $cursor $pin]
    }
    return [list version 1 files $entries active $active]
}
proc ::ide::session::load {path} {
    if {[file type $path] ne "file"} {error "Not a regular session file"}
    set c [open $path rb]
    try {set raw [read $c 65537]} finally {close $c}
    if {[string length $raw] > 65536} {error "Session file too large"}
    # Tcl 8.6 may substitute malformed bytes; Tcl 9 may throw instead.
    # Keep both the round-trip check and a consistent public error without
    # exposing decoder diagnostics (which can include raw input bytes).
    if {[catch {
        set data [encoding convertfrom utf-8 $raw]
        set encoded [encoding convertto utf-8 $data]
    }] || $encoded ne $raw} {error "Invalid session UTF-8"}
    return [dict create data [validate $data] original $raw]
}
proc ::ide::session::create {path data} {
    set bytes [encoding convertto utf-8 [validate $data]]
    # Exclusive creation; neither source documents nor an existing layout
    # are ever overwritten by saving a layout.
    set c [open $path {WRONLY CREAT EXCL} 0600]
    try {fconfigure $c -translation binary; puts -nonewline $c $bytes} finally {close $c}
}
proc ::ide::session::resolve {root parts} {
    return [::ide::quickopen::resolve $root [components $parts]]
}
proc ::ide::session::parts_for {root path} {
    set parts {}
    foreach part [::ide::project::relative_components $root $path] {
        if {[string first "./~" $part] == 0} {set part [string range $part 2 end]}
        lappend parts $part
    }
    set parts [components $parts]
    if {[resolve $root $parts] ne $path} {error "Session path changed"}
    return $parts
}
# Bound the real read, including the one-byte excess check, and consume
# budget even when a file is malformed or too large. No source writes.
proc ::ide::session::read_document {root parts budgetVar} {
    upvar 1 $budgetVar budget
    if {![string is entier -strict $budget] || $budget < 1 || $budget > 8388608} {
        error "Session content budget exhausted"
    }
    set path [resolve $root $parts]
    set limit [expr {min(1048576,$budget-1)}]
    set c [open $path rb]
    # Reserve the full attempted read before it starts. Refund unused bytes
    # only on success; a partial I/O failure cannot escape the total bound.
    set requested [expr {$limit+1}]
    incr budget -$requested
    try {
        set raw [read $c $requested]
        incr budget [expr {$requested-[string length $raw]}]
    } finally {close $c}
    if {[string length $raw] > $limit} {error "Session document exceeds read limit"}
    if {[resolve $root $parts] ne $path} {error "Session file changed"}
    return [dict merge [::ide::document::decode $raw] [dict create path $path]]
}
