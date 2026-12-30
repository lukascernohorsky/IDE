# SPDX-License-Identifier: Apache-2.0
# Explicit argv-only process channel. No shell expansion, no AI access.
namespace eval ::ide::process {
    variable jobs {}
    variable serial 0
}
proc ::ide::process::validate {argv} {
    if {[llength $argv] < 1 || [llength $argv] > 128} {error "Invalid argument count"}
    set exe [lindex $argv 0]
    if {[file pathtype $exe] ne "absolute" || ![file isfile $exe] ||
        ![file executable $exe]} {error "Choose an absolute executable path"}
    if {$::tcl_platform(platform) eq "windows" &&
        [string tolower [file extension $exe]] ne ".exe"} {error "Choose a native .exe executable"}
    foreach arg $argv {
        # Tcl exec/open treats redirection and pipeline syntax specially even
        # inside a list. Refuse these tokens rather than claiming they are literal.
        if {[string length $arg] > 4096 || [regexp {[\x00\r\n]} $arg] ||
            $arg in {| |& &} || [regexp {^(<|>|2>)} $arg]} {
            error "Unsupported process argument"
        }
    }
    return $argv
}
proc ::ide::process::running {} {
    variable jobs
    return [dict size $jobs]
}
proc ::ide::process::start {argv cwd callback {mode 0} {binaryOutput 0}} {
    variable jobs
    variable serial
    validate $argv
    set cwd [file normalize $cwd]
    if {![file isdirectory $cwd]} {error "Invalid working directory"}
    set bytes [lmap arg [linsert $argv 0 $cwd] {encoding convertto utf-8 $arg}]
    set slot [::ide::native_process start $mode {*}$bytes]
    set id [incr serial]
    dict set jobs $id [dict create slot $slot callback $callback mode $mode binaryOutput $binaryOutput pending {} tail {} eof 0 drain 0 quiet 0]
    after 1 [list ::ide::process::poll $id]
    return $id
}
proc ::ide::process::stop {id {force 0}} {
    variable jobs
    if {![dict exists $jobs $id]} return
    if {!$force && [dict exists $jobs $id stopTimer]} return
    ::ide::native_process stop [dict get $jobs $id slot] $force
    if {!$force} {
        dict set jobs $id stopTimer [after 1000 [list ::ide::process::stop $id 1]]
    }
}
proc ::ide::process::resize {id cols rows} {
    variable jobs
    ::ide::native_process resize [dict get $jobs $id slot] $cols $rows
}
proc ::ide::process::raw {id text} {
    variable jobs
    set job [dict get $jobs $id]
    if {![dict get $job mode] || [dict get $job eof]} {error "Input closed"}
    set bytes [encoding convertto utf-8 $text]
    if {[string length $bytes]+[string length [dict get $job pending]] > 65536} {error "Input queue full"}
    dict append job pending $bytes
    dict set jobs $id $job
}
proc ::ide::process::send {id line} {
    if {[string length $line]>4096 || [regexp {[\x00\r\n]} $line]} {error "Invalid line"}
    raw $id "$line\n"
}
proc ::ide::process::eof_input {id} {
    variable jobs
    if {[dict get $jobs $id mode]==2} {raw $id "\x04"; return}
    dict set jobs $id eof 1
}
proc ::ide::process::decode {bytes final} {
    set n [string length $bytes]
    if {!$final} {
        for {set k 1} {$k<=min(3,$n)} {incr k} {
            scan [string index $bytes [expr {$n-$k}]] %c c
            if {$c>=128 && $c<192} continue
            if {$c>=194 && $c<=244 && $k<($c<224?2:($c<240?3:4))} {incr n -$k}
            break
        }
    }
    return [list [encoding convertfrom utf-8 [string range $bytes 0 [expr {$n-1}]]] [string range $bytes $n end]]
}
proc ::ide::process::poll {id} {
    variable jobs
    if {![dict exists $jobs $id]} return
    set job [dict get $jobs $id]
    set slot [dict get $job slot]
    set cb [dict get $job callback]
    set done 0
    set text {}
    if {[catch {
        lassign [::ide::native_process poll $slot] bytes kind code
        if {$kind} {
            # Allow the pseudoconsole host to flush its final screen update.
            if {$bytes eq {}} {dict incr job quiet} else {dict set job quiet 0}
            # ConPTY renders asynchronously after the child exits. Keep the
            # output channel alive for a longer bounded quiet period on Windows.
            set quietLimit 5
            set drainLimit 64
            if {$::tcl_platform(platform) eq "windows" && [dict get $job mode]==2} {
                set quietLimit 50
                set drainLimit 200
            }
            dict incr job drain
            set done [expr {[dict get $job quiet]>=$quietLimit || [dict get $job drain]>=$drainLimit}]
        } else {
            set queue [dict get $job pending]
            if {$queue ne {}} {
                set sent [::ide::native_process write $slot $queue]
                dict set job pending [string range $queue $sent end]
            } elseif {[dict get $job eof]==1 && ![::ide::native_process eof $slot]} {
                dict set job eof 2
            }
        }
        if {[dict get $job binaryOutput]} {
            set text $bytes
        } else {
            lassign [decode [dict get $job tail]$bytes $done] text tail
            dict set job tail $tail
        }
        if {$done} {set result [list [lindex {running exit signal error} $kind] $code]}
    } message]} {
        set done 1
        set result [list error $message]
    }
    if {$done} {
        if {[dict exists $job stopTimer]} {after cancel [dict get $job stopTimer]}
        dict unset jobs $id
        ::ide::native_process release $slot
    } else {
        dict set jobs $id $job
        after 10 [list ::ide::process::poll $id]
    }
    if {$text ne {}} {catch {{*}$cb output $text} err}
    if {$done} {{*}$cb ended $result}
}
