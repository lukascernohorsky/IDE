# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::syntax {}
proc ::ide::syntax::language {path} {
    switch -nocase -- [file extension $path] {
        .c - .h - .cc - .cpp - .cxx - .c++ - .hh - .hpp - .hxx - .h++ - .js - .ts {return c}
        .tcl - .tk - .py - .sh {return hash}
        .erl - .hrl {return erlang}
        default {return plain}
    }
}
# Conservative lexical coloring, not a parser. Offsets are Tcl characters.
proc ::ide::syntax::spans {text lang} {
    if {$lang eq "plain" || [string length $text] > 262144} {return {}}
    set strings {"(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'}
    switch -- $lang {
        c {
            # Preserve comment coloring while a block is still being typed.
            set pattern {//[^\n]*|/\*(?:[^*]|\*+[^*/])*(?:\*+/|\**$)}
            set keywords {if else for while do switch case break continue return struct typedef enum union static const void int char long short unsigned signed double float bool class function let var throw try catch new}
        }
        hash {
            set pattern {#[^\n]*}
            set keywords {if else elif elseif for foreach while proc namespace return break continue set dict list try catch finally class def import from global lambda with yield}
        }
        erlang {
            set pattern {%[^\n]*}
            set keywords {case of end receive after try catch fun when begin if andalso orelse}
        }
        default {return {}}
    }
    append pattern | $strings {|\m[[:alpha:]_][[:alnum:]_]*\M|\m[0-9]+(?:\.[0-9]+)?\M}
    set out {}
    set offset 0
    while {[regexp -indices -start $offset -- $pattern $text match]} {
        lassign $match a b
        set token [string range $text $a $b]
        set first [string index $token 0]
        if {$first eq "\"" || $first eq "'"} {
            set kind string
        } elseif {$first in {/ # %}} {
            set kind comment
        } elseif {$token in $keywords} {
            set kind keyword
        } elseif {[string is digit -strict $first]} {
            set kind number
        } else {
            set kind {}
        }
        if {$kind ne {}} {lappend out [list $kind $a [expr {$b+1}]]}
        set offset [expr {$b+1}]
    }
    return $out
}
