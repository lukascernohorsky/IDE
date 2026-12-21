# SPDX-License-Identifier: Apache-2.0
puts "READY"
flush stdout
if {[gets stdin value]<0 || $value ne "sample"} {exit 9}
puts "PTY_REPLY"
flush stdout
