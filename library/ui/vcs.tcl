# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::vcs_ui {
    variable root {}
    variable folder {}
    variable kind {}
    variable busy 0
    variable serial 0
    variable rows {}
    variable status {}
    variable preview {}
    variable first {}
    variable second {}
    variable caps {}
    variable context_file {}
    variable queued {}
    variable native_result {}
    variable indicator_rows {}
}
proc ::ide::vcs_ui::open {{path {}} {action {}}} {
    variable folder
    variable root
    variable kind
    variable busy
    variable rows
    variable status
    variable caps
    variable context_file
    variable queued
    variable native_result
    if {[winfo exists .vcs]} {
        raise .vcs
        if {!$busy && $folder eq $::ide::files::root && ($path ne {} || $action ne {})} {
            if {[catch {context_path $path} context_file]} {set status $context_file; set context_file {}; return}
            .vcs.pane.files.list selection set {}
            if {$action ne {}} {native_action $action}
        }
        return
    }
    set selected $::ide::files::root
    if {[catch {::ide::vcs::discover $selected} repo]} {
        tk_messageBox -icon error -title "Version Control" -message $repo
        return
    }
    set found [dict get $repo root]
    if {$found ne $selected && [tk_messageBox -icon question -type yesno -title "Repository root" \
        -message "Use the containing repository $found? Operations apply to this whole repository."] ne "yes"} return
    set folder $selected
    set root $found
    set kind [lindex [dict get $repo types] 0]
    set caps {}
    set native_result {}
    if {[catch {context_path $path} context_file]} {tk_messageBox -icon error -message $context_file; return}
    set queued $action
    set busy 0
    set rows {}
    set status "Local repository: $root"
    ::ide::appearance::toplevel_widget .vcs
    wm title .vcs "Version Control"
    wm geometry .vcs 1000x640
    wm protocol .vcs WM_DELETE_WINDOW ::ide::vcs_ui::close
    ttk::frame .vcs.top -padding 8
    ttk::label .vcs.top.root -text $root -anchor w
    ttk::combobox .vcs.top.kind -values [dict get $repo types] -state readonly -width 7 -textvariable ::ide::vcs_ui::kind
    bind .vcs.top.kind <<ComboboxSelected>> ::ide::vcs_ui::switch_adapter
    pack .vcs.top.kind -side right
    pack .vcs.top.root -side left -fill x -expand 1
    pack .vcs.top -fill x
    ttk::frame .vcs.controls -padding 6
    foreach {id label cmd} {
        refresh Refresh {::ide::vcs_ui::start status {}}
        info {Repository / branches} {::ide::vcs_ui::start inspect {}}
        history {Repository history} {::ide::vcs_ui::preferred revtool}
        filehistory {File history} {::ide::vcs_ui::preferred filehistory}
        diff Diff {::ide::vcs_ui::preferred difftool}
        editor {Open editor} ::ide::vcs_ui::edit
        checkout {BK edit} ::ide::vcs_ui::checkout
        prepare {Prepare / review commit} ::ide::vcs_ui::prepare
    } {
        ttk::button .vcs.controls.$id -text $label -command $cmd
        pack .vcs.controls.$id -side left -padx 2
    }
    ttk::menubutton .vcs.controls.native -text {BitKeeper tools} -menu .vcs.controls.native.menu
    ::ide::appearance::menu_widget .vcs.controls.native.menu -tearoff 0
    foreach {tool label} {citool {Check-in and commit} difftool Diff filehistory {File history} revtool {Repository history} csettool Changesets fmtool {Two-way merge} fm3tool {Three-way merge} helptool Help} {
        .vcs.controls.native.menu add command -label $label -command [list ::ide::vcs_ui::native_action $tool]
    }
    .vcs.controls.native.menu add separator
    foreach {label cmd} {{CLI: Prepare and review} ::ide::vcs_ui::prepare_cli {CLI: Repository history} {::ide::vcs_ui::start history {}} {CLI: File history} {::ide::vcs_ui::file_action history} {CLI: Diff} {::ide::vcs_ui::file_action diff} {CLI: Compare revisions} ::ide::vcs_ui::compare_cli {CLI: Help} {::ide::vcs_ui::start help {citool}}} {
        .vcs.controls.native.menu add command -label $label -command $cmd
    }
    pack .vcs.controls.native -side left -padx 2
    pack .vcs.controls -fill x
    ttk::panedwindow .vcs.pane -orient horizontal
    ttk::frame .vcs.pane.files
    ttk::treeview .vcs.pane.files.list -columns {state path original flags} -show headings -selectmode extended \
        -yscrollcommand {.vcs.pane.files.sy set} -xscrollcommand {.vcs.pane.files.sx set}
    foreach {id label width} {state State 95 path File 240 original {Previous name} 150 flags {VCS flags} 75} {
        .vcs.pane.files.list heading $id -text $label
        .vcs.pane.files.list column $id -width $width -stretch [expr {$id ne "state"}]
    }
    ttk::scrollbar .vcs.pane.files.sy -orient vertical -command {.vcs.pane.files.list yview}
    ttk::scrollbar .vcs.pane.files.sx -orient horizontal -command {.vcs.pane.files.list xview}
    grid .vcs.pane.files.list -row 0 -column 0 -sticky nsew
    grid .vcs.pane.files.sy -row 0 -column 1 -sticky ns
    grid .vcs.pane.files.sx -row 1 -column 0 -sticky ew
    grid rowconfigure .vcs.pane.files 0 -weight 1
    grid columnconfigure .vcs.pane.files 0 -weight 1
    bind .vcs.pane.files.list <Double-1> {::ide::vcs_ui::preferred difftool}
    ttk::frame .vcs.pane.detail
    ::ide::appearance::text_widget .vcs.pane.detail.text -wrap none -state disabled -font TkFixedFont -width 55 \
        -yscrollcommand {.vcs.pane.detail.sy set} -xscrollcommand {.vcs.pane.detail.sx set}
    ttk::scrollbar .vcs.pane.detail.sy -orient vertical -command {.vcs.pane.detail.text yview}
    ttk::scrollbar .vcs.pane.detail.sx -orient horizontal -command {.vcs.pane.detail.text xview}
    grid .vcs.pane.detail.text -row 0 -column 0 -sticky nsew
    grid .vcs.pane.detail.sy -row 0 -column 1 -sticky ns
    grid .vcs.pane.detail.sx -row 1 -column 0 -sticky ew
    grid rowconfigure .vcs.pane.detail 0 -weight 1
    grid columnconfigure .vcs.pane.detail 0 -weight 1
    .vcs.pane add .vcs.pane.files -weight 1
    .vcs.pane add .vcs.pane.detail -weight 2
    ::ide::git_ui::bar
    pack .vcs.pane -fill both -expand 1 -padx 8
    ttk::frame .vcs.revs -padding 6
    ttk::label .vcs.revs.a -text "From revision"
    ttk::entry .vcs.revs.first -textvariable ::ide::vcs_ui::first -width 22
    ttk::label .vcs.revs.b -text "To revision"
    ttk::entry .vcs.revs.second -textvariable ::ide::vcs_ui::second -width 22
    ttk::button .vcs.revs.compare -text Compare -command ::ide::vcs_ui::compare
    pack .vcs.revs.a .vcs.revs.first .vcs.revs.b .vcs.revs.second .vcs.revs.compare -side left -padx 3
    pack .vcs.revs -fill x
    ttk::label .vcs.status -textvariable ::ide::vcs_ui::status -padding 8 -anchor w
    pack .vcs.status -fill x
    set_controls 0
    probe
}
proc ::ide::vcs_ui::close {} {
    variable busy
    if {$busy} {return}
    destroy .vcs
}
proc ::ide::vcs_ui::set_controls {running} {
    variable kind
    variable busy
    set busy $running
    foreach w [winfo children .vcs.controls] {$w configure -state [expr {$running ? "disabled" : "normal"}]}
    .vcs.top.kind configure -state [expr {$running ? "disabled" : "readonly"}]
    .vcs.revs.compare configure -state [expr {$running ? "disabled" : "normal"}]
    ::ide::git_ui::controls $running $kind
    if {$kind ne "bk"} {
        .vcs.controls.checkout configure -state disabled
        .vcs.controls.native configure -state disabled
    }
}
proc ::ide::vcs_ui::show {text} {
    set w .vcs.pane.detail.text
    $w configure -state normal
    $w delete 1.0 end
    $w insert 1.0 $text
    ::ide::git_ui::diff_tags $w $text
    $w configure -state disabled
}
proc ::ide::vcs_ui::switch_adapter {} {
    variable rows
    variable preview
    variable caps
    variable context_file
    set caps {}
    set context_file {}
    set rows {}
    set preview {}
    set t .vcs.pane.files.list
    $t delete [$t children {}]
    indicators {}
    show {}
    probe
}
proc ::ide::vcs_ui::start {operation arguments} {
    variable root
    variable folder
    variable kind
    variable busy
    variable serial
    variable status
    if {$busy || [winfo exists .vcs.commit]} return
    if {$folder ne $::ide::files::root} {
        set status "Project changed. Close Version Control and reopen for the current project."
        return
    }
    set generation [incr serial]
    set_controls 1
    set status "Working: $operation …"
    ::ide::vcs::launch [dict create root $root kind $kind] $operation $arguments [list ::ide::vcs_ui::done $generation $operation]
}
proc ::ide::vcs_ui::done {generation operation id failed result} {
    variable serial
    variable folder
    variable rows
    variable status
    variable preview
    variable kind
    variable caps
    variable queued
    variable native_result
    if {![winfo exists .vcs] || $generation != $serial} return
    set_controls 0
    if {$folder ne $::ide::files::root} {
        set status "Project changed. Reopen Version Control."
        if {$operation eq "diff_view"} {::ide::git_diff_ui::completed 1 $status}
        return
    }
    if {$operation eq "diff_view"} {
        if {$failed} {
            set status "Comparison failed. Previous diff retained."
            show $result
        } else {
            set status "Comparison completed."
            show [dict get $result patch]
        }
        ::ide::git_diff_ui::completed $failed $result
        return
    }
    if {$operation eq "native_capabilities"} {
        set caps [expr {$failed ? {} : $result}]
        start status {}
        return
    }
    if {$operation eq "native"} {
        set native_result [list $failed $result]
        if {[winfo exists .files.tree]} {::ide::files::filter_refresh}
        start status {}
        return
    }
    if {$failed} {
        set queued {}
        if {$native_result ne {}} {append result "\nNative tool: " [lindex $native_result 1]; set native_result {}}
        set status "Operation failed. Refresh to verify repository state."
        if {[winfo exists .vcs.gittool]} {set ::ide::git_ui::message $result}
        if {$kind eq "git" && $operation in {stage unstage prepare commit merge_commit branch_create branch_switch resolve resolve_side}} {
            set native_result [list 1 $result]
            if {[winfo exists .files.tree]} {::ide::files::filter_refresh}
            start status {}
            return
        }
        show $result
        return
    }
    switch -- $operation {
        status {
            set rows {}
            set t .vcs.pane.files.list
            $t delete [$t children {}]
            set n 0
            foreach row $result {
                set key item[incr n]
                dict set rows $key $row
                $t insert {} end -id $key -values [list [dict get $row state] [dict get $row path] [dict get $row original] [dict get $row flags]]
            }
            set status "[llength $result] changed / ignored entries ($kind)."
            indicators $result
            if {$native_result ne {}} {
                lassign $native_result failed output
                show $output
                append status [expr {$kind eq "git" ? ($failed ? " Operation failed; status refreshed." : " Repository refreshed.") : ($failed ? " Native tool failed; use CLI fallback." : " Native tool exited; status refreshed.")}]
                set native_result {}
            }
            if {$queued ne {}} {
                set action $queued
                set queued {}
                # Branch creation/switch refresh is part of the same
                # operation. Start it before returning to the event loop
                # so the enabled controls never observe the stale tree.
                if {$kind eq "git" && $action eq "branches"} {
                    native_action $action
                } else {
                    after 0 [list ::ide::vcs_ui::native_action $action]
                }
            }
        }
        prepare - merge_preview {
            set preview $result
            show [dict get $result patch]
            set status [expr {$kind eq "git" ? "Prepared index; review all staged files before committing." : "Prepared pending deltas; review the selected revisions before committing."}]
            commit_dialog
        }
        commit - merge_commit {
            set preview {}
            show $result
            set status "Commit completed. Refresh to review the repository."
            if {$kind eq "git"} {set native_result [list 0 $result]; start status {}}
        }
        compare {
            if {$kind eq "git"} {::ide::git_diff_ui::open $result}
            show $result
            set status "Comparison completed."
            if {$kind eq "git" && [winfo exists .vcs.gittool.panes.detail.body.text]} {
                ::ide::git_ui::put .vcs.gittool.panes.detail.body.text $result
                ::ide::git_ui::diff_tags .vcs.gittool.panes.detail.body.text $result
            }
        }
        diff - diff_mode {
            show $result
            set status "Comparison completed."
            if {$kind eq "git"} {::ide::git_diff_ui::open $result}
        }
        revisions - changeset - branches - blame - conflict {
            ::ide::git_ui::result $operation $result
            set status "$operation completed."
        }
        stage - unstage - branch_create - branch_switch - resolve - resolve_side {
            set native_result [list 0 $result]
            if {[winfo exists .vcs.gittool]} {
                set ::ide::git_ui::message $result
                if {$operation in {resolve resolve_side}} {destroy .vcs.gittool}
            }
            if {[winfo exists .files.tree]} {::ide::files::filter_refresh}
            if {$operation in {branch_create branch_switch} && [winfo exists .vcs.gittool]} {set queued branches}
            start status {}
        }
        default {show $result; set status "$operation completed."}
    }
}
proc ::ide::vcs_ui::selected {} {
    variable rows
    set names {}
    foreach key [.vcs.pane.files.list selection] {
        if {[dict exists $rows $key]} {lappend names [dict get $rows $key path]}
    }
    return $names
}
proc ::ide::vcs_ui::file_selection {} {
    variable root
    variable context_file
    set names [selected]
    if {![llength $names] && $context_file ne {}} {set names [list $context_file]}
    if {![llength $names]} {
        set tab [::ide::ui::active]
        if {$tab ne {} && [dict exists $::ide::ui::documents $tab path]} {
            set p [dict get $::ide::ui::documents $tab path]
            set parts [::ide::project::relative_components $root $p]
            if {[llength $parts]} {set names [list [join $parts /]]}
        }
    }
    return $names
}
proc ::ide::vcs_ui::file_action {operation} {
    variable status
    variable kind
    set names [file_selection]
    if {[llength $names]!=1} {set status "Select one file."; return}
    if {$kind eq "git" && $operation eq "diff"} {
        ::ide::git_diff_ui::request [list mode head [lindex $names 0]]
        return
    }
    start $operation $names
}
proc ::ide::vcs_ui::compare_cli {} {
    variable first
    variable second
    variable status
    variable kind
    set names [file_selection]
    if {[llength $names]>1} {set status "Select at most one file."; return}
    if {$kind eq "git"} {
        ::ide::git_diff_ui::request [list compare $first $second [lindex $names 0]]
        return
    }
    start compare [list $first $second [lindex $names 0]]
}
proc ::ide::vcs_ui::edit {} {
    variable folder
    variable root
    variable status
    variable busy
    if {$busy || $folder ne $::ide::files::root} return
    set names [selected]
    if {[llength $names]!=1} {set status "Select one file."; return}
    if {[catch {::ide::vcs::path $root [lindex $names 0] 1} p]} {set status $p; return}
    ::ide::ui::open_file $p
    raise .
}
proc ::ide::vcs_ui::checkout {} {
    variable kind
    variable root
    variable folder
    variable busy
    variable status
    if {$kind ne "bk" || $busy || $folder ne $::ide::files::root} return
    set names [file_selection]
    if {[llength $names]!=1} {set status "Select one BitKeeper file."; return}
    set name [lindex $names 0]
    if {[catch {::ide::vcs::path $root $name 1} p]} {set status $p; return}
    set tab [::ide::ui::find_path $p]
    if {$tab ne {} && [$tab.text edit modified]} {set status "Save or close the modified editor before check-out."; return}
    if {[tk_messageBox -type yesno -icon question -title "BitKeeper edit" -message "Check out the saved file for editing using BitKeeper? The working file permissions and checkout metadata may change."] ne "yes"} return
    start checkout [list $name 1]
}
proc ::ide::vcs_ui::prepare_cli {} {
    variable kind
    variable busy
    variable folder
    if {$busy || $folder ne $::ide::files::root} return
    set names [selected]
    variable context_file
    if {![llength $names] && $context_file ne {}} {set names [list $context_file]}
    if {$kind eq "bk"} {
        if {![llength $names]} {set names [file_selection]}
        if {![llength $names]} {set ::ide::vcs_ui::status "Select one or more BitKeeper files."; return}
        if {[tk_messageBox -type yesno -icon question -title "Prepare BitKeeper deltas" -message "Check in selected saved files as pending BitKeeper deltas? Existing pending deltas are retained. The changeset will require a separate confirmation; no Git staging is involved."] ne "yes"} return
    } elseif {[llength $names] && [tk_messageBox -type yesno -icon question -title "Prepare Git index" \
        -message "Stage the selected saved files? This changes the Git index, not editor buffers. Already staged files will also be included in the review. No commit is created yet."] ne "yes"} return
    start prepare [list $names 1]
}
proc ::ide::vcs_ui::commit_dialog {} {
    variable preview
    if {[dict get $preview kind] eq "git"} {::ide::git_ui::commit_window $preview; return}
    ::ide::appearance::toplevel_widget .vcs.commit
    wm title .vcs.commit "Review local commit"
    set isMerge [dict exists $preview merge]
    if {$isMerge} {wm title .vcs.commit "Review local merge commit"}
    wm transient .vcs.commit .vcs
    ttk::label .vcs.commit.label -text [expr {[dict get $preview kind] eq "git" ? "All staged files (including previous staging):" : "Selected pending BitKeeper revisions:"}] -padding 8
    pack .vcs.commit.label -fill x
    if {$isMerge} {
        lassign [dict get $preview merge parents] first second
        ttk::label .vcs.commit.parents -text "Merge parents (in order):\n$first\n$second" -padding 8
        pack .vcs.commit.parents -fill x
    }
    ::ide::appearance::text_widget .vcs.commit.files -height 7 -wrap word
    foreach r [dict get $preview staged] {.vcs.commit.files insert end "[dict get $r flags] [dict get $r path]\n"}
    .vcs.commit.files configure -state disabled
    pack .vcs.commit.files -fill both -expand 1 -padx 8
    ttk::label .vcs.commit.patchlabel -text "Reviewed revision diff:" -padding 8
    pack .vcs.commit.patchlabel -fill x
    ::ide::appearance::text_widget .vcs.commit.patch -height 14 -wrap none -font TkFixedFont -yscrollcommand {.vcs.commit.sy set}
    ttk::scrollbar .vcs.commit.sy -orient vertical -command {.vcs.commit.patch yview}
    .vcs.commit.patch insert end [dict get $preview patch]
    if {$isMerge && [dict get $preview patch] eq {}} {.vcs.commit.patch insert end "No file differences from first parent; the second parent will still be recorded."}
    .vcs.commit.patch configure -state disabled
    pack .vcs.commit.sy -side right -fill y
    pack .vcs.commit.patch -fill both -expand 1 -padx 8
    ttk::label .vcs.commit.msglabel -text "Commit message" -padding 8
    pack .vcs.commit.msglabel -fill x
    ::ide::appearance::text_widget .vcs.commit.message -height 5 -wrap word
    if {$isMerge} {.vcs.commit.message insert 1.0 [dict get $preview message]}
    pack .vcs.commit.message -fill x -padx 8
    ttk::frame .vcs.commit.buttons -padding 8
    ttk::button .vcs.commit.buttons.cancel -text Cancel -command {destroy .vcs.commit}
    ttk::button .vcs.commit.buttons.ok -text Commit -command ::ide::vcs_ui::confirm_commit
    if {$isMerge} {.vcs.commit.buttons.ok configure -text "Finish merge"}
    if {[dict get $preview kind] eq "git"} {
        ::ide::git_ui::diff_tags .vcs.commit.patch [dict get $preview patch]
        ttk::button .vcs.commit.buttons.diff -text "Difftool" -command [list ::ide::git_diff_ui::open [dict get $preview patch] .vcs.commit]
        pack .vcs.commit.buttons.diff -side left -padx 4
    }
    pack .vcs.commit.buttons.ok .vcs.commit.buttons.cancel -side right -padx 4
    pack .vcs.commit.buttons -fill x
    update idletasks
    grab set .vcs.commit
    focus .vcs.commit.message
}
proc ::ide::vcs_ui::confirm_commit {} {
    variable preview
    variable folder
    variable status
    if {$folder ne $::ide::files::root} {destroy .vcs.commit; set status "Project changed. Reopen Version Control."; return}
    set message [.vcs.commit.message get 1.0 end-1c]
    if {[string trim $message] eq {}} {tk_messageBox -parent .vcs.commit -icon error -message "Enter a commit message."; return}
    set isMerge [dict exists $preview merge]
    set question [expr {$isMerge ? "Create the exact reviewed two-parent merge commit and clear only the in-progress merge metadata? No new merge, reset, hooks, signing or remote operations will run." : "Create the reviewed local commit? No hooks, signing or remote operations will run."}]
    if {[tk_messageBox -parent .vcs.commit -type yesno -icon question -title "Confirm local commit" -message $question] ne "yes"} return
    destroy .vcs.commit
    start [expr {$isMerge ? "merge_commit" : "commit"}] [list $preview $message 1]
}

