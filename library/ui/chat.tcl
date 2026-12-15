# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::chat {
    variable endpoint http://127.0.0.1:11434/api/chat
    variable model {}
    variable active 0
    variable status Idle
    variable history {}
    variable session {}
    variable pending {}
    variable reply {}
    variable timer {}
}
proc ::ide::chat::append_text {value} {
    .ai.output configure -state normal
    .ai.output insert end $value
    # Bound even the visible transcript, including failed attempts.
    if {[.ai.output count -chars 1.0 end] > 2097152} {
        .ai.output delete 1.0 "end - 1048576 chars"
    }
    .ai.output configure -state disabled
    .ai.output see end
}
proc ::ide::chat::controls {busy} {
    foreach w {.ai.endpoint .ai.model .ai.send .ai.clear .ai.prompt} {
        $w configure -state [expr {$busy ? "disabled" : "normal"}]
    }
    .ai.stop configure -state [expr {$busy ? "normal" : "disabled"}]
}
proc ::ide::chat::clear {} {
    variable active; variable history; variable session
    if {$active} {return}
    set history {}; set session {}
    .ai.output configure -state normal
    .ai.output delete 1.0 end
    .ai.output configure -state disabled
}
proc ::ide::chat::open {} {
    if {[winfo exists .ai]} {wm deiconify .ai; raise .ai; return}
    toplevel .ai
    wm title .ai "Local AI chat"
    wm geometry .ai 640x560
    wm protocol .ai WM_DELETE_WINDOW ::ide::chat::close
    ttk::label .ai.el -text "Ollama chat URL"
    ttk::entry .ai.endpoint -textvariable ::ide::chat::endpoint
    ttk::label .ai.ml -text Model
    ttk::entry .ai.model -textvariable ::ide::chat::model
    text .ai.output -wrap word -state disabled -yscrollcommand {.ai.scroll set}
    ttk::scrollbar .ai.scroll -command {.ai.output yview}
    text .ai.prompt -height 4 -wrap word
    ttk::button .ai.send -text Send -command ::ide::chat::send
    ttk::button .ai.stop -text Stop -command ::ide::chat::stop
    ttk::button .ai.clear -text Clear -command ::ide::chat::clear
    ttk::label .ai.status -textvariable ::ide::chat::status -wraplength 580
    grid .ai.el -row 0 -column 0 -sticky w
    grid .ai.endpoint -row 0 -column 1 -columnspan 3 -sticky ew
    grid .ai.ml -row 1 -column 0 -sticky w
    grid .ai.model -row 1 -column 1 -columnspan 3 -sticky ew
    grid .ai.output -row 2 -column 0 -columnspan 3 -sticky nsew
    grid .ai.scroll -row 2 -column 3 -sticky ns
    grid .ai.prompt -row 3 -column 0 -columnspan 4 -sticky ew
    grid .ai.send -row 4 -column 0 -sticky ew
    grid .ai.stop -row 4 -column 1 -sticky ew
    grid .ai.clear -row 4 -column 2 -sticky ew
    grid .ai.status -row 5 -column 0 -columnspan 4 -sticky ew
    grid columnconfigure .ai 2 -weight 1
    grid rowconfigure .ai 2 -weight 1
    controls 0
}
proc ::ide::chat::send {} {
    variable endpoint; variable model; variable active; variable status
    variable history; variable session; variable pending; variable reply
    if {$active} {return}
    set prompt [.ai.prompt get 1.0 end-1c]
    if {[string trim $prompt] eq {} || [string trim $model] eq {}} {
        set status "Enter a model and message"; return
    }
    if {$session ne [list $endpoint $model]} {
        clear
        set session [list $endpoint $model]
    }
    set pending [encoding convertto utf-8 $prompt]
    set messages [concat $history [list [list user $pending]]]
    set modelBytes [encoding convertto utf-8 $model]
    set total [string length $modelBytes]
    foreach m $messages {incr total [string length [lindex $m 1]]}
    if {$total > 1048576 || [llength $messages] > 1024} {
        set status "Context limit reached; clear the conversation"; return
    }
    if {[catch {::ide::ai_async start $endpoint 120000 $modelBytes $messages} err]} {
        set status $err; return
    }
    set reply {}; set active 1; set status Generating
    append_text "You: $prompt\nAssistant: "
    .ai.prompt delete 1.0 end
    controls 1
    schedule
}
proc ::ide::chat::schedule {} {
    variable timer
    set timer [after 25 ::ide::chat::poll]
}
proc ::ide::chat::poll {} {
    variable timer {}; variable active; variable status
    variable history; variable pending; variable reply
    if {!$active} {return}
    lassign [::ide::ai_async poll] bytes done code http message
    if {[string length $bytes]} {
        # The C worker publishes complete UTF-8 provider events.
        set text [encoding convertfrom utf-8 $bytes]
        append reply $bytes
        if {[winfo exists .ai]} {append_text $text}
    }
    if {!$done} {schedule; return}
    set active 0
    if {$code == 0} {
        lappend history [list user $pending] [list assistant [binary format a* $reply]]
        set status Complete
    } else {
        set status $message
        if {$http} {append status " (HTTP $http)"}
        if {[winfo exists .ai]} {append_text "\n\[Incomplete: $status\]"}
    }
    set pending {}; set reply {}
    if {[winfo exists .ai]} {
        append_text "\n\n"
        controls 0
        if {[wm state .ai] eq "withdrawn"} {destroy .ai; set history {}; variable session {}}
    }
}
proc ::ide::chat::stop {} {
    variable active; variable status
    if {$active} {::ide::ai_async cancel; set status Cancelling}
}
proc ::ide::chat::close {} {
    variable active; variable history; variable session
    if {$active} {stop; wm withdraw .ai} else {
        destroy .ai
        set history {}; set session {}
    }
}
