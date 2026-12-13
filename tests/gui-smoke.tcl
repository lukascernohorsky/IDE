# SPDX-License-Identifier: Apache-2.0
if {![winfo exists .editor.text]} {error "Editor widget is missing"}
.editor.text insert 1.0 "int main(void) {}"
if {[.editor.text get 1.0 end-1c] ne "int main(void) {}"} {
    error "Editor did not preserve inserted content"
}
update
after 0 {destroy .}
