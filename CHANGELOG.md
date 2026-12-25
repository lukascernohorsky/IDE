# Changelog

## Unreleased (0.1.0 development)

### Added
- Editor (#4): Select Current Paragraph selects consecutive nonblank logical lines without editing.
- Editor (#4): Select All selects the complete real document without changing content, cursor or undo.
- Editor (#4): Select Current Word selects a Unicode word or identifier without modifying the document.
- Editor (#4): Select Current Line selects the logical line including its real newline without modifying text, cursor or undo history.
- Editor (#4): Duplicate Selection copies exactly the selected characters, retains the copy selected and supports independent Undo.
- Editor (#4): scoped Trim Trailing Whitespace in Selected Lines, or the cursor line, as one undoable edit.
- Editor (#4): Uppercase Selection and Lowercase Selection change only selected Unicode text as one undoable edit.
- Editor (#4): Toggle Line Comments for recognized C-family, hash-comment and Erlang files; textual, undoable and preserves blank lines.
- Editor (#4): Delete Current Line removes a logical line, clamps the cursor column, and groups the edit for undo.
- Editor (#4): Move Current Line Up/Down swaps adjacent logical lines, retains cursor column, and groups each edit for undo.
- Editor (#4): Duplicate Current Line inserts a logical line copy while preserving cursor column and grouping undo.
- Editor (#4): Close All Tabs, and preflight Close Others/Close Tabs to the Right before removing any tabs; cancel leaves them open.
- Editor (#4): Save All saves modified tabs in notebook order, skips clean tabs and stops at the first cancellation or save error.
- Editor (#4): per-tab Word Wrap view with automatic horizontal scrollbar visibility; document content and modified status unchanged.
- Editor (#4): explicit Trim Trailing Whitespace and Ensure Final Newline operations, each independently undoable.
- Editor (#4): show UTF-8 BOM and line-ending format in the status bar; explicitly save with LF, CRLF or CR without changing normalized editor text.
- Workspace (#4): reveal the current saved editor in the project tree, expanding its ancestor folders on demand.
- Editor (#4): indent and outdent selected lines or the current line, preserving content and grouping the change into one undo operation.
- Editor (#4): Reload from Disk for saved documents, with explicit confirmation before discarding unsaved edits and refreshed save metadata.
- Editor navigation (#4): Go to Line from Navigate or Ctrl+G/Command+G, with decimal line validation and unchanged editor content.
- Project search (C05, #4): show paths relative to the project root and provide horizontal and vertical scrollbars in the resizable result list.
- Project search (C05, #4): opening a result navigates to its first matching line in the current editor, without changing unsaved text.
- Terminal screen (C09, #4): support ANSI insert, delete and erase characters with aligned palette rows and bounded cursor-relative cell counts.
- C10: Add integrated workspace and GUI regression coverage (#4; desktop CI pending).
- C09: Add PTY/ConPTY terminal, keyboard input, resize and basic ANSI screen (#4; desktop CI pending).
- C08: Add explicit project build and run task dialog (#4; desktop CI pending).
- C07: Add native process lifecycle, group cancellation and exit status (#4; desktop CI pending).
- C06: Add opt-in recovery snapshots and detached restoration (#4; desktop CI pending).
- C05: Add literal project search and reviewed editor replacement (#4; desktop CI pending).
- C04: Add bounded lexical syntax highlighting (#4; desktop CI pending).
- C03: Add explicit project metadata and workspace selection (#4; desktop CI pending).
- C02 read-only lazy folder tree, explicit root selection, refresh and document-tab activation; GUI regression coverage (#4; six desktop CI jobs verified).
- C01 multi-document notebook editor, independent undo and save state, duplicate-path protection and close/quit safeguards; expanded GUI regression coverage (#4; six desktop CI jobs verified).
- B20 security review: enforce native HTTP endpoint restrictions and reject truncated or unsupported Ollama completions from successful history; regression tests (#5; six desktop CI jobs verified).
- Configurable estimated token context and reply reserve, bounded whole-turn history selection, visible estimates and settings v3 migration (#5 B19; five main desktop jobs verified, macOS retry pending).
- Explicit Ollama/llama-server selection in Tcl bridge, native worker and Tk chat; versioned settings migration and provider-isolated history (#5 B18; all six desktop CI jobs verified).
- Explicit bounded llama-server models, chat and SSE streaming HTTP provider with cancellation and loopback regression tests (#5 B17; five main desktop jobs verified, macOS unverified).
- Bounded text-only llama-server JSON reply decoder and incremental SSE framing with terminal validation and regression tests (#5 B16; five main desktop jobs verified, macOS pending).
- Shared bounded C17 text-only chat request serialization for llama-server /v1/chat/completions and Ollama, with legacy API compatibility and CTest coverage (#5 B15; all six desktop CI jobs verified).
- Real Tk AI integration test with exact loopback request matching, multi-turn history, settings, model discovery and error handling on all six desktop CI jobs (#5 B14; all six desktop CI jobs verified).
- Versioned data-only AI settings, explicit save and asynchronous Ollama model discovery with bounded configuration and regression tests (#5 B13; all six desktop CI jobs verified).
- Native Tcl worker and bounded asynchronous Ollama Tk chat with explicit endpoint/model, streaming, cancellation, safe partial-error display and loopback tests (#5 B12; all six desktop CI jobs verified).
- Explicit synchronous Tcl provider bridge with binary-safe event lists, structured Tcl errors and headless loopback tests (#5 B11; main and macOS CI verified).
- Structured provider result codes and optional HTTP status diagnostics, with fixed safe messages and regression assertions (#5 B10; CI #27 and macOS #8 verified).
- Cooperative atomic cancellation for HTTP and Ollama provider requests with regression tests (#5 B09; CI #26 and macOS #7 verified).
- Incremental Ollama NDJSON streaming with bounded response, terminal validation and loopback tests (#5 B08; CI #24 and macOS #5 verified).
- Explicit synchronous Ollama non-streaming chat with bounded response validation and loopback tests (#5 B07; CI #23 and macOS #4 verified).
- Explicit Ollama model listing adapter with bounded JSON validation and loopback tests (#5 B06; CI #22 and macOS #3 verified).
- Provider-neutral bounded request dispatch and adapter contract with CTest coverage (#5 B05; CI #21 and macOS #2 verified).
- Bounded libcurl HTTP transport and loopback tests (#5; CI pending).
- Bounded Ollama chat request JSON serialization and regression tests (#5; CI #17 verified).
- Ollama reply decoder with bounded buffers, Unicode decoding and duplicate-key rejection (#5; CI #16 verified).
- Bounded allocation-free C17 JSON tokenizer and regression tests (#5; CI #15 verified).
- Bounded C17 NDJSON stream framing and regression tests (#5; CI #14 verified).
- OpenBSD 8.0 amd64 native VM build/core/GUI/installed-runtime CI (issue #2; pending).
- NetBSD 11.1 amd64 native VM build/core/GUI/installed-runtime CI (issue #2; verified).
- Windows native UCRT64 GCC/Ninja build, core, GUI and installed-runtime CI (issue #2; verified).
- Design specification and tracked roadmap for a visual GUI/TUI/web interface builder (planned, issues #10–#13; no implemented designer yet).
- FreeBSD 15.1 amd64 VM CI with native Tcl/Tk 8.6, core, GUI and installed-runtime checks; macOS GUI smoke test (macOS and FreeBSD verified, issues #1 and #2).
- Independent C17 application with Tcl/Tk initialization, C/Tcl command bridge and headless script mode.
- Single-document Tk editor with New, Open, Save, Save As, and Tk undo/redo.
- UTF-8 document handling, BOM and uniform line-ending preservation, temporary-file replacement and detected external-change protection.
- CMake build/install and Tcltest/CTest suite; graphical smoke test.
- GitHub Actions for Debian Trixie and macOS.
- Project instructions, progress report, roadmap, issue tracking and milestone definitions.

### Changed
- Run the full native Tk GUI event regression suite in the existing FreeBSD, NetBSD and OpenBSD CI jobs, reusing their Xvfb instances without adding runners.
- Preserve literal numeric-only file names in editor tab labels.
- Fix C01 GUI regression test Tcl pathname expression syntax without weakening assertions (#4; local Tk 8.6.16 smoke passed, six desktop CI jobs verified).
- Pass valid exit-code storage to Tcl_JoinThread for portable B12 worker cleanup; fix signedness warning and add repeated join regression cases (#5; Windows fix verified).
- Correct both Ollama chat calls to use the cancellation-aware HTTP API (#5 B09; CI #26 and macOS #7 verified).
- Separate macOS CI from the five-platform development gate without removing tests; require all declared release platforms to pass on the release SHA (#2; new workflows pending).
- Preserve discovered external library runtime paths in NetBSD installations to resolve pkgsrc libcurl (#5; CI pending).
- Scope nounset relaxation to NetBSD Tcl/Tk package config discovery; verify actual library files before CMake (issue #2; verified).
- Install matching NetBSD native X11 distribution sets before pkgsrc Tk dependencies, checking SHA512 and required headers/libraries (issue #2; dependency preparation verified).
- Discover X11 headers with CMake FindX11 for BSD Tk builds (issue #2; verified).
- Use portable binary channel translation in document saves for Tcl 8.6 and 9.x; add exact UTF-8 byte regression test (issue #1; core tests passed on Debian and macOS).
- Use Homebrew Tcl/Tk configuration scripts to resolve actual library filenames on macOS, with an explicit Tcl 9 runtime check in CI (issue #1; verified).
- Enforce matching Tcl/Tk headers, minimum version 8.6; attempt explicit Homebrew library selection on macOS.

### Known limitations
- Debian Trixie/Tcl/Tk 8.6 and macOS/Tcl 9.1 passed core tests; macOS GUI passed; FreeBSD VM build/core/GUI/install passed; Windows build/core/GUI/install passed; NetBSD build/core/GUI/install passed; OpenBSD CI pending. No full release has been made.
- Mixed line endings and non-UTF-8 encodings are rejected; hard-link aliases are not detected by document tabs.
- Android, ChromeOS, remaining desktop platforms, VCS, AI providers and agents are not yet verified or implemented. See docs/progress.md.
