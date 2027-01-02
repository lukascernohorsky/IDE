# SPDX-License-Identifier: Apache-2.0
# Original visual comparison inspired by the BitKeeper difftool workflow.
namespace eval ::ide::git_diff_ui {
    variable sections {}
    variable file 0
    variable hunk -1
    variable syncing 0
    variable description {}
    variable spec {}
    variable instance 0
    variable pending {}
    variable loadedContext compact
    variable loadedWhitespace exact
    variable contextChoice compact
    variable whitespaceChoice exact
    variable notice {}
    variable query {}
    variable searchSide both
    variable matchCase 0
    variable searchKey {}
    variable searchIndex -1
    variable searchStatus {}
}
proc ::ide::git_diff_ui::open {patch {parent .vcs} {source {}} {context compact} {whitespace exact} {selectedTitle {}}} {
    variable sections {}
    variable file 0
    variable hunk -1
    variable description {}
    variable spec $source
    variable loadedContext $context
    variable loadedWhitespace $whitespace
    variable contextChoice $context
    variable whitespaceChoice $whitespace
    variable notice {}
    variable query
    variable instance
    incr instance
    if {[catch {::ide::vcs::diff_sections $patch} sections]} {
        set notice $sections
        set sections {}
    }
    set w .vcs.diff
    catch {destroy $w}
    ::ide::appearance::toplevel_widget $w
    wm title $w {Git Difftool}
    wm geometry $w 1050x650
    wm transient $w $parent
    wm protocol $w WM_DELETE_WINDOW [list ::ide::git_diff_ui::close $parent]
    if {$parent eq ".vcs.commit"} {grab set $w}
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
    ttk::frame $w.options -padding {5 0}
    ttk::label $w.options.contextLabel -text Context
    ttk::combobox $w.options.context -state readonly -width 9 -values {compact full} -textvariable ::ide::git_diff_ui::contextChoice
    ttk::label $w.options.spaceLabel -text Whitespace
    ttk::combobox $w.options.space -state readonly -width 9 -values {exact eol amount all} -textvariable ::ide::git_diff_ui::whitespaceChoice
    ttk::button $w.options.refresh -text Compare -command ::ide::git_diff_ui::refresh
    set sourceLabel {Fixed preview — no recomparison}
    if {$source ne {}} {
        switch -- [lindex $source 0] {
            mode {set sourceLabel "Live [lindex $source 1] comparison"}
            compare {set sourceLabel "Revisions [string range [lindex $source 1] 0 11] → [string range [lindex $source 2] 0 11]"}
            changeset {set sourceLabel "Changeset [string range [lindex $source 1] 0 11]"}
        }
    }
    ttk::label $w.options.source -text $sourceLabel
    pack $w.options.contextLabel $w.options.context $w.options.spaceLabel $w.options.space $w.options.refresh $w.options.source -side left -padx 3
    if {$source eq {}} {
        foreach id {context space refresh} {$w.options.$id configure -state disabled}
    }
    pack $w.options -fill x
    ttk::frame $w.search -padding 5
    ttk::label $w.search.label -text Find
    ttk::entry $w.search.term -textvariable ::ide::git_diff_ui::query -width 25
    ttk::combobox $w.search.side -textvariable ::ide::git_diff_ui::searchSide -state readonly -width 6 -values {both left right}
    ttk::checkbutton $w.search.case -text {Match case} -variable ::ide::git_diff_ui::matchCase
    ttk::button $w.search.prev -text Previous -command {::ide::git_diff_ui::find -1}
    ttk::button $w.search.next -text Next -command {::ide::git_diff_ui::find 1}
    ttk::label $w.search.status -textvariable ::ide::git_diff_ui::searchStatus
    pack $w.search.label $w.search.term $w.search.side $w.search.case $w.search.prev $w.search.next $w.search.status -side left -padx 3
    pack $w.search -fill x
    ttk::label $w.notice -textvariable ::ide::git_diff_ui::notice -padding 4 -wraplength 900
    pack $w.notice -side bottom -fill x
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
        $t tag configure hit -background #ffe08a -foreground #201900
        $t tag raise hit
        $w.tabs.side.panes add $p -weight 1
    }
    pack $w.tabs.side.panes -fill both -expand 1
    ::ide::git_ui::textpane $w.tabs.raw 0
    ::ide::git_ui::put $w.tabs.raw.text $patch
    ::ide::git_ui::diff_tags $w.tabs.raw.text $patch
    $w.tabs add $w.tabs.side -text {Side by side}
    $w.tabs add $w.tabs.raw -text [expr {$source eq {} ? "Original patch" : "Git patch"}]
    pack $w.tabs -fill both -expand 1
    bind $w <Escape> [list ::ide::git_diff_ui::close $parent]
    bind $w <Control-f> {focus .vcs.diff.search.term; .vcs.diff.search.term selection range 0 end; break}
    bind $w <F3> {::ide::git_diff_ui::find 1; break}
    bind $w <Shift-F3> {::ide::git_diff_ui::find -1; break}
    bind $w <Alt-Left> {::ide::git_diff_ui::move_file -1; break}
    bind $w <Alt-Right> {::ide::git_diff_ui::move_file 1; break}
    bind $w <Alt-Up> {::ide::git_diff_ui::move_hunk -1; break}
    bind $w <Alt-Down> {::ide::git_diff_ui::move_hunk 1; break}
    bind $w.search.term <Return> {::ide::git_diff_ui::find 1; break}
    bind $w.search.term <Shift-Return> {::ide::git_diff_ui::find -1; break}
    set matches [lsearch -all -exact [lmap s $sections {dict get $s title}] $selectedTitle]
    select_file [expr {[llength $matches]==1 ? [lindex $matches 0] : 0}]
    if {![llength $sections] && $patch ne {}} {$w.tabs select $w.tabs.raw}
}
proc ::ide::git_diff_ui::request {source {context compact} {whitespace exact} {refreshing 0}} {
    variable pending
    variable instance
    variable notice
    if {![::ide::git_ui::ready]} return
    set parent .vcs
    set title {}
    if {$refreshing && [winfo exists .vcs.diff]} {
        set parent [wm transient .vcs.diff]
        set title [.vcs.diff.bar.files get]
        .vcs.diff.options.refresh configure -state disabled
        set notice "Comparing captured source…"
    }
    set pending [dict create refreshing $refreshing instance $instance parent $parent title $title]
    ::ide::vcs_ui::start diff_view [list $source $context $whitespace]
}
proc ::ide::git_diff_ui::refresh {} {
    variable spec
    variable contextChoice
    variable whitespaceChoice
    if {$spec ne {}} {request $spec $contextChoice $whitespaceChoice 1}
}
proc ::ide::git_diff_ui::completed {failed result} {
    variable pending
    variable instance
    variable notice
    set job $pending
    set pending {}
    if {$job eq {}} return
    set refreshing [dict get $job refreshing]
    # A closed/replaced window must never reopen or receive an old result.
    if {$refreshing && (![winfo exists .vcs.diff] || $instance != [dict get $job instance])} return
    set parent [dict get $job parent]
    if {![winfo exists $parent]} return
    if {$failed} {
        if {$refreshing} {
            set notice "Comparison failed; previous patch retained. $result"
            .vcs.diff.options.refresh configure -state normal
        }
        return
    }
    open [dict get $result patch] $parent [dict get $result spec] [dict get $result context] [dict get $result whitespace] [dict get $job title]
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
    reset_search
    if {![llength $sections]} {
        set description {No aligned differences (see patch or comparison status).}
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
    variable loadedContext
    variable loadedWhitespace
    set count [llength [::ide::vcs::diff_locations [dict get [lindex $sections $file] rows]]]
    set contextLabel [expr {$loadedContext eq "full" ? "Full context for text hunks" : "Compact patch context"}]
    set description "File [expr {$file+1}] / [llength $sections]   |   Difference [expr {$hunk+1}] / $count   |   $contextLabel   |   Whitespace: $loadedWhitespace"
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
    set hunks [::ide::vcs::diff_locations [dict get [lindex $sections $file] rows]]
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
proc ::ide::git_diff_ui::reset_search {} {
    variable searchKey {}
    variable searchIndex -1
    variable searchStatus {}
    foreach side {left right} {
        set t .vcs.diff.tabs.side.panes.$side.body.text
        if {[winfo exists $t]} {$t tag remove hit 1.0 end}
    }
}
proc ::ide::git_diff_ui::find {direction} {
    variable sections
    variable file
    variable query
    variable searchSide
    variable matchCase
    variable searchKey
    variable searchIndex
    variable searchStatus
    if {![llength $sections]} {set searchStatus {No searchable lines}; return}
    if {$query eq {} || [string length $query]>256 || [string first \n $query]>=0} {
        reset_search
        set searchStatus {Enter 1–256 characters}
        return
    }
    set key [list $file $query $searchSide $matchCase]
    if {$key ne $searchKey} {reset_search; set searchKey $key}
    set found [::ide::vcs::diff_matches [dict get [lindex $sections $file] rows] $query $searchSide $matchCase]
    set hits [dict get $found matches]
    set count [llength $hits]
    if {!$count} {set searchStatus {No matches}; return}
    if {$searchIndex<0} {
        set searchIndex [expr {$direction>0 ? 0 : $count-1}]
    } else {
        set searchIndex [expr {($searchIndex+$direction+$count)%$count}]
    }
    foreach side {left right} {.vcs.diff.tabs.side.panes.$side.body.text tag remove hit 1.0 end}
    lassign [lindex $hits $searchIndex] side line offset length
    set t .vcs.diff.tabs.side.panes.$side.body.text
    # Each rendered row starts with a number (at least seven columns) plus
    # two spaces. Compact patches may refer to a very large line number.
    set row [lindex [dict get [lindex $sections $file] rows] [expr {$line-1}]]
    set number [lindex $row [expr {$side eq "left" ? 1 : 3}]]
    set column [expr {[string length [format %7s $number]]+2+$offset}]
    $t tag add hit $line.$column "$line.$column + $length chars"
    .vcs.diff.tabs select .vcs.diff.tabs.side
    $t see $line.$column
    set searchStatus "Match [expr {$searchIndex+1}]/$count ($side)"
    if {[dict get $found limited]} {append searchStatus " — first 2000"}
}

# A compact topological graph based on actual full commit/parent IDs.
# Lanes are allocated only for visible or boundary parents, never inferred
# from branch names. The tree remains the accessible keyboard selection.
namespace eval ::ide::git_ui {variable graphNodes {}}
proc ::ide::git_ui::revision_tree_scroll {first last} {
    set w .vcs.gittool.panes.list
    if {![winfo exists $w.sy] || ![winfo exists $w.graph]} return
    $w.sy set $first $last
    $w.graph yview moveto $first
}
proc ::ide::git_ui::revision_wheel {delta} {
    set t .vcs.gittool.panes.list.tree
    if {$delta && [winfo exists $t]} {
        $t yview scroll [expr {$delta>0 ? -3 : 3}] units
    }
    return -code break
}
proc ::ide::git_ui::draw_graph {rows} {
    variable graphNodes {}
    set c .vcs.gittool.panes.list.graph
    if {![winfo exists $c]} return
    $c delete all
    set lanes {}; set positions {}; set edges {}; set n 0; set width 145
    set t .vcs.gittool.panes.list.tree
    $t yview moveto 0
    update idletasks
    set rowHeight 22; set heading 24
    if {[llength $rows] && [llength [$t bbox r1]]==4} {
        lassign [$t bbox r1] tx heading tw rowHeight
    }
    grid rowconfigure .vcs.gittool.panes.list.graphBox 0 -minsize $heading
    # Match the actual tree row height, not a platform-specific constant.
    $c configure -yscrollincrement $rowHeight
    set half [expr {$rowHeight/2}]
    foreach row $rows {
        set id [dict get $row id]
        set lane [lsearch -exact $lanes $id]
        if {$lane<0} {
            set lane [lsearch -exact $lanes {}]
            if {$lane<0} {set lane [llength $lanes]; lappend lanes $id} else {lset lanes $lane $id}
        }
        set x [expr {20+24*$lane}]
        set y [expr {$half+$rowHeight*$n}]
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
            $c create line $x $y $x [expr {$y+$rowHeight*0.4}] $px [expr {$y+$rowHeight*0.7}] $px $py \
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
    $c configure -scrollregion [list 0 0 $width [expr {max(1,$rowHeight*$n)}]]
    revision_tree_scroll {*}[$t yview]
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
    # Vertical visibility follows the shared tree viewport; only horizontal
    # lane positioning needs independent adjustment.
    if {[dict exists $graphNodes $item]} {
        lassign [$c bbox [dict get $graphNodes $item]] x1 y1 x2 y2
        lassign [$c cget -scrollregion] a b right bottom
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

# Git Citool: the staged set and comment are in the upper group with actions
# on the right, and the complete reviewed patch occupies a resizable lower
# pane. All controls operate on the existing immutable preview; changing the
# index requires closing this review and issuing a new explicit operation.
proc ::ide::git_ui::commit_window {preview} {
    set w .vcs.commit
    ::ide::appearance::toplevel_widget $w
    set merge [dict exists $preview merge]
    wm title $w [expr {$merge ? "Git Citool — review merge" : "Git Citool — review index"}]
    wm transient $w .vcs
    wm geometry $w 850x670
    wm minsize $w 590 440
    if {$merge} {
        lassign [dict get $preview merge parents] first second
        ttk::label $w.parents -text "Merge parents (in order):\n$first\n$second" -padding 6
        pack $w.parents -fill x
    }
    ttk::panedwindow $w.panes -orient vertical
    ttk::frame $w.panes.upper -padding 5
    ttk::frame $w.panes.lower -padding 5
    set upper $w.panes.upper
    set lower $w.panes.lower
    ttk::label $w.label -text {All staged files (including previous staging)}
    ttk::treeview $w.files -show headings -columns {flags path original} -selectmode browse -height 5 \
        -yscrollcommand [list $w.filesY set]
    foreach {column label width} {flags Status 60 path File 310 original {Previous name} 150} {
        $w.files heading $column -text $label
        $w.files column $column -width $width -stretch [expr {$column ne "flags"}]
    }
    ttk::scrollbar $w.filesY -orient vertical -command [list $w.files yview]
    set n 0
    foreach r [dict get $preview staged] {
        $w.files insert {} end -id r[incr n] -values [list [dict get $r flags] [dict get $r path] [dict get $r original]]
    }
    bind $w.files <<TreeviewSelect>> ::ide::git_ui::commit_file
    ttk::label $w.msglabel -text {Commit message}
    ::ide::appearance::text_widget $w.message -height 5 -wrap word -undo 1 -yscrollcommand [list $w.messageY set]
    ttk::scrollbar $w.messageY -orient vertical -command [list $w.message yview]
    if {$merge} {$w.message insert 1.0 [dict get $preview message]}
    ttk::frame $w.buttons
    ttk::button $w.buttons.ok -text [expr {$merge ? "Finish merge" : "Commit"}] -command ::ide::vcs_ui::confirm_commit
    ttk::button $w.buttons.diff -text Difftool -command [list ::ide::git_diff_ui::open [dict get $preview patch] $w]
    ttk::button $w.buttons.cancel -text Cancel -command [list destroy $w]
    foreach b {ok diff cancel} {pack $w.buttons.$b -fill x -pady 2}
    grid $w.label -in $upper -row 0 -column 0 -columnspan 2 -sticky w
    grid $w.files -in $upper -row 1 -column 0 -sticky nsew
    grid $w.filesY -in $upper -row 1 -column 1 -sticky ns
    grid $w.msglabel -in $upper -row 2 -column 0 -columnspan 2 -sticky w -pady {6 0}
    grid $w.message -in $upper -row 3 -column 0 -sticky nsew
    grid $w.messageY -in $upper -row 3 -column 1 -sticky ns
    grid $w.buttons -in $upper -row 0 -column 2 -rowspan 4 -sticky ne -padx {6 0}
    grid rowconfigure $upper 1 -weight 1
    grid columnconfigure $upper 0 -weight 1
    ttk::label $w.patchlabel -text {Complete reviewed patch}
    ::ide::appearance::text_widget $w.patch -height 14 -wrap none -font TkFixedFont \
        -yscrollcommand [list $w.sy set] -xscrollcommand [list $w.sx set]
    ttk::scrollbar $w.sy -orient vertical -command [list $w.patch yview]
    ttk::scrollbar $w.sx -orient horizontal -command [list $w.patch xview]
    set patch [dict get $preview patch]
    $w.patch insert end $patch
    if {$merge && $patch eq {}} {$w.patch insert end {No file differences from first parent; the second parent will still be recorded.}}
    $w.patch configure -state disabled
    diff_tags $w.patch $patch
    grid $w.patchlabel -in $lower -row 0 -column 0 -sticky w
    grid $w.patch -in $lower -row 1 -column 0 -sticky nsew
    grid $w.sy -in $lower -row 1 -column 1 -sticky ns
    grid $w.sx -in $lower -row 2 -column 0 -sticky ew
    grid rowconfigure $lower 1 -weight 1
    grid columnconfigure $lower 0 -weight 1
    $w.panes add $upper -weight 2
    $w.panes add $lower -weight 3
    pack $w.panes -fill both -expand 1
    update idletasks
    grab set $w
    focus $w.message
}
proc ::ide::git_ui::commit_file {} {
    set w .vcs.commit
    set item [lindex [$w.files selection] 0]
    if {$item eq {}} return
    lassign [$w.files item $item -values] flag path original
    if {$original eq {}} {set original $path}
    # Use only an exact, unique patch header. Names requiring Git's C quoting
    # or ambiguous headers are navigable in the Difftool's literal selector;
    # never guess a path or change the reviewed patch.
    set expected "diff --git a/$original b/$path"
    set matches {}; set n 0
    foreach line [split [$w.patch get 1.0 end-1c] \n] {
        incr n
        if {$line eq $expected} {lappend matches $n}
    }
    if {[llength $matches]==1} {
        $w.patch yview [lindex $matches 0].0
        $w.patchlabel configure -text "Complete reviewed patch — $path"
    } else {
        $w.patchlabel configure -text {Complete reviewed patch — select quoted path in Difftool}
    }
}
