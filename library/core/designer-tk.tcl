# SPDX-License-Identifier: Apache-2.0
# Pure, bounded native GUI preview plan; never interprets callbacks/resources.
namespace eval ::ide::designer_tk {}
proc ::ide::designer_tk::get {map key fallback} {
    if {[dict exists $map $key]} {return [dict get $map $key]}
    return $fallback
}
proc ::ide::designer_tk::bounded {map key limit id} {
    if {[dict exists $map $key] && [dict get $map $key] > $limit} {
        error "Preview: $id $key exceeds $limit"
    }
}
proc ::ide::designer_tk::plan {model} {
    set model [::ide::designer::normalize $model]
    if {[dict get $model target] ne "gui"} {error "Native Tk preview requires a GUI form"}
    set nodes [dict get $model nodes]
    if {[llength $nodes] > 128} {error "Native Tk preview supports at most 128 widgets"}
    set byid {}; set managers {}; set ranks {}; set visible {}; set slots {}
    foreach n $nodes {
        set id [dict get $n id]; dict set byid $id $n
        set parent [dict get $n parent]; set l [dict get $n layout]
        if {$parent ne {} && [dict exists $l manager]} {dict set managers $parent [dict get $l manager]}
    }
    set items {}; set next 0
    set propertyMap [dict create window {visible title} frame {visible title text} labelframe {visible title text labelanchor} separator {visible orientation} notebook {visible selectedtab} paned {visible orientation} \
        label {visible text} button {visible text enabled} entry {visible enabled width value} \
        checkbutton {visible text enabled value} radiobutton {visible text enabled value radiogroup selected} \
        text {visible enabled width height value} listbox {visible enabled width height value items} \
        combobox {visible enabled width value items} spinbox {visible enabled width value minimum maximum increment} \
        progressbar {visible value maximum orientation length} treeview {visible height} canvas {visible width height} scrollbar {visible orientation scrolltarget}]
    foreach n $nodes {
        set id [dict get $n id]; set parent [dict get $n parent]
        set type [dict get $n type]; set p [dict get $n properties]; set l [dict get $n layout]
        set show [get $p visible 1]
        set slot [incr next]
        dict set slots $id $slot
        set manager root; set parentSlot 0; set opts {}; set rowweight 0; set columnweight 0
        if {$parent ne {}} {
            set parentSlot [dict get $slots $parent]
            set show [expr {$show && [dict get $visible $parent]}]
            set parentType [dict get $byid $parent type]
            set rank [get $ranks $parent 0]; dict incr ranks $parent
            if {$parentType in {notebook paned}} {
                if {$type ne "frame"} {error "Preview: $parentType $parent requires frame children"}
                if {[dict exists $l manager]} {error "Preview: $id uses a geometry manager inside $parentType"}
                set manager $parentType
                if {$manager eq "paned"} {
                    bounded $l weight 100 $id
                    set opts [list -weight [get $l weight 1]]
                } else {
                    set opts [list -text [get $p title [get $p text $id]]]
                }
            } else {
                set manager [get $managers $parent grid]
                switch -- $manager {
                    grid {
                        foreach {k limit} {row 127 column 127 rowspan 32 colspan 32 padx 64 pady 64 weight 100 rowweight 100 columnweight 100} {
                            bounded $l $k $limit $id
                        }
                        set rowweight [get $l rowweight [get $l weight 0]]
                        set columnweight [get $l columnweight [get $l weight 0]]
                        set sticky [get $l sticky [expr {$type in {frame labelframe notebook paned} ? "nsew" : "ew"}]]
                        if {$type in {separator progressbar} && ![dict exists $l sticky] && [get $p orientation horizontal] eq "vertical"} {set sticky ns}
                        set opts [list -row [get $l row $rank] -column [get $l column 0] \
                            -rowspan [get $l rowspan 1] -columnspan [get $l colspan 1] \
                            -padx [get $l padx 2] -pady [get $l pady 2] -sticky $sticky]
                    }
                    pack {
                        foreach k {padx pady} {bounded $l $k 64 $id}
                        set opts [list -side top -fill x -padx [get $l padx 2] -pady [get $l pady 2]]
                    }
                    place {
                        foreach k {x y width height} {
                            bounded $l $k 1024 $id
                            if {[dict exists $l $k]} {lappend opts -$k [dict get $l $k]}
                        }
                        foreach {k v} {x 0 y 0} {
                            if {![dict exists $l $k]} {lappend opts -$k $v}
                        }
                    }
                    default {error "Preview: unsupported layout manager"}
                }
            }
        }
        foreach {k limit} {width 120 height 40} {bounded $p $k $limit $id}
        dict set visible $id $show
        if {$type in {listbox combobox} && [dict exists $p items]} {
            set choice [::ide::designer::choices $p]
            dict set p items [dict get $choice items]
            dict set p value [lindex [dict get $choice items] [dict get $choice selected]]
        }
        set modeled [dict get $propertyMap $type]
        if {$type eq "treeview" && ([dict exists $p columns] || [dict exists $p rows])} {
            set table [::ide::designer::table_data $p]
            dict set p columns [dict get $table columns]
            dict set p rows [dict get $table rows]
            lappend modeled columns rows enabled
        }
        if {[dict exists $p tabstop]} {lappend modeled tabstop}
        if {$type eq "frame" && $manager ne "notebook"} {set modeled {visible}}
        set ignored 0
        foreach key [dict keys $p] {if {$key ni $modeled} {incr ignored}}
        set supportedLayout [dict get {root {} notebook {} paned {weight} grid {manager row column rowspan colspan padx pady weight rowweight columnweight sticky} pack {manager padx pady} place {manager x y width height}} $manager]
        foreach key [dict keys $l] {if {$key ni $supportedLayout} {incr ignored}}
        lappend items [dict create id $id slot $slot parent $parentSlot type $type visible $show \
            properties $p ignored $ignored manager $manager options $opts weight [get $l weight 0] rowweight $rowweight columnweight $columnweight]
    }
    return [radio_groups [notebook_selections [scrollbars $items]]]
}
# Resolve stable IDs only after the complete layout has been validated.
# Numeric slots, not model strings, form the eventual Tk command paths.
proc ::ide::designer_tk::scrollbars {items} {
    set index {}
    set claims {}
    for {set i 0} {$i < [llength $items]} {incr i} {
        dict set index [dict get [lindex $items $i] id] $i
    }
    for {set i 0} {$i < [llength $items]} {incr i} {
        set bar [lindex $items $i]
        if {[dict get $bar type] ne "scrollbar"} {continue}
        set p [dict get $bar properties]
        set id [dict get $bar id]
        set orient [get $p orientation vertical]
        if {$orient ni {vertical horizontal}} {error "Preview: $id invalid scrollbar orientation"}
        set dest [get $p scrolltarget {}]
        if {$dest eq {}} {continue}
        if {![dict exists $index $dest]} {error "Preview: $id missing scrollbar target"}
        set j [dict get $index $dest]
        set target [lindex $items $j]
        set type [dict get $target type]
        set axis [expr {$orient eq "horizontal" ? "x" : "y"}]
        if {[dict get $bar parent] != [dict get $target parent] ||
            ($type ni {text listbox treeview canvas} && !($type eq "entry" && $axis eq "x"))} {
            error "Preview: $id scrollbar target must be an appropriate sibling"
        }
        if {![dict get $bar visible]} {continue}
        if {![dict get $target visible]} {error "Preview: $id scrollbar target is hidden"}
        if {[dict exists $claims $dest $axis]} {error "Preview: $id duplicate scrollbar target axis"}
        dict set claims $dest $axis 1
        dict set bar scrollslot [dict get $target slot]
        dict set bar scrollaxis $axis
        lset items $i $bar
        if {$type eq "text" && $axis eq "x"} {
            dict set target scrollx 1
            lset items $j $target
        }
    }
    return $items
}

