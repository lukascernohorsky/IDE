# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::files {
    variable paths {}
    variable kinds {}
    variable root {}
    variable root_epoch 0
    variable creation {}
    variable filter_draft {}
    variable filter_term {}
}
proc ::ide::files::root_changed {args} {
    variable root_epoch
    incr root_epoch
    if {[info exists ::ide::vcs_ui::indicator_rows]} {set ::ide::vcs_ui::indicator_rows {}}
    if {[llength [info commands winfo]] && [winfo exists .vcsindicator]} {.vcsindicator configure -text {}; pack forget .vcsindicator}
    variable filter_draft {}
    variable filter_term {}
    if {[llength [info commands winfo]] && [winfo exists .files.filter.status]} {.files.filter.status configure -text {}}
}
trace add variable ::ide::files::root write ::ide::files::root_changed

proc ::ide::files::start {} {
    ttk::frame .files
    ttk::button .files.choose -text "Open Folder" -command ::ide::files::choose
    ttk::treeview .files.tree -show tree -selectmode browse \
        -yscrollcommand {.files.scroll set}
    ttk::scrollbar .files.scroll -orient vertical -command {.files.tree yview}
    ttk::frame .files.actions
    ttk::button .files.actions.file -text "New File" -command {::ide::files::creation_open file}
    ttk::button .files.actions.folder -text "New Folder" -command {::ide::files::creation_open directory}
    pack .files.actions.file .files.actions.folder -side left -fill x -expand 1
    grid .files.choose -columnspan 2 -sticky ew
    grid .files.actions -columnspan 2 -sticky ew
    ttk::frame .files.filter
    ttk::entry .files.filter.term -width 10 -textvariable ::ide::files::filter_draft
    ttk::button .files.filter.apply -text Filter -command ::ide::files::apply_filter
    ttk::button .files.filter.clear -text Clear -command ::ide::files::clear_filter
    ttk::label .files.filter.status -text {} -wraplength 200
    grid .files.filter.term .files.filter.apply .files.filter.clear -sticky ew
    grid .files.filter.status -row 1 -column 0 -columnspan 3 -sticky w
    grid columnconfigure .files.filter 0 -weight 1
    grid .files.filter -columnspan 2 -sticky ew
    bind .files.filter.term <Return> {::ide::files::apply_filter; break}
    bind .files.filter.term <Escape> {::ide::files::clear_filter; break}
    grid .files.tree .files.scroll -sticky nsew
    grid rowconfigure .files 3 -weight 1
    grid columnconfigure .files 0 -weight 1
    after 1000 ::ide::files::poll
    bind .files.tree <<TreeviewOpen>> ::ide::files::expand
    bind .files.tree <Double-1> {::ide::files::activate [%W identify item %x %y]}
    if {[::ide::profile::allows workspace]} {
        bind .files.tree <Button-3> {::ide::vcs_ui::tree_context [%W identify item %x %y] %X %Y}
    }
    bind .files.tree <Return> {::ide::files::activate [%W focus]; break}
}

# Only file names are filtered. Keep folders visible and enumerate just
# their open children, never read file contents or search closed subtrees.
proc ::ide::files::file_visible {name kind} {
    variable filter_term
    return [::ide::project::tree_filter_visible $filter_term $name $kind]
}
proc ::ide::files::filter_refresh {} {
    foreach item [.files.tree children {}] {reconcile $item}
}
proc ::ide::files::apply_filter {} {
    variable filter_draft; variable filter_term
    if {![::ide::project::tree_filter_valid $filter_draft]} {
        .files.filter.status configure -text "Use one line, up to 256 characters"
        return 0
    }
    set filter_term $filter_draft
    .files.filter.status configure -text [expr {$filter_term eq {} ? {} : "File filter active"}]
    filter_refresh
    return 1
}
proc ::ide::files::clear_filter {} {
    variable filter_draft {}
    return [apply_filter]
}
proc ::ide::files::choose {} {
    set path [tk_chooseDirectory -mustexist 1]
    if {$path ne {} && [set_root $path]} {
        ::ide::project::clear
        ::ide::ui::title
    }
}

