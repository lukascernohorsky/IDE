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

# Tk reports tags in increasing priority. A toolkit may maintain its own
# directional tags (Tk 9 bidi tags, for example), so assert the ordering
# of the application-owned display tags rather than globally last tag.
# Missing selected or required lower tags are failures, not exclusions.
proc qa_tag_priority_above {tags selected lowerTags} {
    set at [lsearch -exact $tags $selected]
    if {$at < 0} {return 0}
    foreach tag $lowerTags {
        set lower [lsearch -exact $tags $tag]
        if {$lower < 0 || $lower >= $at} {return 0}
    }
    return 1
}
