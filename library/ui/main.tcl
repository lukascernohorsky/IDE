# SPDX-License-Identifier: Apache-2.0
source -encoding utf-8 [file join [file dirname [info script]] appearance.tcl]
namespace eval ::ide::ui {
    variable documents {}
    variable pinned {}
    variable serial 0
    variable wordWrap 0
    variable editorBaseSize 0
    variable lineNumbers 0
    variable gutterJobs {}
    variable gutterDrag {}
    variable bookmarkSerial 0
}

proc ::ide::ui::init_editor_font {} {
    variable editorBaseSize
    if {"::ide::ui::EditorFont" in [font names]} {return}
    font create ::ide::ui::EditorFont {*}[font configure TkFixedFont]
    set editorBaseSize [font configure ::ide::ui::EditorFont -size]
    if {$editorBaseSize == 0} {
        set editorBaseSize [font actual TkFixedFont -size]
        if {$editorBaseSize == 0} {set editorBaseSize 12}
        font configure ::ide::ui::EditorFont -size $editorBaseSize
    }
}
proc ::ide::ui::zoom_editor {action} {
    variable editorBaseSize
    init_editor_font
    set current [font configure ::ide::ui::EditorFont -size]
    font configure ::ide::ui::EditorFont -size [::ide::view::editor_font_size $current $editorBaseSize $action]
    foreach tab [.editor tabs] {::ide::indentation_ui::apply_tabs $tab}
}
# A canvas renders only visible line labels; the actual text widget remains
# the sole document and owns selection, cursor, modification and undo state.
proc ::ide::ui::gutter_line_info {w line} {
    return [$w dlineinfo $line.0]
}
proc ::ide::ui::cancel_gutter {tab} {
    variable gutterJobs
    if {[dict exists $gutterJobs $tab]} {
        after cancel [dict get $gutterJobs $tab]
        dict unset gutterJobs $tab
    }
}
proc ::ide::ui::schedule_gutter {tab} {
    variable lineNumbers
    variable gutterJobs
    if {!$lineNumbers || ![winfo exists $tab.gutter] || [dict exists $gutterJobs $tab]} {return}
    dict set gutterJobs $tab [after idle [list ::ide::ui::draw_gutter $tab]]
}
proc ::ide::ui::draw_gutter {tab} {
    variable lineNumbers
    cancel_gutter $tab
    if {!$lineNumbers || ![winfo exists $tab.gutter] || ![winfo ismapped $tab.text]} {return}
    set w $tab.text
    set gutter $tab.gutter
    set first [lindex [split [$w index @0,0] .] 0]
    set last [lindex [split [$w index end-1c] .] 0]
    set font [$w cget -font]
    # The number of digits, not the document length, determines width.
    set digits [string length $last]
    set width [expr {[font measure $font [string repeat 0 $digits]] + 22}]
    if {[$gutter cget -width] != $width} {$gutter configure -width $width}
    $gutter delete line-number
    $gutter delete bookmark
    set marked [bookmark_lines $w]
    lassign [dict get $::ide::appearance::palettes $::ide::appearance::current] bg panel bar fg accent
    set ascent [font metrics $font -ascent]
    foreach row [::ide::view::line_number_rows $first $last [winfo height $w] [list ::ide::ui::gutter_line_info $w]] {
        lassign $row line baseline
        $gutter create text [expr {$width - 5}] [expr {$baseline - $ascent}] \
            -anchor ne -font $font -fill $fg -text $line -tags line-number
        if {$line in $marked} {
            set center [expr {$baseline - $ascent/2}]
            $gutter create oval 3 [expr {$center-3}] 9 [expr {$center+3}] \
                -fill $accent -outline {} -tags [list bookmark bookmark-line-$line]
        }
    }
}
# Clicking a visible gutter row selects its logical line, including the
# real newline. A wrapped continuation belongs to the same logical line.
# Tk clamps @0,y below the document to its last line; reject that space.
proc ::ide::ui::gutter_hit_line {tab y} {
    variable lineNumbers
    if {!$lineNumbers || $tab ne [active] || ![winfo exists $tab.text] ||
        ![winfo ismapped $tab.gutter]} {return {}}
    set w $tab.text
    set index [$w index @0,$y]
    set geometry [$w dlineinfo $index]
    if {$geometry eq {}} {return {}}
    lassign $geometry x rowY width rowHeight baseline
    if {$y < $rowY || $y >= $rowY + $rowHeight} {return {}}
    return [$w index "$index linestart"]
}
proc ::ide::ui::gutter_select_line {tab y {extend 0}} {
    set hit [gutter_hit_line $tab $y]
    if {$hit eq {}} {return 0}
    set w $tab.text
    if {!$extend} {
        $w mark set insert $hit
        set selected [select_current_line]
    } else {
        # The existing insertion line anchors the range. Repeated shift
        # clicks can extend in either direction without moving that anchor.
        set anchor [$w index "insert linestart"]
        if {[$w compare $anchor <= $hit]} {
            set start $anchor
            set finish [$w index "$hit lineend + 1c"]
        } else {
            set start $hit
            set finish [$w index "$anchor lineend + 1c"]
        }
        if {[$w compare $finish > end-1c]} {set finish [$w index end-1c]}
        $w tag remove sel 1.0 end
        set selected [$w compare $start < $finish]
        if {$selected} {$w tag add sel $start $finish}
    }
    focus $w
    update_status
    return $selected
}
# Only a press on a visible logical row anchors a drag. A press below
# the document must not reuse a selection from an earlier gesture.
proc ::ide::ui::gutter_begin {tab y {extend 0}} {
    variable gutterDrag
    set gutterDrag {}
    if {[gutter_hit_line $tab $y] eq {}} {return}
    gutter_select_line $tab $y $extend
    set gutterDrag $tab
}
proc ::ide::ui::gutter_drag {tab y} {
    variable gutterDrag
    if {$gutterDrag eq $tab} {gutter_select_line $tab $y 1}
}
proc ::ide::ui::gutter_end {tab} {
    variable gutterDrag
    if {$gutterDrag eq $tab} {set gutterDrag {}}
}
proc ::ide::ui::gutter_scroll {tab first last} {
    if {[winfo exists $tab.y]} {$tab.y set $first $last}
    schedule_gutter $tab
}
proc ::ide::ui::apply_line_numbers {} {
    variable lineNumbers
    foreach tab [.editor tabs] {
        if {$lineNumbers} {
            grid $tab.gutter
            schedule_gutter $tab
        } else {
            cancel_gutter $tab
            gutter_end $tab
            grid remove $tab.gutter
        }
    }
}

# Marks are private to each Tk text widget. Right gravity makes ordinary
# insertion before the anchored text carry the bookmark along with that text.
# If a marked range is deleted, Tk clamps its anchors to the surviving edge.
proc ::ide::ui::bookmark_marks {w} {
    return [lsearch -all -inline -glob [$w mark names] ideBookmark*]
}
proc ::ide::ui::bookmark_line {w mark} {
    # Clamp to the last real position rather than the implicit final newline.
    if {[$w compare $mark > end-1c]} {set mark end-1c}
    return [lindex [split [$w index $mark] .] 0]
}
proc ::ide::ui::bookmark_lines {w} {
    return [lsort -integer -unique [lmap mark [bookmark_marks $w] {bookmark_line $w $mark}]]
}
proc ::ide::ui::bookmark_toggle {} {
    return [bookmark_toggle_at [active] insert]
}
proc ::ide::ui::gutter_toggle_bookmark {tab y} {
    gutter_end $tab
    set hit [gutter_hit_line $tab $y]
    if {$hit eq {}} {return 0}
    return [bookmark_toggle_at $tab $hit]
}
proc ::ide::ui::bookmark_toggle_at {tab index} {
    variable bookmarkSerial
    if {$tab eq {} || $tab ne [active] || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    set line [bookmark_line $w $index]
    set marks [bookmark_marks $w]
    set removed 0
    foreach mark $marks {
        if {[bookmark_line $w $mark] == $line} {
            $w mark unset $mark
            set removed 1
        }
    }
    if {!$removed} {
        # Bounded collection, including any anchors collapsed by deletions.
        if {[llength $marks] >= 256} {
            .status configure -text "Bookmark limit reached (256 per tab)."
            return 0
        }
        set mark ideBookmark[incr bookmarkSerial]
        $w mark set $mark $line.0
        $w mark gravity $mark right
    }
    ::ide::bookmarks_ui::invalidate $tab 1
    ::ide::outline_ui::invalidate $tab
    ::ide::whitespace_ui::invalidate $tab
    schedule_gutter $tab
    update_status
    return 1
}
proc ::ide::ui::bookmark_jump {direction} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    set target [::ide::view::bookmark_target [bookmark_lines $w] [bookmark_line $w insert] $direction]
    if {$target eq {}} {
        .status configure -text "No bookmarks in this tab."
        return 0
    }
    set navigationBefore [::ide::navigation_ui::capture]
    $w mark set insert $target.0
    $w see insert
    focus $w
    update_status
    ::ide::navigation_ui::record $navigationBefore
    return 1
}
proc ::ide::ui::bookmark_clear_widget {w} {
    set marks [bookmark_marks $w]
    if {[llength $marks]} {$w mark unset {*}$marks}
    return [llength $marks]
}
proc ::ide::ui::bookmark_clear {} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set removed [bookmark_clear_widget $tab.text]
    if {$removed} {::ide::bookmarks_ui::invalidate $tab 1}
    schedule_gutter $tab
    update_status
    return $removed
}

proc ::ide::ui::active {} {
    return [.editor select]
}

proc ::ide::ui::widget {{tab {}}} {
    if {$tab eq {}} {set tab [active]}
    return $tab.text
}

proc ::ide::ui::label {tab} {
    variable documents
    set path [dict get $documents $tab path]
    if {$path eq {}} {set name Untitled} else {set name [file tail $path]}
    set mark [expr {[$tab.text edit modified] ? "*" : ""}]
    return "$mark$name"
}

proc ::ide::ui::tab_is_pinned {tab} {
    variable pinned
    expr {$tab in $pinned}
}
proc ::ide::ui::tab_label {tab} {
    set name [label $tab]
    if {[tab_is_pinned $tab]} {return "\[P\] $name"}
    return $name
}
proc ::ide::ui::tab_pin_toggle {{tab {}}} {
    variable pinned
    if {$tab eq {}} {set tab [active]}
    set result [::ide::view::tab_pin_toggle [.editor tabs] $pinned $tab]
    set pinned [dict get $result pinned]
    if {![dict get $result changed]} {return 0}
    set prior [active]
    set i 0
    foreach wanted [dict get $result order] {
        if {[lindex [.editor tabs] $i] ne $wanted} {.editor insert $i $wanted}
        incr i
    }
    .editor tab $tab -text [tab_label $tab] -image [expr {[tab_is_pinned $tab] ? "" : "::ide::ui::closeImage"}]
    if {$prior ne [active] && $prior in [.editor tabs]} {.editor select $prior; selected}
    return 1
}

