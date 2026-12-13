# IDE

[![Build and test](https://github.com/lukascernohorsky/IDE/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/lukascernohorsky/IDE/actions/workflows/ci.yml)

Independent, offline-first, cross-platform integrated development environment written in C and Tcl/Tk. BitKeeper is the primary version-control backend; Git is an alternative. Local AI providers (Ollama and llama.cpp) are first-class targets.

This is a new implementation, not a fork of OpenKomodoIDE.

**Development status:** 0.1.0 foundation, not a released or production-ready IDE. Debian Trixie with Tcl/Tk 8.6 has passed the build, core tests, GUI smoke test and installed-runtime checks. macOS Tcl/Tk 9.1 builds and passes all five core tests; macOS GUI and newly added FreeBSD 15.1 VM checks await verification. Other platforms are not verified. See the [dated verification record](docs/progress.md) for the exact tested commit and run.

Target platforms: FreeBSD, NetBSD, OpenBSD, Linux (including ChromeOS Crostini), Windows, macOS, and Android (including ChromeOS Android runtime). Tcl/Tk 8.6 and 9.x are targets. Platform support is claimed only after actual tests.

## Build

Install a C17 compiler, CMake 3.20+, and matching Tcl/Tk 8.6 or 9.x development packages.

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build
ctest --test-dir build --output-on-failure
./build/ide
```

The first editor prototype supports one UTF-8 document, New/Open/Save/Save As, undo/redo via Tk, and protection against detected external modifications. Mixed line endings and unsupported encodings are rejected. This is not yet a full IDE.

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
