# SPDX-License-Identifier: Apache-2.0
# Run the client asynchronously so the Tcl event loop can serve loopback HTTP.
proc accept {ch addr port} {
    fconfigure $ch -blocking 0 -translation binary -buffering none
    fileevent $ch readable [list request $ch]
}
proc request {ch} {
    global buffers
    append buffers($ch) [read $ch]
    set end [string first "\r\n\r\n" $buffers($ch)]
    if {$end < 0 && ![eof $ch]} {return}
    if {[regexp -nocase {Content-Length: ([0-9]+)} $buffers($ch) -> n] &&
        [string length $buffers($ch)] < $end+4+$n && ![eof $ch]} {return}
    if {[regexp {^POST /cache-(ollama|llama)-(warm|cold|missing|cacheonly|bad|slow|legacy|reject) } $buffers($ch) -> provider flavor] ||
        [regexp {^POST /cache-(warm|cold|missing|cacheonly|bad|slow|reject)/(api/chat|v1/chat/completions) } $buffers($ch) -> flavor endpoint]} {
        if {[info exists endpoint]} {set provider [expr {$endpoint eq "api/chat"?"ollama":"llama"}]}
        set payload [string range $buffers($ch) [expr {$end+4}] end]
        set expected {"model":"abc","messages":[{"role":"user","content":"hi"}],"stream":true}
        set expected "\{$expected"
        if {$provider eq "llama" && $flavor ne "legacy"} {append expected {,"stream_options":{"include_usage":true}}}
        append expected "\}"
        set status "200 OK"; set body {}
        if {$payload ne $expected} {set status "400 Bad Request"} elseif {$flavor eq "reject"} {
            set status "422 Unprocessable Entity"
        } else {
            set cached 30
            if {$flavor eq "cold"} {set cached 0}
            if {$flavor eq "bad"} {set cached 43}
            if {$flavor eq "missing"} {set cached {}}
            if {$provider eq "ollama"} {
                set fields {,"eval_count":7}
                if {$flavor ne "cacheonly"} {append fields {,"prompt_eval_count":42}}
                if {$cached ne {}} {append fields ",\"prompt_eval_cached_count\":$cached"}
                set first "{\"message\":{\"content\":\"o\"},\"done\":false}\n"
                set tail [format {{"message":{"content":"k"},"done":true%s}} $fields]
                append tail "\n"
            } else {
                set fields {"completion_tokens":7}
                if {$flavor ne "cacheonly"} {append fields {,"prompt_tokens":42}}
                if {$cached ne {}} {append fields ",\"prompt_tokens_details\":{\"cached_tokens\":$cached}"}
                set first {data: {"choices":[{"index":0,"delta":{"content":"o"},"finish_reason":null}]}}
                append first "\n\n"
                set tail {data: {"choices":[{"index":0,"delta":{"content":"k"},"finish_reason":"stop"}]}}
                append tail "\n\n" [format {data: {"choices":[],"usage":{%s}}} $fields] "\n\ndata: \[DONE\]\n\n"
            }
            set body "$first$tail"
        }
        set header "HTTP/1.1 $status\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n"
        if {$status eq "200 OK" && $flavor eq "slow"} {
            puts -nonewline $ch "$header$first"
            fileevent $ch readable {}
            unset buffers($ch)
            after 1500 [list slow_finish $ch $tail]
            return
        }
        puts -nonewline $ch "$header$body"
    } elseif {[string match "GET /api/tags *" $buffers($ch)]} {
        set body {{"models":[{"name":"abc"}]}}
        puts -nonewline $ch "HTTP/1.1 200 OK\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n$body"
    } elseif {[regexp {^GET (/(gui/|bad/)?api/ps) } $buffers($ch) -> path]} {
        set body {{"models":[{"name":"abc","context_length":8192},{"name":"abc:latest","context_length":16384},{"name":"unknown"},{"model":"fallback","context_length":4096},{"name":"named","model":"not-alias","context_length":2048},{"name":"k\u016f\u0148","context_length":1024}]}}
        set status "200 OK"
        if {$path eq "/bad/api/ps"} {
            set body {{"models":[{"name":"abc","context_length":8192},{"name":"other","context_length":-1}]}}
        }
        if {$path eq "/gui/api/ps" && [incr ::ps_requests] == 2} {
            set status "503 Unavailable"; set body {}
        }
        puts -nonewline $ch "HTTP/1.1 $status\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n$body"
    } elseif {[regexp {^POST (/(gui/|bad/)?api/show) } $buffers($ch) -> path]} {
        set payload [string range $buffers($ch) [expr {$end+4}] end]
        set status "200 OK"
        # Require the exact requested model and verbose=false. No messages,
        # context settings or editor contents may be included in this request.
        if {$payload eq {{"model":"abc","verbose":false}} ||
            $payload eq [encoding convertto utf-8 [format {{"model":"%s","verbose":false}} "k\u016f\u0148"]]} {
            set body {{"model_info":{"general.architecture":"llama","llama.context_length":65536,"other.context_length":999999},"serving_context_length":8192}}
        } elseif {$payload eq {{"model":"abc:latest","verbose":false}}} {
            set body {{"model_info":{"general.architecture":"llama","llama.context_length":131072}}}
        } elseif {$payload eq {{"model":"unknown","verbose":false}}} {
            set body {{"details":{}}}
        } elseif {$payload eq {{"model":"serving-only","verbose":false}}} {
            set body {{"serving_context_length":4096}}
        } elseif {$payload eq {{"model":"architecture-only","verbose":false}}} {
            set body {{"model_info":{"general.architecture":"llama","llama.context_length":16384}}}
        } else {
            set status "400 Bad Request"; set body {}
        }
        if {$path eq "/bad/api/show"} {
            set body {{"model_info":{"general.architecture":"llama","llama.context_length":-1},"serving_context_length":8192}}
        }
        if {$path eq "/gui/api/show" && [incr ::show_requests] == 2} {
            set status "503 Unavailable"; set body {}
        }
        puts -nonewline $ch "HTTP/1.1 $status\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n$body"
    } elseif {[string match "GET /v1/models *" $buffers($ch)] ||
        [string match "GET /bad-models *" $buffers($ch)]} {
        set body {{"object":"list","data":[{"id":"abc"},{"id":"def"}]}}
        if {[string match "GET /bad-models *" $buffers($ch)]} {
            set body {{"data":[{"id":"abc"},{"id":"bad\u0000name"}]}}
        }
        puts -nonewline $ch "HTTP/1.1 200 OK\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n$body"
    } elseif {[regexp {^POST /(stop-(ollama|llama)-(all|empty|combined|reject|badjson)|stops/(api/chat|v1/chat/completions)) } $buffers($ch) -> path]} {
        set payload [string range $buffers($ch) [expr {$end+4}] end]
        set llama [expr {[string match stop-llama-* $path] || $path eq "stops/v1/chat/completions"}]
        set expected {"model":"abc","messages":[{"role":"user","content":"hi"}],"stream":true}
        set expected "\{$expected"
        set fields {}
        if {[string match *-combined $path] || [string match stops/* $path] || [string match *-badjson $path]} {
            set fields {"temperature":0.000,"seed":0,}
            set json 1
        } else {set json 0}
        if {![string match *-empty $path]} {
            append fields {"stop":[" END ","\u000d\u000a\u0009","a\\b\"","STOP_UNICODE"]}
        }
        set fields [string map [list STOP_UNICODE "k\u016f\u0148"] $fields]
        if {$fields ne {}} {
            if {$llama} {append expected ",$fields"} else {append expected ",\"options\":\{$fields\}"}
        }
        if {$json} {
            if {$llama} {append expected {,"response_format":{"type":"json_object"}}} else {append expected {,"format":"json"}}
        }
        append expected "\}"
        set status "200 OK"; set body {}
        if {$payload ne [encoding convertto utf-8 $expected]} {set status "400 Bad Request"} elseif {[string match *-reject $path]} {
            set status "422 Unprocessable Entity"
        } else {
            set content {prefix END suffix}
            if {$json} {set content {{\"answer\":\"prefix END suffix\"}}}
            if {[string match *-badjson $path]} {set content {[]}}
            if {$llama} {
                set body [format {data: {"choices":[{"index":0,"delta":{"content":"%s"},"finish_reason":"stop"}]}} $content]
                append body "\n\ndata: \[DONE\]\n\n"
            } else {
                set body [format {{"message":{"content":"%s"},"done":true}} $content]
                append body "\n"
            }
        }
        puts -nonewline $ch "HTTP/1.1 $status\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n$body"
    } elseif {[regexp {^POST /(format-(ollama|llama)-(object|combined|text|invalid|duplicate|reject)|format(-bad)?/(api/chat|v1/chat/completions)) } $buffers($ch) -> path]} {
        set payload [string range $buffers($ch) [expr {$end+4}] end]
        set llama [expr {[string match format-llama-* $path] || [string match */v1/chat/completions $path]}]
        set expected {"model":"abc","messages":[{"role":"user","content":"hi"}],"stream":true}
        set expected "\{$expected"
        if {[string match *-combined $path] || [string match format*/* $path]} {
            if {$llama} {append expected {,"temperature":0.000,"seed":0}} else {append expected {,"options":{"temperature":0.000,"seed":0}}}
        }
        if {![string match *-text $path]} {
            if {$llama} {append expected {,"response_format":{"type":"json_object"}}} else {append expected {,"format":"json"}}
        }
        append expected "\}"
        set status "200 OK"; set body {}
        if {$payload ne $expected} {set status "400 Bad Request"} elseif {[string match *-reject $path]} {
            set status "422 Unprocessable Entity"
        } else {
            set content {{"answer":"[error NEVER_EXECUTE]"}}
            set content [string map [list {"} {\"}] $content]
            if {[string match *-invalid $path] || [string match format-bad/* $path]} {set content {[]}}
            if {[string match *-duplicate $path]} {set content {{\"a\":1,\"a\":2}}}
            if {[string match *-text $path]} {set content {plain text}}
            if {$llama} {
                set body [format {data: {"choices":[{"index":0,"delta":{"content":"%s"},"finish_reason":"stop"}]}} $content]
                append body "\n\ndata: \[DONE\]\n\n"
            } else {
                set body [format {{"message":{"content":"%s"},"done":true}} $content]
                append body "\n"
            }
        }
        puts -nonewline $ch "HTTP/1.1 $status\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n$body"
    } elseif {[regexp {^POST /(sample-(ollama|llama)-(all|empty|partial|reject)|sampling/(api/chat|v1/chat/completions)) } $buffers($ch) -> path]} {
        set payload [string range $buffers($ch) [expr {$end+4}] end]
        set llama [expr {[string match sample-llama-* $path] || $path eq "sampling/v1/chat/completions"}]
        set expected {"model":"abc","messages":[{"role":"user","content":"hi"}],"stream":true}
        set expected "\{$expected"
        set fields {}
        if {[string match *-partial $path]} {
            set fields {"temperature":2.000,"seed":2147483647}
        } elseif {![string match *-empty $path]} {
            set fields {"temperature":0.000,"top_p":0.875,"top_k":40,"seed":0}
        }
        if {$fields ne {}} {
            if {$llama} {append expected ",$fields"} else {append expected ",\"options\":\{$fields\}"}
        }
        append expected "\}"
        set status "200 OK"; set body {}
        if {$payload ne $expected} {set status "400 Bad Request"} elseif {[string match *-reject $path]} {
            set status "422 Unprocessable Entity"
        } elseif {$llama} {
            set part {{"choices":[{"index":0,"delta":{"content":"sampled"},"finish_reason":"stop"}]}}
            set body "data: $part\n\ndata: \[DONE\]\n\n"
        } else {
            set part {{"message":{"content":"sampled"},"done":true}}
            set body "$part\n"
        }
        puts -nonewline $ch "HTTP/1.1 $status\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n$body"
    } elseif {[regexp {^POST /(metadata-(ollama|llama)-(ok|only|bad|empty-tools|nonempty-tools|tool-finish)|gui/v1/chat/completions) } $buffers($ch) -> path]} {
        set payload [string range $buffers($ch) [expr {$end+4}] end]
        set status "200 OK"
        set body {}
        set expected {{"model":"abc","messages":[{"role":"user","content":"hi"}],"stream":true}}
        if {$payload ne $expected} {set status "400 Bad Request"} else {
            # Standalone metadata frame, mixed visible/metadata frame, and
            # visible terminal frame. The secret never belongs in the chat.
            if {[string match metadata-llama-* $path] || $path eq "gui/v1/chat/completions"} {
                set metadata {{"choices":[{"index":0,"delta":{"reasoning_content":"PRIVATE_METADATA_SENTINEL"},"finish_reason":null}]}}
                set visible {{"choices":[{"index":0,"delta":{"content":"alpha","reasoning_content":"PRIVATE_METADATA_MIXED"},"finish_reason":null}]}}
                set finish {{"choices":[{"index":0,"delta":{"content":"beta"},"finish_reason":"stop"}]}}
                if {[string match *-bad $path]} {
                    set metadata {{"choices":[{"index":0,"delta":{"reasoning_content":{},"content":"UNSUPPORTED_VISIBLE"},"finish_reason":null}]}}
                }
                if {[string match *-only $path]} {
                    set visible {{"choices":[{"index":0,"delta":{"reasoning_content":"PRIVATE_METADATA_MIXED"},"finish_reason":null}]}}
                    set finish {{"choices":[{"index":0,"delta":{},"finish_reason":"stop"}]}}
                }
                if {[string match *-empty-tools $path]} {
                    set metadata {{"choices":[{"index":0,"delta":{},"finish_reason":null}]}}
                    set visible {{"choices":[{"index":0,"delta":{"tool_calls":[],"content":"alpha"},"finish_reason":null}]}}
                    set finish {{"choices":[{"index":0,"delta":{"tool_calls":[],"content":"beta"},"finish_reason":"stop"}]}}
                } elseif {[string match *-nonempty-tools $path]} {
                    set metadata {{"choices":[{"index":0,"delta":{"tool_calls":[{}],"content":"UNSUPPORTED_VISIBLE"},"finish_reason":null}]}}
                } elseif {[string match *-tool-finish $path]} {
                    set metadata {{"choices":[{"index":0,"delta":{},"finish_reason":"tool_calls"}]}}
                }
                set body "data: $metadata\n\ndata: $visible\n\ndata: $finish\n\ndata: \[DONE\]\n\n"
            } else {
                set metadata {{"message":{"thinking":"PRIVATE_METADATA_SENTINEL"},"done":false}}
                set visible {{"message":{"content":"alpha","thinking":"PRIVATE_METADATA_MIXED"},"done":false}}
                set finish {{"message":{"content":"beta"},"done":true}}
                if {[string match *-bad $path]} {
                    set metadata {{"message":{"thinking":{},"content":"UNSUPPORTED_VISIBLE"},"done":false}}
                }
                if {[string match *-only $path]} {
                    set visible {{"message":{"thinking":"PRIVATE_METADATA_MIXED"},"done":false}}
                    set finish {{"done":true}}
                }
                set body "$metadata\n$visible\n$finish\n"
            }
        }
        puts -nonewline $ch "HTTP/1.1 $status\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n$body"
    } elseif {[string match "POST /llama-* *" $buffers($ch)]} {
        set payload [string range $buffers($ch) [expr {$end+4}] end]
        set status "200 OK"
        set body {}
        if {$payload eq {{"model":"abc","messages":[{"role":"user","content":"hi"}],"stream":false}} &&
            [string match "POST /llama-chat *" $buffers($ch)]} {
            set body {{"choices":[{"index":0,"message":{"role":"assistant","content":"a\u0000b"},"finish_reason":"stop"}]}}
        } elseif {$payload eq {{"model":"abc","messages":[{"role":"user","content":"hi"}],"stream":true}}} {
            set chunk {{"choices":[{"index":0,"delta":{"content":"a\u0000b"},"finish_reason":null}]}}
            set tail {{"choices":[{"index":0,"delta":{"content":"c"},"finish_reason":"stop"}]}}
            set body "data: $chunk\r\n\r\n"
            if {[string match "POST /llama-ok *" $buffers($ch)]} {
                append body "data: $tail\n\ndata: \[DONE\]\n\n"
            } elseif {[string match "POST /llama-missing *" $buffers($ch)]} {
                append body "data: $tail\n\n"
            } elseif {[string match "POST /llama-early *" $buffers($ch)]} {
                append body "data: \[DONE\]\n\n"
            } elseif {[string match "POST /llama-trailing *" $buffers($ch)]} {
                append body "data: $tail\n\ndata: \[DONE\]\n\ndata: $chunk\n\n"
            } elseif {[string match "POST /llama-length *" $buffers($ch)]} {
                set tail [string map {stop length} $tail]
                append body "data: $tail\n\ndata: \[DONE\]\n\n"
            } elseif {[string match "POST /llama-error *" $buffers($ch)]} {
                set err {{"error":{"message":"untrusted"}}}
                append body "data: $err\n\n"
            } elseif {[string match "POST /llama-http *" $buffers($ch)]} {
                set status "500 Error"
            } elseif {[string match "POST /llama-slow *" $buffers($ch)]} {
                set tail "data: $tail\n\ndata: \[DONE\]\n\n"
                set total [expr {[string length $body]+[string length $tail]}]
                puts -nonewline $ch "HTTP/1.1 200 OK\r\nContent-Length: $total\r\nConnection: close\r\n\r\n$body"
                fileevent $ch readable {}
                unset buffers($ch)
                after 1500 [list slow_finish $ch $tail]
                return
            } else {set status "400 Bad Request";set body {}}
        } else {set status "400 Bad Request"}
        puts -nonewline $ch "HTTP/1.1 $status\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n$body"
    } elseif {[string match "POST /api/chat *" $buffers($ch)] &&
        [string range $buffers($ch) [expr {$end+4}] end] eq {{"model":"abc","messages":[{"role":"user","content":"hi"}],"stream":false}}} {
        set body {{"message":{"content":"a\u0000b"},"done":true}}
        puts -nonewline $ch "HTTP/1.1 200 OK\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n$body"
    } elseif {[string match "POST /gui/api/chat *" $buffers($ch)]} {
        set payload [string range $buffers($ch) [expr {$end+4}] end]
        set status "200 OK"
        if {$payload eq {{"model":"abc","messages":[{"role":"user","content":"hi"}],"stream":true}}} {
            set metadata {{"message":{"thinking":"PRIVATE_METADATA_SENTINEL"},"done":false}}
            set visible {{"message":{"content":"hello","thinking":"PRIVATE_METADATA_MIXED"},"done":true}}
            set body "$metadata\n$visible\n"
        } elseif {$payload eq {{"model":"abc","messages":[{"role":"user","content":"hi"},{"role":"assistant","content":"hello"},{"role":"user","content":"again"}],"stream":true}}} {
            set body "{\"message\":{\"content\":\"second\"},\"done\":true}\n"
        } else {
            set status "400 Bad Request"
            set body {}
        }
        puts -nonewline $ch "HTTP/1.1 $status\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n$body"
    } elseif {[string match "POST /stream* *" $buffers($ch)] &&
        [string range $buffers($ch) [expr {$end+4}] end] eq {{"model":"abc","messages":[{"role":"user","content":"hi"}],"stream":true}}} {
        set body "{\"message\":{\"content\":\"a\\u0000b\"},\"done\":false}\n"
        if {[string match "POST /stream-slow *" $buffers($ch)]} {
            set tail "{\"message\":{\"content\":\"c\"},\"done\":true}\n"
            set total [expr {[string length $body]+[string length $tail]}]
            puts -nonewline $ch "HTTP/1.1 200 OK\r\nContent-Length: $total\r\nConnection: close\r\n\r\n$body"
            fileevent $ch readable {}
            unset buffers($ch)
            after 1500 [list slow_finish $ch $tail]
            return
        }
        set status "200 OK"
        if {[string match "POST /stream-ok *" $buffers($ch)]} {
            append body "{\"message\":{\"content\":\"c\"},\"done\":true}\n"
        } elseif {[string match "POST /stream-metrics *" $buffers($ch)]} {
            set body {{"message":{"content":"A\r"},"done":false}}
            append body "\n" {{"message":{"content":"\n\u00e9\nZ"},"done":true}} "\n"
        } elseif {[string match "POST /stream-metrics-lf *" $buffers($ch)]} {
            set body {{"message":{"content":"a\n\u00e9\n"},"done":true}}
            append body "\n"
        } elseif {[string match "POST /stream-empty *" $buffers($ch)]} {
            set body {{"message":{"content":""},"done":true}}
            append body "\n"
        } elseif {[string match "POST /stream-trailing *" $buffers($ch)]} {
            append body "{\"done\":true}\n{\"done\":true}\n"
        } elseif {[string match "POST /stream-truncated *" $buffers($ch)]} {
            append body "{\"done\":true}"
        } elseif {[string match "POST /stream-length *" $buffers($ch)]} {
            append body "{\"message\":{\"content\":\"c\"},\"done\":true,\"done_reason\":\"length\"}\n"
        } elseif {[string match "POST /stream-error *" $buffers($ch)]} {
            append body "{\"error\":\"bad\"}\n"
        } elseif {[string match "POST /stream-http *" $buffers($ch)]} {
            set status "500 Error"
            append body "{\"done\":true}\n"
        }
        puts -nonewline $ch "HTTP/1.1 $status\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n$body"
    } elseif {[string match "POST /incomplete *" $buffers($ch)]} {
        set body {{"message":{"content":"partial"},"done":false}}
        puts -nonewline $ch "HTTP/1.1 200 OK\r\nContent-Length: [string length $body]\r\nConnection: close\r\n\r\n$body"
    } elseif {[string match "GET /redirect *" $buffers($ch)]} {
        puts -nonewline $ch "HTTP/1.1 302 Found\r\nLocation: /ok\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
    } elseif {[string match "GET /ok *" $buffers($ch)] ||
        ([string match "POST /ok *" $buffers($ch)] && [string range $buffers($ch) [expr {$end+4}] end] eq "{}")} {
        puts -nonewline $ch "HTTP/1.1 200 OK\r\nContent-Length: 6\r\nConnection: close\r\n\r\nabcdef"
    } else {
        puts -nonewline $ch "HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
    }
    unset buffers($ch)
    close $ch
}
proc slow_finish {ch tail} {
    catch {puts -nonewline $ch $tail}
    catch {close $ch}
}
proc finished {ch} {
    if {[eof $ch]} {
        fconfigure $ch -blocking 1
        set ::result [catch {close $ch} msg]
        if {$::result} {puts stderr $msg}
    } else {puts -nonewline [read $ch]}
}
set server [socket -server accept -myaddr 127.0.0.1 0]
set port [lindex [fconfigure $server -sockname] end]
set ::env(IDE_TEST_ENDPOINT) http://127.0.0.1:$port
if {[llength $argv] == 1} {
    set child [open [list | [lindex $argv 0] $::env(IDE_TEST_ENDPOINT) 2>@1] r]
} else {
    set child [open [list | {*}$argv 2>@1] r]
}
fconfigure $child -blocking 0
fileevent $child readable [list finished $child]
after 20000 {set ::result 1}
vwait ::result
close $server
exit $::result