proc ::ide::files::set_root {path} {
    variable root
    if {[catch {
        set path [file normalize $path]
        if {![file isdirectory $path]} {error "Not a directory"}
    } message]} {
        tk_messageBox -icon error -message $message
        return 0
    }
    set root $path
    refresh
    return 1
}

# Editor has a plain file browser, with no repository status actions.
proc ::ide::files::tree_label {path label} {
    if {[::ide::profile::allows workspace]} {
        return [::ide::vcs_ui::tree_label $path $label]
    }
    return $label
}
proc ::ide::files::tail_label {path} {
    set label [file tail $path]
    if {[string first "./~" $label]==0} {set label [string range $label 2 end]}
    return $label
}
proc ::ide::files::refresh {} {
    variable root
    variable paths {}
    variable kinds {}
    set tree .files.tree
    foreach item [$tree children {}] {$tree delete $item}
    if {$root eq {}} {return}
    set label [tail_label $root]
    if {$label eq {}} {set label $root}
    set item [$tree insert {} end -text $label -open 1]
    dict set paths $item $root
    dict set kinds $item directory
    populate $item
}

proc ::ide::files::populate {item} {
    variable paths
    variable kinds
    set tree .files.tree
    if {![dict exists $paths $item] || [dict get $kinds $item] ne "directory"} {return}
    set path [dict get $paths $item]
    # A dummy child marks an unloaded directory; never recursively enumerate.
    set children [$tree children $item]
    if {[llength $children] && [dict exists $paths [lindex $children 0]]} {
        # Existing children of a formerly collapsed directory may reflect
        # an earlier filter. Reconcile this directory on explicit opening.
        reconcile $item 1
        return
    }
    foreach child $children {$tree delete $child}
    if {[catch {
        if {[file type $path] ne "directory"} {error "Directory no longer available"}
        set names [glob -nocomplain -tails -directory $path -- * .*]
    } message]} {
        $tree insert $item end -text "Directory unavailable"
        return
    }
    set dirs {}
    set files {}
    foreach name [lsort -dictionary -unique $names] {
        if {$name in {. ..}} {continue}
        set full [::ide::project::literal_child $path $name]
        if {[catch {file type $full} kind]} {continue}
        if {$kind eq "directory"} {
            lappend dirs [list $name $full $kind]
        } elseif {$kind eq "file" && [file_visible $name $kind]} {
            lappend files [list $name $full $kind]
        }
    }
    foreach entry [concat $dirs $files] {
        lassign $entry name full kind
        set child [$tree insert $item end -text [expr {$kind eq "file" ? [tree_label $full $name] : $name}]]
        dict set paths $child $full
        dict set kinds $child $kind
        if {$kind eq "directory"} {$tree insert $child end -text "Loading..."}
    }
}

proc ::ide::files::find_child {item path} {
    variable paths
    foreach child [.files.tree children $item] {
        if {[dict exists $paths $child] && [dict get $paths $child] eq $path} {return $child}
    }
    return {}
}
# Expand only the path leading to an open file. If an already-loaded
# parent is missing a new child, reconcile that parent before giving up.
proc ::ide::files::reveal {path {wanted file}} {
    variable root
    variable paths
    variable kinds
    set parts [::ide::project::relative_components $root $path]
    if {$parts eq {} || [catch {file type $path} kind] || $kind ne $wanted} {return {}}
    set tree .files.tree
    set item [lindex [$tree children {}] 0]
    if {$item eq {} || ![dict exists $paths $item] || [dict get $paths $item] ne $root} {return {}}
    if {$wanted eq "file" && ![file_visible [tail_label $path] file]} {clear_filter}
    foreach part $parts {
        if {[string first "./~" $part]==0} {set part [string range $part 2 end]}
        if {[dict get $kinds $item] ne "directory"} {return {}}
        set target [::ide::project::literal_child [dict get $paths $item] $part]
        populate $item
        $tree item $item -open 1
        set child [find_child $item $target]
        if {$child eq {}} {
            reconcile $item
            set child [find_child $item $target]
        }
        if {$child eq {}} {return {}}
        set item $child
    }
    if {[dict get $kinds $item] ne $wanted} {return {}}
    $tree selection set $item
    $tree focus $item
    $tree see $item
    focus $tree
    return $item
}
proc ::ide::files::expand {} {
    set item [.files.tree focus]
    if {$item ne {}} {populate $item}
}

