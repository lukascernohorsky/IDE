# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::quickopen {}

# Index names only. Do not follow symlinks or read contents; keep the same
# workspace boundaries as literal project search. Limit traversal and keep
# a deterministic snapshot for repeated interactive filtering.
proc ::ide::quickopen::scan {root {entryLimit 5000} {depthLimit 24}} {
    if {[file pathtype $root] ne "absolute" ||
        [catch {file type $root} kind] || $kind ne "directory"} {
        error "Choose an available project folder first."
    }
    set work [list [list $root 0 {}]]
    set index {}
    set examined 0
    set skipped 0
    set truncated 0
    for {set i 0} {$i < [llength $work]} {incr i} {
        lassign [lindex $work $i] dir depth parts
        if {[catch {
            if {[file type $dir] ne "directory"} {error "Not a directory"}
            set names [glob -nocomplain -tails -directory $dir -- * .*]
        }]} {incr skipped; continue}
        foreach name [lsort -dictionary -unique $names] {
            if {$name in {. .. .git BitKeeper SCCS}} {continue}
            if {$examined >= $entryLimit} {
                set truncated 1
                return [dict create paths $index examined $examined skipped $skipped truncated $truncated]
            }
            incr examined
            set path [file join $dir ./$name]
            if {[catch {file type $path} kind]} {incr skipped; continue}
            set childParts [concat $parts [list $name]]
            if {$kind eq "directory"} {
                if {$depth < $depthLimit} {
                    lappend work [list $path [expr {$depth + 1}] $childParts]
                } else {set truncated 1}
            } elseif {$kind eq "file"} {
                # Use forward slashes only for display and filtering.
                # Preserve the original components for activation.
                lappend index [list [join $childParts /] $childParts]
            } else {incr skipped}
        }
    }
    return [dict create paths $index examined $examined skipped $skipped truncated $truncated]
}

# Rank literal basename matches before path-only matches. Never evaluate
# glob metacharacters, regular expressions or Tcl in the search term.
proc ::ide::quickopen::filter {index query {limit 200}} {
    if {[string length $query] > 1024 || [regexp {[\x00\r\n]} $query]} {
        error "Enter a single-line filename or path (up to 1024 characters)."
    }
    set term [string tolower $query]
    set names {}
    set paths {}
    foreach entry $index {
        lassign $entry display parts
        if {$term eq {} || [string first $term [string tolower [lindex $parts end]]] >= 0} {
            lappend names $entry
        } elseif {[string first $term [string tolower $display]] >= 0} {
            lappend paths $entry
        }
    }
    set count [expr {[llength $names] + [llength $paths]}]
    set sorted [concat [lsort -dictionary -index 0 $names] [lsort -dictionary -index 0 $paths]]
    return [dict create count $count matches [lrange $sorted 0 [expr {$limit-1}]]]
}

# Validate each component again, including intermediate directories, at the
# moment the user opens a result. A file can disappear or be replaced since
# indexing. This is a desktop guard, not race-free filesystem confinement.
proc ::ide::quickopen::resolve {root parts} {
    if {$parts eq {} || [file pathtype $root] ne "absolute" ||
        [catch {file type $root} kind] || $kind ne "directory"} {
        error "The indexed file is no longer available."
    }
    set path $root
    set remaining [llength $parts]
    foreach part $parts {
        if {$part in {{} . .. .git BitKeeper SCCS} ||
            [llength [file split ./$part]] != 2 ||
            [lindex [file split ./$part] 1] ni [list $part ./$part]} {
            error "The indexed path is invalid."
        }
        set path [file join $path ./$part]
        set expected [expr {[incr remaining -1] ? "directory" : "file"}]
        if {[catch {file type $path} kind] || $kind ne $expected} {
            error "The indexed file is no longer available."
        }
    }
    return [file normalize $path]
}
