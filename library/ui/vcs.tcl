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
}
proc ::ide::vcs_ui::open {} {
    variable folder
    variable root
    variable kind
    variable busy
    variable rows
    variable status
    if {[winfo exists .vcs]} {raise .vcs; return}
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
    set busy 0
    set rows {}
    set status "Local repository: $root"
    toplevel .vcs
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
        history {Repository history} {::ide::vcs_ui::start history {}}
        filehistory {File history} {::ide::vcs_ui::file_action history}
        diff Diff {::ide::vcs_ui::file_action diff}
        editor {Open editor} ::ide::vcs_ui::edit
        checkout {BK edit} ::ide::vcs_ui::checkout
        prepare {Prepare / review commit} ::ide::vcs_ui::prepare
    } {
        ttk::button .vcs.controls.$id -text $label -command $cmd
        pack .vcs.controls.$id -side left -padx 2
    }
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
    bind .vcs.pane.files.list <Double-1> {::ide::vcs_ui::file_action diff}
    ttk::frame .vcs.pane.detail
    text .vcs.pane.detail.text -wrap none -state disabled -font TkFixedFont -width 55 \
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
    start status {}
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
    if {$kind ne "bk"} {.vcs.controls.checkout configure -state disabled}
}
proc ::ide::vcs_ui::show {text} {
    set w .vcs.pane.detail.text
    $w configure -state normal
    $w delete 1.0 end
    $w insert 1.0 $text
    $w configure -state disabled
}
proc ::ide::vcs_ui::switch_adapter {} {
    variable rows
    variable preview
    set rows {}
    set preview {}
    set t .vcs.pane.files.list
    $t delete [$t children {}]
    show {}
    start status {}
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
    if {![winfo exists .vcs] || $generation != $serial} return
    set_controls 0
    if {$folder ne $::ide::files::root} {set status "Project changed. Reopen Version Control."; return}
    if {$failed} {
        set status "Operation failed. Refresh to verify repository state."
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
        }
        prepare {
            set preview $result
            show [dict get $result patch]
            set status [expr {$kind eq "git" ? "Prepared index; review all staged files before committing." : "Prepared pending deltas; review the selected revisions before committing."}]
            commit_dialog
        }
        commit {
            set preview {}
            show $result
            set status "Commit completed. Refresh to review the repository."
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
    set names [selected]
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
    set names [file_selection]
    if {[llength $names]!=1} {set status "Select one file."; return}
    start $operation $names
}
proc ::ide::vcs_ui::compare {} {
    variable first
    variable second
    variable status
    set names [file_selection]
    if {[llength $names]>1} {set status "Select at most one file."; return}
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
proc ::ide::vcs_ui::prepare {} {
    variable kind
    variable busy
    variable folder
    if {$busy || $folder ne $::ide::files::root} return
    set names [selected]
    if {$kind eq "bk"} {
        if {![llength $names]} {set ::ide::vcs_ui::status "Select one or more BitKeeper files."; return}
        if {[tk_messageBox -type yesno -icon question -title "Prepare BitKeeper deltas" -message "Check in selected saved files as pending BitKeeper deltas? Existing pending deltas are retained. The changeset will require a separate confirmation; no Git staging is involved."] ne "yes"} return
    } elseif {[llength $names] && [tk_messageBox -type yesno -icon question -title "Prepare Git index" \
        -message "Stage the selected saved files? This changes the Git index, not editor buffers. Already staged files will also be included in the review. No commit is created yet."] ne "yes"} return
    start prepare [list $names 1]
}
proc ::ide::vcs_ui::commit_dialog {} {
    variable preview
    toplevel .vcs.commit
    wm title .vcs.commit "Review local commit"
    wm transient .vcs.commit .vcs
    ttk::label .vcs.commit.label -text [expr {[dict get $preview kind] eq "git" ? "All staged files (including previous staging):" : "Selected pending BitKeeper revisions:"}] -padding 8
    pack .vcs.commit.label -fill x
    text .vcs.commit.files -height 7 -wrap word
    foreach r [dict get $preview staged] {.vcs.commit.files insert end "[dict get $r flags] [dict get $r path]\n"}
    .vcs.commit.files configure -state disabled
    pack .vcs.commit.files -fill both -expand 1 -padx 8
    ttk::label .vcs.commit.patchlabel -text "Reviewed revision diff:" -padding 8
    pack .vcs.commit.patchlabel -fill x
    text .vcs.commit.patch -height 14 -wrap none -font TkFixedFont -yscrollcommand {.vcs.commit.sy set}
    ttk::scrollbar .vcs.commit.sy -orient vertical -command {.vcs.commit.patch yview}
    .vcs.commit.patch insert end [dict get $preview patch]
    .vcs.commit.patch configure -state disabled
    pack .vcs.commit.sy -side right -fill y
    pack .vcs.commit.patch -fill both -expand 1 -padx 8
    ttk::label .vcs.commit.msglabel -text "Commit message" -padding 8
    pack .vcs.commit.msglabel -fill x
    text .vcs.commit.message -height 5 -wrap word
    pack .vcs.commit.message -fill x -padx 8
    ttk::frame .vcs.commit.buttons -padding 8
    ttk::button .vcs.commit.buttons.cancel -text Cancel -command {destroy .vcs.commit}
    ttk::button .vcs.commit.buttons.ok -text Commit -command ::ide::vcs_ui::confirm_commit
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
    if {[tk_messageBox -parent .vcs.commit -type yesno -icon question -title "Create local commit" \
        -message "Create the reviewed local commit? No hooks, signing or remote operations will run."] ne "yes"} return
    destroy .vcs.commit
    start commit [list $preview $message 1]
}
