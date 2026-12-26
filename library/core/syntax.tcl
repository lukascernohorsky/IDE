# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::syntax {}
proc ::ide::syntax::language {path} {
    if {[string tolower [file tail $path]] in {makefile gnumakefile makefile.inc makefile.native}} {return make}
    switch -nocase -- [file extension $path] {
        .c - .h - .cc - .cpp - .cxx - .c++ - .hh - .hpp - .hxx - .h++ - .js - .ts {return c}
        .tcl - .tk - .py - .sh {return hash}
        .erl - .hrl {return erlang}
        .mk {return make}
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
        make {
            set pattern {#[^\n]*|\.(?:include|sinclude|if|ifdef|ifndef|elif|else|endif|for|endfor|undef|export|unexport|error|warning|info)\M}
            set keywords {include sinclude ifdef ifndef ifeq ifneq else endif define endef override export unexport private vpath .include .sinclude .if .ifdef .ifndef .elif .else .endif .for .endfor .undef .export .unexport .error .warning .info}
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

# Explicit bounded delimiter navigation. C/C++ mode shields ordinary
# comments and string/character literals; other files are textual.
# Indices are Unicode scalars (Tcl split units), not Tcl 8.6 code units.
proc ::ide::syntax::delimiter_mode {path} {
    if {[string tolower [file extension $path]] in {.c .h .cc .cpp .cxx .c++ .hh .hpp .hxx .h++}} {return c}
    return literal
}
proc ::ide::syntax::delimiter_c_skip {chars i} {
    set n [llength $chars]
    set ch [lindex $chars $i]
    set next [lindex $chars [expr {$i+1}]]
    if {$ch eq "/" && $next eq "/"} {
        for {set j [expr {$i+2}]} {$j < $n} {incr j} {
            if {[lindex $chars $j] eq "\n" && [lindex $chars [expr {$j-1}]] ne "\\"} {return $j}
        }
        return $n
    }
    if {$ch eq "/" && $next eq "*"} {
        for {set j [expr {$i+2}]} {$j+1 < $n} {incr j} {
            if {[lindex $chars $j] eq "*" && [lindex $chars [expr {$j+1}]] eq "/"} {return [expr {$j+2}]}
        }
        return $n
    }
    if {$ch ne "\"" && $ch ne "'"} {return $i}
    if {$ch eq "\"" && [regexp {(?:^|[^[:alnum:]_])(?:u8|u|U|L)?R$} [join [lrange $chars [expr {max(0,$i-4)}] [expr {$i-1}]] {}]]} {
        set delim {}; set valid 0
        for {set j [expr {$i+1}]} {$j < $n && $j <= $i+17} {incr j} {
            set d [lindex $chars $j]
            if {$d eq "("} {set valid 1; break}
            if {![regexp {^[!-~]$} $d] || $d in [list "(" ")" "\\"]} {break}
            lappend delim $d
        }
        if {$valid} {
            set closing [list ")" {*}$delim "\""]
            set width [llength $closing]
            for {incr j} {$j < $n} {incr j} {
                if {[lindex $chars $j] eq ")" && [lrange $chars $j [expr {$j+$width-1}]] eq $closing} {return [expr {$j+$width}]}
            }
            return $n
        }
    }
    for {set j [expr {$i+1}]} {$j < $n} {incr j} {
        set c [lindex $chars $j]
        if {$c eq "\\"} {incr j; continue}
        if {$c eq $ch} {return [expr {$j+1}]}
        if {$c eq "\n"} {return $j}
    }
    return $n
}
proc ::ide::syntax::delimiter_find {text cursor mode} {
    if {$mode ni {c literal}} {error "Unknown delimiter mode"}
    if {[string length $text] > 262144} {error "Delimiter navigation is limited to 262,144 characters."}
    set chars [split $text {}]
    set n [llength $chars]
    if {![regexp {^(0|[1-9][0-9]*)$} $cursor] || $cursor > $n} {error "Invalid delimiter cursor"}
    set opens [dict create "(" ")" "\[" "\]" "\{" "\}"]
    set closes [list ")" "\]" "\}"]
    set candidate -1
    foreach k [list $cursor [expr {$cursor-1}]] {
        if {$k >= 0 && $k < $n && ([dict exists $opens [lindex $chars $k]] || [lindex $chars $k] in $closes)} {
            set candidate $k
            break
        }
    }
    set depth 0; set adjacent {}; set enclosing {}
    for {set i 0} {$i < $n} {incr i} {
        if {$mode eq "c"} {
            set after [delimiter_c_skip $chars $i]
            if {$after > $i} {set i [expr {$after-1}]; continue}
        }
        set ch [lindex $chars $i]
        if {[dict exists $opens $ch]} {
            set stack([incr depth]) [list $i [dict get $opens $ch]]
        } elseif {$ch in $closes && $depth} {
            lassign $stack($depth) a expected
            if {$ch ne $expected} {array unset stack; set depth 0; continue}
            unset stack($depth); incr depth -1
            if {$candidate == $a || $candidate == $i} {
                set adjacent [list $a $i [expr {$candidate == $a ? $i : $a}]]
            }
            if {$a <= $cursor && $cursor <= $i+1 && ($enclosing eq {} || $a >= [lindex $enclosing 0])} {
                set enclosing [list $a $i]
            }
        }
    }
    return [dict create adjacent $adjacent enclosing $enclosing]
}
