# SPDX-License-Identifier: Apache-2.0
while {[gets stdin value] >= 0} {
    puts "reply:$value"
    flush stdout
}
