# SPDX-License-Identifier: Apache-2.0
# BitKeeper local adapter. Commands and gfiles format checked against the
# user's BitKeeper source/master (31a94a6108ddc2aa95f56c71899ccbfd50a50d92).
# No bk status (it contacts parents), no Git index semantics.
proc ::ide::vcs::bk_check {ctx} {
    set root [dict get $ctx root]
    foreach name {BitKeeper/log BitKeeper/etc} {
        if {[catch {file lstat [file join $root $name] st}] || $st(type) ne "directory"} {error "Unsupported BitKeeper metadata directory: $name"}
    }
    # Modern BK stores SCCS metadata in .bk; the old direct SCCS directory
    # is intentionally not required. Reject symlinks in either root marker.
    foreach name {.bk SCCS} {
        if {![catch {file lstat [file join $root $name] st}] && $st(type) ne "directory"} {error "Unsupported BitKeeper metadata directory: $name"}
    }
    foreach name {BitKeeper/log/PRODUCT BitKeeper/log/COMPONENT BitKeeper/log/BAM BitKeeper/log/BAM_SERVER RESYNC} {
        if {![catch {file lstat [file join $root $name] st}]} {error "Nested, BAM or resolving BitKeeper repositories are not supported: $name"}
    }
    set actual [string trimright [run $ctx {root -S}] "\r\n"]
    if {[file normalize $actual] ne $root} {error "BitKeeper repository root does not match the selected directory"}
}
proc ::ide::vcs::bk_inspect {ctx} {
    return "[run $ctx {version}]\nLocal changesets (BitKeeper uses repository copies and revision numbers).\nPreparation creates pending deltas; the changeset requires separate confirmation."
}
proc ::ide::vcs::bk_parse_status {data} {
    if {$data eq {}} {return {}}
    if {[string index $data end] ne "\x00"} {error "Incomplete BitKeeper gfiles output"}
    set out {}
    foreach item [lrange [split $data \x00] 0 end-1] {
        if {![regexp {^([a-zA-Z-]{7,}) (.+)$} $item -> flags name]} {error "Invalid BitKeeper gfiles record"}
        set type [string index $flags 0]
        if {$type eq "x"} {set state new
        } elseif {$type eq "i"} {set state ignored
        } elseif {[string index $flags 5] eq "n"} {set state relocated
        } elseif {[string index $flags 3] eq "p"} {set state pending
        } elseif {[string index $flags 2] eq "c"} {set state modified
        } else {continue}
        lappend out [row $state $name {} $flags]
    }
    return $out
}

