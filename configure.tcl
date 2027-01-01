# SPDX-License-Identifier: Apache-2.0
# Native make configuration.
set prefix /usr/local
set cc cc
if {[info exists ::env(CC)]} {set cc $::env(CC)}
set ai 0
set libai /usr/local
set cflags {}
set libs {}
if {[lsearch -exact $argv --help] >= 0} {
    puts {Usage: tclsh configure.tcl [options]
  --help                  Show this help
  --prefix=PATH           Installation prefix (default /usr/local)
  --enable-ai             Enable libai integration
  --disable-ai            Disable libai integration (default)
  --with-libai=PATH       Installed libai prefix
  --disable-agent         Legacy compatibility option (no effect)
Environment: CC, TCLTK_CFLAGS, TCLTK_LIBS}
    exit 0
}
foreach arg $argv {
    if {[regexp {^--prefix=(.+)$} $arg -> value]} {set prefix $value
    } elseif {$arg eq "--enable-ai"} {set ai 1
    } elseif {[regexp {^--with-libai=(.+)$} $arg -> value]} {set libai $value
    } elseif {$arg eq "--disable-ai"} {set ai 0
    } elseif {$arg eq "--disable-agent"} {
    } else {error "Unsupported option: $arg"}
}
# Prefer the ABI of the interpreter running configure.
# FreeBSD and other systems may expose only versioned pkg-config modules.
if {![info exists ::env(TCLTK_CFLAGS)] || ![info exists ::env(TCLTK_LIBS)]} {
    set version [info tclversion]
    set modules {}
    set tclModules [list tcl$version tcl-$version tcl]
    set tkModules [list tk$version tk-$version tk]
    if {![catch {exec pkg-config --list-all} catalog]} {
        foreach line [split $catalog "\n"] {
            set name [lindex [regexp -all -inline {\S+} $line] 0]
            if {[regexp -nocase {^tcl} $name]} {lappend tclModules $name}
            if {[regexp -nocase {^tk} $name]} {lappend tkModules $name}
        }
    }
    foreach tcl [lsort -unique $tclModules] {
        foreach tk [lsort -unique $tkModules] {
            if {[catch {exec pkg-config --modversion $tcl} tv] ||
                [catch {exec pkg-config --modversion $tk} kv]} {
                continue
            }
            if {![string match "${version}.*" $tv] && $tv ne $version} {continue}
            if {![string match "${version}.*" $kv] && $kv ne $version} {continue}
            if {[catch {exec pkg-config --cflags $tk $tcl} detectedFlags] ||
                [catch {exec pkg-config --libs $tk $tcl} detectedLibs]} {
                continue
            }
            set modules [list $tk $tcl]
            break
        }
        if {[llength $modules]} {break}
    }
    if {![llength $modules]} {
        # Derive search roots from the active interpreter and its runtime metadata.
        set roots [list [file dirname [info library]] \
            [file dirname [file dirname [file normalize [info nameofexecutable]]]]]
        foreach key {libdir,runtime libdir,install includedir,runtime includedir,install} {
            if {![catch {::tcl::pkgconfig get $key} dir] && $dir ne ""} {
                lappend roots $dir [file dirname $dir]
            }
        }
        set tclConfigs {}
        set tkConfigs {}
        foreach root [lsort -unique $roots] {
            foreach pattern {tclConfig.sh */tclConfig.sh */*/tclConfig.sh} {
                lappend tclConfigs {*}[glob -nocomplain -types f -directory $root $pattern]
            }
            foreach pattern {tkConfig.sh */tkConfig.sh */*/tkConfig.sh} {
                lappend tkConfigs {*}[glob -nocomplain -types f -directory $root $pattern]
            }
        }
        foreach tc [lsort -unique $tclConfigs] {
            foreach kc [lsort -unique $tkConfigs] {
                if {[catch {exec sh -c {
                    . "$1" || exit 1
                    . "$2" || exit 1
                    printf '%s\n' "$TCL_VERSION" "$TK_VERSION" "$TCL_INCLUDE_SPEC $TK_INCLUDE_SPEC $TK_XINCLUDES" "$TK_LIB_SPEC $TCL_LIB_SPEC $TK_XLIBSW"
                } sh [file normalize $tc] [file normalize $kc]} config]} {continue}
                lassign [split $config "\n"] tv kv cf lf
                if {$tv ne $version || $kv ne $version || $cf eq "" || $lf eq ""} {continue}
                set detectedFlags $cf
                set detectedLibs $lf
                set modules [list $tc $kc]
                break
            }
            if {[llength $modules]} {break}
        }
        if {![llength $modules]} {
            error "Cannot find matching Tcl/Tk $version development files via pkg-config or Tcl/Tk configuration scripts; set TCLTK_CFLAGS and TCLTK_LIBS explicitly"
        }
    }
    puts "Detected Tcl/Tk modules: $modules"
}
if {[info exists ::env(TCLTK_CFLAGS)]} {
    set cflags $::env(TCLTK_CFLAGS)
} else {
    set cflags $detectedFlags
}
if {[info exists ::env(TCLTK_LIBS)]} {
    set libs $::env(TCLTK_LIBS)
} else {
    set libs $detectedLibs
}
# X11 headers may reside outside the compiler's default search path.
if {![info exists ::env(TCLTK_CFLAGS)] && ![catch {exec pkg-config --cflags x11} xflags]} {
    append cflags " " $xflags
}
set os $::tcl_platform(os)
set suffix {}
set platformSources src/process_posix.c
set platformFlags {}
set platformLibs {}
switch -- $os {
    FreeBSD {set platformFlags -DIDE_LIBUTIL_H; set platformLibs "-pthread -lutil"}
    Linux {set platformFlags "-DIDE_PTY_H -D_DEFAULT_SOURCE=1"; set platformLibs "-pthread -lutil"}
    NetBSD - OpenBSD - DragonFly {set platformLibs "-pthread -lutil"}
    Darwin {set platformLibs -pthread}
    "Windows NT" {set suffix .exe; set platformSources src/process_windows.c; set platformLibs -lbcrypt}
    default {error "Native make platform not yet supported: $os"}
}
set aiFlags {}
set aiLibs {}
set aiSources {}
if {$ai} {
    if {![file isfile [file join $libai lib libai.a]] || ![file isfile [file join $libai include libai provider.h]]} {error "Installed libai not found"}
    set aiFlags "-DIDE_ENABLE_AI=1 -I$libai/include/libai [exec pkg-config --cflags libcurl]"
    set aiLibs "$libai/lib/libai.a [exec pkg-config --libs libcurl]"
    set aiSources "src/ai_bridge.c src/ai_async.c"
}
foreach value [list $prefix $cc $cflags $libs $libai $aiFlags $aiLibs] {
    if {[regexp {[\r\n#$]} $value]} {error "Unsupported character in make configuration"}
}
set f [open Makefile.config w]
puts $f "# Generated by configure.tcl"
foreach {key value} [list PREFIX $prefix EXE_SUFFIX $suffix CC $cc TCLTK_CFLAGS $cflags TCLTK_LIBS $libs PLATFORM_SOURCES $platformSources PLATFORM_CFLAGS $platformFlags PLATFORM_LIBS $platformLibs AI_CFLAGS $aiFlags AI_LIBS $aiLibs AI_SOURCES $aiSources] {
    puts $f "$key = $value"
}
close $f
set f [open Makefile.native r]
set rules [read $f]
close $f
set f [open Makefile.config r]
set config [read $f]
close $f
set f [open Makefile w]
puts -nonewline $f "$config\n$rules"
close $f
puts "Configured IDE for $os; run make"
