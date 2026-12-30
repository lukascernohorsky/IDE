# SPDX-License-Identifier: Apache-2.0
# Structured local Git tools; all commands go through the checked argv adapter.
proc ::ide::vcs::git_id {id} {
    if {![regexp {^([0-9a-f]{40}|[0-9a-f]{64})$} $id]} {error "Select a full Git object identifier"}
    return $id
}
proc ::ide::vcs::git_commit_id {ctx id} {
    git_id $id
    if {[string trim [git $ctx cat-file -t $id]] ne "commit"} {error "Object is not a commit"}
    return $id
}
proc ::ide::vcs::git_diff_flags {} {
    return {--no-ext-diff --no-textconv --no-color --ignore-submodules=all}
}
# Presentation options are deliberately separate from commit review. Never
# accept arbitrary Git flags or hide a whitespace change in a commit preview.
proc ::ide::vcs::git_view_flags {context whitespace} {
    switch -- $context {
        compact {set flags {--unified=3}}
        full {set flags {--unified=524288}}
        default {error "Unknown diff context"}
    }
    switch -- $whitespace {
        exact {}
        eol {lappend flags --ignore-space-at-eol}
        amount {lappend flags --ignore-space-change}
        all {lappend flags --ignore-all-space}
        default {error "Unknown whitespace comparison"}
    }
    return $flags
}
proc ::ide::vcs::git_index_paths {ctx selected mode} {
    if {![llength $selected] || [llength $selected]>48} {error "Select 1–48 changed files"}
    set names {}
    set matched {}
    foreach r [git_status $ctx] {
        set name [dict get $r path]
        if {$name ni $selected} continue
        set flags [dict get $r flags]
        if {[dict get $r state] in {ignored conflict}} {error "Ignored or conflicting file: $name"}
        if {$mode eq "unstage" && [string index $flags 0] in {{ } ? !}} {error "Not staged: $name"}
        lappend matched $name
        if {$mode eq "stage" && [string index $flags 1] eq " "} continue
        set paths [list $name]
        if {$mode eq "unstage" || [string index $flags 0] ni {R C}} {lappend paths [dict get $r original]}
        foreach p $paths {
            if {$p eq {}} continue
            if {[file isdirectory [path [dict get $ctx root] $p]]} {error "Directory staging is unsupported"}
            lappend names ./$p
        }
    }
    foreach name $selected {if {$name ni $matched} {error "Selection changed; refresh status"}}
    return [lsort -unique $names]
}
proc ::ide::vcs::git_stage {ctx selected confirmed} {
    if {$confirmed ne "1"} {error "Staging requires explicit confirmation"}
    git_write_check $ctx
    set names [git_index_paths $ctx $selected stage]
    if {[llength $names]} {git $ctx add -A -- {*}$names}
    return "Selected changes staged."
}
proc ::ide::vcs::git_unstage {ctx selected confirmed} {
    if {$confirmed ne "1"} {error "Unstaging requires explicit confirmation"}
    git_write_check $ctx
    set names [git_index_paths $ctx $selected unstage]
    if {[lindex [git_head $ctx] 1] eq {}} {
        # The unborn branch has no source tree. Remove index entries only.
        git $ctx update-index --force-remove -- {*}$names
    } else {
        git $ctx restore --staged --source=HEAD -- {*}$names
    }
    return "Selected changes unstaged; saved files unchanged."
}
proc ::ide::vcs::git_diff_mode {ctx mode {name {}} {context compact} {whitespace exact}} {
    set root [dict get $ctx root]
    set names {}
    if {$name ne {}} {
        path $root $name
        lappend names ./$name
    }
    set untracked {}
    foreach r [git_status $ctx] {
        set p [dict get $r path]
        if {$name ne {} && $p ne $name} continue
        if {[dict get $r original] ne {} && $name ne {}} {
            path $root [dict get $r original]
            lappend names ./[dict get $r original]
        }
        if {[dict get $r state] eq "new"} {lappend untracked $p}
    }
    set flags [concat [git_diff_flags] [git_view_flags $context $whitespace]]
    set head [lindex [git_head $ctx] 1]
    switch -- $mode {
        index {return [git $ctx diff --cached {*}$flags -- {*}$names]}
        worktree {set patch [git $ctx diff {*}$flags -- {*}$names]}
        head {
            if {$head eq {}} {
                set patch "Index:\n[git $ctx diff --cached {*}$flags -- {*}$names]\nWorking tree:\n[git $ctx diff {*}$flags -- {*}$names]"
            } else {set patch [git $ctx diff {*}$flags HEAD -- {*}$names]}
        }
        default {error "Unknown diff mode"}
    }
    if {[llength $untracked]>48} {error "Select individual files (too many untracked files for one preview)"}
    foreach p $untracked {
        if {[file size [path $root $p 1]]>524288} {error "Untracked file too large for preview: $p"}
        append patch [run $ctx [concat [git_prefix $ctx] [list diff --no-index] $flags [list -- /dev/null ./$p]] {} {0 1}]
        if {[string length [encoding convertto utf-8 $patch]]>524288} {error "Diff preview exceeds output limit"}
    }
    if {[string length [encoding convertto utf-8 $patch]]>524288} {error "Diff preview exceeds output limit"}
    return $patch
}
proc ::ide::vcs::git_diff_view {ctx spec context whitespace} {
    # One native patch per request. In full mode Git includes all text
    # context within the existing byte limit; it is not reconstructed from
    # compact hunks. The captured source is independent of later selection.
    git_view_flags $context $whitespace
    switch -- [lindex $spec 0] {
        mode {
            if {[llength $spec]!=3} {error "Invalid diff source"}
            lassign $spec kind mode name
            set patch [git_diff_mode $ctx $mode $name $context $whitespace]
        }
        compare {
            if {[llength $spec]!=4} {error "Invalid revision comparison"}
            lassign $spec kind first second name
            set patch [git_compare $ctx $first $second $name $context $whitespace]
        }
        changeset {
            if {[llength $spec]!=4} {error "Invalid changeset comparison"}
            lassign $spec kind id name original
            # First-parent/root semantics are shared with the changeset view.
            set patch [dict get [git_changeset $ctx $id $name $original $context $whitespace] patch]
        }
        default {error "Unknown diff source"}
    }
    return [dict create spec $spec context $context whitespace $whitespace patch $patch]
}
proc ::ide::vcs::git_refs {ctx} {
    set out {}
    set data [git $ctx for-each-ref --format=%(refname)%00%(objectname)%00%(HEAD)%00%(*objectname) refs/heads refs/tags]
    foreach line [split $data \n] {
        if {$line eq {}} continue
        lassign [split $line \x00] name id current peeled
        git_id $id
        if {$peeled ne {}} {git_id $peeled; set id $peeled}
        lappend out [dict create name $name id $id current [expr {$current eq "*"}]]
    }
    return $out
}
proc ::ide::vcs::git_revisions {ctx {name {}}} {
    set refs [git_refs $ctx]
    set args [list log --all --topo-order --no-show-signature --max-count=100 --encoding=UTF-8 -z --format=%H%x00%P%x00%an%x00%aI%x00%s]
    if {$name ne {}} {path [dict get $ctx root] $name; lappend args --follow -- ./$name}
    set data [git $ctx {*}$args]
    set fields [split $data \x00]
    set rows {}
    if {$data ne {}} {
        if {[lindex $fields end] ne {} || ([llength $fields]-1)%5} {error "Invalid revision framing"}
        foreach {id parents author date subject} [lrange $fields 0 end-1] {
            git_id $id
            foreach p $parents {git_id $p}
            lappend rows [dict create id $id parents $parents author $author date $date subject $subject]
        }
    }
    set graphArgs {log --all --graph --topo-order --no-show-signature --no-color --max-count=100 --format=%h%d\ %s}
    if {$name ne {}} {lappend graphArgs -- ./$name}
    return [dict create rows $rows refs $refs graph [git $ctx {*}$graphArgs]]
}
proc ::ide::vcs::git_changed_paths {data} {
    if {$data eq {}} {return {}}
    set items [split $data \x00]
    if {[lindex $items end] ne {}} {error "Incomplete changeset paths"}
    set rows {}
    for {set i 0} {$i<[llength $items]-1} {incr i} {
        set flag [lindex $items $i]
        if {![regexp {^[ACDMRTUXB][0-9]*$} $flag]} {error "Invalid changeset status"}
        set name [lindex $items [incr i]]
        set old {}
        if {[string index $flag 0] in {C R}} {set old $name; set name [lindex $items [incr i]]}
        if {$name eq {}} {error "Incomplete changeset path"}
        lappend rows [dict create flags $flag path $name original $old]
    }
    return $rows
}
proc ::ide::vcs::git_changeset {ctx id {name {}} {original {}} {context compact} {whitespace exact}} {
    git_commit_id $ctx $id
    set info [git $ctx show --no-patch --no-show-signature --format=fuller --encoding=UTF-8 $id]
    set parents [string trim [git $ctx show --no-patch --no-show-signature --format=%P $id]]
    set parent [lindex $parents 0]
    set flags [git_diff_flags]
    set cmd [expr {$parent eq {} ? [list diff-tree --root --no-commit-id -r -M $id] : [list diff -M $parent $id]}]
    set rows [git_changed_paths [git $ctx {*}$cmd {*}$flags --name-status -z --]]
    set paths {}
    foreach p [list $name $original] {
        if {$p eq {}} continue
        path [dict get $ctx root] $p
        lappend paths ./$p
    }
    set patch [git $ctx {*}$cmd {*}$flags {*}[git_view_flags $context $whitespace] -p -- {*}$paths]
    return [dict create id $id parent $parent info $info rows $rows patch $patch path $name original $original]
}
proc ::ide::vcs::git_blame {ctx name} {
    path [dict get $ctx root] $name
    if {[lindex [git_head $ctx] 1] eq {}} {error "No committed revision to annotate"}
    set data [git $ctx blame --no-progress --line-porcelain HEAD -- ./$name]
    if {[string first \x00 $data]>=0} {error "Binary blame is unsupported"}
    set rows {}
    set id {}; set author {}; set summary {}; set number {}
    foreach line [split $data \n] {
        if {[regexp {^([0-9a-f]{40}|[0-9a-f]{64}) [0-9]+ ([0-9]+)( [0-9]+)?$} $line -> id number]} {
            set author {}; set summary {}
        } elseif {[string match {author *} $line]} {set author [string range $line 7 end]
        } elseif {[string match {summary *} $line]} {set summary [string range $line 8 end]
        } elseif {[string index $line 0] eq "\t" && $id ne {}} {
            set body [string range $line 1 end]
            if {[string index $body end] eq "\r"} {set body [string range $body 0 end-1]}
            lappend rows [dict create id $id number $number author $author subject $summary text $body]
            set id {}
        }
    }
    return $rows
}
proc ::ide::vcs::git_branches {ctx} {
    return [dict create head [git_head $ctx] refs [git_refs $ctx] dirty [llength [lsearch -all -inline -not -exact [lmap r [git_status $ctx] {dict get $r state}] ignored]]]
}
proc ::ide::vcs::git_branch_name {ctx name} {
    if {![regexp {^[A-Za-z0-9][A-Za-z0-9._/-]*$} $name] || [string length $name]>200} {error "Enter a local branch name (letters, digits, dot, underscore, hyphen or slash)"}
    git $ctx check-ref-format refs/heads/$name
}
proc ::ide::vcs::git_branch_create {ctx name confirmed} {
    if {$confirmed ne "1"} {error "Branch creation requires explicit confirmation"}
    git_write_check $ctx
    git_branch_name $ctx $name
    if {[lindex [git_head $ctx] 1] eq {}} {error "Create the first commit before creating a branch"}
    git $ctx branch --no-track -- $name
    return "Created local branch $name."
}
proc ::ide::vcs::git_branch_switch {ctx name confirmed} {
    if {$confirmed ne "1"} {error "Branch switch requires explicit confirmation"}
    git_write_check $ctx
    git_branch_name $ctx $name
    set target {}
    foreach ref [git_refs $ctx] {
        if {[dict get $ref name] eq "refs/heads/$name"} {set target [dict get $ref id]; break}
    }
    if {$target eq {}} {error "Local branch not found"}
    foreach row [git_status $ctx] {
        if {[dict get $row state] ne "ignored"} {error "Branch switching requires a clean index and working tree"}
    }
    foreach entry [split [git $ctx ls-tree -r -z $target] \x00] {
        if {[regexp {^(160000|120000) } $entry]} {error "Branch contains unsupported submodule or symlink"}
    }
    git $ctx switch --no-guess --no-recurse-submodules --no-overwrite-ignore -- $name
    return "Switched to $name."
}
