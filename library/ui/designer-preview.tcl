# SPDX-License-Identifier: Apache-2.0
# Instantiate only allowlisted Tk controls; model properties are literal arguments.
namespace eval ::ide::designer_preview {
    variable snapshot {}
    variable localValues
    array set localValues {}
}
proc ::ide::designer_preview::clear {} {
    variable snapshot {}
    variable localValues
    if {[winfo exists .designer.preview]} {destroy .designer.preview}
    array unset localValues
}
proc ::ide::designer_preview::invalidate {model} {
    variable snapshot
    if {[winfo exists .designer.preview] && $snapshot ne $model} {clear}
}
proc ::ide::designer_preview::widget {path item} {
    variable localValues
    set p [dict get $item properties]; set type [dict get $item type]
    set id [dict get $item id]; set slot [dict get $item slot]
    set text [::ide::designer_tk::get $p text $id]
    set value [::ide::designer_tk::get $p value {}]
    set width [::ide::designer_tk::get $p width 20]
    set height [::ide::designer_tk::get $p height 4]
    set enabled [::ide::designer_tk::get $p enabled 1]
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
            set localValues($slot) [expr {$value eq "1"}]
            ttk::checkbutton $path -text $text -variable ::ide::designer_preview::localValues($slot) -state $state
        }
        radiobutton {
            set localValues($slot) {}
            ttk::radiobutton $path -text $text -value $value -variable ::ide::designer_preview::localValues($slot) -state $state
        }
        text {
            text $path -width $width -height $height -wrap word
            $path insert 1.0 $value
            $path configure -state $state
        }
        listbox {
            listbox $path -width $width -height $height -exportselection 0
            if {$value ne {}} {$path insert end $value}
            $path configure -state $state
        }
        combobox {
            ttk::combobox $path -width $width -values [list $value]
            $path set $value
            $path configure -state $state
        }
        treeview {ttk::treeview $path -height $height -show tree -selectmode browse}
        canvas {canvas $path -width [expr {$width*8}] -height [expr {$height*16}] -highlightthickness 1}
        scrollbar {ttk::scrollbar $path -orient vertical}
        default {error "Unsupported native preview widget"}
    }
}
proc ::ide::designer_preview::show {model} {
    variable snapshot
    set plan [::ide::designer_tk::plan $model]
    clear
    toplevel .designer.preview
    set root [lindex $plan 0]
    set title [::ide::designer_tk::get [dict get $root properties] title {GUI form}]
    wm title .designer.preview "Native Tk preview: $title"
    wm protocol .designer.preview WM_DELETE_WINDOW ::ide::designer_preview::clear
    wm geometry .designer.preview 640x480
    wm minsize .designer.preview 240 160
    set ignored 0
    foreach item $plan {incr ignored [dict get $item ignored]}
    set notice "Snapshot only: local controls; no callbacks or resources."
    if {$ignored} {append notice " $ignored unsupported fields not rendered."}
    if {![dict get $root visible]} {append notice " The root is hidden."}
    ttk::label .designer.preview.notice -text $notice -wraplength 600
    pack .designer.preview.notice -side top -fill x -padx 4 -pady 4
    ttk::frame .designer.preview.body
    pack .designer.preview.body -side top -fill both -expand 1
    set paths [dict create 0 .designer.preview.body]
    if {[catch {
        foreach item $plan {
            if {![dict get $item visible]} {continue}
            set slot [dict get $item slot]
            set parent [dict get $paths [dict get $item parent]]
            set path $parent.w$slot
            dict set paths $slot $path
            widget $path $item
            set opts [dict get $item options]
            switch -- [dict get $item manager] {
                root {pack $path -fill both -expand 1}
                notebook - paned {$parent add $path {*}$opts}
                grid {
                    grid $path {*}$opts
                    set weight [dict get $item weight]
                    if {$weight > 0} {
                        grid rowconfigure $parent [dict get $opts -row] -weight $weight
                        grid columnconfigure $parent [dict get $opts -column] -weight $weight
                    }
                }
                pack {pack $path {*}$opts}
                place {place $path {*}$opts}
            }
        }
    } message]} {
        clear
        return -code error $message
    }
    set snapshot $model
    return 1
}
