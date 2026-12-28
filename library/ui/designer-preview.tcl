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
    if {[catch {::ide_tk_runtime::render .designer.preview.body $plan} message]} {
        clear
        return -code error $message
    }
    set snapshot $model
    return 1
}
