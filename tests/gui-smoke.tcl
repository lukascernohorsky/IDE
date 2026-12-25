# SPDX-License-Identifier: Apache-2.0
proc ::bgerror {message} { puts stderr "GUI background error: $message"; exit 1 }
after 90000 {puts stderr "GUI test watchdog expired"; exit 1}
if {[lrange [split [info patchlevel] .] 0 1] ne [lrange [split [package provide Tk] .] 0 1]} {error "Tcl/Tk runtime major/minor mismatch"}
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
    if {!$::ide::ai_enabled} {
        check {[llength [info commands ::ide::chat::open]] == 0}
        check {[llength [info commands ::ide::ai_config::path]] == 0}
    }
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
    # C03-C06: project selection, syntax tags, search and recovery integration.
    set project [file join $folder project.ideproject]
    ::ide::project::create $project Demo
    check {[::ide::project_ui::open $project]}
    check {[dict get $::ide::project::current name] eq "Demo"}
    check {[winfo exists $tab.text]}
    set cfile [file join $folder demo.c]
    ::ide::document::save $cfile {int count = 1;} "\n" 0
    set ctab [::ide::ui::open_file $cfile]
    ::ide::syntax_ui::refresh $ctab
    check {[llength [$ctab.text tag ranges ide-keyword]] == 2}
    ::ide::search_ui::open
    set ::ide::search_ui::needle count
    ::ide::search_ui::run
    check {[.search.results size] == 1}
    .search.results selection set 0
    set ::ide::search_ui::replacement total
    set answer yes
    ::ide::search_ui::replace
    check {[$ctab.text edit modified]}
    check {[$ctab.text get 1.0 end-1c] eq "int total = 1;"}
    check {[dict get [::ide::document::read $cfile] text] eq "int count = 1;"}
    set data [::ide::recovery_ui::snapshot]
    set recfile [file join $tmp copy.iderecovery]
    ::ide::recovery::create $recfile $data
    check {[::ide::recovery::load $recfile] eq $data}
    ::ide::tasks_ui::open
    check {[winfo exists .buildoutput.text]}
    ::ide::terminal::open
    check {[winfo exists .terminal.output]}
    ::ide::project_ui::close
    check {$::ide::project::current eq {}}
    check {[winfo exists $ctab.text]}
} finally {
    rename tk_messageBox {}
    rename original_messageBox tk_messageBox
    rename tk_getSaveFile {}
    rename original_getSaveFile tk_getSaveFile
    file delete -force -- $tmp
}
after 0 {destroy .}
