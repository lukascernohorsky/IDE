# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::document {}

# Read UTF-8 text losslessly. Unsupported encodings and mixed EOLs are
# rejected rather than silently rewritten.
proc ::ide::document::read {path} {
    set ch [open $path rb]
    try { set bytes [::read $ch] } finally { close $ch }
    return [decode $bytes]
}

# Refresh a saved editor's document snapshot, including encoding metadata
# and the original bytes used by later saves. Detached/unsaved editors have
# no disk source. This helper never modifies the file or the input dictionary.
proc ::ide::document::reload {doc} {
    set path [dict get $doc path]
    if {$path eq {}} {error "Save this document before reloading"}
    if {[file type $path] ne "file"} {error "Not a regular document file"}
    return [dict merge [read $path] [dict create path $path]]
}

proc ::ide::document::decode {bytes} {
    set bom [expr {[string range $bytes 0 2] eq [binary format H* efbbbf]}]
    # A Tcl expr ternary coerces numeric-looking byte strings to numbers.
    # Preserve the payload verbatim, including leading zeroes and spaces.
    set payload $bytes
    if {$bom} {set payload [string range $bytes 3 end]}
    set text [encoding convertfrom utf-8 $payload]
    if {[encoding convertto utf-8 $text] ne $payload || [string first "\x00" $text] >= 0} {
        error "Only valid UTF-8 text without NUL is supported"
    }
    set crlf [regexp -all {\r\n} $text]
    set normalized [string map [list "\r\n" "\n"] $text]
    set cr [regexp -all {\r} $normalized]
    set lf [expr {[regexp -all {\n} $normalized] - $crlf}]
    if {($crlf > 0) + ($cr > 0) + ($lf > 0) > 1} {
        error "Mixed line endings are not yet supported"
    }
    set eol [expr {$crlf ? "\r\n" : ($cr ? "\r" : "\n")}]
    return [dict create text [string map [list "\r" "\n"] $normalized] eol $eol bom $bom original $bytes]
}

# Parse a one-based decimal editor line. Leading zeroes are decimal,
# not Tcl's octal integer notation. Reject oversized requests before arithmetic.
proc ::ide::document::line_number {value limit} {
    set value [string trim $value]
    if {![regexp {^[0-9]+$} $value]} {error "Enter a line number from 1 to $limit"}
    set value [string trimleft $value 0]
    if {$value eq {} || [string length $value] > [string length $limit] || $value > $limit} {
        error "Enter a line number from 1 to $limit"
    }
    return $value
}

# An omitted column means the logical line start. An explicit one-based
# decimal column may point immediately after the final character.
proc ::ide::document::column_offset {value lastOffset} {
    if {[string trim $value] eq {}} {return 0}
    set limit [expr {$lastOffset+1}]
    if {[catch {line_number $value $limit} column]} {
        error "Enter a column number from 1 to $limit"
    }
    return [expr {$column-1}]
}

# Indent full editor lines by four spaces, or remove one leading tab
# or up to four leading spaces. Preserve all content after indentation.
proc ::ide::document::indent_lines {text mode {width 4}} {
    if {$width ni {2 4 8}} {error "Invalid indentation width"}
    if {$mode ni {indent outdent}} {error "Invalid indentation mode"}
    set lines [split $text "\n"]
    if {$text eq {}} {set lines [list {}]}
    set result {}
    foreach line $lines {
        if {$mode eq "indent"} {
            lappend result "[string repeat { } $width]$line"
        } elseif {[string index $line 0] eq "\t"} {
            lappend result [string range $line 1 end]
        } else {
            set n 0
            while {$n < $width && [string index $line $n] eq " "} {incr n}
            lappend result [string range $line $n end]
        }
    }
    return [join $result "\n"]
}

# Measure an ASCII space/tab prefix; legacy conversion callers use four.
proc ::ide::document::indentation_width {indent {stop 4}} {
    if {$stop ni {2 4 8}} {error "Invalid indentation width"}
    set parts [split $indent "\t"]
    set width 0
    foreach spaces [lrange $parts 0 end-1] {
        incr width [string length $spaces]
        incr width [expr {$stop - $width % $stop}]
    }
    incr width [string length [lindex $parts end]]
    return $width
}

# Expand only leading ASCII tabs to the next four-column indentation
# stop. Internal tabs, trailing whitespace, Unicode and line breaks stay exact.
proc ::ide::document::expand_indentation_tabs {text} {
    set result {}
    foreach line [split $text "\n"] {
        regexp -- {^[ \t]*} $line indent
        if {[string first "\t" $indent] < 0} {
            lappend result $line
            continue
        }
        set width [indentation_width $indent]
        lappend result "[string repeat { } $width][string range $line [string length $indent] end]"
    }
    return [join $result "\n"]
}

