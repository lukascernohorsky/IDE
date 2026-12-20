# SPDX-License-Identifier: Apache-2.0
source [file join $::ide::library core document.tcl]
source [file join $::ide::library core ai_config.tcl]
source [file join $::ide::library core ai_context.tcl]
source [file join $::ide::library core project.tcl]
source [file join $::ide::library core syntax.tcl]
if {!$::ide::headless} {
    source [file join $::ide::library ui main.tcl]
    source [file join $::ide::library ui files.tcl]
    source [file join $::ide::library ui chat.tcl]
    source [file join $::ide::library ui project.tcl]
    source [file join $::ide::library ui syntax.tcl]
    ::ide::ui::start
}
