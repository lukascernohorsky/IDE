# SPDX-License-Identifier: Apache-2.0
# Test the actual VCS UI completion/launch state machine without a display.
# Widget and process callbacks are inert, so a premature idle gap is
# deterministic rather than dependent on a scheduler race.
proc qa_branch_refresh_state {uiScript operation} {
    set child [interp create]
    try {
        $child eval [list source $uiScript]
        $child eval {
            namespace eval ::ide::files {variable root /ordinary-fixture}
            namespace eval ::ide::vcs {variable calls {}}
            namespace eval ::ide::git_ui {}
            proc ::winfo {command args} {
                if {$command ne "exists"} {error "Unexpected widget query"}
                expr {[lindex $args 0] in {.vcs .vcs.gittool}}
            }
            proc ::.vcs.pane.files.list {operation args} {
                if {$operation eq "children"} {return {}}
                if {$operation eq "delete"} {return}
                error "Unexpected tree operation"
            }
            proc ::ide::vcs_ui::set_controls {running} {
                set ::ide::vcs_ui::busy $running
            }
            proc ::ide::vcs_ui::show {output} {}
            proc ::ide::vcs_ui::indicators {rows} {}
            proc ::ide::git_ui::open {tool} {
                ::ide::vcs_ui::start $tool {}
            }
            proc ::ide::git_ui::result {operation output} {
                set ::refresh_result [list $operation $output]
            }
            proc ::ide::vcs::launch {context op arguments callback} {
                variable calls
                lappend calls [list $op $callback]
                return [llength $calls]
            }
            set ::ide::vcs_ui::root /ordinary-fixture
            set ::ide::vcs_ui::folder /ordinary-fixture
            set ::ide::vcs_ui::kind git
            set ::ide::vcs_ui::busy 1
            set ::ide::vcs_ui::serial 1
        }
        $child eval [list ::ide::vcs_ui::done 1 $operation 1 0 "Mutation completed"]
        set first [$child eval {
            list $::ide::vcs_ui::busy [lindex [lindex $::ide::vcs::calls end] 0]
        }]
        $child eval {
            lassign [lindex $::ide::vcs::calls end] op callback
            {*}$callback 2 0 {}
        }
        # The next asynchronous refresh must already have been launched.
        # Do not call update to hide an early idle/control-enable gap.
        set second [$child eval {
            list $::ide::vcs_ui::busy [lindex [lindex $::ide::vcs::calls end] 0]
        }]
        if {$second ne {1 branches}} {
            error "Stale branch refresh gap: $second"
        }
        set final [$child eval {
            lassign [lindex $::ide::vcs::calls end] op callback
            {*}$callback 3 0 {updated branches}
            list $::ide::vcs_ui::busy $::refresh_result
        }]
        return [list $first $second $final]
    } finally {
        interp delete $child
    }
}
