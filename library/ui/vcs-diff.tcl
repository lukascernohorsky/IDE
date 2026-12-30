# SPDX-License-Identifier: Apache-2.0
# Original visual comparison inspired by the BitKeeper difftool workflow.
namespace eval ::ide::git_diff_ui {
    variable sections {}
    variable file 0
    variable hunk -1
    variable syncing 0
    variable description {}
}
proc ::ide::git_diff_ui::open {patch {parent .vcs}} {
    variable sections [::ide::vcs::diff_sections $patch]
    variable file 0
    variable hunk -1
    variable description {}
    set w .vcs.diff
    catch {destroy $w}
    toplevel $w
    wm title $w {Git Difftool}
    wm geometry $w 1050x650
    wm transient $w $parent
    if {$parent eq ".vcs.commit"} {
        wm protocol $w WM_DELETE_WINDOW [list ::ide::git_diff_ui::close $parent]
        grab set $w
    }
    ttk::frame $w.bar -padding 5
    foreach {id label cmd} {
        prevFile {Previous file} {::ide::git_diff_ui::move_file -1}
        nextFile {Next file} {::ide::git_diff_ui::move_file 1}
        prev {Previous difference} {::ide::git_diff_ui::move_hunk -1}
        next {Next difference} {::ide::git_diff_ui::move_hunk 1}
    } {
        ttk::button $w.bar.$id -text $label -command $cmd
        pack $w.bar.$id -side left -padx 2
    }
    ttk::combobox $w.bar.files -state readonly -values [lmap s $sections {dict get $s title}]
    pack $w.bar.files -side left -fill x -expand 1 -padx 5
    bind $w.bar.files <<ComboboxSelected>> {::ide::git_diff_ui::select_file [.vcs.diff.bar.files current]}
    pack $w.bar -fill x
    ttk::label $w.info -textvariable ::ide::git_diff_ui::description -padding 5
    pack $w.info -side bottom -fill x
    ttk::notebook $w.tabs
    ttk::frame $w.tabs.side
    ttk::panedwindow $w.tabs.side.panes -orient horizontal
    foreach {side label} {left {Before / old} right {After / new}} {
        set p $w.tabs.side.panes.$side
        ttk::frame $p
        ttk::label $p.label -text $label -padding 4
        pack $p.label -fill x
        ::ide::git_ui::textpane $p.body 0
        set t $p.body.text
        $t configure -yscrollcommand [list ::ide::git_diff_ui::scroll $side]
        $t tag configure removed -background #f9dddd -foreground #6b2020
        $t tag configure added -background #dff3df -foreground #16481e
        $t tag configure blank -background #eaeaea
        $t tag configure hunk -background #e3edfa -foreground #244a76
        $t tag configure meta -foreground #656565
        $w.tabs.side.panes add $p -weight 1
    }
    pack $w.tabs.side.panes -fill both -expand 1
    ::ide::git_ui::textpane $w.tabs.raw 0
    ::ide::git_ui::put $w.tabs.raw.text $patch
    ::ide::git_ui::diff_tags $w.tabs.raw.text $patch
    $w.tabs add $w.tabs.side -text {Side by side}
    $w.tabs add $w.tabs.raw -text {Original patch}
    pack $w.tabs -fill both -expand 1
    bind $w <Escape> [list ::ide::git_diff_ui::close $parent]
    select_file 0
}
proc ::ide::git_diff_ui::close {parent} {
    destroy .vcs.diff
    if {$parent eq ".vcs.commit" && [winfo exists $parent]} {grab set $parent}
}
proc ::ide::git_diff_ui::scroll {side first last} {
    variable syncing
    set base .vcs.diff.tabs.side.panes
    if {![winfo exists $base.$side.body.sy]} return
    $base.$side.body.sy set $first $last
    if {$syncing} return
    set other [expr {$side eq "left" ? "right" : "left"}]
    if {![winfo exists $base.$other.body.text]} return
    set syncing 1
    try {$base.$other.body.text yview moveto $first} finally {set syncing 0}
}
proc ::ide::git_diff_ui::select_file {n} {
    variable sections
    variable file
    variable hunk
    variable description
    set w .vcs.diff
    if {![llength $sections]} {
        set description {No differences.}
        foreach id {prev next prevFile nextFile} {$w.bar.$id state disabled}
        return
    }
    if {$n<0 || $n>=[llength $sections]} return
    set file $n; set hunk -1
    $w.bar.files current $n
    set section [lindex $sections $n]
    foreach side {left right} {
        set t $w.tabs.side.panes.$side.body.text
        $t configure -state normal
        $t delete 1.0 end
    }
    foreach row [dict get $section rows] {
        lassign $row kind ln left rn right
        foreach {side number body change} [list left $ln $left removed right $rn $right added] {
            set t $w.tabs.side.panes.$side.body.text
            set tag $kind
            if {$kind eq "change"} {set tag [expr {$number eq {} ? "blank" : $change}]}
            $t insert end "[format %7s $number]  $body\n" $tag
        }
    }
    foreach side {left right} {
        set t $w.tabs.side.panes.$side.body.text
        $t configure -state disabled
        $t yview moveto 0
    }
    describe
}
proc ::ide::git_diff_ui::describe {} {
    variable sections
    variable file
    variable hunk
    variable description
    set w .vcs.diff
    set count [llength [dict get [lindex $sections $file] hunks]]
    set description "File [expr {$file+1}] / [llength $sections]   |   Difference [expr {$hunk+1}] / $count   |   Context omitted between hunks"
    foreach {id enabled} [list prevFile [expr {$file>0}] nextFile [expr {$file+1<[llength $sections]}] prev [expr {$hunk>0}] next [expr {$hunk+1<$count}]] {
        $w.bar.$id state [expr {$enabled ? "!disabled" : "disabled"}]
    }
}
proc ::ide::git_diff_ui::move_file {delta} {
    variable file
    select_file [expr {$file+$delta}]
}
proc ::ide::git_diff_ui::move_hunk {delta} {
    variable sections
    variable file
    variable hunk
    if {![llength $sections]} return
    set hunks [dict get [lindex $sections $file] hunks]
    set n [expr {$hunk+$delta}]
    if {$n<0 || $n>=[llength $hunks]} return
    set hunk $n
    set line [lindex $hunks $n]
    .vcs.diff.tabs select .vcs.diff.tabs.side
    foreach side {left right} {
        .vcs.diff.tabs.side.panes.$side.body.text yview $line.0
    }
    describe
}

