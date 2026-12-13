# Development progress

Last reviewed: 2026-12-13. Current development version: 0.1.0 (unreleased).

## Verification snapshot

Tested code commit: [9a4ce67](https://github.com/lukascernohorsky/IDE/commit/9a4ce67a654610921e8ed923316951be37dfdebf).
[Build and test run 49086484044](https://github.com/lukascernohorsky/IDE/actions/runs/49086484044): overall **failed** (Debian passed, macOS failed). This is a historical snapshot, not a claim about later commits; see [live CI](https://github.com/lukascernohorsky/IDE/actions/workflows/ci.yml).

| Platform / toolchain | Evidence / status |
| --- | --- |
| Debian Trixie, GCC 14.2, Tcl/Tk 8.6 | Build, core CTest, GUI smoke test and installed runtime passed |
| macOS, Homebrew Tcl/Tk 9.1 | Failed before CMake configuration in filename discovery; new fix uses installed tclConfig.sh/tkConfig.sh, pending CI; [job log](https://github.com/lukascernohorsky/IDE/actions/runs/49086484044/job/150992983649) |
| FreeBSD | Not tested |
| NetBSD / OpenBSD | Not tested |
| Windows | Not tested |
| Android native APK | Not implemented |
| ChromeOS Crostini / Android | Not tested |

## Functional status

| Component | State | Notes |
| --- | --- | --- |
| C17 executable, Tcl/Tk bootstrap | Verified on Debian | Headless and graphical startup |
| Single-document editor | Prototype, Debian smoke-tested | New/Open/Save/Save As, Tk undo/redo; full editor UI tests pending |
| Document I/O | Verified core tests on Debian | UTF-8 BOM, uniform line endings, reject mixed EOL and detected external modification; no comprehensive race/durability guarantee |
| CMake installation | Verified on Debian | Default bin/share layout |
| Platform abstraction, tabs, workspace | Planned | #2, #3, #4 |
| Ollama and llama.cpp | Planned | #5 |
| BitKeeper and Git | Planned | #6 |
| AI agent modes, ACP, MCP, cloud adapters | Planned | #7 |
| SSH/SFTP, build/terminal, LSP/DAP | Planned | #8 |
| Mobile UX, packaging, WebPreview | Planned | #9 |

## Immediate next action

1. Verify the config-script-based Homebrew discovery fix and embedded Tcl 9 runtime in CI ([#1](https://github.com/lukascernohorsky/IDE/issues/1)).
2. Expand platform verification ([#2](https://github.com/lukascernohorsky/IDE/issues/2)), then test Android and ChromeOS early ([#3](https://github.com/lukascernohorsky/IDE/issues/3)).
3. Only claim platform support once the relevant build/runtime checks pass.

Canonical blocker: [IDE-01](https://github.com/lukascernohorsky/IDE/issues/1).

## History

- [7ea8d98](https://github.com/lukascernohorsky/IDE/commit/7ea8d9867caf6f43d5cf27ea29782a1815269c7a): independent repository initialized.
- [a2a611c](https://github.com/lukascernohorsky/IDE/commit/a2a611c8a024800adb984c9b7da499301ba3d6a3): C/Tcl/Tk prototype and document tests.
- [8f7b784](https://github.com/lukascernohorsky/IDE/commit/8f7b784f257e518afd7621b058c34c5b46eed786): CI, Debian build and graphical smoke tests.
- [97c64fd](https://github.com/lukascernohorsky/IDE/commit/97c64fd84a00f0b27aa9171e21062afb00abedb4): minimum Tcl/Tk header version and attempted macOS discovery fix; Debian passed; macOS still failed.

- 2026-12-13: macOS discovery now reads the package's own library filenames rather than assuming a `libtk` prefix (Tcl 9 Tk can use `libtcl9tk`). CI also verifies the embedded Tcl major version. New run pending; issue #1 remains open.
