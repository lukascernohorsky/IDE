# SPDX-License-Identifier: Apache-2.0
# Binary translation configures the encoding too (Tcl 8.6 and 9).
fconfigure stdout -translation binary
puts -nonewline stdout [string repeat abcdefghij 4096]
flush stdout
