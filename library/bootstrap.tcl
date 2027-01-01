# SPDX-License-Identifier: Apache-2.0
source -encoding utf-8 [file join $::ide::library core profile.tcl]
source -encoding utf-8 [file join $::ide::library core save-temp.tcl]
source -encoding utf-8 [file join $::ide::library core document.tcl]
source -encoding utf-8 [file join $::ide::library core disk-review.tcl]
source -encoding utf-8 [file join $::ide::library core compare.tcl]
source -encoding utf-8 [file join $::ide::library core view.tcl]
if {$::ide::ai_enabled} {
    source -encoding utf-8 [file join $::ide::library core ai_config.tcl]
    source -encoding utf-8 [file join $::ide::library core ai_context.tcl]
}
if {[::ide::profile::allows folders]} {
    source -encoding utf-8 [file join $::ide::library core project.tcl]
}
source -encoding utf-8 [file join $::ide::library core syntax.tcl]
source -encoding utf-8 [file join $::ide::library core outline.tcl]
source -encoding utf-8 [file join $::ide::library core search.tcl]
if {[::ide::profile::allows folders]} {
    source -encoding utf-8 [file join $::ide::library core quickopen.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core session.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core diagnostics.tcl]
}
source -encoding utf-8 [file join $::ide::library core recovery.tcl]
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core process.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core vcs.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core vcs-git.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core vcs-git-tools.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core vcs-git-merge.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core vcs-diff-view.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core vcs-bk.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core screen.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core tasks.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core designer.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core designer-editor.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core designer-tk.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core designer-tk-runtime.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core designer-tk-export.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core designer-tui.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core designer-tui-export.tcl]
}
if {[::ide::profile::allows workspace]} {
    source -encoding utf-8 [file join $::ide::library core designer-web.tcl]
}
if {!$::ide::headless} {
    source -encoding utf-8 [file join $::ide::library ui main.tcl]
    source -encoding utf-8 [file join $::ide::library ui indentation.tcl]
    if {[::ide::profile::allows folders]} {
        source -encoding utf-8 [file join $::ide::library ui files.tcl]
    }
    if {$::ide::ai_enabled} {source -encoding utf-8 [file join $::ide::library ui chat.tcl]}
    if {[::ide::profile::allows workspace]} {
        source -encoding utf-8 [file join $::ide::library ui project.tcl]
    }
    if {[::ide::profile::allows workspace]} {
        source -encoding utf-8 [file join $::ide::library ui vcs.tcl]
    }
    if {[::ide::profile::allows workspace]} {
        source -encoding utf-8 [file join $::ide::library ui vcs-git.tcl]
    }
    if {[::ide::profile::allows workspace]} {
        source -encoding utf-8 [file join $::ide::library ui vcs-diff.tcl]
    }
    if {[::ide::profile::allows workspace]} {
        source -encoding utf-8 [file join $::ide::library ui session.tcl]
    }
    source -encoding utf-8 [file join $::ide::library ui syntax.tcl]
    if {[::ide::profile::allows folders]} {
        source -encoding utf-8 [file join $::ide::library ui search.tcl]
    }
    if {[::ide::profile::allows folders]} {
        source -encoding utf-8 [file join $::ide::library ui quickopen.tcl]
    }
    if {[::ide::profile::allows workspace]} {
        source -encoding utf-8 [file join $::ide::library ui diagnostics.tcl]
    }
    source -encoding utf-8 [file join $::ide::library ui recent.tcl]
    source -encoding utf-8 [file join $::ide::library ui editors.tcl]
    source -encoding utf-8 [file join $::ide::library ui navigation.tcl]
    source -encoding utf-8 [file join $::ide::library ui outline.tcl]
    source -encoding utf-8 [file join $::ide::library ui whitespace.tcl]
    source -encoding utf-8 [file join $::ide::library ui delimiters.tcl]
    source -encoding utf-8 [file join $::ide::library ui bookmarks.tcl]
    source -encoding utf-8 [file join $::ide::library ui find-results.tcl]
    source -encoding utf-8 [file join $::ide::library ui open-replace.tcl]
    source -encoding utf-8 [file join $::ide::library ui open-search.tcl]
    if {[::ide::profile::allows workspace]} {
        source -encoding utf-8 [file join $::ide::library ui project-matches.tcl]
    }
    source -encoding utf-8 [file join $::ide::library ui compare.tcl]
    source -encoding utf-8 [file join $::ide::library ui disk-review.tcl]
    if {[::ide::profile::allows workspace]} {
        source -encoding utf-8 [file join $::ide::library ui designer.tcl]
    }
    if {[::ide::profile::allows workspace]} {
        source -encoding utf-8 [file join $::ide::library ui designer-preview.tcl]
    }
    source -encoding utf-8 [file join $::ide::library ui recovery.tcl]
    if {[::ide::profile::allows workspace]} {
        source -encoding utf-8 [file join $::ide::library ui tasks.tcl]
    }
    if {[::ide::profile::allows workspace]} {
        source -encoding utf-8 [file join $::ide::library ui terminal.tcl]
    }
    ::ide::ui::start
}
