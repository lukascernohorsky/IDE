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

# Prefer exact paths and filenames, then prefixes before interior matches.
# Keep literal, case-insensitive matching and deterministic dictionary order
# within each rank. Never interpret a pattern or read file contents.
proc ::ide::quickopen::filter {index query {limit 200}} {
    if {[string length $query] > 1024 || [regexp {[\x00\r\n]} $query]} {
        error "Enter a single-line filename or path (up to 1024 characters)."
    }
    if {![string is integer -strict $limit] || $limit < 1 || $limit > 200} {
        error "Invalid result limit (1–200)."
    }
    set term [string tolower $query]
    for {set i 0} {$i < 6} {incr i} {set ranks($i) {}}
    set count 0
    foreach entry $index {
        lassign $entry display parts
        set path [string tolower $display]
        set name [string tolower [lindex $parts end]]
        if {$term eq {} || $term eq $path} {
            set rank 0
        } elseif {$term eq $name} {
            set rank 1
        } elseif {[string first $term $name] == 0} {
            set rank 2
        } elseif {[string first $term $name] >= 0} {
            set rank 3
        } elseif {[string first $term $path] == 0} {
            set rank 4
        } elseif {[string first $term $path] >= 0} {
            set rank 5
        } else {
            continue
        }
        lappend ranks($rank) $entry
        incr count
    }
    set sorted {}
    for {set i 0} {$i < 6 && [llength $sorted] < $limit} {incr i} {
        set sorted [concat $sorted [lsort -dictionary -index 0 $ranks($i)]]
    }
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
