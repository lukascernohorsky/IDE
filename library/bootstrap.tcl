# SPDX-License-Identifier: Apache-2.0
source -encoding utf-8 [file join $::ide::library core document.tcl]
source -encoding utf-8 [file join $::ide::library core compare.tcl]
source -encoding utf-8 [file join $::ide::library core view.tcl]
if {$::ide::ai_enabled} {
    source -encoding utf-8 [file join $::ide::library core ai_config.tcl]
    source -encoding utf-8 [file join $::ide::library core ai_context.tcl]
}
source -encoding utf-8 [file join $::ide::library core project.tcl]
source -encoding utf-8 [file join $::ide::library core syntax.tcl]
source -encoding utf-8 [file join $::ide::library core search.tcl]
source -encoding utf-8 [file join $::ide::library core quickopen.tcl]
source -encoding utf-8 [file join $::ide::library core recovery.tcl]
source -encoding utf-8 [file join $::ide::library core process.tcl]
source -encoding utf-8 [file join $::ide::library core screen.tcl]
source -encoding utf-8 [file join $::ide::library core tasks.tcl]
if {!$::ide::headless} {
    source -encoding utf-8 [file join $::ide::library ui main.tcl]
    source -encoding utf-8 [file join $::ide::library ui files.tcl]
    if {$::ide::ai_enabled} {source -encoding utf-8 [file join $::ide::library ui chat.tcl]}
    source -encoding utf-8 [file join $::ide::library ui project.tcl]
    source -encoding utf-8 [file join $::ide::library ui syntax.tcl]
    source -encoding utf-8 [file join $::ide::library ui search.tcl]
    source -encoding utf-8 [file join $::ide::library ui quickopen.tcl]
    source -encoding utf-8 [file join $::ide::library ui recent.tcl]
    source -encoding utf-8 [file join $::ide::library ui editors.tcl]
    source -encoding utf-8 [file join $::ide::library ui navigation.tcl]
    source -encoding utf-8 [file join $::ide::library ui delimiters.tcl]
    source -encoding utf-8 [file join $::ide::library ui bookmarks.tcl]
    source -encoding utf-8 [file join $::ide::library ui find-results.tcl]
    source -encoding utf-8 [file join $::ide::library ui open-replace.tcl]
    source -encoding utf-8 [file join $::ide::library ui open-search.tcl]
    source -encoding utf-8 [file join $::ide::library ui project-matches.tcl]
    source -encoding utf-8 [file join $::ide::library ui compare.tcl]
    source -encoding utf-8 [file join $::ide::library ui recovery.tcl]
    source -encoding utf-8 [file join $::ide::library ui tasks.tcl]
    source -encoding utf-8 [file join $::ide::library ui terminal.tcl]
    ::ide::ui::start
}
