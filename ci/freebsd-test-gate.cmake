# SPDX-License-Identifier: Apache-2.0
# Included only for a native FreeBSD host with tests enabled, after tests
# are registered. CTest includes the setup fixture even for a single
# selected test, and prevents each dependent test from executing if it fails.
get_property(ide_registered_tests DIRECTORY PROPERTY TESTS)
if(ide_registered_tests)
  add_test(NAME ide-freebsd-release
    COMMAND /bin/sh "${CMAKE_CURRENT_SOURCE_DIR}/ci/check-freebsd-release.sh")
  set_tests_properties(ide-freebsd-release PROPERTIES
    FIXTURES_SETUP ide_freebsd_release)
  set_property(TEST ${ide_registered_tests} APPEND PROPERTY
    FIXTURES_REQUIRED ide_freebsd_release)
endif()
