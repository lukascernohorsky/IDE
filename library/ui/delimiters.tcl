# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::delimiters_ui {}
proc ::ide::delimiters_ui::prepare {} {
    set tab [::ide::ui::active]
    if {$tab eq {} || ![dict exists $::ide::ui::documents $tab] || ![winfo exists $tab.text]} {return {}}
    set w $tab.text
    set count [$w count -chars 1.0 end-1c]
    if {$count ne {} && $count > 262144} {
        .status configure -text "Delimiter navigation is limited to 262,144 characters."
        return {}
    }
    set caret [$w index insert]
    if {[$w compare $caret > end-1c]} {set caret [$w index end-1c]}
    set text [$w get 1.0 end-1c]
    set cursor [llength [split [$w get 1.0 $caret] {}]]
    set mode [::ide::syntax::delimiter_mode [dict get $::ide::ui::documents $tab path]]
    if {[catch {::ide::syntax::delimiter_find $text $cursor $mode} result]} {
        .status configure -text $result
        return {}
    }
    return [list $w [split $text {}] $result $mode]
}
# Tcl 8.6 and Tk may count a supplementary scalar differently. Never
# trust a character arithmetic result until the widget prefix matches.
proc ::ide::delimiters_ui::to_index {w chars offset} {
    set prefix [join [lrange $chars 0 [expr {$offset-1}]] {}]
    foreach count [list $offset [string length $prefix]] {
        set index [$w index "1.0 + $count chars"]
        if {[$w compare $index > end-1c]} {set index [$w index end-1c]}
        if {[$w get 1.0 $index] eq $prefix} {return $index}
    }
    error "Unable to map delimiter to a live text index."
}
proc ::ide::delimiters_ui::go {} {
    set data [prepare]
    if {$data eq {}} {return 0}
    lassign $data w chars result mode
    set pair [dict get $result adjacent]
    if {$pair eq {}} {
        .status configure -text "No matching delimiter at the caret ($mode mode)."
        return 0
    }
    if {[catch {to_index $w $chars [lindex $pair 2]} index]} {
        .status configure -text $index
        return 0
    }
    set before [::ide::navigation_ui::capture]
    $w mark set insert $index
    $w see insert
    focus $w
    ::ide::ui::update_status
    ::ide::navigation_ui::record $before
    return 1
}
proc ::ide::delimiters_ui::select {} {
    set data [prepare]
    if {$data eq {}} {return 0}
    lassign $data w chars result mode
    set pair [dict get $result adjacent]
    if {$pair eq {}} {set pair [dict get $result enclosing]}
    if {$pair eq {}} {
        .status configure -text "No enclosing delimiters ($mode mode)."
        return 0
    }
    lassign $pair a b
    if {[catch {
        set from [to_index $w $chars $a]
        set to [to_index $w $chars [expr {$b+1}]]
    } message]} {
        .status configure -text $message
        return 0
    }
    $w tag remove sel 1.0 end
    $w tag add sel $from $to
    ::ide::ui::update_status
    return 1
}
