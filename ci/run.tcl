# SPDX-License-Identifier: Apache-2.0
# Provider-independent native CI entry point.
set root [file dirname [file dirname [file normalize [info script]]]]
cd $root
set make make
set stage {}
foreach arg $argv {
    if {[regexp {^--make=(make|bmake|gmake)$} $arg -> value]} {set make $value
    } elseif {[regexp {^--stage=(.+)$} $arg -> value]} {set stage [file normalize $value]
    } else {error "Unknown option: $arg"}
}
proc run {args} {
    puts [list {*}$args]
    exec {*}$args >@stdout 2>@stderr
}
run [info nameofexecutable] configure.tcl --disable-ai --disable-agent
run $make
run $make check
if {$stage ne {}} {
    run $make install DESTDIR=$stage PREFIX=/usr/local
    if {![file isfile [file join $stage usr local bin ide]]} {error "Missing installed artifact"}
}
