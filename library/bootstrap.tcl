# SPDX-License-Identifier: Apache-2.0
source [file join $::ide::library core document.tcl]
source [file join $::ide::library core ai_config.tcl]
source [file join $::ide::library core ai_context.tcl]
if {!$::ide::headless} {
    source [file join $::ide::library ui main.tcl]
    source [file join $::ide::library ui files.tcl]
    source [file join $::ide::library ui chat.tcl]
    ::ide::ui::start
}