proc ::ide::vcs_ui::probe {} {
    variable kind
    if {$kind eq "bk"} {start native_capabilities {}} else {start status {}}
}
proc ::ide::vcs_ui::context_path {p} {
    variable root
    if {$p eq {}} {return {}}
    set parts [::ide::project::relative_components $root $p]
    set rel [join $parts /]
    ::ide::vcs::path $root $rel 1
    return $rel
}
proc ::ide::vcs_ui::preferred {name} {
    variable kind
    if {$kind eq "bk"} {native_action $name; return}
    switch -- $name {
        citool {prepare_cli}
        revtool {start history {}}
        filehistory {::ide::git_ui::open file_revisions}
        difftool {file_action diff}
        compare {compare_cli}
    }
}
proc ::ide::vcs_ui::prepare {} {preferred citool}
proc ::ide::vcs_ui::compare {} {preferred compare}
proc ::ide::vcs_ui::cli_fallback {name} {
    variable status
    switch -- $name {
        citool {prepare_cli}
        revtool - csettool {start history {}}
        filehistory {file_action history}
        difftool {file_action diff}
        compare - fm3tool {compare_cli}
        fmtool {
            variable root
            set l [tk_getOpenFile -parent .vcs -initialdir $root -title {Select local input file}]
            if {$l eq {}} return
            set r [tk_getOpenFile -parent .vcs -initialdir $root -title {Select other input file}]
            if {$r eq {}} return
            if {[catch {list [context_path $l] [context_path $r]} args]} {set status $args; return}
            start file_compare $args
        }
        helptool {start help {citool}}
    }
}
proc ::ide::vcs_ui::merge_select {mode} {
    variable root
    if {$mode eq "fmtool"} {
        set l [tk_getOpenFile -parent .vcs -initialdir $root -title "Select local input file"]
        if {$l eq {}} {return {}}
        set r [tk_getOpenFile -parent .vcs -initialdir $root -title "Select other input file"]
        if {$r eq {}} {return {}}
        set o [tk_getSaveFile -parent .vcs -initialdir $root -title "Select NEW merge output file"]
        if {$o eq {}} {return {}}
        return [list [context_path $l] [context_path $r] [merge_output $o]]
    }
    variable first
    variable second
    set names [file_selection]
    if {[llength $names]!=1} {error "Select a file and enter its two numeric revisions in From and To."}
    set answer [tk_messageBox -parent .vcs -type yesnocancel -icon question -title "Three-way merge" \
        -message "Save a merge to a new file? Yes: choose output. No: read-only native preview. Cancel: do nothing."]
    if {$answer eq "cancel"} {return {}}
    set out {}
    if {$answer eq "yes"} {
        set p [tk_getSaveFile -parent .vcs -initialdir $root -title "Select NEW merge output file"]
        if {$p eq {}} {return {}}
        set out [merge_output $p]
    }
    return [list [lindex $names 0] $first $second $out]
}
proc ::ide::vcs_ui::merge_output {p} {
    variable root
    set name [join [::ide::project::relative_components $root $p] /]
    ::ide::vcs::bk_native_output [dict create root $root] $name
    return $name
}
proc ::ide::vcs_ui::native_action {name} {
    variable kind
    variable caps
    variable folder
    variable root
    variable busy
    variable status
    variable first
    variable second
    if {$busy || $folder ne $::ide::files::root} return
    if {$kind ne "bk"} {
        if {$name in {citool filehistory compare}} {preferred $name}
        if {$name eq "difftool"} {
            if {[llength [file_selection]]==1} {preferred difftool} else {::ide::git_ui::diff}
        }
        if {$name eq "revtool"} {::ide::git_ui::open revisions}
        if {$name in {revisions file_revisions branches blame conflict}} {::ide::git_ui::open $name}
        if {$name eq "csettool"} {::ide::git_ui::open revisions}
        if {$name in {fmtool fm3tool}} {::ide::git_ui::open conflict}
        return
    }
    set tool $name
    if {$name eq "filehistory"} {set tool revtool}
    if {$name eq "compare"} {set tool difftool}
    if {$tool ni $caps} {cli_fallback $name; return}
    if {[catch {
        switch -- $name {
            citool {
                set args [selected]
                if {![llength $args]} {set args [file_selection]}
            }
            filehistory - difftool - compare {
                set args [file_selection]
                if {[llength $args]!=1} {error "Select one file."}
                if {$name eq "compare"} {lappend args $first $second}
            }
            revtool - csettool - helptool {set args {}}
            fmtool - fm3tool {
                set args [merge_select $name]
                if {$args eq {}} {return}
            }
        }
        ::ide::vcs::bk_native_argv [dict create root $root] $tool {*}$args
    } msg opts]} {
        if {[dict get $opts -code]==0} return
        set status $msg
        show "$msg\nUse the explicit CLI-backed option if the file is deleted or unavailable."
        return
    }
    # The native GUI may expose explicit write operations. Never flush
    # editor buffers or launch it over unsaved work without consent.
    foreach tab [.editor tabs] {
        if {[$tab.text edit modified] && [dict exists $::ide::ui::documents $tab path] &&
            [llength [::ide::project::relative_components $root [dict get $::ide::ui::documents $tab path]]]} {
            set status "Save or close modified editors in this repository before opening a native tool."
            return
        }
    }
    if {[tk_messageBox -parent .vcs -type yesno -icon question -title "Open BitKeeper $tool" \
        -message "Open the separate native BitKeeper $tool window in $root? Review any changes and confirm them inside BitKeeper. IDE will not commit, merge or save automatically."] ne "yes"} return
    start native [list $tool 1 {*}$args]
}

