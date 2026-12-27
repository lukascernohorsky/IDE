# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::chat {
    variable endpoint http://127.0.0.1:11434/api/chat
    variable model {}
    variable provider ollama
    variable timeout 120000
    variable context 1048576
    variable tokens 32768
    variable reserve 4096
    variable usage {Token estimate: not calculated}
    variable sent_history {}
    variable loaded 0
    variable mode chat
    variable active 0
    variable status Idle
    variable history {}
    variable session {}
    variable pending {}
    variable reply {}
    variable timer {}
    variable runtime_generation 0
    variable runtime_request -1
    variable runtime_observation {}
    variable runtime_label {Runtime context: not checked}
    variable model_observation {}
    variable model_label {Model context: not checked}
}
# Invalidate on every workspace/configuration write, even if a selection
# changes away and back before a worker finishes. Observations are session-only.
proc ::ide::chat::runtime_changed {args} {
    variable runtime_generation
    variable runtime_observation
    variable model_observation
    incr runtime_generation
    set runtime_observation {}
    set model_observation {}
    runtime_display
    model_display
    if {[winfo exists .ai.runtime]} {runtime_control}
}
proc ::ide::chat::runtime_display {} {
    variable runtime_observation
    variable runtime_label
    variable provider
    if {$provider ne "ollama" || ![::ide::ai_async runtime_supported]} {
        set runtime_label "Runtime context: unavailable for this provider/build"
    } elseif {$runtime_observation eq {}} {
        set runtime_label "Runtime context: not checked"
    } else {
        lassign $runtime_observation loaded limit
        if {!$loaded} {
            set runtime_label "Runtime context: selected model not loaded"
        } elseif {!$limit} {
            set runtime_label "Runtime context: loaded; capacity not reported"
        } else {
            set runtime_label "Runtime context: $limit tokens reported (last refresh)"
        }
    }
}
proc ::ide::chat::model_display {} {
    variable model_observation; variable model_label; variable provider
    if {$provider ne "ollama" || ![::ide::ai_async model_context_supported]} {
        set model_label "Model context: unavailable for this provider/build"
    } elseif {$model_observation eq {}} {
        set model_label "Model context: not checked"
    } else {
        lassign $model_observation maximum serving
        set model_label "Model maximum: "
        append model_label [expr {$maximum ? "$maximum tokens" : "not reported"}]
        append model_label "; serving limit: " [expr {$serving ? "$serving tokens" : "not reported"}]
        append model_label " (last refresh)"
    }
}
proc ::ide::chat::runtime_control {} {
    variable active; variable provider
    .ai.runtime configure -state [expr {$active || $provider ne "ollama" ||
        ![::ide::ai_async runtime_supported] ? "disabled" : "normal"}]
    .ai.model_context configure -state [expr {$active || $provider ne "ollama" ||
        ![::ide::ai_async model_context_supported] ? "disabled" : "normal"}]
}
proc ::ide::chat::refresh_runtime {} {
    variable active; variable status; variable mode; variable reply
    variable runtime_generation; variable runtime_request
    if {$active} {return}
    if {[catch {
        set cfg [settings]
        set url [::ide::ai_config::runtime_url $cfg]
        ::ide::ai_async runtime $url [dict get $cfg timeout] [encoding convertto utf-8 [dict get $cfg model]]
    } message]} {set status $message; return}
    set runtime_request $runtime_generation
    set mode runtime; set reply {}; set active 1
    set status "Refreshing selected Ollama model runtime context"
    controls 1
    schedule
}
proc ::ide::chat::refresh_model_context {} {
    variable active; variable status; variable mode; variable reply
    variable runtime_generation; variable runtime_request
    if {$active} {return}
    if {[catch {
        set cfg [settings]
        set url [::ide::ai_config::model_context_url $cfg]
        ::ide::ai_async model_context $url [dict get $cfg timeout] [encoding convertto utf-8 [dict get $cfg model]]
    } message]} {set status $message; return}
    set runtime_request $runtime_generation
    set mode model_context; set reply {}; set active 1
    set status "Refreshing selected Ollama model context"
    controls 1
    schedule
}
foreach field {provider endpoint model timeout context tokens reserve} {
    trace add variable ::ide::chat::$field write ::ide::chat::runtime_changed
}
trace add variable ::ide::files::root write ::ide::chat::runtime_changed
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
    foreach w {.ai.endpoint .ai.model .ai.send .ai.clear .ai.prompt .ai.timeout .ai.context .ai.tokens .ai.reserve .ai.save .ai.refresh} {
        $w configure -state [expr {$busy ? "disabled" : "normal"}]
    }
    .ai.provider configure -state [expr {$busy ? "disabled" : "readonly"}]
    .ai.stop configure -state [expr {$busy ? "normal" : "disabled"}]
    runtime_control
}
proc ::ide::chat::clear {} {
    variable active; variable history; variable session
    if {$active} {return}
    set history {}; set session {}
    variable usage {Token estimate: not calculated}
    .ai.output configure -state normal
    .ai.output delete 1.0 end
    .ai.output configure -state disabled
}
proc ::ide::chat::settings {} {
    variable endpoint; variable model; variable timeout; variable context; variable provider
    variable tokens; variable reserve
    return [::ide::ai_config::validate [list version 3 provider $provider endpoint $endpoint model $model timeout $timeout context $context tokens $tokens reserve $reserve]]
}
proc ::ide::chat::load_settings {} {
    variable loaded; variable status
    if {$loaded} {return}
    set loaded 1
    if {[catch {::ide::ai_config::load [::ide::ai_config::path]} cfg]} {
        set status "Invalid saved AI settings; defaults retained"
        return
    }
    foreach k {provider endpoint model timeout context tokens reserve} {
        variable $k
        set $k [dict get $cfg $k]
    }
}
proc ::ide::chat::save_settings {} {
    variable active; variable status
    if {$active} {return}
    if {[catch {settings} cfg]} {set status $cfg; return}
    if {[catch {::ide::ai_config::save [::ide::ai_config::path] $cfg}]} {
        set status "Cannot save AI settings"; return
    }
    set status "AI settings saved"
}
proc ::ide::chat::refresh {} {
    variable active; variable status; variable mode; variable reply; variable timeout; variable provider
    if {$active} {return}
    if {[catch {::ide::ai_config::tags_url [settings]} url]} {set status $url; return}
    set op [expr {$provider eq "llama" ? "models_llama" : "models"}]
    if {[catch {::ide::ai_async $op $url $timeout} err]} {set status $err; return}
    set mode models; set reply {}; set active 1; set status "Loading models"
    .ai.model configure -values {}
    controls 1
    schedule
}
proc ::ide::chat::provider_changed {} {
    variable active; variable provider; variable endpoint; variable model; variable status
    if {$active} {return}
    clear
    set model {}
    .ai.model configure -values {}
    set endpoint [expr {$provider eq "llama" ? "http://127.0.0.1:8080/v1/chat/completions" : "http://127.0.0.1:11434/api/chat"}]
    set status "Provider changed; review endpoint and select model"
}
proc ::ide::chat::open {} {
    load_settings
    if {[winfo exists .ai]} {wm deiconify .ai; raise .ai; return}
    toplevel .ai
    wm title .ai "Local AI chat"
    wm geometry .ai 640x560
    wm protocol .ai WM_DELETE_WINDOW ::ide::chat::close
    ttk::label .ai.pl -text Provider
    ttk::combobox .ai.provider -state readonly -values {ollama llama} -textvariable ::ide::chat::provider
    bind .ai.provider <<ComboboxSelected>> ::ide::chat::provider_changed
    ttk::label .ai.el -text "Chat URL"
    ttk::entry .ai.endpoint -textvariable ::ide::chat::endpoint
    ttk::label .ai.ml -text Model
    ttk::combobox .ai.model -textvariable ::ide::chat::model
    ttk::button .ai.refresh -text "List models" -command ::ide::chat::refresh
    ttk::button .ai.save -text "Save settings" -command ::ide::chat::save_settings
    ttk::label .ai.tl -text "Timeout (ms)"
    ttk::entry .ai.timeout -textvariable ::ide::chat::timeout
    ttk::label .ai.cl -text "Context (bytes)"
    ttk::entry .ai.context -textvariable ::ide::chat::context
    text .ai.output -wrap word -state disabled -yscrollcommand {.ai.scroll set}
    ttk::scrollbar .ai.scroll -command {.ai.output yview}
    text .ai.prompt -height 4 -wrap word
    ttk::button .ai.send -text Send -command ::ide::chat::send
    ttk::button .ai.stop -text Stop -command ::ide::chat::stop
    ttk::button .ai.clear -text Clear -command ::ide::chat::clear
    ttk::label .ai.kl -text "Configured tokens"
    ttk::entry .ai.tokens -textvariable ::ide::chat::tokens
    ttk::label .ai.rl -text "Reply reserve"
    ttk::entry .ai.reserve -textvariable ::ide::chat::reserve
    ttk::label .ai.usage -textvariable ::ide::chat::usage -wraplength 580
    ttk::button .ai.runtime -text "Refresh runtime (/api/ps)" -command ::ide::chat::refresh_runtime
    ttk::label .ai.runtime_label -textvariable ::ide::chat::runtime_label -wraplength 580
    ttk::button .ai.model_context -text "Model context (/api/show)" -command ::ide::chat::refresh_model_context
    ttk::label .ai.model_label -textvariable ::ide::chat::model_label -wraplength 580
    ttk::label .ai.status -textvariable ::ide::chat::status -wraplength 580
    grid .ai.el -row 0 -column 0 -sticky w
    grid .ai.endpoint -row 0 -column 1 -columnspan 3 -sticky ew
    grid .ai.ml -row 1 -column 0 -sticky w
    grid .ai.model -row 1 -column 1 -columnspan 2 -sticky ew
    grid .ai.refresh -row 1 -column 3 -sticky ew
    grid .ai.output -row 2 -column 0 -columnspan 3 -sticky nsew
    grid .ai.scroll -row 2 -column 3 -sticky ns
    grid .ai.prompt -row 3 -column 0 -columnspan 4 -sticky ew
    grid .ai.send -row 4 -column 0 -sticky ew
    grid .ai.stop -row 4 -column 1 -sticky ew
    grid .ai.clear -row 4 -column 2 -sticky ew
    grid .ai.tl -row 5 -column 0 -sticky w
    grid .ai.timeout -row 5 -column 1 -sticky ew
    grid .ai.cl -row 6 -column 0 -sticky w
    grid .ai.context -row 6 -column 1 -sticky ew
    grid .ai.save -row 6 -column 2 -columnspan 2 -sticky ew
    grid .ai.pl -row 7 -column 0 -sticky w
    grid .ai.provider -row 7 -column 1 -columnspan 3 -sticky ew
    grid .ai.kl -row 8 -column 0 -sticky w
    grid .ai.tokens -row 8 -column 1 -sticky ew
    grid .ai.rl -row 8 -column 2 -sticky w
    grid .ai.reserve -row 8 -column 3 -sticky ew
    grid .ai.usage -row 9 -column 0 -columnspan 4 -sticky ew
    grid .ai.runtime -row 10 -column 0 -columnspan 2 -sticky ew
    grid .ai.model_context -row 10 -column 2 -columnspan 2 -sticky ew
    grid .ai.runtime_label -row 11 -column 0 -columnspan 4 -sticky ew
    grid .ai.model_label -row 12 -column 0 -columnspan 4 -sticky ew
    grid .ai.status -row 13 -column 0 -columnspan 4 -sticky ew
    grid columnconfigure .ai 2 -weight 1
    grid rowconfigure .ai 2 -weight 1
    runtime_display
    model_display
    controls 0
}
proc ::ide::chat::send {} {
    variable endpoint; variable model; variable active; variable status
    variable history; variable session; variable pending; variable reply
    variable timeout; variable context; variable mode; variable provider
    variable usage; variable sent_history
    if {$active} {return}
    if {[catch {settings} cfg]} {set status $cfg; return}
    set prompt [.ai.prompt get 1.0 end-1c]
    if {[string trim $prompt] eq {} || [string trim $model] eq {}} {
        set status "Enter a model and message"; return
    }
    if {$session ne [list $provider $endpoint $model]} {
        clear
        set session [list $provider $endpoint $model]
    }
    set promptBytes [encoding convertto utf-8 $prompt]
    set modelBytes [encoding convertto utf-8 $model]
    if {[catch {::ide::ai_context::plan $modelBytes $history $promptBytes $cfg} plan]} {
        set status $plan; return
    }
    set messages [dict get $plan messages]
    set usage "Estimated input [dict get $plan estimated] + reserve [dict get $plan reserve] / [dict get $plan window] tokens; [dict get $plan dropped] old turns omitted. Not measured."
    set op [expr {$provider eq "llama" ? "start_llama" : "start"}]
    if {[catch {::ide::ai_async $op $endpoint $timeout $modelBytes $messages} err]} {
        set status $err; return
    }
    set pending $promptBytes
    set sent_history [dict get $plan history]
    set mode chat; set reply {}; set active 1; set status Generating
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
    variable history; variable pending; variable reply; variable mode
    variable sent_history; variable context; variable usage
    if {!$active} {return}
    lassign [::ide::ai_async poll] bytes done code http message
    if {$mode eq "runtime"} {
        variable runtime_generation; variable runtime_request; variable runtime_observation
        append reply $bytes
        if {!$done} {schedule; return}
        set active 0
        if {$runtime_request != $runtime_generation} {
            set status "Runtime refresh discarded; selection changed or refresh cancelled"
        } elseif {$code != 0} {
            set status "Runtime refresh failed: $message"
            if {$http} {append status " (HTTP $http)"}
        } elseif {![regexp {^([01]) (0|[1-9][0-9]*)$} $reply -> loaded limit] ||
            (!$loaded && $limit ne "0")} {
            set status "Invalid runtime observation"
        } else {
            set runtime_observation [list $loaded $limit]
            runtime_display
            set status "Runtime context refreshed"
        }
        set reply {}; set runtime_request -1
        if {[winfo exists .ai]} {
            controls 0
            if {[wm state .ai] eq "withdrawn"} {destroy .ai; set history {}; variable session {}}
        }
        return
    }
    if {$mode eq "model_context"} {
        variable runtime_generation; variable runtime_request; variable model_observation
        append reply $bytes
        if {!$done} {schedule; return}
        set active 0
        if {$runtime_request != $runtime_generation} {
            set status "Model refresh discarded; selection changed or refresh cancelled"
        } elseif {$code != 0} {
            set status "Model refresh failed: $message"
            if {$http} {append status " (HTTP $http)"}
        } elseif {![regexp {^(0|[1-9][0-9]*) (0|[1-9][0-9]*)$} $reply -> maximum serving]} {
            set status "Invalid model observation"
        } else {
            set model_observation [list $maximum $serving]
            model_display
            set status "Model context refreshed"
        }
        set reply {}; set runtime_request -1
        if {[winfo exists .ai]} {
            controls 0
            if {[wm state .ai] eq "withdrawn"} {destroy .ai; set history {}; variable session {}}
        }
        return
    }
    if {$mode eq "models"} {
        append reply $bytes
        if {!$done} {schedule; return}
        set active 0
        if {$code == 0} {
            set names [lrange [split [encoding convertfrom utf-8 $reply] \u0000] 0 end-1]
            set status "[llength $names] models available"
            if {[winfo exists .ai]} {.ai.model configure -values $names}
        } else {
            set status $message
            if {$http} {append status " (HTTP $http)"}
        }
        set reply {}
        if {[winfo exists .ai]} {
            controls 0
            if {[wm state .ai] eq "withdrawn"} {destroy .ai; set history {}; variable session {}}
        }
        return
    }
    if {[string length $bytes]} {
        # The C worker publishes complete UTF-8 provider events.
        set text [encoding convertfrom utf-8 $bytes]
        append reply $bytes
        if {[winfo exists .ai]} {append_text $text}
    }
    if {!$done} {schedule; return}
    set active 0
    if {$code == 0} {
        set history $sent_history
        lappend history [list user $pending] [list assistant [binary format a* $reply]]
        # Retain no more than the hard history byte/message bounds, even if
        # a server ignores the estimated reply reserve.
        set size 0
        foreach m $history {incr size [string length [lindex $m 1]]}
        while {$size > 1048576 || [llength $history] > 1024} {
            incr size -[string length [lindex [lindex $history 0] 1]]
            incr size -[string length [lindex [lindex $history 1] 1]]
            set history [lrange $history 2 end]
        }
        append usage "; estimated reply [expr {([string length $reply]+3)/4}] tokens"
        set status Complete
    } else {
        set status $message
        if {$http} {append status " (HTTP $http)"}
        if {[winfo exists .ai]} {append_text "\n\[Incomplete: $status\]"}
    }
    set pending {}; set reply {}; set sent_history {}
    if {[winfo exists .ai]} {
        append_text "\n\n"
        controls 0
        if {[wm state .ai] eq "withdrawn"} {destroy .ai; set history {}; variable session {}}
    }
}
proc ::ide::chat::stop {} {
    variable active; variable status
    if {$active} {
        if {$::ide::chat::mode in {runtime model_context}} {set ::ide::chat::runtime_request -1}
        ::ide::ai_async cancel; set status Cancelling
    }
}
proc ::ide::chat::close {} {
    variable active; variable history; variable session
    runtime_changed
    if {$active} {stop; wm withdraw .ai} else {
        destroy .ai
        set history {}; set session {}
    }
}