proc ::ide::ui::title {} {
    set tab [active]
    if {$tab ne {}} {
        set suffix {}
        if {[::ide::profile::allows workspace] && $::ide::project::current ne {}} {
            set suffix " — [dict get $::ide::project::current name]"
        }
        wm title . "[label $tab] - [::ide::profile::label]$suffix"
    }
}

proc ::ide::ui::sync_file_menu {} {
    variable documents
    set tab [active]
    set state disabled
    if {[dict exists $documents $tab] && [dict get $documents $tab path] ne {}} {
        set state normal
    }
    .menubar.file entryconfigure "Reload from Disk" -state $state
    if {[::ide::profile::allows code]} {
        .menubar.file entryconfigure "Compare with Saved Snapshot" -state $state
        .menubar.file entryconfigure "Compare with Current Disk" -state $state
    }
}

proc ::ide::ui::modified {tab} {
    variable documents
    if {![dict exists $documents $tab]} {return}
    .editor tab $tab -text [tab_label $tab]
    if {$tab eq [active]} {title; sync_file_menu}
}

proc ::ide::ui::update_status {} {
    variable documents
    if {![winfo exists .status]} {return}
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text] || ![dict exists $documents $tab]} {
        .status configure -text {}; return
    }
    lassign [split [$tab.text index insert] .] line column
    set format [::ide::document::format_label [dict get $documents $tab]]
    .status configure -text "Ln $line, Col [expr {$column+1}] | $format"
}
proc ::ide::ui::sync_word_wrap {tab} {
    variable wordWrap
    set wordWrap [expr {[$tab.text cget -wrap] eq "word"}]
}
proc ::ide::ui::apply_word_wrap {} {
    variable wordWrap
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return}
    if {$wordWrap} {
        $tab.text configure -wrap word
        grid remove $tab.x
    } else {
        $tab.text configure -wrap none
        grid $tab.x
    }
    $tab.text see insert
    schedule_gutter $tab
}

proc ::ide::ui::selected {} {
    set tab [active]
    ::ide::editors_ui::note $tab
    ::ide::indentation_ui::sync
    if {$tab ne {}} {
        if {![::ide::open_search::retains_focus $tab] &&
            (![::ide::profile::allows workspace] || ![::ide::project_matches::retains_focus $tab])} {focus $tab.text}
        title
        update_status
        sync_file_menu
        sync_word_wrap $tab
        schedule_gutter $tab
    }
}

proc ::ide::ui::indent_lines {mode} {
    if {$mode ni {indent outdent}} {error "Invalid indentation mode"}
    return [transform_lines $mode]
}

proc ::ide::ui::trim_selected_lines {} {
    return [transform_lines trim]
}

proc ::ide::ui::expand_indentation_tabs {} {
    return [transform_lines expand-tabs]
}

proc ::ide::ui::compress_indentation_tabs {} {
    return [transform_lines compress-tabs]
}

# Distinguish no selection from a disjoint or Tk-only final newline
# selection. Invalid selections must not fall through to the cursor line.
proc ::ide::ui::logical_selection {w} {
    set ranges [$w tag ranges sel]
    if {[llength $ranges] == 0} {return [dict create state absent]}
    if {[llength $ranges] != 2} {return [dict create state invalid]}
    lassign $ranges start finish
    set start [$w index $start]
    set finish [$w index $finish]
    if {[$w compare $finish > end-1c]} {set finish [$w index end-1c]}
    set span [::ide::document::selected_line_span [list $start $finish]]
    if {$span eq {}} {return [dict create state invalid]}
    return [dict merge [dict create state valid] $span]
}

# Shared logical-line edit path for indentation and explicit scoped formatting.
proc ::ide::ui::transform_lines {mode} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    if {[$w cget -state] ne "normal"} {return 0}
    set cursor [$w index insert]
    if {[$w compare $cursor > end-1c]} {set cursor [$w index end-1c]}
    lassign [split $cursor .] line column
    set span [logical_selection $w]
    if {[dict get $span state] eq "invalid"} {return 0}
    set selected [expr {[dict get $span state] eq "valid"}]
    if {$selected} {
        set first [dict get $span first]
        set last [dict get $span last]
    } else {
        set first $line
        set last $line
    }
    set start $first.0
    set finish $last.end
    set text [$w get $start $finish]
    if {$mode eq "trim"} {
        set replacement [::ide::document::trim_trailing_whitespace $text]
    } elseif {$mode eq "expand-tabs"} {
        set replacement [::ide::document::expand_indentation_tabs $text]
        if {!$selected} {
            # Count only the added ASCII characters before the actual cursor;
            # tab expansion after it must not shift the same logical character.
            set prefix [$w get $line.0 $cursor]
            set expandedPrefix [::ide::document::expand_indentation_tabs $prefix]
            set newColumn [expr {$column + [string length $expandedPrefix] - [string length $prefix]}]
        }
    } elseif {$mode eq "compress-tabs"} {
        set replacement [::ide::document::compress_indentation_tabs $text]
        if {!$selected} {
            set newColumn [::ide::document::compressed_indentation_column $text $column]
        }
    } else {
        set replacement [::ide::document::indent_lines $text $mode [::ide::indentation_ui::width $tab]]
    }
    if {$text eq $replacement} {return 0}
    $w edit separator
    $w replace $start $finish $replacement
    $w edit separator
    if {$selected} {
        $w tag remove sel 1.0 end
        $w tag add sel $start $finish
        $w mark set insert $finish
    } elseif {$mode in {expand-tabs compress-tabs}} {
        $w mark set insert "$line.$newColumn"
    } elseif {$mode eq "trim"} {
        # Trailing whitespace edits must not shift a cursor in the content.
        set maxColumn [lindex [split [$w index $line.end] .] 1]
        $w mark set insert "$line.[expr {min($column,$maxColumn)}]"
    } else {
        # Only the leading ASCII indentation changes on a single line.
        set delta [expr {[string length $replacement] - [string length $text]}]
        $w mark set insert "$line.[expr {max(0,$column+$delta)}]"
    }
    $w see insert
    update_status
    ::ide::syntax_ui::schedule $tab
    return 1
}

# Select only the actual document, not Tk's implicit final newline.
proc ::ide::ui::select_all {} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    $w tag remove sel 1.0 end
    if {[$w compare 1.0 == end-1c]} {return 0}
    $w tag add sel 1.0 end-1c
    return 1
}

# Select the complete logical line, including a real terminating newline.
proc ::ide::ui::select_current_line {} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    set cursor [$w index insert]
    if {[$w compare $cursor > end-1c]} {set cursor [$w index end-1c]}
    set start [$w index "$cursor linestart"]
    set finish [$w index "$cursor lineend + 1c"]
    if {[$w compare $finish > end-1c]} {set finish [$w index end-1c]}
    $w tag remove sel 1.0 end
    if {[$w compare $start >= $finish]} {return 0}
    $w tag add sel $start $finish
    $w see $cursor
    return 1
}

# Select consecutive nonblank logical lines, including a real last newline.
proc ::ide::ui::select_current_paragraph {} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    set cursor [$w index insert]
    if {[$w compare $cursor > end-1c]} {set cursor [$w index end-1c]}
    set line [lindex [split $cursor .] 0]
    set final [lindex [split [$w index end-1c] .] 0]
    $w tag remove sel 1.0 end
    if {[string trim [$w get $line.0 $line.end] " \t"] eq {}} {return 0}
    set first $line
    set last $line
    while {$first > 1} {
        set previous [expr {$first-1}]
        if {[string trim [$w get $previous.0 $previous.end] " \t"] eq {}} {break}
        set first $previous
    }
    while {$last < $final} {
        set next [expr {$last+1}]
        if {[string trim [$w get $next.0 $next.end] " \t"] eq {}} {break}
        set last $next
    }
    set finish [$w index "$last.end + 1c"]
    if {[$w compare $finish > end-1c]} {set finish [$w index end-1c]}
    $w tag add sel $first.0 $finish
    $w see $cursor
    return 1
}

# Select the word at the insertion cursor using Tk's Unicode word rules.
proc ::ide::ui::select_current_word {} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    set cursor [$w index insert]
    $w tag remove sel 1.0 end
    if {[$w compare $cursor >= end-1c]} {return 0}
    if {![string is wordchar -strict [$w get $cursor "$cursor + 1c"]]} {return 0}
    set start [$w index "$cursor wordstart"]
    set finish [$w index "$cursor wordend"]
    $w tag add sel $start $finish
    $w see $cursor
    return 1
}

# Duplicate the logical line, independent of wrapping or any selection.
proc ::ide::ui::duplicate_line {} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    lassign [split [$w index insert] .] line column
    # Clamp the Tk-only trailing newline to the real document end.
    if {[$w compare insert > end-1c]} {
        lassign [split [$w index end-1c] .] line column
    }
    set text [$w get $line.0 $line.end]
    $w edit separator
    $w insert $line.end "\n$text"
    $w edit separator
    $w tag remove sel 1.0 end
    $w mark set insert "[expr {$line+1}].$column"
    $w see insert
    update_status
    ::ide::syntax_ui::schedule $tab
    return 1
}

# Duplicate exactly one selected range immediately after the original.
proc ::ide::ui::duplicate_selection {} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    set ranges [$w tag ranges sel]
    if {[llength $ranges] != 2} {return 0}
    lassign $ranges start finish
    if {[$w compare $finish > end-1c]} {set finish [$w index end-1c]}
    if {[$w compare $start >= $finish]} {return 0}
    set text [$w get $start $finish]
    # The right-gravity mark identifies the end of the inserted copy;
    # the original endpoint remains the start of the duplicate.
    $w mark set ideDuplicateEnd $finish
    $w mark gravity ideDuplicateEnd right
    try {
        $w edit separator
        $w insert $finish $text
        $w edit separator
        set copyEnd [$w index ideDuplicateEnd]
    } finally {
        $w mark unset ideDuplicateEnd
    }
    $w tag remove sel 1.0 end
    $w tag add sel $finish $copyEnd
    $w mark set insert $copyEnd
    $w see insert
    update_status
    ::ide::syntax_ui::schedule $tab
    return 1
}

# Join selected logical lines, or the cursor line and its next neighbor.
proc ::ide::ui::join_lines {} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    set cursor [$w index insert]
    if {[$w compare $cursor > end-1c]} {set cursor [$w index end-1c]}
    set final [lindex [split [$w index end-1c] .] 0]
    set span [logical_selection $w]
    if {[dict get $span state] eq "invalid"} {return 0}
    set selected [expr {[dict get $span state] eq "valid"}]
    if {$selected} {
        set first [dict get $span first]
        set last [dict get $span last]
    } else {
        set first [lindex [split $cursor .] 0]
        set last $first
    }
    if {$first == $last} {incr last}
    if {$last > $final} {return 0}
    set start $first.0
    set finish $last.end
    set original [$w get $start $finish]
    set joined [::ide::document::join_lines $original]
    set firstText [$w get $start $first.end]
    set trailing [expr {[string length $firstText] - [string length [string trimright $firstText " \t"]]}]
    set boundary [$w index "$first.end - $trailing chars"]
    $w edit separator
    $w replace $start $finish $joined
    $w edit separator
    $w tag remove sel 1.0 end
    if {$selected} {
        $w tag add sel $start $first.end
        $w mark set insert $first.end
    } else {
        $w mark set insert $boundary
    }
    $w see insert
    update_status
    ::ide::syntax_ui::schedule $tab
    return 1
}

