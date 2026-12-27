# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::search {}
# The current-document Find dialog takes one literal, single-line term.
# Preserve spaces and punctuation; do not normalize or interpret the term.
proc ::ide::search::document_query {needle} {
    if {$needle eq {} || [string length $needle] > 1024 ||
        [regexp {[\x00\r\n]} $needle]} {
        error "Enter a nonempty single-line search term (up to 1024 characters)."
    }
    return $needle
}

# An empty replacement removes the selected literal match. Otherwise the
# entry has the same single-line bound as the query; never interpret text.
proc ::ide::search::document_replacement {replacement} {
    if {[string length $replacement] > 1024 ||
        [regexp {[\x00\r\n]} $replacement]} {
        error "Enter a single-line replacement (up to 1024 characters)."
    }
    return $replacement
}

proc ::ide::search::document_matches {text needle matchCase} {
    if {$matchCase} {return [string equal $text $needle]}
    return [string equal -nocase $text $needle]
}

proc ::ide::search::read_file {path {limit 1048576}} {
    if {![string is entier -strict $limit] || $limit < 0 || $limit > 1048576} {
        error "Invalid file read limit"
    }
    if {[file type $path] ne "file"} {error "Not a regular file"}
    set c [open $path rb]
    try {set bytes [read $c [expr {$limit+1}]]} finally {close $c}
    if {[string length $bytes] > $limit} {error "File too large"}
    return [::ide::document::decode $bytes]
}
proc ::ide::search::line_at {text index} {
    expr {1 + [regexp -all -- {\n} [string range $text 0 [expr {$index-1}]]]}
}
# Navigation only needs the first match, not a count of the whole editor.
proc ::ide::search::first_match_line {text needle {matchCase 1}} {
    if {$needle eq {}} {error "Search term is empty"}
    if {!$matchCase} {
        set text [string tolower $text]
        set needle [string tolower $needle]
    }
    set at [string first $needle $text]
    if {$at < 0} {return 0}
    return [line_at $text $at]
}
proc ::ide::search::match_summary {text needle {matchCase 1}} {
    if {$needle eq {}} {error "Search term is empty"}
    if {!$matchCase} {
        set text [string tolower $text]
        set needle [string tolower $needle]
    }
    set n 0
    set from 0
    set first_line 0
    while {[set at [string first $needle $text $from]] >= 0} {
        if {$n == 0} {set first_line [line_at $text $at]}
        incr n
        set from [expr {$at+[string length $needle]}]
    }
    return [dict create count $n first_line $first_line]
}
proc ::ide::search::matches {text needle {matchCase 1}} {
    return [dict get [match_summary $text $needle $matchCase] count]
}
# Restrict the pattern grammar to * and ?; bracket/backslash characters
# are literal, not Tcl or filesystem glob syntax. Match names without a
# slash against the basename; with slash against the relative path.
# Compile once before traversal, never open a path from a pattern.
proc ::ide::search::path_patterns {text} {
    if {[string length $text] > 1024 || [regexp {[\x00\r\n]} $text]} {
        error "Enter single-line file patterns (up to 1024 characters)."
    }
    set result {}
    foreach part [split $text {;}] {
        set pattern [string trim $part]
        if {$pattern eq {}} {continue}
        if {[llength $result] >= 16 || [string length $pattern] > 160} {
            error "Use at most 16 file patterns, each up to 160 characters."
        }
        set scope [expr {[string first / $pattern] < 0 ? "name" : "path"}]
        set glob {}
        foreach c [split $pattern {}] {
            if {$c eq "\\" || $c eq "\[" || $c eq "\]"} {append glob "\\"}
            append glob $c
        }
        lappend result [list $scope $glob]
    }
    return $result
}
proc ::ide::search::path_pattern_match {patterns parts} {
    set name [lindex $parts end]
    set path [join $parts /]
    foreach rule $patterns {
        lassign $rule scope glob
        if {$scope eq "name"} {set value $name} else {set value $path}
        if {[string match -nocase $glob $value]} {return 1}
    }
    return 0
}
proc ::ide::search::path_allowed {includes excludes parts} {
    expr {(![llength $includes] || [path_pattern_match $includes $parts]) &&
        ![path_pattern_match $excludes $parts]}
}