# Canonicalize leading indentation to full four-column tabs and residual
# spaces, keeping all characters after the indentation prefix unchanged.
proc ::ide::document::compress_indentation_tabs {text} {
    set result {}
    foreach line [split $text "\n"] {
        regexp -- {^[ \t]*} $line indent
        set width [indentation_width $indent]
        set canonical "[string repeat "\t" [expr {$width/4}]][string repeat { } [expr {$width%4}]]"
        lappend result "$canonical[string range $line [string length $indent] end]"
    }
    return [join $result "\n"]
}

# Map the logical cursor through indentation compression. Inside a run merged
# into one tab, choose the preceding representable indentation boundary.
proc ::ide::document::compressed_indentation_column {text column} {
    regexp -- {^[ \t]*} $text indent
    set oldLength [string length $indent]
    set width [indentation_width $indent]
    set tabs [expr {$width/4}]
    if {$column >= $oldLength} {
        return [expr {$column - $oldLength + $tabs + $width%4}]
    }
    set before [indentation_width [string range $indent 0 [expr {$column-1}]]]
    if {$before < 4*$tabs} {return [expr {$before/4}]}
    return [expr {$tabs + $before - 4*$tabs}]
}

# Tk indices must already be canonical line.column strings, with any
# selection endpoint clamped to the real document end by the caller.
proc ::ide::document::selected_line_span {ranges} {
    if {[llength $ranges] != 2} {return {}}
    lassign $ranges start finish
    lassign [split $start .] first firstColumn
    lassign [split $finish .] last lastColumn
    if {$first > $last || ($first == $last && $firstColumn >= $lastColumn)} {return {}}
    set newline [expr {$last > $first && $lastColumn == 0}]
    if {$newline} {incr last -1}
    return [dict create first $first last $last newline $newline]
}

# Plan indices for a selected block without touching unselected lines.
proc ::ide::document::line_block_plan {first last final direction} {
    if {$first < 1 || $last < $first || $last > $final} {return {}}
    switch -- $direction {
        up {
            if {$first == 1} {return {}}
            return [dict create first [expr {$first-1}] last $last selection [expr {$first-1}]]
        }
        down {
            if {$last == $final} {return {}}
            return [dict create first $first last [expr {$last+1}] selection [expr {$first+1}]]
        }
        duplicate {
            return [dict create first $first last $last selection [expr {$last+1}]]
        }
        default {error "Unknown selected-line operation"}
    }
}

# Join complete logical lines using one ASCII space at each nonblank
# boundary. Keep leading indentation of the first line and trailing
# whitespace of the last, except whitespace-only lines at join boundaries.
proc ::ide::document::join_lines {text} {
    set lines [split $text "\n"]
    if {[llength $lines] < 2} {return $text}
    set pieces {}
    set last [expr {[llength $lines]-1}]
    set i 0
    foreach line $lines {
        if {$i == 0} {
            set piece [string trimright $line " \t"]
        } elseif {$i == $last} {
            set piece [string trimleft $line " \t"]
        } else {
            set piece [string trim $line " \t"]
        }
        if {$piece ne {}} {lappend pieces $piece}
        incr i
    }
    return [join $pieces " "]
}

# Sort complete logical lines using Tcl's locale-independent string order.
# Do not convert numbers, trim whitespace, or remove duplicate lines.
proc ::ide::document::sort_lines {text direction} {
    switch -- $direction {
        ascending {set order -increasing}
        descending {set order -decreasing}
        default {error "Unknown line sort direction"}
    }
    return [join [lsort -ascii $order [split $text "\n"]] "\n"]
}

# Keep the first occurrence of every exact logical line, without sorting.
# Dict keys are literal strings; whitespace, case and numeric spelling matter.
proc ::ide::document::unique_lines {text} {
    set seen {}
    set result {}
    foreach line [split $text "\n"] {
        if {[dict exists $seen $line]} {continue}
        dict set seen $line 1
        lappend result $line
    }
    return [join $result "\n"]
}

