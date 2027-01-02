# SPDX-License-Identifier: Apache-2.0
# Provider-independent native CI entry point.
set root [file dirname [file dirname [file normalize [info script]]]]
set make make
set stage {}
set libai {}
set requireGui 0
foreach arg $argv {
    if {[regexp {^--make=(make|bmake|gmake)$} $arg -> value]} {set make $value
    } elseif {[regexp {^--stage=(.+)$} $arg -> value]} {set stage [file normalize $value]
    } elseif {[regexp {^--with-libai=(.+)$} $arg -> value]} {set libai [file normalize $value]
    } elseif {$arg eq "--require-gui"} {set requireGui 1
    } else {error "Unknown option: $arg"}
}
cd $root
set ::env(IDE_TEST_TCLSH) [info nameofexecutable]
proc run {args} {
    puts [list {*}$args]
    if {[catch {exec {*}$args >@stdout 2>@stderr} message options]} {
        puts stderr "CI command failed: [list {*}$args]"
        return -options $options $message
    }
}
if {$::tcl_platform(os) eq "FreeBSD"} {
    run sh ci/check-freebsd-release.sh
    run sh ci/test-freebsd-release.sh
}
if {$libai eq {}} {
    run [info nameofexecutable] configure.tcl --disable-ai --disable-agent
} else {
    run [info nameofexecutable] configure.tcl --enable-ai --with-libai=$libai --disable-agent
}
set suffix [expr {$::tcl_platform(platform) eq "windows" ? ".exe" : ""}]
set binary ./native-build/ide$suffix
run $make
if {$::tcl_platform(platform) eq "windows"} {
    run $make native-build/pty_windows.exe
    set ::env(IDE_PTY_FIXTURE) [file normalize native-build/pty_windows.exe]
}
# Only the explicit extended macOS lane switches to the existing CTest
# deadline for each named VCS case of the actual native Make-built binary.
if {$::tcl_platform(os) eq "Darwin" && [info exists ::env(IDE_TEST_SPLIT_GUI_VCS)] && $::env(IDE_TEST_SPLIT_GUI_VCS) eq "1"} {
    run $make check IDE_VCS_SPLIT=1
} else {
    run $make check
}
run [info nameofexecutable] tests/gui-exit.test
if {$::tcl_platform(platform) eq "windows"} {
    for {set i 0} {$i<5} {incr i} {
        run $binary --headless --script tests/terminal.test
    }
}
set guiRunner {}
if {[auto_execok xvfb-run] ne {}} {
    set guiRunner {xvfb-run -a -s {-screen 0 1920x1080x24 -nolisten tcp}}
    set ::env(IDE_TEST_FULLHD) 1
} elseif {$::tcl_platform(platform) eq "windows" || $::tcl_platform(os) eq "Darwin" || [info exists ::env(DISPLAY)]} {
    set guiRunner [list]
} else {
    set guiRunner skip
}
if {$guiRunner eq "skip" && $requireGui} {error "GUI test qualification requires a graphical environment"}
if {$guiRunner ne "skip"} {
    run {*}$guiRunner $binary --script tests/gui-smoke.tcl
    run {*}$guiRunner [info nameofexecutable] tests/run-gui-profiles.tcl $binary
    run {*}$guiRunner $binary --script tests/nativeui-cursor.gui.test
    foreach mode {notepad editor ide} {run {*}$guiRunner $binary --mode=$mode --script tests/nativeui-appearance.gui.test}
    run {*}$guiRunner $binary --script tests/gui-events.test
    if {$::tcl_platform(os) eq "Darwin" && [info exists ::env(IDE_TEST_SPLIT_GUI_VCS)] && $::env(IDE_TEST_SPLIT_GUI_VCS) eq "1"} {
        run [info nameofexecutable] tests/run-gui-vcs.tcl $binary
    } else {
        run {*}$guiRunner $binary --script tests/gui-vcs.test
    }
    run {*}$guiRunner $binary --script tests/designer-ui.test
    if {$libai ne {}} {
        run {*}$guiRunner [info nameofexecutable] tests/http_fixture.tcl $binary --script tests/ai_gui.tcl
    }
}
if {$libai ne {}} {
    foreach test {ai_config ai_context ai_catalog} {
        run $binary --headless --script tests/$test.test
    }
    foreach test {ai_bridge ai_async} {
        run [info nameofexecutable] tests/http_fixture.tcl $binary --headless --script tests/$test.test
    }
}
if {$stage ne {}} {
    run $make install DESTDIR=$stage PREFIX=/usr/local
    set exe [file join $stage usr local bin ide$suffix]
    if {![file isfile $exe]} {error "Missing installed artifact"}
    run $exe --version
    run $exe --headless --script tests/core.test
    run $exe --headless --script tests/nativeui-cursor.test
    run $exe --headless --script tests/nativeui-appearance.test
    if {$guiRunner ne "skip"} {
        run {*}$guiRunner $exe --script tests/nativeui-cursor.gui.test
        foreach mode {notepad editor ide} {run {*}$guiRunner $exe --mode=$mode --script tests/nativeui-appearance.gui.test}
    }
    run $exe --headless --script tests/designer.test
    run $exe --headless --script tests/runtime-profiles.test
    if {$guiRunner ne "skip"} {
        run {*}$guiRunner [info nameofexecutable] tests/run-gui-profiles.tcl $exe
    }
    if {$libai ne {}} {
        foreach test {ai_config ai_context ai_catalog} {
            run $exe --headless --script tests/$test.test
        }
        foreach test {ai_bridge ai_async} {
            run [info nameofexecutable] tests/http_fixture.tcl $exe --headless --script tests/$test.test
        }
    }
}

# Coordinated validation against the tested libai revision.