proc ::ide::files::activate {item} {
    variable paths
    variable kinds
    if {![dict exists $paths $item]} {return}
    set path [dict get $paths $item]
    if {[dict get $kinds $item] eq "directory"} {
        populate $item
        .files.tree item $item -open 1
    } elseif {![catch {file type $path} kind] && $kind eq "file"} {
        return [::ide::ui::open_file $path]
    }
}

# Reconcile immediate children of expanded directories without rebuilding the tree.
proc ::ide::files::poll {} {
    if {![winfo exists .files.tree]} {return}
    try {
        foreach item [.files.tree children {}] {reconcile $item}
    } finally {
        if {[winfo exists .files.tree]} {after 1500 ::ide::files::poll}
    }
}
proc ::ide::files::forget {item} {
    variable paths
    variable kinds
    foreach child [.files.tree children $item] {forget $child}
    if {[dict exists $paths $item]} {dict unset paths $item}
    if {[dict exists $kinds $item]} {dict unset kinds $item}
    .files.tree delete $item
}
proc ::ide::files::reconcile {item {opening 0}} {
    variable paths
    variable kinds
    set tree .files.tree
    if {![dict exists $paths $item] || [dict get $kinds $item] ne "directory" || (!$opening && ![$tree item $item -open])} {return}
    set path [dict get $paths $item]
    if {[catch {
        if {[file type $path] ne "directory"} {error "Directory unavailable"}
        set names [glob -nocomplain -tails -directory $path -- * .*]
    }]} {return}
    set wanted {}
    set dirs {}
    set files {}
    foreach name [lsort -dictionary -unique $names] {
        if {$name in {. ..}} {continue}
        set full [::ide::project::literal_child $path $name]
        if {[catch {file type $full} kind] || $kind ni {directory file} || ![file_visible $name $kind]} {continue}
        dict set wanted $full $kind
        if {$kind eq "directory"} {lappend dirs $full} else {lappend files $full}
    }
    set existing {}
    foreach child [$tree children $item] {
        if {![dict exists $paths $child]} {forget $child; continue}
        set full [dict get $paths $child]
        if {![dict exists $wanted $full] || [dict get $wanted $full] ne [dict get $kinds $child]} {
            forget $child
        } else {dict set existing $full $child}
    }
    set index 0
    foreach full [concat $dirs $files] {
        set kind [dict get $wanted $full]
        if {[dict exists $existing $full]} {
            set child [dict get $existing $full]
            if {[$tree index $child] != $index} {$tree move $child $item $index}
        } else {
            set label [tail_label $full]
            if {$kind eq "file"} {set label [tree_label $full $label]}
            set child [$tree insert $item $index -text $label]
            dict set paths $child $full
            dict set kinds $child $kind
            if {$kind eq "directory"} {$tree insert $child end -text "Loading..."}
        }
        incr index
        if {$kind eq "directory"} {reconcile $child}
    }
}

