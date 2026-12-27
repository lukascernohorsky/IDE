# SPDX-License-Identifier: Apache-2.0
# Byte-array inputs, not Tcl character counts. This is a conservative
# planning heuristic, NOT a tokenizer or a provider-measured count.
# Four bytes per estimated token, rounded per message; eight tokens per
# message and eight per conversation for estimated template overhead.
# Actual templates and tokenizers vary, so this is not a guaranteed bound.
namespace eval ::ide::ai_context {}
proc ::ide::ai_context::cost {bytes} {
    expr {8 + ([string length $bytes] + 3) / 4}
}
proc ::ide::ai_context::plan {model history prompt cfg} {
    set cfg [::ide::ai_config::validate $cfg]
    set cap [dict get $cfg context]
    set window [dict get $cfg tokens]
    set reserve [dict get $cfg reserve]
    set bytes [expr {[string length $model] + [string length $prompt]}]
    set estimate [expr {8 + [cost $prompt]}]
    if {$bytes > $cap || $estimate + $reserve > $window} {
        error "Context limit reached: current message does not fit"
    }
    if {[llength $history] % 2} {error "Invalid conversation history"}
    # Walk backwards; keep only a contiguous suffix of whole turns.
    # No partial message, no orphan assistant, no implicit system prompt.
    set first [llength $history]
    for {set i [expr {$first-2}]} {$i >= 0} {incr i -2} {
        lassign [lindex $history $i] role user
        lassign [lindex $history [expr {$i+1}]] other assistant
        if {$role ne "user" || $other ne "assistant"} {
            error "Invalid conversation history"
        }
        set b [expr {[string length $user] + [string length $assistant]}]
        set t [expr {[cost $user] + [cost $assistant]}]
        if {$bytes+$b > $cap || $estimate+$t+$reserve > $window ||
            [llength $history]-$i+1 > 1024} {break}
        incr bytes $b
        incr estimate $t
        set first $i
    }
    set kept [lrange $history $first end]
    return [dict create history $kept messages [concat $kept [list [list user $prompt]]] bytes $bytes estimated $estimate reserve $reserve window $window dropped [expr {$first/2}]]
}

# Provider-reported observations are separate from planning estimates. A
# missing field is never a measured zero, and this UI never derives counts.
proc ::ide::ai_context::completion_label {details} {
    if {$details eq {} || [catch {llength $details} n] || $n!=4} {return "Measured usage: unavailable"}
    lassign $details input output cached uncached
    foreach field $details {
        if {$field ne {} && ![regexp {^(0|[1-9][0-9]{0,19})$} $field]} {
            return "Measured usage: unavailable"
        }
    }
    if {$input ne {} && $cached ne {} && $cached>$input} {return "Measured usage: unavailable"}
    if {$uncached ne {} && ($input eq {} || $cached eq {} || $uncached!=$input-$cached)} {
        return "Measured usage: unavailable"
    }
    set shown {}
    foreach field $details {lappend shown [expr {$field eq {} ? "not reported" : $field}]}
    lassign $shown input output cached uncached
    return "Measured usage: input $input; output $output; cached input $cached (subset); uncached input $uncached"
}
