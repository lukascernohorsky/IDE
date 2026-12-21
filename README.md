# IDE

[![Build and test](https://github.com/lukascernohorsky/IDE/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/lukascernohorsky/IDE/actions/workflows/ci.yml)

Independent, offline-first, cross-platform integrated development environment written in C and Tcl/Tk. BitKeeper is the primary version-control backend; Git is an alternative. Local AI providers (Ollama and llama.cpp) are first-class targets.

This is a new implementation, not a fork of OpenKomodoIDE.

**Development status:** 0.1.0 foundation, not a released or production-ready IDE. Debian Trixie with Tcl/Tk 8.6 has passed the build, core tests, GUI smoke test and installed-runtime checks. macOS Tcl/Tk 9.1 builds and passes all five core tests; macOS GUI also passed; FreeBSD 15.1 VM passed build, core, GUI and installed-runtime checks. Windows UCRT64 with Tcl/Tk 8.6.18 passed build, core, GUI and installed-runtime checks. NetBSD 11.1 VM with Tcl/Tk 8.6.18 passed build, core, GUI and installed-runtime checks. OpenBSD 8.0 build/core/GUI/install passed. Ollama desktop integration passed all six desktop jobs at B14; llama-server HTTP adapter B17 passed five main desktop jobs, macOS unverified. Explicit GUI provider selection B18 passed all six desktop jobs. B19 estimated context budgeting passed five main desktop jobs; macOS retry pending. B20 security hardening and C01/C02 passed all six desktop CI jobs. C03–C10 include native process and terminal support pending desktop CI; see [workspace limitations](docs/workspace.md). Token estimates are not provider measurements or hard server generation limits. Real provider verification remains outstanding. Remaining platforms are not verified. See the [dated verification record](docs/progress.md) for the exact tested commit and run.

Target platforms: FreeBSD, NetBSD, OpenBSD, Linux (including ChromeOS Crostini), Windows, macOS, and Android (including ChromeOS Android runtime). Tcl/Tk 8.6 and 9.x are targets. Platform support is claimed only after actual tests.

## Planned visual interface designer

A shared drag-and-drop design environment for native Tcl/Tk GUI, terminal UI (C/ncurses) and standards-based web UI (HTML/CSS/JavaScript), with standalone code generation and extensible target adapters. See [visual designer specification](docs/visual-designer.md). This is planned, not implemented.

## Build

Install a C17 compiler, CMake 3.20+, and matching Tcl/Tk 8.6 or 9.x development packages.

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build
ctest --test-dir build --output-on-failure
./build/ide
```

The editor prototype supports multiple UTF-8 documents, a read-only folder tree, New/Open/Save/Save As, undo/redo via Tk, and protection against detected external modifications. Mixed line endings and unsupported encodings are rejected. This is not yet a full IDE.

## Development tracking

| Resource | Purpose |
| --- | --- |
| [Progress](docs/progress.md) | Verified features, platform matrix, blockers and next action |
| [Roadmap](docs/roadmap.md) | Stages, acceptance gates and linked issues |
| [Changelog](CHANGELOG.md) | Functional changes by development version |
| [Issues](https://github.com/lukascernohorsky/IDE/issues) | Actionable tasks and defects |
| [Milestones](https://github.com/lukascernohorsky/IDE/milestones) | Target release groups |
| [Actions](https://github.com/lukascernohorsky/IDE/actions/workflows/ci.yml) | Live build/test results |
| [Agent instructions](AGENTS.md) | Rules for autonomous development |

A passing job on one platform is not evidence that the whole matrix passes.