# Resolve only a direct, visible frame page after every slot is known.
# An absent/empty choice leaves native first-visible-page selection unchanged.
proc ::ide::designer_tk::notebook_selections {items} {
    set index {}
    for {set i 0} {$i < [llength $items]} {incr i} {
        dict set index [dict get [lindex $items $i] id] $i
    }
    for {set i 0} {$i < [llength $items]} {incr i} {
        set book [lindex $items $i]
        if {[dict get $book type] ne "notebook"} {continue}
        set target [get [dict get $book properties] selectedtab {}]
        if {$target eq {}} {continue}
        set id [dict get $book id]
        if {![dict exists $index $target]} {error "Preview: $id selected tab is missing"}
        set page [lindex $items [dict get $index $target]]
        if {[dict get $page type] ne "frame" || [dict get $page parent] != [dict get $book slot]} {
            error "Preview: $id selected tab must be a direct frame page"
        }
        if {![get [dict get $page properties] visible 1]} {error "Preview: $id selected tab is hidden"}
        if {![dict get $book visible]} {continue}
        dict set book selectslot [dict get $page slot]
        lset items $i $book
    }
    return $items
}


# A group is local to one parent container. Validate all declared members
# before renderer creation; each visible group gets a numeric leader slot.
# Values remain literal data and never become variable or command names.
proc ::ide::designer_tk::radio_groups {items} {
    set groups {}
    for {set i 0} {$i<[llength $items]} {incr i} {
        set item [lindex $items $i]
        if {[dict get $item type] ne "radiobutton"} {continue}
        set p [dict get $item properties]
        set name [get $p radiogroup {}]
        if {$name eq {}} {continue}
        set key [list [dict get $item parent] $name]
        set value [dict get $p value]
        set id [dict get $item id]
        if {[dict exists $groups $key values $value]} {error "Preview: duplicate radio value in group $name"}
        dict set groups $key values $value 1
        if {[get $p selected 0]} {
            if {![get $p visible 1]} {error "Preview: $id selected radio is hidden"}
            if {[dict exists $groups $key initial]} {error "Preview: multiple selected radios in group $name"}
            dict set groups $key initial $value
        }
        if {[dict get $item visible]} {
            if {![dict exists $groups $key leader]} {dict set groups $key leader [dict get $item slot]}
            dict set item groupslot [dict get $groups $key leader]
            lset items $i $item
        }
    }
    # Initial selection may be specified on a later sibling.
    for {set i 0} {$i<[llength $items]} {incr i} {
        set item [lindex $items $i]
        if {![dict exists $item groupslot] || [dict get $item slot]!=[dict get $item groupslot]} {continue}
        set key [list [dict get $item parent] [dict get $item properties radiogroup]]
        dict set item groupinitial [get [dict get $groups $key] initial {}]
        lset items $i $item
    }
    return $items
}
