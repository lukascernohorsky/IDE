# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::appearance {
    variable current "System"
    variable nativeTheme {}
    variable desktop generic
    variable palettes {
        System {#ffffff #f0f0f0 #e0e0e0 #202020 #3574c5}
        {Modern Light} {#ffffff #edf0f4 #dce1e8 #273241 #3975cb}
        {Modern Dark} {#20252d #292f39 #343c48 #d8dee9 #6795df}
        Nord {#2e3440 #3b4252 #434c5e #eceff4 #88c0d0}
        {Komodo Modern} {#242424 #303030 #414141 #eeeeee #e5a84b}
        Graphite {#191919 #252525 #333333 #dddddd #aaaaaa}
        {High Contrast} {#000000 #141414 #303030 #ffffff #ffff00}
    }
}
# Optional desktop queries never become runtime dependencies.
proc ::ide::appearance::query {args} {
    if {[auto_execok [lindex $args 0]] eq {} || [catch {exec {*}$args} value]} {return {}}
    return [string trim $value "'\" \n\r"]
}
proc ::ide::appearance::system_profile {} {
    variable desktop
    variable nativeTheme
    variable palettes
    set ws [tk windowingsystem]
    set themes [ttk::style theme names]
    set nativeTheme clam
    set desktop generic
    set hint {}
    foreach key {XDG_CURRENT_DESKTOP DESKTOP_SESSION} {
        if {[info exists ::env($key)]} {append hint " " [string tolower $::env($key)]}
    }
    set dark 0
    set fontName {}
    set accent #3574c5
    switch -- $ws {
        win32 {
            set desktop windows
            foreach theme {vista xpnative winnative} {
                if {$theme in $themes} {set nativeTheme $theme; break}
            }
        }
        aqua {set desktop macos; if {"aqua" in $themes} {set nativeTheme aqua}}
        default {
            if {[regexp {xfce} $hint]} {
                set desktop xfce
                set theme [query xfconf-query -c xsettings -p /Net/ThemeName]
                set fontName [query xfconf-query -c xsettings -p /Gtk/FontName]
                set dark [string match -nocase *dark* $theme]
                set accent #3584e4
            } elseif {[regexp {kde|plasma|lxqt} $hint]} {
                set desktop qt
                set scheme [query kreadconfig6 --file kdeglobals --group General --key ColorScheme]
                if {$scheme eq {}} {set scheme [query kreadconfig5 --file kdeglobals --group General --key ColorScheme]}
                set dark [string match -nocase *dark* $scheme]
                set accent #3daee9
            } elseif {[regexp {gnome|cinnamon|mate} $hint]} {
                set desktop gtk
                set scheme [query gsettings get org.gnome.desktop.interface color-scheme]
                set theme [query gsettings get org.gnome.desktop.interface gtk-theme]
                set fontName [query gsettings get org.gnome.desktop.interface font-name]
                set dark [expr {[string match -nocase *dark* $scheme] || [string match -nocase *dark* $theme]}]
                set accent #3584e4
            }
        }
    }
    if {$dark} {
        dict set palettes System [list #242424 #303030 #414141 #eeeeee $accent]
    } else {
        dict set palettes System [list #ffffff #f0f0f0 #e0e0e0 #202020 $accent]
    }
    if {$fontName ne {} && [regexp {^(.+) ([0-9]+)$} $fontName -> family size] && $size >= 6 && $size <= 48} {
        foreach named {TkDefaultFont TkTextFont TkMenuFont TkHeadingFont TkCaptionFont TkSmallCaptionFont TkIconFont TkTooltipFont} {
            if {$named in [font names]} {font configure $named -family $family -size $size}
        }
    }
}
proc ::ide::appearance::paint {w} {
    variable palettes
    variable current
    lassign [dict get $palettes $current] bg panel bar fg accent
    switch -- [winfo class $w] {
        Text {$w configure -background $bg -foreground $fg -insertbackground $fg -selectbackground $accent -selectforeground #000000}
        Canvas {
            if {[string match .editor.d*.gutter $w]} {
                $w configure -background $panel
                $w itemconfigure line-number -fill $fg
                $w itemconfigure bookmark -fill $accent
            }
        }
        Menu {if {$current eq "System" && [tk windowingsystem] ne "x11"} {return}; $w configure -background $panel -foreground $fg -activebackground $accent -activeforeground #000000}
        Toplevel - Tk {$w configure -background $panel}
    }
    foreach child [winfo children $w] {paint $child}
}
proc ::ide::appearance::apply {name} {
    variable palettes
    variable current
    if {![dict exists $palettes $name]} {error "Unknown appearance"}
    set current $name
    if {$name eq "System"} {system_profile}
    lassign [dict get $palettes $name] bg panel bar fg accent
    variable nativeTheme
    set native [expr {$name eq "System" && $nativeTheme ne "clam"}]
    ttk::style theme use [expr {$native ? $nativeTheme : "clam"}]
    if {!$native} {
    ttk::style configure . -background $panel -foreground $fg -fieldbackground $bg -bordercolor $bar -troughcolor $panel
    ttk::style configure TButton -background $bar -padding {8 5}
    ttk::style map TButton -background [list active $accent] -foreground [list active #000000]
    ttk::style configure Treeview -background $panel -fieldbackground $panel -foreground $fg
    ttk::style map Treeview -background [list selected $accent] -foreground [list selected #000000]
    ttk::style configure TNotebook.Tab -background $bar -padding {8 4}
    ttk::style map TNotebook.Tab -background [list selected $bg]
    ttk::style configure TEntry -fieldbackground $bg -foreground $fg -insertcolor $fg
    ttk::style map TCombobox -fieldbackground [list readonly $bg disabled $panel] -foreground [list readonly $fg disabled $fg]
    }
    paint .
    icons
    if {[llength [info commands ::ide::ui::closeImage]]} {
        ::ide::ui::closeImage blank
        for {set i 3} {$i<9} {incr i} {
            ::ide::ui::closeImage put $fg -to $i $i
            ::ide::ui::closeImage put $fg -to $i [expr {11-$i}]
        }
    }
}

proc ::ide::appearance::icons {} {
    variable current
    variable palettes
    lassign [dict get $palettes $current] bg panel bar fg accent
    foreach {id pixels} {
        new {{4 2 11 3} {4 3 5 13} {4 12 12 13} {11 2 12 13} {6 7 10 8} {8 5 9 10}}
        open {{2 5 14 6} {2 6 3 13} {2 12 14 13} {13 5 14 13} {3 3 8 5}}
        save {{3 2 13 3} {3 3 4 14} {12 3 13 14} {3 13 13 14} {5 3 10 6} {5 9 11 13}}
        build {{3 3 10 5} {7 5 9 14} {2 4 4 7}}
        clean {{4 5 12 6} {5 6 6 13} {10 6 11 13} {5 12 11 13} {7 3 9 5}}
        run {{4 3 6 13} {6 4 8 12} {8 5 10 11} {10 6 12 10} {12 7 14 9}}
        stop {{4 4 12 12}}
        settings {{3 3 13 5} {3 7 13 9} {3 11 13 13} {5 2 7 6} {9 6 11 10} {5 10 7 14}}
    } {
        set img ::ide::appearance::icon_$id
        if {$img ni [image names]} {image create photo $img -width 16 -height 16}
        $img blank
        foreach rect $pixels {$img put $fg -to {*}$rect}
        if {[winfo exists .toolbar.$id]} {.toolbar.$id configure -image $img -compound left}
    }
}
