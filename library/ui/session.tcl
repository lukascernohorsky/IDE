# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::session_ui {}
proc ::ide::session_ui::snapshot {root} {
    if {$root eq {}} {error "Open a project folder first"}
    set files {}; set active 0; set skipped 0
    set current [::ide::ui::active]
    foreach tab [.editor tabs] {
        set path [dict get $::ide::ui::documents $tab path]
        if {[llength $files] >= 64 ||
            [catch {::ide::session::parts_for $root $path} parts]} {
            incr skipped
            continue
        }
        lappend files [list $parts [$tab.text index insert] [::ide::ui::tab_is_pinned $tab]]
        if {$tab eq $current} {set active [llength $files]}
    }
    return [dict create data [::ide::session::validate [list version 1 files $files active $active]] skipped $skipped]
}
proc ::ide::session_ui::save {{chosen {}}} {
    set root $::ide::files::root
    if {$root eq {}} {.status configure -text "Open a project folder first"; return 0}
    if {$chosen eq {}} {
        set chosen [tk_getSaveFile -initialdir $root -defaultextension .idesession \
            -title "Save layout (paths only; no document text)"]
    }
    if {$chosen eq {}} {return 0}
    if {$root ne $::ide::files::root} {.status configure -text "Project changed; save layout again"; return 0}
    if {[catch {
        set snapshot [snapshot $root]
        set data [dict get $snapshot data]
        ::ide::session::create $chosen $data
    } message]} {tk_messageBox -parent . -icon error -message $message; return 0}
    .status configure -text "Layout saved: [llength [lindex $data 3]] named files; [dict get $snapshot skipped] skipped (no text saved)"
    return 1
}
proc ::ide::session_ui::existing {path} {
    set tab [::ide::ui::find_path $path]
    if {$tab ne {} || $::tcl_platform(platform) ne "windows"} {return $tab}
    dict for {tab doc} $::ide::ui::documents {
        if {[string equal -nocase [dict get $doc path] $path]} {return $tab}
    }
    return {}
}
proc ::ide::session_ui::apply {root data} {
    set data [::ide::session::validate $data]
    if {$root ne $::ide::files::root || $root eq {}} {error "Project changed; open layout again"}
    set before [::ide::ui::active]
    set wanted {}; set new 0; set reused 0; set skipped 0
    set budget 8388608
    set ordinal 0
    foreach entry [lindex $data 3] {
        incr ordinal
        lassign $entry parts cursor pin
        if {[catch {::ide::session::resolve $root $parts} path]} {incr skipped; continue}
        set tab [existing $path]
        if {$tab ne {}} {
            # Never reload, re-pin or move the caret of a live editor.
            incr reused
        } else {
            if {[catch {::ide::session::read_document $root $parts budget} doc]} {incr skipped; continue}
            set tab [::ide::ui::create $path $doc]
            ::ide::recent_ui::forget $path
            set w $tab.text
            set at [$w index $cursor]
            if {[$w compare $at > end-1c]} {set at end-1c}
            $w mark set insert $at
            $w see insert
            if {$pin} {::ide::ui::tab_pin_toggle $tab}
            incr new
        }
        if {$ordinal == [lindex $data 5]} {set wanted $tab}
    }
    if {$wanted eq {} && $before in [.editor tabs]} {set wanted $before}
    if {$wanted ne {}} {.editor select $wanted; ::ide::ui::selected}
    return [dict create opened $new reused $reused skipped $skipped]
}
proc ::ide::session_ui::restore {{chosen {}}} {
    set root $::ide::files::root
    if {$root eq {}} {.status configure -text "Open a project folder first"; return 0}
    if {$chosen eq {}} {
        set chosen [tk_getOpenFile -initialdir $root -filetypes {{{IDE session layout} {.idesession}} {{All files} *}}]
    }
    if {$chosen eq {}} {return 0}
    if {$root ne $::ide::files::root} {.status configure -text "Project changed; open layout again"; return 0}
    if {[catch {::ide::session::load $chosen} snapshot]} {
        tk_messageBox -parent . -icon error -message $snapshot
        return 0
    }
    set count [llength [lindex [dict get $snapshot data] 3]]
    if {[tk_messageBox -parent . -icon question -type yesno -message \
        "Open up to $count named files from this layout in $root? Existing editors and unsaved text are preserved."] ne "yes"} {return 0}
    if {[catch {
        if {$root ne $::ide::files::root || [::ide::session::load $chosen] ne $snapshot} {
            error "Layout or project changed; open layout again"
        }
        set result [apply $root [dict get $snapshot data]]
    } message]} {tk_messageBox -parent . -icon error -message $message; return 0}
    .status configure -text "Layout: [dict get $result opened] opened; [dict get $result reused] reused; [dict get $result skipped] skipped"
    return 1
}
