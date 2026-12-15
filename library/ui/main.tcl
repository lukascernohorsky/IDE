# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::ui {
    variable path {}
    variable original {}
    variable eol "\n"
    variable bom 0
}

proc ::ide::ui::title {} {
    variable path
    set name [expr {$path eq {} ? "Untitled" : [file tail $path]}]
    set mark [expr {[.editor.text edit modified] ? "*" : ""}]
    wm title . "$mark$name - IDE"
}

proc ::ide::ui::may_discard {} {
    if {![.editor.text edit modified]} {return 1}
    set choice [tk_messageBox -type yesnocancel -icon question -message "Save changes before continuing?"]
    if {$choice eq "cancel"} {return 0}
    if {$choice eq "yes"} {return [save]}
    return 1
}

proc ::ide::ui::new {} {
    if {![may_discard]} {return}
    variable path {}; variable original {}; variable eol "\n"; variable bom 0
    .editor.text delete 1.0 end
    .editor.text edit reset
    .editor.text edit modified 0
    title
}

proc ::ide::ui::open_file {} {
    if {![may_discard]} {return}
    set chosen [tk_getOpenFile]
    if {$chosen eq {}} {return}
    if {[catch {::ide::document::read $chosen} doc]} {
        tk_messageBox -icon error -message $doc
        return
    }
    variable path $chosen
    variable original [dict get $doc original]
    variable eol [dict get $doc eol]
    variable bom [dict get $doc bom]
    .editor.text delete 1.0 end
    .editor.text insert 1.0 [dict get $doc text]
    .editor.text edit reset
    .editor.text edit modified 0
    title
}

proc ::ide::ui::save {{as 0}} {
    variable path; variable original; variable eol; variable bom
    set chosen $path
    if {$as || $chosen eq {}} {set chosen [tk_getSaveFile]}
    if {$chosen eq {}} {return 0}
    set check [expr {$path ne {} && [file normalize $chosen] eq [file normalize $path]}]
    if {[catch {::ide::document::save $chosen [.editor.text get 1.0 end-1c] $eol $bom $original $check} result]} {
        tk_messageBox -icon error -message $result
        return 0
    }
    set path $chosen
    set original $result
    .editor.text edit modified 0
    title
    return 1
}

proc ::ide::ui::quit {} {
    if {[may_discard]} {destroy .}
}

proc ::ide::ui::start {} {
    wm geometry . 900x600
    wm protocol . WM_DELETE_WINDOW ::ide::ui::quit
    menu .menubar
    . configure -menu .menubar
    menu .menubar.file -tearoff 0
    .menubar add cascade -label File -menu .menubar.file
    .menubar.file add command -label New -command ::ide::ui::new
    .menubar.file add command -label Open -command ::ide::ui::open_file
    .menubar.file add command -label Save -command ::ide::ui::save
    .menubar.file add command -label "Save As" -command {::ide::ui::save 1}
    .menubar.file add separator
    .menubar.file add command -label Exit -command ::ide::ui::quit
    .menubar add command -label "AI Chat" -command ::ide::chat::open
    ttk::frame .editor
    text .editor.text -undo 1 -wrap none -font TkFixedFont \
        -yscrollcommand {.editor.y set} -xscrollcommand {.editor.x set}
    ttk::scrollbar .editor.y -orient vertical -command {.editor.text yview}
    ttk::scrollbar .editor.x -orient horizontal -command {.editor.text xview}
    grid .editor.text .editor.y -sticky nsew
    grid .editor.x -sticky ew
    grid rowconfigure .editor 0 -weight 1
    grid columnconfigure .editor 0 -weight 1
    pack .editor -fill both -expand 1
    bind .editor.text <<Modified>> ::ide::ui::title
    set modifier [expr {[tk windowingsystem] eq "aqua" ? "Command" : "Control"}]
    foreach {key command} {n ::ide::ui::new o ::ide::ui::open_file s ::ide::ui::save} {
        bind . <$modifier-$key> "$command; break"
    }
    focus .editor.text
    title
}
