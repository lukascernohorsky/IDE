# SPDX-License-Identifier: Apache-2.0
# Finish only an already-started conventional two-parent Git merge.
# All Git calls still use the checked asynchronous literal-argv bridge.
proc ::ide::vcs::git_bounded_file {name limit} {
    file lstat $name st
    if {$st(type) ne "file" || $st(size)>$limit} {error "Not a bounded regular file: [file tail $name]"}
    set f [open $name rb]
    try {set bytes [read $f [expr {$limit+1}]]} finally {close $f}
    if {[string length $bytes]>$limit} {error "File exceeded the preview limit"}
    return $bytes
}
proc ::ide::vcs::git_merge_meta {ctx} {
    set meta [file join [dict get $ctx root] .git]
    foreach name {CHERRY_PICK_HEAD REVERT_HEAD REBASE_HEAD rebase-merge rebase-apply sequencer BISECT_START MERGE_AUTOSTASH SQUASH_MSG} {
        if {![catch {file lstat [file join $meta $name] st}]} {
            error "Unsupported in-progress operation ($name); finish it outside IDE"
        }
    }
    set files {}
    foreach name {MERGE_HEAD ORIG_HEAD MERGE_MSG MERGE_MODE AUTO_MERGE MERGE_RR} {
        set p [file join $meta $name]
        if {![catch {file lstat $p st}]} {dict set files $name [git_bounded_file $p 65536]}
    }
    if {![dict exists $files MERGE_HEAD] || ![dict exists $files ORIG_HEAD]} {
        error "No supported in-progress Git merge (MERGE_HEAD and ORIG_HEAD required)"
    }
    # Accept only one full merge parent. No octopus, pseudo revisions, or
    # arbitrary ref parsing. Native merge writes a single LF-terminated OID.
    foreach name {MERGE_HEAD ORIG_HEAD} {
        set data [dict get $files $name]
        if {![regexp {^([0-9a-f]{40}|[0-9a-f]{64})\n?$} $data -> id]} {
            error "Unsupported or malformed $name (only a two-parent merge is supported)"
        }
    }
    return $files
}
proc ::ide::vcs::git_merge_context {ctx} {
    set files [git_merge_meta $ctx]
    set head [git_head $ctx]
    lassign $head branch old
    if {[dict get $branch kind] ne "branch" || $old eq {}} {error "Merge completion requires a local branch with an existing HEAD"}
    set parent [string trim [dict get $files MERGE_HEAD]]
    if {$old ne [string trim [dict get $files ORIG_HEAD]] || $old eq $parent ||
        [string length $old]!=[string length $parent]} {
        error "HEAD does not match the original merge; inspect the repository (a merge commit may already exist)"
    }
    git_commit_id $ctx $old
    git_commit_id $ctx $parent
    if {$files ne [git_merge_meta $ctx] || $head ne [git_head $ctx]} {error "Merge state changed; refresh"}
    return [dict create head $head parents [list $old $parent] files $files]
}
proc ::ide::vcs::git_merge_preview {ctx} {
    set merge [git_merge_context $ctx]
    git_index_safety $ctx
    if {[git $ctx ls-files -u -z] ne {}} {error "Resolve every remaining conflict before finishing the merge"}
    set index [git $ctx ls-files --stage -z]
    set staged {}
    foreach r [git_status $ctx] {
        if {[dict get $r state] eq "conflict"} {error "Resolve every remaining conflict before finishing the merge"}
        if {[string index [dict get $r flags] 0] ni {{ } ? !}} {lappend staged $r}
    }
    set tree [git_id [string trim [git $ctx write-tree]]]
    set old [lindex [dict get $merge parents] 0]
    # Compare immutable objects, not a later mutable index. An unchanged tree
    # is also a valid merge: the second parent is the reviewed change.
    set patch [git $ctx diff {*}[git_diff_flags] $old $tree --]
    if {$index ne [git $ctx ls-files --stage -z] || $merge ne [git_merge_context $ctx]} {
        error "Index or merge state changed; reopen review"
    }
    set message "Merge [string range [lindex [dict get $merge parents] 1] 0 11]"
    if {[dict exists $merge files MERGE_MSG] && ![catch {::ide::document::decode [dict get $merge files MERGE_MSG]} doc]} {
        set first [string trim [lindex [split [dict get $doc text] \n] 0]]
        if {$first ne {} && [string length [encoding convertto utf-8 $first]]<=8192 && ![string match "#*" $first]} {set message $first}
    }
    return [dict create root [dict get $ctx root] kind git tree $tree staged $staged patch $patch merge $merge index $index message $message]
}
proc ::ide::vcs::git_merge_commit {ctx preview message confirmed} {
    if {$confirmed ne "1"} {error "Finishing a merge requires explicit confirmation"}
    if {[string trim $message] eq {} || [string length [encoding convertto utf-8 $message]]>8192 || [string first \x00 $message]>=0} {error "Invalid merge commit message"}
    if {$preview ne [git_merge_preview $ctx]} {error "The reviewed index or merge state changed; review again"}
    set merge [dict get $preview merge]
    lassign [dict get $merge parents] old parent
    set branch [dict get [lindex [dict get $merge head] 0] value]
    set tree [dict get $preview tree]
    # Hold the conventional Git index lock across final validation, ref CAS,
    # and native cleanup. Never replace or delete somebody else's lock.
    # This prevents normal concurrent index writers, not hostile processes
    # that ignore Git locks. The exact tree and both parents are immutable.
    set lock [file join [dict get $ctx root] .git index.lock]
    if {[catch {open $lock {WRONLY CREAT EXCL}} channel]} {
        error "Git index is locked or cannot be locked; retry only after checking other Git processes"
    }
    set advanced {}
    try {
        file lstat $lock owned
        if {[dict get $preview index] ne [git $ctx ls-files --stage -z] || $merge ne [git_merge_context $ctx]} {
            error "Index or merge state changed before acquiring the lock; review again"
        }
        set new [git_id [string trim [run $ctx [concat [git_prefix $ctx] [list commit-tree $tree -p $old -p $parent --no-gpg-sign -F -]] $message]]]
        if {[string length $new]!=[string length $tree]} {error "Invalid merge commit identity; branch was not advanced"}
        if {$merge ne [git_merge_context $ctx] || [dict get $preview index] ne [git $ctx ls-files --stage -z]} {
            error "Merge changed during commit creation; branch was not advanced"
        }
        # The reviewed source branch must still have its original value.
        git $ctx update-ref -m {IDE: finish local merge} refs/heads/$branch $new $old
        set advanced $new
        if {[git_head $ctx] ne [list [lindex [dict get $merge head] 0] $new] ||
            [git_merge_meta $ctx] ne [dict get $merge files] ||
            [dict get $preview index] ne [git $ctx ls-files --stage -z]} {
            error "Repository changed after the branch update; merge metadata was not cleared"
        }
        # Git's own metadata-only quit operation, not a new merge, abort,
        # reset, or checkout. MERGE_AUTOSTASH and sequencer states are refused.
        git $ctx merge --quit
        if {![catch {file lstat [file join [dict get $ctx root] .git MERGE_HEAD] st}]} {
            error "Native merge cleanup did not remove MERGE_HEAD"
        }
    } on error {error options} {
        if {$advanced ne {}} {
            error "Merge commit $advanced was recorded, but cleanup could not be verified: $error. Inspect HEAD and merge metadata outside IDE; do not retry as a new commit."
        }
        return -options $options $error
    } finally {
        catch {close $channel}
        if {[info exists owned(dev)] && ![catch {file lstat $lock now}] &&
            $now(type) eq "file" && $now(dev)==$owned(dev) && $now(ino)==$owned(ino) && $now(size)==0} {
            file delete -- $lock
        }
    }
    return "Completed local merge commit: $advanced"
}

