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
    variable completion_enabled 0
    variable completion_generation 0
    variable completion_request -1
    variable measured_label {Measured usage: off}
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
    variable sampling {}
    variable response_format text
    variable stop_sequences {}
    variable sampling_label {Sampling: server defaults}
    variable sampling_draft
    variable sampling_generation -1
    variable sampling_notice {}
    variable catalog_bytes {}
    variable catalog_names {}
    variable catalog_ready 0
    variable catalog_filter {}
    variable catalog_generation 0
    variable catalog_request -1
    variable catalog_label {List models before filtering}
}
# Invalidate on every workspace/configuration write, even if a selection
# changes away and back before a worker finishes. Observations are session-only.
proc ::ide::chat::completion_changed {args} {
    variable completion_enabled; variable completion_generation
    variable completion_request; variable measured_label
    incr completion_generation
    set completion_request -1
    set measured_label [expr {$completion_enabled ? "Measured usage: unavailable" : "Measured usage: off"}]
}
proc ::ide::chat::runtime_changed {args} {
    completion_changed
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
proc ::ide::chat::catalog_apply {args} {
    variable catalog_bytes; variable catalog_names; variable catalog_filter; variable catalog_label; variable catalog_ready
    if {![winfo exists .ai.model]} {return}
    if {!$catalog_ready} {
        .ai.model configure -values {}
        set catalog_label {List models before filtering}
        if {[winfo exists .ai.catalog_filter]} {.ai.catalog_filter configure -state disabled}
        return
    }
    if {$catalog_filter eq {} || ![::ide::ai_catalog_rank supported]} {
        .ai.model configure -values $catalog_names
        set catalog_label "[llength $catalog_names] models available"
        if {![::ide::ai_catalog_rank supported]} {append catalog_label " (filter unavailable with this SDK)"}
        return
    }
    if {[catch {::ide::ai_catalog_rank $catalog_bytes [encoding convertto utf-8 $catalog_filter]} indices]} {
        .ai.model configure -values $catalog_names
        set catalog_label "Filter unavailable; original list retained"
        return
    }
    set matches {}
    foreach index $indices {lappend matches [lindex $catalog_names $index]}
    .ai.model configure -values $matches
    set catalog_label "[llength $matches] of [llength $catalog_names] models"
}
proc ::ide::chat::catalog_clear {args} {
    variable catalog_bytes {}; variable catalog_names {}; variable catalog_ready 0; variable catalog_filter {}; variable catalog_generation
    incr catalog_generation
    catalog_apply
    variable catalog_label {List models before filtering}
}
foreach field {provider endpoint} {trace add variable ::ide::chat::$field write ::ide::chat::catalog_clear}
trace add variable ::ide::chat::catalog_filter write ::ide::chat::catalog_apply
foreach field {provider endpoint model timeout context tokens reserve} {
    trace add variable ::ide::chat::$field write ::ide::chat::runtime_changed
}
trace add variable ::ide::files::root write ::ide::chat::runtime_changed
foreach field {sampling response_format stop_sequences completion_enabled} {
    trace add variable ::ide::chat::$field write ::ide::chat::completion_changed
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
    foreach w {.ai.endpoint .ai.model .ai.send .ai.clear .ai.prompt .ai.timeout .ai.context .ai.tokens .ai.reserve .ai.save .ai.refresh .ai.sampling_button} {
        $w configure -state [expr {$busy ? "disabled" : "normal"}]
    }
    .ai.provider configure -state [expr {$busy ? "disabled" : "readonly"}]
    .ai.catalog_filter configure -state [expr {$busy || !$::ide::chat::catalog_ready || ![::ide::ai_catalog_rank supported] ? "disabled" : "normal"}]
    .ai.stop configure -state [expr {$busy ? "normal" : "disabled"}]
    .ai.completion_enabled configure -state [expr {$busy || ![::ide::ai_async completion_supported] ? "disabled" : "normal"}]
    runtime_control
}
proc ::ide::chat::clear {} {
    variable active; variable history; variable session
    if {$active} {return}
    set history {}; set session {}
    completion_changed
    variable usage {Token estimate: not calculated}
    .ai.output configure -state normal
    .ai.output delete 1.0 end
    .ai.output configure -state disabled
}
proc ::ide::chat::settings {} {
    variable endpoint; variable model; variable timeout; variable context; variable provider
    variable tokens; variable reserve; variable sampling; variable response_format; variable stop_sequences
    return [::ide::ai_config::validate [list version 6 provider $provider endpoint $endpoint model $model timeout $timeout context $context tokens $tokens reserve $reserve sampling $sampling response_format $response_format stop_sequences $stop_sequences]]
}
proc ::ide::chat::load_settings {} {
    variable loaded; variable status
    if {$loaded} {return}
    set loaded 1
    if {[catch {::ide::ai_config::load [::ide::ai_config::path]} cfg]} {
        set status "Invalid saved AI settings; defaults retained"
        return
    }
    foreach k {provider endpoint model timeout context tokens reserve sampling response_format stop_sequences} {
        variable $k
        set $k [dict get $cfg $k]
    }
    sampling_display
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
    catalog_clear
    variable catalog_generation; variable catalog_request
    set catalog_request $catalog_generation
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
# Sampling preferences are opt-in, independent from context estimates.
# Blank fields mean omitted; the dialog never contacts a provider.
proc ::ide::chat::sampling_display {} {
    variable sampling; variable sampling_label; variable response_format; variable stop_sequences
    if {![::ide::ai_async sampling_supported]} {
        set sampling_label "Sampling: unavailable in this libai build"
        if {$sampling ne {}} {append sampling_label "; clear saved options before sending"}
    } elseif {$sampling eq {}} {
        set sampling_label "Sampling: server defaults"
    } else {
        set labels {}
        foreach {key name} {temperature_milli {temp ×1000} top_p_milli {top-p ×1000} top_k top-k seed seed} {
            if {[dict exists $sampling $key]} {lappend labels "$name=[dict get $sampling $key]"}
        }
        set sampling_label "Sampling: [join $labels {, }]"
    }
    append sampling_label "; Response: [expr {$response_format eq "json_object" ? "JSON object" : "text"}]"
    if {$response_format eq "json_object" && ![::ide::ai_async format_supported]} {
        append sampling_label " (unavailable; reset to text)"
    }
    append sampling_label "; Stops: [llength $stop_sequences]"
    if {$stop_sequences ne {} && ![::ide::ai_async stop_supported]} {
        append sampling_label " (unavailable; clear stops)"
    }
}
proc ::ide::chat::sampling_reset {} {
    variable sampling_draft
    foreach key {temperature_milli top_p_milli top_k seed} {set sampling_draft($key) {}}
    set sampling_draft(response_format) text
    foreach index {1 2 3 4} {set sampling_draft(stop$index) {}}
}
proc ::ide::chat::sampling_apply {} {
    variable active; variable sampling; variable response_format; variable stop_sequences; variable sampling_generation; variable runtime_generation
    variable sampling_draft; variable sampling_notice
    if {![winfo exists .ai.sampling]} {return 0}
    if {$active || $sampling_generation != $runtime_generation} {
        set sampling_notice "Chat configuration changed or request active; close and reopen sampling settings."
        return 0
    }
    set selected {}
    foreach key {temperature_milli top_p_milli top_k seed} {
        if {$sampling_draft($key) ne {}} {lappend selected $key $sampling_draft($key)}
    }
    if {[catch {::ide::ai_config::sampling $selected} valid]} {set sampling_notice $valid; return 0}
    if {$valid ne {} && ![::ide::ai_async sampling_supported]} {
        set sampling_notice "Sampling unavailable in this libai build; clear fields to use server defaults."
        return 0
    }
    if {[catch {::ide::ai_config::response_format $sampling_draft(response_format)} format]} {set sampling_notice $format; return 0}
    if {$format eq "json_object" && ![::ide::ai_async format_supported]} {
        set sampling_notice "JSON response format unavailable in this libai build; select text."
        return 0
    }
    if {[catch {
        set decoded {}
        foreach index {1 2 3 4} {
            if {$sampling_draft(stop$index) ne {}} {
                lappend decoded [::ide::ai_config::stop_decode $sampling_draft(stop$index)]
            }
        }
        ::ide::ai_config::stop_sequences $decoded
    } stops]} {set sampling_notice $stops; return 0}
    if {$stops ne {} && ![::ide::ai_async stop_supported]} {
        set sampling_notice "Stop sequences unavailable in this libai build; clear fields."
        return 0
    }
    set sampling $valid
    set response_format $format
    set stop_sequences $stops
    sampling_display
    destroy .ai.sampling
    return 1
}
proc ::ide::chat::sampling_open {} {
    variable active; variable sampling; variable response_format; variable stop_sequences; variable sampling_draft; variable sampling_notice
    variable sampling_generation; variable runtime_generation
    if {$active || ![winfo exists .ai]} {return 0}
    if {[winfo exists .ai.sampling]} {raise .ai.sampling; return 1}
    sampling_reset
    foreach {key value} $sampling {set sampling_draft($key) $value}
    set sampling_draft(response_format) $response_format
    set index 0
    foreach stop $stop_sequences {set sampling_draft(stop[incr index]) [::ide::ai_config::stop_encode $stop]}
    set sampling_generation $runtime_generation
    set supported [::ide::ai_async sampling_supported]
    set sampling_notice [expr {$supported ? "Blank fields leave server defaults unchanged." : "This libai build cannot send sampling options. Reset and Apply to clear stored values."}]
    ::ide::appearance::toplevel_widget .ai.sampling
    wm title .ai.sampling "Model preferences"
    wm transient .ai.sampling .ai
    ttk::label .ai.sampling.help -text "Explicit request options; temperature and top-p use thousandths." -wraplength 420
    grid .ai.sampling.help -row 0 -column 0 -columnspan 2 -sticky ew -padx 8 -pady 4
    set row 1
    foreach {key label} {temperature_milli {Temperature ×1000 (0–2000)} top_p_milli {Top-p ×1000 (0–1000)} top_k {Top-k (1–2147483647)} seed {Seed (0–2147483647)}} {
        ttk::label .ai.sampling.l$key -text $label
        ttk::entry .ai.sampling.$key -textvariable ::ide::chat::sampling_draft($key) -state [expr {$supported ? "normal" : "disabled"}]
        grid .ai.sampling.l$key -row $row -column 0 -sticky w -padx 8 -pady 3
        grid .ai.sampling.$key -row $row -column 1 -sticky ew -padx 8
        incr row
    }
    ttk::label .ai.sampling.lformat -text "Response format"
    set formats [expr {[::ide::ai_async format_supported] ? {text json_object} : {text}}]
    ttk::combobox .ai.sampling.response_format -state readonly -values $formats -textvariable ::ide::chat::sampling_draft(response_format)
    grid .ai.sampling.lformat -row $row -column 0 -sticky w -padx 8 -pady 3
    grid .ai.sampling.response_format -row $row -column 1 -sticky ew -padx 8
    incr row
    ttk::label .ai.sampling.format_help -text "JSON object is a request preference. Returned content is displayed as text, never executed." -wraplength 420
    grid .ai.sampling.format_help -row $row -column 0 -columnspan 2 -sticky ew -padx 8
    incr row
    ttk::label .ai.sampling.stop_help -text {Stop sequences: blank omits; spaces preserved. Escapes: \\ for backslash, \n, \r, \t.} -wraplength 420
    grid .ai.sampling.stop_help -row $row -column 0 -columnspan 2 -sticky ew -padx 8
    incr row
    foreach index {1 2 3 4} {
        ttk::label .ai.sampling.lstop$index -text "Stop $index (1–256 UTF-8 bytes)"
        ttk::entry .ai.sampling.stop$index -textvariable ::ide::chat::sampling_draft(stop$index)
        grid .ai.sampling.lstop$index -row $row -column 0 -sticky w -padx 8 -pady 3
        grid .ai.sampling.stop$index -row $row -column 1 -sticky ew -padx 8
        incr row
    }
    ttk::label .ai.sampling.notice -textvariable ::ide::chat::sampling_notice -wraplength 420
    grid .ai.sampling.notice -row $row -column 0 -columnspan 2 -sticky ew -padx 8 -pady 4
    ttk::frame .ai.sampling.actions
    ttk::button .ai.sampling.actions.reset -text Reset -command ::ide::chat::sampling_reset
    ttk::button .ai.sampling.actions.apply -text Apply -command ::ide::chat::sampling_apply
    ttk::button .ai.sampling.actions.cancel -text Cancel -command {destroy .ai.sampling}
    pack .ai.sampling.actions.reset .ai.sampling.actions.apply .ai.sampling.actions.cancel -side left -padx 4
    grid .ai.sampling.actions -row [incr row] -column 0 -columnspan 2 -sticky e -padx 8 -pady 5
    grid columnconfigure .ai.sampling 1 -weight 1
    bind .ai.sampling <Escape> {destroy .ai.sampling; break}
    ::ide::appearance::paint .ai.sampling
    if {$supported} {focus .ai.sampling.temperature_milli}
    return 1
}
proc ::ide::chat::open {} {
    load_settings
    if {[winfo exists .ai]} {wm deiconify .ai; raise .ai; return}
    ::ide::appearance::toplevel_widget .ai
    wm title .ai "Local AI chat"
    wm geometry .ai 640x590
    wm protocol .ai WM_DELETE_WINDOW ::ide::chat::close
    ttk::label .ai.pl -text Provider
    ttk::combobox .ai.provider -state readonly -values {ollama llama} -textvariable ::ide::chat::provider
    bind .ai.provider <<ComboboxSelected>> ::ide::chat::provider_changed
    ttk::label .ai.el -text "Chat URL"
    ttk::entry .ai.endpoint -textvariable ::ide::chat::endpoint
    ttk::label .ai.ml -text Model
    ttk::combobox .ai.model -textvariable ::ide::chat::model
    ttk::button .ai.refresh -text "List models" -command ::ide::chat::refresh
    ttk::label .ai.catalog_hint -text "Filter models"
    ttk::entry .ai.catalog_filter -textvariable ::ide::chat::catalog_filter
    ttk::label .ai.catalog_label -textvariable ::ide::chat::catalog_label
    ttk::button .ai.save -text "Save settings" -command ::ide::chat::save_settings
    ttk::label .ai.tl -text "Timeout (ms)"
    ttk::entry .ai.timeout -textvariable ::ide::chat::timeout
    ttk::label .ai.cl -text "Context (bytes)"
    ttk::entry .ai.context -textvariable ::ide::chat::context
    ::ide::appearance::text_widget .ai.output -wrap word -state disabled -yscrollcommand {.ai.scroll set}
    ttk::scrollbar .ai.scroll -command {.ai.output yview}
    ::ide::appearance::text_widget .ai.prompt -height 4 -wrap word
    ttk::button .ai.send -text Send -command ::ide::chat::send
    ttk::button .ai.stop -text Stop -command ::ide::chat::stop
    ttk::button .ai.clear -text Clear -command ::ide::chat::clear
    ttk::label .ai.kl -text "Configured tokens"
    ttk::entry .ai.tokens -textvariable ::ide::chat::tokens
    ttk::label .ai.rl -text "Reply reserve"
    ttk::entry .ai.reserve -textvariable ::ide::chat::reserve
    ttk::label .ai.usage -textvariable ::ide::chat::usage -wraplength 580
    ttk::checkbutton .ai.completion_enabled -text "Report measured tokens (session only)" -variable ::ide::chat::completion_enabled
    ttk::label .ai.measured_label -textvariable ::ide::chat::measured_label -wraplength 580
    ttk::button .ai.runtime -text "Refresh runtime (/api/ps)" -command ::ide::chat::refresh_runtime
    ttk::label .ai.runtime_label -textvariable ::ide::chat::runtime_label -wraplength 580
    ttk::button .ai.model_context -text "Model context (/api/show)" -command ::ide::chat::refresh_model_context
    ttk::label .ai.model_label -textvariable ::ide::chat::model_label -wraplength 580
    ttk::button .ai.sampling_button -text "Model preferences…" -command ::ide::chat::sampling_open
    ttk::label .ai.sampling_label -textvariable ::ide::chat::sampling_label -wraplength 390
    ttk::label .ai.status -textvariable ::ide::chat::status -wraplength 580
    grid .ai.el -row 0 -column 0 -sticky w
    grid .ai.endpoint -row 0 -column 1 -columnspan 3 -sticky ew
    grid .ai.ml -row 1 -column 0 -sticky w
    grid .ai.model -row 1 -column 1 -columnspan 2 -sticky ew
    grid .ai.refresh -row 1 -column 3 -sticky ew
    grid .ai.output -row 3 -column 0 -columnspan 3 -sticky nsew
    grid .ai.scroll -row 3 -column 3 -sticky ns
    grid .ai.prompt -row 4 -column 0 -columnspan 4 -sticky ew
    grid .ai.send -row 5 -column 0 -sticky ew
    grid .ai.stop -row 5 -column 1 -sticky ew
    grid .ai.clear -row 5 -column 2 -sticky ew
    grid .ai.tl -row 6 -column 0 -sticky w
    grid .ai.timeout -row 6 -column 1 -sticky ew
    grid .ai.cl -row 7 -column 0 -sticky w
    grid .ai.context -row 7 -column 1 -sticky ew
    grid .ai.save -row 7 -column 2 -columnspan 2 -sticky ew
    grid .ai.pl -row 8 -column 0 -sticky w
    grid .ai.provider -row 8 -column 1 -columnspan 3 -sticky ew
    grid .ai.kl -row 9 -column 0 -sticky w
    grid .ai.tokens -row 9 -column 1 -sticky ew
    grid .ai.rl -row 9 -column 2 -sticky w
    grid .ai.reserve -row 9 -column 3 -sticky ew
    grid .ai.usage -row 10 -column 0 -columnspan 4 -sticky ew
    grid .ai.runtime -row 11 -column 0 -columnspan 2 -sticky ew
    grid .ai.model_context -row 11 -column 2 -columnspan 2 -sticky ew
    grid .ai.runtime_label -row 12 -column 0 -columnspan 4 -sticky ew
    grid .ai.model_label -row 13 -column 0 -columnspan 4 -sticky ew
    grid .ai.sampling_button -row 14 -column 0 -columnspan 2 -sticky ew
    grid .ai.sampling_label -row 14 -column 2 -columnspan 2 -sticky ew
    grid .ai.completion_enabled -row 15 -column 0 -columnspan 4 -sticky w
    grid .ai.measured_label -row 16 -column 0 -columnspan 4 -sticky ew
    grid .ai.status -row 17 -column 0 -columnspan 4 -sticky ew
    grid .ai.catalog_hint -row 2 -column 0 -sticky w
    grid .ai.catalog_filter -row 2 -column 1 -sticky ew
    grid .ai.catalog_label -row 2 -column 2 -columnspan 2 -sticky ew
    grid columnconfigure .ai 2 -weight 1
    grid rowconfigure .ai 3 -weight 1
    runtime_display
    model_display
    sampling_display
    catalog_apply
    controls 0
}
proc ::ide::chat::send {} {
    variable endpoint; variable model; variable active; variable status
    variable history; variable session; variable pending; variable reply
    variable timeout; variable context; variable mode; variable provider
    variable usage; variable sent_history
    variable completion_enabled; variable completion_generation
    variable completion_request; variable measured_label
    if {$active} {return}
    if {$completion_enabled && ![::ide::ai_async completion_supported]} {
        set status "Measured completion details unavailable in this libai build; turn reporting off"; return
    }
    if {[catch {settings} cfg]} {set status $cfg; return}
    set preferences [dict get $cfg sampling]
    set format [dict get $cfg response_format]
    set stops [dict get $cfg stop_sequences]
    if {$stops ne {} && ![::ide::ai_async stop_supported]} {
        set status "Stop sequences unavailable in this libai build; clear stops before sending"; return
    }
    if {$format ne "text" && ![::ide::ai_async format_supported]} {
        set status "JSON response format unavailable in this libai build; select text before sending"; return
    }
    if {$preferences ne {} && ![::ide::ai_async sampling_supported]} {
        set status "Sampling unavailable in this libai build; clear options before sending"; return
    }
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
    set args [list $op $endpoint $timeout $modelBytes $messages]
    if {$completion_enabled} {
        set stopBytes {}
        foreach stop $stops {lappend stopBytes [encoding convertto utf-8 $stop]}
        set args [lreplace $args 0 0 ${op}_details]
        lappend args $preferences $format $stopBytes
    } elseif {$stops ne {}} {
        set stopBytes {}
        foreach stop $stops {lappend stopBytes [encoding convertto utf-8 $stop]}
        set args [lreplace $args 0 0 ${op}_stop]
        lappend args $preferences $format $stopBytes
    } elseif {$format eq "json_object"} {
        set args [lreplace $args 0 0 ${op}_format]
        lappend args $preferences $format
    } elseif {$preferences ne {}} {
        set args [lreplace $args 0 0 ${op}_sampling]
        lappend args $preferences
    }
    if {[catch {::ide::ai_async {*}$args} err]} {
        set status $err; return
    }
    set completion_request [expr {$completion_enabled ? $completion_generation : -1}]
    set measured_label [expr {$completion_enabled ? "Measured usage: waiting for completion" : "Measured usage: off"}]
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
    lassign [::ide::ai_async poll_output] bytes done code http message details outputMetrics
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
        variable catalog_generation; variable catalog_request; variable catalog_names; variable catalog_bytes; variable catalog_ready
        if {$catalog_request != $catalog_generation} {
            set status "Model list discarded; provider or endpoint changed or cancelled"
        } elseif {$code == 0} {
            set names [lrange [split [encoding convertfrom utf-8 $reply] \u0000] 0 end-1]
            set status "[llength $names] models available"
            set catalog_bytes $reply; set catalog_names $names; set catalog_ready 1
            catalog_apply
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
    variable completion_enabled; variable completion_generation
    variable completion_request; variable measured_label
    if {$completion_enabled && $completion_request==$completion_generation &&
        $code==0 && [winfo exists .ai] && [wm state .ai] ne "withdrawn"} {
        set measured_label [::ide::ai_context::completion_label $details]
    } else {
        set measured_label [expr {$completion_enabled ? "Measured usage: unavailable" : "Measured usage: off"}]
    }
    set completion_request -1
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
        if {[llength $outputMetrics]==4} {
            lassign $outputMetrics outputBytes outputLF outputLines outputEndsLF
            set lineLabel [expr {$outputLines==1 ? "line" : "lines"}]
            append usage "; visible output: $outputBytes bytes, $outputLines logical $lineLabel"
        }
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
        if {$::ide::chat::mode eq "chat"} {completion_changed}
        if {$::ide::chat::mode eq "models"} {set ::ide::chat::catalog_request -1}
        ::ide::ai_async cancel; set status Cancelling
    }
}
proc ::ide::chat::close {} {
    catalog_clear
    variable active; variable history; variable session
    runtime_changed
    if {[winfo exists .ai.sampling]} {destroy .ai.sampling}
    if {$active} {stop; wm withdraw .ai} else {
        destroy .ai
        set history {}; set session {}
    }
}
