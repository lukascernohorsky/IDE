# SPDX-License-Identifier: Apache-2.0
proc ::bgerror {message} { puts stderr "GUI background error: $message"; exit 1 }
after 90000 {puts stderr "GUI test watchdog expired"; exit 1}
# Real Tk controls + native worker + deterministic HTTP fixture.
if {!$::ide::ai_enabled} {error "AI GUI qualification requires an AI-enabled build"}
proc check {condition} {
    if {![uplevel 1 [list expr $condition]]} {error "AI GUI assertion failed: $condition"}
}
proc wait_idle {} {
    set deadline [expr {[clock milliseconds]+6000}]
    while {$::ide::chat::active} {
        if {[clock milliseconds] > $deadline} {error "GUI request deadline exceeded"}
        update
        after 10
    }
}
proc prompt {value} {
    .ai.prompt insert end $value
    .ai.send invoke
}
# Isolate configuration from the runner's real home directory.
set ch [file tempfile tmp]
close $ch
file delete $tmp
file mkdir $tmp
rename ::ide::ai_config::path ::ide::ai_config::original_path
proc ::ide::ai_config::path {} {return [file join $::tmp settings]}
try {
    [::ide::ui::widget] insert end "PRIVATE_EDITOR_SENTINEL"
    ::ide::chat::open
    check {!$::ide::chat::active}
    set ::ide::chat::endpoint $::env(IDE_TEST_ENDPOINT)/api/chat
    set ::ide::chat::timeout 5000
    .ai.refresh invoke
    wait_idle
    check {[.ai.model cget -values] eq "abc"}
    set ::ide::chat::model abc
    set ::ide::chat::endpoint $::env(IDE_TEST_ENDPOINT)/gui/api/chat
    check {$::ide::chat::runtime_observation eq {} && [.ai.runtime cget -state] eq "normal"}
    .ai.runtime invoke
    check {$::ide::chat::active && [.ai.runtime cget -state] eq "disabled"}
    wait_idle
    check {$::ide::chat::runtime_observation eq {1 8192} && $::ide::chat::tokens==32768}
    check {[string match {*8192 tokens reported*} $::ide::chat::runtime_label]}
    check {$::ide::chat::model_observation eq {} && [.ai.model_context cget -state] eq "normal"}
    .ai.model_context invoke
    check {$::ide::chat::active && [.ai.model_context cget -state] eq "disabled"}
    wait_idle
    check {$::ide::chat::model_observation eq {65536 8192} && $::ide::chat::runtime_observation eq {1 8192}}
    check {$::ide::chat::tokens==32768 && $::ide::chat::history eq {}}
    check {[string match {*Model maximum: 65536 tokens; serving limit: 8192 tokens*} $::ide::chat::model_label]}
    .ai.model_context invoke
    wait_idle
    check {$::ide::chat::model_observation eq {65536 8192} && [string match {*HTTP 503*} $::ide::chat::status]}
    .ai.runtime invoke
    wait_idle
    check {$::ide::chat::runtime_observation eq {1 8192} && [string match {*HTTP 503*} $::ide::chat::status]}
    .ai.runtime invoke
    set ::ide::chat::model unknown
    set ::ide::chat::model abc
    wait_idle
    check {$::ide::chat::runtime_observation eq {} && [string match {*discarded*} $::ide::chat::status]}
    .ai.runtime invoke
    set oldRoot $::ide::files::root
    set ::ide::files::root $tmp
    set ::ide::files::root $oldRoot
    wait_idle
    check {$::ide::chat::runtime_observation eq {} && [string match {*discarded*} $::ide::chat::status]}
    .ai.runtime invoke
    .ai.stop invoke
    wait_idle
    check {$::ide::chat::runtime_observation eq {} && [string match {*discarded*} $::ide::chat::status]}
    set ::ide::chat::model unknown
    .ai.runtime invoke
    wait_idle
    check {$::ide::chat::runtime_observation eq {1 0} && [string match {*not reported*} $::ide::chat::runtime_label]}
    set ::ide::chat::model ABC
    .ai.runtime invoke
    wait_idle
    check {$::ide::chat::runtime_observation eq {0 0} && [string match {*not loaded*} $::ide::chat::runtime_label]}
    set ::ide::chat::model abc
    check {$::ide::chat::runtime_observation eq {} && $::ide::chat::history eq {}}
    .ai.model_context invoke
    set ::ide::chat::model unknown
    set ::ide::chat::model abc
    wait_idle
    check {$::ide::chat::model_observation eq {} && [string match {*discarded*} $::ide::chat::status]}
    .ai.model_context invoke
    set oldRoot $::ide::files::root
    set ::ide::files::root $tmp
    set ::ide::files::root $oldRoot
    wait_idle
    check {$::ide::chat::model_observation eq {} && [string match {*discarded*} $::ide::chat::status]}
    .ai.model_context invoke
    .ai.stop invoke
    wait_idle
    check {$::ide::chat::model_observation eq {} && [string match {*discarded*} $::ide::chat::status]}
    set ::ide::chat::model unknown
    .ai.model_context invoke
    wait_idle
    check {$::ide::chat::model_observation eq {0 0} && [string match {*Model maximum: not reported; serving limit: not reported*} $::ide::chat::model_label]}
    set ::ide::chat::model serving-only
    .ai.model_context invoke
    wait_idle
    check {$::ide::chat::model_observation eq {0 4096}}
    set ::ide::chat::model abc
    check {$::ide::chat::runtime_observation eq {} && $::ide::chat::model_observation eq {}}
    .ai.save invoke
    check {[dict get [::ide::ai_config::load [::ide::ai_config::path]] model] eq "abc"}
    prompt hi
    check {$::ide::chat::active && [.ai.send cget -state] eq "disabled"}
    wait_idle
    check {$::ide::chat::status eq "Complete"}
    check {[string first hello [.ai.output get 1.0 end]] >= 0}
    check {$::ide::chat::history eq {{user hi} {assistant hello}}}
    check {[string first PRIVATE_METADATA [.ai.output get 1.0 end]] < 0}
    check {[string match "Estimated input*Not measured*" $::ide::chat::usage]}
    if {[::ide::ai_async output_supported]} {
        check {[string match {*visible output: 5 bytes, 1 logical line*} $::ide::chat::usage]}
    } else {
        check {[string first "visible output:" $::ide::chat::usage] < 0}
    }
    prompt again
    wait_idle
    check {$::ide::chat::status eq "Complete"}
    check {[string first second [.ai.output get 1.0 end]] >= 0}
    check {$::ide::chat::history eq {{user hi} {assistant hello} {user again} {assistant second}}}
    check {[string first PRIVATE_METADATA [.ai.output get 1.0 end]] < 0}
    prompt unexpected
    wait_idle
    check {[string first "HTTP 400" $::ide::chat::status] >= 0}
    check {[string first "visible output:" $::ide::chat::usage] < 0}
    check {[llength $::ide::chat::history] == 4}
    .ai.provider current 1
    event generate .ai.provider <<ComboboxSelected>>
    update
    check {$::ide::chat::provider eq "llama" && $::ide::chat::history eq {} && $::ide::chat::model eq {}}
    check {[.ai.runtime cget -state] eq "disabled" && [string match {*unavailable*} $::ide::chat::runtime_label]}
    check {[.ai.model_context cget -state] eq "disabled" && [string match {*unavailable*} $::ide::chat::model_label]}
    set ::ide::chat::endpoint $::env(IDE_TEST_ENDPOINT)/v1/chat/completions
    .ai.refresh invoke
    wait_idle
    check {[.ai.model cget -values] eq {abc def}}
    if {[::ide::ai_catalog_rank supported]} {
        set ::ide::chat::model abc
        set ::ide::chat::catalog_filter ef
        check {[.ai.model cget -values] eq {def} && $::ide::chat::model eq "abc" && !$::ide::chat::active}
        set ::ide::chat::catalog_filter unknown
        check {[.ai.model cget -values] eq {} && $::ide::chat::model eq "abc"}
        set ::ide::chat::catalog_filter {}
        check {[.ai.model cget -values] eq {abc def}}
        .ai.refresh invoke
        set savedEndpoint $::ide::chat::endpoint
        set ::ide::chat::endpoint $savedEndpoint
        wait_idle
        check {[.ai.model cget -values] eq {} && $::ide::chat::model eq "abc" && [string match {*discarded*} $::ide::chat::status]}
    }
    set ::ide::chat::model abc
    .ai.save invoke
    check {[dict get [::ide::ai_config::load [::ide::ai_config::path]] provider] eq "llama"}
    set ::ide::chat::endpoint $::env(IDE_TEST_ENDPOINT)/gui/v1/chat/completions
    prompt hi
    wait_idle
    check {$::ide::chat::status eq "Complete"}
    check {$::ide::chat::history eq {{user hi} {assistant alphabeta}}}
    check {[string first alphabeta [.ai.output get 1.0 end]] >= 0}
    check {[string first PRIVATE_METADATA [.ai.output get 1.0 end]] < 0}
    # Explicit UI sampling draft: invalid, cancelled and stale edits are
    # not applied, approved values survive Save and provider switching.
    check {$::ide::chat::sampling eq {} && [::ide::ai_async sampling_supported]}
    .ai.clear invoke
    set ::ide::chat::endpoint $::env(IDE_TEST_ENDPOINT)/sampling/v1/chat/completions
    .ai.sampling_button invoke
    .ai.sampling.top_k insert 0 0
    check {![.ai.sampling.actions.apply invoke] && $::ide::chat::sampling eq {}}
    .ai.sampling.actions.cancel invoke
    check {![winfo exists .ai.sampling] && $::ide::chat::sampling eq {}}
    .ai.sampling_button invoke
    .ai.sampling.seed insert 0 7
    set ::ide::chat::model other
    set ::ide::chat::model abc
    check {![.ai.sampling.actions.apply invoke] && $::ide::chat::sampling eq {}}
    .ai.sampling.actions.cancel invoke
    .ai.sampling_button invoke
    foreach {key value} {temperature_milli 0 top_p_milli 875 top_k 40 seed 0} {
        .ai.sampling.$key insert 0 $value
    }
    check {[.ai.sampling.actions.apply invoke] && ![winfo exists .ai.sampling]}
    set selected {temperature_milli 0 top_p_milli 875 top_k 40 seed 0}
    check {$::ide::chat::sampling eq $selected && !$::ide::chat::active}
    .ai.save invoke
    check {[dict get [::ide::ai_config::load [::ide::ai_config::path]] sampling] eq $selected}
    prompt hi
    wait_idle
    check {$::ide::chat::status eq "Complete" && $::ide::chat::history eq {{user hi} {assistant sampled}}}
    .ai.provider current 0
    event generate .ai.provider <<ComboboxSelected>>
    update
    set ::ide::chat::endpoint $::env(IDE_TEST_ENDPOINT)/sampling/api/chat
    set ::ide::chat::model abc
    check {$::ide::chat::sampling eq $selected}
    prompt hi
    wait_idle
    check {$::ide::chat::status eq "Complete" && $::ide::chat::history eq {{user hi} {assistant sampled}}}
    .ai.sampling_button invoke
    .ai.sampling.actions.reset invoke
    check {[.ai.sampling.actions.apply invoke] && $::ide::chat::sampling eq {}}
    .ai.save invoke
    check {[dict get [::ide::ai_config::load [::ide::ai_config::path]] sampling] eq {}}
    # Explicit JSON preference stays a draft until Apply, and old values
    # survive Cancel. Returned JSON is verbatim assistant text, not Tcl.
    check {[::ide::ai_async format_supported] && $::ide::chat::response_format eq "text"}
    .ai.sampling_button invoke
    .ai.sampling.response_format current 1
    .ai.sampling.actions.cancel invoke
    check {$::ide::chat::response_format eq "text"}
    .ai.sampling_button invoke
    .ai.sampling.response_format current 1
    set ::ide::chat::model other
    set ::ide::chat::model abc
    check {![.ai.sampling.actions.apply invoke] && $::ide::chat::response_format eq "text"}
    .ai.sampling.actions.cancel invoke
    .ai.sampling_button invoke
    .ai.sampling.response_format current 1
    .ai.sampling.temperature_milli insert 0 0
    .ai.sampling.seed insert 0 0
    check {[.ai.sampling.actions.apply invoke] && $::ide::chat::response_format eq "json_object"}
    .ai.save invoke
    set saved [::ide::ai_config::load [::ide::ai_config::path]]
    check {[dict get $saved response_format] eq "json_object" && [dict get $saved sampling] eq {temperature_milli 0 seed 0}}
    set json {{"answer":"[error NEVER_EXECUTE]"}}
    foreach {provider suffix} {0 api/chat 1 v1/chat/completions} {
        .ai.provider current $provider
        event generate .ai.provider <<ComboboxSelected>>
        update
        set ::ide::chat::endpoint $::env(IDE_TEST_ENDPOINT)/format/$suffix
        set ::ide::chat::model abc
        .ai.clear invoke
        check {$::ide::chat::response_format eq "json_object"}
        prompt hi
        wait_idle
        check {$::ide::chat::status eq "Complete" && [lindex [lindex $::ide::chat::history end] 1] eq $json}
        check {[string first $json [.ai.output get 1.0 end]] >= 0}
    }
    .ai.clear invoke
    set ::ide::chat::endpoint $::env(IDE_TEST_ENDPOINT)/format-bad/v1/chat/completions
    prompt hi
    wait_idle
    check {$::ide::chat::status ne "Complete" && $::ide::chat::history eq {}}
    check {[string first {[]} [.ai.output get 1.0 end]] < 0}
    .ai.sampling_button invoke
    .ai.sampling.actions.reset invoke
    check {[.ai.sampling.actions.apply invoke] && $::ide::chat::response_format eq "text" && $::ide::chat::sampling eq {}}
    .ai.save invoke
    check {[dict get [::ide::ai_config::load [::ide::ai_config::path]] response_format] eq "text"}
    # Four exact stop strings: invalid escapes/duplicates are rejected,
    # cancellation retains the prior configuration, save/reset are explicit.
    check {[::ide::ai_async stop_supported] && $::ide::chat::stop_sequences eq {}}
    .ai.sampling_button invoke
    .ai.sampling.stop1 insert 0 {\q}
    check {![.ai.sampling.actions.apply invoke] && $::ide::chat::stop_sequences eq {}}
    .ai.sampling.stop1 delete 0 end
    .ai.sampling.stop1 insert 0 { END }
    .ai.sampling.stop2 insert 0 { END }
    check {![.ai.sampling.actions.apply invoke] && $::ide::chat::stop_sequences eq {}}
    .ai.sampling.actions.cancel invoke
    check {$::ide::chat::stop_sequences eq {}}
    .ai.sampling_button invoke
    .ai.sampling.stop1 insert 0 { END }
    set ::ide::chat::model other
    set ::ide::chat::model abc
    check {![.ai.sampling.actions.apply invoke] && $::ide::chat::stop_sequences eq {}}
    .ai.sampling.actions.cancel invoke
    .ai.sampling_button invoke
    .ai.sampling.response_format current 1
    .ai.sampling.temperature_milli insert 0 0
    .ai.sampling.seed insert 0 0
    set stops [list { END } "\r\n\t" {a\b"} kůň]
    set index 0
    foreach stop $stops {.ai.sampling.stop[incr index] insert 0 [::ide::ai_config::stop_encode $stop]}
    check {[.ai.sampling.actions.apply invoke] && $::ide::chat::stop_sequences eq $stops}
    .ai.save invoke
    set saved [::ide::ai_config::load [::ide::ai_config::path]]
    check {[dict get $saved stop_sequences] eq $stops}
    .ai.sampling_button invoke
    check {[.ai.sampling.stop2 get] eq {\r\n\t}}
    .ai.sampling.actions.cancel invoke
    set json {{"answer":"prefix END suffix"}}
    foreach {provider suffix} {0 api/chat 1 v1/chat/completions} {
        .ai.provider current $provider
        event generate .ai.provider <<ComboboxSelected>>
        update
        set ::ide::chat::endpoint $::env(IDE_TEST_ENDPOINT)/stops/$suffix
        set ::ide::chat::model abc
        .ai.clear invoke
        check {$::ide::chat::stop_sequences eq $stops}
        prompt hi
        wait_idle
        check {$::ide::chat::status eq "Complete" && [lindex [lindex $::ide::chat::history end] 1] eq $json}
        check {[string first $json [.ai.output get 1.0 end]] >= 0}
    }
    .ai.sampling_button invoke
    .ai.sampling.actions.reset invoke
    check {[.ai.sampling.actions.apply invoke] && $::ide::chat::stop_sequences eq {} && $::ide::chat::response_format eq "text"}
    .ai.save invoke
    check {[dict get [::ide::ai_config::load [::ide::ai_config::path]] stop_sequences] eq {}}
    check {!$::ide::chat::completion_enabled && $::ide::chat::measured_label eq "Measured usage: off"}
    if {[::ide::ai_async completion_supported]} {
        .ai.completion_enabled invoke
        check {$::ide::chat::completion_enabled}
        foreach {provider suffix} {0 api/chat 1 v1/chat/completions} {
            .ai.provider current $provider
            event generate .ai.provider <<ComboboxSelected>>
            update
            set ::ide::chat::model abc
            foreach {flavor expected} {warm {*input 42; output 7; cached input 30*uncached input 12} cold {*cached input 0*uncached input 42} missing {*cached input not reported*uncached input not reported}} {
                set ::ide::chat::endpoint $::env(IDE_TEST_ENDPOINT)/cache-$flavor/$suffix
                .ai.clear invoke
                prompt hi
                wait_idle
                check {$::ide::chat::status eq "Complete" && [string match $expected $::ide::chat::measured_label]}
                check {[string match {Estimated input*Not measured.*} $::ide::chat::usage]}
            }
            .ai.clear invoke
            check {$::ide::chat::measured_label eq "Measured usage: unavailable"}
            set ::ide::chat::endpoint $::env(IDE_TEST_ENDPOINT)/cache-slow/$suffix
            prompt hi
            set ::ide::chat::model other
            set ::ide::chat::model abc
            wait_idle
            check {$::ide::chat::measured_label eq "Measured usage: unavailable"}
            .ai.clear invoke
            prompt hi
            .ai.stop invoke
            wait_idle
            check {$::ide::chat::measured_label eq "Measured usage: unavailable"}
        }
        .ai.completion_enabled invoke
        check {!$::ide::chat::completion_enabled && $::ide::chat::measured_label eq "Measured usage: off"}
        check {![dict exists [::ide::ai_config::load [::ide::ai_config::path]] completion_enabled]}
    } else {
        check {[.ai.completion_enabled cget -state] eq "disabled"}
    }
    .ai.provider current 0
    event generate .ai.provider <<ComboboxSelected>>
    update
    set ::ide::chat::model abc
    set ::ide::chat::endpoint $::env(IDE_TEST_ENDPOINT)/gui/api/chat
    .ai.clear invoke
    check {$::ide::chat::history eq {}}
    set ::ide::chat::context 1
    prompt hi
    check {!$::ide::chat::active && [string match "Context limit*" $::ide::chat::status]}
    ::ide::chat::close
    check {![winfo exists .ai]}
} finally {
    file delete -force $tmp
}
destroy .