proc ::ide::ui::sort_selected_lines {direction} {
    return [transform_selected_lines sort $direction]
}

proc ::ide::ui::unique_selected_lines {} {
    return [transform_selected_lines unique]
}

# Transform two or more contiguous complete logical lines as one undo group.
proc ::ide::ui::transform_selected_lines {mode {direction {}}} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    set span [logical_selection $w]
    if {[dict get $span state] ne "valid"} {return 0}
    set first [dict get $span first]
    set last [dict get $span last]
    set selectedNewline [dict get $span newline]
    if {$first >= $last} {return 0}
    set start $first.0
    set finish $last.end
    set original [$w get $start $finish]
    switch -- $mode {
        sort {set replacement [::ide::document::sort_lines $original $direction]}
        unique {set replacement [::ide::document::unique_lines $original]}
        default {error "Unknown selected-line transform"}
    }
    if {$original eq $replacement} {return 0}
    $w edit separator
    $w replace $start $finish $replacement
    $w edit separator
    # De-duplication may shrink the region; use its new logical endpoint.
    set newLast [expr {$first + [regexp -all -- {\n} $replacement]}]
    set finish [$w index $newLast.end]
    if {$selectedNewline && [$w compare $finish < end-1c]} {
        set finish [$w index "$finish + 1c"]
    }
    $w tag remove sel 1.0 end
    $w tag add sel $start $finish
    $w mark set insert $finish
    $w see insert
    update_status
    ::ide::syntax_ui::schedule $tab
    return 1
}

# Move or duplicate a contiguous selected logical block. Only the affected
# span is replaced; keep the actual final-newline convention unchanged.
proc ::ide::ui::edit_selected_block {direction} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    set span [logical_selection $w]
    if {[dict get $span state] ne "valid"} {return 0}
    set first [dict get $span first]
    set last [dict get $span last]
    set hasNewline [dict get $span newline]
    lassign [split [$w index end-1c] .] final finalColumn
    if {$final > 1 && $finalColumn == 0} {incr final -1}
    set plan [::ide::document::line_block_plan $first $last $final $direction]
    if {$plan eq {}} {return 0}
    set begin [dict get $plan first]
    set end [dict get $plan last]
    set selected [dict get $plan selection]
    set block [$w get $first.0 $last.end]
    set original [$w get $begin.0 $end.end]
    switch -- $direction {
        up {set replacement "$block\n[$w get $begin.0 $begin.end]"}
        down {set replacement "[$w get $end.0 $end.end]\n$block"}
        duplicate {set replacement "$block\n$block"}
    }
    if {$original eq $replacement} {return 0}
    $w edit separator
    $w replace $begin.0 $end.end $replacement
    $w edit separator
    set selectedLast [expr {$selected+$last-$first}]
    set finish [$w index $selectedLast.end]
    if {$hasNewline && [$w compare $finish < end-1c]} {
        set finish [$w index "$finish + 1c"]
    }
    $w tag remove sel 1.0 end
    $w tag add sel $selected.0 $finish
    $w mark set insert $finish
    $w see insert
    update_status
    ::ide::syntax_ui::schedule $tab
    return 1
}

# Swap the current logical line with its neighbor without touching other lines.
proc ::ide::ui::move_line {direction} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    set cursor [$w index insert]
    if {[$w compare $cursor > end-1c]} {set cursor [$w index end-1c]}
    lassign [split $cursor .] line column
    set lastLine [lindex [split [$w index end-1c] .] 0]
    switch -- $direction {
        up {set neighbor [expr {$line-1}]}
        down {set neighbor [expr {$line+1}]}
        default {error "Unknown line movement"}
    }
    if {$neighbor < 1 || $neighbor > $lastLine} {return 0}
    set first [expr {min($line,$neighbor)}]
    set last [expr {max($line,$neighbor)}]
    set start $first.0
    set finish $last.end
    set a [$w get $first.0 $first.end]
    set b [$w get $last.0 $last.end]
    # Identical adjacent lines need no edit or undo record.
    if {$a ne $b} {
        $w edit separator
        $w replace $start $finish "$b\n$a"
        $w edit separator
    }
    $w tag remove sel 1.0 end
    $w mark set insert "$neighbor.$column"
    $w see insert
    update_status
    ::ide::syntax_ui::schedule $tab
    return 1
}

# Delete a whole logical line, including its separator when one exists.
proc ::ide::ui::delete_line {} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    set cursor [$w index insert]
    if {[$w compare $cursor > end-1c]} {set cursor [$w index end-1c]}
    lassign [split $cursor .] line column
    set lastLine [lindex [split [$w index end-1c] .] 0]
    if {$line < $lastLine} {
        set start $line.0
        set finish "[expr {$line+1}].0"
        set target $line
    } elseif {$line > 1} {
        # The final logical line has no following document newline.
        set target [expr {$line-1}]
        set start $target.end
        set finish end-1c
    } else {
        set target 1
        set start 1.0
        set finish end-1c
    }
    if {[$w compare $start == $finish]} {return 0}
    $w edit separator
    $w delete $start $finish
    $w edit separator
    $w tag remove sel 1.0 end
    set maxColumn [lindex [split [$w index $target.end] .] 1]
    $w mark set insert "$target.[expr {min($column,$maxColumn)}]"
    $w see insert
    update_status
    ::ide::syntax_ui::schedule $tab
    return 1
}

# Toggle a supported textual comment marker for the selected logical lines.
proc ::ide::ui::toggle_line_comments {} {
    variable documents
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set path [dict get $documents $tab path]
    switch -- [::ide::syntax::language $path] {
        c {set marker //}
        hash {set marker #}
        erlang {set marker %}
        default {
            .status configure -text "Line comment marker unavailable for this document."
            return 0
        }
    }
    set w $tab.text
    set cursor [$w index insert]
    if {[$w compare $cursor > end-1c]} {set cursor [$w index end-1c]}
    lassign [split $cursor .] line column
    set span [logical_selection $w]
    if {[dict get $span state] eq "invalid"} {return 0}
    set selected [expr {[dict get $span state] eq "valid"}]
    if {$selected} {
        set first [dict get $span first]
        set last [dict get $span last]
    } else {
        set first $line
        set last $line
    }
    set start $first.0
    set finish $last.end
    set text [$w get $start $finish]
    set replacement [::ide::document::toggle_line_comments $text $marker]
    if {$text eq $replacement} {return 0}
    $w edit separator
    $w replace $start $finish $replacement
    $w edit separator
    if {$selected} {
        $w tag remove sel 1.0 end
        $w tag add sel $start $finish
        $w mark set insert $finish
    } else {
        set maxColumn [lindex [split [$w index $line.end] .] 1]
        $w mark set insert "$line.[expr {min($column,$maxColumn)}]"
    }
    $w see insert
    update_status
    ::ide::syntax_ui::schedule $tab
    return 1
}

# Change only the selected characters; do not infer a word or whole line.
proc ::ide::ui::change_selection_case {mode} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    set ranges [$w tag ranges sel]
    if {[llength $ranges] != 2} {return 0}
    lassign $ranges start finish
    if {[$w compare $finish > end-1c]} {set finish [$w index end-1c]}
    if {[$w compare $start >= $finish]} {return 0}
    set text [$w get $start $finish]
    set replacement [::ide::document::change_case $text $mode]
    if {$text eq $replacement} {return 0}
    # A right-gravity mark tracks the new endpoint after replacement,
    # regardless of character count or selection spanning multiple lines.
    $w mark set ideCaseEnd $finish
    $w mark gravity ideCaseEnd right
    try {
        $w edit separator
        $w replace $start $finish $replacement
        $w edit separator
        set finish [$w index ideCaseEnd]
    } finally {
        $w mark unset ideCaseEnd
    }
    $w tag remove sel 1.0 end
    $w tag add sel $start $finish
    $w mark set insert $finish
    $w see insert
    update_status
    ::ide::syntax_ui::schedule $tab
    return 1
}

# Apply explicit whole-document formatting as a separate undoable edit.
proc ::ide::ui::format_document {mode} {
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    set w $tab.text
    set text [$w get 1.0 end-1c]
    switch -- $mode {
        trim {set replacement [::ide::document::trim_trailing_whitespace $text]}
        final_newline {set replacement [::ide::document::ensure_final_newline $text]}
        default {error "Unknown formatting operation"}
    }
    if {$text eq $replacement} {return 0}
    set cursor [$w index insert]
    $w edit separator
    $w replace 1.0 end-1c $replacement
    $w edit separator
    $w tag remove sel 1.0 end
    if {[$w compare $cursor > end-1c]} {set cursor end-1c}
    $w mark set insert $cursor
    $w see insert
    update_status
    ::ide::syntax_ui::schedule $tab
    return 1
}

proc ::ide::ui::reveal_active {} {
    variable documents
    set tab [active]
    if {![dict exists $documents $tab]} {return {}}
    set path [dict get $documents $tab path]
    set item [::ide::files::reveal $path]
    if {$item eq {}} {
        .status configure -text "Active file is not available in the open folder."
    } else {
        update_status
    }
    return $item
}

proc ::ide::ui::goto_open {} {
    variable gotoTab
    variable gotoLine
    variable gotoColumn
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return}
    if {[winfo exists .goto]} {destroy .goto}
    set gotoTab $tab
    set gotoLine [lindex [split [$tab.text index insert] .] 0]
    set gotoColumn {}
    ::ide::appearance::toplevel_widget .goto
    wm title .goto "Go to Line — [label $tab]"
    wm transient .goto .
    ttk::label .goto.prompt -text "Line number"
    ttk::entry .goto.line -textvariable ::ide::ui::gotoLine
    ttk::label .goto.columnPrompt -text "Column (optional, 1-based)"
    ttk::entry .goto.column -textvariable ::ide::ui::gotoColumn
    ttk::label .goto.status -text ""
    ttk::button .goto.go -text Go -command ::ide::ui::goto_apply
    ttk::button .goto.cancel -text Cancel -command {destroy .goto}
    foreach w {prompt line columnPrompt column status go cancel} {pack .goto.$w -fill x -padx 8 -pady 3}
    bind .goto.line <Return> {::ide::ui::goto_apply; break}
    bind .goto.column <Return> {::ide::ui::goto_apply; break}
    bind .goto <Escape> {destroy .goto; break}
    .goto.line selection range 0 end
    focus .goto.line
}
proc ::ide::ui::goto_apply {} {
    variable gotoTab
    variable gotoLine
    variable gotoColumn
    if {[active] ne $gotoTab || ![winfo exists $gotoTab.text]} {
        .goto.status configure -text "Active document changed; reopen Go to Line."
        return 0
    }
    set w $gotoTab.text
    set lastLine [lindex [split [$w index end-1c] .] 0]
    if {[catch {::ide::document::line_number $gotoLine $lastLine} line]} {
        .goto.status configure -text $line
        return 0
    }
    set lastOffset [lindex [split [$w index $line.end] .] 1]
    if {[catch {::ide::document::column_offset $gotoColumn $lastOffset} offset]} {
        .goto.status configure -text $offset
        return 0
    }
    set navigationBefore [::ide::navigation_ui::capture]
    $w mark set insert $line.$offset
    $w see insert
    destroy .goto
    focus $w
    update_status
    ::ide::navigation_ui::record $navigationBefore
    return 1
}