# Textual line comments: leave blank lines and indentation unchanged. If
# every nonblank line starts with the marker, remove one marker and at most
# one following ASCII space; otherwise prepend the marker to every nonblank line.
proc ::ide::document::toggle_line_comments {text marker} {
    if {$marker ni {// # %}} {error "Unsupported line comment marker"}
    set lines [split $text "\n"]
    set width [string length $marker]
    set allCommented 1
    foreach line $lines {
        regexp -- {^[ \t]*} $line indent
        set tail [string range $line [string length $indent] end]
        if {$tail ne {} && [string range $tail 0 [expr {$width-1}]] ne $marker} {
            set allCommented 0
            break
        }
    }
    set result {}
    foreach line $lines {
        regexp -- {^[ \t]*} $line indent
        set tail [string range $line [string length $indent] end]
        if {$tail eq {}} {
            lappend result $line
        } elseif {$allCommented} {
            set tail [string range $tail $width end]
            if {[string index $tail 0] eq " "} {set tail [string range $tail 1 end]}
            lappend result "$indent$tail"
        } else {
            lappend result "$indent$marker $tail"
        }
    }
    return [join $result "\n"]
}

# Explicit case conversion uses Tcl's Unicode string case mapping.
proc ::ide::document::change_case {text mode} {
    switch -- $mode {
        upper {return [string toupper $text]}
        lower {return [string tolower $text]}
        default {error "Unknown case conversion"}
    }
}

# Explicit editor formatting operations, never performed implicitly on save.
# Work on normalized LF text and preserve non-ASCII whitespace, internal
# spaces and the exact existing line-break count when trimming.
proc ::ide::document::trim_trailing_whitespace {text} {
    return [regsub -all -line -- {[ \t]+$} $text {}]
}
proc ::ide::document::ensure_final_newline {text} {
    if {$text eq {} || [string index $text end] eq "\n"} {return $text}
    append text "\n"
    return $text
}

# Work with normalized editor text: a line-ending choice changes only
# how the next explicit save encodes line breaks, not the editor contents.
proc ::ide::document::with_line_ending {doc ending} {
    switch -- $ending {
        LF {dict set doc eol "\n"}
        CRLF {dict set doc eol "\r\n"}
        CR {dict set doc eol "\r"}
        default {error "Unknown line ending"}
    }
    return $doc
}
# An explicit UTF-8 save choice changes only BOM metadata. Preserve the
# original disk bytes for optimistic save protection until save succeeds.
proc ::ide::document::with_encoding {doc encoding} {
    switch -- $encoding {
        UTF-8 {dict set doc bom 0}
        {UTF-8 BOM} {dict set doc bom 1}
        default {error "Unsupported document encoding"}
    }
    return $doc
}
proc ::ide::document::format_label {doc} {
    switch -- [dict get $doc eol] {
        "\n" {set ending LF}
        "\r\n" {set ending CRLF}
        "\r" {set ending CR}
        default {error "Invalid line ending"}
    }
    set encoding UTF-8
    if {[dict get $doc bom]} {append encoding " BOM"}
    return "$encoding | $ending"
}
proc ::ide::document::encode {text eol bom} {
    if {$eol ni {"\n" "\r\n" "\r"} || $bom ni {0 1} ||
        [string first "\x00" $text] >= 0 || [string first "\r" $text] >= 0} {
        error "Invalid document text or encoding metadata"
    }
    set payload [encoding convertto utf-8 [string map [list "\n" $eol] $text]]
    if {$bom} { set payload [binary format H* efbbbf]$payload }
    return $payload
}

# Write within the destination directory and replace only after a successful
# close. Avoid replacing a symlink or overwriting known external changes.
proc ::ide::document::save {path text eol bom {expected {}} {check 0}} {
    set path [file join [file normalize [file dirname $path]] [file tail $path]]
    if {![catch {file type $path} type] && $type ne "file"} {
        error "Destination is not a regular file"
    }
    if {$check} {
        if {![file isfile $path] || [dict get [read $path] original] ne $expected} {
            error "File changed on disk; reload or save under a different name"
        }
    }
    set bytes [encode $text $eol $bom]
    lassign [::ide::save_temp::create $path .ide-save] ch tmp
    try {
        # Binary translation is supported by both Tcl 8.6 and Tcl 9.
        fconfigure $ch -translation binary
        puts -nonewline $ch $bytes
        close $ch
        set ch {}
        if {$::tcl_platform(platform) eq "unix" && [file exists $path]} {
            file attributes $tmp -permissions [file attributes $path -permissions]
        }
        file rename -force -- $tmp $path
    } finally {
        if {$ch ne {}} { catch {close $ch} }
        if {[file exists $tmp]} { file delete -- $tmp }
    }
    return $bytes
}

# Empty return means the native Tk binding should handle the key instead.
proc ::ide::document::copy_indent_newline {prefix} {
    if {[string length $prefix] > 4096} {return {}}
    regexp {^[ \t]*} $prefix indent
    return "\n$indent"
}
proc ::ide::document::spaces_for_indent_tab {prefix width} {
    if {$width ni {2 4 8}} {error "Invalid indentation width"}
    if {[string length $prefix] > 4096 || ![regexp {^[ \t]*$} $prefix]} {return {}}
    set column [indentation_width $prefix $width]
    return [string repeat { } [expr {$width-$column%$width}]]
}
proc ::ide::document::indent_settings {auto spaces width} {
    if {$auto ni {0 1} || $spaces ni {0 1} || $width ni {2 4 8}} {error "Invalid indentation preferences"}
    return [dict create auto $auto spaces $spaces width $width]
}
