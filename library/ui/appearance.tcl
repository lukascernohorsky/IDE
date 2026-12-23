# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::appearance {
    variable current "Modern Dark"
    variable palettes {
        {Modern Light} {#ffffff #edf0f4 #dce1e8 #273241 #3975cb}
        {Modern Dark} {#20252d #292f39 #343c48 #d8dee9 #6795df}
        Nord {#2e3440 #3b4252 #434c5e #eceff4 #88c0d0}
        {Komodo Modern} {#242424 #303030 #414141 #eeeeee #e5a84b}
        Graphite {#191919 #252525 #333333 #dddddd #aaaaaa}
        {High Contrast} {#000000 #141414 #303030 #ffffff #ffff00}
    }
}
proc ::ide::appearance::paint {w} {
    variable palettes
    variable current
    lassign [dict get $palettes $current] bg panel bar fg accent
    switch -- [winfo class $w] {
        Text {$w configure -background $bg -foreground $fg -insertbackground $fg -selectbackground $accent -selectforeground #000000}
        Menu {$w configure -background $panel -foreground $fg -activebackground $accent -activeforeground #000000}
        Toplevel - Tk {$w configure -background $panel}
    }
    foreach child [winfo children $w] {paint $child}
}
proc ::ide::appearance::apply {name} {
    variable palettes
    variable current
    if {![dict exists $palettes $name]} {error "Unknown appearance"}
    set current $name
    lassign [dict get $palettes $name] bg panel bar fg accent
    ttk::style theme use clam
    ttk::style configure . -background $panel -foreground $fg -fieldbackground $bg -bordercolor $bar -troughcolor $panel
    ttk::style configure TButton -background $bar -padding {8 5}
    ttk::style map TButton -background [list active $accent] -foreground [list active #000000]
    ttk::style configure Treeview -background $panel -fieldbackground $panel -foreground $fg
    ttk::style map Treeview -background [list selected $accent] -foreground [list selected #000000]
    ttk::style configure TNotebook.Tab -background $bar -padding {8 4}
    ttk::style map TNotebook.Tab -background [list selected $bg]
    ttk::style configure TEntry -fieldbackground $bg -foreground $fg -insertcolor $fg
    paint .
    if {[llength [info commands ::ide::ui::closeImage]]} {
        ::ide::ui::closeImage blank
        for {set i 3} {$i<9} {incr i} {
            ::ide::ui::closeImage put $fg -to $i $i
            ::ide::ui::closeImage put $fg -to $i [expr {11-$i}]
        }
    }
}
