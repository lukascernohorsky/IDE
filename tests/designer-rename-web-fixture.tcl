# SPDX-License-Identifier: Apache-2.0
# A normal inert exported sample, for independent HTML verification.
if {![info exists ::env(IDE_WEB_FIXTURE)] || $::env(IDE_WEB_FIXTURE) eq {}} {error "Set IDE_WEB_FIXTURE to a new .html file"}
set m [::ide::designer::new web]
set m [::ide::designer::add $m form form root]
set m [::ide::designer::add $m label label form {name input text Name}]
set m [::ide::designer::add $m input input form {name input suggestions palette describedby help value {A & B}}]
set m [::ide::designer::add $m help text form {text Help}]
set m [::ide::designer::add $m palette datalist form]
set m [::ide::designer::add $m blue option palette {text Blue}]
set m [::ide::designer::add $m out output form {outputfor input value Result}]
set m [::ide::designer::set_field $m input events change handler]
foreach {old new} {input field help hint palette choices form wrapper root documentRoot} {
    set m [::ide::designer::rename_id $m $old $new]
}
::ide::designer_web::write $m $::env(IDE_WEB_FIXTURE)
puts IDE_RENAME_WEB_FIXTURE_OK
