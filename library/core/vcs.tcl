# SPDX-License-Identifier: Apache-2.0
# Local VCS interface. All subprocesses use the existing native argv channel.
namespace eval ::ide::vcs {
    variable serial 0
    variable requests {}
}

# Discover without invoking repository code. BitKeeper is first when both exist.
proc ::ide::vcs::discover {folder} {
    if {$folder eq {} || [file pathtype $folder] ne "absolute" || ![file isdirectory $folder]} {
        error "Select a local project folder first"
    }
    set root [file normalize $folder]
    while 1 {
        set types {}
        foreach {kind marker} {bk BitKeeper git .git} {
            set state [::ide::project::repository_marker $root $marker]
            if {$state eq "directory"} {lappend types $kind}
            if {$state ni {directory absent}} {error "Unsupported repository metadata: $marker ($state)"}
        }
        if {[llength $types]} {return [dict create root $root types $types]}
        set parent [file dirname $root]
        if {$parent eq $root} {error "No local Git or BitKeeper repository found"}
        set root $parent
    }
}
proc ::ide::vcs::trusted_dirs {root} {
    if {![info exists ::env(PATH)]} {return {}}
    set sep [expr {$::tcl_platform(platform) eq "windows" ? ";" : ":"}]
    set dirs {}
    foreach dir [split $::env(PATH) $sep] {
        if {[file pathtype $dir] ne "absolute" || [catch {file dirname [file normalize [file join $dir __ide_path_probe__]]} dir]} continue
        set a $root; set b $dir
        if {$sep eq ";"} {set a [string tolower $a]; set b [string tolower $b]}
        if {$a eq $b || [llength [::ide::project::relative_components $a $b]]} continue
        lappend dirs $dir
    }
    return $dirs
}
proc ::ide::vcs::tool {kind root} {
    if {$kind ni {git bk}} {error "Unknown VCS"}
    set name $kind
    if {$::tcl_platform(platform) eq "windows"} {append name .exe}
    foreach dir [trusted_dirs $root] {
        set p [file join $dir $name]
        if {![file isfile $p] || ![file executable $p]} continue
        # Follow a normal installed symlink (bk packaging uses one) but
        # never accept a final executable pointing back into the workspace.
        set real $p
        for {set n 0} {$n<16} {incr n} {
            if {[catch {file lstat $real st}] || $st(type) ne "link"} break
            set target [file readlink $real]
            if {[file pathtype $target] ne "absolute"} {set target [file join [file dirname $real] $target]}
            set real [file normalize $target]
        }
        set a $root; set b $real
        if {$::tcl_platform(platform) eq "windows"} {set a [string tolower $a]; set b [string tolower $b]}
        if {$a eq $b || [llength [::ide::project::relative_components $a $b]] || $n==16} continue
        return $p
    }
    error "$kind executable not found on trusted absolute PATH entries"
}
proc ::ide::vcs::path {root relative {existing 0}} {
    # File names are opaque relative data, not pathspec/glob expressions.
    if {$relative eq {} || [file pathtype $relative] ne "relative" ||
        [regexp {[\x00\r\n]} $relative]} {error "Unsupported VCS path"}
    set parts [split $relative /]
    set p $root
    foreach part $parts {
        if {$part eq {} || $part in {. ..} || [::ide::project::creation_metadata $part] || [string tolower $part] eq ".bk" ||
            ($::tcl_platform(platform) eq "windows" && [regexp {[:\\]} $part])} {error "Invalid VCS path"}
        set p [file join $p ./$part]
        if {![catch {file lstat $p st}] && $st(type) eq "link"} {error "Symbolic-link paths are not supported for this operation"}
    }
    if {$existing && ![file isfile $p]} {error "The selected file is not present"}
    set p [file normalize $p]
    set a $root; set b $p
    if {$::tcl_platform(platform) eq "windows"} {set a [string tolower $a]; set b [string tolower $b]}
    if {![llength [::ide::project::relative_components $a $b]]} {error "VCS path leaves the selected root"}
    return $p
}
# Run commands asynchronously in a coroutine. Bound output/time; errors never
# become successful parsed output. Native process mode 1 accepts explicit input.
proc ::ide::vcs::launch {context operation arguments callback} {
    variable serial
    set id [incr serial]
    coroutine ::ide::vcs::job$id ::ide::vcs::worker $id $context $operation $arguments $callback
    return $id
}
proc ::ide::vcs::worker {id context operation arguments callback} {
    set rc [catch {
        if {$operation ni {inspect status history diff compare prepare commit checkout native_capabilities native help file_compare stage unstage diff_mode diff_view revisions changeset blame branches branch_create branch_switch conflict resolve resolve_side merge_preview merge_commit}} {error "Unsupported VCS operation"}
        set root [dict get $context root]
        set kind [dict get $context kind]
        set found [discover $root]
        if {[dict get $found root] ne $root || $kind ni [dict get $found types]} {error "Repository has changed"}
        dict set context exe [tool $kind $root]
        if {$operation in {checkout native_capabilities native help file_compare} && $kind ne "bk"} {error "This operation is specific to BitKeeper"}
        if {$operation in {stage unstage diff_mode diff_view revisions changeset blame branches branch_create branch_switch conflict resolve resolve_side merge_preview merge_commit} && $kind ne "git"} {error "This operation is specific to Git"}
        if {$kind eq "git"} {dict set context configSnapshot [git_check $context]} else {bk_check $context}
        set result [${kind}_$operation $context {*}$arguments]
    } result]
    after 0 [list {*}$callback $id $rc $result]
}
proc ::ide::vcs::collect {co event value} {
    variable requests
    if {![dict exists $requests $co]} return
    if {$event eq "output"} {
        if {[dict get $requests $co overflow]} return
        set data [dict get $requests $co data]
        if {[string length $data]+[string length $value]>524288} {
            dict set requests $co overflow 1
            catch {::ide::process::stop [dict get $requests $co process] 1}
        } else {dict set requests $co data $data$value}
        return
    }
    set job [dict get $requests $co]
    dict unset requests $co
    after cancel [dict get $job timer]
    after 0 [list $co [list $value [dict get $job data] [dict get $job overflow]]]
}
proc ::ide::vcs::timeout {co} {
    variable requests
    if {[dict exists $requests $co]} {
        dict set requests $co overflow 1
        catch {::ide::process::stop [dict get $requests $co process] 1}
    }
}
proc ::ide::vcs::run {ctx argv {input {}} {allowed {0}} {interactive 0} {byteOutput 0}} {
    variable requests
    set co [info coroutine]
    set root [dict get $ctx root]
    set kind [dict get $ctx kind]
    # Only for the synchronous launch; do not change the IDE's inherited
    # environment or working directory while the event loop is running.
    set saved {}
    set sep [expr {$::tcl_platform(platform) eq "windows" ? ";" : ":"}]
    set overrides [dict create PATH [join [trusted_dirs $root] $sep] LC_ALL C GIT_TERMINAL_PROMPT 0 GIT_CONFIG_NOSYSTEM 1 \
        GIT_CONFIG_GLOBAL /dev/null GIT_CONFIG_SYSTEM /dev/null GIT_LITERAL_PATHSPECS 1 \
        GIT_OPTIONAL_LOCKS 0 GIT_NO_LAZY_FETCH 1 BK_NO_TRIGGERS 1 BK_NO_FILE_GLOB 1 BK_NEVER_NAG 1 BK_PAGER cat]
    if {$interactive} {
        dict unset overrides LC_ALL
        if {[info exists ::env(LC_ALL)]} {dict set overrides LC_ALL $::env(LC_ALL)}
    }
    foreach key [array names ::env] {
        if {[regexp -nocase {^(GIT_|_?BK_|LC_ALL$|PATH$|TCL_LIBRARY$|TK_LIBRARY$|TCLLIBPATH$|TCL_PACKAGE_PATH$)} $key]} {
            dict set saved $key $::env($key)
            unset ::env($key)
        }
    }
    try {
        dict for {key value} $overrides {set ::env($key) $value}
        set p [::ide::process::start [linsert $argv 0 [dict get $ctx exe]] $root [list ::ide::vcs::collect $co] [expr {$input ne {}}] 1]
    } finally {
        dict for {key value} $overrides {unset -nocomplain ::env($key)}
        dict for {key value} $saved {set ::env($key) $value}
    }
    # Interactive native windows can remain open indefinitely; their
    # diagnostic output is still bounded and their process is tracked.
    set timer {}
    if {!$interactive} {set timer [after 30000 [list ::ide::vcs::timeout $co]]}
    dict set requests $co [dict create process $p data {} overflow 0 timer $timer]
    if {$input ne {}} {
        if {[catch {::ide::process::raw $p $input; ::ide::process::eof_input $p} msg]} {
            catch {::ide::process::stop $p 1}
        }
    }
    lassign [yield] result data overflow
    if {$overflow} {error "VCS command exceeded time or output limit; refresh to verify repository state"}
    lassign $result state code
    if {$byteOutput && $state eq "exit" && $code in $allowed} {return $data}
    set decoded [encoding convertfrom utf-8 $data]
    if {[encoding convertto utf-8 $decoded] ne $data} {error "VCS output is not valid UTF-8"}
    set data $decoded
    if {$state ne "exit" || $code ni $allowed} {error "VCS command failed ($state $code):\n[string range $data 0 4095]"}
    return $data
}

# Shared status row representation; original is only set for a rename/copy.
proc ::ide::vcs::row {state path {original {}} {flags {}}} {
    return [dict create state $state path $path original $original flags $flags]
}
