# SPDX-License-Identifier: Apache-2.0
namespace eval ::ide::view {}

# Tk uses positive point sizes and negative pixel sizes. Keep the original
# units, allow unusual platform defaults, and reset to the exact baseline.
proc ::ide::view::editor_font_size {current baseline action} {
    if {$baseline == 0} {error "Editor font baseline must be nonzero"}
    if {$action eq "reset"} {return $baseline}
    set magnitude [expr {abs($baseline)}]
    set sign [expr {$baseline < 0 ? -1 : 1}]
    set low [expr {min($magnitude, $sign < 0 ? 10 : 8)}]
    set high [expr {max($magnitude, $sign < 0 ? 64 : 40)}]
    switch -- $action {
        larger {set delta 2}
        smaller {set delta -2}
        default {error "Unknown editor font action"}
    }
    return [expr {$sign * max($low, min($high, abs($current) + $delta))}]
}
