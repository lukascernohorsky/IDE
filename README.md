# IDE

[![Build and test](https://github.com/lukascernohorsky/IDE/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/lukascernohorsky/IDE/actions/workflows/ci.yml)

Independent, offline-first, cross-platform integrated development environment written in C and Tcl/Tk. BitKeeper is the primary version-control backend, with Git as a peer alternative. Project → Version Control provides a local status, history, diff and explicitly confirmed commit workflow in the integrated development baseline. Native BitKeeper tools are preferred; Git has original BitKeeper-style full-context, whitespace-aware comparison and search, synchronized revision graph, changeset, commit and conflict tools, including explicit completion of an existing conventional merge. See [the VCS guide](docs/vcs.md) for boundaries and qualification. Repository Information retains the tool-free metadata inspection. Optional local AI chat targets Ollama and llama.cpp through the separate libai library.

This is a new implementation, not a fork of OpenKomodoIDE.

**Development status:** 0.1.0 development, not a released or production-ready IDE. The qualified IDE baseline is [`stable/ci-2026-12-30`](https://github.com/lukascernohorsky/IDE/tree/stable/ci-2026-12-30), exact commit `26e06aaccd076853321703aefd7fb2aafcfb1c1e`. Post-integration CI passed 11/11 jobs: [Build and test #355](https://github.com/lukascernohorsky/IDE/actions/runs/52854321482) (5/5), [Native Make #373](https://github.com/lukascernohorsky/IDE/actions/runs/52854321522) (5/5), and [macOS #335](https://github.com/lukascernohorsky/IDE/actions/runs/52854321556) (1/1). A stable development snapshot is not a public release. Native Make verifies AI-on Linux GNU make/bmake with separately installed libai; Debian, FreeBSD 15.2, NetBSD, OpenBSD, Windows and macOS desktop jobs passed. The four Linux Native Make lanes and macOS ran VCS 26/32 and GUI VCS 6/12 (six optional BitKeeper-dependent skips in each suite). Windows and the FreeBSD, NetBSD and OpenBSD desktop lanes ran VCS 7/32 (25 skips); native Windows GUI VCS ran 0/12. Missing prerequisites are not successful tests. Full backend qualification on every platform remains outstanding. Real provider acceptance, AI-enabled builds on non-Linux desktops, Android/ChromeOS, full VCS platform qualification and integrated agent permissions remain incomplete. See [current qualification](docs/progress.md#coordinated-stable-development-baseline-2026-12-30), [workspace limitations](docs/workspace.md) and [Český návod VCS](docs/cs/vcs.md).

Target platforms: FreeBSD, NetBSD, OpenBSD, Linux (including ChromeOS Crostini), Windows, macOS, and Android (including ChromeOS Android runtime). Tcl/Tk 8.6 and 9.x are targets. Platform support is claimed only after actual tests.

FreeBSD test qualification now requires **15.2 or newer (RELEASE including patch levels, STABLE, CURRENT, or numbered BETA/RC)**, for both the running kernel and installed userland. Direct native `make check` and CTest (including individually selected tests) now verify this before executing test cases; configure, build and install do not invoke the test gate. The final desktop CI #355 verified both the running kernel and userland as 15.2-RELEASE. Earlier 15.1 results are historical evidence only, not qualification at the new minimum. STABLE/CURRENT/BETA/RC test results must be identified by their actual branch, not as RELEASE qualification.

## Launch profiles

One executable provides three launch profiles: `ide --mode=notepad` for text
documents, `ide --mode=editor` for file and code editing, and
`ide --mode=ide` (or simply `ide`) for the complete current workspace.
Add one or more existing filenames after the options, or use `--` before a
filename starting with a dash. See [launch profiles](docs/launch-profiles.md)
for available features, limitations and the Czech guide.

## Visual interface designer

A shared drag-and-drop design environment for native Tcl/Tk GUI, terminal UI (C/ncurses) and standards-based web UI (HTML/CSS/JavaScript), with standalone code generation and extensible target adapters. See [visual designer specification](docs/visual-designer.md). The declarative model, JSON persistence and a hierarchy/property editor are implemented. An explicit inert native Tk snapshot preview is implemented for GUI forms. Standalone Tcl/Tk source export is available with explicit file handling, including native listbox and combobox choices and literal sortable tabular treeviews. The fixed-cell TUI snapshot and standalone C17/ncursesw export now include keyboard focus, local entry editing, checkbox/radio choices, interactive bounded scrollable lists, static aligned tables, and precomposed Latin text; advanced widgets, general Unicode width and drag-and-drop remain planned. Initial semantic HTML/CSS export and read-only source review are available for Web forms; real browser preview and JavaScript behavior are not implemented.

## Build

Build from the checkout of the intended revision. A C17 compiler and matching Tcl/Tk 8.6 or 9.x development headers/libraries are required. The core editor does not require libai, an agent or libcurl. CMake (3.20+) and Native Make are alternative build methods.

### Optional chat model preferences

**Model preferences…** provides explicit temperature, top-p, top-k, seed, optional JSON object response format and up to four exact stop sequences
settings. Blank sampling and stop fields preserve server defaults; text is the default response format. Apply changes the next
Send, and Save settings persists locally. No automatic request or fallback.
[English guide](docs/ai-sampling.md) · [Český návod](docs/cs/ai-sampling.md).

### Optional Ollama runtime context

In Local AI Chat, select an Ollama model and press **Refresh runtime
(/api/ps)** or **Model context (/api/show)**. The latter separately
reports the architecture maximum and serving limit, if provided. The configured token target and the server-reported active
window are separate. The IDE never guesses capacity, automatically polls
the server, or loads a model through this action.
[Details](docs/ai-runtime-context.md) / [česky](docs/cs/ai-runtime-context.md).

### Native Make (AI disabled by default)

Use Tcl's `tclsh`, pkg-config and GNU make or BSD make. On Debian Trixie the usual build packages are `build-essential pkg-config tcl-dev tk-dev`; add `xvfb xauth` for headless graphical tests. On FreeBSD use the matching `tcl86 tk86` packages and X11 development headers if required by Tk. macOS uses the Homebrew Tcl/Tk installation, not the system Tcl 8.5 framework. Set `TCLTK_CFLAGS` and `TCLTK_LIBS` if pkg-config does not discover the desired matching installation. See the [native workflow](.github/workflows/native-make.yml) for Linux and Windows preparation and the [macOS workflow](.github/workflows/macos.yml) for its Tcl 9 package setup.

```sh
tclsh configure.tcl --disable-ai --prefix="$HOME/.local"
make
make check
./native-build/ide
make install
```

With a graphical environment, run `./native-build/ide --script tests/gui-events.test` (or use `xvfb-run -a` on Linux). On FreeBSD, first run `sh ci/check-freebsd-release.sh` and proceed only if it passes. `make check` is the headless suite; it is not evidence that native GUI tests passed. Windows uses `native-build/ide.exe`; its tested build environment uses MSYS2 UCRT64 GCC and matching Tcl/Tk packages, not a standalone installer.

### CMake

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug -DIDE_ENABLE_AI=OFF
cmake --build build
ctest --test-dir build --output-on-failure
./build/ide
cmake --install build --prefix "$HOME/.local"
```

For reproducible platform-specific Tcl/Tk package and CMake discovery settings, consult the [desktop workflow](.github/workflows/ci.yml) (Debian, FreeBSD, NetBSD, OpenBSD, Windows) and [macOS workflow](.github/workflows/macos.yml). In particular, FreeBSD CI sets explicit Tcl/Tk 8.6 library/header paths and CMake finds X11 for BSD Tk; Windows passes the UCRT64 prefix; Homebrew's Tcl 9 Tk library filename is obtained from its own package config scripts. Windows binaries have the `.exe` suffix.

### Optional AI integration

Build and install an appropriate revision of standalone [libai](https://github.com/lukascernohorsky/libai) first (the qualified dependency revision is pinned in the [native workflow](.github/workflows/native-make.yml)). The installed native layout requires `include/libai/provider.h` and `lib/libai.a` under the prefix; also install libcurl development files. The explicit local build below uses a prefix without spaces. After changing configuration, rebuild the executable.

```sh
tclsh configure.tcl --enable-ai --with-libai=/path/to/installed/libai
make
make check
./native-build/ide
```

CMake supports the alternative configuration `-DIDE_ENABLE_AI=ON -DIDE_LIBAI_ROOT=/path/to/installed/libai` (libcurl 7.62 or newer). Alternatively, use an installed libai 0.1.0 CMake package explicitly: add
`-DIDE_LIBAI_MODE=CONFIG` to the same command and point `IDE_LIBAI_ROOT` to
the selected installed (or relocated) prefix. CONFIG requires its exported
`libai::libai` target and fails instead of silently choosing a different
installation. PREFIX is the unchanged default; native make still accepts the
explicit `--with-libai` prefix. AI-disabled builds do not discover libai or CURL.

The earlier integrated Linux AI-on qualification used libai `30ac97d8347cb30a6b5892f3b1802d2c3de23b3294f50019fff27bbc4228c296` (PR #115, coordinated stable branch).
The next coordinated qualification uses the exact libai SDK `72da4b01101a926e5b22ab673a3a88a12b38eff75c14a3f008a02436fa9a3d39`, already verified on all seven native platforms by libai CI #10 and against Agent CI #29. IDE still requires its own [complete qualification](docs/extended-os-qualification.md#current-coordinated-sdk-receipt). Agent is not a mandatory IDE build or runtime dependency. The following #185–187 notes document earlier development checks, not current pending gates.

AI-on Native Make qualification #185 pins libai PR #62's successfully tested Linux revision `a956547acd6026cedf1ff35e2d8524bdb4da7b15d19b7bcc103ce0bbc39917d1`. Local GNU and BSD make headless checks and CMake CONFIG (27/27 CTest) passed against a freshly built, relocated standard CMake installation; Native Make #185 passed all five selected jobs, including 95/95 GUI cases on each of four Linux lanes and 94/95 on Windows (one Unix-only exclusion). macOS/BSD and the subsequent editor-font GUI changes remain unqualified. The selective Native Make qualification uses the opt-in `tests/ide-native-qualification-*` branch pattern; normal main/PR triggers are unchanged and this opt-in does not start the separate macOS workflow. Linux AI-on jobs verify the actual pinned dependency checkout before building. The new editor-font candidate pins libai PR #63 test revision `c97213306477ce66a108d83f303ed61c16463fd096537f30af9ad85a90104735` (Native Make #73 and C17 #179, 3/3 jobs). Local tests against that freshly relocated standard CMake package passed GNU and BSD make headless checks (145/145 each with the 100 MiB document), installed core (50/50 each), and actual CMake CONFIG (27/27 CTest); Native Make #186 passed Windows (96/97, one Unix-only exclusion) but failed the same editor shortcut fixture in all four Linux lanes. A separate X11 diagnostic observed empty keyboard focus and no delivered key events even though the bindings were installed. The fixture now settles notebook mapping before forcing and positively asserting actual editor focus; the zoom, text and undo assertions are unchanged. Revised Native Make #187 passed all 5 selected jobs (97/97 Linux GUI, 96/97 Windows with one Unix-only constraint). The subsequent optional line-number gutter candidate has separate native Tk tests pending.

The current AI-on hosted Native Make qualification is on Linux; do not infer cross-platform AI support from no-AI CMake builds. For native make tests including AI-specific local HTTP fixtures, use `tclsh ci/run.tcl --with-libai=/path/to/installed/libai`. It also runs graphical tests where a display or Xvfb is available.

The editor supports multiple UTF-8 documents, a browsable project tree with explicit exclusive file and folder creation, workspace search, explicit recovery, basic native process/terminal integration, and editing, navigation and save safeguards. Mixed line endings and unsupported encodings are rejected. See [workspace](docs/workspace.md) for functionality and limits. Model configuration and requests are explicit; token estimates are not provider measurements or hard server generation limits. Optional [measured completion details](docs/ai-runtime-context.md#measured-completion-details) remain separate from the estimate. No implicit source access or agent execution is enabled.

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

A passing job on one platform is not evidence that the whole matrix passes. The candidate-by-candidate notes below retain historical evidence and functionality; their former pending qualification statements refer to the dates and revisions of those candidates, not the current stable baseline.

The optional line-number gutter candidate pins libai PR #64 test revision `891158a354928ee8273209899b3c007b44c294f87cd0c1e2441dd72adddf17c8` (Native Make #74 and C17 #180, 3/3 jobs). All four relocated libai package layouts preserve the license. Native Make #188 passed all five selected jobs: 100/100 graphical tests per Linux lane and 99/100 on Windows (one Unix-only exclusion); both CMake lanes passed 27/27. The follow-on gutter selection action selects a logical line on an explicit gutter click without changing document contents or undo state. A new graphical regression awaits qualification.

The next candidate pins libai PR #65 exact qualified checkout `50ba0b2a0248fedeb290654e79beb9be6bc26154af407c811de42f2d6b1fe464` (Native Make #75 and C17 #181, 3/3 jobs). The generated header inventory regression and all four relocated package layouts passed. Downstream graphical qualification remains pending.

Native Make #189 qualified the ordinary gutter click, 101/101 graphical
tests on all four Linux lanes and 100/101 on Windows (one Unix-only
exclusion); both CMake lanes passed 27/27. Shift-clicking a second gutter
row now selects the logical-line range between the insertion line and
the clicked line, in either direction, leaving the insertion anchor,
document text and undo history intact. The new graphical regression
awaits native qualification.

The subsequent candidate pins libai PR #66 exact qualified checkout `7d2867359600396823eda798a68370ff313e9627c111028c82a600ac2f1b16f9` (Native Make #76 and C17 #182, 3/3 jobs). Four relocated libai package layouts with whitespace in the path passed public consumer, header, license and archive inventories. Downstream qualification uses a standard relocated prefix; downstream whitespace support is not implied.

Native Make #190 qualified Shift-click gutter selection (102/102
graphical cases per Linux lane, 101/102 on Windows with one Unix-only
exclusion). Dragging from a valid gutter row now selects a range of
whole logical lines, in either direction, until button release. A
press below the document does not begin a drag. The new native Tk case
awaits qualification.

The next candidate pins libai PR #67 exact qualified checkout `51383eb2156d4f161275271a47ee91b162a7ed8589254e03b696b68af2070a58` (Native Make #77 and C17 #183, 3/3 jobs). Four relocated packages and an independent CMake build-tree consumer passed. Downstream graphical qualification remains pending.

The Quick Open draft adds a bounded project filename picker (Ctrl+P / Cmd+P);
the preceding bookmark candidate passed Native Make #192 (5/5). Quick Open
has separate local headless coverage and awaits native graphical qualification.
See the [workspace guide](docs/workspace.md#quick-open) and
[development progress](docs/progress.md#quick-open-workspace-candidate-2026-12-26).

The Quick Open dependency qualification now pins the exact successful libai
PR #69 test checkout (Native Make #79 and C17 #185, all three jobs).
GNU/BSD make AI-on passed 153/153 headless tests each; the standalone
relocated CMake CONFIG package passed 20/20 selected local CTest cases
(seven socket fixtures deferred), with installed runtime checks also passing.
See [dependency qualification](docs/progress.md#quick-open-dependency-qualification-2026-12-26).

Native Make #193 exposed a Quick Open mouse double-click incompatibility on
all five lanes; the keyboard and stale-path GUI cases passed on all five.
The production Tk item hit-test call is corrected without changing the GUI
assertions. A fresh qualification is required; see
[the portability correction](docs/progress.md#quick-open-tk-double-click-portability-correction-2026-12-26).

Native Make #194 qualified the portable Quick Open correction (5/5; all four
Linux lanes 110/110 graphical cases, Windows 109/110 with one existing
Unix-only exclusion). The follow-on Recently Closed Files candidate provides
Ctrl/Cmd+Shift+T and temporary cursor-aware history of saved paths.
[English guide](docs/workspace.md#recently-closed-files) ·
[Český návod](docs/cs/recent-closed.md).
The preceding candidate pinned libai #70, and Native Make #195 subsequently
passed all five lanes including its four new GUI cases (Linux 114/114,
Windows 113/114 with the existing Unix-only exclusion).

Navigate → Open Editors (Ctrl/Cmd+Shift+O) searches and switches existing tabs, including dirty and unnamed editors. Previous Active Editor (Ctrl/Cmd+Shift+Y) returns to the preceding live tab without touching disk. See [workspace guide](docs/workspace.md) or [český návod](docs/cs/open-editors.md).

The Open Editors candidate pins the qualified libai #71 checkout. Local GNU/BSD headless and installed tests and relocated CONFIG checks passed; its five new native graphical tests await CI.

The Find dialog also lists bounded literal matches with **Find All Matches** (including unsaved text); jump explicitly to a result, and refresh after editing. [English guide](docs/workspace.md#find-all-results-in-the-current-document) · [Český návod](docs/cs/find-all.md).

Navigate → Find in Open Editors (Ctrl/Cmd+Shift+F) searches existing live editor buffers, including unsaved and unnamed documents, with exact-result validation. It does not search saved files on disk. Explicit preview and confirmation can replace selected listed matches in live buffers, with one Undo per changed editor and no automatic saving. [English guide](docs/workspace.md#find-in-open-editors) · [Český návod](docs/cs/find-open-editors.md).

Navigate → Find Matches in Project (Ctrl/Cmd+Shift+G) lists individual literal occurrences in the selected folder with saved/live-editor source labels and exact snapshot validation; no replacing or writing files. [English guide](docs/workspace.md#find-matches-in-project) · [Český návod](docs/cs/find-project-matches.md).
Find Matches in Project also filters already-listed results by literal displayed fields and cycles through the visible match locations without rescanning. [Guide](docs/workspace.md#find-matches-in-project) · [Česky](docs/cs/find-project-matches.md).

Both project search dialogs accept optional include/exclude file patterns before reading content. [Guide](docs/workspace.md#scope-project-searches-by-file-patterns) · [Česky](docs/cs/find-project-matches.md#omezení-vyhledávání-podle-souborů).

The Find Matches in Project candidate pins the qualified libai PR #74
checkout (Native Make #84 and C17 #190, 3/3).
Against its standard relocated CMake installation local GNU and BSD
make headless checks passed 164/164 each, and non-network CMake CONFIG
checks passed 20/20. Subsequent [Native Make #200](https://github.com/lukascernohorsky/IDE/actions/runs/51961118500)
qualified all five selected jobs, with GUI 138/138 on each Linux lane and
137/138 on Windows (one existing Unix-only exclusion), and both CMake
configurations 27/27.

File → Compare with Saved Snapshot shows bounded read-only line differences
between the last opened/saved snapshot and current editor, without reading
the disk or modifying content. [English guide](docs/workspace.md#compare-with-saved-snapshot) · [Český návod](docs/cs/compare-saved.md).

Local GNU and BSD Make AI-off/on each passed 170/170 headless tests
(100 MiB regression enabled) and 68/68 installed core tests. Relocated
CMake CONFIG passed 20/20 non-network tests; seven new GUI cases and
seven existing network-fixture cases await hosted qualification.

The saved-snapshot candidate pins qualified libai PR #75; local
GNU/BSD AI-on tests (170/170 each) and installed core checks (68/68 each)
passed against its fresh relocated package. Native GUI qualification
remains pending; see [progress](docs/progress.md#saved-snapshot-comparison-dependency-refresh).

Navigate → Bookmarks → Show All Open Bookmarks adds a bounded workspace
bookmark picker covering open dirty and unnamed editors. Jump/Remove
rechecks the live Tk mark identities, so positional bookmarks follow
ordinary edits without retargeting a recreated or deleted bookmark.
[English guide](docs/workspace.md#show-all-open-bookmarks) · [Český návod](docs/cs/bookmarks.md).

The preceding saved-snapshot Native Make #201 passed all five jobs
(145/145 GUI cases on Linux, 144/145 on Windows with one existing Unix-only
exclusion). The workspace bookmark candidate now pins the exact qualified
libai PR #76 checkout. Local strict C17 GNU/BSD Make AI-off/on passed
174/174 headless checks and 72/72 installed core checks per lane; native
GUI cases 146–152 await hosted qualification.

The Navigate menu also includes **Navigation Back / Forward** for explicit
source jumps (Go to Line, find results, bookmarks, comparison, Quick
Open and Open Editors). History is session-local and bounded; no file
contents are stored, and closed or reloaded editor locations are
discarded. [Workspace guide](docs/workspace.md#navigation-back-and-forward) · [Český návod](docs/cs/navigation.md).

Navigation candidate: local strict GNU/BSD AI-on and AI-off each passed
178 headless tests (76 core) and all installed core tests. The AI builds
consume the relocated libai #77 checkout
`4ca86fe1ff761a7b9aa17921173a65a59a79de9748f183ab235ad983ba225789`
(tree `e423661e1eea8800abbb1b484b4ae74b4feb89850d8439d523157dc411a1d721`).
libai Native #87/C17 #193 and Agent #119/C17 #225 passed all six
prerequisite jobs. Local CMake CONFIG passed 20 non-network tests; the
full hosted native lane qualifies all CMake tests and the eight new
real Tk cases, which are not claimed as locally run.

Native #203 exercised all eight new Tk cases successfully on Linux and
Windows. The older Go to Line test selected the Navigate menu's item 0,
which now means Navigation Back, so no Go to Line dialog opened. The fixture
now invokes the existing Go to Line label, as its later coverage already
does; every cursor, range, keyboard and stale-tab assertion is retained.

**Go to Matching Delimiter** and **Select Enclosing Delimiters**
provide bounded explicit navigation/selection of nested braces,
parentheses and square brackets in the live editor. C/C++ mode
uses conservative lexical shielding; other file types use literal
matching. [Guide](docs/workspace.md#matching-delimiters-and-enclosing-selection) · [Český návod](docs/cs/delimiters.md).

Delimiter candidate: strict local GNU/BSD AI-on and AI-off each passed
186 headless tests (76 core, 25 syntax), and relocated installed core
and syntax checks. The AI builds consume the exact relocated libai #78
checkout `f455fd20e6b492bdd9f373b04b7903f393c525147f4d54c25cc88e41b30f3a27`
(tree `e6e00ace6c72c229441b38577f8f860932afb74eb2ccd0148161713367b6ef6b`).
libai Native #88/C17 #194 and Agent #120/C17 #226 passed 6/6.
CMake CONFIG locally passed 20 non-network tests; the six new actual
Tk cases await hosted qualification.

The reviewed multi-editor replacement candidate consumes exact libai #79
checkout `2f6c7c059544d2066f24df97c7c2d9cecb72dac17832fe3d09b0586b05f37a71`
(tree `00247affd19f30f5dd1dee0ba4202d66b9a31d9cec39af9900179fd933dbb59a`). Its three hosted C17/Native Make
jobs and Agent #90's three jobs passed. Local GNU/BSD AI-on and AI-off
IDE builds passed all 190 headless Tcl scenarios, including 38 search
cases, plus installed tests. This candidate includes seven new native Tk
replacement scenarios; their hosted qualification is pending.

**File → Review Open File Changes** explicitly checks the first 64
named open tabs against their remembered bytes, with a 1 MiB per-file
and 4 MiB aggregate read budget including an end-of-file sentinel.
It distinguishes unchanged data, text changes, BOM/line-ending-only
changes, unsupported text and missing/unavailable/limited files.
The list keeps only editor/path identities. **Compare with Current
Disk** separately reads the current regular file in the existing
read-only comparison UI and refuses stale navigation after a disk or
editor change. Refresh is explicit; the saved-snapshot comparison,
undo, buffer content, and save/reload conflict policy are unchanged.
Reads are synchronous and may take time on a slow filesystem. Metadata
checks detect common concurrent changes but do not guarantee race-free
filesystem confinement. No automatic reload, provider, or VCS command
is involved.

Prior IDE #109 subsequently passed Native Make #206 on all five lanes
(173/173 Linux Tk and 172/173 Windows with the previously documented
Unix-only skip). The explicit disk-review candidate uses the exact libai
#80 checkout `51605fc710279f3d0808c64b4d4df2d0a4b2145205024d90f2d0285c2873ae3f`
(tree `a11a3e890696e816e81b884074ee4c3b5721ba5c5975de596ee169375d2b6b65`).
Its Native Make #90 and C17 #196 passed 3/3 including the effective
version and package verification. All local GNU/BSD AI-on/off IDE lanes
passed 195 headless Tcl scenarios, including 81 core and 38 search,
plus installed core tests. CMake CONFIG passed 20 non-network tests
locally; four new Tk cases and the remaining native qualification
await hosted results.

Editor tabs can be pinned for the current IDE session using their context
menu or File → Pin / Unpin Current Tab. Pinned tabs stay at the left,
move only inside their group, and are protected from middle-click and
bulk Close Others/Close Right/Close Unpinned. Explicit Close Tab, Close
All Tabs and Quit retain the ordinary unsaved-change decisions. Pinning
does not save or persist a document, and reopening a closed editor starts
unpinned. File → Close Saved Unpinned Tabs removes only named, unpinned,
unmodified editors that match their remembered saved snapshot. It leaves
unnamed and edited tabs open, with no disk access or save/discard prompts.
[Guide](docs/workspace.md#close-saved-unpinned-tabs) ·
[Česky](docs/cs/navigation.md#zavření-uložených-nepřipnutých-karet).

Per-editor **Indentation Settings** offers explicit widths of 2/4/8,
optional literal indentation on Enter and optional spaces on Tab.
Makefile recipe tabs remain literal; settings are session-local and
the default key behavior is unchanged.
[English guide](docs/workspace.md#indentation-settings) ·
[Český návod](docs/cs/indentation.md).

### Project-tree creation

Use **New File** or **New Folder** above the tree to create one empty entry
in the captured directory without overwriting existing files or changing
other open editors. [English guide](docs/workspace.md#create-files-and-folders-from-the-project-tree) · [Český návod](docs/cs/project-create.md).

### Workspace layout

Project → Save/Open Workspace Layout explicitly saves and restores a
project-relative list of named files, cursor positions, pins and active
selection; no document text is stored or overwritten, and existing dirty
editors are retained. [Details](docs/workspace.md#workspace-layout-metadata-only) /
[česky](docs/cs/workspace-layout.md).

### Build Settings

Project → Build Settings displays the bound workspace and supports explicit
Reload, discard confirmation and stale-file protection. Build, Run and Clean
recheck the approved command, draft, workspace and disk snapshot before
launch. See [workspace](docs/workspace.md) / [česky](docs/cs/build-settings.md).

### Build Diagnostics

Open **Project → Build Diagnostics** or the Diagnostics button in Build
Output to review ordinary GCC/Clang and MSVC source diagnostics from
the latest user-run task. The read-only list recognizes complete plain
compiler lines, keeps at most 65,536 Tcl characters of output and shows
at most 200 matching diagnostics. Refresh while a task is running or
after its output changes. Select **Open Source** to navigate to a
regular file inside the captured workspace at its logical line start;
compiler columns are displayed as hints, not assumed to be character
offsets. Relative source paths are resolved against the task root.
Stale workspace/rows, missing, outside, metadata, symlink-replaced or
oversized unopened paths are refused. Existing dirty editors are reused
without saving or changing their text. No command, AI request or save is
performed by the diagnostic navigator.

Draft pull requests do not start platform or macOS build jobs automatically;
a ready-for-review pull request starts the applicable checks. Explicit
`tests/ide-native-qualification-*` and `tests/ide-macos-qualification-*`
branches allow one targeted qualification run when needed. macOS PR tests
are limited to source, build and test changes. Main-branch and manual
qualification remain available.

### Document Outline

Navigate → Document Outline lists bounded lexical Markdown headings,
Tcl procedure candidates and conventional C/C++ function definitions
in the current live editor. Filter the list and navigate by logical
line without opening, evaluating or saving source files. Refresh
after text or editor changes. [Workspace guide](docs/workspace.md#document-outline) · [Český návod](docs/cs/outline.md).

Navigate → Project Symbols searches bounded lexical definitions in named
live editors and saved project files, filters without rereading and verifies
exact source before jumping. [English guide](docs/workspace.md#project-symbols) · [Český návod](docs/cs/project-symbols.md).
Document Statistics (View menu) reports bounded live-buffer and selection counts without saving. [Guide](docs/workspace.md#document-statistics) · [Česky](docs/cs/document-statistics.md).
Review Whitespace locates individual spaces, mixed indentation and long-line findings in the live buffer. [Guide](docs/workspace.md#review-whitespace) · [Česky](docs/cs/whitespace-review.md).
Next/Previous Saved Change (Navigate, F4/Shift+F4) cycles through current saved-snapshot change regions without a dialog or disk access. [Guide](docs/workspace.md#move-between-saved-changes-directly) · [Česky](docs/cs/compare-saved.md#přímý-přechod-mezi-změnami).
Revert Saved Change restores a single exact remembered-snapshot region after confirmation, with one Undo and no automatic save. [Guide](docs/workspace.md#restore-one-exact-saved-change) · [Česky](docs/cs/compare-saved.md#obnovení-jedné-uložené-změny).

The project tree also offers a session-local literal filename filter; see [workspace navigation](docs/workspace.md#filter-the-project-tree).

- [Defensive qualification](docs/defensive-qualification.md): optional Linux stack-frame and instrumented regression checks.