# Conflict snapshots contain exact stage identities, small binary previews,
# the working file bytes (or an explicit absent state), and the merge state.
proc ::ide::vcs::git_conflict_stages {ctx name} {
    set rows [git $ctx ls-files -u -z -- ./$name]
    set stages {}
    foreach entry [split $rows \x00] {
        if {$entry eq {}} continue
        if {![regexp {^(100644|100755) ([0-9a-f]+) ([123])\t(.+)$} $entry -> mode id stage p] ||
            $p ne $name || [dict exists $stages $stage]} {
            error "Only regular-file conflict entries are supported"
        }
        git_id $id
        dict set stages $stage [list $mode $id]
    }
    if {[lsort [dict keys $stages]] ni {{1 2 3} {2 3} {1 2} {1 3}}} {
        error "Unsupported conflict shape; select a simple content, add/add, or modify/delete conflict"
    }
    return $stages
}
proc ::ide::vcs::git_blob_preview {ctx id} {
    git_id $id
    if {[string trim [git $ctx cat-file -t $id]] ne "blob"} {error "Conflict stage is not a blob"}
    set size [string trim [git $ctx cat-file -s $id]]
    if {![string is entier -strict $size] || $size<0} {error "Invalid blob size"}
    if {$size>524288} {
        return [dict create format large display "Blob $id ($size bytes); preview omitted (size limit)." size $size]
    }
    set body [run $ctx [concat [git_prefix $ctx] [list cat-file blob $id]] {} {0} 0 1]
    if {[string length $body]!=$size} {error "Blob preview length does not match Git's object size"}
    if {![catch {::ide::document::decode $body} doc]} {
        return [dict create format text display [dict get $doc text] size $size]
    }
    return [dict create format binary size $size display "Binary or non-UTF-8 blob $id ($size bytes). First up to 64 bytes (hex):\n[binary encode hex [string range $body 0 63]]"]
}
proc ::ide::vcs::git_conflict_work {ctx name} {
    set full [path [dict get $ctx root] $name]
    if {[catch {file lstat $full st} msg options]} {
        if {[lindex [dict get $options -errorcode] 1] ne "ENOENT"} {return -options $options $msg}
        return [dict create present 0 bytes {} mode {}]
    }
    if {$st(type) ne "file"} {error "Conflict destination is not a regular file"}
    return [dict create present 1 bytes [git_bounded_file $full 8388608] mode $st(mode)]
}
proc ::ide::vcs::git_conflict {ctx name} {
    path [dict get $ctx root] $name
    set merge [git_merge_context $ctx]
    set stages [git_conflict_stages $ctx $name]
    set work [git_conflict_work $ctx $name]
    set result [dict create root [dict get $ctx root] path $name stages $stages merge $merge work $work]
    set editable [expr {[dict exists $stages 2] && [dict exists $stages 3] && [dict get $work present]}]
    set modes {}
    foreach {stage label} {1 base 2 ours 3 theirs} {
        if {![dict exists $stages $stage]} {
            dict set result $label "(absent — no file in this version)"
            continue
        }
        lassign [dict get $stages $stage] mode id
        lappend modes $mode
        set blob [git_blob_preview $ctx $id]
        if {[dict get $blob format] ne "text"} {set editable 0}
        dict set result $label [dict get $blob display]
        dict set result sides $label [dict merge $blob [dict create mode $mode id $id]]
    }
    if {[llength [lsort -unique $modes]]!=1} {set editable 0}
    set bytes [dict get $work bytes]
    if {![dict get $work present]} {
        set editable 0
        set text "(working file absent)"
    } elseif {[string length $bytes]>524288 || [catch {::ide::document::decode $bytes} doc]} {
        set editable 0
        set text "Working file ([string length $bytes] bytes); first up to 64 bytes (hex):\n[binary encode hex [string range $bytes 0 63]]"
    } else {
        set text [dict get $doc text]
        dict set result eol [dict get $doc eol]
        dict set result bom [dict get $doc bom]
    }
    dict set result text $text
    dict set result editable $editable
    if {$merge ne [git_merge_context $ctx] || $stages ne [git_conflict_stages $ctx $name] ||
        $work ne [git_conflict_work $ctx $name]} {error "Conflict changed while opening; refresh"}
    return $result
}
proc ::ide::vcs::git_conflict_recheck {ctx snapshot} {
    set name [dict get $snapshot path]
    set current [git_conflict $ctx $name]
    if {$snapshot ne $current} {error "Conflict, merge, or working file changed; reopen the merge tool"}
    return $current
}
proc ::ide::vcs::git_resolve {ctx snapshot result confirmed} {
    if {$confirmed ne "1"} {error "Conflict resolution requires explicit confirmation"}
    if {[string length [encoding convertto utf-8 $result]]>524288 || [regexp -line {^(<<<<<<<|=======|>>>>>>>|\|\|\|\|\|\|\|)} $result]} {error "Remove conflict markers and keep the result within the preview limit"}
    set current [git_conflict_recheck $ctx $snapshot]
    if {![dict get $current editable]} {error "This conflict requires a complete side choice, not text editing"}
    set name [dict get $current path]
    set full [path [dict get $ctx root] $name 1]
    ::ide::document::save $full $result [dict get $current eol] [dict get $current bom] [dict get $current work bytes] 1
    if {[dict get $current merge] ne [git_merge_context $ctx] || [dict get $current stages] ne [git_conflict_stages $ctx $name]} {
        error "Saved resolution, but merge or index changed before staging; inspect the file"
    }
    if {[catch {git $ctx add -- ./$name} message]} {error "Saved resolution, but staging failed: $message"}
    return "Resolution saved and staged: $name. Review Finish merge when all conflicts are resolved."
}
proc ::ide::vcs::git_resolve_side {ctx snapshot side confirmed} {
    if {$confirmed ne "1"} {error "Selecting a conflict version requires explicit confirmation"}
    if {$side ni {ours theirs}} {error "Select ours or theirs"}
    set current [git_conflict_recheck $ctx $snapshot]
    set name [dict get $current path]
    set stage [expr {$side eq "ours" ? 2 : 3}]
    set stages [dict get $current stages]
    if {![dict exists $stages $stage]} {
        # Deletion is an explicit choice of an absent side. No directory,
        # untracked path, other file or recursive checkout is permitted.
        git $ctx rm -f -- ./$name
        return "Selected absent $side version; deletion staged: $name"
    }
    lassign [dict get $stages $stage] mode id
    # Git itself materializes its selected index stage (including binary
    # bytes, mode and normal working-tree encoding). No scripting or hooks.
    git $ctx restore --$side --worktree -- ./$name
    if {[dict get $current merge] ne [git_merge_context $ctx] || $stages ne [git_conflict_stages $ctx $name]} {
        error "Saved chosen version, but index or merge changed before staging; inspect the file"
    }
    # Stage precisely the chosen object and mode, even when working-tree
    # text conversion is configured. No re-encoding or Git add ambiguity.
    if {[catch {git $ctx update-index --cacheinfo $mode $id $name} message]} {
        error "Saved chosen version, but staging failed: $message"
    }
    return "Selected exact $side blob and mode; staged: $name"
}
