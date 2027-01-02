# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::appearance {
    variable current "System"
    variable nativeTheme {}
    variable desktop generic
    variable activeProfile {}
    variable lastDesktop {}
    variable settingsValues {}
    variable monitorTimer {}
    variable generation 0
    variable iconSizes {}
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
# Common pure-Tcl module; bundled with IDE independently of Agent.
source -encoding utf-8 [file join [file dirname [info script]] .. nativeui appearance.tcl]
proc ::ide::appearance::query {args} {::nativeui::appearance::query {*}$args}
proc ::ide::appearance::probe_plan {} {
    ::nativeui::appearance::probe_plan [tk windowingsystem] [ttk::style theme names] [array get ::env] ::nativeui::cursor::executable
}
proc ::ide::appearance::profile {plan values} {::nativeui::appearance::profile $plan $values}
proc ::ide::appearance::remember_values {plan newValues} {
    variable lastDesktop
    variable settingsValues
    lassign [::nativeui::appearance::remember_values $lastDesktop $settingsValues $plan $newValues] lastDesktop settingsValues next
    return $next
}
proc ::ide::appearance::system_profile {{profileValue {}}} {
    variable desktop
    variable nativeTheme
    variable palettes
    variable activeProfile
    if {$profileValue eq {}} {
        set plan [probe_plan]
        set values {}
        dict for {key command} [dict get $plan probes] {dict set values $key [query {*}$command]}
        set profileValue [remember_values $plan $values]
    }
    set desktop [dict get $profileValue desktop]
    set nativeTheme [dict get $profileValue nativeTheme]
    dict set palettes System [dict get $profileValue palette]
    set fontSpec [dict get $profileValue fontSpec]
    set previous [expr {$activeProfile eq {} ? {} : [dict get $activeProfile fontSpec]}]
    ::nativeui::appearance::apply_named_fonts $fontSpec $previous
    set activeProfile $profileValue
}
proc ::ide::appearance::monitor_enabled {} {
    variable current
    expr {$current eq "System" && [winfo exists .]}
}
proc ::ide::appearance::stop_monitor {} {::nativeui::appearance::stop_monitor ::ide::appearance}
proc ::ide::appearance::schedule_monitor {{delay 8000}} {::nativeui::appearance::schedule_monitor ::ide::appearance $delay}
proc ::ide::appearance::monitor_begin {epoch} {::nativeui::appearance::monitor_begin ::ide::appearance $epoch}
proc ::ide::appearance::monitor_step {epoch plan remaining values} {
    ::nativeui::appearance::monitor_step ::ide::appearance $epoch $plan $remaining $values
}
proc ::ide::appearance::monitor_changed {next} {apply System $next}
proc ::ide::appearance::window_destroyed {window} {
    if {$window eq "."} {stop_monitor}
}
# IDE-owned fallback colors use six-digit sRGB. Compute contrast on
# linearized channels, not a weighted average of encoded RGB values.
# These routines do not query or change the desktop or require Tk.
proc ::ide::appearance::luminance {color} {
    if {![regexp {^#([0-9a-fA-F]{2})([0-9a-fA-F]{2})([0-9a-fA-F]{2})$} $color -> r g b]} {
        error "Expected an IDE sRGB palette color"
    }
    set light 0.0
    foreach channel [list $r $g $b] weight {0.2126 0.7152 0.0722} {
        scan $channel %x value
        set value [expr {$value/255.0}]
        set linear [expr {$value <= 0.04045 ? $value/12.92 : pow(($value+0.055)/1.055,2.4)}]
        set light [expr {$light + $weight*$linear}]
    }
    return $light
}
proc ::ide::appearance::contrast {first second} {
    set a [luminance $first]
    set b [luminance $second]
    return [expr {(max($a,$b)+0.05)/(min($a,$b)+0.05)}]
}
# Choose the more legible of black and white for the owned accent. A
# different neutral inactive selection retains its focus cue and readable
# foreground. Native ttk and system-owned menus retain their OS styles.
proc ::ide::appearance::selection_colors {accent} {
    if {[contrast $accent #ffffff] > [contrast $accent #000000]} {
        return [list #ffffff #505050]
    }
    return [list #000000 #bdbdbd]
}
proc ::ide::appearance::syntax_colors {background} {
    if {[luminance $background] < 0.18} {
        return {keyword #a8c7ff comment #9edc9a string #ffb49a number #e9b5ff}
    }
    return {keyword #3056a2 comment #3f6b39 string #a34327 number #8b43a2}
}
proc ::ide::appearance::paint {w} {
    variable palettes
    variable current
    lassign [dict get $palettes $current] bg panel bar fg accent
    switch -- [winfo class $w] {
        Text {
            lassign [selection_colors $accent] selected inactive
            $w configure -background $bg -foreground $fg -insertbackground $fg \
                -selectbackground $accent -selectforeground $selected -inactiveselectbackground $inactive
            # Recolor existing code spans without reparsing, changing tag
            # priority, or adding syntax tags to plain notepad documents.
            if {[string match .editor.d*.text $w]} {
                set tags [$w tag names]
                foreach {kind color} [syntax_colors $bg] {
                    if {"ide-$kind" in $tags} {$w tag configure ide-$kind -foreground $color}
                }
            }
            if {$w in {.savedcompare.saved.text .savedcompare.live.text} && "changed" in [$w tag names]} {
                $w tag configure changed -background $accent -foreground $selected
            }
        }
        Canvas {
            if {[string match .editor.d*.gutter $w]} {
                $w configure -background $panel
                $w itemconfigure line-number -fill $fg
                $w itemconfigure bookmark -fill $accent
            }
        }
        Menu {if {$current eq "System" && [tk windowingsystem] ne "x11"} {return}; $w configure -background $panel -foreground $fg -activebackground $accent -activeforeground [lindex [selection_colors $accent] 0]}
        Toplevel - Tk {$w configure -background $panel}
    }
    foreach child [winfo children $w] {paint $child}
}
proc ::ide::appearance::apply {name {profileValue {}}} {
    variable palettes
    variable current
    if {![dict exists $palettes $name]} {error "Unknown appearance"}
    stop_monitor
    set current $name
    if {$name eq "System"} {system_profile $profileValue}
    lassign [dict get $palettes $name] bg panel bar fg accent
    variable nativeTheme
    set native [expr {$name eq "System" && $nativeTheme ne "clam"}]
    ttk::style theme use [expr {$native ? $nativeTheme : "clam"}]
    if {!$native} {
    set selected [lindex [selection_colors $accent] 0]
    ttk::style configure . -background $panel -foreground $fg -fieldbackground $bg -bordercolor $bar -troughcolor $panel
    ttk::style configure TButton -background $bar -padding {8 5}
    ttk::style map TButton -background [list active $accent] -foreground [list active $selected]
    ttk::style configure Treeview -background $panel -fieldbackground $panel -foreground $fg
    ttk::style map Treeview -background [list selected $accent] -foreground [list selected $selected]
    ttk::style configure TNotebook.Tab -background $bar -padding {8 4}
    ttk::style map TNotebook.Tab -background [list selected $bg]
    ttk::style configure TEntry -fieldbackground $bg -foreground $fg -insertcolor $fg
    ttk::style map TCombobox -fieldbackground [list readonly $bg disabled $panel] -foreground [list readonly $fg disabled $fg]
    }
    paint .
    icons
    if {$name eq "System"} {schedule_monitor}
}

proc ::ide::appearance::icon_sizes {} {
    if {[catch {tk scaling -displayof .} scaling]} {set scaling {}}
    return [list [::nativeui::appearance::icon_extent 16 $scaling] [::nativeui::appearance::icon_extent 12 $scaling]]
}
proc ::ide::appearance::refresh_icons {window} {
    variable iconSizes
    if {$window eq "." && $iconSizes ne {} && [icon_sizes] ne $iconSizes} {icons}
}
proc ::ide::appearance::icons {} {
    variable current
    variable palettes
    variable iconSizes
    set iconSizes [icon_sizes]
    lassign $iconSizes extent closeExtent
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
        if {$img ni [image names]} {image create photo $img -width $extent -height $extent}
        $img configure -width $extent -height $extent
        $img blank
        foreach rect $pixels {$img put $fg -to {*}[::nativeui::appearance::icon_rectangle 16 $extent $rect]}
        if {[winfo exists .toolbar.$id]} {.toolbar.$id configure -image $img -compound left}
    }
    if {[llength [info commands ::ide::ui::closeImage]]} {
        set img ::ide::ui::closeImage
        $img configure -width $closeExtent -height $closeExtent
        $img blank
        for {set i 3} {$i<9} {incr i} {
            foreach j [list $i [expr {11-$i}]] {
                set rect [list $i $j [expr {$i+1}] [expr {$j+1}]]
                $img put $fg -to {*}[::nativeui::appearance::icon_rectangle 12 $closeExtent $rect]
            }
        }
    }
}
