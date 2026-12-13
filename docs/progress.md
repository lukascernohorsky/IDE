# Development progress

Last reviewed: 2026-12-13. Current development version: 0.1.0 (unreleased).

## Verification snapshot

Tested code commit: [91cfb3f](https://github.com/lukascernohorsky/IDE/commit/91cfb3f868c03083323d22772b70bf6da4428e93).
[Build and test run 49087657999](https://github.com/lukascernohorsky/IDE/actions/runs/49087657999): overall **success**. Debian Tcl 8.6.16 and macOS Tcl 9.1.0 both passed all five core tests. This is a historical snapshot, not a claim about later commits; see [live CI](https://github.com/lukascernohorsky/IDE/actions/workflows/ci.yml).

| Platform / toolchain | Evidence / status |
| --- | --- |
| Debian Trixie, GCC 14.2, Tcl/Tk 8.6 | Build, core CTest, GUI smoke test and installed runtime passed |
| macOS, Homebrew Tcl/Tk 9.1 | Build and 5/5 core tests passed, embedded Tcl 9.1.0 verified; graphical smoke test added, pending |
| FreeBSD 15.1, amd64, Tcl/Tk 8.6 | Native VM CI added; build, core, GUI and installed-runtime verification pending |
| NetBSD / OpenBSD | Not tested |
| Windows | Not tested |
| Android native APK | Not implemented |
| ChromeOS Crostini / Android | Not tested |

## Functional status

| Component | State | Notes |
| --- | --- | --- |
| C17 executable, Tcl/Tk bootstrap | Verified on Debian | Headless and graphical startup |
| Single-document editor | Prototype, Debian smoke-tested | New/Open/Save/Save As, Tk undo/redo; full editor UI tests pending |
| Document I/O | Verified core tests on Debian and macOS | UTF-8 BOM, uniform line endings, reject mixed EOL and detected external modification; no comprehensive race/durability guarantee |
| CMake installation | Verified on Debian | Default bin/share layout |
| Platform abstraction, tabs, workspace | Planned | #2, #3, #4 |
| Ollama and llama.cpp | Planned | #5 |
| BitKeeper and Git | Planned | #6 |
| AI agent modes, ACP, MCP, cloud adapters | Planned | #7 |
| SSH/SFTP, build/terminal, LSP/DAP | Planned | #8 |
| Mobile UX, packaging, WebPreview | Planned | #9 |

## Immediate next action

1. Verify new macOS graphical smoke test ([#1](https://github.com/lukascernohorsky/IDE/issues/1)).
2. Verify new FreeBSD 15.1 VM CI, then expand platform verification ([#2](https://github.com/lukascernohorsky/IDE/issues/2)), then test Android and ChromeOS early ([#3](https://github.com/lukascernohorsky/IDE/issues/3)).
3. Only claim platform support once the relevant build/runtime checks pass.

Remaining macOS verification: [IDE-01](https://github.com/lukascernohorsky/IDE/issues/1).

## History

- [7ea8d98](https://github.com/lukascernohorsky/IDE/commit/7ea8d9867caf6f43d5cf27ea29782a1815269c7a): independent repository initialized.
- [a2a611c](https://github.com/lukascernohorsky/IDE/commit/a2a611c8a024800adb984c9b7da499301ba3d6a3): C/Tcl/Tk prototype and document tests.
- [8f7b784](https://github.com/lukascernohorsky/IDE/commit/8f7b784f257e518afd7621b058c34c5b46eed786): CI, Debian build and graphical smoke tests.
- [97c64fd](https://github.com/lukascernohorsky/IDE/commit/97c64fd84a00f0b27aa9171e21062afb00abedb4): minimum Tcl/Tk header version and attempted macOS discovery fix; Debian passed; macOS still failed.

- 2026-12-13: macOS discovery now reads the package's own library filenames rather than assuming a `libtk` prefix (Tcl 9 Tk can use `libtcl9tk`). CI also verifies the embedded Tcl major version. New run pending; issue #1 remains open.

- 2026-12-13: run 49087562302 proved correct Homebrew library selection (`libtcl9.1.dylib`, `libtcl9tk9.1.dylib`); Debian passed. Replaced removed `-encoding binary` with portable `-translation binary` and added a non-ASCII byte-level regression test. Full core matrix subsequently passed in run 49087657999.

- 2026-12-13: run 49087657999 verifies the binary-channel fix and non-ASCII byte round-trip on both Tcl versions. Added native FreeBSD 15.1 amd64 VM build/core/GUI/install checks using pinned vmactions/freebsd-vm v1.6.0, and a macOS GUI smoke test. New checks pending; issues #1 and #2 remain open.
