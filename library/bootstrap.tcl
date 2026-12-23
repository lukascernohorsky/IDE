# SPDX-License-Identifier: Apache-2.0
source [file join $::ide::library core document.tcl]
if {$::ide::ai_enabled} {
    source [file join $::ide::library core ai_config.tcl]
    source [file join $::ide::library core ai_context.tcl]
}
source [file join $::ide::library core project.tcl]
source [file join $::ide::library core syntax.tcl]
source [file join $::ide::library core search.tcl]
source [file join $::ide::library core recovery.tcl]
source [file join $::ide::library core process.tcl]
source [file join $::ide::library core screen.tcl]
source [file join $::ide::library core tasks.tcl]
if {!$::ide::headless} {
    source [file join $::ide::library ui main.tcl]
    source [file join $::ide::library ui files.tcl]
    if {$::ide::ai_enabled} {source [file join $::ide::library ui chat.tcl]}
    source [file join $::ide::library ui project.tcl]
    source [file join $::ide::library ui syntax.tcl]
    source [file join $::ide::library ui search.tcl]
    source [file join $::ide::library ui recovery.tcl]
    source [file join $::ide::library ui tasks.tcl]
    source [file join $::ide::library ui terminal.tcl]
    ::ide::ui::start
}
