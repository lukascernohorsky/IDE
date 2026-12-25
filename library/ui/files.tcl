# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::files {
    variable paths {}
    variable kinds {}
    variable root {}
}

proc ::ide::files::start {} {
    ttk::frame .files
    ttk::button .files.choose -text "Open Folder" -command ::ide::files::choose
    ttk::treeview .files.tree -show tree -selectmode browse \
        -yscrollcommand {.files.scroll set}
    ttk::scrollbar .files.scroll -orient vertical -command {.files.tree yview}
    grid .files.choose -columnspan 2 -sticky ew
    grid .files.tree .files.scroll -sticky nsew
    grid rowconfigure .files 1 -weight 1
    grid columnconfigure .files 0 -weight 1
    after 1000 ::ide::files::poll
    bind .files.tree <<TreeviewOpen>> ::ide::files::expand
    bind .files.tree <Double-1> {::ide::files::activate [%W identify item %x %y]}
    bind .files.tree <Return> {::ide::files::activate [%W focus]; break}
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

proc ::ide::files::refresh {} {
    variable root
    variable paths {}
    variable kinds {}
    set tree .files.tree
    foreach item [$tree children {}] {$tree delete $item}
    if {$root eq {}} {return}
    set label [file tail $root]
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
    if {[llength $children] && [dict exists $paths [lindex $children 0]]} {return}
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
        set full [file join $path $name]
        if {[catch {file type $full} kind]} {continue}
        if {$kind eq "directory"} {
            lappend dirs [list $name $full $kind]
        } elseif {$kind eq "file"} {
            lappend files [list $name $full $kind]
        }
    }
    foreach entry [concat $dirs $files] {
        lassign $entry name full kind
        set child [$tree insert $item end -text $name]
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
proc ::ide::files::reveal {path} {
    variable root
    variable paths
    variable kinds
    set parts [::ide::project::relative_components $root $path]
    if {$parts eq {} || [catch {file type $path} kind] || $kind ne "file"} {return {}}
    set tree .files.tree
    set item [lindex [$tree children {}] 0]
    if {$item eq {} || ![dict exists $paths $item] || [dict get $paths $item] ne $root} {return {}}
    foreach part $parts {
        if {[dict get $kinds $item] ne "directory"} {return {}}
        set target [file join [dict get $paths $item] $part]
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
    if {[dict get $kinds $item] ne "file"} {return {}}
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
proc ::ide::files::reconcile {item} {
    variable paths
    variable kinds
    set tree .files.tree
    if {![dict exists $paths $item] || [dict get $kinds $item] ne "directory" || ![$tree item $item -open]} {return}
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
        set full [file join $path $name]
        if {[catch {file type $full} kind] || $kind ni {directory file}} {continue}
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
            set child [$tree insert $item $index -text [file tail $full]]
            dict set paths $child $full
            dict set kinds $child $kind
            if {$kind eq "directory"} {$tree insert $child end -text "Loading..."}
        }
        incr index
        if {$kind eq "directory"} {reconcile $child}
    }
}
