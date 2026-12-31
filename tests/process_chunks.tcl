# SPDX-License-Identifier: Apache-2.0
fconfigure stdout -translation binary -encoding binary
puts -nonewline stdout [string repeat abcdefghij 4096]
flush stdout
