# SPDX-License-Identifier: Apache-2.0
source [file join $::ide::library core document.tcl]
if {!$::ide::headless} {
    source [file join $::ide::library ui main.tcl]
    ::ide::ui::start
}
