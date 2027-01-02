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
    # Dedicated ref groups have an auditable, fail-closed summary.
    proc selectGroup {event ref input} {
        if {$event eq "push"} {
            foreach group {unix desktop all} {
                if {[string match refs/heads/tests/ide-extended-os-qualification-$group-* $ref]} {return $group}
            }
            error "Unrecognized platform qualification ref: $ref"
        }
        if {$event eq "workflow_dispatch" && $input in {unix desktop all}} {return $input}
        error "Invalid platform qualification event or selection"
    }
    proc checkGroup {group results} {
        set names {linux-tcl8 debian-tcl8 linux-tcl9 freebsd netbsd openbsd macos windows}
        if {[llength $results] != [llength $names]} {error "Incomplete platform result vector"}
        switch -- $group {
            unix {set unix success; set desktop skipped; set jobs 8}
            desktop {set unix skipped; set desktop success; set jobs 2}
            all {set unix success; set desktop success; set jobs 10}
            default {error "Invalid platform group: $group"}
        }
        # Linux Tcl8 and FreeBSD each contribute two matrix members; their
        # aggregate is selected atomically, not per member. fail-fast is false.
        foreach name $names actual $results {
            set expected [expr {$name in {macos windows} ? $desktop : $unix}]
            if {$actual ne $expected} {error "Incomplete platform qualification: $name expected $expected, observed $actual"}
        }
        return [dict create group $group jobs $jobs full [expr {$group eq "all"}]]
    }
    proc summarize {event ref input args} {
        set receipt [checkGroup [selectGroup $event $ref $input] $args]
        puts "IDE_PLATFORM_QUALIFIED group=[dict get $receipt group] jobs=[dict get $receipt jobs]"
        if {[dict get $receipt full]} {puts IDE_FULL_PLATFORM_QUALIFIED}
    }
    proc verifySdk {prefix} {
        foreach path {lib/libai.a lib/pkgconfig/libai.pc include/libai/libai.h share/doc/libai/LICENSE} {
            if {![file isfile [file join $prefix $path]]} {error "Missing installed SDK artifact: $path"}
        }
    }
    # Keep both build paths independently qualified, including installed artifacts.
    proc plan {options exe suffix} {
        set make [dict get $options make]
        set work [dict get $options work]
        set sdk [dict get $options sdk]
        set sdkStage [file join $work libai]
        set sdkRoot [file join $sdkStage usr local]
        set sdkBuild [file join $work libai-build]
        if {[dict get $options os] eq "Windows NT"} {
            # libai's native Windows test path is native UCRT CMake/Ninja.
            # Stage the exact same archive/header prefix as the Unix Make path.
            set sdkConfigure [list cmake -S $sdk -B $sdkBuild -G Ninja -DCMAKE_BUILD_TYPE=Debug \
                -DLIBAI_BUILD_TESTING=ON -DLIBAI_INSTALL=ON -DLIBAI_TCLSH=$exe \
                -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_INSTALL_INCLUDEDIR=include \
                -DCMAKE_INSTALL_DOCDIR=share/doc/libai -DCMAKE_INSTALL_PREFIX=$sdkRoot]
            foreach flag [dict get $options cmake] {
                if {[regexp {^-D(CMAKE_PREFIX_PATH|CMAKE_C_COMPILER|CURL_ROOT)=} $flag]} {lappend sdkConfigure $flag}
            }
            set result [list [list sdk-configure $sdkConfigure] \
                [list sdk-build [list cmake --build $sdkBuild --parallel 2]] \
                [list sdk-test [list ctest --test-dir $sdkBuild --output-on-failure --no-tests=error]] \
                [list sdk-install [list cmake --install $sdkBuild]]]
        } else {
            set result [list [list sdk [list $exe [file join $sdk ci run.tcl] --make=$make --stage=$sdkStage --build-dir=$sdkBuild]]]
        }
        lappend result [list sdk-verify [list @SDK $sdkRoot]]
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
                [list installed-profiles-$ai [list [file join $prefix bin ide$suffix] --headless --script tests/runtime-profiles.test]] \
                [list installed-cursor-$ai [list [file join $prefix bin ide$suffix] --headless --script tests/nativeui-cursor.test]] \
                [list installed-appearance-$ai [list [file join $prefix bin ide$suffix] --headless --script tests/nativeui-appearance.test]] \
                [list runtime-$ai-cmake [list @GUI [file join $build ide$suffix] --script tests/extended-runtime.tcl]] \
                [list runtime-$ai-cmake-installed [list @GUI [file join $prefix bin ide$suffix] --script tests/extended-runtime.tcl]]
            foreach binary [list [file join $build ide$suffix] [file join $prefix bin ide$suffix]] profile {build installed} {
                foreach test {gui-smoke.tcl gui-events.test gui-vcs.test designer-ui.test} {
                    if {$test eq "gui-vcs.test" && [dict get $options os] eq "Darwin"} {
                        lappend result [list gui-$ai-$profile-$test [list @GUI $exe tests/run-gui-vcs.tcl $binary]]
                    } else {
                        lappend result [list gui-$ai-$profile-$test [list @GUI $binary --script tests/$test]]
                    }
                }
                # The profile launcher opens actual documents in all three modes.
                lappend result [list gui-$ai-$profile-profiles [list @GUI $exe tests/run-gui-profiles.tcl $binary]]
                # The cursor contract must also hold before first map and in
                # ordinary dialogs of every graphical launch profile.
                foreach mode {notepad editor ide} {
                    lappend result [list gui-$ai-$profile-cursor-$mode [list @GUI $binary --mode=$mode --script tests/nativeui-cursor.gui.test]]
                    lappend result [list gui-$ai-$profile-appearance-$mode [list @GUI $binary --mode=$mode --script tests/nativeui-appearance.gui.test]]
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
        if {$os eq "Windows NT"} {set sdkEntry CMakeLists.txt} else {set sdkEntry [file join ci run.tcl]}
        if {![file isfile [file join $sdk $sdkEntry]]} {error "Missing standalone SDK source"}
        if {[file exists $work]} {error "Use a fresh extended qualification working directory"}
        cd $root
        if {[file exists native-build]} {error "Use a fresh native build tree"}
        file mkdir $work
        set ::env(IDE_TEST_TCLSH) [info nameofexecutable]
        # Git is a test prerequisite, not a mandatory IDE runtime dependency.
        if {[auto_execok git] eq {}} {error "Extended qualification requires Git"}
        invoke git --version
        set ::env(IDE_TEST_REQUIRE_GIT) 1
        if {$os eq "Darwin"} {set ::env(IDE_TEST_SPLIT_GUI_VCS) 1}
        set ::env(IDE_TEST_TCL_MAJOR) $major
        set ::env(IDE_TEST_LARGE) 1
        if {[info exists ::env(CC)]} {set cc $::env(CC)} else {set cc cc}
        invoke $cc --version
        set gui {}
        if {[auto_execok xvfb-run] ne {}} {
            set gui {xvfb-run -a -s {-screen 0 1920x1080x24 -nolisten tcp}}
            set ::env(IDE_TEST_FULLHD) 1
        } elseif {$::tcl_platform(platform) ne "windows" && $os ne "Darwin" && ![info exists ::env(DISPLAY)]} {
            error "Extended qualification requires a graphical environment"
        }
        set suffix [expr {$::tcl_platform(platform) eq "windows" ? ".exe" : ""}]
        puts "Actual qualification host: $os, Tcl [info patchlevel], machine $::tcl_platform(machine)"
        foreach entry [plan $options [info nameofexecutable] $suffix] {
            lassign $entry name command
            if {[regexp {^runtime-(off|on)-} $name -> profile]} {set ::env(IDE_TEST_EXPECT_AI) $profile}
            if {[lindex $command 0] eq "@SDK"} {
                verifySdk [lindex $command 1]
            } else {
                if {[lindex $command 0] eq "@GUI"} {set command [concat $gui [lrange $command 1 end]]}
                invoke {*}$command
            }
            puts "PASS extended-os $name"
        }
        puts "IDE_EXTENDED_OS_QUALIFIED $os Tcl$major AI=off,on native,cmake,installed,gui"
    }
}
if {[file normalize [info script]] eq [file normalize $::argv0]} {
    if {[lindex $::argv 0] eq "--summarize-group"} {
        ::ide::extended::summarize {*}[lrange $::argv 1 end]
    } else {
        ::ide::extended::main {*}$::argv
    }
}
