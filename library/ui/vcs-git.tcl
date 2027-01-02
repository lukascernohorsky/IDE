# SPDX-License-Identifier: Apache-2.0
# Original Tk views built on the shared VCS panel and async adapter.
namespace eval ::ide::git_ui {
    variable mode head
    variable view {}
    variable data {}
    variable branch {}
    variable message {}
}
proc ::ide::git_ui::bar {} {
    ttk::frame .vcs.gitbar -padding 6
    foreach {id label cmd} {
        stage Stage {::ide::git_ui::index stage}
        unstage Unstage {::ide::git_ui::index unstage}
        review {Review index} {::ide::vcs_ui::start prepare [list {} 1]}
        finish {Finish merge} {::ide::vcs_ui::start merge_preview {}}
        diff {Show diff} ::ide::git_ui::diff
        revisions Revisions {::ide::git_ui::open revisions}
        branches Branches {::ide::git_ui::open branches}
        blame Blame {::ide::git_ui::open blame}
        merge {Resolve conflict} {::ide::git_ui::open conflict}
    } {
        ttk::button .vcs.gitbar.$id -text $label -command $cmd
        pack .vcs.gitbar.$id -side left -padx 2
        if {$id eq "review"} {
            ttk::combobox .vcs.gitbar.mode -state readonly -width 10 -values {head worktree index} -textvariable ::ide::git_ui::mode
            pack .vcs.gitbar.mode -side left -padx {12 2}
        }
    }
}
proc ::ide::git_ui::controls {running kind} {
    variable view
    if {$kind eq "git"} {
        if {![winfo ismapped .vcs.gitbar] && [lsearch -exact [pack slaves .vcs] .vcs.gitbar]<0} {
            pack .vcs.gitbar -fill x -before .vcs.pane
        }
    } else {
        pack forget .vcs.gitbar
        catch {destroy .vcs.gittool}
        catch {destroy .vcs.diff}
    }
    foreach w [winfo children .vcs.gitbar] {
        $w configure -state [expr {$running ? "disabled" : ($w eq ".vcs.gitbar.mode" ? "readonly" : "normal")}]
    }
    if {[winfo exists .vcs.gittool.buttons]} {
        foreach w [winfo children .vcs.gittool.buttons] {
            $w configure -state [expr {$running ? "disabled" : "normal"}]
        }
    }
    if {!$running && $kind eq "git" && $view eq "conflict" && [winfo exists .vcs.gittool.buttons]} {conflict_controls}
}
proc ::ide::git_ui::ready {} {
    expr {[winfo exists .vcs] && $::ide::vcs_ui::kind eq "git" && !$::ide::vcs_ui::busy &&
        ![winfo exists .vcs.commit] && $::ide::vcs_ui::folder eq $::ide::files::root}
}
proc ::ide::git_ui::index {op} {
    if {![ready]} return
    set names [::ide::vcs_ui::file_selection]
    if {![llength $names]} {set ::ide::vcs_ui::status "Select changed files."; return}
    if {[tk_messageBox -parent .vcs -type yesno -icon question -title "Git $op" -message "$op selected saved changes? This modifies only the index, not editor buffers."] ne "yes"} return
    ::ide::vcs_ui::start $op [list $names 1]
}
proc ::ide::git_ui::diff {} {
    variable mode
    if {![ready]} return
    set names [::ide::vcs_ui::selected]
    if {![llength $names] && $::ide::vcs_ui::context_file ne {}} {set names [list $::ide::vcs_ui::context_file]}
    if {[llength $names]>1} {set ::ide::vcs_ui::status "Select one file or clear selection for repository diff."; return}
    ::ide::git_diff_ui::request [list mode $mode [lindex $names 0]]
}
proc ::ide::git_ui::open {tool {id {}}} {
    if {![ready]} return
    set args {}
    if {$tool in {blame conflict file_revisions}} {
        set names [::ide::vcs_ui::file_selection]
        if {[llength $names]!=1} {set ::ide::vcs_ui::status "Select exactly one file."; return}
        set args $names
    }
    if {$tool eq "changeset"} {set args [list $id]}
    if {$tool eq "file_revisions"} {set tool revisions}
    window $tool
    ::ide::vcs_ui::start $tool $args
}
proc ::ide::git_ui::window {tool} {
    variable view $tool
    variable data {}
    variable message "Loading…"
    variable branch {}
    catch {destroy .vcs.gittool}
    set w .vcs.gittool
    ::ide::appearance::toplevel_widget $w
    wm title $w [dict get {revisions {Git revisions} changeset {Git changeset} branches {Git branches} blame {Git blame (committed HEAD)} conflict {Git conflict resolution}} $tool]
    wm geometry $w 1000x660
    wm transient $w .vcs
    ttk::frame $w.buttons -padding 6
    pack $w.buttons -side top -fill x
    ttk::label $w.status -textvariable ::ide::git_ui::message -anchor w -padding 6 -wraplength 900
    pack $w.status -side bottom -fill x
    if {$tool eq "conflict"} {
        ttk::panedwindow $w.panes -orient horizontal
        foreach {id label} {base Base ours Ours theirs Theirs} {
            ttk::frame $w.panes.$id
            ttk::label $w.panes.$id.label -text $label -padding 4
            pack $w.panes.$id.label -fill x
            textpane $w.panes.$id.body 0
            $w.panes.$id.body.sy configure -command [list ::ide::git_ui::merge_scroll $id]
            bind $w.panes.$id.body.text <MouseWheel> [list ::ide::git_ui::merge_wheel $id %D]
            bind $w.panes.$id.body.text <Button-4> [list ::ide::git_ui::merge_wheel $id 120]
            bind $w.panes.$id.body.text <Button-5> [list ::ide::git_ui::merge_wheel $id -120]
            $w.panes add $w.panes.$id -weight 1
        }
        pack $w.panes -fill both -expand 1
        ttk::label $w.resultlabel -text {Editable result (review before saving and staging)} -padding 4
        pack $w.resultlabel -fill x
        textpane $w.result 1
        foreach {id label cmd} {
            ours {Use ours} {::ide::git_ui::choose_result ours}
            theirs {Use theirs} {::ide::git_ui::choose_result theirs}
            base {Use base} {::ide::git_ui::choose_result base}
            prev {Previous conflict} {::ide::git_ui::conflict_jump -1}
            next {Next conflict} {::ide::git_ui::conflict_jump 1}
            preview {Preview result diff} ::ide::git_ui::merge_preview
            apply {Save and stage resolution} ::ide::git_ui::resolve
            exact_ours {Choose ours exactly} {::ide::git_ui::resolve_side ours}
            exact_theirs {Choose theirs exactly} {::ide::git_ui::resolve_side theirs}
        } {button $id $label $cmd}
        return
    }
    ttk::panedwindow $w.panes -orient [expr {$tool eq "changeset" ? "horizontal" : "vertical"}]
    ttk::frame $w.panes.list
    set cols [dict get {revisions {id subject author date} changeset {flags path original} branches {current name id} blame {number author id text}} $tool]
    set t $w.panes.list.tree
    ttk::treeview $t -show headings -columns $cols -selectmode browse -yscrollcommand [list $w.panes.list.sy set] -xscrollcommand [list $w.panes.list.sx set]
    foreach col $cols {
        $t heading $col -text [string totitle $col]
        $t column $col -width [expr {$col in {subject path text name} ? 300 : ($col eq "id" ? 280 : 120)}]
    }
    ttk::scrollbar $w.panes.list.sy -orient vertical -command [list $t yview]
    ttk::scrollbar $w.panes.list.sx -orient horizontal -command [list $t xview]
    grid $t -row 0 -column 0 -sticky nsew
    grid $w.panes.list.sy -row 0 -column 1 -sticky ns
    grid $w.panes.list.sx -row 1 -column 0 -sticky ew
    grid rowconfigure $w.panes.list 0 -weight 1
    grid columnconfigure $w.panes.list 0 -weight 1
    if {$tool eq "revisions"} {
        # The graph has its own fixed heading and shares the tree's vertical
        # viewport. A separate vertical canvas scroll would misalign nodes
        # with commit rows.
        ttk::frame $w.panes.list.graphBox
        ttk::label $w.panes.list.graphHeading -text Graph -anchor w -padding {5 0}
        canvas $w.panes.list.graph -width 145 -height 220 -background #fafafa -highlightthickness 0 -xscrollcommand [list $w.panes.list.gx set]
        ttk::scrollbar $w.panes.list.gx -orient horizontal -command [list $w.panes.list.graph xview]
        grid $t -column 2
        grid $w.panes.list.sy -column 3
        grid $w.panes.list.sx -column 2
        grid $w.panes.list.graphBox -row 0 -column 0 -sticky nsew
        grid $w.panes.list.graphHeading -in $w.panes.list.graphBox -row 0 -column 0 -sticky nsew
        grid $w.panes.list.graph -in $w.panes.list.graphBox -row 1 -column 0 -sticky nsew
        grid rowconfigure $w.panes.list.graphBox 1 -weight 1
        grid columnconfigure $w.panes.list.graphBox 0 -weight 1
        grid $w.panes.list.gx -row 1 -column 0 -sticky ew
        grid columnconfigure $w.panes.list 0 -weight 0
        grid columnconfigure $w.panes.list 2 -weight 1
        $t configure -yscrollcommand ::ide::git_ui::revision_tree_scroll
        bind $w.panes.list.graph <MouseWheel> {::ide::git_ui::revision_wheel %D}
        bind $w.panes.list.graph <Button-4> {::ide::git_ui::revision_wheel 120}
        bind $w.panes.list.graph <Button-5> {::ide::git_ui::revision_wheel -120}
        bind $t <<TreeviewSelect>> ::ide::git_ui::revision_selection
        bind $t <Return> {::ide::git_ui::selected_revision; break}
    }
    $w.panes add $w.panes.list -weight 2
    ttk::frame $w.panes.detail
    textpane $w.panes.detail.body 0
    $w.panes add $w.panes.detail -weight 2
    pack $w.panes -fill both -expand 1
    switch -- $tool {
        revisions - blame {
            button changeset {Open changeset} ::ide::git_ui::selected_revision
            bind $t <Double-1> ::ide::git_ui::selected_revision
            if {$tool eq "revisions"} {
                button from {Use as From} {::ide::git_ui::compare_revision first}
                button to {Use as To} {::ide::git_ui::compare_revision second}
                button compare {Compare From / To} ::ide::vcs_ui::compare_cli
            }
        }
        changeset {
            button all {All changes} {::ide::git_ui::changeset_diff 0}
            button file {Selected file diff} {::ide::git_ui::changeset_diff 1}
            button difftool Difftool ::ide::git_ui::changeset_difftool
            bind $t <Double-1> {::ide::git_ui::changeset_diff 1}
        }
        branches {
            ttk::entry $w.buttons.name -width 22 -textvariable ::ide::git_ui::branch
            pack $w.buttons.name -side left -padx 3
            button create {Create at HEAD} ::ide::git_ui::create_branch
            button switch {Switch selected branch} ::ide::git_ui::switch_branch
        }
    }
}
proc ::ide::git_ui::button {id label cmd} {
    ttk::button .vcs.gittool.buttons.$id -text $label -command $cmd
    if {$::ide::git_ui::view eq "conflict"} {
        set n [expr {[llength [winfo children .vcs.gittool.buttons]]-1}]
        grid .vcs.gittool.buttons.$id -row [expr {$n/5}] -column [expr {$n%5}] -sticky ew -padx 3 -pady 2
    } else {pack .vcs.gittool.buttons.$id -side left -padx 3}
}
proc ::ide::git_ui::textpane {w editable} {
    ttk::frame $w
    ::ide::appearance::text_widget $w.text -font TkFixedFont -wrap none -height 9 -state [expr {$editable ? "normal" : "disabled"}] -yscrollcommand [list $w.sy set] -xscrollcommand [list $w.sx set]
    ttk::scrollbar $w.sy -orient vertical -command [list $w.text yview]
    ttk::scrollbar $w.sx -orient horizontal -command [list $w.text xview]
    grid $w.text -row 0 -column 0 -sticky nsew
    grid $w.sy -row 0 -column 1 -sticky ns
    grid $w.sx -row 1 -column 0 -sticky ew
    grid rowconfigure $w 0 -weight 1
    grid columnconfigure $w 0 -weight 1
    pack $w -fill both -expand 1
}
proc ::ide::git_ui::put {w body {editable 0}} {
    $w configure -state normal
    $w delete 1.0 end
    $w insert 1.0 $body
    $w configure -state [expr {$editable ? "normal" : "disabled"}]
}
proc ::ide::git_ui::result {op output} {
    variable view
    variable data
    variable message
    if {![winfo exists .vcs.gittool] || $view ne $op} return
    set data $output
    set w .vcs.gittool
    set message {}
    if {$op eq "conflict"} {
        foreach id {base ours theirs} {put $w.panes.$id.body.text [dict get $data $id]}
        put $w.result.text [dict get $data text] [dict get $data editable]
        conflict_controls
        set message [expr {[dict get $data editable] ? "Edit the result or choose an exact side. Saving and staging requires confirmation." : "Choose the exact ours or theirs version. An absent version means deletion; confirmation is required."}]
        return
    }
    set t $w.panes.list.tree
    $t delete [$t children {}]
    switch -- $op {
        revisions {
            set rows [dict get $data rows]
            set detail "[dict get $data graph]\nLocal branches and tags:\n"
            foreach ref [dict get $data refs] {append detail "[dict get $ref name]  [dict get $ref id]\n"}
            set message "[llength $rows] revisions (up to 100). Select a revision for its changeset or comparison."
        }
        changeset {
            set rows [dict get $data rows]
            set detail "[dict get $data info]\nComparison against first parent (or empty tree):\n[dict get $data patch]"
            set message "Changeset [dict get $data id]"
        }
        branches {
            set rows {}
            foreach ref [dict get $data refs] {
                if {[string match refs/heads/* [dict get $ref name]]} {
                    dict set ref name [string range [dict get $ref name] 11 end]
                    dict set ref current [expr {[dict get $ref current] ? "*" : ""}]
                    lappend rows $ref
                }
            }
            set detail "HEAD: [::ide::project::git_head_text [lindex [dict get $data head] 0]]\nChanged entries: [dict get $data dirty]\nSwitching requires a clean working tree and closed repository editors."
            set message "Local branches only. No deletion, force switch or remote operations."
            dict set data rows $rows
        }
        blame {
            set rows $data
            set detail "Committed HEAD line attribution; select a line to open its changeset."
            set message "[llength $rows] annotated lines."
        }
    }
    set n 0
    foreach row $rows {
        $t insert {} end -id r[incr n] -values [lmap col [$t cget -columns] {dict get $row $col}]
    }
    put $w.panes.detail.body.text $detail
    if {$op eq "revisions"} {draw_graph $rows}
    if {$op eq "changeset"} {diff_tags $w.panes.detail.body.text $detail}
}
proc ::ide::git_ui::selection {} {
    variable view
    variable data
    set selected [.vcs.gittool.panes.list.tree selection]
    if {[llength $selected]!=1} {return {}}
    set rows [expr {$view eq "blame" ? $data : [dict get $data rows]}]
    return [lindex $rows [expr {[string range [lindex $selected 0] 1 end]-1}]]
}
proc ::ide::git_ui::selected_revision {} {
    if {![ready]} return
    set row [selection]
    if {$row ne {}} {open changeset [dict get $row id]}
}
proc ::ide::git_ui::compare_revision {which} {
    if {![ready]} return
    set row [selection]
    if {$row ne {}} {set ::ide::vcs_ui::$which [dict get $row id]; set ::ide::git_ui::message "Selected $which revision: [dict get $row id]"}
}
proc ::ide::git_ui::changeset_diff {file} {
    variable data
    if {![ready]} return
    set args [list [dict get $data id]]
    if {$file} {
        set row [selection]
        if {$row eq {}} return
        lappend args [dict get $row path] [dict get $row original]
    }
    ::ide::vcs_ui::start changeset $args
}
proc ::ide::git_ui::changeset_difftool {} {
    variable data
    if {![ready] || ![dict exists $data patch]} return
    ::ide::git_diff_ui::open [dict get $data patch] .vcs.gittool \
        [list changeset [dict get $data id] [dict get $data path] [dict get $data original]]
}
proc ::ide::git_ui::create_branch {} {
    variable branch
    if {![ready] || $branch eq {}} return
    if {[tk_messageBox -parent .vcs.gittool -type yesno -icon question -message "Create local branch $branch at HEAD?"] ne "yes"} return
    ::ide::vcs_ui::start branch_create [list $branch 1]
}
proc ::ide::git_ui::closed_editors {{name {}}} {
    set root $::ide::vcs_ui::root
    dict for {tab doc} $::ide::ui::documents {
        if {![dict exists $doc path]} continue
        set rel [join [::ide::project::relative_components $root [dict get $doc path]] /]
        if {$rel ne {} && ($name eq {} || $rel eq $name)} {return 0}
    }
    return 1
}
proc ::ide::git_ui::switch_branch {} {
    if {![ready]} return
    set row [selection]
    if {$row eq {}} return
    if {![closed_editors]} {set ::ide::git_ui::message "Close repository editors before switching branches."; return}
    set name [dict get $row name]
    if {[tk_messageBox -parent .vcs.gittool -type yesno -icon question -message "Switch the saved working tree to local branch $name? No changes will be discarded."] ne "yes"} return
    ::ide::vcs_ui::start branch_switch [list $name 1]
}
proc ::ide::git_ui::choose_result {side} {
    variable data
    if {![ready] || $data eq {} || ![dict get $data editable] } return
    if {![dict exists $data sides $side]} return
    put .vcs.gittool.result.text [string map {"\r\n" "\n" "\r" "\n"} [dict get $data $side]] 1
}
proc ::ide::git_ui::merge_preview {} {
    variable data
    if {![ready] || $data eq {} || ![dict get $data editable]} return
    set w .vcs.gittool.preview
    catch {destroy $w}
    ::ide::appearance::toplevel_widget $w
    wm title $w {Conflict result preview}
    wm transient $w .vcs.gittool
    ttk::label $w.label -text {Original conflicted file and proposed result (changed lines highlighted)} -padding 6
    pack $w.label -fill x
    textpane $w.original 0
    textpane $w.proposed 0
    put $w.original.text [dict get $data text]
    put $w.proposed.text [.vcs.gittool.result.text get 1.0 end-1c]
    set before [dict get $data text]
    set after [.vcs.gittool.result.text get 1.0 end-1c]
    if {![catch {::ide::compare::diff $before $after} changes]} {
        $w.original.text tag configure changed -background #f9dddd -foreground #6b2020
        $w.proposed.text tag configure changed -background #dff3df -foreground #16481e
        foreach h [dict get $changes hunks] {
            lassign $h b bn a an
            if {$bn} {$w.original.text tag add changed $b.0 "[expr {$b+$bn}].0"}
            if {$an} {$w.proposed.text tag add changed $a.0 "[expr {$a+$an}].0"}
        }
        if {[dict get $changes coarse]} {$w.label configure -text "Large changed region; inspect both full versions."}
    }
}
proc ::ide::git_ui::resolve {} {
    variable data
    if {![ready] || $data eq {} || ![dict get $data editable]} return
    if {![closed_editors [dict get $data path]]} {set ::ide::git_ui::message "Close the affected editor before resolving."; return}
    set body [.vcs.gittool.result.text get 1.0 end-1c]
    if {[tk_messageBox -parent .vcs.gittool -type yesno -icon question -message "Replace the saved conflicted file with this reviewed result AND stage it? This does not commit or continue the merge."] ne "yes"} return
    ::ide::vcs_ui::start resolve [list $data $body 1]
}
proc ::ide::git_ui::diff_tags {w body} {
    $w tag configure patchAdd -background #dff3df -foreground #16481e
    $w tag configure patchDel -background #f9dddd -foreground #6b2020
    $w tag configure patchHunk -background #e3edfa -foreground #244a76
    set n 0
    foreach line [split $body \n] {
        if {$n>=10000} break
        incr n
        if {[string match {@@*} $line]} {set tag patchHunk
        } elseif {[string match {+*} $line] && ![string match {+++*} $line]} {set tag patchAdd
        } elseif {[string match {-*} $line] && ![string match {---*} $line]} {set tag patchDel
        } else {continue}
        $w tag add $tag $n.0 "$n.0 lineend +1c"
    }
}
proc ::ide::git_ui::conflict_controls {} {
    variable data
    set w .vcs.gittool
    if {![winfo exists $w.buttons.exact_ours]} return
    set editable [expr {$data ne {} && [dict get $data editable]}]
    foreach id {ours theirs base preview apply prev next} {
        set enabled $editable
        if {$enabled && $id in {ours theirs base}} {set enabled [dict exists $data sides $id]}
        $w.buttons.$id configure -state [expr {$enabled ? "normal" : "disabled"}]
    }
    foreach side {ours theirs} {
        set present [expr {$data ne {} && [dict exists $data sides $side]}]
        $w.buttons.exact_$side configure -state [expr {$data eq {} ? "disabled" : "normal"}] \
            -text [expr {$present ? "Keep $side exactly" : "Delete ($side absent)"}]
    }
    $w.result.text configure -state [expr {$editable ? "normal" : "disabled"}]
    $w.resultlabel configure -text [expr {$editable ? "Editable result (review before saving and staging)" : "Working-file preview (read only; choose an exact side)"}]
}
proc ::ide::git_ui::resolve_side {side} {
    variable data
    if {![ready] || $data eq {} || $side ni {ours theirs}} return
    set name [dict get $data path]
    if {![closed_editors $name]} {set ::ide::git_ui::message "Close the affected editor before resolving."; return}
    if {[dict exists $data sides $side]} {
        set info [dict get $data sides $side]
        set question "Replace the saved file $name with the exact $side version (mode [dict get $info mode], blob [dict get $info id]) and stage it?"
    } else {
        set question "The $side version is absent. Delete the saved file $name (if present) and stage its deletion?"
    }
    append question " This does not start or finish a merge."
    if {[tk_messageBox -parent .vcs.gittool -type yesno -icon question -message $question] ne "yes"} return
    ::ide::vcs_ui::start resolve_side [list $data $side 1]
}
