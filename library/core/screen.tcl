# SPDX-License-Identifier: Apache-2.0
# Fixed grid. Each row has a parallel string of palette indices.
namespace eval ::ide::screen {}
proc ::ide::screen::init {{width 80} {height 24}} {
    variable x 0; variable y 0; variable saved {0 0}
    variable state text; variable params {}; variable color d
    variable lines {}; variable colors {}; variable visible 1
    resize $width $height
}
proc ::ide::screen::resize {width height} {
    variable lines; variable colors; variable w; variable h; variable x; variable y
    set w [expr {max(1,min(500,$width))}]
    set h [expr {max(1,min(200,$height))}]
    foreach {var fill} {lines { } colors d} {
        set next {}
        for {set i 0} {$i<$h} {incr i} {
            lappend next [string range "[lindex [set $var] $i][string repeat $fill $w]" 0 [expr {$w-1}]]
        }
        set $var $next
    }
    set x [expr {min($x,$w-1)}]; set y [expr {min($y,$h-1)}]
}
proc ::ide::screen::down {} {
    variable y; variable h; variable w; variable lines; variable colors
    if {[incr y] >= $h} {
        incr y -1
        set lines [lrange $lines 1 end]; lappend lines [string repeat " " $w]
        set colors [lrange $colors 1 end]; lappend colors [string repeat d $w]
    }
}
proc ::ide::screen::erase {row a b} {
    variable lines; variable colors
    if {$a>$b} return
    foreach {var fill} {lines { } colors d} {
        lset $var $row [string replace [lindex [set $var] $row] $a $b [string repeat $fill [expr {$b-$a+1}]]]
    }
}
# Edit cells without moving the cursor, retaining their palette indices.
proc ::ide::screen::edit_columns {op count} {
    variable x; variable y; variable w; variable lines; variable colors
    set x [expr {min($x,$w-1)}]
    set count [expr {min($count,$w-$x)}]
    if {$op eq "X"} {
        erase $y $x [expr {$x+$count-1}]
        return
    }
    foreach {var fill} {lines { } colors d} {
        set row [lindex [set $var] $y]
        set prefix [string range $row 0 [expr {$x-1}]]
        set blanks [string repeat $fill $count]
        if {$op eq "@"} {
            set suffix [string range $row $x [expr {$w-$count-1}]]
            lset $var $y "$prefix$blanks$suffix"
        } else {
            set suffix [string range $row [expr {$x+$count}] end]
            lset $var $y "$prefix$suffix$blanks"
        }
    }
}
proc ::ide::screen::csi {final} {
    variable params; variable x; variable y; variable w; variable h
    variable color; variable saved; variable visible
    if {$params eq "?25"} {
        if {$final in {h l}} {set visible [expr {$final eq "h"}]}
        return
    }
    if {![regexp {^[0-9;]*$} $params]} return
    set values {}
    foreach s [split "$params;" ";"] {
        if {[string length $s]>5} return
        set value 0
        scan $s %d value
        lappend values $value
    }
    set values [lrange $values 0 end-1]
    set a [lindex $values 0]; set n [expr {max(1,$a)}]
    switch -- $final {
        A {incr y -$n}
        B {incr y $n}
        C {incr x $n}
        D {incr x -$n}
        E {incr y $n; set x 0}
        F {incr y -$n; set x 0}
        G {set x [expr {$n-1}]}
        d {set y [expr {$n-1}]}
        @ - P - X {edit_columns $final $n}
        H - f {
            set y [expr {$n-1}]
            set x [expr {[llength $values]>1 ? [lindex $values 1]-1 : 0}]
        }
        s {set saved [list $x $y]}
        u {lassign $saved x y}
        K - J {
            if {$a ni {0 1 2 3}} return
            erase $y [expr {$a==0?$x:0}] [expr {$a==1?$x:$w-1}]
            if {$final eq "J"} {
                for {set i 0} {$i<$h} {incr i} {
                    if {($i<$y && $a!=0) || ($i>$y && $a!=1)} {erase $i 0 [expr {$w-1}]}
                }
            }
        }
        m {
            foreach v $values {
                if {$v in {0 39}} {set color d}
                if {$v>=30 && $v<=37} {set color [expr {$v-30}]}
                if {$v>=90 && $v<=97} {set color [expr {$v-90}]}
            }
        }
    }
    set x [expr {min($w-1,max(0,$x))}]
    set y [expr {min($h-1,max(0,$y))}]
}
proc ::ide::screen::feed {data} {
    variable state; variable params; variable color; variable lines; variable colors
    variable x; variable y; variable w; variable saved
    foreach c [split $data {}] {
        scan $c %c code
        switch -- $state {
            ignore {
                if {$code==7} {set state text}
                if {$code==27} {set state ignoreEsc}
                continue
            }
            ignoreEsc {
                set state [expr {$code==92?"text":"ignore"}]
                continue
            }
            esc {
                set state text
                switch -- $code {
                    91 {set state csi; set params {}}
                    93 - 80 - 94 - 95 {set state ignore}
                    55 {set saved [list $x $y]}
                    56 {set params {}; csi u}
                    40 - 41 {set state charset}
                }
                continue
            }
            charset {set state text; continue}
            csi {
                if {$code>=64 && $code<=126} {
                    set state text
                    csi $c
                } elseif {[string length $params]<64} {append params $c} else {set state text}
                continue
            }
        }
        switch -- $code {
            27 {set state esc}
            13 {set x 0}
            10 - 11 - 12 {down}
            8 {set x [expr {max(0,$x-1)}]}
            9 {set x [expr {min($w-1,8*($x/8+1))}]}
            default {
                if {$code<32 || $code==127} continue
                if {$x>=$w} {set x 0; down}
                lset lines $y [string replace [lindex $lines $y] $x $x $c]
                lset colors $y [string replace [lindex $colors $y] $x $x $color]
                incr x
            }
        }
    }
}
