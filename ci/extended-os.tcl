# SPDX-License-Identifier: Apache-2.0
# Explicit native/CMake A/B qualification; no live AI provider is used.
namespace eval ::ide::extended {
    variable root [file dirname [file dirname [file normalize [info script]]]]
    proc invoke {args} {
        puts [list {*}$args]
        if {[catch {exec {*}$args >@stdout 2>@stderr} message opts]} {
            puts stderr "Extended qualification failed: [list {*}$args]"
            return -options $opts $message
        }
    }
    proc parse {args} {
        set values [dict create make make major {} os {} work {} sdk {} cmake {}]
        foreach arg $args {
            if {[regexp {^--make=(make|bmake|gmake)$} $arg -> value]} {dict set values make $value
            } elseif {[regexp {^--tcl-major=([89])$} $arg -> value]} {dict set values major $value
            } elseif {[regexp {^--expect-os=(Linux|FreeBSD|NetBSD|OpenBSD|Darwin|Windows NT)$} $arg -> value]} {dict set values os $value
            } elseif {[regexp {^--work=(.+)$} $arg -> value]} {dict set values work [file normalize $value]
            } elseif {[regexp {^--with-sdk-source=(.+)$} $arg -> value]} {dict set values sdk [file normalize $value]
            } elseif {[regexp {^-D(TCL_TCLSH|TCL_LIBRARY|TK_LIBRARY|TCL_INCLUDE_PATH|TK_INCLUDE_PATH|CMAKE_FIND_FRAMEWORK|CMAKE_PREFIX_PATH|CMAKE_C_COMPILER|CURL_ROOT)=.+$} $arg]} {
                dict lappend values cmake $arg
            } else {error "Unknown extended CI option: $arg"}
        }
        foreach key {major os work sdk} {
            if {[dict get $values $key] eq {}} {error "Missing extended CI option: $key"}
        }
        return $values
    }
    # Keep both build paths independently qualified, including installed artifacts.
    proc plan {options exe suffix} {
        set make [dict get $options make]
        set work [dict get $options work]
        set sdk [dict get $options sdk]
        set sdkStage [file join $work libai]
        set sdkRoot [file join $sdkStage usr local]
        set result [list [list sdk [list $exe [file join $sdk ci run.tcl] --make=$make --stage=$sdkStage --build-dir=[file join $work libai-build]]]]
        foreach ai {off on} {
            set stage [file join $work native-$ai]
            set build [file join $work cmake-$ai]
            set prefix [file join $work install-$ai]
            set native [list $exe ci/run.tcl --make=$make --require-gui --stage=$stage]
            set configure [list cmake -S . -B $build -DCMAKE_BUILD_TYPE=Debug -DBUILD_TESTING=ON -DIDE_ENABLE_AI=[string toupper $ai] {*}[dict get $options cmake]]
            if {$ai eq "on"} {
                lappend native --with-libai=$sdkRoot
                lappend configure -DIDE_LIBAI_ROOT=$sdkRoot -DIDE_LIBAI_MODE=PREFIX
            }
            lappend result [list native-$ai $native] \
                [list runtime-$ai-native [list @GUI [file join native-build ide$suffix] --script tests/extended-runtime.tcl]] \
                [list runtime-$ai-native-installed [list @GUI [file join $stage usr local bin ide$suffix] --script tests/extended-runtime.tcl]] \
                [list native-clean-$ai [list $make clean]] \
                [list cmake-configure-$ai $configure] \
                [list cmake-build-$ai [list cmake --build $build --parallel 2]] \
                [list cmake-test-$ai [list ctest --test-dir $build --output-on-failure --verbose]] \
                [list cmake-install-$ai [list cmake --install $build --prefix $prefix]] \
                [list installed-version-$ai [list [file join $prefix bin ide$suffix] --version]] \
                [list installed-core-$ai [list [file join $prefix bin ide$suffix] --headless --script tests/core.test]] \
                [list installed-designer-$ai [list [file join $prefix bin ide$suffix] --headless --script tests/designer.test]] \
                [list runtime-$ai-cmake [list @GUI [file join $build ide$suffix] --script tests/extended-runtime.tcl]] \
                [list runtime-$ai-cmake-installed [list @GUI [file join $prefix bin ide$suffix] --script tests/extended-runtime.tcl]]
            foreach binary [list [file join $build ide$suffix] [file join $prefix bin ide$suffix]] profile {build installed} {
                foreach test {gui-smoke.tcl gui-events.test gui-vcs.test designer-ui.test} {
                    lappend result [list gui-$ai-$profile-$test [list @GUI $binary --script tests/$test]]
                }
                if {$ai eq "on"} {
                    lappend result [list gui-$ai-$profile-ai [list @GUI $exe tests/http_fixture.tcl $binary --script tests/ai_gui.tcl]]
                }
            }
        }
        return $result
    }
    proc main {args} {
        variable root
        set options [parse {*}$args]
        set major [dict get $options major]
        set os [dict get $options os]
        set work [dict get $options work]
        set sdk [dict get $options sdk]
        if {$::tcl_platform(os) ne $os} {error "Expected OS $os, observed $::tcl_platform(os)"}
        if {[lindex [split [info patchlevel] .] 0] ne $major} {error "Expected Tcl $major, observed [info patchlevel]"}
        if {![file isfile [file join $sdk ci run.tcl]]} {error "Missing standalone SDK source"}
        if {[file exists $work]} {error "Use a fresh extended qualification working directory"}
        cd $root
        if {[file exists native-build]} {error "Use a fresh native build tree"}
        file mkdir $work
        set ::env(IDE_TEST_TCL_MAJOR) $major
        set ::env(IDE_TEST_LARGE) 1
        if {[info exists ::env(CC)]} {set cc $::env(CC)} else {set cc cc}
        invoke $cc --version
        set gui {}
        if {[auto_execok xvfb-run] ne {}} {set gui {xvfb-run -a}
        } elseif {$::tcl_platform(platform) ne "windows" && $os ne "Darwin" && ![info exists ::env(DISPLAY)]} {
            error "Extended qualification requires a graphical environment"
        }
        set suffix [expr {$::tcl_platform(platform) eq "windows" ? ".exe" : ""}]
        puts "Actual qualification host: $os, Tcl [info patchlevel], machine $::tcl_platform(machine)"
        foreach entry [plan $options [info nameofexecutable] $suffix] {
            lassign $entry name command
            if {[regexp {^runtime-(off|on)-} $name -> profile]} {set ::env(IDE_TEST_EXPECT_AI) $profile}
            if {[lindex $command 0] eq "@GUI"} {set command [concat $gui [lrange $command 1 end]]}
            invoke {*}$command
            puts "PASS extended-os $name"
        }
        puts "IDE_EXTENDED_OS_QUALIFIED $os Tcl$major AI=off,on native,cmake,installed,gui"
    }
}
if {[file normalize [info script]] eq [file normalize $::argv0]} {
    ::ide::extended::main {*}$::argv
}