proc ::ide::search::scan {root needle {matchCase 1} {include {}} {exclude {}}} {
    if {$needle eq {} || [string length $needle] > 1024} {error "Invalid search term"}
    set includes [path_patterns $include]
    set excludes [path_patterns $exclude]
    set queue [list [list [file normalize $root] 0 {}]]
    set filtered 0
    set hits {}
    set examined 0
    set truncated 0
    set skipped 0
    set stop 0
    while {[llength $queue]} {
        lassign [lindex $queue 0] dir depth parts
        set queue [lrange $queue 1 end]
        if {[catch {
            if {[file type $dir] ne "directory"} {error "Not a directory"}
            set names [glob -nocomplain -tails -directory $dir -- * .*]
        }]} {incr skipped; continue}
        foreach name [lsort -dictionary -unique $names] {
            if {$name in {. .. .git BitKeeper SCCS}} {continue}
            # Reaching a bound is not itself proof of omitted work. Stop
            # before examining a 5001st eligible entry, or after discovering
            # a 201st matching file (without adding it to the result list).
            if {$examined >= 5000} {
                set truncated 1
                set stop 1
                break
            }
            incr examined
            set path [file join $dir ./$name]
            set childParts [concat $parts [list $name]]
            if {[catch {file type $path} kind]} {incr skipped; continue}
            if {$kind in {file directory} && [catch {file normalize $path} path]} {incr skipped; continue}
            if {$kind eq "directory"} {
                if {$depth < 24} {
                    lappend queue [list $path [expr {$depth+1}] $childParts]
                } else {set truncated 1}
                continue
            }
            if {$kind ne "file"} {incr skipped; continue}
            if {![path_allowed $includes $excludes $childParts]} {incr filtered; continue}
            if {[catch {read_file $path} doc]} {incr skipped; continue}
            set text [dict get $doc text]
            set summary [match_summary $text $needle $matchCase]
            if {[dict get $summary count]} {
                if {[llength $hits] >= 200} {
                    set truncated 1
                    set stop 1
                    break
                }
                lappend hits [dict merge [dict create path $path] $summary]
            }
        }
        if {$stop} {break}
    }
    return [dict create hits $hits examined $examined skipped $skipped filtered $filtered truncated $truncated]
}
proc ::ide::search::replace_text {text needle replacement {matchCase 1}} {
    if {$needle eq {}} {error "Search term is empty"}
    if {!$matchCase} {return [string map -nocase [list $needle $replacement] $text]}
    return [string map [list $needle $replacement] $text]
}

# Bound bulk replacement so a short repeated term cannot create an enormous
# editor allocation. Individual Find and Replace remain available.
proc ::ide::search::document_replace_all {text needle replacement matchCase} {
    document_query $needle
    document_replacement $replacement
    set limit 1048576
    if {[string length $text] > $limit} {error "Replace All supports up to 1048576 characters."}
    set count [matches $text $needle $matchCase]
    if {[string length $text]+$count*([string length $replacement]-[string length $needle]) > $limit} {
        error "Replace All result would exceed 1048576 characters."
    }
    return [dict create count $count text [replace_text $text $needle $replacement $matchCase]]
}

# A result list is a bounded, explicit snapshot rather than a live scan.
# Check the buffer size before obtaining its complete text.
proc ::ide::search::document_result_size {chars} {
    if {$chars ne {} && $chars > 1048576} {
        error "Find All supports up to 1048576 characters."
    }
}
proc ::ide::search::document_result_preview {text leftClipped rightClipped} {
    set text [string map [list "\t" {\t} "\r" {\r} "\n" {\n}] $text]
    if {$leftClipped} {set text "…$text"}
    if {$rightClipped} {append text …}
    return $text
}
proc ::ide::search::document_result_current {snapshot tab needle matchCase text} {
    expr {[dict get $snapshot tab] eq $tab &&
        [dict get $snapshot needle] eq $needle &&
        [dict get $snapshot matchCase] eq $matchCase &&
        [dict get $snapshot text] eq $text}
}

# Bound the combined live-buffer scope independently of per-document Find
# All. Return a decision before copying any editor text. Oversized or
# over-budget buffers can be skipped in notebook order.
proc ::ide::search::open_result_budget {seen size total rows} {
    if {$seen >= 64 || $rows >= 500} {return stop}
    if {$size eq {}} {set size 0}
    if {$size > 1048576} {return oversized}
    if {$total + $size > 4194304} {return budget}
    return scan
}
proc ::ide::search::open_result_current {snapshot tab path needle matchCase text} {
    expr {[dict get $snapshot path] eq $path &&
        [document_result_current $snapshot $tab $needle $matchCase $text]}
}