# A compact topological graph based on actual full commit/parent IDs.
# Lanes are allocated only for visible or boundary parents, never inferred
# from branch names. The tree remains the accessible keyboard selection.
namespace eval ::ide::git_ui {variable graphNodes {}}
proc ::ide::git_ui::draw_graph {rows} {
    variable graphNodes {}
    set c .vcs.gittool.panes.list.graph
    if {![winfo exists $c]} return
    $c delete all
    set lanes {}; set positions {}; set edges {}; set n 0; set width 145
    foreach row $rows {
        set id [dict get $row id]
        set lane [lsearch -exact $lanes $id]
        if {$lane<0} {
            set lane [lsearch -exact $lanes {}]
            if {$lane<0} {set lane [llength $lanes]; lappend lanes $id} else {lset lanes $lane $id}
        }
        set x [expr {20+24*$lane}]
        set y [expr {20+26*$n}]
        set width [expr {max($width,$x+24)}]
        dict set positions $id [list $x $y]
        lset lanes $lane {}
        foreach parent [dict get $row parents] {
            lappend edges [list $id $parent]
            if {$parent in $lanes} continue
            set k [lsearch -exact $lanes {}]
            if {$k<0} {lappend lanes $parent} else {lset lanes $k $parent}
        }
        incr n
    }
    foreach edge $edges {
        lassign $edge child parent
        lassign [dict get $positions $child] x y
        if {[dict exists $positions $parent]} {
            lassign [dict get $positions $parent] px py
            $c create line $x $y $x [expr {$y+10}] $px [expr {$y+16}] $px $py \
                -fill #657b95 -width 2 -tags edge
        } else {
            $c create line $x $y $x [expr {$y+20}] -fill #657b95 -dash {3 3} -tags boundary
        }
    }
    set n 0
    foreach row $rows {
        set id [dict get $row id]
        lassign [dict get $positions $id] x y
        set item r[incr n]
        set node [$c create oval [expr {$x-6}] [expr {$y-6}] [expr {$x+6}] [expr {$y+6}] \
            -fill #dce5f0 -outline #344c70 -width 2 -tags [list node $item]]
        dict set graphNodes $item $node
        $c bind $item <Button-1> [list ::ide::git_ui::graph_select $item]
    }
    $c configure -scrollregion [list 0 0 $width [expr {max(50,26*$n+20)}]]
}
proc ::ide::git_ui::graph_select {item} {
    set t .vcs.gittool.panes.list.tree
    $t selection set $item
    $t focus $item
    $t see $item
    revision_selection
}
proc ::ide::git_ui::revision_selection {} {
    variable graphNodes
    set w .vcs.gittool
    set c $w.panes.list.graph
    if {![winfo exists $c]} return
    set item [lindex [$w.panes.list.tree selection] 0]
    dict for {key node} $graphNodes {$c itemconfigure $node -fill [expr {$key eq $item ? "#e89536" : "#dce5f0"}]}
    set row [selection]
    if {$row eq {}} return
    set detail "Revision: [dict get $row id]\nParents: [join [dict get $row parents] {, }]\nAuthor: [dict get $row author]\nDate: [dict get $row date]\n\n[dict get $row subject]"
    foreach ref [dict get $::ide::git_ui::data refs] {
        if {[dict get $ref id] eq [dict get $row id]} {append detail "\nRef: " [dict get $ref name]}
    }
    put $w.panes.detail.body.text $detail
    # Keep the selected graph node visible even when the tree is scrolled.
    if {[dict exists $graphNodes $item]} {
        lassign [$c bbox [dict get $graphNodes $item]] x1 y1 x2 y2
        lassign [$c cget -scrollregion] a b right bottom
        if {$y1<[$c canvasy 0] || $y2>[$c canvasy [winfo height $c]]} {
            $c yview moveto [expr {double(max(0,$y1-15))/max(1,$bottom)}]
        }
        if {$x1<[$c canvasx 0] || $x2>[$c canvasx [winfo width $c]]} {
            $c xview moveto [expr {double(max(0,$x1-15))/max(1,$right)}]
        }
    }
}
proc ::ide::git_ui::conflict_jump {direction} {
    set t .vcs.gittool.result.text
    if {![winfo exists $t]} return
    set start [$t index insert]
    if {$direction>0} {
        set hit [$t search -regexp -- {^<<<<<<<(?: |$)} "$start +1 line linestart" end]
        if {$hit eq {}} {set hit [$t search -regexp -- {^<<<<<<<(?: |$)} 1.0 end]}
    } else {
        set hit [$t search -backwards -regexp -- {^<<<<<<<(?: |$)} "$start linestart" 1.0]
        if {$hit eq {}} {set hit [$t search -backwards -regexp -- {^<<<<<<<(?: |$)} end 1.0]}
    }
    if {$hit ne {}} {$t mark set insert $hit; $t see $hit; focus $t}
}
proc ::ide::git_ui::merge_scroll {side args} {
    set base .vcs.gittool.panes
    $base.$side.body.text yview {*}$args
    set index [$base.$side.body.text index @0,0]
    foreach other {base ours theirs} {
        if {$other ne $side} {$base.$other.body.text yview $index}
    }
}
proc ::ide::git_ui::merge_wheel {side delta} {
    if {$delta} {merge_scroll $side scroll [expr {$delta>0 ? -3 : 3}] units}
    return -code break
}
