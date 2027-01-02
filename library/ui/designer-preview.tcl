# SPDX-License-Identifier: Apache-2.0
# A native preview of the same inert adapter plan used for standalone output.
namespace eval ::ide::designer_preview {variable snapshot {}}
proc ::ide::designer_preview::clear {} {
    variable snapshot {}
    if {[winfo exists .designer.preview]} {destroy .designer.preview}
    ::ide_tk_runtime::forget .designer.preview.body
}
proc ::ide::designer_preview::invalidate {model} {
    variable snapshot
    if {[winfo exists .designer.preview] && $snapshot ne $model} {clear}
}
proc ::ide::designer_preview::show {model} {
    variable snapshot
    if {[dict get $model target] eq "tui"} {return [show_tui $model]}
    if {[dict get $model target] eq "web"} {return [show_web $model]}
    set plan [::ide::designer_tk::plan $model]
    clear
    ::ide::appearance::toplevel_widget .designer.preview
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
    if {[catch {::ide_tk_runtime::render .designer.preview.body $plan} message]} {
        clear
        return -code error $message
    }
    set snapshot $model
    return 1
}

proc ::ide::designer_preview::show_tui {model} {
    variable snapshot
    set plan [::ide::designer_tui::plan $model]
    clear
    ::ide::appearance::toplevel_widget .designer.preview
    wm title .designer.preview "Terminal cell preview: [dict get $plan width]x[dict get $plan height]"
    wm protocol .designer.preview WM_DELETE_WINDOW ::ide::designer_preview::clear
    set notice "Fixed-cell ASCII snapshot; no callbacks or resources. [dict get $plan clipped] clipped labels; resize before export. [dict get $plan ignored] unsupported metadata/layout fields."
    ttk::label .designer.preview.notice -text $notice -wraplength 600
    pack .designer.preview.notice -side top -fill x -padx 4 -pady 4
    ttk::frame .designer.preview.body
    set b .designer.preview.body
    ::ide::appearance::text_widget $b.cells -font TkFixedFont -wrap none -width [expr {min(100,[dict get $plan width])}] -height [expr {min(30,[dict get $plan height])}] -xscrollcommand [list $b.x set] -yscrollcommand [list $b.y set]
    ttk::scrollbar $b.x -orient horizontal -command [list $b.cells xview]
    ttk::scrollbar $b.y -orient vertical -command [list $b.cells yview]
    grid $b.cells -row 0 -column 0 -sticky nsew
    grid $b.y -row 0 -column 1 -sticky ns
    grid $b.x -row 1 -column 0 -sticky ew
    grid rowconfigure $b 0 -weight 1
    grid columnconfigure $b 0 -weight 1
    $b.cells insert 1.0 [join [dict get $plan rows] "\n"]
    $b.cells configure -state disabled
    pack $b -fill both -expand 1
    set snapshot $model
    return 1
}

proc ::ide::designer_preview::show_web {model} {
    variable snapshot
    set plan [::ide::designer_web::plan $model]
    set html [::ide::designer_web::html $model]
    clear
    ::ide::appearance::toplevel_widget .designer.preview
    wm title .designer.preview {Web HTML source review}
    wm protocol .designer.preview WM_DELETE_WINDOW ::ide::designer_preview::clear
    wm geometry .designer.preview 760x520
    ttk::label .designer.preview.notice -text "Source only, not a browser preview. No scripts, links, or assets are loaded. [dict get $plan ignored] unsupported fields not exported." -wraplength 700
    pack .designer.preview.notice -side top -fill x -padx 4 -pady 4
    ttk::frame .designer.preview.body
    set b .designer.preview.body
    ::ide::appearance::text_widget $b.source -font TkFixedFont -wrap none -xscrollcommand [list $b.x set] -yscrollcommand [list $b.y set]
    ttk::scrollbar $b.x -orient horizontal -command [list $b.source xview]
    ttk::scrollbar $b.y -orient vertical -command [list $b.source yview]
    grid $b.source -row 0 -column 0 -sticky nsew
    grid $b.y -row 0 -column 1 -sticky ns
    grid $b.x -row 1 -column 0 -sticky ew
    grid rowconfigure $b 0 -weight 1
    grid columnconfigure $b 0 -weight 1
    $b.source insert 1.0 $html
    $b.source configure -state disabled
    pack $b -fill both -expand 1
    set snapshot $model
    return 1
}