# Validate ordered, nonoverlapping ranges from a reviewed open-editor
# result snapshot. Calculate output bounds before changing any widget.
proc ::ide::search::reviewed_index_compare {a b} {
    foreach index [list $a $b] {
        if {![regexp {^[1-9][0-9]{0,6}\.(0|[1-9][0-9]{0,6})$} $index]} {
            error "Invalid result index"
        }
    }
    lassign [split $a .] al ac
    lassign [split $b .] bl bc
    if {$al != $bl} {return [expr {$al < $bl ? -1 : 1}]}
    return [expr {$ac == $bc ? 0 : ($ac < $bc ? -1 : 1)}]
}
proc ::ide::search::reviewed_replace_plan {records sizes replacement} {
    document_replacement $replacement
    if {[llength $records] > 500 || [dict size $sizes] > 64} {error "Replacement review limit exceeded"}
    set groups {}; set ends {}; set deltas {}; set selected {}; set changed 0
    foreach record $records {
        if {[llength $record] != 4} {error "Invalid replacement result"}
        lassign $record tab found finish matched
        if {![dict exists $sizes $tab]} {error "Missing editor size"}
        document_query $matched
        if {[reviewed_index_compare $found $finish] >= 0 ||
            [lindex [split $found .] 0] ne [lindex [split $finish .] 0]} {
            error "Invalid single-line replacement range"
        }
        if {[dict exists $ends $tab] && [reviewed_index_compare [dict get $ends $tab] $found] > 0} {
            error "Replacement ranges overlap or are out of order"
        }
        dict set ends $tab $finish
        dict set selected $tab 1
        if {$matched eq $replacement} {continue}
        dict lappend groups $tab [list $found $finish $matched]
        dict incr deltas $tab [expr {[string length $replacement]-[string length $matched]}]
        incr changed
    }
    set totalBefore 0; set totalAfter 0
    foreach tab [dict keys $selected] {
        set before [dict get $sizes $tab]
        if {![string is entier -strict $before] || $before < 0 || $before > 1048576} {
            error "Editor exceeds replacement size limit"
        }
        set delta 0
        if {[dict exists $deltas $tab]} {set delta [dict get $deltas $tab]}
        set after [expr {$before+$delta}]
        if {$after < 0 || $after > 1048576} {error "Replacement result exceeds editor size limit"}
        incr totalBefore $before
        incr totalAfter $after
        if {$totalBefore > 4194304 || $totalAfter > 4194304} {error "Combined replacement size limit exceeded"}
    }
    return [dict create groups $groups selected [llength $records] changed $changed \
        unchanged [expr {[llength $records]-$changed}]]
}

# Separate combined budgets for saved-file bytes (including a one-byte
# growth sentinel for each attempted read) and live editor characters.
# Each content attempt counts, even when decoding fails.
proc ::ide::search::project_match_budget {seen source size total rows} {
    if {$seen >= 200 || $rows >= 500} {return stop}
    if {$size eq {}} {set size 0}
    if {$size > 1048576} {return oversized}
    switch -- $source {
        saved {if {$total + $size + 1 > 8388608} {return budget}}
        live {if {$total + $size > 4194304} {return budget}}
        default {error "Unknown project match source"}
    }
    return scan
}

# Filter only already-reviewed display rows; terms are literal and do not
# affect the actual search or grant any new access to files.
proc ::ide::search::filter_result_rows {rows query} {
    if {[llength $rows] > 500 || [string length $query] > 256 ||
        [regexp {[\x00\r\n]} $query]} {
        error "Enter a single-line result filter (up to 256 characters)."
    }
    set query [string tolower $query]
    set visible {}
    foreach row $rows {
        if {[llength $row] != 5} {error "Invalid result row"}
        lassign $row id path source position excerpt
        foreach field [list $path $source $position $excerpt] {
            if {$query eq {} || [string first $query [string tolower $field]] >= 0} {
                lappend visible $id
                break
            }
        }
    }
    return $visible
}
proc ::ide::search::step_result {visible selected direction} {
    if {$direction ni {-1 1} || [llength $visible] > 500} {error "Invalid result navigation"}
    set count [llength $visible]
    if {!$count} {return {}}
    set i [lsearch -exact $visible $selected]
    if {$i < 0} {return [lindex $visible [expr {$direction == 1 ? 0 : $count-1}]]}
    return [lindex $visible [expr {($i+$direction+$count)%$count}]]
}
