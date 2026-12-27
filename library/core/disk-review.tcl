# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::disk_review {
    variable maxBytes 1048576
    variable budget 4194304
}
proc ::ide::disk_review::classify {original observed} {
    if {$original eq $observed} {return unchanged}
    if {[catch {::ide::document::decode $observed} fresh]} {return changed-unsupported}
    if {![catch {::ide::document::decode $original} prior] &&
        [dict get $prior text] eq [dict get $fresh text]} {return format-only}
    return changed
}
proc ::ide::disk_review::same_stat {before after} {
    foreach key {type dev ino size mtime ctime} {
        if {![dict exists $before $key] || ![dict exists $after $key] ||
            [dict get $before $key] ne [dict get $after $key]} {return 0}
    }
    return [expr {[dict get $before type] eq "file"}]
}
# Explicit read-only inspection; check regular-file metadata and reserve
# one growth-sentinel byte. A failed attempted read still consumes budget.
# The metadata check detects common concurrent changes, not all races.
proc ::ide::disk_review::probe {path remaining} {
    variable maxBytes
    if {![string is entier -strict $remaining] || $remaining < 0} {error "Invalid file review budget"}
    if {$path eq {}} {return [dict create status unnamed charge 0]}
    if {[catch {file lstat $path before} message options]} {
        set code [dict get $options -errorcode]
        set status [expr {[lrange $code 0 1] eq {POSIX ENOENT} ? "missing" : "unavailable"}]
        return [dict create status $status charge 0]
    }
    if {$before(type) ne "file"} {return [dict create status nonregular charge 0]}
    set size $before(size)
    if {![string is entier -strict $size] || $size < 0 || $size > $maxBytes} {
        return [dict create status oversized charge 0]
    }
    set charge [expr {$size+1}]
    if {$charge > $remaining} {return [dict create status budget charge 0]}
    if {[catch {
        if {$::tcl_platform(platform) eq "unix"} {
            set ch [open $path {RDONLY NONBLOCK}]
        } else {
            set ch [open $path rb]
        }
        try {
            # Binary translation also selects binary channel encoding; Tcl 9
            # no longer accepts the old explicit "-encoding binary" alias.
            fconfigure $ch -translation binary
            set bytes [read $ch $charge]
        } finally {close $ch}
    }]} {return [dict create status unavailable charge $charge]}
    if {[catch {file lstat $path after}] ||
        ![same_stat [array get before] [array get after]] ||
        [string length $bytes] != $size} {return [dict create status unstable charge $charge]}
    return [dict create status read charge $charge bytes $bytes]
}
proc ::ide::disk_review::inspect {doc remaining} {
    variable maxBytes
    if {[dict get $doc path] eq {}} {return [dict create status unnamed charge 0]}
    if {[string length [dict get $doc original]] > $maxBytes} {
        return [dict create status baseline-large charge 0]
    }
    set result [probe [dict get $doc path] $remaining]
    if {[dict get $result status] eq "read"} {
        dict set result status [classify [dict get $doc original] [dict get $result bytes]]
        dict unset result bytes
    }
    return $result
}
proc ::ide::disk_review::label {status} {
    set labels {unchanged {Unchanged bytes} changed {Changed text} format-only {BOM/line-ending change only}
        changed-unsupported {Changed; unsupported text encoding/line endings} missing {Missing} unavailable {Unavailable}
        nonregular {Not a regular file} oversized {Disk file exceeds 1 MiB} baseline-large {Remembered file exceeds 1 MiB}
        budget {Aggregate read limit} unstable {Changed while reading} unnamed {Unnamed}}
    return [dict get $labels $status]
}