# Capture a visible directory, not the current tree selection at Apply time.
# An open file selection uses its parent; no selection means the shown root.
proc ::ide::files::creation_parent {} {
    variable root; variable paths; variable kinds
    if {$root eq {}} {error "Open a project folder first"}
    set item [lindex [.files.tree selection] 0]
    if {$item eq {}} {return $root}
    if {![dict exists $paths $item] || ![dict exists $kinds $item]} {error "Select a loaded project directory or file"}
    set parent [dict get $paths $item]
    if {[dict get $kinds $item] eq "file"} {set parent [file dirname $parent]}
    return $parent
}
proc ::ide::files::creation_open {kind} {
    variable root; variable root_epoch; variable creation; variable filter_term
    if {$filter_term ne {}} {
        .files.filter.status configure -text "Clear filter before creating"
        return 0
    }
    if {[winfo exists .filecreate]} {raise .filecreate; return 1}
    if {$kind ni {file directory}} {error "Invalid creation kind"}
    if {[catch {::ide::project::creation_prepare $root [creation_parent]} snapshot]} {
        tk_messageBox -icon error -message $snapshot
        return 0
    }
    set creation [dict create snapshot $snapshot epoch $root_epoch kind $kind]
    ::ide::appearance::toplevel_widget .filecreate
    set title [expr {$kind eq "file" ? "File" : "Folder"}]
    if {[::ide::profile::allows workspace]} {set title "Project $title"}
    wm title .filecreate "New $title"
    wm transient .filecreate .
    ttk::label .filecreate.parent -text "Destination: [dict get $snapshot parent]" -wraplength 440
    ttk::label .filecreate.label -text "Name (one portable component)"
    ttk::entry .filecreate.name
    ttk::label .filecreate.status -text {} -wraplength 440
    ttk::button .filecreate.apply -text Create -command ::ide::files::creation_commit
    ttk::button .filecreate.cancel -text Cancel -command {destroy .filecreate}
    grid .filecreate.parent -row 0 -column 0 -columnspan 2 -sticky ew -padx 8 -pady 4
    grid .filecreate.label -row 1 -column 0 -columnspan 2 -sticky w -padx 8
    grid .filecreate.name -row 2 -column 0 -columnspan 2 -sticky ew -padx 8
    grid .filecreate.status -row 3 -column 0 -columnspan 2 -sticky ew -padx 8 -pady 4
    grid .filecreate.apply .filecreate.cancel -row 4 -sticky ew -padx 8 -pady 4
    grid columnconfigure .filecreate 0 -weight 1
    grid columnconfigure .filecreate 1 -weight 1
    bind .filecreate.name <Return> {::ide::files::creation_commit; break}
    bind .filecreate <Escape> {destroy .filecreate; break}
    ::ide::appearance::paint .filecreate
    focus .filecreate.name
    return 1
}
proc ::ide::files::creation_commit {} {
    variable root; variable root_epoch; variable creation; variable filter_term
    if {![winfo exists .filecreate]} {return 0}
    if {$filter_term ne {}} {
        .filecreate.status configure -text "Clear the project filter before creating."
        return 0
    }
    set snapshot [dict get $creation snapshot]
    if {$root ne [dict get $snapshot root] || $root_epoch != [dict get $creation epoch]} {
        .filecreate.status configure -text "Project folder changed; close and reopen this dialog."
        return 0
    }
    set name [.filecreate.name get]
    set kind [dict get $creation kind]
    if {[catch {
        set path [::ide::project::creation_path $snapshot $name]
        # An editor may still refer to an externally removed file. Refuse
        # exact and conservative case-alias conflicts, never retarget it.
        dict for {tab doc} $::ide::ui::documents {
            set existing [dict get $doc path]
            if {$existing ne {} && [string equal -nocase $existing $path]} {
                error "A document with this name is already open"
            }
        }
        ::ide::project::creation_apply $snapshot $name $kind
    } message]} {
        .filecreate.status configure -text $message
        return 0
    }
    # Do not open a newly observed path when the parent was moved or
    # the just-created entry was replaced after native creation completed.
    if {[catch {
        set now [::ide::project::creation_prepare $root [dict get $snapshot parent]]
        if {[dict get $now identity] ne [dict get $snapshot identity] ||
            [file type $path] ne $kind || ($kind eq "file" && [file size $path]!=0)} {
            error "Destination changed"
        }
    }]} {
        .filecreate.apply configure -state disabled
        .filecreate.status configure -text "Created, but destination changed afterwards. Close this dialog and inspect the project tree."
        return 1
    }
    destroy .filecreate
    # The exclusive operation created an empty file. Do not reread a
    # possibly swapped path into another document or modify any open tab.
    if {$kind eq "file"} {
        ::ide::recent_ui::forget $path
        set tab [::ide::ui::create $path]
    }
    reveal $path $kind
    if {$kind eq "file"} {focus $tab.text}
    return 1
}
