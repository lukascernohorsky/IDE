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
# Sorting is a local view operation. The original row IDs remain the
# tiebreaker in both directions; cells are literal dictionary-sort keys.
proc ::ide_tk_runtime::table_order {pairs direction} {
    switch -- $direction {
        none {set sorted $pairs}
        ascending {set sorted [lsort -dictionary -increasing -index 1 $pairs]}
        descending {set sorted [lsort -dictionary -decreasing -index 1 $pairs]}
        default {error "Invalid table sort direction"}
    }
    return [lmap pair $sorted {lindex $pair 0}]
}
proc ::ide_tk_runtime::table_sort {path column} {
    variable values
    if {![winfo exists $path] || ![info exists values($path)] ||
        [$path instate disabled] || $column ni [$path cget -columns]} {return}
    set state $values($path)
    if {[dict get $state column] ne $column} {
        set direction ascending
    } else {
        set direction [dict get {none ascending ascending descending descending none} [dict get $state direction]]
    }
    # Include any later rows added by standalone application code, and
    # omit removed rows. The model's original order is never rewritten.
    set current [$path children {}]
    set original {}
    foreach id [concat [dict get $state original] $current] {
        if {$id in $current && $id ni $original} {lappend original $id}
    }
    set pairs [lmap id $original {list $id [$path set $id $column]}]
    foreach id [table_order $pairs $direction] {$path move $id {} end}
    foreach id [$path cget -columns] heading [dict get $state headings] {
        if {$id eq $column && $direction ne "none"} {
            append heading [expr {$direction eq "ascending" ? " \u2191" : " \u2193"}]
        }
        $path heading $id -text $heading
    }
    dict set state column $column
    dict set state direction $direction
    dict set state original $original
    set values($path) $state
    set selected [$path selection]
    if {[llength $selected]} {$path see [lindex $selected 0]}
}
# Fixed callback for explicitly enabled traversal. Unlike Tk -takefocus 1,
# this also respects changing widget state and hidden notebook pages.
proc ::ide_tk_runtime::tab_focus {path} {
    if {![winfo exists $path] || ![winfo viewable $path]} {return 0}
    if {![catch {$path instate disabled} disabled]} {return [expr {!$disabled}]}
    if {![catch {$path cget -state} state]} {return [expr {$state ne "disabled"}]}
    return 0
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
        labelframe {ttk::labelframe $path -padding 4 -text [get $p title $text] -labelanchor [get $p labelanchor nw]}
        separator {ttk::separator $path -orient [get $p orientation horizontal]}
        notebook {ttk::notebook $path}
        paned {ttk::panedwindow $path -orient [get $p orientation horizontal]}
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
            set key [get $item groupkey $path]
            if {![dict exists $item groupkey]} {set values($key) {}}
            ttk::radiobutton $path -text $text -value $value -variable ::ide_tk_runtime::values($key) -state $state
        }
        text {
            text $path -width $width -height $height -wrap [expr {[get $item scrollx 0] ? "none" : "word"}]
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
        spinbox {
            set min [get $p minimum 0]
            ttk::spinbox $path -width $width -from $min -to [get $p maximum 100] \
                -increment [get $p increment 1] -wrap 0
            $path set [get $p value $min]
            # Read-only native entry prevents typing an unchecked number;
            # users may still change it using the spin arrows.
            $path configure -state [expr {$enabled ? "readonly" : "disabled"}]
        }
        progressbar {
            ttk::progressbar $path -mode determinate -orient [get $p orientation horizontal] \
                -length [get $p length 100] -maximum [get $p maximum 100] -value [get $p value 0]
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
                    set chars [expr {[string length $heading]+($enabled ? 2 : 0)}]
                    foreach row $rows {set chars [expr {max($chars,[string length [lindex $row $i]])}]}
                    $path heading $column -text $heading -anchor w
                    if {$enabled} {
                        $path heading $column -command [list ::ide_tk_runtime::table_sort $path $column]
                    }
                    $path column $column -width [expr {max(36,min(600,8*($chars+2)))}] -anchor w
                    incr i
                }
                set i 0
                foreach row $rows {$path insert {} end -id r[incr i] -values $row}
                set values($path) [dict create headings $columns original [$path children {}] column {} direction none]
                if {!$enabled} {$path state disabled}
            }
        }
        canvas {canvas $path -width [expr {$width*8}] -height [expr {$height*16}] -highlightthickness 1}
        scrollbar {ttk::scrollbar $path -orient [get $p orientation vertical]}
        default {error "Unsupported native preview widget"}
    }
    if {[dict exists $p tabstop]} {
        $path configure -takefocus [expr {[dict get $p tabstop] ? "::ide_tk_runtime::tab_focus" : "0"}]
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
        if {[dict exists $item groupslot]} {
            variable values
            # This path-like key is scoped to the live container and
            # derived solely from validated numeric slots.
            set key $parent.radio[dict get $item groupslot]
            dict set item groupkey $key
            if {[dict exists $item groupinitial]} {set values($key) [dict get $item groupinitial]}
        }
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
    # All paths exist now, including forward references.
    foreach item $plan {
        if {![dict exists $item scrollslot]} {continue}
        set bar [dict get $paths [dict get $item slot]]
        set target [dict get $paths [dict get $item scrollslot]]
        set axis [dict get $item scrollaxis]
        if {$axis ni {x y}} {error "Invalid scrollbar axis"}
        $bar configure -command [list $target ${axis}view]
        $target configure -${axis}scrollcommand [list $bar set]
    }
    # Select a resolved numeric page only after creating all children.
    foreach item $plan {
        if {![dict exists $item selectslot]} {continue}
        set book [dict get $paths [dict get $item slot]]
        set page [dict get $paths [dict get $item selectslot]]
        $book select $page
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
