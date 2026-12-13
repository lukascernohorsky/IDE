# IDE

Independent, offline-first, cross-platform integrated development environment written in C and Tcl/Tk. BitKeeper is the primary version-control backend; Git is an alternative. Local AI providers (Ollama and llama.cpp) are first-class targets.

This is a new implementation, not a fork of OpenKomodoIDE.

Development status: initial foundation; not yet a production IDE.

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

See [development roadmap](docs/roadmap.md) and [agent instructions](AGENTS.md).
