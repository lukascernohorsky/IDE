# SPDX-License-Identifier: Apache-2.0
# Tcltest's normal cleanup exits with status 0 in a noninteractive Tk
# process. Preserve the result and let our test entry point own exit.
proc finishGuiTests {} {
    set failed $::tcltest::numTests(Failed)
    ::tcltest::testConstraint interactive 1
    ::tcltest::cleanupTests
    if {[llength [info commands destroy]]} {destroy .}
    # Returning to the native entry point lets it delete the interpreter and
    # finalize Tcl after the last window has been destroyed. Do not exit
    # from inside Tcl and skip application-owned cleanup.
    if {$failed != 0} {error "$failed GUI tests failed"}
    return
}
