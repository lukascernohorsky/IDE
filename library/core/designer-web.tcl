# SPDX-License-Identifier: Apache-2.0
# A deterministic, inert subset of semantic HTML5. Model content is data.
namespace eval ::ide::designer_web {
    variable css {
* { box-sizing: border-box; }
body { margin: 0 auto; padding: 1rem; max-width: 80rem; font: 1rem/1.5 system-ui, sans-serif; color: #17212b; background: #fff; overflow-wrap: anywhere; }
header, nav, main, section, article, footer, div, form, fieldset, details, ul, li, table { min-width: 0; }
fieldset { min-inline-size: 0; }
details { border: 1px solid #aeb8c2; padding: .5rem; }
summary { cursor: pointer; font-weight: bold; }
.ide-flow { display: block; }
.ide-flex { display: flex; flex-wrap: wrap; gap: .75rem; align-items: flex-start; }
.ide-flex-column { flex-direction: column; }
.ide-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 14rem), 1fr)); gap: .75rem; }
.ide-grid-fixed { grid-template-columns: repeat(var(--ide-column-count), minmax(0, 1fr)); }
.ide-flex > *, .ide-grid > * { min-width: 0; max-width: 100%; }
input, textarea, select, button { font: inherit; max-width: 100%; padding: .35rem .5rem; }
input, textarea, select { width: min(100%, 24rem); }
input[type=checkbox], input[type=radio] { width: auto; }
input[type=color] { width: min(100%, 8rem); min-height: 2.5rem; }
textarea { min-height: 5rem; }
:focus-visible { outline: 3px solid #185abc; outline-offset: 2px; }
table { border-collapse: collapse; width: 100%; table-layout: fixed; }
th, td { border: 1px solid #aeb8c2; padding: .5rem; overflow-wrap: anywhere; }
th { text-align: start; background: #edf2f7; }
caption { text-align: start; font-weight: bold; }
.ide-image { display: inline-block; padding: .5rem; border: 1px dashed #77838e; }
[aria-disabled=true] { color: #586571; }
@media (max-width: 36rem) { body { padding: .5rem; } .ide-grid { grid-template-columns: minmax(0, 1fr); } .ide-flex > * { flex-basis: 100%; } .ide-flex-column > * { flex-basis: auto; } }
}
}
proc ::ide::designer_web::get {d k {fallback {}}} {
    if {[dict exists $d $k]} {return [dict get $d $k]}
    return $fallback
}
proc ::ide::designer_web::escape {value} {
    # HTML tokenization cannot preserve arbitrary C0 controls. Refuse them;
    # normal whitespace is represented explicitly, including attribute values.
    if {[regexp {[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]} $value]} {error "Web text contains unsupported control characters"}
    return [string map [list & "&amp;" < "&lt;" > "&gt;" \" "&quot;" ' "&#39;" "\r" "&#13;" "\n" "&#10;" "\t" "&#9;"] $value]
}
# Explicit option subtrees retain stable IDs and support native grouping
# and multiple selection. Legacy list mode remains byte-compatible.
proc ::ide::designer_web::choice_selection {byid children select} {
    set props [dict get $byid $select properties]
    set kids [get $children $select]
    if {[dict exists $props items]} {
        if {[llength $kids]} {error "Select $select cannot mix items and explicit options"}
        return {}
    }
    if {[dict exists $props value]} {error "Select $select uses optionselected with explicit options"}
    set entries {}; set groupLabels {}
    foreach child $kids {
        set node [dict get $byid $child]; set p [dict get $node properties]
        if {[dict get $node type] eq "optgroup"} {
            set label [get $p text]
            if {[string trim $label] eq {} || [string length $label]>120 ||
                [regexp {[\x00-\x1f\x7f]} $label] || $label in $groupLabels} {
                error "Optgroup $child requires a unique nonblank single-line label"
            }
            lappend groupLabels $label
            set options [get $children $child]
            if {![llength $options]} {error "Optgroup $child requires options"}
            foreach option $options {lappend entries [list $option [get $p visible 1] [get $p enabled 1]]}
        } else {
            lappend entries [list $child 1 1]
        }
    }
    if {![llength $entries] || [llength $entries]>32} {error "Select $select requires 1 to 32 explicit options"}
    set values {}; set selected {}; set firstVisible {}; set firstEnabled {}
    foreach entry $entries {
        lassign $entry id groupVisible groupEnabled
        set p [dict get $byid $id properties]
        set text [get $p text]; set value [get $p value $text]
        if {[string trim $text] eq {} || [string length $text]>120 || [string length $value]>120 ||
            [regexp {[\x00-\x1f\x7f]} $text] || [regexp {[\x00-\x1f\x7f]} $value] ||
            $value in $values} {error "Option $id requires a nonblank single-line label and unique literal value"}
        lappend values $value
        set visible [expr {$groupVisible && [get $p visible 1]}]
        if {$visible && $firstVisible eq {}} {set firstVisible $id}
        if {$visible && $groupEnabled && [get $p enabled 1] && $firstEnabled eq {}} {set firstEnabled $id}
        if {[get $p optionselected 0]} {
            if {!$visible} {error "Option $id cannot be initially selected while hidden"}
            lappend selected $id
        }
    }
    if {$firstVisible eq {}} {error "Select $select requires one visible option"}
    if {![get $props multiple 0]} {
        if {[llength $selected]>1} {error "Select $select permits only one initial selection"}
        if {![llength $selected]} {
            set selected [list [expr {$firstEnabled eq {} ? $firstVisible : $firstEnabled}]]
        }
    }
    return $selected
}
# Datalists are static suggestions, not selection widgets. Their
# options are local literal data and never impose a selected value.
proc ::ide::designer_web::validate_datalist {byid children datalist} {
    set kids [get $children $datalist]
    if {![llength $kids] || [llength $kids]>32} {
        error "Datalist $datalist requires 1 to 32 explicit options"
    }
    set values {}; set available 0
    foreach id $kids {
        set p [dict get $byid $id properties]
        set text [get $p text]; set value [get $p value $text]
        if {[string trim $text] eq {} || [string trim $value] eq {} ||
            [string length $text]>120 || [string length $value]>120 ||
            [regexp {[\x00-\x1f\x7f]} $text] || [regexp {[\x00-\x1f\x7f]} $value] ||
            $value in $values || [dict exists $p optionselected]} {
            error "Suggestion $id requires a nonblank single-line label and unique nonempty value, without selected state"
        }
        lappend values $value
        if {[get $p visible 1] && [get $p enabled 1]} {incr available}
    }
    if {!$available} {error "Datalist $datalist requires one available suggestion"}
}
# Validate actual exported table geometry, independently for each table.
# Hidden rows/cells do not occupy native slots. Preserve legacy tables
# without explicit spans, including ragged rows, exactly as they were.
proc ::ide::designer_web::validate_table_spans {byid children hidden table} {
    set rows {}; set hasSpans 0
    foreach row [get $children $table] {
        if {[dict get $byid $row type] ne "row" || [dict exists $hidden $row]} {continue}
        lappend rows $row
        foreach cell [get $children $row] {
            if {[dict exists $hidden $cell]} {continue}
            set p [dict get $byid $cell properties]
            if {[dict exists $p cellcolspan] || [dict exists $p cellrowspan]} {set hasSpans 1}
        }
    }
    if {!$hasSpans} {return}
    set occupied {}; set r 0; set height [llength $rows]
    foreach row $rows {
        set c 0
        foreach cell [get $children $row] {
            if {[dict exists $hidden $cell]} {continue}
            while {[dict exists $occupied [list $r $c]]} {incr c}
            set p [dict get $byid $cell properties]
            set cols [get $p cellcolspan 1]; set rowspan [get $p cellrowspan 1]
            if {$c+$cols>32 || $r+$rowspan>$height} {
                error "Table cell $cell span exceeds visible rows or 32 columns"
            }
            for {set y $r} {$y<$r+$rowspan} {incr y} {
                for {set x $c} {$x<$c+$cols} {incr x} {
                    set slot [list $y $x]
                    if {[dict exists $occupied $slot]} {
                        error "Table cell $cell span overlaps another cell"
                    }
                    dict set occupied $slot $cell
                }
            }
            incr c $cols
        }
        incr r
    }
}
proc ::ide::designer_web::plan {model} {
    set model [::ide::designer::normalize $model]
    if {[dict get $model target] ne "web"} {error "Web adapter requires a web design"}
    set byid {}; set children {}; set forms {}; set legends {}; set radios {}; set hidden {}; set firstHeading {}; set mains 0; set language en
    set ignored [expr {[dict size [dict get $model resources]]+[dict size [dict get $model metadata]]}]
    foreach node [dict get $model nodes] {
        set id [dict get $node id]; set type [dict get $node type]; set parent [dict get $node parent]
        set props [dict get $node properties]; set layout [dict get $node layout]
        if {$type eq "input" && [regexp {[\r\n]} [get $props value]]} {error "Single-line input $id cannot contain line breaks"}
        dict set byid $id $node
        if {![get $props visible 1] || [dict exists $hidden $parent]} {dict set hidden $id 1}
        if {$type eq "heading" && $firstHeading eq {} && ![dict exists $hidden $id]} {set firstHeading $id}
        if {$parent ne {}} {
            set pt [dict get $byid $parent type]
            if {($pt eq "list" && $type ne "item") || ($type eq "item" && $pt ne "list") ||
                ($pt eq "table" && $type ni {caption row}) || ($type in {row caption} && $pt ne "table") ||
                ($pt eq "row" && $type ni {cell headercell}) || ($type in {cell headercell} && $pt ne "row") ||
                ($pt eq "select" && $type ni {option optgroup}) || ($type eq "optgroup" && $pt ne "select") ||
                ($pt in {optgroup datalist} && $type ne "option") || ($type eq "option" && $pt ni {select optgroup datalist})} {
                error "Invalid web list/table/select structure at $id"
            }
            # A legend is a direct first child only; it is a leaf in the
            # catalog, so no control can use the HTML disabled-fieldset
            # exception for descendants of the first legend.
            if {$type eq "legend"} {
                if {$pt ne "fieldset" || [dict exists $children $parent]} {
                    error "Legend $id must be the first direct child of a fieldset"
                }
                dict set legends $parent $id
            }
            if {$type eq "summary"} {
                if {$pt ne "details" || [dict exists $children $parent]} {
                    error "Summary $id must be the first direct child of a disclosure"
                }
                set label [get $props text]
                if {![get $props visible 1] || [string trim $label] eq {} ||
                    [string length $label]>120 || [regexp {[\x00-\x1f\x7f]} $label]} {
                    error "Summary $id requires a visible nonblank single-line label"
                }
            }
            if {$type eq "caption" && [dict exists $children $parent]} {
                error "Caption $id must be the first direct child of a table"
            }
            dict lappend children $parent $id
            set owner [get $forms $parent]
            if {$owner ne {} && $type eq "form"} {error "Nested web forms are not supported"}
            if {$type eq "form"} {set owner $id}
            if {$owner ne {}} {dict set forms $id $owner}
        }
        # Native radios group by name and form owner, not visual container.
        # Validate even hidden members so editing visibility cannot silently
        # change which value wins. Use a Tcl list as a collision-free key.
        if {$type eq "input" && [get $props inputtype text] eq "radio"} {
            set name [get $props name]; set value [get $props value]
            if {[string trim $name] eq {} || [string trim $value] eq {} || [regexp {[\x00-\x1f\x7f]} $name]} {
                error "Radio $id requires an explicit nonempty name and value"
            }
            set key [list [get $forms $id] $name]
            if {[dict exists $radios $key values $value]} {error "Duplicate radio value at $id"}
            dict set radios $key values $value 1
            if {[get $props checked 0]} {
                if {[dict exists $radios $key checked] || ![get $props visible 1]} {error "Radio group has a duplicate or hidden initial selection at $id"}
                dict set radios $key checked $id
            }
        }
        if {$type eq "main" && [incr mains]>1} {error "Only one main landmark is supported"}
        if {[dict exists $layout manager] && $type ni {document header nav main section article footer div form fieldset}} {
            error "Layout manager requires a flow container at $id"
        }
        foreach key [dict keys $layout] {
            if {$key ni {manager width height padx pady webcolumns webgap webalign webdirection webjustify}} {incr ignored}
            if {$key in {width height padx pady} && [dict get $layout $key]>4096} {error "Web dimension exceeds 4096 pixels at $id"}
            if {$key in {padx pady} && [dict get $layout $key]>64} {error "Web padding exceeds 64 pixels at $id"}
        }
        foreach key [dict keys $props] {
            if {$key in {width height} && [dict get $props $key]>4096} {error "Web dimension exceeds 4096 pixels at $id"}
            if {$key in {visible enabled width height title} ||
                ($key eq "text" && $type in {label legend summary button heading text image link input textarea select option optgroup progress meter output item cell caption headercell}) ||
                ($key eq "value" && $type in {input textarea select option progress meter output}) ||
                ($key in {multiple selectrows} && $type eq "select") ||
                ($key eq "optionselected" && $type eq "option") ||
                ($key eq "suggestions" && $type eq "input") ||
                ($key eq "buttonmode" && $type eq "button") ||
                ($key eq "outputfor" && $type eq "output") ||
                ($key in {listmode listnumbering liststart listreversed} && $type eq "list") ||
                ($key eq "itemordinal" && $type eq "item") ||
                ($key in {cellcolspan cellrowspan} && $type in {cell headercell}) ||
                ($key in {temporalmin temporalmax} && $type eq "input" && [get $props inputtype] in {date time month week datetime-local}) ||
                ($key eq "expanded" && $type eq "details") ||
                ($key eq "placeholder" && $type in {input textarea}) ||
                ($key eq "items" && $type eq "select") ||
                ($key eq "headinglevel" && $type eq "heading") ||
                ($key eq "describedby" && $type in {input textarea select button progress meter output}) ||
                ($key eq "maximum" && $type in {progress meter}) ||
                ($key in {minimum meterlow meterhigh meteroptimum} && $type eq "meter") ||
                ($key in {minlength maxlength} && $type in {input textarea}) ||
                ($key eq "headerscope" && $type eq "headercell") ||
                ($key in {inputtype checked} && $type eq "input") ||
                ($key in {minimum maximum increment} && $type eq "input" && [get $props inputtype] in {number range}) ||
                ($key eq "readonly" && $type in {input textarea}) ||
                ($key in {textrows textcolumns} && $type eq "textarea") ||
                ($key eq "required" && $type in {input textarea select}) ||
                ($key eq "name" && $type in {input textarea select label output})} {continue}
            incr ignored
        }
        foreach key {events metadata} {incr ignored [dict size [dict get $node $key]]}
        if {$type eq "document" && [dict exists $node metadata language]} {
            set language [dict get $node metadata language]
            if {![regexp {^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,3}$} $language]} {error "Invalid document language"}
            incr ignored -1
        }
    }
    # Validate option structures only after all children are known.
    set selections {}
    dict for {id node} $byid {
        if {[dict get $node type] eq "details"} {
            set kids [get $children $id]
            if {![llength $kids] || [dict get $byid [lindex $kids 0] type] ne "summary"} {
                error "Disclosure $id requires a first direct summary"
            }
        }
        if {[dict get $node type] eq "table"} {validate_table_spans $byid $children $hidden $id}
        if {[dict get $node type] eq "datalist"} {validate_datalist $byid $children $id}
        if {[dict get $node type] eq "select"} {
            foreach chosen [choice_selection $byid $children $id] {dict set selections $chosen 1}
        }
    }
    # Label associations refer to stable IDs, never HTML supplied by the user.
    dict for {id node} $byid {
        set props [dict get $node properties]
        set type [dict get $node type]
        if {$type eq "button" && [get $props buttonmode button] eq "reset" && [get $forms $id] eq {}} {
            error "Reset button $id requires an enclosing form"
        }
        if {$type eq "output" && [dict exists $props outputfor]} {
            set owner [get $forms $id]
            foreach ref [dict get $props outputfor] {
                if {![dict exists $byid $ref] || [dict get $byid $ref type] ni {input textarea select} ||
                    [get $forms $ref] ne $owner ||
                    ($owner eq {} && [dict get $byid $ref parent] ne [dict get $node parent]) ||
                    ([dict exists $hidden $ref] && ![dict exists $hidden $id])} {
                    error "Output $id must reference visible controls in its form or sibling controls outside forms"
                }
            }
        }
        # Descriptions reference an ordinary, nonblank sibling paragraph,
        # not arbitrary strings or external IDs. Validate all references,
        # including hidden controls; visible controls need visible help.
        # A native list reference must match a sibling datalist, not an
        # arbitrary HTML ID. Multiple local inputs may share the same list.
        if {[dict exists $props suggestions]} {
            set ref [dict get $props suggestions]
            if {![dict exists $byid $ref] || [dict get $byid $ref type] ne "datalist" ||
                [dict get $byid $ref parent] ne [dict get $node parent] ||
                (![get [dict get $byid $ref properties] visible 1] && [get $props visible 1]) ||
                ![get [dict get $byid $ref properties] enabled 1]} {
                error "Suggestions of $id must name a visible enabled sibling datalist"
            }
            # A color input's suggestions are a literal palette of
            # canonical opaque sRGB values, even for hidden options.
            if {[get $props inputtype] eq "color"} {
                foreach option [get $children $ref] {
                    set op [dict get $byid $option properties]
                    ::ide::designer::web_color_value [get $op value [get $op text]]
                }
            }
        }
        if {[dict exists $props describedby]} {
            set ref [dict get $props describedby]
            if {![dict exists $byid $ref] || [dict get $byid $ref type] ne "text" ||
                [dict get $byid $ref parent] ne [dict get $node parent] ||
                [string trim [get [dict get $byid $ref properties] text]] eq {} ||
                (![get [dict get $byid $ref properties] visible 1] && [get $props visible 1])} {
                error "Description of $id must name a nonblank visible sibling text"
            }
        }
        if {[dict get $node type] ne "label" || ![dict exists $props name]} {continue}
        set ref [dict get $props name]
            if {![dict exists $byid $ref] || [dict get $byid $ref type] ni {input textarea select progress meter output} ||
            [dict get $byid $ref parent] ne [dict get $node parent] ||
            (![get [dict get $byid $ref properties] visible 1] && [get $props visible 1])} {
            error "Label $id must name a visible sibling labelable web control"
        }
    }
    return [dict create root [dict get $model root] byid $byid children $children legends $legends selections $selections ignored $ignored language $language firstHeading $firstHeading]
}
proc ::ide::designer_web::attrs {node disabled} {
    set props [dict get $node properties]; set layout [dict get $node layout]
    set id [dict get $node id]; set type [dict get $node type]
    set result " id=\"ide-[escape $id]\""
    set classes {}
    if {$type in {document header nav main section article footer div form fieldset}} {
        lappend classes "ide-[get $layout manager flow]"
        if {[dict exists $layout webcolumns]} {lappend classes ide-grid-fixed}
        if {[get $layout webdirection] eq "column"} {lappend classes ide-flex-column}
    }
    if {$type eq "image"} {lappend classes ide-image}
    if {[llength $classes]} {append result " class=\"[join $classes { }]\""}
    set styles {}
    foreach {key css} {width max-width height min-height padx padding-inline pady padding-block} {
        if {[dict exists $layout $key]} {set n [dict get $layout $key]
        } elseif {[dict exists $props $key]} {set n [dict get $props $key]
        } else {continue}
        if {$key eq "width"} {lappend styles "max-width:min(100%,${n}px)"} else {lappend styles "$css:${n}px"}
    }
    if {[dict exists $layout webcolumns]} {
        lappend styles "--ide-column-count:[dict get $layout webcolumns]"
    }
    if {[dict exists $layout webgap]} {lappend styles "gap:[dict get $layout webgap]px"}
    if {[dict exists $layout webalign]} {
        set align [dict get $layout webalign]
        if {[get $layout manager] eq "flex" && $align in {start end}} {set align "flex-$align"}
        lappend styles "align-items:$align"
    }
    if {[dict exists $layout webjustify]} {
        set justify [dict get {start flex-start center center end flex-end between space-between around space-around evenly space-evenly} [dict get $layout webjustify]]
        lappend styles "justify-content:$justify"
    }
    if {[llength $styles]} {append result " style=\"[join $styles {; }]\""}
    if {$type ne "document" && [dict exists $props title]} {append result " title=\"[escape [dict get $props title]]\""}
    if {[dict exists $props describedby]} {
        append result " aria-describedby=\"ide-[escape [dict get $props describedby]]\""
    }
    # Disclosures are native local toggles. Keep their accessibility
    # state truthful even when the contained form controls are disabled.
    if {$disabled && $type ni {details summary progress meter}} {
        if {$type in {button input textarea select fieldset option optgroup}} {append result " disabled"} else {append result " aria-disabled=\"true\""}
    }
    return $result
}
# Native labelable controls rely on a genuine visible, nonblank label
# where supplied. Otherwise their adapters emit a literal name fallback.
proc ::ide::designer_web::has_label {plan node} {
    set id [dict get $node id]
    foreach sibling [get [dict get $plan children] [dict get $node parent]] {
        set s [dict get $plan byid $sibling]
        if {[dict get $s type] eq "label" && [get [dict get $s properties] visible 1] &&
            [get [dict get $s properties] name] eq $id &&
            [string trim [get [dict get $s properties] text]] ne {}} {return 1}
    }
    return 0
}
proc ::ide::designer_web::render {plan id depth disabled} {
    set node [dict get $plan byid $id]; set type [dict get $node type]; set props [dict get $node properties]
    set visible [get $props visible 1]
    if {!$visible} {return {}}
    set disabled [expr {$disabled || ![get $props enabled 1] || $type eq "link"}]
    set a [attrs $node $disabled]; set indent [string repeat {  } $depth]
    set text [escape [get $props text {}]]
    if {$type in {cell headercell}} {
        foreach {key attr} {cellcolspan colspan cellrowspan rowspan} {
            if {[dict exists $props $key]} {append a " $attr=\"[dict get $props $key]\""}
        }
    }
    switch -- $type {
        document {set tag body; set text {}}
        list {
            set text {}; set tag ul
            if {[get $props listmode unordered] eq "ordered"} {
                set tag ol
                if {[dict exists $props listnumbering]} {
                    set numbering [dict get {decimal 1 upper-alpha A lower-alpha a upper-roman I lower-roman i} [dict get $props listnumbering]]
                    append a " type=\"$numbering\""
                }
                if {[dict exists $props liststart]} {append a " start=\"[dict get $props liststart]\""}
                if {[get $props listreversed 0]} {append a { reversed}}
            }
        }
        item {
            set tag li
            if {[dict exists $props itemordinal]} {append a " value=\"[dict get $props itemordinal]\""}
        }
        row {set tag tr; set text {}}
        cell {set tag td}
        caption {set tag caption}
        optgroup {
            set tag optgroup
            append a " label=\"$text\""
            set text {}
        }
        option {
            set tag option
            append a " value=\"[escape [get $props value [get $props text]]]\""
            if {[dict exists $plan selections $id]} {append a { selected}}
        }
        headercell {set tag th; append a " scope=\"[get $props headerscope col]\""}
        heading {set tag h[get $props headinglevel [expr {$id eq [dict get $plan firstHeading] ? 1 : 2}]]}
        text {set tag p}
        image {
            set label [escape [get $props text [get $props title {Image placeholder}]]]
            if {$label eq {}} {set label {Image placeholder}}
            return "$indent<span$a role=\"img\" aria-label=\"$label\">$label</span>\n"
        }
        link {set tag a}
        details {
            set tag details; set text {}
            if {[get $props expanded 0]} {append a { open}}
        }
        summary {set tag summary}
        legend {set tag legend}
        fieldset {
            set tag fieldset; set text {}
            set legend [get [dict get $plan legends] $id]
            # HTML names a fieldset through its first legend. If absent,
            # blank or individually hidden, supply a literal group name.
            set named 0
            if {$legend ne {}} {
                set lp [dict get $plan byid $legend properties]
                set named [expr {[get $lp visible 1] && [string trim [get $lp text]] ne {}}]
            }
            if {!$named} {
                set label [get $props title $id]
                if {[string trim $label] eq {}} {set label $id}
                append a " aria-label=\"[escape $label]\""
            }
        }
        button {
            set tag button; append a " type=\"[get $props buttonmode button]\""
            if {[string trim [get $props text]] eq {}} {
                set label [get $props title $id]
                if {[string trim $label] eq {}} {set label $id}
                append a " aria-label=\"[escape $label]\""
            }
        }
        label {
            if {[dict exists $props name]} {
                set tag label; append a " for=\"ide-[escape [dict get $props name]]\""
            } else {set tag span}
        }
        progress - meter {
            set tag $type
            set nums [::ide::designer::web_indicator $type $props]
            dict for {key n} $nums {append a " $key=\"$n\""}
            set associated [has_label $plan $node]
            if {!$associated} {
                set label [get $props text [get $props title $id]]
                if {[string trim $label] eq {}} {set label $id}
                append a " aria-label=\"[escape $label]\""
            }
        }
        output {
            set tag output
            set name [get $props name $id]
            if {![has_label $plan $node]} {
                set label [get $props text [get $props title $name]]
                if {[string trim $label] eq {}} {set label $id}
                append a " aria-label=\"[escape $label]\""
            }
            append a " name=\"[escape $name]\""
            if {[dict exists $props outputfor]} {
                set refs {}
                foreach ref [dict get $props outputfor] {lappend refs "ide-[escape $ref]"}
                append a " for=\"[join $refs { }]\""
            }
            set text [escape [get $props value {}]]
        }
        input - textarea - select {
            set tag $type
            set name [get $props name $id]
            set label [get $props text [get $props title $name]]
            if {[string trim $label] eq {}} {set label $id}
            # A real associated label supplies the accessible name. Otherwise
            # supply a literal label instead of relying on the placeholder.
            set associated [has_label $plan $node]
            if {!$associated} {append a " aria-label=\"[escape $label]\""}
            append a " name=\"[escape $name]\""
            if {[get $props required 0]} {append a { required}}
            if {[get $props readonly 0]} {append a { readonly}}
            if {[dict exists $props placeholder]} {append a " placeholder=\"[escape [dict get $props placeholder]]\""}
            foreach key {minlength maxlength} {
                if {[dict exists $props $key]} {append a " $key=\"[dict get $props $key]\""}
            }
            set text [escape [get $props value {}]]
            if {$type eq "input"} {
                set inputtype [get $props inputtype text]
                if {[dict exists $props suggestions]} {
                    append a " list=\"ide-[escape [dict get $props suggestions]]\""
                }
                if {$inputtype in {checkbox radio} && [get $props checked 0]} {append a { checked}}
                if {$inputtype eq "checkbox" && ![dict exists $props value]} {set text on}
                if {$inputtype in {number range}} {
                    set numeric [::ide::designer::web_numeric $props]
                    foreach key {min max step} {
                        append a " $key=\"[dict get $numeric $key]\""
                    }
                    set text [dict get $numeric value]
                }
                if {$inputtype in {date time month week datetime-local}} {
                    set temporal [::ide::designer::web_temporal $inputtype $props]
                    foreach key {min max} {
                        if {[dict exists $temporal $key]} {
                            append a " $key=\"[dict get $temporal $key]\""
                        }
                    }
                    set text [dict get $temporal value]
                }
                if {$inputtype eq "color"} {set text [::ide::designer::web_color $props]}
                return "$indent<input$a type=\"$inputtype\" value=\"$text\">\n"
            }
            if {$type eq "textarea"} {
                foreach {key attr} {textrows rows textcolumns cols} {
                    if {[dict exists $props $key]} {append a " $attr=\"[dict get $props $key]\""}
                }
            }
            if {$type eq "select"} {
                if {[get $props multiple 0]} {append a { multiple}}
                if {[dict exists $props selectrows]} {append a " size=\"[dict get $props selectrows]\""}
                set result "$indent<select$a>\n"
                if {![dict exists $props items]} {
                    foreach child [get [dict get $plan children] $id] {
                        append result [render $plan $child [expr {$depth+1}] $disabled]
                    }
                    append result "$indent</select>\n"
                    return $result
                }
                set choice [::ide::designer::choices $props]
                set i 0
                foreach item [dict get $choice items] {
                    set literal [escape $item]
                    set selected [expr {$i == [dict get $choice selected] ? " selected" : ""}]
                    append result "$indent  <option value=\"$literal\"$selected>$literal</option>\n"
                    incr i
                }
                append result "$indent</select>\n"
                return $result
            }
        }
        default {set tag $type; set text {}}
    }
    set kids [get [dict get $plan children] $id]
    if {![llength $kids]} {
        if {$type eq "textarea"} {return "$indent<$tag$a>\n$text</$tag>\n"}
        return "$indent<$tag$a>$text</$tag>\n"
    }
    set result "$indent<$tag$a>$text\n"
    if {$type eq "table"} {
        # Caption is a direct child, outside tbody. Do not emit an empty
        # row group when the table contains only a caption.
        if {[dict get $plan byid [lindex $kids 0] type] eq "caption"} {
            append result [render $plan [lindex $kids 0] [expr {$depth+1}] $disabled]
            set kids [lrange $kids 1 end]
        }
        if {[llength $kids]} {
            append result "$indent  <tbody>\n"
            foreach child $kids {append result [render $plan $child [expr {$depth+2}] $disabled]}
            append result "$indent  </tbody>\n"
        }
    } else {
        foreach child $kids {append result [render $plan $child [expr {$depth+1}] $disabled]}
    }
    append result "$indent</$tag>\n"
    return $result
}
proc ::ide::designer_web::html {model} {
    variable css
    set plan [plan $model]; set root [dict get $plan root]; set node [dict get $plan byid $root]
    set title [escape [get [dict get $node properties] title {Web form}]]
    set html "<!doctype html>\n<html lang=\"[dict get $plan language]\">\n"
    append html {<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; form-action 'none'; base-uri 'none'">
}
    append html "<title>$title</title>\n<style>$css</style>\n</head>\n"
    set body [render $plan $root 0 0]
    if {$body eq {}} {set body "<body></body>\n"}
    append html $body "</html>\n"
    if {[string length [encoding convertto utf-8 $html]]>2097152} {error "Generated HTML exceeds limit"}
    return $html
}
proc ::ide::designer_web::write {model path {previous {}}} {
    return [::ide::designer_tk_export::write_output $path .html [encoding convertto utf-8 [html $model]] $previous]
}
