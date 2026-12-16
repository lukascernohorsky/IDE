# SPDX-License-Identifier: Apache-2.0
proc check {condition} {
    if {![uplevel 1 [list expr $condition]]} {error "Editor assertion failed: $condition"}
}
set ch [file tempfile tmp]
close $ch
file delete $tmp
file mkdir $tmp
# Deterministic responses; never use the runner's real files or dialogs.
rename tk_messageBox original_messageBox
proc tk_messageBox {args} {
    if {[dict exists $args -type]} {return $::answer}
    set ::last_error [dict get $args -message]
    return ok
}
rename tk_getSaveFile original_getSaveFile
proc tk_getSaveFile {args} {return $::destination}
try {
    set a [::ide::ui::active]
    set w [::ide::ui::widget]
    check {[winfo exists $w]}
    $w insert 1.0 "int main(void) {}"
    set b [::ide::ui::new]
    $b.text insert 1.0 other
    update
    check {[llength [.editor tabs]] == 2}
    check {[$a.text get 1.0 end-1c] eq "int main(void) {}"}
    check {[$b.text get 1.0 end-1c] eq "other"}
    $b.text edit separator
    $b.text insert end more
    $b.text edit undo
    check {[$b.text get 1.0 end-1c] eq "other"}
    check {[$a.text edit modified]}
    .editor select $a
    update
    check {[::ide::ui::widget] eq "${a}.text"}
    check {[string match "*Untitled - IDE" [wm title .]]}
    check {[string index [.editor tab $a -text] 0] eq "*"}
    set destination [file join $tmp a.txt]
    check {[::ide::ui::save]}
    check {![$a.text edit modified] && [$b.text edit modified]}
    set n [llength [.editor tabs]]
    check {[::ide::ui::open_file $destination] eq $a}
    check {[llength [.editor tabs]] == $n}
    check {![::ide::ui::save 1 $b]}
    check {[string match "*already open*" $last_error]}
    check {[$b.text edit modified]}
    set p [file join $tmp b.txt]
    ::ide::document::save $p "one\n" "\r\n" 1
    set c [::ide::ui::open_file $p]
    $c.text insert 1.0 "two\n"
    check {[::ide::ui::save]}
    set doc [::ide::document::read $p]
    check {[dict get $doc text] eq "two\none\n"}
    check {[dict get $doc eol] eq "\r\n" && [dict get $doc bom]}
    ::ide::document::save $p external "\n" 0
    $c.text insert end changed
    check {![::ide::ui::save]}
    check {[dict get [::ide::document::read $p] text] eq "external"}
    check {[$c.text edit modified]}
    set answer cancel
    check {![::ide::ui::close $b]}
    check {![::ide::ui::quit]}
    check {[llength [.editor tabs]] == 3}
    set answer yes
    set destination {}
    check {![::ide::ui::close $b]}
    set destination [file join $tmp saved.txt]
    check {[::ide::ui::close $b]}
    check {[dict get [::ide::document::read $destination] text] eq "other"}
    set answer no
    check {[::ide::ui::close $c]}
    check {[::ide::ui::close $a]}
    check {[llength [.editor tabs]] == 1}
    check {![[::ide::ui::widget] edit modified]}
    # C02: explicit folder selection, lazy directory loading and safe activation.
    set folder [file join $tmp {tree space}]
    file mkdir [file join $folder nested]
    set source [file join $folder {a [literal].txt}]
    ::ide::document::save $source hello "\n" 0
    ::ide::document::save [file join $folder nested child.txt] child "\n" 0
    ::ide::document::save [file join $folder .hidden] hidden "\n" 0
    check {[::ide::files::set_root $folder]}
    set tree .files.tree
    set root [lindex [$tree children {}] 0]
    set entries [$tree children $root]
    check {[llength $entries] == 3}
    set dir [lindex $entries 0]
    check {[$tree item $dir -text] eq "nested"}
    set dummy [lindex [$tree children $dir] 0]
    check {![dict exists $::ide::files::paths $dummy]}
    ::ide::files::activate $dir
    set child [lindex [$tree children $dir] 0]
    check {[$tree item $child -text] eq "child.txt"}
    set tab [::ide::files::activate $child]
    check {[$tab.text get 1.0 end-1c] eq "child"}
    set n [llength [.editor tabs]]
    check {[::ide::files::activate $child] eq $tab}
    check {[llength [.editor tabs]] == $n}
    set found {}
    foreach item $entries {
        if {[$tree item $item -text] eq {a [literal].txt}} {set found $item}
    }
    check {$found ne {}}
    set tab [::ide::files::activate $found]
    check {[$tab.text get 1.0 end-1c] eq "hello"}
    file delete -- $source
    ::ide::files::refresh
    set root [lindex [$tree children {}] 0]
    check {[llength [$tree children $root]] == 2}
    check {[$tab.text get 1.0 end-1c] eq "hello"}
} finally {
    rename tk_messageBox {}
    rename original_messageBox tk_messageBox
    rename tk_getSaveFile {}
    rename original_getSaveFile tk_getSaveFile
    file delete -force -- $tmp
}
after 0 {destroy .}
