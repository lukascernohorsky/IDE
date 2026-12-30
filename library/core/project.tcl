# SPDX-License-Identifier: Apache-2.0
# A project file is a bounded, versioned Tcl list of data, never a script.
namespace eval ::ide::project {
    variable current {}
}
proc ::ide::project::validate {value} {
    if {[llength $value] != 4} {error "Invalid project metadata"}
    set d {}
    foreach {k v} $value {
        if {$k ni {version name} || [dict exists $d $k]} {error "Invalid project key"}
        dict set d $k $v
    }
    if {[dict get $d version] ne "1"} {error "Unsupported project version"}
    set name [dict get $d name]
    if {[string trim $name] eq {} || [string length $name] > 128 ||
        [regexp {[\x00-\x1f\x7f]} $name]} {error "Invalid project name"}
    return [list version 1 name $name]
}
proc ::ide::project::load {path} {
    if {[file type $path] ne "file"} {error "Not a regular project file"}
    set ch [open $path rb]
    try {set bytes [read $ch 16385]} finally {close $ch}
    if {[string length $bytes] > 16384} {error "Project file too large"}
    set data [encoding convertfrom utf-8 $bytes]
    if {[encoding convertto utf-8 $data] ne $bytes} {error "Invalid UTF-8"}
    return [validate $data]
}
proc ::ide::project::create {path name} {
    set data [validate [list version 1 name $name]]
    # EXCL prevents overwriting any preexisting project.
    set ch [open $path {WRONLY CREAT EXCL} 0600]
    try {
        fconfigure $ch -translation binary
        puts -nonewline $ch [encoding convertto utf-8 $data]
    } finally {close $ch}
}
proc ::ide::project::select {path} {
    variable current
    set data [load $path]
    set path [file normalize $path]
    set current [dict merge $data [dict create file $path root [file dirname $path]]]
    return $current
}
# Both the folder selection and open editor paths are normalized absolute
# paths; compare whole components so a sibling named project-old is not
# mistaken for a descendant of project.
proc ::ide::project::relative_components {root path} {
    if {$root eq {} || $path eq {} ||
        [file pathtype $root] ne "absolute" || [file pathtype $path] ne "absolute"} {return {}}
    set rootParts [file split $root]
    set parts [file split $path]
    set depth [llength $rootParts]
    if {[llength $parts] <= $depth ||
        [lrange $parts 0 [expr {$depth-1}]] ne $rootParts} {return {}}
    return [lrange $parts $depth end]
}
proc ::ide::project::clear {} {
    variable current
    set current {}
}

