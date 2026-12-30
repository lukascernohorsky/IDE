# SPDX-License-Identifier: Apache-2.0
# Git adapter: conventional local repositories only, no hooks, external diff,
# filters, config includes, submodule recursion or remote/lazy fetch.
proc ::ide::vcs::git_prefix {ctx} {
    set root [dict get $ctx root]
    if {[dict exists $ctx configSnapshot] && [git_config_bytes $root] ne [dict get $ctx configSnapshot]} {
        error "Git configuration changed during the operation; refresh before retrying"
    }
    return [list --no-pager --git-dir=[file join $root .git] --work-tree=$root \
        -c core.hooksPath=/dev/null -c core.fsmonitor=false -c core.attributesFile=/dev/null \
        -c core.quotePath=false -c submodule.recurse=false -c commit.gpgSign=false \
        -c protocol.allow=never -c gc.auto=0 -c maintenance.auto=false]
}
proc ::ide::vcs::git {ctx args} {
    run $ctx [concat [git_prefix $ctx] $args]
}
proc ::ide::vcs::git_config_bytes {root} {
    set path [file join $root .git config]
    if {[catch {file lstat $path st}] || $st(type) ne "file" || $st(size)>131072} {
        error "Git configuration missing or not a bounded regular file"
    }
    set f [open $path rb]
    try {set data [read $f 131073]} finally {close $f}
    if {[string length $data]>131072} {error "Git configuration is too large"}
    return $data
}
proc ::ide::vcs::git_check {ctx} {
    set root [dict get $ctx root]
    set meta [file join $root .git]
    foreach name {commondir config.worktree objects/info/alternates objects/info/http-alternates} {
        if {![catch {file lstat [file join $meta $name] st}]} {error "Unsupported Git repository metadata: $name"}
    }
    foreach name {objects refs logs objects/info} {
        if {![catch {file lstat [file join $meta $name] st}] && $st(type) ne "directory"} {error "Unsupported Git metadata directory: $name"}
    }
    foreach name {index packed-refs} {
        if {![catch {file lstat [file join $meta $name] st}] && $st(type) ne "file"} {error "Unsupported Git metadata file: $name"}
    }
    set snapshot [git_config_bytes $root]
    if {[catch {::ide::git_head_data $root} head] || [dict get [::ide::project::parse_git_head $head] kind] ni {branch detached}} {
        error "Unsupported Git HEAD"
    }
    # Parse with Git itself, but explicitly disable includes and discovery.
    # Only basic repository settings and inert remote/branch metadata allowed.
    set data [run $ctx [list --no-pager config --file [file join $meta config] --no-includes --null --list]]
    set format 0
    set objectFormat sha1
    foreach entry [split $data \x00] {
        if {$entry eq {}} continue
        set i [string first \n $entry]
        if {$i<1} {error "Unsupported Git config entry"}
        set key [string tolower [string range $entry 0 $i-1]]
        set value [string range $entry $i+1 end]
        if {$key eq "core.repositoryformatversion" && $value in {0 1}} {set format $value; continue}
        if {$key eq "extensions.objectformat" && $value in {sha1 sha256}} {set objectFormat $value; continue}
        if {$key eq "core.bare" && $value eq "false"} continue
        if {$key in {core.filemode core.logallrefupdates core.ignorecase core.precomposeunicode core.symlinks core.autocrlf core.safecrlf core.eol user.name user.email}} continue
        if {[regexp {^remote\..+\.(url|pushurl|fetch|push)$|^branch\..+\.(remote|merge|rebase)$} $key]} continue
        error "Git local configuration contains an unsupported setting: $key"
    }
    if {$format eq "0" && $objectFormat ne "sha1"} {error "Invalid Git object format configuration"}
    if {[git_config_bytes $root] ne $snapshot} {error "Git configuration changed during validation"}
    return $snapshot
}
proc ::ide::vcs::git_inspect {ctx} {
    set version [run $ctx {--version}]
    set branch [git $ctx for-each-ref --format=%(refname:short) refs/heads]
    set head [::ide::project::parse_git_head [::ide::git_head_data [dict get $ctx root]]]
    return "[string trim $version]\n[::ide::project::git_head_text $head]\nLocal branches:\n$branch"
}
proc ::ide::vcs::git_parse_status {data} {
    if {$data eq {}} {return {}}
    if {[string index $data end] ne "\x00"} {error "Incomplete Git status output"}
    set items [lrange [split $data \x00] 0 end-1]
    set out {}
    for {set i 0} {$i<[llength $items]} {incr i} {
        set item [lindex $items $i]
        if {![regexp {^([ MTADRCU?!]{2}) (.+)$} $item -> flags name]} {error "Invalid Git status record"}
        set original {}
        if {[string match {*[RC]*} $flags]} {
            set original [lindex $items [incr i]]
            if {$original eq {}} {error "Incomplete Git rename record"}
        }
        if {$flags eq "??"} {set state new
        } elseif {$flags eq "!!"} {set state ignored
        } elseif {$flags in {DD AU UD UA DU AA UU} || [string first U $flags]>=0} {set state conflict
        } elseif {$original ne {}} {set state renamed
        } elseif {[string first D $flags]>=0} {set state deleted
        } elseif {[string first A $flags]>=0} {set state added
        } else {set state modified}
        lappend out [row $state $name $original $flags]
    }
    return $out
}
proc ::ide::vcs::git_status {ctx} {
    git_parse_status [git $ctx status --porcelain=v1 -z --untracked-files=all --ignored=matching --ignore-submodules=all]
}
proc ::ide::vcs::git_head {ctx} {
    set branch [::ide::project::parse_git_head [::ide::git_head_data [dict get $ctx root]]]
    # for-each-ref handles unborn branches without interpreting a failing command.
    set hash {}
    if {[dict get $branch kind] eq "detached"} {set hash [dict get $branch value]} else {
        set ref refs/heads/[dict get $branch value]
        set refs [git $ctx for-each-ref --format=%(refname)%00%(objectname) refs/heads]
        foreach line [split $refs \n] {
            lassign [split $line \x00] name value
            if {$name eq $ref} {set hash $value; break}
        }
    }
    return [list $branch $hash]
}
proc ::ide::vcs::git_history {ctx {name {}}} {
    if {[lindex [git_head $ctx] 1] eq {}} {return "No commits yet."}
    set args [list log --no-show-signature --max-count=100 --encoding=UTF-8 --format=%H%x09%an%x09%aI%x09%s%n%b]
    if {$name ne {}} {path [dict get $ctx root] $name; lappend args --follow -- ./$name}
    git $ctx {*}$args
}
proc ::ide::vcs::git_diff {ctx name} {
    set root [dict get $ctx root]
    path $root $name
    set flags {--no-ext-diff --no-textconv --no-color --ignore-submodules=all}
    set names [list ./$name]
    foreach r [git_status $ctx] {
        if {[dict get $r path] ne $name} continue
        if {[dict get $r state] eq "new"} {
            path $root $name 1
            return [run $ctx [concat [git_prefix $ctx] [list diff --no-index --no-ext-diff --no-textconv --no-color -- /dev/null ./$name]] {} {0 1}]
        }
        if {[dict get $r original] ne {}} {
            set original [dict get $r original]
            path $root $original
            lappend names ./$original
        }
        break
    }
    set head [lindex [git_head $ctx] 1]
    if {$head ne {}} {return [git $ctx diff {*}$flags HEAD -- {*}$names]}
    return "Index:\n[git $ctx diff --cached {*}$flags -- {*}$names]\nWorking tree:\n[git $ctx diff {*}$flags -- {*}$names]"
}
proc ::ide::vcs::git_compare {ctx first second {name {}} {context compact} {whitespace exact}} {
    foreach rev [list $first $second] {
        if {![regexp {^[0-9a-fA-F]{40}$|^[0-9a-fA-F]{64}$} $rev]} {error "Enter full Git object identifiers from history"}
    }
    set args [list diff {*}[git_diff_flags] {*}[git_view_flags $context $whitespace] $first $second --]
    if {$name ne {}} {path [dict get $ctx root] $name; lappend args ./$name}
    git $ctx {*}$args
}
proc ::ide::vcs::git_preview {ctx} {
    git_write_check $ctx
    set rows [git_status $ctx]
    foreach r $rows {if {[dict get $r state] eq "conflict"} {error "Resolve conflicts in the merge tool first"}}
    set staged {}
    foreach r $rows {
        if {[string index [dict get $r flags] 0] ni {{ } ? !}} {lappend staged $r}
    }
    if {![llength $staged]} {error "Nothing staged for commit"}
    set tree [string trim [git $ctx write-tree]]
    set patch [git $ctx diff --cached --no-ext-diff --no-textconv --no-color --ignore-submodules=all]
    return [dict create root [dict get $ctx root] kind git tree $tree head [git_head $ctx] staged $staged patch $patch]
}
proc ::ide::vcs::git_write_check {ctx} {
    set meta [file join [dict get $ctx root] .git]
    foreach name {MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply sequencer BISECT_START} {
        if {![catch {file lstat [file join $meta $name] st}]} {
            if {$name eq "MERGE_HEAD"} {error "A merge is in progress; use Resolve conflict and Finish merge instead"}
            error "Repository has an in-progress Git operation ($name); finish it outside IDE"
        }
    }
    git_index_safety $ctx
}
proc ::ide::vcs::git_index_safety {ctx} {
    # Do not silently include staged gitlinks hidden by --ignore-submodules.
    set index [git $ctx ls-files --stage -z]
    foreach entry [split $index \x00] {
        if {[string match {160000 *} $entry]} {error "Git submodule commits are unsupported"}
    }
    set changes [git $ctx diff --cached --raw --no-ext-diff --ignore-submodules=none -z]
    foreach entry [split $changes \x00] {
        if {[regexp {^:[0-9]{6} [0-9]{6} } $entry] && [regexp {^:160000 |^:[0-9]{6} 160000 } $entry]} {
            error "Staged submodule changes are unsupported"
        }
    }
}
proc ::ide::vcs::git_prepare {ctx selected stageConfirmed} {
    if {$stageConfirmed ne "1"} {error "Preparing the Git index requires explicit confirmation"}
    if {[llength $selected]>48} {error "Select at most 48 files at once"}
    git_write_check $ctx
    set root [dict get $ctx root]
    set rows [git_status $ctx]
    set names {}
    set matched {}
    foreach r $rows {
        if {[dict get $r state] eq "conflict"} {error "Resolve conflicts in the merge tool first"}
        set name [dict get $r path]
        if {$name ni $selected} continue
        if {[dict get $r state] eq "ignored"} {error "Ignored files cannot be staged"}
        lappend matched $name
        # Already-staged-only files (in particular deleted files) must not be
        # passed to add again: their path may no longer exist in the index.
        if {[string index [dict get $r flags] 1] eq " " && [string index [dict get $r flags] 0] ne " "} continue
        set paths [list $name]
        # A staged rename has already removed its old path from the index.
        # Only a working-tree rename needs the original path added again.
        if {[string index [dict get $r flags] 0] ni {R C}} {lappend paths [dict get $r original]}
        foreach p $paths {
            if {$p eq {}} continue
            set full [path $root $p]
            if {[file isdirectory $full]} {error "Directory or submodule staging is unsupported"}
            lappend names $p
        }
    }
    foreach name $selected {if {$name ni $matched} {error "Selection is stale; refresh status"}}
    if {[llength $names]} {git $ctx add -A -- {*}[lmap name $names {format ./%s $name}]}
    # Includes previously staged files. Always show the whole index, never just
    # the file selection. No reset or automatic rollback of user staging.
    git_preview $ctx
}
proc ::ide::vcs::git_commit {ctx preview message confirmed} {
    if {$confirmed ne "1"} {error "Commit requires explicit confirmation"}
    if {[string trim $message] eq {} || [string length [encoding convertto utf-8 $message]]>8192 || [string first \x00 $message]>=0} {error "Invalid commit message"}
    if {$preview ne [git_preview $ctx]} {error "The index or HEAD changed; prepare and review again"}
    # Create the exact reviewed tree, not whatever happens to be in the index
    # when a later commit process starts. The ref update is a compare-and-swap
    # from the reviewed parent to its direct child (never a history rewrite).
    lassign [dict get $preview head] branch old
    if {[dict get $branch kind] ne "branch"} {error "Detached HEAD commits are not supported; choose a branch outside IDE"}
    set tree [dict get $preview tree]
    set args [list commit-tree $tree --no-gpg-sign -F -]
    if {$old ne {}} {lappend args -p $old}
    set new [string trim [run $ctx [concat [git_prefix $ctx] $args] $message]]
    if {![regexp {^[0-9a-f]{40}$|^[0-9a-f]{64}$} $new] || [string length $new]!=[string length $tree]} {
        error "Git did not return a valid commit identity; branch was not advanced"
    }
    if {[git_head $ctx] ne [dict get $preview head]} {error "HEAD changed; branch was not advanced"}
    git_write_check $ctx
    if {$old eq {}} {set old [string repeat 0 [string length $new]]}
    git $ctx update-ref -m {IDE: create local commit} refs/heads/[dict get $branch value] $new $old
    return "Created local Git commit: $new"
}
