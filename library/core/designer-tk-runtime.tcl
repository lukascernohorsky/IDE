# SPDX-License-Identifier: Apache-2.0
# Shared standalone native Tk runtime. Only fixed widget and layout commands.
namespace eval ::ide_tk_runtime {
    variable values
    array set values {}
}
proc ::ide_tk_runtime::get {map key fallback} {
    if {[dict exists $map $key]} {return [dict get $map $key]}
    return $fallback
}
proc ::ide_tk_runtime::forget {container} {
    variable values
    foreach key [array names values] {
        if {[string first "$container." $key] == 0} {unset values($key)}
    }
}
proc ::ide_tk_runtime::widget {path item} {
    variable values
    set p [dict get $item properties]; set type [dict get $item type]
    set id [dict get $item id]
    set text [::ide_tk_runtime::get $p text $id]
    set value [::ide_tk_runtime::get $p value {}]
    set width [::ide_tk_runtime::get $p width 20]
    set height [::ide_tk_runtime::get $p height 4]
    set enabled [::ide_tk_runtime::get $p enabled 1]
    set state [expr {$enabled ? "normal" : "disabled"}]
    switch -- $type {
        window - frame {ttk::frame $path -padding 4}
        notebook {ttk::notebook $path}
        paned {ttk::panedwindow $path -orient horizontal}
        label {ttk::label $path -text $text}
        button {ttk::button $path -text $text -state $state}
        entry {
            ttk::entry $path -width $width
            $path insert 0 $value
            $path configure -state $state
        }
        checkbutton {
            set values($path) [expr {$value eq "1"}]
            ttk::checkbutton $path -text $text -variable ::ide_tk_runtime::values($path) -state $state
        }
        radiobutton {
            set values($path) {}
            ttk::radiobutton $path -text $text -value $value -variable ::ide_tk_runtime::values($path) -state $state
        }
        text {
            text $path -width $width -height $height -wrap word
            $path insert 1.0 $value
            $path configure -state $state
        }
        listbox {
            listbox $path -width $width -height $height -exportselection 0
            if {[dict exists $p items]} {
                set items [dict get $p items]
                $path insert end {*}$items
                set index [lsearch -exact $items $value]
                $path selection set $index
                $path activate $index
                $path see $index
            } elseif {$value ne {}} {$path insert end $value}
            $path configure -state $state
        }
        combobox {
            set items [::ide_tk_runtime::get $p items [list $value]]
            ttk::combobox $path -width $width -values $items
            $path set $value
            if {$enabled && [dict exists $p items]} {set state readonly}
            $path configure -state $state
        }
        treeview {
            if {![dict exists $p columns]} {
                ttk::treeview $path -height $height -show tree -selectmode browse
            } else {
                set columns [dict get $p columns]
                set rows [dict get $p rows]
                set ids {}
                for {set i 0} {$i<[llength $columns]} {incr i} {lappend ids c$i}
                ttk::treeview $path -height $height -show headings -columns $ids \
                    -selectmode [expr {$enabled ? "browse" : "none"}]
                set i 0
                foreach heading $columns column $ids {
                    set chars [string length $heading]
                    foreach row $rows {set chars [expr {max($chars,[string length [lindex $row $i]])}]}
                    $path heading $column -text $heading -anchor w
                    $path column $column -width [expr {max(36,min(600,8*($chars+2)))}] -anchor w
                    incr i
                }
                set i 0
                foreach row $rows {$path insert {} end -id r[incr i] -values $row}
                if {!$enabled} {$path state disabled}
            }
        }
        canvas {canvas $path -width [expr {$width*8}] -height [expr {$height*16}] -highlightthickness 1}
        scrollbar {ttk::scrollbar $path -orient vertical}
        default {error "Unsupported native preview widget"}
    }
}
# Track demands are local to a container. A spanning widget contributes
# to every occupied track; the largest visible demand wins, independent
# of widget order. Zero requests never cancel another widget's demand.
proc ::ide_tk_runtime::grid_tracks {plan} {
    set tracks {}
    foreach item $plan {
        if {![dict get $item visible] || [dict get $item manager] ne "grid"} {continue}
        set parent [dict get $item parent]
        set opts [dict get $item options]
        foreach {axis start span} {row -row -rowspan column -column -columnspan} {
            set weight [dict get $item ${axis}weight]
            if {!$weight} {continue}
            set first [dict get $opts $start]
            set end [expr {$first+[dict get $opts $span]}]
            for {set pos $first} {$pos<$end} {incr pos} {
                if {![dict exists $tracks $parent $axis $pos] ||
                    [dict get $tracks $parent $axis $pos]<$weight} {
                    dict set tracks $parent $axis $pos $weight
                }
            }
        }
    }
    return $tracks
}
proc ::ide_tk_runtime::render {container plan} {
    # The caller provides a validated or generated inert adapter plan.
    # Return stable IDs mapped to the actual numeric Tk paths.
    set paths [dict create 0 $container]
    set widgets {}
    foreach item $plan {
        if {![dict get $item visible]} {continue}
        set slot [dict get $item slot]
        set parent [dict get $paths [dict get $item parent]]
        set path $parent.w$slot
        dict set paths $slot $path
        widget $path $item
        dict set widgets [dict get $item id] $path
        set opts [dict get $item options]
        switch -- [dict get $item manager] {
            root {pack $path -fill both -expand 1}
            notebook - paned {$parent add $path {*}$opts}
            grid {grid $path {*}$opts}
            pack {pack $path {*}$opts}
            place {place $path {*}$opts}
            default {error "Unsupported native layout"}
        }
    }
    dict for {slot axes} [grid_tracks $plan] {
        set parent [dict get $paths $slot]
        dict for {axis weights} $axes {
            dict for {pos weight} $weights {
                grid ${axis}configure $parent $pos -weight $weight
            }
        }
    }
    return $widgets
}
