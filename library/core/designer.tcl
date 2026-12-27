# SPDX-License-Identifier: Apache-2.0
# Internal, non-executable form data. This is not the eventual .ideui JSON.
namespace eval ::ide::designer {
    variable maxBytes 1048576
    variable maxNodes 512
    variable maxDepth 64
    variable catalogs [dict create \
        gui {window frame notebook paned label button entry checkbutton radiobutton text listbox combobox treeview canvas scrollbar} \
        tui {screen panel form label button entry checkbox radio list table menu progress status} \
        web {document header nav main section article footer div form label button input textarea list item heading text image link table row cell}]
    variable containers [dict create \
        gui {window frame notebook paned} \
        tui {screen panel form} \
        web {document header nav main section article footer div form list item table row cell}]
    variable roots [dict create gui window tui screen web document]
    variable properties [dict create text string title string value string placeholder string name string enabled bool visible bool width uint height uint]
    variable layoutKinds [dict create gui {grid pack place} tui {cells} web {flow flex grid}]
    variable layoutFields [dict create manager manager row uint column uint rowspan positive colspan positive padx uint pady uint x uint y uint width uint height uint weight uint]
}
proc ::ide::designer::fail {message} {return -code error "invalid designer model: $message"}
proc ::ide::designer::literal {v {limit 4096}} {
    if {[string bytelength $v] > $limit || [string first "\x00" $v] >= 0} {fail "literal size or NUL"}
    return $v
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
proc ::ide::designer::node {value target} {
    variable catalogs; variable properties; variable layoutFields
    set fields {id type parent properties layout events metadata}
    set n [pairs $value $fields $fields]
    set id [identifier [dict get $n id]]; set type [dict get $n type]
    if {$type ni [dict get $catalogs $target]} {fail "unsupported widget type"}
    set parent [dict get $n parent]; if {$parent ne {}} {identifier $parent}
    return [dict create id $id type $type parent $parent \
        properties [normalize_map [dict get $n properties] $properties $target] \
        layout [normalize_map [dict get $n layout] $layoutFields $target] \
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
proc ::ide::designer::move {model id parent {rank end}} {
    set model [normalize $model]; if {$id eq [dict get $model root]} {fail "cannot move root"}
    set nodes [dict get $model nodes]; set i [find $nodes $id]; set item [lindex $nodes $i]
    dict set item parent $parent; set nodes [lreplace $nodes $i $i]
    dict set model nodes [insert_child $nodes $item $rank]; return [normalize $model]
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