# BitKeeper preparation checks in selected working files into pending deltas;
# a changeset is a separate, explicitly confirmed operation. Pending lists
# are NUL-framed for reading and converted to BK's documented sfile|rev input.
proc ::ide::vcs::bk_pending {ctx} {
    set data [run $ctx {gfiles --no-cache -0 -pA}]
    if {$data eq {}} {return {}}
    if {[string index $data end] ne "\x00"} {error "Incomplete BitKeeper pending list"}
    set pending {}
    foreach entry [lrange [split $data \x00] 0 end-1] {
        if {![regexp {^(.+)\|([0-9]+(\.[0-9]+)+)$} $entry -> name rev]} {error "Invalid BitKeeper pending entry"}
        dict lappend pending $name $rev
    }
    return $pending
}
proc ::ide::vcs::bk_storage_path {ctx name} {
    set root [dict get $ctx root]
    if {[string match BitKeeper/deleted/* $name]} {
        # Only read the known deleted-file namespace; never navigate/editor-open it.
        if {![regexp {^BitKeeper/deleted/[0-9A-Fa-f]+/[^/]+$} $name] ||
            ![file isdirectory [file join $root BitKeeper deleted]]} {error "Unsupported BitKeeper deleted path"}
        if {$::tcl_platform(platform) eq "windows" && [regexp {[:\\]} $name]} {error "Invalid BitKeeper deleted path"}
        set prefix $root
        foreach part [split $name /] {
            if {$part in {. .. {}} || [regexp {[\x00\r\n|]} $part]} {error "Invalid BitKeeper deleted path"}
            set prefix [file join $prefix ./$part]
            if {![catch {file lstat $prefix st}] && $st(type) eq "link"} {error "Symlink in BitKeeper metadata"}
        }
        return $prefix
    }
    path $root $name
}
proc ::ide::vcs::bk_record {ctx name rev} {
    bk_storage_path $ctx $name
    if {![regexp {^[0-9]+(\.[0-9]+)+$} $rev]} {error "Invalid BitKeeper revision"}
    # Distinct output fields without path splitting on spaces or Unicode.
    set data [run $ctx [list prs -h -r$rev {-d:REV:\t:PARENT:\t:MPARENT:\t:DPN|PARENT:\t:KEY:} ./$name]]
    set fields [split $data \t]
    if {[llength $fields]!=5 || [lindex $fields 0] ne $rev} {error "Unsupported BitKeeper revision record"}
    lassign $fields current parent merge previous key
    return [dict create rev $current parent $parent merge $merge previous $previous key $key]
}
proc ::ide::vcs::bk_pending_info {ctx name revs} {
    if {![llength $revs] || [llength $revs]>64} {error "Too many pending deltas for one BitKeeper file"}
    set records {}
    set previous {}
    foreach rev $revs {
        set rec [bk_record $ctx $name $rev]
        if {[dict get $rec merge] ne {}} {error "Pending merge deltas are not supported"}
        if {$previous ne {} && $rev ne $previous} {error "Nonlinear pending BitKeeper deltas are not supported"}
        set previous [dict get $rec parent]
        lappend records $rec
    }
    set last [lindex $records end]
    set base [dict get $last parent]
    if {$base eq {}} {set base 1.0}
    set old [dict get $last previous]
    if {$old eq {}} {set old $name}
    return [dict create base $base old $old tip [lindex $revs 0] records $records]
}
proc ::ide::vcs::bk_status {ctx} {
    set out [bk_parse_status [run $ctx {gfiles --no-cache -0 -U -v -C -x -i -n -p}]]
    set pending [bk_pending $ctx]
    if {[dict size $pending]>48} {error "Too many pending files for bounded BitKeeper review"}
    set result {}
    foreach r $out {
        set name [dict get $r path]
        if {[dict exists $pending $name]} {
            set info [bk_pending_info $ctx $name [dict get $pending $name]]
            if {[dict get $info old] ne $name} {
                dict set r state renamed
                dict set r original [dict get $info old]
            }
        }
        dict set r storage $name
        lappend result $r
    }
    # Deleted files have no working gfile and are intentionally excluded by
    # gfiles -U. Recover their previous path from native revision metadata.
    dict for {name revs} $pending {
        if {![string match BitKeeper/deleted/* $name]} continue
        set info [bk_pending_info $ctx $name $revs]
        set r [row deleted [dict get $info old] {} pending]
        dict set r storage $name
        lappend result $r
    }
    return $result
}
proc ::ide::vcs::bk_find_row {ctx name} {
    set found {}
    foreach row [bk_status $ctx] {
        if {[dict get $row path] eq $name} {lappend found $row}
    }
    if {![llength $found]} {
        path [dict get $ctx root] $name 1
        return [dict create path $name storage $name state clean flags {} original {}]
    }
    if {[llength $found]!=1} {error "File status ambiguous; refresh"}
    return [lindex $found 0]
}
proc ::ide::vcs::bk_history {ctx {name {}}} {
    if {$name eq {}} {return [run $ctx {changes -S -20}]}
    set row [bk_find_row $ctx $name]
    set storage [dict get $row storage]
    bk_storage_path $ctx $storage
    run $ctx [list prs -h ./$storage]
}
proc ::ide::vcs::bk_diff {ctx name} {
    set row [bk_find_row $ctx $name]
    set storage [dict get $row storage]
    set pending [bk_pending $ctx]
    if {[dict exists $pending $storage]} {
        set info [bk_pending_info $ctx $storage [dict get $pending $storage]]
        set text "[dict get $row state]: [dict get $info old] -> $storage\n"
        append text [run $ctx [list diff -u -r[dict get $info base] -r[dict get $info tip] ./$storage]]
        if {[string index [dict get $row flags] 2] eq "c"} {
            append text "\nWorking file (not checked in):\n" [run $ctx [list diff -u ./$storage]]
        }
        return $text
    }
    if {[dict get $row state] in {ignored new}} {return "File is not yet under BitKeeper control; prepare a pending delta to review its content."}
    run $ctx [list diff -u ./$storage]
}
proc ::ide::vcs::bk_compare {ctx first second {name {}}} {
    if {$name eq {}} {error "BitKeeper revision comparison requires one file"}
    foreach rev [list $first $second] {
        if {![regexp {^[0-9]+(\.[0-9]+)+$} $rev]} {error "Enter numeric BitKeeper file revisions from history"}
    }
    set row [bk_find_row $ctx $name]
    set storage [dict get $row storage]
    bk_storage_path $ctx $storage
    run $ctx [list diff -u -r$first -r$second ./$storage]
}
proc ::ide::vcs::bk_head {ctx} {run $ctx {prs -h -r+ -d:KEY: ChangeSet}}
proc ::ide::vcs::bk_checkout {ctx name confirmed} {
    if {$confirmed ne "1"} {error "BitKeeper checkout requires explicit confirmation"}
    path [dict get $ctx root] $name 1
    # Verify a real tracked file, never apply edit recursively to a directory.
    run $ctx [list prs -h -r+ -d:KEY: ./$name]
    set locked [run $ctx [list gfiles -0 -l ./$name]]
    if {$locked ne {}} {return "File is already checked out for editing: $name"}
    run $ctx [list edit -q ./$name]
    return "Checked out for editing: $name"
}
proc ::ide::vcs::bk_preview {ctx storage} {
    bk_check $ctx
    set pending [bk_pending $ctx]
    set listData [run $ctx {sfiles --no-cache -0 -pC}]
    if {$listData ne {} && [string index $listData end] ne "\x00"} {error "Incomplete BitKeeper sfile list"}
    set tips [split $listData \x00]
    set entries {}
    set patch {}
    set commitList {}
    foreach name $storage {
        if {![dict exists $pending $name]} {error "Selected pending delta is missing; refresh"}
        if {[regexp {[\x00\r\n|\t]} $name]} {error "Unsupported BitKeeper commit path delimiter"}
        bk_storage_path $ctx $name
        set info [bk_pending_info $ctx $name [dict get $pending $name]]
        set tip [dict get $info tip]
        set parent [file dirname $name]
        set sfile SCCS/s.[file tail $name]
        if {$parent ne "."} {set sfile $parent/$sfile}
        set line $sfile|$tip
        if {$line ni $tips} {error "Pending sfile identity does not match BitKeeper output"}
        lappend commitList $line
        set state pending
        if {[string match BitKeeper/deleted/* $name]} {set state deleted
        } elseif {[dict get $info old] ne $name} {set state renamed}
        set label "[dict get $info old] -> $name ($state, $tip)"
        lappend entries [dict create path $label flags $state info $info]
        append patch "$label\n" [run $ctx [list diff -u -r[dict get $info base] -r$tip ./$name]] "\n"
        if {[string length [encoding convertto utf-8 $patch]]>524288} {error "BitKeeper preview exceeded output limit"}
    }
    if {![llength $entries]} {error "Select a pending file first"}
    return [dict create root [dict get $ctx root] kind bk head [bk_head $ctx] storage $storage staged $entries patch $patch list $commitList]
}
proc ::ide::vcs::bk_prepare {ctx selected confirmed} {
    if {$confirmed ne "1"} {error "Checking in BitKeeper deltas requires explicit confirmation"}
    if {![llength $selected] || [llength $selected]>48} {error "Select 1–48 BitKeeper files"}
    set rows [bk_status $ctx]
    set storage {}; set added {}; set changed {}
    foreach name $selected {
        set found {}
        foreach r $rows {if {[dict get $r path] eq $name} {lappend found $r}}
        if {[llength $found]!=1} {error "Selection missing or ambiguous; refresh"}
        set r [lindex $found 0]
        set s [dict get $r storage]
        if {[regexp {[\x00\r\n|\t]} $s]} {error "Unsupported BitKeeper commit path delimiter"}
        set state [dict get $r state]
        if {$state in {ignored relocated}} {error "Ignored or misplaced BitKeeper files cannot be checked in"}
        if {$state eq "new"} {
            path [dict get $ctx root] $s 1
            lappend added ./$s
        } elseif {$state ne "deleted" && [string index [dict get $r flags] 2] eq "c"} {
            path [dict get $ctx root] $s 1
            lappend changed ./$s
        }
        lappend storage $s
    }
    # Explicit, per-file checkin, not Git staging. On a partial error the
    # successful pending deltas are retained; no rollback/history rewriting.
    if {[llength $added]} {run $ctx [list new -q -yIDE-preparation {*}$added]}
    if {[llength $changed]} {run $ctx [list delta -q -yIDE-preparation {*}$changed]}
    bk_preview $ctx $storage
}
proc ::ide::vcs::bk_commit {ctx preview message confirmed} {
    if {$confirmed ne "1"} {error "Commit requires explicit confirmation"}
    if {[string trim $message] eq {} || [string length [encoding convertto utf-8 $message]]>8192 || [string first \x00 $message]>=0} {error "Invalid commit message"}
    if {$preview ne [bk_preview $ctx [dict get $preview storage]]} {error "Pending deltas or changeset changed; prepare and review again"}
    set f [file tempfile temp]
    try {
        fconfigure $f -encoding utf-8 -translation lf
        puts -nonewline $f $message
        close $f
        set f {}
        set input "[join [dict get $preview list] \n]\n"
        set result [run $ctx [list commit -S -q -Y $temp -] $input]
        return "$result\nCreated local BitKeeper changeset: [bk_head $ctx]"
    } finally {
        if {$f ne {}} {close $f}
        file delete -- $temp
    }
}

# Native tools: verified against man/man1/bk-*.1, src/bk.c:launch_wish,
# src/tclsh.c:bk_findInterpreter and src/gui/{citool,fmtool,fm3tool}.tcl.
# The installed bk waits for its Wish child; keep the channel until exit.
proc ::ide::vcs::bk_native_capabilities {ctx} {
    set root [dict get $ctx root]
    set bin [string trimright [run $ctx {bin}] "\r\n"]
    if {[file pathtype $bin] ne "absolute" || ![file isdirectory $bin]} {return {}}
    set bin [file normalize $bin]
    set data $bin
    set descriptor [file join $bin .bk-data-path]
    if {[file isfile $descriptor]} {
        set f [open $descriptor rb]
        try {set raw [read $f 4096]} finally {close $f}
        if {![regexp {^([A-Za-z0-9_./+\-]+)\n$} $raw -> rel] ||
            [file pathtype $rel] ne "relative"} {return {}}
        set data [file normalize [file join $bin $rel]]
    }
    foreach dir [list $bin $data] {
        if {$dir eq $root || [llength [::ide::project::relative_components $root $dir]]} {return {}}
    }
    # Current private runtime, Windows portable/system runtime with receipt,
    # and Unix system Tk installations. The launcher remains authoritative:
    # this is a conservative availability probe, not a display test.
    set wish 0
    foreach name {bk-wish wish.exe} {
        set p [file join $bin runtime bin $name]
        if {[file isfile $p] && [file executable $p]} {set wish 1}
    }
    if {$::tcl_platform(platform) eq "windows" && [file isfile [file join $bin .bk-installed.json]] &&
        [file isfile [file join $bin runtime version.txt]]} {set wish 1}
    if {$::tcl_platform(platform) ne "windows"} {
        foreach dir [trusted_dirs $root] {
            foreach name {wish wish9.1 wish9.0 wish8.6} {
                set p [file join $dir $name]
                if {[file isfile $p] && [file executable $p]} {set wish 1}
            }
        }
    }
    if {!$wish} {return {}}
    set tools {}
    foreach name {citool difftool revtool csettool fmtool fm3tool helptool} {
        if {[file isfile [file join $data gui lib $name]]} {lappend tools $name}
    }
    return $tools
}
proc ::ide::vcs::bk_native_file {ctx name {existing 1}} {
    set root [dict get $ctx root]
    set p [path $root $name $existing]
    # Reject nested repositories even if an arbitrary file has been supplied.
    if {[dict get [discover [file dirname $p]] root] ne $root} {error "File belongs to another repository"}
    # Native Tcl/Tk tools contain their own exec calls; never pass a bare
    # option, pipeline or redirection token to those scripts.
    if {[regexp {(^|/)([<>]|2>|\|)} $name] || $name in {- &}} {error "Unsupported native-tool filename"}
    return ./$name
}
proc ::ide::vcs::bk_native_output {ctx name} {
    set arg [bk_native_file $ctx $name 0]
    set p [path [dict get $ctx root] $name]
    if {![catch {file lstat $p st}]} {error "Choose a new, non-existing merge output file"}
    if {![file isdirectory [file dirname $p]]} {error "Merge output directory must exist"}
    return $arg
}
proc ::ide::vcs::bk_native_revision {rev} {
    if {![regexp {^[0-9]+(\.[0-9]+)+$} $rev]} {error "Enter a numeric BitKeeper revision"}
    return $rev
}
proc ::ide::vcs::bk_native_argv {ctx name args} {
    switch -- $name {
        citool {
            if {[llength $args]>48} {error "Select at most 48 files"}
            return [linsert [lmap p $args {bk_native_file $ctx $p}] 0 citool]
        }
        revtool {
            if {[llength $args]>1} {error "Select at most one file"}
            return [linsert [lmap p $args {bk_native_file $ctx $p}] 0 revtool]
        }
        csettool {
            if {[llength $args]>1} {error "Select at most one changeset"}
            if {[llength $args]} {return [list csettool -r[bk_native_revision [lindex $args 0]]]}
            return {csettool}
        }
        difftool {
            if {[llength $args]==0} {return {difftool}}
            if {[llength $args]==1} {return [list difftool [bk_native_file $ctx [lindex $args 0]]]}
            if {[llength $args]!=3} {error "Select a file and two revisions"}
            lassign $args file a b
            return [list difftool -r[bk_native_revision $a] -r[bk_native_revision $b] [bk_native_file $ctx $file]]
        }
        fmtool {
            if {[llength $args]!=3} {error "Select two input files and a new output file"}
            lassign $args left right out
            return [list fmtool [bk_native_file $ctx $left] [bk_native_file $ctx $right] [bk_native_output $ctx $out]]
        }
        fm3tool {
            if {[llength $args]!=4} {error "Select a file, two revisions and an optional new output file"}
            lassign $args file left right out
            set argv {fm3tool}
            if {$out eq {}} {lappend argv -n} else {lappend argv -o [bk_native_output $ctx $out]}
            return [concat $argv [list -l[bk_native_revision $left] -r[bk_native_revision $right] [bk_native_file $ctx $file]]]
        }
        helptool {
            if {[llength $args]>1} {error "Select at most one help topic"}
            if {![llength $args]} {return {helptool}}
            set topic [lindex $args 0]
            if {![regexp {^[a-z][a-z0-9-]*$} $topic]} {error "Invalid help topic"}
            return [list helptool $topic]
        }
        default {error "Unsupported BitKeeper native GUI tool"}
    }
}
proc ::ide::vcs::bk_native {ctx name confirmed args} {
    if {$confirmed ne "1"} {error "Opening the native tool requires explicit confirmation"}
    if {$name ni [bk_native_capabilities $ctx]} {error "BitKeeper $name GUI unavailable. Use the local CLI-backed panel instead."}
    set argv [bk_native_argv $ctx $name {*}$args]
    # No -f, no automatic commit/merge, no remote command, no trigger execution.
    # User actions in BitKeeper's own windows remain under their control.
    run $ctx $argv {} {0} 1
}
proc ::ide::vcs::bk_help {ctx {topic {}}} {
    if {$topic eq {}} {return [run $ctx {help -p}]}
    set argv [bk_native_argv $ctx helptool $topic]
    run $ctx [list help -p [lindex $argv 1]]
}
# The GUI itself uses BitKeeper's native raw-file differ (src/ndiff.c).
# Exit 1 denotes differences, not failure; never merge or write either file.
proc ::ide::vcs::bk_file_compare {ctx left right} {
    run $ctx [list ndiff -u [bk_native_file $ctx $left] [bk_native_file $ctx $right]] {} {0 1}
}
