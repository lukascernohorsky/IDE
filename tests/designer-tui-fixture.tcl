# SPDX-License-Identifier: Apache-2.0
# A fixed inert test design, generated through the real IDE entry point.
set path $::env(IDE_TUI_FIXTURE)
set m [::ide::designer::new tui]
set m [::ide::designer::set_field $m root properties width 24]
set m [::ide::designer::set_field $m root properties height 9]
set m [::ide::designer::add $m label label root {text TERMINAL_FORM_OK}]
set m [::ide::designer::add $m button button root {text {Run [x] "\%"}}]
set m [::ide::designer::set_field $m button events click qa_callback]
set m [::ide::designer::add $m disabled checkbox root {text Locked enabled 0}]
set m [::ide::designer::add $m enabled checkbox root {text Enable}]
set m [::ide::designer::add $m first radio root {text First value 1}]
set m [::ide::designer::add $m second radio root {text Second value 0}]
set m [::ide::designer::add $m input entry root {width 8}]
::ide::designer_tui_export::write $m $path
# Independently specified screen contents, not copied from the renderer.
set expected [file rootname $path].txt
set f [open $expected wb]
try {
    foreach row [list TERMINAL_FORM_OK {[ Run [x] "\%" ]} {[ ] Locked (disabled)} {[ ] Enable} {(*) First} {( ) Second} {> } {} {}] {
        puts -nonewline $f "[format %-24s $row]\n"
    }
} finally {close $f}
foreach variant {empty disabled-only} {
    set d [file join [file dirname $path] $variant]
    file mkdir $d
    set extra [::ide::designer::new tui]
    if {$variant eq "disabled-only"} {
        set extra [::ide::designer::set_field $extra root properties enabled 0]
        set extra [::ide::designer::add $extra input entry root {value data width 25}]
        set extra [::ide::designer::add $extra select checkbox root {text Choice}]
    }
    ::ide::designer_tui_export::write $extra [file join $d form.c]
}
set d [file join [file dirname $path] unicode]
file mkdir $d
set m [::ide::designer::new tui]
set m [::ide::designer::set_field $m root properties width 24]
set m [::ide::designer::set_field $m root properties height 9]
set m [::ide::designer::add $m label label root [dict create text "UNICODE_FORM \u010c\u0159\u017e"]]
set m [::ide::designer::add $m entry entry root [dict create width 8 value "\u011b"]]
set m [::ide::designer::add $m corner label root [dict create width 1 text "\u017e"]]
set m [::ide::designer::set_field $m corner layout x 23]
set m [::ide::designer::set_field $m corner layout y 8]
::ide::designer_tui_export::write $m [file join $d form.c]
set f [open [file join $d form.txt] wb]
try {
    foreach row [list "UNICODE_FORM \u010c\u0159\u017e" "> \u011b" {} {} {} {} {} {} "[string repeat { } 23]\u017e"] {
        puts -nonewline $f [encoding convertto utf-8 "[format %-24s $row]\n"]
    }
} finally {close $f}
set d [file join [file dirname $path] choices]
file mkdir $d
set m [::ide::designer::new tui]
set m [::ide::designer::set_field $m root properties width 24]
set m [::ide::designer::set_field $m root properties height 9]
set m [::ide::designer::add $m list list root {text LIST_FORM_OK width 24 items {Alpha {Beta two} Gamma} value {Beta two}}]
set m [::ide::designer::add $m locked list root {text Locked width 24 items {One Two} enabled 0}]
set m [::ide::designer::add $m field entry root {width 8}]
::ide::designer_tui_export::write $m [file join $d form.c]
set f [open [file join $d form.txt] wb]
try {
    foreach row [list LIST_FORM_OK {  Alpha} {> Beta two} {  Gamma} {Locked (disabled)} {> One} {  Two} {> } {}] {
        puts -nonewline $f "[format %-24s $row]\n"
    }
} finally {close $f}

set d [file join [file dirname $path] scroll]
file mkdir $d
set m [::ide::designer::new tui]
set m [::ide::designer::set_field $m root properties width 24]
set m [::ide::designer::set_field $m root properties height 9]
set m [::ide::designer::add $m list list root [dict create text SCROLL_FORM_OK width 24 height 3 items [list "\u010caj" {Beta longer} Gamma D Epsilon] value Gamma]]
set m [::ide::designer::add $m locked list root {text Locked width 24 height 2 items {One Two} enabled 0}]
set m [::ide::designer::add $m field entry root {width 8}]
set m [::ide::designer::add $m next list root {text Next width 12 height 2 items {First Second} value Second}]
::ide::designer_tui_export::write $m [file join $d form.c]
set f [open [file join $d form.txt] wb]
try {
    foreach row [list SCROLL_FORM_OK {  Beta longer} {> Gamma} {Locked (disabled)} {> One} {> } Next {> Second} {}] {
        puts -nonewline $f "[format %-24s $row]\n"
    }
} finally {close $f}

# A static table shares the fixed-cell plan with the independent native C
# renderer; the expected output is specified independently.
set d [file join [file dirname $path] table]
file mkdir $d
set m [::ide::designer::new tui]
set m [::ide::designer::set_field $m root properties width 24]
set m [::ide::designer::set_field $m root properties height 9]
set m [::ide::designer::add $m t table root [dict create text TABLE_FORM_OK width 24 columns {Name Qty} rows [list [list "\u010caj" 1] [list Alpha 22]]]]
set m [::ide::designer::add $m field entry root {width 8}]
::ide::designer_tui_export::write $m [file join $d form.c]
set f [open [file join $d form.txt] wb]
try {
    foreach row [list TABLE_FORM_OK {Name  | Qty} {------+----} "\u010caj   | 1" {Alpha | 22} {> } {} {} {}] {
        puts -nonewline $f [encoding convertto utf-8 "[format %-24s $row]\n"]
    }
} finally {close $f}
