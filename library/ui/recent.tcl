# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::recent_ui {
    variable closed {}
}
proc ::ide::recent_ui::sync {} {
    variable closed
    set menu .menubar.file.recent
    if {![winfo exists $menu]} {return}
    set state [expr {[llength $closed] ? "normal" : "disabled"}]
    .menubar.file entryconfigure "Reopen Last Closed File" -state $state
    .menubar.file entryconfigure "Recently Closed Files" -state $state
    if {[$menu index end] ne "none"} {$menu delete 0 end}
    set ordinal 0
    foreach entry $closed {
        set path [dict get $entry path]
        # Use a numbered, bounded, single-line display label; never use the
        # display label as a path or Tcl command.
        set label [string map [list "\n" {\n} "\r" {\r} "\t" {\t}] $path]
        if {[string length $label] > 100} {
            set label "…[string range $label end-96 end]"
        }
        $menu add command -label "[incr ordinal]. $label" \
            -command [list ::ide::recent_ui::reopen $path]
    }
    if {[llength $closed]} {$menu add separator}
    $menu add command -label "Clear History" -state $state -command ::ide::recent_ui::clear
}
proc ::ide::recent_ui::remember {path cursor} {
    variable closed
    if {$path eq {}} {return}
    set closed [::ide::view::closed_remember $closed $path $cursor]
    sync
}
proc ::ide::recent_ui::forget {path} {
    variable closed
    set remaining [::ide::view::closed_forget $closed $path]
    if {$remaining ne $closed} {
        set closed $remaining
        sync
    }
}
proc ::ide::recent_ui::clear {} {
    variable closed {}
    sync
}
proc ::ide::recent_ui::reopen {{path {}}} {
    variable closed
    if {$path eq {}} {
        set entry [lindex $closed 0]
    } else {
        set entry [::ide::view::closed_find $closed $path]
    }
    if {$entry eq {}} {return {}}
    set path [dict get $entry path]
    set existing [::ide::ui::find_path $path]
    if {$existing eq {} && ([catch {file type $path} kind] || $kind ne "file")} {
        .status configure -text "Recently closed file is no longer available."
        return {}
    }
    # Reuse the ordinary opener for decoding, error handling and deduplication.
    # It forgets the closed-file record only after successful activation.
    set tab [::ide::ui::open_file $path]
    if {$tab eq {}} {return {}}
    if {$existing eq {}} {
        set w $tab.text
        set cursor [$w index [dict get $entry cursor]]
        if {[$w compare $cursor > end-1c]} {set cursor end-1c}
        $w mark set insert $cursor
        $w see insert
        ::ide::ui::update_status
    }
    return $tab
}
