# SPDX-License-Identifier: Apache-2.0
# Internal, non-executable form data and explicit .ideui JSON codec.
namespace eval ::ide::designer {
    variable maxBytes 1048576
    variable maxTokens 65536
    variable maxNodes 512
    variable maxDepth 64
    variable catalogs [dict create \
        gui {window frame labelframe notebook paned separator label button entry checkbutton radiobutton text listbox combobox spinbox progressbar treeview canvas scrollbar} \
        tui {screen panel form label button entry checkbox radio list table menu progress status} \
        web {document header nav main section article footer div form fieldset legend details summary label button input textarea select optgroup datalist option progress meter output list item heading text image link table caption row cell headercell}]
    variable containers [dict create \
        gui {window frame labelframe notebook paned} \
        tui {screen panel form} \
        web {document header nav main section article footer div form fieldset details select optgroup datalist list item table row cell}]
    variable roots [dict create gui window tui screen web document]
    variable properties [dict create text string title string value string placeholder string items string columns string rows string name string enabled bool visible bool width uint height uint orientation string scrolltarget string tabstop bool labelanchor string selectedtab string radiogroup string selected bool minimum uint maximum positive increment positive length positive inputtype string required bool readonly bool checked bool textrows positive textcolumns positive headinglevel positive headerscope string describedby identifier minlength uint maxlength positive multiple bool optionselected bool selectrows positive expanded bool meterlow uint meterhigh uint meteroptimum uint suggestions identifier temporalmin string temporalmax string buttonmode string outputfor string listmode string listnumbering string liststart positive listreversed bool itemordinal positive cellcolspan positive cellrowspan positive]
    variable layoutKinds [dict create gui {grid pack place} tui {cells} web {flow flex grid}]
    variable layoutFields [dict create manager manager row uint column uint rowspan positive colspan positive padx uint pady uint x uint y uint width uint height uint weight uint rowweight gridweight columnweight gridweight sticky sticky webcolumns positive webgap uint webalign string webdirection string webjustify string]
}
proc ::ide::designer::fail {message} {return -code error "invalid designer model: $message"}
proc ::ide::designer::literal {v {limit 4096}} {
    if {[string length [encoding convertto utf-8 $v]] > $limit || [string first "\x00" $v] >= 0} {fail "literal size or NUL"}
    return $v
}
# The inspector accepts a literal Tcl list, never a Tcl script. Use
# the selected label as value; empty value selects the first item.
proc ::ide::designer::choices {p} {
    set raw [dict get $p items]
    if {[catch {llength $raw} n] || $n < 1 || $n > 32} {
        fail "choice list requires 1 to 32 literal items"
    }
    set items {}
    foreach item $raw {
        if {$item eq {} || [string length $item]>120 ||
            [regexp {[\x00-\x1f\x7f]} $item] || $item in $items} {
            fail "choice items must be unique nonempty single-line labels"
        }
        lappend items $item
    }
    set chosen [expr {[dict exists $p value] ? [dict get $p value] : {}}]
    set selected [expr {$chosen eq {} ? 0 : [lsearch -exact $items $chosen]}]
    if {$selected < 0} {fail "choice value must be one of the items"}
    return [dict create items $items selected $selected]
}
# Table data is a bounded literal list of headings and list of rows.
# The editor may set headings first and add rows in a later operation.
# No field is evaluated, and the same normalized data feeds both adapters.
proc ::ide::designer::table_data {p} {
    if {![dict exists $p columns]} {fail "table rows require columns"}
    set columns [dict get $p columns]
    if {[catch {llength $columns} n] || $n<1 || $n>8} {
        fail "table requires 1 to 8 headings"
    }
    set headings {}
    foreach heading $columns {
        if {$heading eq {} || [string length $heading]>80 ||
            [regexp {[\x00-\x1f\x7f]} $heading] || $heading in $headings} {
            fail "table headings must be unique nonempty single-line labels"
        }
        lappend headings $heading
    }
    set raw [expr {[dict exists $p rows] ? [dict get $p rows] : {}}]
    if {[catch {llength $raw} count] || $count>32} {
        fail "table requires at most 32 rows"
    }
    set rows {}
    foreach row $raw {
        if {[catch {llength $row} width] || $width!=$n} {
            fail "table row width must equal heading count"
        }
        set cells {}
        foreach cell $row {
            if {[string length $cell]>120 || [regexp {[\x00-\x1f\x7f]} $cell]} {
                fail "table cells must be single-line labels of at most 120 characters"
            }
            lappend cells $cell
        }
        lappend rows $cells
    }
    return [dict create columns $headings rows $rows]
}
proc ::ide::designer::identifier {v} {
    if {![regexp {^[A-Za-z][A-Za-z0-9_.-]{0,63}$} $v]} {fail "invalid identifier"}
    return $v
}
proc ::ide::designer::pairs {value {allowed {}} {required {}}} {
    if {[catch {llength $value} n] || $n % 2 || $n > 512} {fail "invalid key/value list"}
    set result {}
    foreach {k v} $value {
        identifier $k
        if {[dict exists $result $k]} {fail "duplicate field $k"}
        if {$allowed ne {} && $k ni $allowed} {fail "unknown field $k"}
        dict set result $k $v
    }
    foreach k $required {if {![dict exists $result $k]} {fail "missing field $k"}}
    return $result
}
proc ::ide::designer::typed {kind value target} {
    variable layoutKinds
    switch -- $kind {
        string {return [literal $value]}
        bool {if {$value ni {0 1}} {fail "expected boolean 0 or 1"}; return $value}
        gridweight {
            if {$target ne "gui"} {fail "grid weights require a GUI form"}
            if {![regexp {^(0|[1-9][0-9]{0,2})$} $value] || $value > 100} {fail "invalid grid weight"}
            return $value
        }
        sticky {
            if {$target ne "gui" || ![regexp {^[nsew]{0,4}$} $value]} {fail "invalid grid sticky"}
            set canonical {}
            foreach side {n s e w} {
                set count [regexp -all -- $side $value]
                if {$count > 1} {fail "duplicate grid sticky direction"}
                if {$count} {append canonical $side}
            }
            return $canonical
        }
        uint - positive {
            if {![regexp {^(0|[1-9][0-9]{0,5})$} $value] || $value > 65535 || ($kind eq "positive" && $value == 0)} {fail "invalid integer"}
            return $value
        }
        manager {if {$value ni [dict get $layoutKinds $target]} {fail "unsupported layout manager"}; return $value}
        identifier {return [identifier $value]}
        default {fail "unknown property type"}
    }
}
proc ::ide::designer::normalize_map {value schema target {kind string}} {
    set data [pairs $value [dict keys $schema]]
    set out {}
    foreach key [lsort -ascii [dict keys $data]] {
        if {$schema ne {}} {set t [dict get $schema $key]} else {set t $kind}
        dict set out $key [typed $t [dict get $data $key] $target]
    }
    return $out
}
# Canonical unsigned integer domain for native HTML number/range.
# Keep the string value in the document; compute explicit HTML defaults.
proc ::ide::designer::web_numeric {p} {
    set min [expr {[dict exists $p minimum] ? [dict get $p minimum] : 0}]
    set max [expr {[dict exists $p maximum] ? [dict get $p maximum] : 100}]
    set step [expr {[dict exists $p increment] ? [dict get $p increment] : 1}]
    set initial $min
    if {[dict exists $p value]} {set initial [dict get $p value]}
    typed uint $initial web
    if {$min >= $max || $step > $max-$min || $initial < $min ||
        $initial > $max || ($initial-$min)%$step != 0} {
        fail "web numeric control requires in-range, step-aligned value"
    }
    return [dict create min $min max $max step $step value $initial]
}
# Literal ordered reference list for a native static output. The HTML
# adapter resolves IDs against the model and never executes a formula.
proc ::ide::designer::web_output_refs {v} {
    if {[catch {llength $v} n] || $n<1 || $n>8} {
        fail "outputfor requires 1 to 8 stable input IDs"
    }
    set refs {}
    foreach ref $v {
        identifier $ref
        if {$ref in $refs} {fail "duplicate outputfor reference"}
        lappend refs $ref
    }
    return $refs
}
# The native color control uses the interoperable simple opaque sRGB
# representation. No CSS parsing, named colors or alpha values.
proc ::ide::designer::web_color_value {value} {
    if {[string length $value]!=7 || ![regexp {^#[0-9a-f]{6}$} $value]} {
        fail "color requires a canonical lowercase #rrggbb value"
    }
    return $value
}
proc ::ide::designer::web_color {p} {
    if {[dict exists $p value]} {return [web_color_value [dict get $p value]]}
    return #000000
}
# Validate canonical local Gregorian calendar and minute-precision values
# without relying on the host locale, wall clock or timezone. Keep the
# original literal string, rather than normalizing it to a timestamp.
proc ::ide::designer::web_temporal_value {type value} {
    if {$type eq "date"} {
        if {[string length $value]!=10 ||
            ![regexp {^([0-9]{4})-([0-9]{2})-([0-9]{2})$} $value all year month day]} {
            fail "date requires YYYY-MM-DD"
        }
        scan $year %d y
        scan $month %d m
        scan $day %d d
        if {$y<1 || $m<1 || $m>12 || $d<1} {fail "invalid Gregorian date"}
        set days [lindex {31 28 31 30 31 30 31 31 30 31 30 31} [expr {$m-1}]]
        if {$m==2 && $y%4==0 && ($y%100!=0 || $y%400==0)} {incr days}
        if {$d>$days} {fail "invalid Gregorian date"}
    } elseif {$type eq "time"} {
        if {[string length $value]!=5 ||
            ![regexp {^([0-9]{2}):([0-9]{2})$} $value all hour minute]} {
            fail "time requires HH:MM"
        }
        scan $hour %d h
        scan $minute %d m
        if {$h>23 || $m>59} {fail "invalid time"}
    } elseif {$type eq "month"} {
        if {[string length $value]!=7 ||
            ![regexp {^([0-9]{4})-([0-9]{2})$} $value all year month]} {
            fail "month requires YYYY-MM"
        }
        scan $year %d y
        scan $month %d m
        if {$y<1 || $m<1 || $m>12} {fail "invalid Gregorian month"}
    } elseif {$type eq "week"} {
        if {[string length $value]!=8 ||
            ![regexp {^([0-9]{4})-W([0-9]{2})$} $value all year week]} {
            fail "week requires YYYY-Www"
        }
        scan $year %d y
        scan $week %d w
        if {$y<1 || $w<1} {fail "invalid ISO week"}
        # Gregorian weekday of January 1 (Monday=0). ISO years have
        # 53 weeks exactly when January 1 is Thursday, or Wednesday
        # during a leap year; no locale or host clock is involved.
        set prev [expr {$y-1}]
        set jan1 [expr {($prev+$prev/4-$prev/100+$prev/400)%7}]
        set leap [expr {$y%4==0 && ($y%100!=0 || $y%400==0)}]
        set weeks [expr {52+($jan1==3 || ($jan1==2 && $leap))}]
        if {$w>$weeks} {fail "invalid ISO week"}
    } elseif {$type eq "datetime-local"} {
        if {[string length $value]!=16 || [string index $value 10] ne "T"} {
            fail "datetime-local requires YYYY-MM-DDTHH:MM"
        }
        web_temporal_value date [string range $value 0 9]
        web_temporal_value time [string range $value 11 15]
    } else {fail "unsupported temporal type"}
    return $value
}
proc ::ide::designer::web_temporal {type p} {
    set out {}
    foreach {key name} {temporalmin min temporalmax max} {
        if {[dict exists $p $key]} {
            dict set out $name [web_temporal_value $type [dict get $p $key]]
        }
    }
    # Fixed-width canonical values sort chronologically using ASCII.
    if {[dict exists $out min] && [dict exists $out max] &&
        [string compare [dict get $out min] [dict get $out max]]>0} {
        fail "temporal minimum exceeds maximum"
    }
    set v {}
    if {[dict exists $p value]} {set v [dict get $p value]}
    # Empty value is a valid unfilled initial state even when required;
    # the native input's required validation concerns user interaction.
    if {$v ne {}} {
        web_temporal_value $type $v
        if {([dict exists $out min] && [string compare $v [dict get $out min]]<0) ||
            ([dict exists $out max] && [string compare $v [dict get $out max]]>0)} {
            fail "temporal value outside bounds"
        }
    }
    dict set out value $v
    return $out
}
proc ::ide::designer::web_indicator {type p} {
    set max [expr {[dict exists $p maximum] ? [dict get $p maximum] : 100}]
    if {$type eq "progress"} {
        set out [dict create max $max]
        if {[dict exists $p value]} {
            set v [typed uint [dict get $p value] web]
            if {$v>$max} {fail "web progress value exceeds maximum"}
            dict set out value $v
        }
        return $out
    }
    set min [expr {[dict exists $p minimum] ? [dict get $p minimum] : 0}]
    set v $min
    if {[dict exists $p value]} {set v [dict get $p value]}
    typed uint $v web
    if {$min >= $max || $v < $min || $v > $max} {fail "web meter value outside range"}
    set low [expr {[dict exists $p meterlow] ? [dict get $p meterlow] : $min}]
    set high [expr {[dict exists $p meterhigh] ? [dict get $p meterhigh] : $max}]
    if {$low < $min || $low > $high || $high > $max} {fail "web meter thresholds outside range"}
    set out [dict create min $min max $max value $v]
    foreach {key name} {meterlow low meterhigh high meteroptimum optimum} {
        if {[dict exists $p $key]} {
            set n [dict get $p $key]
            if {$n<$min || $n>$max} {fail "web meter threshold outside range"}
            dict set out $name $n
        }
    }
    return $out
}
proc ::ide::designer::node {value target} {
    variable catalogs; variable properties; variable layoutFields
    set fields {id type parent properties layout events metadata}
    set n [pairs $value $fields $fields]
    set id [identifier [dict get $n id]]; set type [dict get $n type]
    if {$type ni [dict get $catalogs $target]} {fail "unsupported widget type"}
    set parent [dict get $n parent]; if {$parent ne {}} {identifier $parent}
    set normalizedProperties [normalize_map [dict get $n properties] $properties $target]
    if {[dict exists $normalizedProperties labelanchor] &&
        ($target ne "gui" || $type ne "labelframe" ||
         [dict get $normalizedProperties labelanchor] ni {nw n ne en e es se s sw ws w wn})} {
        fail "labelanchor requires a native label frame and a valid anchor"
    }
    if {$target eq "gui" && $type in {separator paned} && [dict exists $normalizedProperties orientation] &&
        [dict get $normalizedProperties orientation] ni {horizontal vertical}} {
        fail "$type requires horizontal or vertical orientation"
    }
    if {[dict exists $normalizedProperties selectedtab]} {
        if {$target ne "gui" || $type ne "notebook"} {
            fail "selectedtab requires a native notebook"
        }
        set selected [dict get $normalizedProperties selectedtab]
        if {$selected ne {}} {identifier $selected}
    }
    if {[dict exists $normalizedProperties radiogroup] || [dict exists $normalizedProperties selected]} {
        if {$target ne "gui" || $type ne "radiobutton"} {fail "radio grouping requires a native radiobutton"}
        set group [expr {[dict exists $normalizedProperties radiogroup] ? [dict get $normalizedProperties radiogroup] : {}}]
        if {$group eq {}} {
            if {[dict exists $normalizedProperties selected]} {fail "selected requires a radio group"}
        } else {
            identifier $group
            if {![dict exists $normalizedProperties value] || [dict get $normalizedProperties value] eq {}} {
                fail "grouped radio requires a nonempty value"
            }
        }
    }
    # Numeric native controls use bounded decimal coordinates. Keep the
    # common value property a string for compatibility with existing forms.
    set webNumeric [expr {$target eq "web" && $type eq "input" &&
        [dict exists $normalizedProperties inputtype] &&
        [dict get $normalizedProperties inputtype] in {number range}}]
    foreach {key supported} {minimum spinbox maximum {spinbox progressbar} increment spinbox length progressbar} {
        if {[dict exists $normalizedProperties $key] &&
            ($target ne "gui" || $type ni $supported) &&
            !($target eq "web" && (($key eq "minimum" && $type eq "meter") ||
                ($key eq "maximum" && $type in {progress meter}))) &&
            (!$webNumeric || $key eq "length")} {fail "$key requires a supported native numeric control"}
    }
    foreach key {meterlow meterhigh meteroptimum} {
        if {[dict exists $normalizedProperties $key] && ($target ne "web" || $type ne "meter")} {
            fail "$key requires a native web meter"
        }
    }
    if {$target eq "web" && $type in {progress meter}} {web_indicator $type $normalizedProperties}
    if {$target eq "gui" && $type in {spinbox progressbar}} {
        set min [expr {[dict exists $normalizedProperties minimum] ? [dict get $normalizedProperties minimum] : 0}]
        set max [expr {[dict exists $normalizedProperties maximum] ? [dict get $normalizedProperties maximum] : 100}]
        set step [expr {[dict exists $normalizedProperties increment] ? [dict get $normalizedProperties increment] : 1}]
        set initial $min
        if {[dict exists $normalizedProperties value]} {set initial [dict get $normalizedProperties value]}
        typed uint $initial $target
        if {$min >= $max || $step > $max-$min || $initial < $min || $initial > $max} {
            fail "numeric control value or increment outside range"
        }
        if {$type eq "progressbar"} {
            if {[dict exists $normalizedProperties orientation] &&
                [dict get $normalizedProperties orientation] ni {horizontal vertical}} {fail "invalid progressbar orientation"}
            if {[dict exists $normalizedProperties length] &&
                [dict get $normalizedProperties length] > 1024} {fail "progressbar length exceeds limit"}
        }
    }
    # Web form properties are typed and specific to labelable controls.
    foreach {key supported} {inputtype input required {input textarea select} readonly {input textarea} checked input textrows textarea textcolumns textarea describedby {input textarea select button progress meter output} minlength {input textarea} maxlength {input textarea} multiple select selectrows select optionselected option} {
        if {[dict exists $normalizedProperties $key] &&
            ($target ne "web" || $type ni $supported)} {fail "$key requires a supported web form control"}
    }
    if {[dict exists $normalizedProperties buttonmode] &&
        ($target ne "web" || $type ne "button" || [dict get $normalizedProperties buttonmode] ni {button reset})} {
        fail "buttonmode requires a web button and button or reset"
    }
    if {[dict exists $normalizedProperties outputfor]} {
        if {$target ne "web" || $type ne "output"} {fail "outputfor requires a native web output"}
        dict set normalizedProperties outputfor [web_output_refs [dict get $normalizedProperties outputfor]]
    }
    if {[dict exists $normalizedProperties suggestions] &&
        ($target ne "web" || $type ne "input" ||
         ([dict exists $normalizedProperties inputtype] &&
          [dict get $normalizedProperties inputtype] ni {text search email tel url color}))} {
        fail "suggestions requires a textual or color web input"
    }
    set webTemporal [expr {$target eq "web" && $type eq "input" &&
        [dict exists $normalizedProperties inputtype] &&
        [dict get $normalizedProperties inputtype] in {date time month week datetime-local}}]
    foreach key {temporalmin temporalmax} {
        if {[dict exists $normalizedProperties $key] && !$webTemporal} {
            fail "$key requires a temporal web input"
        }
    }
    if {$target eq "web" && $type in {input textarea select}} {
        set inputtype [expr {[dict exists $normalizedProperties inputtype] ? [dict get $normalizedProperties inputtype] : "text"}]
        if {$inputtype ni {text search email tel url checkbox radio number range date time month week datetime-local color}} {fail "unsupported web input type"}
        if {$inputtype in {checkbox radio} && ([dict exists $normalizedProperties readonly] ||
            [dict exists $normalizedProperties placeholder])} {fail "$inputtype does not support readonly or placeholder"}
        if {$inputtype in {range color}} {
            foreach key {required readonly placeholder} {
                if {[dict exists $normalizedProperties $key]} {fail "$inputtype does not support $key"}
            }
        }
        if {$inputtype eq "color"} {web_color $normalizedProperties}
        if {$webNumeric} {web_numeric $normalizedProperties}
        if {$webTemporal} {
            if {[dict exists $normalizedProperties placeholder]} {fail "$inputtype does not support placeholder"}
            web_temporal $inputtype $normalizedProperties
        }
        if {[dict exists $normalizedProperties checked] && $inputtype ni {checkbox radio}} {fail "checked requires a checkbox or radio"}
        if {[dict exists $normalizedProperties required] && [dict get $normalizedProperties required] &&
            [dict exists $normalizedProperties readonly] && [dict get $normalizedProperties readonly]} {
            fail "readonly and required cannot both be enabled"
        }
        foreach {key limit} {textrows 40 textcolumns 120} {
            if {[dict exists $normalizedProperties $key] && [dict get $normalizedProperties $key]>$limit} {
                fail "$key exceeds limit"
            }
        }
        # Native length hints: these describe interactive editing limits
        # rather than truncating or rewriting the model's literal value.
        foreach key {minlength maxlength} {
            if {[dict exists $normalizedProperties $key] &&
                ($inputtype in {checkbox radio number range date time month week datetime-local color} || [dict get $normalizedProperties $key]>4096)} {
                fail "$key requires a textual control and length at most 4096"
            }
        }
        if {[dict exists $normalizedProperties minlength] &&
            [dict exists $normalizedProperties maxlength] &&
            [dict get $normalizedProperties minlength]>[dict get $normalizedProperties maxlength]} {
            fail "minlength exceeds maxlength"
        }
        if {$type eq "select"} {
            if {[dict exists $normalizedProperties placeholder]} {fail "select does not support placeholder"}
            if {[dict exists $normalizedProperties selectrows] && [dict get $normalizedProperties selectrows]>16} {
                fail "selectrows exceeds limit"
            }
            if {[dict exists $normalizedProperties items] && [dict exists $normalizedProperties multiple] &&
                [dict get $normalizedProperties multiple]} {fail "multiple select requires explicit options"}
            if {[dict exists $normalizedProperties items]} {choices $normalizedProperties}
        }
    }
    if {[dict exists $normalizedProperties expanded] && ($target ne "web" || $type ne "details")} {
        fail "expanded requires a native web disclosure"
    }
    # Summary is the native local toggle, not a disabled form control.
    if {$target eq "web" && $type eq "summary" &&
        [dict exists $normalizedProperties enabled] && ![dict get $normalizedProperties enabled]} {
        fail "summary cannot be disabled"
    }
    # Native ordered lists use finite numbering styles and canonical
    # positive decimal starts/overrides. Unordered lists retain legacy HTML.
    if {[dict exists $normalizedProperties listmode] &&
        ($target ne "web" || $type ne "list" || [dict get $normalizedProperties listmode] ni {unordered ordered})} {
        fail "listmode requires a web list and unordered or ordered"
    }
    foreach key {listnumbering liststart listreversed} {
        if {[dict exists $normalizedProperties $key] &&
            ($target ne "web" || $type ne "list" ||
             ![dict exists $normalizedProperties listmode] ||
             [dict get $normalizedProperties listmode] ne "ordered")} {
            fail "$key requires an ordered web list"
        }
    }
    if {[dict exists $normalizedProperties listnumbering] &&
        [dict get $normalizedProperties listnumbering] ni {decimal upper-alpha lower-alpha upper-roman lower-roman}} {
        fail "unsupported ordered list numbering"
    }
    if {[dict exists $normalizedProperties itemordinal] && ($target ne "web" || $type ne "item")} {
        fail "itemordinal requires a web list item"
    }
    # Web cell spans describe native table ownership, not the GUI grid.
    foreach key {cellcolspan cellrowspan} {
        if {[dict exists $normalizedProperties $key] &&
            ($target ne "web" || $type ni {cell headercell} ||
             [dict get $normalizedProperties $key]>32)} {
            fail "$key requires a web table cell and a span from 1 to 32"
        }
    }
    # Semantic HTML heading levels and simple table header scope.
    foreach {key supported} {headinglevel heading headerscope headercell} {
        if {[dict exists $normalizedProperties $key] &&
            ($target ne "web" || $type ne $supported)} {fail "$key requires a supported web semantic element"}
    }
    if {[dict exists $normalizedProperties headinglevel] && [dict get $normalizedProperties headinglevel]>6} {
        fail "headinglevel requires a level from 1 to 6"
    }
    if {[dict exists $normalizedProperties headerscope] && [dict get $normalizedProperties headerscope] ni {row col}} {
        fail "headerscope must be row or col"
    }
    if {[dict exists $normalizedProperties tabstop] &&
        ($target ne "gui" || $type ni {button entry checkbutton radiobutton text listbox combobox spinbox treeview} ||
         ($type eq "treeview" && ![dict exists $normalizedProperties columns]))} {
        fail "tabstop requires an interactive native GUI control"
    }
    set normalizedLayout [normalize_map [dict get $n layout] $layoutFields $target]
    # Responsive web controls belong to the container, not its children.
    # No arbitrary CSS strings are accepted; a finite enum or bounded
    # positive/unsigned integer is converted to fixed CSS by the exporter.
    set manager [expr {[dict exists $normalizedLayout manager] ? [dict get $normalizedLayout manager] : "flow"}]
    foreach {key supported} {webcolumns grid webgap {grid flex} webalign {grid flex} webdirection flex webjustify flex} {
        if {[dict exists $normalizedLayout $key] &&
            ($target ne "web" || $type ni {document header nav main section article footer div form fieldset} || $manager ni $supported)} {
            fail "$key requires a supported web container layout"
        }
    }
    foreach {key limit} {webcolumns 6 webgap 64} {
        if {[dict exists $normalizedLayout $key] && [dict get $normalizedLayout $key]>$limit} {
            fail "$key exceeds limit"
        }
    }
    foreach {key choices} {webalign {start center end stretch} webdirection {row column} webjustify {start center end between around evenly}} {
        if {[dict exists $normalizedLayout $key] && [dict get $normalizedLayout $key] ni $choices} {
            fail "$key has an unsupported value"
        }
    }
    return [dict create id $id type $type parent $parent \
        properties $normalizedProperties \
        layout $normalizedLayout \
        events [normalize_map [dict get $n events] {} $target identifier] \
        metadata [normalize_map [dict get $n metadata] {} $target]]
}
# Traverse using an explicit work list; preserve declared sibling order.
proc ::ide::designer::ordered {root byid children} {
    variable maxDepth
    set todo [list [list $root 0]]; set visited {}; set nodes {}
    while {[llength $todo]} {
        lassign [lindex $todo end] id depth; set todo [lrange $todo 0 end-1]
        if {$depth > $maxDepth || [dict exists $visited $id]} {fail "cycle or depth limit"}
        dict set visited $id 1; lappend nodes [dict get $byid $id]
        if {[dict exists $children $id]} {
            foreach child [lreverse [dict get $children $id]] {lappend todo [list $child [expr {$depth+1}]]}
        }
    }
    if {[dict size $visited] != [dict size $byid]} {fail "unreachable node or cycle"}
    return $nodes
}
proc ::ide::designer::normalize {model} {
    variable maxBytes; variable maxNodes; variable roots; variable containers
    literal $model $maxBytes
    set fields {version target root nodes resources metadata}
    set model [pairs $model $fields $fields]
    if {[dict get $model version] ne "1"} {fail "unknown version"}
    set target [dict get $model target]; if {![dict exists $roots $target]} {fail "unknown target"}
    set root [identifier [dict get $model root]]; set list [dict get $model nodes]
    if {[catch {llength $list} n] || $n < 1 || $n > $maxNodes} {fail "node count"}
    set byid {}; set children {}; set rootCount 0
    foreach raw $list {
        set item [node $raw $target]; set id [dict get $item id]; set parent [dict get $item parent]
        if {[dict exists $byid $id]} {fail "duplicate widget ID"}
        dict set byid $id $item
        if {$parent eq {}} {
            incr rootCount
            if {$id ne $root || [dict get $item type] ne [dict get $roots $target]} {fail "incorrect root"}
        } else {
            if {[dict get $item type] eq [dict get $roots $target]} {fail "root-only widget"}
            dict lappend children $parent $id
        }
    }
    if {$rootCount != 1} {fail "exactly one root required"}
    foreach parent [dict keys $children] {
        if {![dict exists $byid $parent] || [dict get $byid $parent type] ni [dict get $containers $target]} {fail "missing or noncontainer parent"}
    }
    if {$target eq "web"} {
        # Check parent-dependent ordinal semantics in the model itself,
        # so moving items or changing list mode cannot silently lose numbers.
        dict for {id item} $byid {
            if {![dict exists $item properties itemordinal]} {continue}
            set parent [dict get $item parent]
            if {![dict exists $byid $parent] ||
                [dict get $byid $parent type] ne "list" ||
                ![dict exists $byid $parent properties listmode] ||
                [dict get $byid $parent properties listmode] ne "ordered"} {
                fail "itemordinal requires an ordered parent list"
            }
        }
    }
    if {$target eq "gui"} {
        foreach parent [dict keys $children] {
            set managers {}
            foreach child [dict get $children $parent] {
                set layout [dict get $byid $child layout]
                if {[dict exists $layout manager]} {lappend managers [dict get $layout manager]}
            }
            if {[llength [lsort -unique $managers]] > 1} {fail "mixed container layout managers"}
        }
    }
    set result [dict create version 1 target $target root $root nodes [ordered $root $byid $children] \
        resources [normalize_map [dict get $model resources] {} $target] \
        metadata [normalize_map [dict get $model metadata] {} $target]]
    return [literal $result $maxBytes]
}
proc ::ide::designer::new {target {root root}} {
    variable roots
    if {![dict exists $roots $target]} {fail "unknown target"}
    return [normalize [dict create version 1 target $target root $root \
        nodes [list [dict create id $root type [dict get $roots $target] parent {} properties {} layout {} events {} metadata {}]] resources {} metadata {}]]
}
proc ::ide::designer::validate {model} {normalize $model; return 1}
proc ::ide::designer::serialize_internal {model} {return [normalize $model]}
proc ::ide::designer::parse_internal {literalModel} {return [normalize $literalModel]}
proc ::ide::designer::find {nodes id} {
    set i 0; foreach n $nodes {if {[dict get $n id] eq $id} {return $i}; incr i}; fail "unknown widget ID"
}
# Insert relative to the selected parent's children, never absolute coordinates.
proc ::ide::designer::insert_child {nodes item rank} {
    set parent [dict get $item parent]; find $nodes $parent
    set siblings {}; set i 0
    foreach n $nodes {if {[dict get $n parent] eq $parent} {lappend siblings $i}; incr i}
    if {$rank eq "end"} {set rank [llength $siblings]}
    if {![regexp {^(0|[1-9][0-9]{0,3})$} $rank] || $rank > [llength $siblings]} {fail "invalid sibling index"}
    if {$rank == [llength $siblings]} {return [linsert $nodes end $item]}
    return [linsert $nodes [lindex $siblings $rank] $item]
}
proc ::ide::designer::add {model id type parent {properties {}} {rank end}} {
    set model [normalize $model]; set nodes [dict get $model nodes]
    set item [dict create id $id type $type parent $parent properties $properties layout {} events {} metadata {}]
    dict set model nodes [insert_child $nodes $item $rank]
    return [normalize $model]
}
proc ::ide::designer::set_field {model id field key value} {
    if {$field ni {properties layout events metadata}} {fail "not an editable field"}
    identifier $key; set model [normalize $model]; set nodes [dict get $model nodes]
    set i [find $nodes $id]; set item [lindex $nodes $i]; dict set item $field $key $value
    dict set model nodes [lreplace $nodes $i $i $item]; return [normalize $model]
}
proc ::ide::designer::unset_field {model id field key} {
    if {$field ni {properties layout events metadata}} {fail "not an editable field"}
    identifier $key; set model [normalize $model]; set nodes [dict get $model nodes]
    set i [find $nodes $id]; set item [lindex $nodes $i]
    dict unset item $field $key
    dict set model nodes [lreplace $nodes $i $i $item]
    return [normalize $model]
}
proc ::ide::designer::move {model id parent {rank end}} {
    set model [normalize $model]; if {$id eq [dict get $model root]} {fail "cannot move root"}
    set nodes [dict get $model nodes]; set i [find $nodes $id]; set item [lindex $nodes $i]
    dict set item parent $parent; set nodes [lreplace $nodes $i $i]
    dict set model nodes [insert_child $nodes $item $rank]; return [normalize $model]
}
# Allocate deterministic, bounded fresh IDs from the complete model.
# Explicitly reserve each ID as it is chosen, including other clones.
proc ::ide::designer::copy_id {id used} {
    variable maxNodes
    for {set n 1} {$n<=$maxNodes+1} {incr n} {
        set suffix [expr {$n==1 ? "-copy" : "-copy$n"}]
        set candidate "[string range $id 0 [expr {63-[string length $suffix]}]]$suffix"
        if {![dict exists $used $candidate]} {return [identifier $candidate]}
    }
    fail "could not allocate a duplicate widget ID"
}
proc ::ide::designer::copy_reference {properties key mapping} {
    if {[dict exists $properties $key]} {
        set old [dict get $properties $key]
        if {[dict exists $mapping $old]} {dict set properties $key [dict get $mapping $old]}
    }
    return $properties
}
# Remap only the model's named stable-ID references, never literal data.
proc ::ide::designer::remap_references {n target mapping} {
    set props [dict get $n properties]; set type [dict get $n type]
    if {$target eq "gui"} {
        if {$type eq "notebook"} {set props [copy_reference $props selectedtab $mapping]}
        if {$type eq "scrollbar"} {set props [copy_reference $props scrolltarget $mapping]}
    } elseif {$target eq "web"} {
        if {$type eq "label"} {set props [copy_reference $props name $mapping]}
        foreach key {describedby suggestions} {set props [copy_reference $props $key $mapping]}
        if {[dict exists $props outputfor]} {
            set refs {}
            foreach ref [dict get $props outputfor] {
                if {[dict exists $mapping $ref]} {set ref [dict get $mapping $ref]}
                lappend refs $ref
            }
            dict set props outputfor $refs
        }
    }
    dict set n properties $props
    return $n
}
# Duplicate one complete non-root subtree as the next sibling. The
# version-1 model has only these named stable-ID reference properties;
# arbitrary literal names, value text, callbacks and metadata are not IDs.
# The editor may subsequently adjust geometry or same-scope groups as
# it does after ordinary adds/moves; target adapter validation still applies.
proc ::ide::designer::duplicate {model id} {
    variable maxNodes
    set model [normalize $model]
    if {$id eq [dict get $model root]} {fail "cannot duplicate root"}
    set nodes [dict get $model nodes]
    set index [find $nodes $id]
    set originals {}; set subtree {}; set used {}; set mapping {}
    foreach n $nodes {
        set current [dict get $n id]
        dict set used $current 1
        if {$current eq $id || [dict exists $subtree [dict get $n parent]]} {
            dict set subtree $current 1
            lappend originals $n
        }
    }
    if {[llength $nodes]+[llength $originals]>$maxNodes} {fail "duplicate exceeds node count"}
    foreach n $originals {
        set old [dict get $n id]
        set new [copy_id $old $used]
        dict set used $new 1
        dict set mapping $old $new
    }
    set target [dict get $model target]
    set clones {}
    foreach n $originals {
        set old [dict get $n id]; set parent [dict get $n parent]
        dict set n id [dict get $mapping $old]
        if {[dict exists $mapping $parent]} {dict set n parent [dict get $mapping $parent]}
        set n [remap_references $n $target $mapping]
        lappend clones $n
    }
    # Normalized preorder makes a subtree contiguous; insert the entire
    # clone after it, preserving every original sibling and child rank.
    dict set model nodes [linsert $nodes [expr {$index+[llength $originals]}] {*}$clones]
    return [dict create model [normalize $model] id [dict get $mapping $id]]
}
# An explicit rename preserves node order, children and all known
# incoming stable-ID references. The root is renameable as well.
# Never rewrite text, callback identifiers, ordinary names or metadata.
proc ::ide::designer::rename_id {model old new} {
    set model [normalize $model]
    identifier $new
    set nodes [dict get $model nodes]
    find $nodes $old
    if {$old eq $new} {return $model}
    foreach n $nodes {
        if {[dict get $n id] eq $new} {fail "duplicate widget ID"}
    }
    set target [dict get $model target]
    set mapping [dict create $old $new]
    set renamed {}
    foreach n $nodes {
        if {[dict get $n id] eq $old} {dict set n id $new}
        if {[dict get $n parent] eq $old} {dict set n parent $new}
        lappend renamed [remap_references $n $target $mapping]
    }
    if {[dict get $model root] eq $old} {dict set model root $new}
    dict set model nodes $renamed
    return [normalize $model]
}
proc ::ide::designer::remove {model id} {
    set model [normalize $model]; if {$id eq [dict get $model root]} {fail "cannot remove root"}
    set nodes [dict get $model nodes]; find $nodes $id
    set deleted [dict create $id 1]; set kept {}
    # Normalized preorder guarantees descendants follow parents.
    foreach n $nodes {
        set current [dict get $n id]
        if {[dict exists $deleted $current] || [dict exists $deleted [dict get $n parent]]} {dict set deleted $current 1} else {lappend kept $n}
    }
    dict set model nodes $kept; return [normalize $model]
}

# Version-1 JSON persistence. Object fields are decoded as literal data and
# checked against the exact schema before the internal model is normalized.
proc ::ide::designer::json_fields {ast {allowed {}} {required {}}} {
    lassign $ast kind raw
    if {$kind ne "object"} {fail "expected JSON object"}
    set values {}
    foreach {key item} $raw {
        lappend values [encoding convertfrom utf-8 $key] $item
    }
    return [pairs $values $allowed $required]
}
proc ::ide::designer::json_scalar {ast expected} {
    lassign $ast kind value
    if {$kind ne $expected} {fail "expected JSON $expected"}
    if {$kind eq "string"} {return [encoding convertfrom utf-8 $value]}
    return $value
}
proc ::ide::designer::json_map {ast schema target {kind string}} {
    set data [json_fields $ast [dict keys $schema]]
    set result {}
    foreach key [dict keys $data] {
        set t $kind
        if {$schema ne {}} {set t [dict get $schema $key]}
        switch -- $t {
            bool {set expected boolean}
            uint - positive - gridweight {set expected number}
            default {set expected string}
        }
        dict set result $key [typed $t [json_scalar [dict get $data $key] $expected] $target]
    }
    return $result
}
proc ::ide::designer::parse_bytes {bytes} {
    variable maxBytes; variable maxNodes; variable properties; variable layoutFields; variable roots
    if {[string length $bytes] > $maxBytes} {fail "JSON document limit"}
    set fields {version target root nodes resources metadata}
    set data [json_fields [::ide::designer_json_data $bytes] $fields $fields]
    set version [json_scalar [dict get $data version] number]
    set target [json_scalar [dict get $data target] string]
    if {$version ne "1" || ![dict exists $roots $target]} {fail "unknown JSON version or target"}
    set root [json_scalar [dict get $data root] string]
    lassign [dict get $data nodes] kind rawNodes
    if {$kind ne "array" || [llength $rawNodes] > $maxNodes} {fail "JSON node array limit"}
    set nodes {}
    set nf {id type parent properties layout events metadata}
    foreach raw $rawNodes {
        set n [json_fields $raw $nf $nf]
        set parent [dict get $n parent]
        if {[lindex $parent 0] eq "null"} {set parent {}} else {set parent [json_scalar $parent string]; if {$parent eq {}} {fail "empty JSON parent"}}
        lappend nodes [dict create id [json_scalar [dict get $n id] string] \
            type [json_scalar [dict get $n type] string] parent $parent \
            properties [json_map [dict get $n properties] $properties $target] \
            layout [json_map [dict get $n layout] $layoutFields $target] \
            events [json_map [dict get $n events] {} $target identifier] \
            metadata [json_map [dict get $n metadata] {} $target]]
    }
    return [normalize [dict create version $version target $target root $root nodes $nodes \
        resources [json_map [dict get $data resources] {} $target] \
        metadata [json_map [dict get $data metadata] {} $target]]]
}
proc ::ide::designer::parse_json {text} {
    return [parse_bytes [encoding convertto utf-8 $text]]
}
proc ::ide::designer::json_quote {value} {
    set out {"}
    foreach ch [split $value {}] {
        scan $ch %c code
        switch -- $code {
            34 {append out {\"}}
            92 {append out {\\}}
            8 {append out {\b}}
            12 {append out {\f}}
            10 {append out {\n}}
            13 {append out {\r}}
            9 {append out {\t}}
            default {
                if {$code < 32} {append out [format {\u%04x} $code]} else {append out $ch}
            }
        }
    }
    append out {"}
    return $out
}
proc ::ide::designer::json_object {fields} {
    set parts {}
    foreach {key encoded} $fields {lappend parts "[json_quote $key]:$encoded"}
    return "\{[join $parts ,]\}"
}
proc ::ide::designer::encode_map {data schema {kind string}} {
    set fields {}
    foreach key [dict keys $data] {
        set t $kind
        if {$schema ne {}} {set t [dict get $schema $key]}
        set value [dict get $data $key]
        switch -- $t {
            bool {set encoded [expr {$value ? "true" : "false"}]}
            uint - positive - gridweight {set encoded $value}
            default {set encoded [json_quote $value]}
        }
        lappend fields $key $encoded
    }
    return [json_object $fields]
}
proc ::ide::designer::serialize_json {model} {
    variable maxBytes; variable maxTokens; variable properties; variable layoutFields
    set m [normalize $model]; set nodes {}
    set tokens [expr {13 + 2*([dict size [dict get $m resources]]+[dict size [dict get $m metadata]])}]
    foreach n [dict get $m nodes] {
        incr tokens 15
        foreach field {properties layout events metadata} {incr tokens [expr {2*[dict size [dict get $n $field]]}]}
        if {$tokens > $maxTokens} {fail "JSON token limit"}
        set parent [dict get $n parent]
        if {$parent eq {}} {set parent null} else {set parent [json_quote $parent]}
        lappend nodes [json_object [list id [json_quote [dict get $n id]] \
            type [json_quote [dict get $n type]] parent $parent \
            properties [encode_map [dict get $n properties] $properties] \
            layout [encode_map [dict get $n layout] $layoutFields] \
            events [encode_map [dict get $n events] {} identifier] \
            metadata [encode_map [dict get $n metadata] {}]]]
    }
    set fields [list version 1 target [json_quote [dict get $m target]] \
        root [json_quote [dict get $m root]] nodes "\[\n    [join $nodes ",\n    "]\n  \]" \
        resources [encode_map [dict get $m resources] {}] \
        metadata [encode_map [dict get $m metadata] {}]]
    set lines {}
    foreach {key encoded} $fields {lappend lines "  [json_quote $key]:$encoded"}
    set result "\{\n[join $lines ,\n]\n\}\n"
    if {[string length [encoding convertto utf-8 $result]] > $maxBytes} {fail "JSON document limit"}
    return $result
}
# Explicit file APIs only. The visual editor is not connected yet.
# Normalize paths before Tcl open (which has a pipeline syntax).
proc ::ide::designer::load_file {path} {
    variable maxBytes
    set path [file normalize $path]
    if {[file extension $path] ne ".ideui" || ![file isfile $path]} {fail "expected .ideui file"}
    set c [open $path rb]
    try {
        set bytes [read $c [expr {$maxBytes+1}]]
    } finally {close $c}
    return [parse_bytes $bytes]
}
proc ::ide::designer::save_file {path model} {
    set bytes [encoding convertto utf-8 [serialize_json $model]]
    set path [file normalize $path]
    if {[file extension $path] ne ".ideui" || [file isdirectory $path]} {fail "expected .ideui file"}
    set c [file tempfile tmp [file join [file dirname $path] .ideui-save-XXXXXX]]
    try {
        fconfigure $c -translation binary -encoding binary
        puts -nonewline $c $bytes
        close $c; set c {}
        file rename -force -- $tmp $path
    } finally {
        if {$c ne {}} {catch {close $c}}
        if {[file exists $tmp]} {file delete -- $tmp}
    }
    return $path
}