# Modeless, tab-bound literal find. Explicit actions read the editor's
# current text (including unsaved edits), not the file on disk.
proc ::ide::ui::find_open {} {
    variable findTab
    variable findNeedle
    variable findMatchCase
    variable findReplacement
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return}
    if {[winfo exists .find]} {destroy .find}
    set findTab $tab
    if {![info exists findNeedle]} {set findNeedle {}}
    if {![info exists findMatchCase]} {set findMatchCase 1}
    if {![info exists findReplacement]} {set findReplacement {}}
    ::ide::appearance::toplevel_widget .find
    wm title .find "Find in Current Document — [label $tab]"
    wm transient .find .
    ttk::label .find.prompt -text "Find literal text"
    ttk::entry .find.query -textvariable ::ide::ui::findNeedle -exportselection 0
    ttk::checkbutton .find.case -text "Match case" -variable ::ide::ui::findMatchCase
    ttk::button .find.next -text Next -command {::ide::ui::find_step next}
    ttk::button .find.previous -text Previous -command {::ide::ui::find_step previous}
    ttk::label .find.replacePrompt -text "Replace with literal text"
    ttk::entry .find.replacement -textvariable ::ide::ui::findReplacement -exportselection 0
    ttk::button .find.replace -text "Replace selected match" -command ::ide::ui::find_replace
    ttk::button .find.replaceAll -text "Replace all in current document" -command ::ide::ui::find_replace_all
    ttk::label .find.status -text ""
    ttk::button .find.close -text Close -command {destroy .find}
    ::ide::find_results::prepare
    foreach child {prompt query case next previous replacePrompt replacement replace replaceAll findAll status close} {
        pack .find.$child -fill x -padx 8 -pady 3
    }
    bind .find.query <Return> {::ide::ui::find_step next; break}
    bind .find.query <Shift-Return> {::ide::ui::find_step previous; break}
    bind .find.replacement <Return> {::ide::ui::find_replace; break}
    bind .find <Escape> {destroy .find; break}
    .find.query selection range 0 end
    focus .find.query
}

proc ::ide::ui::find_step {direction} {
    variable findTab
    variable findNeedle
    variable findMatchCase
    if {![winfo exists .find]} {return 0}
    if {[active] ne $findTab || ![winfo exists $findTab.text]} {
        .find.status configure -text "Active document changed; reopen Find."
        return 0
    }
    if {[catch {::ide::search::document_query $findNeedle} needle]} {
        .find.status configure -text $needle
        return 0
    }
    set w $findTab.text
    set ranges [$w tag ranges sel]
    set start [$w index insert]
    set opts [list -exact -count matched]
    if {!$findMatchCase} {lappend opts -nocase}
    switch -- $direction {
        next {
            lappend opts -forwards
            if {[llength $ranges] == 2} {set start [lindex $ranges 1]}
        }
        previous {
            lappend opts -backwards
            if {[llength $ranges] == 2} {set start [lindex $ranges 0]}
        }
        default {error "Unknown find direction"}
    }
    if {[$w compare $start > end-1c]} {set start [$w index end-1c]}
    # With no stop index Tk searches once around the buffer. A nonempty
    # single-line term cannot match Tk's artificial trailing newline.
    set found [$w search {*}$opts -- $needle $start]
    if {$found eq {} || $matched <= 0} {
        .find.status configure -text "No match."
        return 0
    }
    set finish [$w index "$found + $matched chars"]
    if {[$w compare $finish > end-1c]} {
        .find.status configure -text "No match."
        return 0
    }
    set navigationBefore [::ide::navigation_ui::capture]
    set wrapped [expr {$direction eq "next" ? [$w compare $found < $start] : [$w compare $found >= $start]}]
    $w tag remove sel 1.0 end
    $w tag add sel $found $finish
    if {$direction eq "next"} {$w mark set insert $finish} else {$w mark set insert $found}
    $w see $found
    update_status
    if {$wrapped} {
        .find.status configure -text "Match (wrapped)."
    } else {
        .find.status configure -text "Match."
    }
    ::ide::navigation_ui::record $navigationBefore
    return 1
}

# Replace only the explicitly selected, still-matching literal text.
# Recheck the live selection before editing and never write the file.
proc ::ide::ui::find_replace {} {
    variable findTab
    variable findNeedle
    variable findMatchCase
    variable findReplacement
    if {![winfo exists .find]} {return 0}
    if {[active] ne $findTab || ![winfo exists $findTab.text]} {
        .find.status configure -text "Active document changed; reopen Find."
        return 0
    }
    if {[catch {::ide::search::document_query $findNeedle} needle]} {
        .find.status configure -text $needle
        return 0
    }
    if {[catch {::ide::search::document_replacement $findReplacement} replacement]} {
        .find.status configure -text $replacement
        return 0
    }
    set w $findTab.text
    set ranges [$w tag ranges sel]
    if {[llength $ranges] != 2} {
        .find.status configure -text "Select a match first."
        return 0
    }
    lassign $ranges start finish
    if {[$w compare $finish > end-1c] || [$w compare $start >= $finish] ||
        [$w count -chars $start $finish] > 1024} {
        .find.status configure -text "Selection does not match the search term."
        return 0
    }
    set before [$w get $start $finish]
    if {![::ide::search::document_matches $before $needle $findMatchCase]} {
        .find.status configure -text "Selection does not match the search term."
        return 0
    }
    if {$before eq $replacement} {
        .find.status configure -text "Match already has replacement text."
        return 0
    }
    $w mark set ideFindReplaceEnd $finish
    $w mark gravity ideFindReplaceEnd right
    try {
        $w edit separator
        $w replace $start $finish $replacement
        $w edit separator
        set endIndex [$w index ideFindReplaceEnd]
    } finally {
        $w mark unset ideFindReplaceEnd
    }
    $w tag remove sel 1.0 end
    if {[$w compare $start < $endIndex]} {$w tag add sel $start $endIndex}
    $w mark set insert $endIndex
    $w see insert
    update_status
    ::ide::syntax_ui::schedule $findTab
    .find.status configure -text "Replaced selected match (unsaved)."
    return 1
}

# Bulk replacement is deliberate, current-buffer-only and one Undo operation.
proc ::ide::ui::find_replace_all {} {
    variable findTab
    variable findNeedle
    variable findMatchCase
    variable findReplacement
    if {![winfo exists .find]} {return 0}
    set tab $findTab
    if {[active] ne $tab || ![winfo exists $tab.text]} {
        .find.status configure -text "Active document changed; reopen Find."
        return 0
    }
    set w $tab.text
    set size [$w count -chars 1.0 end-1c]
    if {$size ne {} && $size > 1048576} {
        .find.status configure -text "Replace All supports up to 1048576 characters."
        return 0
    }
    set needle $findNeedle
    set replacement $findReplacement
    set matchCase $findMatchCase
    set before [$w get 1.0 end-1c]
    if {[catch {::ide::search::document_replace_all $before $needle $replacement $matchCase} result]} {
        .find.status configure -text $result
        return 0
    }
    set after [dict get $result text]
    set count [dict get $result count]
    if {!$count || $before eq $after} {
        .find.status configure -text "No replacement needed."
        return 0
    }
    if {[tk_messageBox -parent .find -type yesno -icon question \
        -message "Replace $count literal matches in [label $tab]? Changes remain unsaved."] ne "yes"} {return 0}
    if {![winfo exists .find] || [active] ne $tab || $findTab ne $tab ||
        ![winfo exists $w] || $findNeedle ne $needle ||
        $findReplacement ne $replacement || $findMatchCase ne $matchCase ||
        [$w get 1.0 end-1c] ne $before} {return 0}
    $w edit separator
    $w replace 1.0 end-1c $after
    $w edit separator
    $w tag remove sel 1.0 end
    update_status
    ::ide::syntax_ui::schedule $tab
    .find.status configure -text "Replaced $count matches (unsaved)."
    return 1
}

