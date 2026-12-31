# SPDX-License-Identifier: Apache-2.0
puts [list $::ide::mode [::ide::profile::label] \
    [::ide::profile::allows document] [::ide::profile::allows code] \
    [::ide::profile::allows folders] [::ide::profile::allows workspace] \
    [namespace exists ::ide::project] [namespace exists ::ide::tasks] \
    [namespace exists ::ide::designer] [namespace exists ::ide::session] \
    [llength [info commands ::ide::process::start]] $::ide::ai_enabled]
