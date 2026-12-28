# SPDX-License-Identifier: Apache-2.0
# A fixed inert test design, generated through the real IDE entry point.
set path $::env(IDE_TUI_FIXTURE)
set m [::ide::designer::new tui]
set m [::ide::designer::set_field $m root properties width 24]
set m [::ide::designer::set_field $m root properties height 9]
set m [::ide::designer::add $m label label root {text TERMINAL_FORM_OK}]
set m [::ide::designer::add $m button button root {text {Run [x] "\%"}}]
set m [::ide::designer::set_field $m button events click qa_callback]
::ide::designer_tui_export::write $m $path
# Independently specified screen contents, not copied from the renderer.
set expected [file rootname $path].txt
set f [open $expected wb]
try {
    foreach row [list TERMINAL_FORM_OK {[ Run [x] "\%" ]} {} {} {} {} {} {} {}] {
        puts -nonewline $f "[format %-24s $row]\n"
    }
} finally {close $f}