proc ::ide::ui::create {{path {}} {doc {}}} {
    variable documents
    variable serial
    variable lineNumbers
    set tab .editor.d[incr serial]
    if {$doc eq {}} {
        set doc [dict create text {} original {} eol "\n" bom 0]
    }
    ttk::frame $tab
    init_editor_font
    ::ide::appearance::text_widget $tab.text -undo 1 -wrap none -font ::ide::ui::EditorFont \
        -yscrollcommand [list ::ide::ui::gutter_scroll $tab] -xscrollcommand [list $tab.x set]
    ttk::scrollbar $tab.y -orient vertical -command [list $tab.text yview]
    ttk::scrollbar $tab.x -orient horizontal -command [list $tab.text xview]
    canvas $tab.gutter -width 1 -highlightthickness 0 -borderwidth 0 -takefocus 0
    grid $tab.gutter -row 0 -column 0 -sticky ns
    grid $tab.text -row 0 -column 1 -sticky nsew
    grid $tab.y -row 0 -column 2 -sticky ns
    grid $tab.x -row 1 -column 1 -sticky ew
    if {!$lineNumbers} {grid remove $tab.gutter}
    grid rowconfigure $tab 0 -weight 1
    grid columnconfigure $tab 1 -weight 1
    bind $tab.gutter <Destroy> "[list ::ide::ui::cancel_gutter $tab]; [list ::ide::ui::gutter_end $tab]"
    bind $tab.gutter <Button-1> "[list ::ide::ui::gutter_begin $tab] %y; break"
    bind $tab.gutter <Shift-Button-1> "[list ::ide::ui::gutter_begin $tab] %y 1; break"
    set findModifier [expr {[tk windowingsystem] eq "aqua" ? "Command" : "Control"}]
    if {[::ide::profile::allows code]} {
        bind $tab.gutter <$findModifier-Button-1> "[list ::ide::ui::gutter_toggle_bookmark $tab] %y; break"
    }
    bind $tab.gutter <B1-Motion> "[list ::ide::ui::gutter_drag $tab] %y; break"
    bind $tab.gutter <ButtonRelease-1> "[list ::ide::ui::gutter_end $tab]; break"
    foreach event {<Configure> <Map>} {
        bind $tab.text $event +[list ::ide::ui::schedule_gutter $tab]
    }
    $tab.text insert 1.0 [dict get $doc text]
    $tab.text edit reset
    $tab.text edit modified 0
    dict set documents $tab [dict remove $doc text]
    dict set documents $tab path $path
    # Override Tk Text's platform-specific editing binding for Ctrl/Cmd+F.
    bind $tab.text <$findModifier-f> {::ide::ui::find_open; break}
    bind $tab.text <$findModifier-Shift-T> {::ide::recent_ui::reopen; break}
    if {[::ide::profile::allows code]} {
        ::ide::indentation_ui::bind_editor $tab
        bind $tab.text <$findModifier-p> {::ide::quickopen_ui::open; break}
        bind $tab.text <$findModifier-Shift-O> {::ide::editors_ui::open; break}
        bind $tab.text <$findModifier-Shift-F> {::ide::open_search::open; break}
        bind $tab.text <$findModifier-Shift-Y> {::ide::editors_ui::previous; break}
        bind $tab.text <$findModifier-F2> {::ide::ui::bookmark_toggle; break}
        bind $tab.text <F2> {::ide::ui::bookmark_jump next; break}
        bind $tab.text <Shift-F2> {::ide::ui::bookmark_jump previous; break}
        bind $tab.text <F4> {::ide::compare_ui::jump_saved next; break}
        bind $tab.text <Shift-F4> {::ide::compare_ui::jump_saved previous; break}
    }
    if {[::ide::profile::allows workspace]} {
        bind $tab.text <$findModifier-Shift-G> {::ide::project_matches::open; break}
    }
    # Keep modifier-specific platform shortcuts (e.g. Alt-F4) native.
    set changeModifiers {Control Alt Meta}
    if {[tk windowingsystem] eq "aqua"} {lappend changeModifiers Command Option}
    foreach modifier $changeModifiers {
        foreach key {F4 Shift-F4} {
            bind $tab.text <$modifier-$key> {# use native class binding}
        }
    }
    foreach {key action} {equal larger plus larger minus smaller 0 reset} {
        bind $tab.text <$findModifier-$key> "[list ::ide::ui::zoom_editor $action]; break"
    }
    .editor add $tab -text [tab_label $tab] -image ::ide::ui::closeImage -compound right
    foreach event {<KeyRelease> <ButtonRelease-1> <<Paste>> <<Cut>> <<Undo>> <<Redo>>} {
        bind $tab.text $event {+after idle ::ide::ui::update_status}
    }
    if {[::ide::profile::allows workspace]} {
        bind $tab.text <Button-3> [list ::ide::vcs_ui::editor_context $tab %X %Y]
    } else {
        bind $tab.text <Button-3> [list ::ide::ui::editing_context $tab %X %Y]
    }
    bind $tab.text <<Modified>> [list ::ide::ui::modified $tab]
    foreach event {<KeyRelease> <<Paste>> <<Cut>> <<Undo>> <<Redo>>} {
        bind $tab.text $event +[list ::ide::syntax_ui::schedule $tab]
    }
    ::ide::appearance::paint $tab
    ::ide::syntax_ui::schedule $tab
    .editor select $tab
    selected
    return $tab
}

proc ::ide::ui::new {} {
    return [create]
}

proc ::ide::ui::find_path {path} {
    variable documents
    dict for {tab doc} $documents {
        set existing [dict get $doc path]
        if {$existing ne {} && $existing eq $path} {return $tab}
    }
    return {}
}

# Shared filters for opening and saving text documents.
proc ::ide::ui::filetypes {} {
    return {
        {{All files} *}
        {{Text files} {.txt .log}}
        {{C and C++} {.c .h .cc .cpp .cxx .c++ .hh .hpp .hxx .h++}}
        {{Tcl/Tk} {.tcl .tk}}
        {Python .py}
        {{Shell scripts} {.sh .csh .bash}}
        {Erlang {.erl .hrl}}
        {{JavaScript and TypeScript} {.js .ts}}
        {{Web files} {.html .htm .css}}
        {Markdown {.md .markdown}}
        {{Configuration and data} {.conf .ini .json .xml .yaml .yml .toml}}
        {Makefiles {.mk Makefile GNUmakefile}}
    }
}
proc ::ide::ui::open_file {{chosen {}}} {
    if {$chosen eq {}} {set chosen [tk_getOpenFile -filetypes [filetypes]]}
    if {$chosen eq {}} {return {}}
    if {[catch {
        set chosen [file normalize $chosen]
        set existing [find_path $chosen]
        if {$existing eq {}} {set doc [::ide::document::read $chosen]}
    } message]} {
        tk_messageBox -icon error -message $message
        return {}
    }
    if {$existing ne {}} {
        .editor select $existing
        selected
        ::ide::recent_ui::forget $chosen
        return $existing
    }
    set tab [create $chosen $doc]
    ::ide::recent_ui::forget $chosen
    return $tab
}

proc ::ide::ui::save {{as 0} {tab {}} {ending {}} {encoding {}}} {
    variable documents
    if {$tab eq {}} {set tab [active]}
    if {![dict exists $documents $tab]} {return 0}
    set doc [dict get $documents $tab]
    set path [dict get $doc path]
    set chosen $path
    if {$as || $chosen eq {}} {
        set options [list -filetypes [filetypes]]
        if {$path ne {}} {
            lappend options -initialdir [file dirname $path] -initialfile [file tail $path]
        }
        set chosen [tk_getSaveFile {*}$options]
    }
    if {$chosen eq {}} {return 0}
    if {[catch {
        if {$ending ne {}} {set doc [::ide::document::with_line_ending $doc $ending]}
        if {$encoding ne {}} {set doc [::ide::document::with_encoding $doc $encoding]}
        set chosen [file normalize $chosen]
        set existing [find_path $chosen]
        if {$existing ne {} && $existing ne $tab} {
            error "This file is already open in another tab"
        }
        set check [expr {$path ne {} && $chosen eq $path}]
        set result [::ide::document::save $chosen [$tab.text get 1.0 end-1c] \
            [dict get $doc eol] [dict get $doc bom] [dict get $doc original] $check]
    } message]} {
        tk_messageBox -icon error -message $message
        return 0
    }
    dict set documents $tab path $chosen
    ::ide::recent_ui::forget $chosen
    dict set documents $tab original $result
    dict set documents $tab eol [dict get $doc eol]
    dict set documents $tab bom [dict get $doc bom]
    ::ide::indentation_ui::source_changed $tab
    ::ide::compare_ui::source_changed $tab
    ::ide::disk_review_ui::source_changed $tab
    ::ide::bookmarks_ui::invalidate $tab
    ::ide::outline_ui::invalidate $tab
    ::ide::whitespace_ui::invalidate $tab
    ::ide::open_replace::source_changed $tab
    $tab.text edit modified 0
    modified $tab
    if {$tab eq [active]} {update_status}
    ::ide::syntax_ui::schedule $tab
    return 1
}

# Save the modified tabs that are open when requested, using the normal
# per-document save path. Stop at the first cancelled or unsuccessful save.
proc ::ide::ui::save_all {} {
    variable documents
    foreach tab [.editor tabs] {
        if {![dict exists $documents $tab] || ![winfo exists $tab.text]} {continue}
        if {![$tab.text edit modified]} {continue}
        if {![save 0 $tab]} {
            if {$tab in [.editor tabs]} {
                .editor select $tab
                selected
            }
            return 0
        }
    }
    return 1
}

proc ::ide::ui::reload {} {
    variable documents
    set tab [active]
    if {![dict exists $documents $tab]} {return 0}
    set doc [dict get $documents $tab]
    if {[dict get $doc path] eq {}} {return 0}
    set w $tab.text
    if {[$w edit modified]} {
        set before [$w get 1.0 end-1c]
        if {[tk_messageBox -parent . -type yesno -icon warning \
                -message "Discard unsaved changes to [label $tab] and reload from disk?"] ne "yes"} {return 0}
        if {[active] ne $tab || ![dict exists $documents $tab] ||
            [dict get $documents $tab] ne $doc || [$w get 1.0 end-1c] ne $before} {return 0}
    }
    # Decode the entire replacement successfully before discarding anything.
    if {[catch {::ide::document::reload $doc} fresh]} {
        tk_messageBox -parent . -icon error -message $fresh
        return 0
    }
    set cursor [$w index insert]
    # A successful disk reload replaces the document identity of all anchors.
    ::ide::navigation_ui::forget $tab
    bookmark_clear_widget $w
    $w delete 1.0 end
    $w insert 1.0 [dict get $fresh text]
    $w tag remove sel 1.0 end
    if {[$w compare $cursor > end-1c]} {set cursor end-1c}
    $w mark set insert $cursor
    $w see insert
    $w edit reset
    $w edit modified 0
    dict set documents $tab [dict remove $fresh text]
    ::ide::indentation_ui::source_changed $tab
    ::ide::compare_ui::source_changed $tab
    ::ide::disk_review_ui::source_changed $tab
    ::ide::bookmarks_ui::invalidate $tab
    ::ide::outline_ui::invalidate $tab
    ::ide::whitespace_ui::invalidate $tab
    ::ide::open_replace::source_changed $tab
    modified $tab
    update_status
    ::ide::syntax_ui::schedule $tab
    return 1
}

proc ::ide::ui::may_discard {tab} {
    if {![$tab.text edit modified]} {return 1}
    set choice [tk_messageBox -type yesnocancel -icon question \
        -message "Save changes to [label $tab] before continuing?"]
    if {$choice eq "yes"} {return [save 0 $tab]}
    return [expr {$choice eq "no"}]
}

# Remove only an already-approved editor. The caller handles selection
# and creation of a replacement blank tab after the entire operation.
proc ::ide::ui::forget_approved_tab {tab} {
    variable pinned
    variable documents
    ::ide::recent_ui::remember [dict get $documents $tab path] [$tab.text index insert]
    ::ide::navigation_ui::forget $tab
    ::ide::compare_ui::source_changed $tab 1
    ::ide::disk_review_ui::source_changed $tab
    ::ide::bookmarks_ui::invalidate $tab
    ::ide::outline_ui::invalidate $tab
    ::ide::whitespace_ui::invalidate $tab
    ::ide::open_replace::source_changed $tab
    cancel_gutter $tab
    ::ide::indentation_ui::forget $tab
    dict unset documents $tab
    .editor forget $tab
    set pinned [::ide::view::tab_pins [.editor tabs] $pinned]
    destroy $tab
}

proc ::ide::ui::close_cancelled {tab {changed 0}} {
    if {$tab in [.editor tabs]} {
        .editor select $tab
        selected
        if {$changed} {.status configure -text "Document changed while closing; review changes."}
    }
    return 0
}
# Preflight every target before destroying any editor. A cancelled save or
# discard prompt leaves the entire set of tabs open. Successful saves that
# happened during preflight remain on disk.
proc ::ide::ui::close_pin_conflict {tabs} {
    variable pinned
    set tab [::ide::view::tab_pin_conflict $tabs $pinned]
    if {$tab eq {}} {return 0}
    close_cancelled $tab
    .status configure -text "Tab became pinned while closing; review again."
    return 1
}

proc ::ide::ui::saved_clean_tab {tab} {
    variable documents
    if {![dict exists $documents $tab] || ![winfo exists $tab.text]} {return 0}
    set doc [dict get $documents $tab]
    if {![dict exists $doc path] || [dict get $doc path] eq {} || [$tab.text edit modified]} {return 0}
    return [::ide::view::tab_saved_clean $doc 0 [$tab.text get 1.0 end-1c]]
}
proc ::ide::ui::close_batch {tabs {fallback {}} {preservePins 0} {savedOnly 0}} {
    variable documents
    set original [active]
    set approvals {}
    foreach tab $tabs {
        if {$preservePins && [close_pin_conflict $tabs]} {return 0}
        if {![dict exists $documents $tab]} {return [close_cancelled $tab]}
        set w $tab.text
        set dirty [$w edit modified]
        set before {}
        if {$dirty} {set before [$w get 1.0 end-1c]}
        if {$savedOnly} {
            if {![saved_clean_tab $tab]} {return [close_cancelled $tab 1]}
        } elseif {![may_discard $tab]} {return [close_cancelled $tab]}
        if {$preservePins && [close_pin_conflict $tabs]} {return 0}
        if {![dict exists $documents $tab] || ![winfo exists $w]} {return 0}
        set approvedDirty [$w edit modified]
        if {$approvedDirty && (!$dirty || [$w get 1.0 end-1c] ne $before)} {
            return [close_cancelled $tab 1]
        }
        if {!$approvedDirty} {set before {}}
        dict set approvals $tab [list $approvedDirty $before]
    }
    # A nested dialog may process events. Do not discard edits that were
    # not covered by the successful save or explicit discard decision.
    foreach tab $tabs {
        if {![dict exists $documents $tab] || $tab ni [.editor tabs]} {return 0}
        if {$savedOnly && ![saved_clean_tab $tab]} {return [close_cancelled $tab 1]}
        lassign [dict get $approvals $tab] dirty text
        set w $tab.text
        if {[$w edit modified] != $dirty || ($dirty && [$w get 1.0 end-1c] ne $text)} {
            return [close_cancelled $tab 1]
        }
    }
    if {$preservePins && [close_pin_conflict $tabs]} {return 0}
    foreach tab $tabs {forget_approved_tab $tab}
    set remaining [.editor tabs]
    if {![llength $remaining]} {
        new
    } elseif {$original in $remaining} {
        .editor select $original
    } elseif {$fallback in $remaining} {
        .editor select $fallback
    }
    selected
    return 1
}

proc ::ide::ui::close {{tab {}}} {
    if {$tab eq {}} {set tab [active]}
    return [close_batch [list $tab]]
}

proc ::ide::ui::quit {} {
    if {[::ide::profile::allows workspace] && [::ide::process::running]} {
        tk_messageBox -message "Stop active tasks and terminal sessions before quitting."
        return 0
    }
    # Do not destroy any tab until every dirty document has been considered.
    if {[::ide::profile::allows workspace] && ![::ide::designer_ui::may_close]} {return 0}
    foreach tab [.editor tabs] {
        if {![may_discard $tab]} {return 0}
    }
    ::ide::recovery_ui::stop
    destroy .
    return 1
}

proc ::ide::ui::scale_tree {} {
    set face [ttk::style lookup Treeview -font]
    if {$face eq {}} {set face TkDefaultFont}
    set padding [expr {max(4, round(4 * [tk scaling]))}]
    set height [expr {[font metrics $face -linespace] + $padding}]
    # Style changes can themselves emit ThemeChanged. Avoid a feedback loop.
    if {[ttk::style lookup Treeview -rowheight] ne $height} {
        ttk::style configure Treeview -rowheight $height
    }
}

proc ::ide::ui::tab_at {x y} {
    if {$x < 0 || $y < 0 || $x >= [winfo width .editor] || $y >= [winfo height .editor]} {return {}}
    # Tk may return a successful empty index for off-tab coordinates.
    # An empty lindex index selects the whole list, not an empty element.
    if {[catch {.editor index @$x,$y} i] || ![string is integer -strict $i]} {return {}}
    set tabs [.editor tabs]
    if {$i < 0 || $i >= [llength $tabs]} {return {}}
    return [lindex $tabs $i]
}
# Compound notebook labels expose a label element rather than a separate
# image element on some Tk themes. Locate the right edge of that label.
proc ::ide::ui::tab_close_hit {tab x y} {
    if {$tab eq {} || [tab_is_pinned $tab]} {return 0}
    set element [.editor identify $x $y]
    if {[string match *image* $element]} {return 1}
    if {![string match *label* $element]} {return 0}
    set right $x
    set limit [winfo width .editor]
    while {$right+1 < $limit && [tab_at [expr {$right+1}] $y] eq $tab &&
           [.editor identify [expr {$right+1}] $y] eq $element} {
        incr right
    }
    return [expr {$right-$x < [image width ::ide::ui::closeImage]}]
}
proc ::ide::ui::tab_press {x y} {
    variable dragTab [tab_at $x $y]
    if {[tab_close_hit $dragTab $x $y]} {
        set tab $dragTab
        set dragTab {}
        close $tab
        return -code break
    }
}
proc ::ide::ui::tab_drag {x y} {
    variable dragTab
    variable pinned
    if {![info exists dragTab] || $dragTab eq {} || $dragTab ni [.editor tabs]} {return}
    set target [tab_at $x $y]
    .editor configure -cursor [expr {[::ide::view::tab_drag_allowed [.editor tabs] $pinned $dragTab $target] ? "hand2" : ""}]
}
proc ::ide::ui::tab_release {x y} {
    variable dragTab
    variable pinned
    .editor configure -cursor {}
    if {![info exists dragTab]} {return}
    set source $dragTab
    set dragTab {}
    set target [tab_at $x $y]
    if {[::ide::view::tab_drag_allowed [.editor tabs] $pinned $source $target]} {
        .editor insert [.editor index $target] $source
        .editor select $source
    }
}
proc ::ide::ui::tab_middle {x y} {
    set tab [tab_at $x $y]
    if {[tab_is_pinned $tab]} {.status configure -text "Pinned tab; use explicit Close Tab or Unpin."; return 0}
    if {$tab ne {}} {close $tab}
}
proc ::ide::ui::tab_close_others {tab} {
    variable pinned
    if {$tab ni [.editor tabs]} {return 0}
    return [close_batch [::ide::view::tab_close_targets [.editor tabs] $pinned others $tab] $tab 1]
}
proc ::ide::ui::tab_close_right {tab} {
    variable pinned
    if {$tab ni [.editor tabs]} {return 0}
    return [close_batch [::ide::view::tab_close_targets [.editor tabs] $pinned right $tab] $tab 1]
}
proc ::ide::ui::close_unpinned {} {
    variable pinned
    set targets [::ide::view::tab_close_targets [.editor tabs] $pinned unpinned]
    if {![llength $targets]} {.status configure -text "All open tabs are pinned."; return 0}
    return [close_batch $targets {} 1]
}
proc ::ide::ui::close_saved_unpinned {} {
    variable pinned
    set targets {}
    foreach tab [::ide::view::tab_close_targets [.editor tabs] $pinned unpinned] {
        if {[saved_clean_tab $tab]} {lappend targets $tab}
    }
    if {![llength $targets]} {
        .status configure -text "No saved unpinned tabs to close."
        return 0
    }
    return [close_batch $targets {} 1 1]
}
proc ::ide::ui::close_all {} {
    return [close_batch [.editor tabs]]
}
proc ::ide::ui::build_tab_menu {tab} {
    if {$tab ni [.editor tabs]} {return {}}
    if {[winfo exists .tabmenu]} {destroy .tabmenu}
    ::ide::appearance::menu_widget .tabmenu -tearoff 0
    .tabmenu add command -label Close -command [list ::ide::ui::close $tab]
    .tabmenu add command -label "Close Others" -command [list ::ide::ui::tab_close_others $tab]
    .tabmenu add command -label "Close Tabs to the Right" -command [list ::ide::ui::tab_close_right $tab]
    if {[::ide::profile::allows code]} {
        .tabmenu add command -label [expr {[tab_is_pinned $tab] ? "Unpin Tab" : "Pin Tab"}] -command [list ::ide::ui::tab_pin_toggle $tab]
        .tabmenu add command -label "Close Unpinned Tabs" -command ::ide::ui::close_unpinned
        .tabmenu add command -label "Close Saved Unpinned Tabs" -command ::ide::ui::close_saved_unpinned
    }
    if {[::ide::profile::allows workspace] && [dict exists $::ide::ui::documents $tab path]} {
        ::ide::vcs_ui::add_context .tabmenu [dict get $::ide::ui::documents $tab path]
    }
    return .tabmenu
}
proc ::ide::ui::tab_menu {x y X Y} {
    set menu [build_tab_menu [tab_at $x $y]]
    if {$menu ne {}} {tk_popup $menu $X $Y}
}
proc ::ide::ui::editing_event {event} {
    if {$event ni {Undo Redo Cut Copy Paste}} {error "Unknown editing operation"}
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {return 0}
    focus $tab.text
    event generate $tab.text <<$event>>
    return 1
}
proc ::ide::ui::editing_context {tab x y} {
    if {$tab ni [.editor tabs]} {return}
    .editor select $tab
    if {[winfo exists .editingmenu]} {destroy .editingmenu}
    ::ide::appearance::menu_widget .editingmenu -tearoff 0
    foreach action {Undo Redo Cut Copy Paste} {
        .editingmenu add command -label $action -command [list ::ide::ui::editing_event $action]
    }
    .editingmenu add command -label "Select All" -command ::ide::ui::select_all
    .editingmenu add command -label "Find / Replace" -command ::ide::ui::find_open
    tk_popup .editingmenu $x $y
}
proc ::ide::ui::start {} {
    variable lineNumbers
    set code [::ide::profile::allows code]
    set folders [::ide::profile::allows folders]
    set full [::ide::profile::allows workspace]
    if {[::ide::profile::name] eq "editor"} {set lineNumbers 1}
    scale_tree
    bind . <<ThemeChanged>> {+::ide::ui::scale_tree}
    wm geometry . 900x600
    wm protocol . WM_DELETE_WINDOW ::ide::ui::quit
    ::ide::appearance::menu_widget .menubar
    . configure -menu .menubar
    set modifier [expr {[tk windowingsystem] eq "aqua" ? "Command" : "Control"}]
    set accel [expr {$modifier eq "Command" ? "Cmd+G" : "Ctrl+G"}]
    ::ide::appearance::menu_widget .menubar.file -tearoff 0
    .menubar add cascade -label File -menu .menubar.file
    .menubar.file add command -label New -command ::ide::ui::new
    .menubar.file add command -label Open -command ::ide::ui::open_file
    if {$full} {
        ::ide::appearance::menu_widget .menubar.file.newform -tearoff 0
        .menubar.file add cascade -label "New Form" -menu .menubar.file.newform
        foreach {target label} {gui GUI tui TUI web Web} {
            .menubar.file.newform add command -label $label -command [list ::ide::designer_ui::new $target]
        }
        .menubar.file add command -label "Open Form" -command ::ide::designer_ui::open
    }
    if {$folders} {.menubar.file add command -label "Open Folder" -command ::ide::files::choose}
    .menubar.file add command -label Save -command ::ide::ui::save
    .menubar.file add command -label "Save As" -command {::ide::ui::save 1}
    .menubar.file add command -label "Save All" -command ::ide::ui::save_all
    ::ide::appearance::menu_widget .menubar.file.saveformat -tearoff 0
    .menubar.file add cascade -label "Save with Line Endings" -menu .menubar.file.saveformat
    foreach ending {LF CRLF CR} {
        .menubar.file.saveformat add command -label $ending -command [list ::ide::ui::save 0 {} $ending]
    }
    ::ide::appearance::menu_widget .menubar.file.saveencoding -tearoff 0
    .menubar.file add cascade -label "Save with Encoding" -menu .menubar.file.saveencoding
    foreach {label encoding} {{UTF-8 (without BOM)} UTF-8 {UTF-8 with BOM} {UTF-8 BOM}} {
        .menubar.file.saveencoding add command -label $label -command [list ::ide::ui::save 0 {} {} $encoding]
    }
    .menubar.file.saveencoding add separator
    foreach {label encoding} {{Save As UTF-8 (without BOM)} UTF-8 {Save As UTF-8 with BOM} {UTF-8 BOM}} {
        .menubar.file.saveencoding add command -label $label -command [list ::ide::ui::save 1 {} {} $encoding]
    }
    .menubar.file add command -label "Reload from Disk" -command ::ide::ui::reload -state disabled
    if {$code} {
        .menubar.file add command -label "Compare with Saved Snapshot" -command ::ide::compare_ui::open -state disabled
        .menubar.file add command -label "Compare with Current Disk" -command {::ide::compare_ui::open disk} -state disabled
        .menubar.file add command -label "Review Open File Changes" -command ::ide::disk_review_ui::open
    }
    .menubar.file add command -label "Close Tab" -command ::ide::ui::close
    .menubar.file add command -label "Close All Tabs" -command ::ide::ui::close_all
    if {$code} {
        .menubar.file add command -label "Pin / Unpin Current Tab" -command ::ide::ui::tab_pin_toggle
        .menubar.file add command -label "Close Unpinned Tabs" -command ::ide::ui::close_unpinned
        .menubar.file add command -label "Close Saved Unpinned Tabs" -command ::ide::ui::close_saved_unpinned
    }
    .menubar.file add command -label "Enable Recovery Autosave" -command ::ide::recovery_ui::start
    .menubar.file add command -label "Stop Recovery Autosave" -command ::ide::recovery_ui::stop
    .menubar.file add command -label "Restore Recovery File" -command ::ide::recovery_ui::restore
    .menubar.file add separator
    set recentAccel [expr {$modifier eq "Command" ? "Cmd+Shift+T" : "Ctrl+Shift+T"}]
    .menubar.file add command -label "Reopen Last Closed File" -accelerator $recentAccel -command ::ide::recent_ui::reopen -state disabled
    ::ide::appearance::menu_widget .menubar.file.recent -tearoff 0
    .menubar.file add cascade -label "Recently Closed Files" -menu .menubar.file.recent -state disabled
    ::ide::recent_ui::sync
    .menubar.file add separator
    .menubar.file add command -label Exit -command ::ide::ui::quit
    ::ide::appearance::menu_widget .menubar.edit -tearoff 0
    .menubar add cascade -label Edit -menu .menubar.edit
    set accelPrefix [expr {$modifier eq "Command" ? "Cmd" : "Ctrl"}]
    if {$code} {
        .menubar.edit add command -label "Indent Lines" -accelerator "$accelPrefix+\]" -command {::ide::ui::indent_lines indent}
        .menubar.edit add command -label "Outdent Lines" -accelerator "$accelPrefix+\[" -command {::ide::ui::indent_lines outdent}
    }
    .menubar.edit add command -label "Find in Current Document" -accelerator "$accelPrefix+F" -command ::ide::ui::find_open
    .menubar.edit add command -label "Select All" -command ::ide::ui::select_all
    foreach operation {Undo Redo Cut Copy Paste} {
        .menubar.edit add command -label $operation -command [list ::ide::ui::editing_event $operation]
    }
    if {!$code} {.menubar.edit add command -label "Go to Line" -accelerator $accel -command ::ide::ui::goto_open}
    if {$code} {
        .menubar.edit add command -label "Select Current Word" -command ::ide::ui::select_current_word
        .menubar.edit add command -label "Select Current Line" -command ::ide::ui::select_current_line
        .menubar.edit add command -label "Select Current Paragraph" -command ::ide::ui::select_current_paragraph
        .menubar.edit add command -label "Duplicate Current Line" -command ::ide::ui::duplicate_line
        .menubar.edit add command -label "Duplicate Selection" -command ::ide::ui::duplicate_selection
        .menubar.edit add command -label "Move Current Line Up" -command {::ide::ui::move_line up}
        .menubar.edit add command -label "Move Current Line Down" -command {::ide::ui::move_line down}
        .menubar.edit add command -label "Join Lines" -command ::ide::ui::join_lines
        .menubar.edit add command -label "Sort Selected Lines Ascending" -command {::ide::ui::sort_selected_lines ascending}
        .menubar.edit add command -label "Sort Selected Lines Descending" -command {::ide::ui::sort_selected_lines descending}
        .menubar.edit add command -label "Remove Duplicate Selected Lines" -command ::ide::ui::unique_selected_lines
        .menubar.edit add command -label "Delete Current Line" -command ::ide::ui::delete_line
        .menubar.edit add command -label "Toggle Line Comments" -command ::ide::ui::toggle_line_comments
        .menubar.edit add command -label "Uppercase Selection" -command {::ide::ui::change_selection_case upper}
        .menubar.edit add command -label "Lowercase Selection" -command {::ide::ui::change_selection_case lower}
        .menubar.edit add separator
        .menubar.edit add command -label "Trim Trailing Whitespace" -command {::ide::ui::format_document trim}
        .menubar.edit add command -label "Trim Trailing Whitespace in Selected Lines" -command ::ide::ui::trim_selected_lines
        .menubar.edit add command -label "Expand Leading Tabs (4 Spaces)" -command ::ide::ui::expand_indentation_tabs
        .menubar.edit add command -label "Compress Leading Indentation (4 Columns)" -command ::ide::ui::compress_indentation_tabs
        .menubar.edit add command -label "Ensure Final Newline" -command {::ide::ui::format_document final_newline}
        .menubar.edit add separator
        .menubar.edit add command -label "Move Selected Lines Up" -command {::ide::ui::edit_selected_block up}
        .menubar.edit add command -label "Move Selected Lines Down" -command {::ide::ui::edit_selected_block down}
        .menubar.edit add command -label "Duplicate Selected Lines" -command {::ide::ui::edit_selected_block duplicate}
        .menubar.edit add command -label "Select Enclosing Delimiters" -command ::ide::delimiters_ui::select
        ::ide::indentation_ui::menu
    }
    if {$code} {
        ::ide::appearance::menu_widget .menubar.navigate -tearoff 0
        .menubar add cascade -label Navigate -menu .menubar.navigate
        .menubar.navigate add command -label "Navigation Back" -command {::ide::navigation_ui::move back} -state disabled
        .menubar.navigate add command -label "Navigation Forward" -command {::ide::navigation_ui::move forward} -state disabled
        .menubar.navigate add command -label "Clear Navigation History" -command ::ide::navigation_ui::clear -state disabled
        .menubar.navigate add separator
        ::ide::navigation_ui::sync
        .menubar.navigate add command -label "Go to Line" -accelerator $accel -command ::ide::ui::goto_open
        .menubar.navigate add command -label "Quick Open" -accelerator "$accelPrefix+P" -command ::ide::quickopen_ui::open
        .menubar.navigate add command -label "Open Editors" -accelerator "$accelPrefix+Shift+O" -command ::ide::editors_ui::open
        .menubar.navigate add command -label "Find in Open Editors" -accelerator "$accelPrefix+Shift+F" -command ::ide::open_search::open
        if {$full} {.menubar.navigate add command -label "Find Matches in Project" -accelerator "$accelPrefix+Shift+G" -command ::ide::project_matches::open}
        .menubar.navigate add command -label "Previous Active Editor" -accelerator "$accelPrefix+Shift+Y" -command ::ide::editors_ui::previous
        .menubar.navigate add command -label [expr {$full ? "Reveal in Project Tree" : "Reveal in Folder Tree"}] -accelerator "$accelPrefix+Shift+E" -command ::ide::ui::reveal_active
        .menubar.navigate add separator
        ::ide::appearance::menu_widget .menubar.navigate.bookmarks -tearoff 0
        .menubar.navigate add cascade -label Bookmarks -menu .menubar.navigate.bookmarks
        .menubar.navigate.bookmarks add command -label "Toggle Bookmark" -accelerator "$accelPrefix+F2" -command ::ide::ui::bookmark_toggle
        .menubar.navigate.bookmarks add command -label "Next Bookmark" -accelerator F2 -command {::ide::ui::bookmark_jump next}
        .menubar.navigate.bookmarks add command -label "Previous Bookmark" -accelerator Shift+F2 -command {::ide::ui::bookmark_jump previous}
        .menubar.navigate.bookmarks add command -label "Clear Bookmarks in Tab" -command ::ide::ui::bookmark_clear
        .menubar.navigate.bookmarks add separator
        .menubar.navigate.bookmarks add command -label "Show All Open Bookmarks" -command ::ide::bookmarks_ui::open
        .menubar.navigate add command -label "Go to Matching Delimiter" -command ::ide::delimiters_ui::go
        .menubar.navigate add command -label "Document Outline" -command ::ide::outline_ui::open
        if {$full} {.menubar.navigate add command -label "Project Symbols" -command ::ide::project_symbols::open}
        .menubar.navigate add command -label "Next Saved Change" -accelerator F4 -command {::ide::compare_ui::jump_saved next}
        .menubar.navigate add command -label "Previous Saved Change" -accelerator Shift+F4 -command {::ide::compare_ui::jump_saved previous}
    }
    if {$full} {
        ::ide::appearance::menu_widget .menubar.project -tearoff 0
        .menubar add cascade -label Project -menu .menubar.project
        .menubar.project add command -label "New Project" -command ::ide::project_ui::new
        .menubar.project add command -label "Open Project" -command ::ide::project_ui::open
        .menubar.project add command -label "New File in Tree Directory" -command {::ide::files::creation_open file}
        .menubar.project add command -label "New Folder in Tree Directory" -command {::ide::files::creation_open directory}
        .menubar.project add command -label "Close Project" -command ::ide::project_ui::close
        .menubar.project add command -label "Repository Information" -command ::ide::project_ui::repository_info
        .menubar.project add command -label "Version Control" -command ::ide::vcs_ui::open
        ::ide::appearance::menu_widget .menubar.vcs -tearoff 0 -postcommand ::ide::vcs_ui::menu_update
        .menubar add cascade -label VCS -menu .menubar.vcs
        .menubar.vcs add command -label "Open Version Control" -command ::ide::vcs_ui::open
        foreach {action label} {citool {Commit tool} difftool {Diff tool} revtool {Revision history} csettool Changesets branches {Branch manager} blame Blame fm3tool {Merge tool}} {
            .menubar.vcs add command -label $label -command [list ::ide::vcs_ui::open {} $action]
        }
        .menubar.project add command -label "Save Workspace Layout" -command ::ide::session_ui::save
        .menubar.project add command -label "Open Workspace Layout" -command ::ide::session_ui::restore
        .menubar.project add command -label "Search and Replace" -command ::ide::search_ui::open
        .menubar.project add command -label "Build Settings" -command ::ide::tasks_ui::open
        .menubar.project add command -label "Build Diagnostics" -command ::ide::diagnostics_ui::open
        .menubar.project add command -label "Terminal" -command ::ide::terminal::open
        if {$::ide::ai_enabled} {
            .menubar add command -label "AI Chat" -command ::ide::chat::open
        }
    } elseif {$folders} {
        ::ide::appearance::menu_widget .menubar.tools -tearoff 0
        .menubar add cascade -label Tools -menu .menubar.tools
        .menubar.tools add command -label "New File in Folder" -command {::ide::files::creation_open file}
        .menubar.tools add command -label "New Folder" -command {::ide::files::creation_open directory}
        .menubar.tools add command -label "Search and Replace in Folder" -command ::ide::search_ui::open
    }
    ::ide::appearance::menu_widget .menubar.view -tearoff 0
    .menubar add cascade -label View -menu .menubar.view
    .menubar.view add checkbutton -label "Word Wrap" -variable ::ide::ui::wordWrap -command ::ide::ui::apply_word_wrap
    .menubar.view add checkbutton -label "Line Numbers" -variable ::ide::ui::lineNumbers -command ::ide::ui::apply_line_numbers
    .menubar.view add command -label "Document Statistics" -command ::ide::ui::document_statistics
    if {$code} {.menubar.view add command -label "Review Whitespace" -command ::ide::whitespace_ui::open}
    .menubar.view add separator
    .menubar.view add command -label "Larger Editor Text" -accelerator "$accelPrefix++" -command {::ide::ui::zoom_editor larger}
    .menubar.view add command -label "Smaller Editor Text" -accelerator "$accelPrefix+-" -command {::ide::ui::zoom_editor smaller}
    .menubar.view add command -label "Reset Editor Text Size" -accelerator "$accelPrefix+0" -command {::ide::ui::zoom_editor reset}
    ::ide::appearance::menu_widget .menubar.appearance -tearoff 0
    .menubar add cascade -label Appearance -menu .menubar.appearance
    foreach name [dict keys $::ide::appearance::palettes] {
        .menubar.appearance add radiobutton -label $name -variable ::ide::appearance::current -value $name -command [list ::ide::appearance::apply $name]
    }
    ttk::frame .toolbar -padding {6 4}
    set toolbar [list new New ::ide::ui::new open Open \
        [expr {$full ? "::ide::files::choose" : "::ide::ui::open_file"}] save Save ::ide::ui::save]
    if {$full} {
        lappend toolbar {*}{build Build {::ide::tasks_ui::launch build}
            clean Clean {::ide::tasks_ui::launch clean}
            run Run {::ide::tasks_ui::launch run}
            stop Stop {::ide::process::stop $::ide::tasks_ui::active}
            settings Settings ::ide::tasks_ui::open}
    } else {
        lappend toolbar find Find ::ide::ui::find_open
    }
    foreach {id label command} $toolbar {
        ttk::button .toolbar.$id -text $label -command $command
        pack .toolbar.$id -side left -padx 2
    }
    pack .toolbar -side top -fill x
    if {$full} {::ide::tasks_ui::panel}
    ttk::panedwindow .workspace -orient horizontal
    image create photo ::ide::ui::closeImage -width 12 -height 12
    set ink [ttk::style lookup TNotebook.Tab -foreground]
    if {$ink eq {} || [catch {winfo rgb . $ink} rgb]} {
        set rgb {0 0 0}
    }
    set ink [format #%02x%02x%02x {*}[lmap c $rgb {expr {$c >> 8}}]]
    for {set i 3} {$i < 9} {incr i} {
        ::ide::ui::closeImage put $ink -to $i $i
        ::ide::ui::closeImage put $ink -to $i [expr {11-$i}]
    }
    ttk::notebook .editor
    ttk::style configure Editor.TNotebook.Tab -padding {8 4}
    .editor configure -style Editor.TNotebook
    if {$folders} {
        ::ide::files::start
        .workspace add .files -weight 0
    }
    .workspace add .editor -weight 1
    ttk::label .status -anchor e -padding {6 3}
    pack .status -side bottom -fill x
    if {$full} {ttk::label .vcsindicator -anchor w -padding {6 3}}
    pack .workspace -fill both -expand 1
    if {$full} {bind . <F7> {::ide::tasks_ui::launch build; break}}
    bind .editor <<NotebookTabChanged>> ::ide::ui::selected
    bind .editor <ButtonPress-1> {::ide::ui::tab_press %x %y}
    bind .editor <B1-Motion> {::ide::ui::tab_drag %x %y}
    bind .editor <ButtonRelease-1> {::ide::ui::tab_release %x %y}
    bind .editor <Button-2> {::ide::ui::tab_middle %x %y; break}
    bind .editor <Button-3> {::ide::ui::tab_menu %x %y %X %Y; break}
    ttk::notebook::enableTraversal .editor
    foreach {key command} {n ::ide::ui::new o ::ide::ui::open_file s ::ide::ui::save w ::ide::ui::close g ::ide::ui::goto_open f ::ide::ui::find_open} {
        bind . <$modifier-$key> "$command; break"
    }
    bind . <$modifier-Shift-S> {::ide::ui::save 1; break}
    bind . <$modifier-Shift-T> {::ide::recent_ui::reopen; break}
    if {$code} {
        bind . <$modifier-p> {::ide::quickopen_ui::open; break}
        bind . <$modifier-bracketright> {::ide::ui::indent_lines indent; break}
        bind . <$modifier-bracketleft> {::ide::ui::indent_lines outdent; break}
        bind . <$modifier-Shift-E> {::ide::ui::reveal_active; break}
        bind . <$modifier-Shift-O> {::ide::editors_ui::open; break}
        bind . <$modifier-Shift-F> {::ide::open_search::open; break}
        bind . <$modifier-Shift-Y> {::ide::editors_ui::previous; break}
    }
    if {$full} {bind . <$modifier-Shift-G> {::ide::project_matches::open; break}}
    foreach path $::ide::startup_files {open_file $path}
    if {![llength [.editor tabs]]} {new}
    bind . <Destroy> +[list ::ide::appearance::window_destroyed %W]
    bind . <Configure> +[list ::ide::appearance::refresh_icons %W]
    bind . <FocusIn> +[list ::ide::appearance::refresh_icons %W]
    ::ide::appearance::apply $::ide::appearance::current
}

# Read-only statistics of the explicit live editor/selection snapshot.
proc ::ide::ui::document_statistics {} {
    if {[winfo exists .documentstats]} {
        refresh_document_statistics
        raise .documentstats
        return
    }
    ::ide::appearance::toplevel_widget .documentstats
    wm title .documentstats "Document Statistics"
    wm transient .documentstats .
    ttk::label .documentstats.source -text {}
    ttk::treeview .documentstats.rows -columns {metric document selection} -show headings -height 8
    foreach {id label width} {metric Metric 235 document Document 105 selection Selection 105} {
        .documentstats.rows heading $id -text $label
        .documentstats.rows column $id -width $width -stretch [expr {$id eq "metric"}]
    }
    ttk::label .documentstats.status -text {} -wraplength 440
    ttk::button .documentstats.refresh -text "Refresh Current Editor" -command ::ide::ui::refresh_document_statistics
    ttk::button .documentstats.close -text Close -command {destroy .documentstats}
    grid .documentstats.source -row 0 -column 0 -columnspan 2 -sticky ew -padx 8
    grid .documentstats.rows -row 1 -column 0 -columnspan 2 -sticky nsew
    grid .documentstats.status -row 2 -column 0 -columnspan 2 -sticky ew -padx 8
    grid .documentstats.refresh -row 3 -column 0 -sticky ew -padx 3
    grid .documentstats.close -row 3 -column 1 -sticky ew -padx 3
    grid rowconfigure .documentstats 1 -weight 1
    foreach i {0 1} {grid columnconfigure .documentstats $i -weight 1}
    bind .documentstats <Escape> {destroy .documentstats; break}
    refresh_document_statistics
}
proc ::ide::ui::refresh_document_statistics {} {
    if {![winfo exists .documentstats.rows]} {return 0}
    set t .documentstats.rows
    $t delete [$t children {}]
    set tab [active]
    if {$tab eq {} || ![winfo exists $tab.text]} {
        .documentstats.source configure -text {}
        .documentstats.status configure -text "No current editor."
        return 0
    }
    set w $tab.text
    .documentstats.source configure -text [label $tab]
    set count [$w count -chars 1.0 end-1c]
    if {$count ne {} && $count > 262144} {
        .documentstats.status configure -text "Statistics are limited to 262,144 characters."
        return 0
    }
    set doc [::ide::view::document_statistics [$w get 1.0 end-1c]]
    set sel {}
    set range [$w tag ranges sel]
    if {[llength $range] == 2} {
        set sel [::ide::view::document_statistics [$w get {*}$range]]
    }
    foreach {key name} {characters Characters utf8 {Normalized UTF-8 bytes} lines {Logical lines} blank {Blank lines (space/tab)} trailing {Lines with trailing space/tab} longest {Longest line (characters)} words {Whitespace-separated tokens} final_newline {Ends in newline}} {
        set value [dict get $doc $key]
        set selected {}
        if {$sel ne {}} {set selected [dict get $sel $key]}
        if {$key eq "final_newline"} {
            set value [expr {$value ? "Yes" : "No"}]
            if {$selected ne {}} {set selected [expr {$selected ? "Yes" : "No"}]}
        }
        $t insert {} end -values [list $name $value $selected]
    }
    .documentstats.status configure -text "Live snapshot; refresh after edits, tab or selection changes. UTF-8 byte count excludes BOM and disk line-ending conversion."
    return 1
}