# The same actions are exposed in the editor and project tree. Resolve
# the captured file against the selected local project again at invocation.
proc ::ide::vcs_ui::add_context {menu path} {
    if {$path eq {} || [catch {::ide::vcs::discover $::ide::files::root} repo]} return
    set root [dict get $repo root]
    set name [join [::ide::project::relative_components $root $path] /]
    if {[catch {::ide::vcs::path $root $name 1}]} return
    $menu add separator
    $menu add command -label {Version Control} -command [list ::ide::vcs_ui::open $path]
    ::ide::appearance::menu_widget $menu.vcs -tearoff 0
    $menu add cascade -label {VCS file actions} -menu $menu.vcs
    set actions {difftool Diff filehistory {File history} citool {Review / commit} revtool {Repository history}}
    if {"git" in [dict get $repo types] && ("bk" ni [dict get $repo types] || ([winfo exists .vcs] && $::ide::vcs_ui::kind eq "git"))} {lappend actions blame Blame file_revisions {Git file revisions} branches {Git branches} conflict {Git resolve conflict}}
    if {"bk" in [dict get $repo types]} {
        lappend actions csettool Changesets fmtool {Two-way merge} fm3tool {Three-way merge} helptool Help
    }
    foreach {action label} $actions {
        $menu.vcs add command -label $label -command [list ::ide::vcs_ui::open $path $action]
    }
}
proc ::ide::vcs_ui::editor_context {tab X Y} {
    if {![dict exists $::ide::ui::documents $tab path]} return
    if {[winfo exists .editorcontext]} {destroy .editorcontext}
    ::ide::appearance::menu_widget .editorcontext -tearoff 0
    foreach {label event} {Cut <<Cut>> Copy <<Copy>> Paste <<Paste>>} {
        .editorcontext add command -label $label -command [list event generate $tab.text $event]
    }
    add_context .editorcontext [dict get $::ide::ui::documents $tab path]
    tk_popup .editorcontext $X $Y
}
proc ::ide::vcs_ui::tree_context {item X Y} {
    if {![dict exists $::ide::files::paths $item] ||
        [dict get $::ide::files::kinds $item] ne "file"} return
    .files.tree selection set $item
    .files.tree focus $item
    if {[winfo exists .treecontext]} {destroy .treecontext}
    ::ide::appearance::menu_widget .treecontext -tearoff 0
    set p [dict get $::ide::files::paths $item]
    .treecontext add command -label Open -command [list ::ide::ui::open_file $p]
    add_context .treecontext $p
    tk_popup .treecontext $X $Y
}
proc ::ide::vcs_ui::indicators {{entries {}}} {
    variable indicator_rows
    variable folder
    variable root
    variable kind
    if {![winfo exists .files.tree]} return
    set t .files.tree
    set flags {}
    if {$folder eq $::ide::files::root} {
        foreach row $entries {dict set flags [dict get $row path] [dict get $row state]}
        set indicator_rows $flags
    }
    dict for {item p} $::ide::files::paths {
        if {![$t exists $item] || [dict get $::ide::files::kinds $item] ne "file"} continue
        set rel [join [::ide::project::relative_components $root $p] /]
        set label [::ide::files::tail_label $p]
        if {[dict exists $flags $rel]} {append label "  \[[dict get $flags $rel]\]"}
        $t item $item -text $label
    }
    if {[winfo exists .vcsindicator]} {
        set label {}
        if {$folder eq $::ide::files::root && [winfo exists .vcs]} {
            set label "[string toupper $kind]: [llength $entries] changed / ignored"
            if {$kind eq "git" && ![catch {::ide::project::parse_git_head [::ide::git_head_data $root]} head]} {
                append label " — [::ide::project::git_head_text $head]"
            }
        }
        .vcsindicator configure -text $label
        if {$label ne {}} {pack .vcsindicator -side bottom -fill x -before .workspace} else {pack forget .vcsindicator}
    }
}
proc ::ide::vcs_ui::menu_update {} {
    variable folder
    variable kind
    variable busy
    set current {}
    if {![catch {::ide::vcs::discover $::ide::files::root} repo]} {
        set current [lindex [dict get $repo types] 0]
        if {[winfo exists .vcs] && $folder eq $::ide::files::root} {set current $kind}
    }
    foreach label {{Commit tool} {Diff tool} {Revision history} Changesets {Branch manager} Blame {Merge tool}} {
        set enabled [expr {$current ne {} && !([winfo exists .vcs] && $busy)}]
        if {$label in {{Branch manager} Blame} && $current ne "git"} {set enabled 0}
        .menubar.vcs entryconfigure $label -state [expr {$enabled ? "normal" : "disabled"}]
    }
}
proc ::ide::vcs_ui::tree_label {path name} {
    variable folder
    variable root
    variable indicator_rows
    if {$folder ne $::ide::files::root || $root eq {}} {return $name}
    set rel [join [::ide::project::relative_components $root $path] /]
    if {[dict exists $indicator_rows $rel]} {return "$name  \[[dict get $indicator_rows $rel]\]"}
    return $name
}
