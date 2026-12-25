# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::recovery_ui {
    variable path {}
    variable expected {}
    variable timer {}
}
proc ::ide::recovery_ui::snapshot {} {
    set docs {}
    foreach tab [.editor tabs] {
        set doc [dict get $::ide::ui::documents $tab]
        lappend docs [list [dict get $doc path] [$tab.text get 1.0 end-1c] [dict get $doc eol] [dict get $doc bom]]
    }
    return [::ide::recovery::validate [list version 1 documents $docs]]
}
proc ::ide::recovery_ui::start {} {
    variable path
    variable expected
    variable timer
    if {$path ne {}} {tk_messageBox -message "Recovery is already enabled."; return}
    if {[tk_messageBox -icon warning -type yesno -message "Store editor contents (possibly sensitive) in a separate recovery file every 30 seconds? Originals are never overwritten."] ne "yes"} {return}
    set chosen [tk_getSaveFile -defaultextension .iderecovery]
    if {$chosen eq {}} {return}
    if {[catch {
        set chosen [file normalize $chosen]
        set expected [::ide::recovery::create $chosen [snapshot]]
    } message]} {
        tk_messageBox -icon error -message $message
        return
    }
    set path $chosen
    set timer [after 30000 ::ide::recovery_ui::tick]
}
proc ::ide::recovery_ui::tick {} {
    variable path
    variable expected
    variable timer {}
    if {$path eq {} || ![winfo exists .editor]} {return}
    if {[catch {::ide::recovery::update $path [snapshot] $expected} next]} {
        stop
        tk_messageBox -icon error -message "Recovery stopped: $next"
        return
    }
    set expected $next
    set timer [after 30000 ::ide::recovery_ui::tick]
}
proc ::ide::recovery_ui::stop {} {
    variable path {}
    variable expected {}
    variable timer
    if {$timer ne {}} {after cancel $timer; set timer {}}
}
proc ::ide::recovery_ui::restore {} {
    set chosen [tk_getOpenFile -filetypes {{{IDE recovery} {.iderecovery}} {{All files} *}}]
    if {$chosen eq {}} {return}
    if {[catch {::ide::recovery::restore_plan [::ide::recovery::load $chosen]} docs]} {
        tk_messageBox -icon error -message $docs
        return
    }
    if {[tk_messageBox -type yesno -icon question -message "Recover contents as new unsaved tabs? Original paths are not reused."] ne "yes"} {return}
    restore_tabs $docs
}
# Originals remain untouched; restored buffers are deliberately unsaved.
proc ::ide::recovery_ui::restore_tabs {docs} {
    set docs [::ide::recovery::restore_plan [list version 1 documents $docs]]
    set restored {}
    foreach entry $docs {
        lassign $entry original text eol bom
        set tab [::ide::ui::create {} [dict create text $text original {} eol $eol bom $bom]]
        $tab.text edit modified 1
        ::ide::ui::modified $tab
        lappend restored $tab
    }
    return $restored
}
