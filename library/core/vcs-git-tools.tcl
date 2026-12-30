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
proc ::ide::vcs::git_diff_mode {ctx mode {name {}}} {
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
    set flags [git_diff_flags]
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
        append patch [run $ctx [concat [git_prefix $ctx] [list diff --no-index --no-ext-diff --no-textconv --no-color -- /dev/null ./$p]] {} {0 1}]
        if {[string bytelength $patch]>524288} {error "Diff preview exceeds output limit"}
    }
    return $patch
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
proc ::ide::vcs::git_changeset {ctx id {name {}} {original {}}} {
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
    set patch [git $ctx {*}$cmd {*}$flags -p -- {*}$paths]
    return [dict create id $id parent $parent info $info rows $rows patch $patch]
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
            lappend rows [dict create id $id number $number author $author subject $summary text [string range $line 1 end]]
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
proc ::ide::vcs::git_conflict {ctx name} {
    set full [path [dict get $ctx root] $name 1]
    set rows [git $ctx ls-files -u -z -- ./$name]
    set stages {}
    foreach entry [split $rows \x00] {
        if {$entry eq {}} continue
        if {![regexp {^(100644|100755) ([0-9a-f]+) ([123])\t(.+)$} $entry -> mode id stage p] || $p ne $name} {
            error "Unsupported conflict entry"
        }
        git_id $id
        dict set stages $stage [list $mode $id]
    }
    if {[lsort [dict keys $stages]] ne {1 2 3}} {error "Only three-stage regular text conflicts can be resolved here"}
    if {[lindex [dict get $stages 1] 0] ne [lindex [dict get $stages 2] 0] || [lindex [dict get $stages 2] 0] ne [lindex [dict get $stages 3] 0]} {error "Conflicting file modes require external resolution"}
    if {[file type $full] ne "file" || [file size $full]>524288} {error "Conflict file is not a bounded regular file"}
    set doc [::ide::document::read $full]
    if {[string bytelength [dict get $doc original]]>524288} {error "Conflict file too large"}
    set result [dict create root [dict get $ctx root] path $name stages $stages head [git_head $ctx] original [dict get $doc original] text [dict get $doc text] eol [dict get $doc eol] bom [dict get $doc bom]]
    foreach {stage label} {1 base 2 ours 3 theirs} {
        set body [git $ctx cat-file blob [lindex [dict get $stages $stage] 1]]
        if {[string first \x00 $body]>=0} {error "Binary conflict resolution is unsupported"}
        dict set result $label $body
    }
    return $result
}
proc ::ide::vcs::git_resolve {ctx snapshot result confirmed} {
    if {$confirmed ne "1"} {error "Conflict resolution requires explicit confirmation"}
    if {[string bytelength $result]>524288 || [regexp -line {^(<<<<<<<|=======|>>>>>>>|\|\|\|\|\|\|\|)} $result]} {error "Remove conflict markers and keep the result within the preview limit"}
    set name [dict get $snapshot path]
    set current [git_conflict $ctx $name]
    if {$snapshot ne $current} {error "Conflict or working file changed; reopen the merge tool"}
    set full [path [dict get $ctx root] $name 1]
    ::ide::document::save $full $result [dict get $current eol] [dict get $current bom] [dict get $current original] 1
    # Explicit resolution stages only this path; never starts/continues a merge.
    if {[catch {git $ctx add -- ./$name} message]} {error "Saved resolution, but staging failed: $message"}
    return "Resolution saved and staged: $name. Finish any in-progress Git operation separately."
}