# Project creation uses a single portable filename component. Existing paths
# are never guessed from display labels, and Windows device/ADS names are
# rejected on every platform so a new project remains portable.
proc ::ide::project::creation_name {name} {
    if {$name in {{} . ..} || [regexp {[\x00-\x1f\x7f<>:"/\\|?*]} $name] ||
        [string index $name end] in {. { }} ||
        [catch {encoding convertto utf-8 $name} bytes] || [string length $bytes]>255} {
        error "Enter a single portable name (1–255 UTF-8 bytes)"
    }
    # Windows resolves reserved names even with an extension or spaces
    # before the first dot; include the superscript COM/LPT digits.
    set stem [string trimright [lindex [split $name .] 0] { }]
    if {[regexp -nocase {^(CON|PRN|AUX|NUL|CONIN\$|CONOUT\$|COM[1-9¹²³]|LPT[1-9¹²³])$} $stem]} {
        error "Reserved Windows device name"
    }
    if {[creation_metadata $name]} {error "Version-control metadata is not a creation target"}
    return $name
}
proc ::ide::project::creation_metadata {name} {
    return [expr {[string tolower $name] in {.git bitkeeper sccs}}]
}
proc ::ide::project::creation_prepare {root parent} {
    if {$root eq {} || [file pathtype $root] ne "absolute" ||
        [file pathtype $parent] ne "absolute" || [file normalize $root] ne $root} {
        error "Select a project folder first"
    }
    if {$parent eq $root} {
        set parts {}
    } else {
        set parts [relative_components $root $parent]
        if {$parts eq {}} {error "Destination is outside the project folder"}
    }
    set checked {}
    foreach part $parts {
        # Tcl file split protects a literal leading tilde with ./.
        if {[string first "./~" $part]==0} {set part [string range $part 2 end]}
        if {$part in {{} . ..} || [regexp {[\x00-\x1f\x7f/\\:]} $part] || [creation_metadata $part]} {
            error "Invalid project directory component"
        }
        lappend checked $part
    }
    set token [::ide::fs_create prepare $root $checked]
    return [dict create root $root parent $parent parts $checked identity $token]
}
# Tcl 8 expands a leading tilde; Tcl 9 (TIP 602) treats it as relative.
# Add ./ only when path semantics need protection. In Tcl 9 file join
# retains that prefix, as it does for ordinary leaves in Tcl 8.
# Do not normalize the child: it might be a symlink.
proc ::ide::project::literal_child {parent name} {
    if {[string index $name 0] eq "~" && [file pathtype $name] ne "relative"} {set name ./$name}
    return [file join $parent $name]
}
proc ::ide::project::creation_path {snapshot name} {
    set name [creation_name $name]
    return [literal_child [dict get $snapshot parent] $name]
}
proc ::ide::project::creation_apply {snapshot name kind} {
    set target [creation_path $snapshot $name]
    if {$kind ni {file directory}} {error "Invalid creation kind"}
    ::ide::fs_create create [dict get $snapshot root] [dict get $snapshot parts] \
        [dict get $snapshot identity] $name $kind
    return $target
}

# Literal, case-insensitive file-name filtering, not glob/regex matching.
proc ::ide::project::tree_filter_valid {term} {
    return [expr {[string length $term]<=256 && [string first "\n" $term]<0 &&
        [string first "\r" $term]<0 && [string first "\u0000" $term]<0}]
}
proc ::ide::project::tree_filter_visible {term name kind} {
    if {$kind eq "directory"} {return 1}
    return [expr {$kind eq "file" && ($term eq {} || [string first [string tolower $term] [string tolower $name]]>=0)}]
}

# Explicit inspection of direct repository markers, not working-tree status.
# Marker files and symlinks are not opened; no VCS tools are invoked.
proc ::ide::project::repository_marker {root name} {
    if {$name ni {.git BitKeeper}} {error "Unknown repository marker"}
    if {[catch {file lstat [file join $root $name] st} message options]} {
        if {[lrange [dict get $options -errorcode] 0 1] eq {POSIX ENOENT}} {return absent}
        return unavailable
    }
    if {$st(type) in {directory file link}} {return $st(type)}
    return other
}
proc ::ide::project::repository_info {root} {
    if {$root eq {} || [file pathtype $root] ne "absolute" ||
        [file normalize $root] ne $root ||
        [catch {file lstat $root st}] || $st(type) ne "directory"} {
        error "Select a project folder first"
    }
    set git [repository_marker $root .git]
    set head [dict create kind uninspected value {}]
    if {$git eq "directory"} {
        if {[catch {::ide::git_head_data $root} bytes]} {
            dict set head kind unavailable
        } else {
            set head [parse_git_head $bytes]
        }
    }
    return [dict create root $root git $git head $head \
        bitkeeper [repository_marker $root BitKeeper]]
}
# Conservative ASCII-only display grammar. Ref text is never used as a path.
proc ::ide::project::parse_git_head {bytes} {
    if {[string length $bytes]>4096} {return [dict create kind unsupported value {}]}
    if {[string index $bytes end] eq "\n"} {set bytes [string range $bytes 0 end-1]}
    if {[regexp {^[0-9A-Fa-f]{40}$|^[0-9A-Fa-f]{64}$} $bytes]} {
        return [dict create kind detached value [string tolower $bytes]]
    }
    if {[regexp {^ref: refs/heads/([!-~]+)$} $bytes -> branch]} {
        if {[string first .. $branch]<0 && [string first @\{ $branch]<0 &&
            [string index $branch end] ne "." && ![regexp {[:?*\[\]~^\\]} $branch]} {
            foreach part [split $branch /] {
                if {$part eq {} || [string index $part 0] eq "." || [string match *.lock $part]} {
                    return [dict create kind unsupported value {}]
                }
            }
            return [dict create kind branch value $branch]
        }
    }
    return [dict create kind unsupported value {}]
}
proc ::ide::project::git_head_text {head} {
    set value [dict get $head value]
    switch -- [dict get $head kind] {
        branch {return [format {Git HEAD: Branch reference %s} $value]}
        detached {return [format {Git HEAD: Detached object %s} $value]}
        unsupported {return {Git HEAD: Unsupported metadata format (not displayed)}}
        unavailable {return {Git HEAD: Unavailable or unsupported entry}}
        default {return {Git HEAD: Not inspected}}
    }
}
proc ::ide::project::repository_info_text {info} {
    set gitLabels {absent {No marker} directory {Metadata directory present} file {Metadata file present (not opened)} link {Symbolic link (not followed)} other {Unexpected entry (not opened)} unavailable Unavailable}
    set bkLabels {absent {No marker} directory {Metadata directory present} file {Unexpected file (not opened)} link {Symbolic link (not followed)} other {Unexpected entry (not opened)} unavailable Unavailable}
    return [join [list [format {Folder: %s} [dict get $info root]] \
        [format {BitKeeper: %s} [dict get $bkLabels [dict get $info bitkeeper]]] \
        [format {Git: %s} [dict get $gitLabels [dict get $info git]]] \
        [git_head_text [dict get $info head]] \
        {Reference existence, BitKeeper branch, repository validity and working-tree status: not inspected.}] "\n"]
}
