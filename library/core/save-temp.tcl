# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::save_temp {variable serial 0}

# Tcl 8.6's Windows file tempfile implementation ignores the template's
# directory and uses GetTempPathW instead. Stage explicitly beside the
# destination on every host. CREAT EXCL never opens an existing entry;
# 0600 preserves the private staging mode on Unix.
proc ::ide::save_temp::open_exclusive {directory stem} {
    if {![regexp {^\.[A-Za-z0-9][A-Za-z0-9._-]*$} $stem]} {
        error "Invalid save temporary filename prefix"
    }
    set directory [file normalize $directory]
    for {set attempt 0} {$attempt < 64} {incr attempt} {
        set path [file join $directory $stem-$attempt.tmp]
        if {![catch {open $path {WRONLY CREAT EXCL} 0600} channel options]} {
            return [list $channel $path]
        }
        # Only a name collision permits another exclusive create. A real
        # permission, I/O, missing-directory or other error is propagated.
        if {[lrange [dict get $options -errorcode] 0 1] ne {POSIX EEXIST}} {
            return -options $options $channel
        }
    }
    return -options $options $channel
}
proc ::ide::save_temp::create {destination prefix} {
    variable serial
    return [open_exclusive [file dirname $destination]         $prefix-[pid]-[clock microseconds]-[incr serial]]
}
