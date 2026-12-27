# SPDX-License-Identifier: Apache-2.0
# Versioned data-only Tcl list. Never source or eval a settings file.
namespace eval ::ide::ai_config {}
proc ::ide::ai_config::defaults {} {
    return {version 3 provider ollama endpoint http://127.0.0.1:11434/api/chat model {} timeout 120000 context 1048576 tokens 32768 reserve 4096}
}
proc ::ide::ai_config::path {} {
    if {$::tcl_platform(platform) eq "windows" &&
        [info exists ::env(APPDATA)] && [file pathtype $::env(APPDATA)] eq "absolute"} {
        return [file join $::env(APPDATA) IDE ai-settings-v1]
    }
    if {[info exists ::env(XDG_CONFIG_HOME)] &&
        [file pathtype $::env(XDG_CONFIG_HOME)] eq "absolute"} {
        return [file join $::env(XDG_CONFIG_HOME) ide ai-settings-v1]
    }
    if {$::tcl_platform(os) eq "Darwin"} {
        return [file join ~ Library {Application Support} IDE ai-settings-v1]
    }
    return [file join ~ .config ide ai-settings-v1]
}
proc ::ide::ai_config::validate {value} {
    if {[llength $value] ni {10 12 16}} {error "Invalid AI settings"}
    set d {}
    foreach {k v} $value {
        if {$k ni {version provider endpoint model timeout context tokens reserve} || [dict exists $d $k]} {
            error "Invalid AI settings key"
        }
        dict set d $k $v
    }
    set version [dict get $d version]
    if {$version eq "1" && [dict size $d] == 5 && ![dict exists $d provider] &&
        ![dict exists $d tokens] && ![dict exists $d reserve]} {
        dict set d provider ollama
        set version 2
    }
    if {$version eq "2" && [dict size $d] == 6 &&
        ![dict exists $d tokens] && ![dict exists $d reserve]} {
        dict set d tokens 32768
        dict set d reserve 4096
    } elseif {$version ne "3" || [dict size $d] != 8} {
        error "Unsupported AI settings version"
    }
    set provider [dict get $d provider]
    if {$provider ni {ollama llama}} {error "Unsupported AI provider"}
    set suffix [expr {$provider eq "ollama" ? "/api/chat" : "/v1/chat/completions"}]
    set url [dict get $d endpoint]
    # Explicit HTTP(S) chat endpoint, no credentials, query, fragment or
    # backslash; tags discovery stays on the same origin and path prefix.
    if {[string length $url] > 4096 ||
        ![regexp {^[!-~]+$} $url] ||
        [string first "\\" $url] >= 0 ||
        ![regexp {^https?://[^/@?#]+(/[^?#]*)?$} $url] ||
        ![string match *$suffix $url]} {
        error "Enter a valid HTTP(S) URL ending in $suffix"
    }
    set model [dict get $d model]
    if {[string length [encoding convertto utf-8 $model]] > 1023 ||
        [regexp {[\x00-\x1f\x7f]} $model]} {error "Invalid model name"}
    foreach {k max} {timeout 120000 context 1048576 tokens 1048576 reserve 1048575} {
        set v [dict get $d $k]
        if {![regexp {^[1-9][0-9]{0,6}$} $v] || $v > $max} {
            error "Invalid AI settings limit"
        }
    }
    if {[dict get $d reserve] >= [dict get $d tokens]} {error "Response reserve must be smaller than context window"}
    return [list version 3 provider $provider endpoint $url model $model timeout [dict get $d timeout] context [dict get $d context] tokens [dict get $d tokens] reserve [dict get $d reserve]]
}
proc ::ide::ai_config::tags_url {settings} {
    set cfg [validate $settings]
    set url [dict get $cfg endpoint]
    if {[dict get $cfg provider] eq "llama"} {
        return [string replace $url end-15 end models]
    }
    return [string replace $url end-3 end tags]
}
# Only the explicitly configured Ollama chat origin and path prefix are
# eligible. No probing or alternative endpoint discovery.
proc ::ide::ai_config::runtime_url {settings} {
    set cfg [validate $settings]
    if {[dict get $cfg provider] ne "ollama"} {error "Runtime context refresh is only available for Ollama"}
    if {[string trim [dict get $cfg model]] eq {}} {error "Select a model first"}
    return [string replace [dict get $cfg endpoint] end-3 end ps]
}
proc ::ide::ai_config::model_context_url {settings} {
    set cfg [validate $settings]
    if {[dict get $cfg provider] ne "ollama"} {error "Model context refresh is only available for Ollama"}
    if {[string trim [dict get $cfg model]] eq {}} {error "Select a model first"}
    return [string replace [dict get $cfg endpoint] end-3 end show]
}
proc ::ide::ai_config::load {file} {
    if {![file exists $file]} {return [defaults]}
    if {[file type $file] ne "file"} {error "Invalid AI settings file"}
    set ch [open $file rb]
    try {
        set bytes [read $ch 16385]
    } finally {close $ch}
    if {[string length $bytes] > 16384} {error "AI settings file too large"}
    set value [encoding convertfrom utf-8 $bytes]
    if {[encoding convertto utf-8 $value] ne $bytes} {error "Invalid settings encoding"}
    return [validate $value]
}
proc ::ide::ai_config::save {file settings} {
    set bytes [encoding convertto utf-8 [validate $settings]]
    if {[string length $bytes] > 16384} {error "AI settings file too large"}
    file mkdir [file dirname $file]
    set ch [file tempfile tmp [file join [file dirname $file] .ai-settings-XXXXXX]]
    try {
        fconfigure $ch -translation binary
        puts -nonewline $ch $bytes
        close $ch
        set ch {}
        file rename -force $tmp $file
    } finally {
        if {$ch ne {}} {catch {close $ch}}
        if {[file exists $tmp]} {file delete $tmp}
    }
}
