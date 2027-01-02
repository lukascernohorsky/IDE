# SPDX-License-Identifier: Apache-2.0
# A literal model editor; preview is an explicit separate snapshot.
namespace eval ::ide::designer_ui {
    variable state {}
    variable exported {}
    variable selection {}
    variable widgetType {}
    variable widgetId {}
    variable parentId {}
    variable rank end
    variable field properties
    variable key text
    variable value {}
    variable status {}
}
proc ::ide::designer_ui::may_close {} {
    variable state
    if {![winfo exists .designer] || ![::ide::designer_editor::dirty $state]} {return 1}
    expr {[tk_messageBox -parent .designer -type yesno -icon warning -message "Discard unsaved form changes?"] eq "yes"}
}
proc ::ide::designer_ui::close {} {
    if {![may_close]} {return 0}
    ::ide::designer_preview::clear
    destroy .designer
    variable state {}
    variable exported {}
    return 1
}
proc ::ide::designer_ui::new {target} {
    if {![may_close]} {return}
    present [::ide::designer_editor::new $target]
}
proc ::ide::designer_ui::open {} {
    set path [tk_getOpenFile -filetypes {{{IDE form} {.ideui}}}]
    if {$path eq {}} {return}
    if {[catch {::ide::designer_editor::open $path} next]} {
        tk_messageBox -icon error -message $next
        return
    }
    if {![may_close]} {return}
    present $next
}
proc ::ide::designer_ui::present {next} {
    variable exported {}
    ::ide::designer_preview::clear
    variable state $next
    variable selection [dict get $next model root]
    variable field properties
    variable key text
    variable value {}
    variable widgetId {}
    variable rank end
    if {![winfo exists .designer]} {build}
    refresh
    raise .designer
}
proc ::ide::designer_ui::build {} {
    ::ide::appearance::toplevel_widget .designer
    wm protocol .designer WM_DELETE_WINDOW ::ide::designer_ui::close
    ttk::frame .designer.tools
    foreach {id label cmd} {
        undo Undo {::ide::designer_ui::history undo}
        redo Redo {::ide::designer_ui::history redo}
        save Save {::ide::designer_ui::save 0}
        saveas {Save As} {::ide::designer_ui::save 1}
        preview Preview ::ide::designer_ui::preview
        export {Export Tcl/Tk} ::ide::designer_ui::export
        close Close ::ide::designer_ui::close
    } {
        ttk::button .designer.tools.$id -text $label -command $cmd
        pack .designer.tools.$id -side left -padx 2 -pady 3
    }
    pack .designer.tools -side top -fill x
    ttk::panedwindow .designer.body -orient horizontal
    ttk::frame .designer.body.left
    ttk::frame .designer.body.right
    .designer.body add .designer.body.left -weight 1
    .designer.body add .designer.body.right -weight 1
    pack .designer.body -side top -fill both -expand 1
    set left .designer.body.left
    ttk::treeview $left.tree -columns {type} -show {tree headings} -selectmode browse
    $left.tree heading #0 -text {Widget ID}
    $left.tree heading type -text Type
    $left.tree column #0 -width 160
    $left.tree column type -width 100
    ttk::scrollbar $left.scroll -orient vertical -command [list $left.tree yview]
    $left.tree configure -yscrollcommand [list $left.scroll set]
    pack $left.scroll -side right -fill y
    pack $left.tree -side left -fill both -expand 1
    bind $left.tree <<TreeviewSelect>> ::ide::designer_ui::selected
    set right .designer.body.right
    ttk::labelframe $right.add -text {Widget hierarchy operations}
    foreach {row label id var} {
        0 Type type widgetType
        1 ID id widgetId
        2 Parent parent parentId
        3 {Sibling rank} rank rank
    } {
        ttk::label $right.add.l$row -text $label
        if {$id eq "type"} {
            ttk::combobox $right.add.$id -state readonly -textvariable ::ide::designer_ui::$var
        } else {
            ttk::entry $right.add.$id -textvariable ::ide::designer_ui::$var
        }
        grid $right.add.l$row -row $row -column 0 -sticky w -padx 3
        grid $right.add.$id -row $row -column 1 -sticky ew -padx 3 -pady 2
    }
    ttk::button $right.add.add -text {Add child} -command {::ide::designer_ui::edit add}
    ttk::button $right.add.move -text {Move selected} -command {::ide::designer_ui::edit move}
    ttk::button $right.add.remove -text {Remove selected} -command {::ide::designer_ui::edit remove}
    ttk::button $right.add.duplicate -text {Duplicate selected} -command {::ide::designer_ui::edit duplicate}
    grid $right.add.add $right.add.move -sticky ew -padx 3 -pady 2
    grid $right.add.duplicate $right.add.remove -sticky ew -padx 3 -pady 2
    ttk::button $right.add.rename -text {Rename selected to ID} -command {::ide::designer_ui::edit rename}
    grid $right.add.rename -columnspan 2 -sticky ew -padx 3 -pady 2
    grid columnconfigure $right.add 1 -weight 1
    pack $right.add -fill x -padx 4 -pady 3
    ttk::labelframe $right.inspect -text {Selected widget inspector (Apply to commit)}
    ttk::treeview $right.inspect.values -columns {key value} -show headings -height 7 -selectmode browse
    foreach col {key value} {$right.inspect.values heading $col -text [string totitle $col]; $right.inspect.values column $col -width 120}
    grid $right.inspect.values -columnspan 2 -sticky nsew
    bind $right.inspect.values <<TreeviewSelect>> ::ide::designer_ui::inspect_selected
    foreach {row label id var} {1 Field field field 2 Key key key 3 Value value value} {
        ttk::label $right.inspect.l$row -text $label
        if {$id eq "field"} {
            ttk::combobox $right.inspect.field -state readonly -values {properties layout events metadata} -textvariable ::ide::designer_ui::field
            bind $right.inspect.field <<ComboboxSelected>> ::ide::designer_ui::inspect
        } else {
            ttk::entry $right.inspect.$id -textvariable ::ide::designer_ui::$var
        }
        grid $right.inspect.l$row -row $row -column 0 -sticky w -padx 3
        grid $right.inspect.$id -row $row -column 1 -sticky ew -padx 3 -pady 2
    }
    ttk::button $right.inspect.apply -text Apply -command {::ide::designer_ui::edit field}
    ttk::button $right.inspect.remove -text {Remove field} -command {::ide::designer_ui::edit unset}
    grid $right.inspect.apply $right.inspect.remove -sticky ew -padx 3 -pady 2
    grid columnconfigure $right.inspect 1 -weight 1
    grid rowconfigure $right.inspect 0 -weight 1
    pack $right.inspect -fill both -expand 1 -padx 4 -pady 3
    ttk::label .designer.status -textvariable ::ide::designer_ui::status -anchor w
    pack .designer.status -side bottom -fill x -padx 4
}
proc ::ide::designer_ui::refresh {} {
    variable state; variable selection; variable widgetType; variable parentId; variable status
    set model [dict get $state model]
    ::ide::designer_preview::invalidate $model
    set tree .designer.body.left.tree
    set old [$tree children {}]; if {[llength $old]} {$tree delete $old}
    foreach node [dict get $model nodes] {
        $tree insert [dict get $node parent] end -id [dict get $node id] -text [dict get $node id] -values [list [dict get $node type]] -open 1
    }
    if {![$tree exists $selection]} {set selection [dict get $model root]}
    $tree selection set $selection
    $tree see $selection
    set target [dict get $model target]
    .designer.tools.preview configure -state normal \
        -text [expr {$target eq "web" ? "Review HTML" : "Preview"}]
    .designer.tools.export configure -state [expr {$target in {gui tui web} ? "normal" : "disabled"}] \
        -text [expr {$target eq "tui" ? "Export C/ncurses" : $target eq "web" ? "Export HTML" : "Export Tcl/Tk"}]
    set types [dict get $::ide::designer::catalogs $target]
    set rootType [dict get $::ide::designer::roots $target]
    set types [lsearch -all -inline -not -exact $types $rootType]
    .designer.body.right.add.type configure -values $types
    if {$widgetType ni $types} {set widgetType [lindex $types 0]}
    set parentId $selection
    .designer.body.right.add.duplicate configure -state [expr {$selection eq [dict get $model root] ? "disabled" : "normal"}]
    foreach dir {undo redo} {
        .designer.tools.$dir configure -state [expr {[llength [dict get $state $dir]] ? "normal" : "disabled"}]
    }
    set path [dict get $state path]
    set name [expr {$path eq {} ? "Untitled" : [file tail $path]}]
    set star [expr {[::ide::designer_editor::dirty $state] ? " *" : ""}]
    wm title .designer "Form Designer: $name ($target)$star"
    set status "$target model: [llength [dict get $model nodes]] widgets"
    inspect
}
proc ::ide::designer_ui::selected {} {
    variable selection; variable parentId; variable state
    set current [.designer.body.left.tree selection]
    if {[llength $current] != 1} {return}
    set selection [lindex $current 0]
    set parentId $selection
    .designer.body.right.add.duplicate configure -state [expr {$selection eq [dict get $state model root] ? "disabled" : "normal"}]
    inspect
}
proc ::ide::designer_ui::inspect {} {
    variable state; variable selection; variable field; variable value
    set tree .designer.body.right.inspect.values
    set old [$tree children {}]; if {[llength $old]} {$tree delete $old}
    set nodes [dict get $state model nodes]
    if {[catch {::ide::designer::find $nodes $selection} i]} {return}
    dict for {k v} [dict get [lindex $nodes $i] $field] {
        $tree insert {} end -id $k -values [list $k $v]
    }
    set value {}
}
proc ::ide::designer_ui::inspect_selected {} {
    variable key; variable value
    set tree .designer.body.right.inspect.values
    set ids [$tree selection]
    if {[llength $ids] != 1} {return}
    lassign [$tree item [lindex $ids 0] -values] key value
}
proc ::ide::designer_ui::edit {operation} {
    variable state; variable selection; variable widgetId; variable widgetType
    variable parentId; variable rank; variable field; variable key; variable value; variable status
    set model [dict get $state model]
    set nextSelection $selection
    if {[catch {
        switch -- $operation {
            add {
                set next [::ide::designer::add $model $widgetId $widgetType $parentId {} $rank]
                set nextSelection $widgetId
            }
            move {set next [::ide::designer::move $model $selection $parentId $rank]}
            duplicate {
                set result [::ide::designer::duplicate $model $selection]
                set next [dict get $result model]
                set nextSelection [dict get $result id]
            }
            rename {
                set next [::ide::designer::rename_id $model $selection $widgetId]
                set nextSelection $widgetId
            }
            remove {set next [::ide::designer::remove $model $selection]}
            field {set next [::ide::designer::set_field $model $selection $field $key $value]}
            unset {set next [::ide::designer::unset_field $model $selection $field $key]}
            default {error "Unknown editor operation"}
        }
        set state [::ide::designer_editor::commit $state $next]
    } error]} {set status $error; return 0}
    set selection $nextSelection
    refresh
    return 1
}
proc ::ide::designer_ui::history {direction} {
    variable state
    set state [::ide::designer_editor::step $state $direction]
    refresh
}
proc ::ide::designer_ui::save {as} {
    variable state; variable status
    set path [dict get $state path]
    if {$as || $path eq {}} {
        set path [tk_getSaveFile -defaultextension .ideui -filetypes {{{IDE form} {.ideui}}}]
        if {$path eq {}} {return 0}
    }
    if {[catch {::ide::designer_editor::save $state $path} next]} {set status $next; return 0}
    set state $next
    refresh
    return 1
}
proc ::ide::designer_ui::preview {} {
    variable state; variable status
    if {[catch {::ide::designer_preview::show [dict get $state model]} message]} {
        set status $message
        return 0
    }
    return 1
}
proc ::ide::designer_ui::export {} {
    variable state; variable status; variable exported
    set model [dict get $state model]
    set target [dict get $model target]
    if {$target eq "tui"} {
        set path [tk_getSaveFile -parent .designer -defaultextension .c -filetypes {{{C source} {.c}}}]
        set writer ::ide::designer_tui_export::write
        set label "C/ncursesw"
    } elseif {$target eq "gui"} {
        set path [tk_getSaveFile -parent .designer -defaultextension .tcl -filetypes {{{Tcl source} {.tcl}}}]
        set writer ::ide::designer_tk_export::write
        set label Tcl/Tk
    } elseif {$target eq "web"} {
        set path [tk_getSaveFile -parent .designer -defaultextension .html -filetypes {{{HTML document} {.html}}}]
        set writer ::ide::designer_web::write
        set label HTML
    } else {return 0}
    if {$path eq {}} {return 0}
    if {[catch {$writer $model $path $exported} next]} {
        set status $next
        return 0
    }
    set exported $next
    set status "Exported $label source: [dict get $next path]"
    return 1
}
