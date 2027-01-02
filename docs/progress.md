# Development progress

Last reviewed: 2026-12-31. Current development version: 0.1.0 (unreleased).

## Native process rejected-spawn ownership observation (2027-01-02)

Exact candidate `96e36eed97b290a4585c889f62067eb8e05be4bd`:
macOS extended OS CI #15 job 165002309448 confirmed all six ordinary
native argv/byte/cwd/session/descriptor/signal launches, both exact
ENOENT rejections with no process handle, parent cwd and descriptor,
and zero Darwin atfork calls (the actual fork control counted one).
Only the immediate post-rejection `waitpid(-1, WNOHANG)` checks
returned zero; the final ECHILD check returned less than one
millisecond after the second such receipt. Apple's published XNU
source describes the kernel's internal reaping of failed spawned
processes. The observation is consistent with that cleanup becoming
visible asynchronously, not proof of an unreaped process.

The standalone native test allows at most one second on a monotonic
clock for ECHILD after each exact failed Darwin spawn; no other
platform or successful-launch/final ownership check receives this
grace. A returned PID (which waitpid reaps) is still a failure, as is
a child still pending at the deadline or any unexpected wait error.
There is no production process code change or global wait in IDE.
Real control children prove that the observer rejects one still alive
at its deadline and distinguishes a PID it actually reaps; a final
strict ECHILD check remains mandatory.

## Native process fixture phase receipts (2027-01-02)

Extended OS CI #14 macOS job 164994410863 compiled the native fixture
and exited with its generic failure (not an external timeout). There
was no per-command error line, so the existing trace does not establish
which postcondition failed. The fixture now reports each ordinary
batch/pipe argv and binary-output check independently, the pre-exec
timeout/EOF/error values, exact ENOENT rejections, parent cwd and
descriptor ownership, and no-child checks before and after each
rejection. An actual fork provides a positive control for the atfork
counter; a supported Darwin ordinary spawn must still count zero.
No assertion or platform is skipped. A poll timeout is confirmed
against the absolute monotonic deadline rather than accepting an early
return. The production spawn/fork selection is unchanged pending the
actual Darwin receipts.

## macOS ordinary process launch and bounded acknowledgement (2027-01-02, IDE-02/IDE-04)

Exact candidate `36afd44b77b031818fa245ae2abf703cde895a11`,
[extended OS CI #13](https://github.com/lukascernohorsky/IDE/actions/runs/53264481329). Nine of ten native
platforms passed. Initial macOS job 164950714484 timed out at the final
installed CMake-off `gui-vcs-bk-style-1` (180.24 seconds), despite the
identical native and source CMake instances passing in 5.16/6.20 seconds.
Its isolated rerun job 164963593558 passed those GUI instances including
the installed one, but timed out in **headless source CMake-on
`vcs-merge-2`** at 180.11 seconds. The actual native trace identifies
the last event at 08:29:25.013 UTC: `VCS native enter: start`, after
eleven successful start/release pairs in the first conflict operation.
There was no matching leave receipt before the CTest deadline. This
is a synchronous native launch stall, not a proven modal/UI stall or
an excessive aggregate test timeout. The trace cannot distinguish
a stuck OS fork from a pre-exec child or the acknowledgement read.

The narrow production mitigation is to use Darwin native
`posix_spawn` for ordinary batch/pipe launches when the SDK/compiler
and runtime support the required cwd, SETSID and CLOEXEC-default
facilities. The child receives exact stdio/argv/cwd, an independent
session and process group, normal signal settings and no unrelated
inherited descriptors. No shell, parent cwd mutation, new GUI
dependency, or VCS authorization change. Actual PTY and unsupported
SDK/runtime retain fork. The fork acknowledgement uses a monotonic
ten-second bound, reports errors and reaps only the owned child; this
is specifically the pre-exec pipe wait, not a command-runtime timer
or a guarantee against a stalled OS fork/spawn call. The original
180-second external VCS/GUI fixture deadline and all real assertions
remain unchanged. A 60-second asynchronous test-operation watchdog
fails the fixture itself (not a catchable expected refusal); the
largest completed operation observed in the retry trace was 11.9
seconds. Non-sensitive phase receipts now distinguish synchronous Git
setup, asynchronous conflict/resolution, GUI layout/graph and cleanup.

Local Debian 13, Tcl/Tk 8.6.16: real AI-off Native Make passed 534/542
Tcltest cases (eight expected skips, zero failures). The exact mixed
conflict case passed with the new trace, and the final source and
installed process 12/12, PTY/terminal 10/10 and installed mixed merge
case all passed. AI-on CMake Debug with split native VCS cases and the
exact pinned libai `df1f8ef388fa3b63a9e293a950e2c6f325739e1f57a7fbeccecd8711f3bd30b8`
completed 59/65 actual CTest cases (six BitKeeper prerequisite skips,
no failures), including the exact mixed conflict in 15.80 seconds.
Installed AI-on process/terminal/mixed merge also passed. Strict
C17 -Werror and UBSan native regression passed: six real batch/pipe
starts, exact argv/bytes/cwd/session/group/default signals, parent
descriptor ownership, no leaked child or inherited probe descriptor,
missing executable/cwd rejection and bounded ready-pipe EOF/error/
timeout. The final native fixture was repeated after the reaping/
descriptor assertions in both Native Make and CMake. The Darwin-specific
branch requires actual macOS CI; its fixture asserts no application
atfork handler executes on the supported ordinary spawn path. No
local Aqua regression or full matrix pass is claimed.

## Tk 9 terminal selection priority qualification (2027-01-02, UI-N03 / IDE-02)

[Extended OS CI #12](https://github.com/lukascernohorsky/IDE/actions/runs/53258965302)
on exact candidate `4d0f9ad9cdd26ef5846db64cd7f696bd71378daa`
passed eight of ten native lanes. The macOS job 164933330896 and FreeBSD
Tk 9 job 164933331044 failed only `nativeui-appearance-gui-9`. Both
returned the expected dark terminal background, disabled state, unchanged
cell contents/ranges, readability and exact ANSI ranges. The last tag
was the toolkit's `tk_rtl_right` rather than `sel`; absolute last-tag
ordering was an incorrect cross-version test assumption.

The test now requires `sel` to have higher priority than **every**
application foreground tag fg0–fg7 and caret, before and after the
appearance change. It selects the actual range covering both ANSI
colors and the block caret, checks the exact unchanged selection and
tag ranges and verifies overlapping tags at each covered cell.
Active/inactive selection contrast is checked in addition to the prior
terminal and caret checks. Tk-internal directional tags are left alone;
no production code or tag behavior is changed. The pure model accepts
Tk 8 and Tk 9 orderings and rejects a missing selection, missing ANSI
tag, inverted priority and caret overriding selection.

Actual Debian 13/TclTk 8.6.16 source and staged-installed appearance
tests passed 25/26 (only the Windows registry skip), terminal 10/10
in each form, Tcl syntax and patch checks passed. The previous local
Xvfb socket restriction remains; the corrected actual Tk 9 test
requires hosted qualification. No stable promotion yet.

## Initial IDE dialog palette and native menu lifecycle (2027-01-02, UI-N03/UI-N04/UI-N07 / IDE-02)

Based on qualified main/develop
`6c24fc9f4a98c554b4205618f98ea3fc32d4e0da`, whose
[extended OS CI #11](https://github.com/lukascernohorsky/IDE/actions/runs/53253091557)
passed ten native lanes and summary, including the previous contrast
fixture in all three modes. The app-owned dialog, Text and menu
constructors now initialize the selected palette before layout. A
specific widget-command deletion trace drops each ownership record;
rebuilding a dialog/menu cannot pick up stale options. On Windows/Aqua
System menus retain or restore the last unmodified toolkit options,
then allow later native changes without redundant writes. Native dialogs
and generated classic preview widgets retain their own settings. The
terminal keeps its intentionally dark ANSI background and readable
foreground/caret across app theme changes. See the [native appearance
plan](native-appearance-plan.md). No new dependencies, global option
changes, shared nativeui snapshot change or generated runtime change.

Local Debian 13, Tcl/Tk 8.6.16, actual AI-off and AI-on
`ci/run.tcl --stage=...` each passed all available source and staged
installed tests: respectively 888/898 and 926/938 Tcltest cases (zero
failures, ten and twelve expected skips across both forms), plus
AI-on context, local HTTP bridge and async completion/cancellation
fixtures. The exact already-qualified libai
`df1f8ef388fa3b63a9e293a950e2c6f325739e1f57a7fbeccecd8711f3bd30b8`
(tree `f2b6f5a25eab545672db62626ff319e82e21d07e9a36fa66637b3be0f5afcf83`)
was built and installed; existing workflow pins are unchanged. A final
native-menu refinement prevents old toolkit values from overwriting
live System settings and adds the dedicated regression; the final
appearance suite passed 24/25 on **both source and installed forms in
each AI mode**, with only the Windows registry test intentionally
skipped locally. Tcl syntax completeness and patch whitespace checks
passed.

Real GUI tests are attached to the existing all-profile source/staged
appearance matrix: Go/Find/recreated menu, external Tk widget ownership,
actual designer source versus generated native preview, and an inert
terminal screen (no command or subprocess launch). Local isolated Xvfb
could not establish local/Unix display sockets; no local graphical
pass or actual native pixel parity is claimed. Next gate: the exact
candidate's native OS/toolkit CI matrix. No stable promotion yet.

## IDE syntax and selection contrast (2027-01-02, UI-N03 / IDE-02)

Candidate based on qualified main/develop
`690ca018a1c40183a4470fd5daffd86d31dea0ec` (the
[extended OS CI #10](https://github.com/lukascernohorsky/IDE/actions/runs/53227193766)
baseline passed all ten native lanes and summary, including Full HD
where the runner had a 1920×1080 display). The old Nord keyword
contrast was 1.77:1 and the normal System accent with black text
4.46:1. The IDE-owned syntax palettes now use light or dark colors;
active and inactive selection use a contrast-aware foreground.
Existing editor tags and selected saved-comparison hunks are recolored
in place, without changing text, cursor, selection, lexical ranges,
undo or native ttk theme selection. Plain Notepad remains unhighlighted.
See the [appearance plan](native-appearance-plan.md).

On local Debian 13, Tcl/Tk 8.6.16, actual AI-off and AI-on native
builds and `make check` each passed 529/537 (zero failures; one
optional large document, one Windows registry and six unavailable
BitKeeper cases skipped). The appearance model passed 20/21, including
the three new contrast checks; its sole skip is the Windows registry
adapter. The actual AI-on `ci/run.tcl --with-libai=... --stage=...`
entry point completed with the staged-installed checks, AI config
13/13 and catalog 6/7 (one existing noRank skip) in both source and
installed forms; context, local HTTP bridge, async completion and
cancellation fixtures exited successfully. The exact already-qualified
libai revision
`df1f8ef388fa3b63a9e293a950e2c6f325739e1f57a7fbeccecd8711f3bd30b8`
(tree `f2b6f5a25eab545672db62626ff319e82e21d07e9a36fa66637b3be0f5afcf83`)
was built and installed locally and is pinned in both existing
workflows; the [SDK CI #11](https://github.com/lukascernohorsky/libai/actions/runs/53233865951)
already passed seven native lanes and summary. No libai API or GUI
dependency change. Workflow YAML parsed, Tcl scripts were complete,
and the patch passed whitespace checks.

Actual GUI contrast/readonly comparison regressions are wired into the
existing source and staged three-profile native appearance suite, but
local Xvfb could not establish local/Unix display sockets; no local
graphical pass is claimed. Next gate: exact candidate's hosted matrix,
all available native profiles and toolkit versions without weakening
existing coverage. No stable promotion yet.

## Coordinated stable development baseline (2026-12-30)

The qualified IDE baseline is [`stable/ci-2026-12-30`](https://github.com/lukascernohorsky/IDE/tree/stable/ci-2026-12-30), exact commit `26e06aaccd076853321703aefd7fb2aafcfb1c1e`. Post-integration CI passed 11/11 jobs: [Build and test #355](https://github.com/lukascernohorsky/IDE/actions/runs/52854321482) (5/5), [Native Make #373](https://github.com/lukascernohorsky/IDE/actions/runs/52854321522) (5/5), and [macOS #335](https://github.com/lukascernohorsky/IDE/actions/runs/52854321556) (1/1). A stable development snapshot is not a public release.

| Repository | Exact tested stable revision | Hosted jobs |
| --- | --- | --- |
| IDE | [26e06aaccd076853321703aefd7fb2aafcfb1c1e](https://github.com/lukascernohorsky/IDE/tree/stable/ci-2026-12-30) | 11/11 |
| Agent | [fa995a6c807ae5714b54b53ca9991d11765e006abce363f6b098dd0c0eaa3ccf](https://github.com/lukascernohorsky/agent/tree/stable/ci-2026-12-30) | 4/4 |
| libai | [30ac97d8347cb30a6b5892f3b1802d2c3de23b3294f50019fff27bbc4228c296](https://github.com/lukascernohorsky/libai/tree/stable/ci-2026-12-30) | 3/3 |

All 18 post-main jobs passed before creating the three matching stable refs; the previously retained stable refs were not rewritten. Linux AI-on Native Make jobs verified the exact libai checkout above; GNU make CMake runs passed 30/30 twice. FreeBSD 15.2-RELEASE kernel and userland were verified in the final dedicated desktop job, with CTest 13/13 and native GUI events 232/232. Windows native GUI events passed 231/232 (one platform skip). Linux native lanes and macOS passed designer 147/147, designer-ui 38/38 and GUI events 232/232. macOS #335 registered 43 CTest cases after the split VCS timeout correction: 37 executed, six optional BitKeeper skips, zero failures; the standalone VCS/native GUI suites also passed their available cases. The designer-ui suite passed 38/38 including the native Aqua resize assertion.

The four Linux Native Make lanes and macOS ran VCS 26/32 and GUI VCS 6/12 (six optional BitKeeper-dependent skips in each suite). Windows and the FreeBSD, NetBSD and OpenBSD desktop lanes ran VCS 7/32 (25 skips); native Windows GUI VCS ran 0/12. Missing prerequisites are not successful tests. Full backend qualification on every platform remains outstanding.

IDE's original Git GUI and the native BitKeeper launcher integration are in this baseline. IDE can finish an already initiated conventional two-parent Git merge after explicit review, but cannot start merges or perform automatic remote operations. Full native BitKeeper prerequisites, remote operations, actual AI provider acceptance, non-Linux AI-on qualification, Android/ChromeOS, agent permission/review integration, remote/LSP/DAP and browser-preview qualification remain outstanding. Prior entries below are historical evidence for the named exact candidates; their statements about pending tests and promotion status describe that point in time, not the current stable state.

## Difftool context, search and synchronized Revtool (2026-12-30, IDE-06)

Continues draft [PR #177](https://github.com/lukascernohorsky/IDE/pull/177)
from remote `21b617d49cd8d62e6f9805b6ca65962483852bc8`, exact local
tree `516176cdfe5e698f9f5e66985184e0a4bb88f4af`. Previous candidate
passed 476/476 locally in each GNU make/bmake x AI off/on lane, and
[Tcl/Tk 9.0.3 CI 52828753169](https://github.com/lukascernohorsky/IDE/actions/runs/52828753169)
passed CTest 12/12 (VCS 22 passed/6 BK-dependent skips, native Tk VCS
5 passed/6 BK-dependent skips; optional 100 MiB test skipped there).
Main `3fbd34758138aaf4e1cad5c9ffc881d23b6106d3` last push build/macOS
were cancelled (51259379071/51259379126), not running or a qualification
of this draft. Issue #6 stays open, no main/master/stable promotion.

Original Apache-2.0 Difftool now obtains compact/full text context from
real native Git with allowlisted exact/eol/amount/all whitespace modes.
Captured live or fixed-revision sources, async refresh with stale-close
guard, explicit failure retaining the previous patch, changed-run
navigation inside full hunks, literal side-specific bounded search and
keyboard shortcuts. The staged commit-review patch remains immutable;
search and navigation work there but context/whitespace re-comparison
is disabled. Binary/combined/metadata changes remain raw, and aligned
rendering is limited to 16,000 patch lines and existing 512 KiB output
limit. Final-newline markers preserve old/new alignment. Revtool DAG now
shares list scrolling/heading and supports wheel and Enter navigation.
The actual native BitKeeper source was consulted for behavior, no code
or assets reused; BitKeeper dispatch unchanged.

Intermediate local Debian 13 AMD64 / Tcl/Tk 8.6.16 / Git 2.56.1: actual
VCS 30/30 and real Tk VCS 12/12 including installed native BitKeeper
GUI tools and a 32-revision scroll alignment test. Final exact candidate
adds newline marker regression, real whitespace/root/oversize context
regressions and search prefix handling. Exact published implementation
`d9ae195382fa6ac0d5ea41e020598d6c86dcf69d`, local
`2a3b77e4e849d3da0e671bd365d2222696c66ab0`, matching tree
`2706b545be6c369e0da2797527072d50504dbaf6`: all four GNU make/bmake
AI off/on lanes passed 480/480 (32/32 actual VCS; zero skips or failures),
C native argv/bytes passed; 100 MiB document exercised. Shared fresh HOME
for the four concurrent temporary repositories avoids separate BitKeeper
uniqdb servers fighting the host-global lock. Both GNU make AI modes
passed real Tk VCS 12/12 (all installed BitKeeper native GUI tools),
events 232/232, designer 38/38 and GUI exit 1/1. Actual Tk screenshot of
full text context, whitespace mode and highlighted search inspected.

Targeted [CI 52834902164](https://github.com/lukascernohorsky/IDE/actions/runs/52834902164)
on that exact implementation: Windows Tcl/Tk 8.6.18 CTest 12/12,
VCS 25 passed/7 skipped, Tk VCS 6 passed/6 skipped; Tcl/Tk 9.0.3 CTest
12/12, VCS 26 passed/6 skipped, Tk VCS 6 passed/6 skipped. Hosted
BitKeeper-dependent tests skip (also Unix mode on Windows). FreeBSD
15.2-RELEASE VCS 26 passed/6 skipped, CTest 12/13; two existing runtime
locale tests failed restoring LC_ALL precisely before Tk (native GUI
step not reached). This exposes a compatibility regression from the
previous Tcl 9 hint-lifetime repair, rather than a Difftool failure:
FreeBSD Tcl 8.6 can update environ directly and libc getenv still
reports the temporary hint after the Tcl env trace. Do not ignore it.

Follow-up fix restores inherited LC_ALL with native setenv/unsetenv
first, then invokes Tcl's traced array operation to resync env from
native environ; verifies both views, distinguishing absent/empty.
This avoids the earlier unsafe sequence of native unsetenv followed
by an element unset on a stale Tcl array. Regression additionally
checks the three locale variables in a real child process. Actual
Debian Tcl/Tk 8.6.16 core 151/151, including 100 MiB document and Unicode
executable paths. FreeBSD-only and Tcl 9-only qualification retries
are required; Windows does not compile the Unix restoration path, so
no repeat Windows/macOS job. No main/master/stable promotion.

Final qualified implementation `177731a7524958b60963f78d3da25f3339e11f75`
(local `8d60c4574d5fc7b4017473d1ab6f060b15fe0466`, exact matching tree
`97164698993ce1b3d044b1c935386c7d8f68afd4`): GNU make and bmake,
AI off/on **480/480 each**, no skipped or failed tests; actual VCS 32/32,
native C argv/bytes passed; 100 MiB document enabled. Real native Tk VCS
12/12, events 232/232, designer 38/38 and GUI exit 1/1 in both GNU make
AI modes, zero skipped; actual installed BitKeeper native GUI tools
exercised on Debian.
[FreeBSD-only CI 52836084530](https://github.com/lukascernohorsky/IDE/actions/runs/52836084530)
passed FreeBSD 15.2-RELEASE kernel and userland, Tcl/Tk 8.6.18 CTest
13/13, core 150 passed/1 optional large-document skip, VCS 26 passed/6
BitKeeper-dependent skips, native Tk VCS 6 passed/6 skips. Both locale
regressions now pass.
[Tcl 9-only CI 52836065637](https://github.com/lukascernohorsky/IDE/actions/runs/52836065637)
passed Tcl/Tk 9.0.3 CTest 12/12, core 150 passed/1 optional large-document
skip, VCS 26 passed/6 skipped, native Tk VCS 6 passed/6 skipped.
Windows CTest 12/12 still refers to `d9ae195382fa6ac0d5ea41e020598d6c86dcf69d`
before the Unix-only restoration change. No exact Windows 10 or macOS
qualification; no release promotion. Documentation-only follow-up does
not change the qualified executable source. Next: three-way merge
alignment with per-conflict selection preserving adjacent context,
literal revision filters and complete-context viewing of fixed reviewed
trees without altering the immutable commit patch. Remote operations
and unsupported sequencer shapes remain separately out of scope.

## BitKeeper-style Git GUI and existing merge completion (2026-12-30, IDE-06)

Continues draft [PR #177](https://github.com/lukascernohorsky/IDE/pull/177)
from verified remote head `a051ccce3f4ecefc1ba0d45297900066d078e0f6`
(matching tree `ce2f65e838d766fc327c8a9559ad264d8d4cb3f7`). No main,
master or stable update. Issue #6 stays open.

New original Apache-2.0 native Git Difftool with aligned colored hunks,
line numbers, synchronized scroll, file and difference navigation, binary/
metadata messages and original patch; shared by the commit and changeset
views. Revision tool now has a selectable canvas DAG of actual parent IDs;
changeset view has adjacent file/patch panels. Merge tool has synchronized
input scrolling and conflict marker navigation. These are original views
following the BitKeeper workflow, not imported code or a pixel-matched clone.

Existing conventional two-parent Git merge completion now includes text,
binary, add/add, modify/delete and executable-mode conflict resolution,
explicit exact-side choice and deletion only for an explicitly selected absent
stage. Finish merge reviews the immutable tree and both parents, revalidates
under the index lock, updates the original branch with CAS, and clears merge
metadata using native `merge --quit`. Ref/cleanup failure is explicit; no
automatic merge, reset, remote operation, history rewrite, hook or signing.
Octopus, autostash, squash and other sequencer operations are not supported.

Exact implementation candidate: local `16ce62f934e4f1e97bdd3e0439a41a7cc4a0db65`,
published `147cfe4a6d29b51ce5f9176c01357cd2bec880b4`, matching Git tree
`e695229fff17bb3720491fe51eec659b1ab7bc35`. Isolated source archives were
tested on Debian 13 AMD64 Tcl/Tk 8.6.16 with actual Git 2.56.1, BitKeeper CLI
and all seven native BitKeeper GUI applications. Embedded AI mode was checked
for each build, including the standalone qualified libai installation.

| Local lane | Tcl headless | VCS subset | C native argv/bytes |
| --- | ---: | ---: | ---: |
| GNU make, AI off | 474/474 | 27/27 | pass |
| GNU make, AI on | 474/474 | 27/27 | pass |
| BSD make, AI off | 474/474 | 27/27 | pass |
| BSD make, AI on | 474/474 | 27/27 | pass |

Native Tk on both GNU make AI modes: VCS 11/11, GUI events 232/232,
designer 38/38; zero skipped. Existing `gui-exit.test` 1/1 when invoked
as prescribed using `tclsh`, not the IDE executable. The first headless
fixture lacked an isolated BitKeeper HOME directory; corrected rerun passed.
The 100 MiB document round trip was enabled in every headless lane.

Targeted [CI 52824919819](https://github.com/lukascernohorsky/IDE/actions/runs/52824919819)
on the exact implementation SHA: FreeBSD 15.2-RELEASE kernel and userland,
Tcl 8.6.18, CTest 13/13; VCS 21 passed / 6 skipped, native Tk VCS 5 passed /
6 skipped (BitKeeper absent on runner), zero failures. Windows in progress
at this record. Tcl/Tk 9.0.3 sources built and installed, but qualification
stopped before the IDE build because Tk's generated library filename is
`libtcl9tk9.0.so`, not `libtk9*.so`. The workflow now reads the generated
Tcl/Tk configuration file names and supports single-platform retry suffixes
so completed jobs need not be repeated. No macOS dispatch. Hosted results
qualify the tested implementation commit, not later source modifications.

Visual inspection using actual captured Tk widgets confirms the aligned
diff and clickable graph. Further refinements: improve read-only combo box
contrast and match the native check-in tool's upper file/message and lower
patch arrangement more closely, retaining safe explicit Git index review.

Follow-up after all jobs in 52824919819 finished: Windows CTest 12/12,
headless VCS 20 passed / 7 skipped (BitKeeper absent, Unix mode constraint),
native Tk VCS 2 passed / 6 skipped / 3 failed. Failure evidence: Windows
system autocrlf affected direct fixture Git but the IDE intentionally uses
repository-local configuration; native Tcl text writes produced CRLF and
Git emitted an LF/CRLF conversion warning which Tcl `exec` treated as an
error. The GUI fixtures now explicitly configure repository-local autocrlf
and write deterministic LF, with an independent real committed-CRLF blame
regression preserving exact bytes. Actual local Tk VCS 11/11 even with
isolated test HOME global autocrlf=true. No assertions removed.

Actual BitKeeper native GUI and Git Tk screenshots were inspected. Git now
has a dedicated resizable Citool review with file tree, commit message and
right-side actions above complete patch, exact file-to-patch navigation,
themed readonly combo contrast, and parent DAG aligned to actual tree row
metrics. The staged index remains immutable throughout review.

Refined implementation: local `3f73dd1e69942981082d466877828bc6a2287854`,
published `12d27839f77d8783cf5e186d288e14139f04e608`, exact matching tree
`5e0ad7677c672a2ac7d1ade8c30a9feb2645cf87`. All four native make lanes
(GNU/BSD make, AI off/on) passed 475/475 Tcl tests, including 28/28 actual
VCS, 100 MiB document and C native argv/bytes fixture, zero failures or
skips. Real Tk VCS 11/11, event 232/232 and designer 38/38 passed in both
AI modes under isolated test HOME with global autocrlf=true. Tcl GUI-exit
fixture 1/1. No source/asset reuse or runtime dependencies.

Targeted [CI 52826700125](https://github.com/lukascernohorsky/IDE/actions/runs/52826700125)
against that exact refined SHA: **Windows passed**, CTest 12/12, VCS 21
passed/7 skipped, Tk VCS 5 passed/6 skipped; **FreeBSD 15.2-RELEASE passed**,
CTest 13/13, VCS 22 passed/6 skipped, Tk VCS 5 passed/6 skipped.
The skipped tests were BitKeeper-dependent and Unix executable mode on
Windows; neither runner installed BitKeeper. The Tcl/Tk 9.0.3 job built the
IDE and ran CTest but failed core, designer, and VCS (9/12 CTest passed):
Tcl 9 removed `string bytelength`, and system encoding initialization is
deferred beyond the former temporary C/POSIX locale hint.

Compatibility fix: replace all deprecated byte-length uses throughout IDE
with the exact external UTF-8 byte-array length, including limits on VCS
messages/patches and designer literals/source. Add astral-character and NUL
boundary regression. Keep the UTF-8 locale hint through Tcl_Init, restore
inherited LC_ALL via Tcl's traced env array before Tk/bootstrap, preserve
absent versus empty and other locale variables. Actual Tcl 8.6.16 core
151/151 (including C/POSIX startup and Unicode executable paths) passes.
The first local restoration attempt used libc unsetenv before Tcl's trace;
corrected rerun passed. A Tcl 9-only qualification retry is required, not
another full hosted matrix. Win/FreeBSD qualification above applies to the
refined implementation SHA, not this subsequent compatibility fix.

The full local matrix on published `eb334f9d44ce1935cf45c13486405f2b29029a0d`
(tree `78cab552d308f0f4331f3c1a1d6395831e7733ed`) passed 476/476 Tcl tests
in each of the four GNU/BSD make AI off/on lanes, with 28/28 actual VCS
tests and 100 MiB document. Real Tk VCS 11/11, events 232/232, designer
38/38, and GUI exit 1/1 on both GNU make AI modes.
[Tcl 9-only CI 52827962303](https://github.com/lukascernohorsky/IDE/actions/runs/52827962303)
then passed core and VCS (22 passed, 6 BitKeeper-dependent skips),
11/12 CTest; designer failed nine tests due solely to removed
`-encoding binary` alias. All three remaining occurrences now use
portable `-translation binary`; the file-save regression checks exact
UTF-8 bytes including Czech and astral characters. Retry only Tcl 9.

## Original Git GUI tools (2026-12-30, IDE-06)

Continues draft PR #177 on `draft/ide-local-vcs-workflow-20261230`, previous
remote head `d33b0a10a4a9cdc5f387fa160f474cd17b771854`. The previous remote
tree `aba541627dbd73849f366b9957f9f2eb123676f6` matches the local development
base. Main `3fbd34758138aaf4e1cad5c9ffc881d23b6106d3` last push CI jobs
were completed/cancelled, not a qualification of this candidate. No main,
master or stable promotion.

The shared panel now exposes original Apache-2.0 Git staging, unstaging,
exact index review, HEAD/index/working-tree diff modes, structured revisions
and topology graph, changeset file/diff drilldown, blame, local branch
creation/switching and manual three-stage text conflict resolution. All
operations use the existing asynchronous argv bridge; write operations
require explicit confirmation, and status is refreshed after completion.
BitKeeper native tools retain precedence and remain independent. Six
specific upstream Apache-2.0 BitKeeper GUI headers, LICENSE and NOTICE were
reviewed: no upstream source or assets copied; no Gitk/git-gui code used.
See [English](vcs.md#ide-native-git-graphical-tools) and
[Czech](cs/vcs.md#vlastní-nativní-git-gui-v-ide) documentation.

Real Git tests add unborn-index unstaging, diff mode separation, annotated
tags and graph, first-parent/root changesets, blame, staging a rename,
binary diff, branch confirmation/dirty/ignored-file guards, hook suppression
and conflict refusal/stale snapshots/manual resolution. Native Tk tests
exercise the new views and both installed backends in one actual repository.
Initial Debian 13 AMD64 / Tcl/Tk 8.6.16 execution: VCS 20/20, Tk VCS 9/9
(including all native BitKeeper GUI tools).
Windows 10+, FreeBSD 15.2-RELEASE, Tcl/Tk 9.x and macOS not yet qualified
against this candidate. No CI dispatch for macOS. No automatic push/pull,
merge, reset or history rewrite. Completion of already-started Git
merge/rebase/cherry-pick commits, non-three-stage/binary conflicts, and
more permissive repository configurations remain outstanding.
Qualification of implementation commit `264ddf0990dcc3e82fb0646a363b9056838d42df`
(local) / `3b7faaeb3b6fe23bc74c998e4e0fcdb3d945e56e` (published),
exact matching source tree `de0f0d03b24a9e65089742afc4ce02fcfa6ab836`:

| Debian 13 AMD64 local lane | Tcl tests | C argv/byte fixture | VCS subset |
| --- | ---: | --- | ---: |
| GNU make, AI off | 467/467 | pass | 20/20 |
| GNU make, AI on | 467/467 | pass | 20/20 |
| bmake, AI off | 467/467 | pass | 20/20 |
| bmake, AI on | 467/467 | pass | 20/20 |

No failed or skipped Tcl tests in those four lanes (including 100 MiB
coverage, `IDE_TEST_LARGE=1`). The headless core/test sources did not
change during the four-lane run; final Tk-only menu/indicator/refresh
refinements were exercised using copies of the final Tcl library with
both native binaries. Real Git 2.56.1, installed BitKeeper Debian package
(run 52033414082, artifact 17945102037), qualified libai #114 SDK, installed
Tcl/Tk 8.6.16. Isolated authenticated X11 TCP display, fresh fixture HOME
and BK_DOTBK:

- Native Tk VCS: 9/9 AI off, 9/9 AI on (zero skips/failures); all seven
  BitKeeper native GUI tools and both actual adapters in the same project.
- GUI smoke exit success, native Tk event regression 232/232, designer
  UI regression 38/38; zero skips/failures.
- AI configuration 13/13, AI context, bridge, async and native Tk local
  HTTP fixture exit success. An initial direct AI GUI invocation lacked
  the required fixture endpoint; the corrected documented fixture run
  passed. No external AI provider was contacted.
- Earlier overlapping local headless/GUI fixture runs emitted harmless
  tcltest leftover-file warnings; subsequent isolated GUI runs clean.
- No hosted Windows, FreeBSD, Tcl/Tk 9.x or macOS runs launched by this
  work; local Debian only. Keep #177 draft pending targeted hosted
  qualification; no promotion or merge.

## Local Git and BitKeeper working-copy workflow (2026-12-30, IDE-06)

Independent draft based on [PR #176](https://github.com/lukascernohorsky/IDE/pull/176),
exact head `eaa39f63dbc9e3229363f77d58dae169c021bbcd`. Its [Native make
run 52765802673](https://github.com/lukascernohorsky/IDE/actions/runs/52765802673)
was verified 5/5 (Windows and GNU/BSD make AI off/on) before changes. This
is not main/stable promotion. Issue #6 remains open.

New native Tk Version Control window, shared coroutine/argv-only layer and
separate BitKeeper/Git adapters: local status, full commit/changeset and
file history, working/revision diffs, editor navigation and explicitly
confirmed preparation and commit. Git writes a reviewed exact tree with
`commit-tree` then advances the reviewed branch via compare-and-swap
`update-ref`; hooks/signing/external diffs/remote protocols are disabled and
unknown local config is rejected. BitKeeper creates selected pending deltas
then reviews and commits only their selected native `sfile|rev` identities;
registered triggers are disabled. The user can explicitly check out tracked
BitKeeper files for editing. No remote operations or history rewriting.
See [English guide and architecture](vcs.md) and [Czech guide](cs/vcs.md).

Actual local Debian 13 AMD64 qualification uses installed runtime Tcl/Tk
8.6 plus matching 8.6.16 source headers; GNU make and a locally built bmake
(from source commit `2804df52f8f85eeefed64670bbb44895cd703478`). AI-on uses the
exact qualified libai #114 SDK `c03c638be974146295692622db7e2de05f67cf241901eefc818e5ee5eccfd364`,
tree `1c06f559a61cebc3ccd03ed9b9a7e594e06aa94076953e4a1b16470d89a0951f`.
BitKeeper was taken from the user's successful `debian-package` job of
[run 52033414082](https://github.com/lukascernohorsky/bitkeeper/actions/runs/52033414082),
artifact 17945102037, extracted locally without system installation
(package `7.3.3+git20261227004512.d7811586edf3-1`). Its native CLI was used
for actual temporary repositories; Git 2.56.1 used for actual Git repositories.
Initial all four make/AI combinations: 458/459 Tcl cases each with the
opt-in 100-MiB case skipped, zero failures, and the new native C argv/byte
fixture passed. Subsequent expanded VCS tests passed 15/15 using both tools
(SHA-256, staged deletion, BK checkout and stale pending review additionally
covered). The first exact implementation passed the full matrix with large-file coverage: 462/462 Tcl cases per lane and native C process test. The initial Xorg local listener failed; the authenticated TCP display used below subsequently qualified GUI on Linux. Windows, FreeBSD and macOS remain unqualified on this candidate. No new hosted CI
run requested; draft PR preserves the qualification gate.


### Native BitKeeper GUI integration follow-up

The same draft now prefers installed native BitKeeper GUI tools instead of duplicating
them. Verified manual pages, Wish launch/wait, argument parsers and output handlers
in source commit `31a94a6108ddc2aa95f56c71899ccbfd50a50d92`. Editor text and tab
menus, file tree, and VCS panel route to the same adapter. Native citool, difftool,
revtool, csettool, fmtool, fm3tool and helptool are explicitly opened from the selected
repository root, with argv-only native subprocess tracking and refresh on exit.
CLI fallback includes actual BitKeeper ndiff for two files and help -p. No automatic
commit, merge or remote operations; fm3tool may compute a preview internally.
Native merge tools require explicitly chosen local inputs and a new output file or
read-only preview. RESYNC, nested/BAM and future setup/repair/rename tools remain
unsupported. Native GUI scripts and Wish availability are checked conservatively,
without starting GUI merely to probe. The Debian package contains the native GUI scripts. A test-only Wish executable
was linked against the installed Tcl/Tk 8.6.16 libraries from matching upstream
Tk app-init source (core-8-6-16, `9ce7ed45cf35f91e8d77a0d295069f4e9af297f4`;
unused private platform header omitted because system X11 development headers
were absent). The normal Xorg Unix socket listener was unavailable; an isolated,
authenticated X11 TCP display with the installed dummy driver succeeded. Neither
Wish nor Xorg setup is a new IDE runtime dependency. Final real-repository
headless suite: 17/17; complete GNU make and bmake AI OFF/ON matrix with
IDE_TEST_LARGE=1: 464/464 each (1856/1856 aggregate), zero skipped or failed,
plus native C argv/byte fixture passed in each lane. AI config 13/13, context,
bridge and async local HTTP fixtures passed; GUI exit 1/1. Real native Tk
VCS GUI 6/6 with the opt-in BK tests enabled, zero skipped: actual citool
selected a Unicode/space filename, entered file and changeset comments,
confirmed with two native button invocations and verified the committed
changeset; actual help, diff (two revisions), revision history, changesets,
two-way merge and read-only three-way merge windows opened and refreshed
status on exit (no merge output written). Original Tk events 232/232,
designer UI 38/38, GUI smoke and AI GUI HTTP fixture also passed. Initial
GUI test attempts uncovered test harness premature close/selection framing
and transient shared BitKeeper uniqdb lock failures in the execution host.
The final isolated HOME and BK_DOTBK fixture run passed all six. This
does not qualify Windows or FreeBSD; hosted CI on exact candidate remains pending.

## Explicit Ollama model-context information (2026-12-27)

Based on IDE PR #123 exact head `6a458f882f172cdcac2756c400f61f590bf0a4c1`,
tree `9b6a0bbd3753295665440d5df308935b4ee4bb39`. The current Native Make
dependency checkout and exact tree verification pin compatible qualified
libai #93 `c2aeac662ea333337278c2367439033294525c8e3e2d3c844880570fc206385f`
(tree `22e026ef1f812d72254154a374a224c9512c7555fafcef1d404ca1cdd8891fab`).
An explicit button queries only the selected Ollama model through
`/api/show`. Architecture maximum, serving hint, active runtime and local
configured estimation target remain distinct. No automatic provider calls,
model load, planning or generation changes. Exact model request bytes,
missing/partial metadata, malformed and HTTP error responses, stale/cancelled
responses and independent runtime observation are covered by native fixture
and Tk assertions. Strict local GNU/BSD make AI-off/on each passed
273/273 headless tests including opt-in large-file coverage; the actual
headless `ci/run.tcl` entrypoints with corresponding relocated libai #93
SDKs passed 430/430 reported Tcl cases per AI-on lane, plus local
loopback bridge/async and configuration/context checks in build-tree and
installed executions. Installed AI-off core144/144 and project11/11
passed; CMake PREFIX and physically relocated CONFIG each 27/27 CTest.
The three new URL tests passed, while the actual original #123 executable
fails all three (three old URL cases pass). The expanded async fixture
also passed under C locale. An older libai #92 strict AI build correctly
reports the new capability unavailable and refuses the explicit command
without starting a worker. Local Xvfb could not establish its Unix
listener; exact hosted native Tk qualification is pending.

## Explicit workspace layout (2026-12-27)

Based on exact fully qualified PR #122 head
`bb706bc6697f2c16489700a518bffa1e296b285d`, tree
`6c64a7b78a67634a00b3acfd9f5b8c58c0822415`. The exact candidate passed
all 12 hosted jobs: [Build #267](https://github.com/lukascernohorsky/IDE/actions/runs/52092260482),
[Native #238](https://github.com/lukascernohorsky/IDE/actions/runs/52092260446),
[macOS #249](https://github.com/lukascernohorsky/IDE/actions/runs/52092260445)
and [Smoke #91](https://github.com/lukascernohorsky/IDE/actions/runs/52092260463).
This is candidate qualification, not main or release promotion.

Explicit Project menu commands save and reopen a bounded, versioned data-only
layout containing relative named paths and cursor/pin/active metadata only.
No editor text, absolute project path or hidden runtime state is stored;
existing dirty editors are reused without edits or caret/pin changes. Layout
creation is exclusive; restore confirms current project and exact layout
bytes, checks path components before reading, and accounts for actual read
bytes, including skipped malformed/oversize files. Five pure actual-file
regressions and two native Tk cases (220–221) cover schema, collision,
budgets, symlinks, metadata-only restoration and stale confirmation.
Strict local GNU/BSD make AI-off/on each passed 273/273 headless tests
including opt-in large-file coverage; all four actual C-locale project
runs passed 11/11. Installed AI-off/on core passed 144/144 and project
11/11 each. The actual original #122 executable fails all five new
project tests while retaining six previous passes. Native AI config/context
and actual local loopback bridge/async passed with unchanged exact
libai #92. Local Xvfb could not establish a Unix listener, so native
hosted Tk qualification for this further draft is pending.

## Unix C/POSIX filename encoding (2026-12-27)

Exact PR #122 head `f42ad0715d10d91e5204f0296179a0d4089ec5a1`, tree
`d677e9b7797ecbfa7de4f1736b9913dde7982aea`, failed Debian Trixie
Build #266
job 161069085048 in `project-path-filter-4`. Reproduced on the original
native executable: LC_ALL=C search 44/45 with `src/?.H` instead of
`src/Č.H`; explicit UTF-8 locale 45/45. Tcl 8.6 chooses iso8859-1 for C
and substitutes unrepresentable Unicode characters with a literal question
mark, affecting real filesystem names. The correction selects UTF-8
before Tcl caches the executable path for C/POSIX/unset Unix locale,
restores inherited environment before interpreter creation, preserves
explicit other locales and Windows, and fails safely if fallback cannot
initialize. Native subprocess regressions verify separate literal-question
mark and Unicode filenames, original environment and a Unicode executable
and script path. The alias probe checks installed CTYPE locale spellings
(C.UTF-8, C.utf8, C.UTF8, en_US variants and UTF-8) and restores the
previous CTYPE before Tcl initialization. If none is installed, no
unavailable locale is invented: Tcl's native encoding is accepted only
if it is already UTF-8. The explicitly selected UTF-8 regression uses
an installed alias from locale -a. Strict local GNU/BSD make AI-off/on
against exact libai #92 passed 268/268 in both C and UTF-8 locales,
including the opt-in large-file case. Installed core 144/144 and search
45/45 passed both modes in both AI configurations. Actual AI-off CMake
CTest passed 9/9 under both locales. The original executable fails two
new startup regressions (142/144) while its explicit UTF-8 case passes.
A separate local legacy cs_CZ locale retained iso8859-2. No native BSD,
macOS or GUI runtime claim is made for this exact revision; hosted retest
pending.

## Saved-file search boundary fix (2026-12-27)

The branch audit found two historical refs (commit `e3de0aa91bbeb921ab192620d921287ebe47507c`
and `6167f34bf87f54943a045c594a58b57d682f5ffe`) with a missed
search-boundary correction. On qualified PR #121 head
`5b8a7cf4b7fb60da4fd63e02716159f484e61373`, tree
`7ddae1b9f3b443869cacb0d76bc40b06cafe3254`, actual 200 matches plus one
nonmatching file reported limited despite no omitted result. Entry count
could reach 5001. Port the narrow correction while preserving current
path scopes, case handling, first-line metadata and skipped counts. Three
actual-file Tcl tests (including 5000/5001 entries and the historical
numeric/BOM/CRLF checks) and a native Tk status case cover the behavior.
The original native executable fails both boundary tests (43/45 pass);
the byte/encoding regression passes. Strict local GNU/BSD make AI-off/on
with relocated libai #91 each passed 264/265 headless tests (one historical
opt-in large-file case skipped); installed AI-off/on core passed 141/141
including that case, and installed search passed 45/45. The native AI
config/context and actual local loopback bridge/async fixtures also passed.
Local Xvfb could not establish a Unix listener, so hosted native Tk
qualification is pending. The final candidate pins exact libai #92
`92c43127ccdfa6c4a468e34a1fc37524a8cba4fa72bf3defdb2f131da0e073fe`
(tree `5ca6dcdb19a4aef2348945982fa52812befe7b8aa3edafa7d69df97967451cd1`).
Strict GNU/BSD make AI-on against the corresponding relocated SDKs passed
265/265 each (large-file test included); actual `ci/run.tcl` headless
entrypoints and installed runtime tests passed all 413 reported tcltest
cases per lane, plus local loopback bridge/async and configuration/context
checks. Installed search passed 45/45 each. CMake PREFIX and physically
relocated CONFIG package each passed 27/27 CTest cases. The existing pinned
FreeBSD 15.2 desktop workflow includes actual CMake/CTest, Xvfb full GUI
events and installed smoke; its local release-gate model fixtures passed
17/17, not native FreeBSD qualification. No duplicate FreeBSD workflow is
needed. Exact hosted candidate CI remains pending.

## Ollama runtime context (2026-12-27)

Based on qualified PR #120 head `92beca06f86605e39ea7bc8533dfade6f43155d3`,
tree `b1f8fa0ba98d0a2b97a7e80141233ccefe9f2ebe`. The chat's explicitly
requested runtime observation uses the selected Ollama endpoint and exact
model through libai #90's runtime API. Configured estimation target remains
separate. No automatic network action, prompt transmission, model load,
generation-parameter change or guessed capacity. Failure preserves the last
observation for the unchanged selection; config/workspace edits invalidate
pending and previous observations. Exact compatible libai #91 pin
`2fe8a528c0f88ff08cce37ff86ea54d1d388597c4464b5c8be61a0598ce65e66`
(tree `7784bcc371a9ca60236e4080c0a4da257db162ca7b1030a0d80285e15220ae0b`)
was built and relocated. Strict GNU/BSD make AI-off/on each passed 261/262
headless cases (one historical opt-in large-file case skipped); installed
core including opt-in passed 141/141. The three new tcltest URL cases and
existing context checks passed in build-tree and installed AI-on variants.
Actual local loopback async and bridge fixtures also passed in both GNU
and BSD make AI-on build-tree and installed variants, including eight
exact-model runtime cases and two failed-response cases. Xvfb could not
establish its Unix listener locally; hosted native Tk qualification is
pending. No real provider acceptance is claimed.

## Task settings lifecycle (2026-12-26)

Based on qualified PR #119 head `74d3fd9f8185bff25ca5a631da87ebfb868e23a7`,
tree `1839aaa3f047c62e6ff8a638b7332855d2468c7f`. Build settings now
compare the bounded exact disk snapshot before saving or running, preserve
dirty drafts and visibly bind the dialog to its workspace. Reload and Close
confirm discarding draft edits. A changed snapshot or command during
confirmation prevents launch. No shell, automatic task execution or AI
permission change is added. Filesystem checks remain optimistic.
Three new pure Tcl cases and three real Tk cases cover source lifecycle,
dirty drafts, workspace selection, and approval invalidation followed by
an actual local fixture launch. Strict local GNU/BSD make, AI-disabled and AI-enabled builds each passed
261/262 headless cases (one opt-in large-file case skipped); the opt-in core
suite passed 141/141, as did installed core, with installed tasks 10/10.
The original executable passes seven existing task cases and rejects all
three new snapshot cases. Local Xvfb could not open its Unix listener;
hosted graphical qualification is pending.

## Find Matches in Project (2026-12-26)

The previous [PR #103](https://github.com/lukascernohorsky/IDE/pull/103)
tree `735913292bf9002c16c8b855ba0f683c589a2093` passed
[Native Make #199](https://github.com/lukascernohorsky/IDE/actions/runs/51948422601)
on exact checkout `306e29a8c4385852d4167ecdcbbb898576d9eef7`: all five
jobs passed, with 132/132 GUI cases in every Linux lane and 131/132 on
Windows (one existing Unix-only exclusion).

The new read-only project match dialog is separate from the existing
aggregate Search and Replace and Find in Open Editors. It indexes only
regular paths in the explicitly selected folder via the existing bounded
Quick Open traversal; searches expected saved bytes or a corresponding
open editor's live text instead; and lists individual Unicode-validated
nonoverlapping occurrences with a source label. It checks the current
root, resolved path, query and exact live buffer or saved raw bytes
before navigation. An unopened saved result uses the exact bounded
document through the ordinary tab creation path, not a second unbounded
read. New or existing editor jumps keep keyboard focus on results.
No replacement, disk write, automatic reload or Undo entry is created.

The scan is bounded at 200 file attempts, 1,048,576 bytes per saved input
and 8,388,608 bytes aggregate including per-read growth sentinels, or
1,048,576 characters per live buffer and 4,194,304 aggregate live
characters, and 500 rows. See [English](workspace.md#find-matches-in-project)
and [Czech](cs/find-project-matches.md) guides.

The exact already-qualified libai #73 pin is unchanged. Actual local
GNU/BSD make AI-off/on each passed 164/164 headless cases including the
100 MiB regression, search 34/34. Installed GNU/BSD AI-on core 62/62
and search 34/34, BSD AI-off and CMake CONFIG installed search 34/34;
AI configuration/context entry points passed. Relocated CMake CONFIG
passed 20/20 selected non-network cases; seven socket fixtures remain
deferred to hosted qualification. Six real native Tk cases 133–138 cover
saved/live overlay and keyboard navigation, stale disk/root/live/tab
changes, bounds/invalid/outside files, supplementary Unicode in
CRLF/BOM files, and a saved result opened and modified in another action.
These GUI tests are prepared, not executed locally. No new hosted CI,
main/stable, native FreeBSD or macOS qualification is claimed.

## Find in Open Editors (2026-12-26)

The previous [PR #102](https://github.com/lukascernohorsky/IDE/pull/102)
tree `bb7c073bc43c8857efbf08fdf3f8c2aff51d318d` passed the corrected
[Native Make #198](https://github.com/lukascernohorsky/IDE/actions/runs/51942045376)
on exact checkout `33ee205e9db25ceac3628de3ad3f618ba19338ac`: five jobs
passed, 126/126 native GUI cases in all four Linux lanes, 125/126 on
Windows (one existing Unix-only exclusion); original Find All assertion
120 and new actual keyboard-focus regression 126 passed everywhere.

This follow-up introduces an independent nonediting Find in Open Editors
dialog with Ctrl/Cmd+Shift+F. Shared native range enumeration uses the
already-qualified Unicode endpoint validation of Find All. The combined
limits are 64 tabs, 1,048,576 characters per buffer, 4,194,304 characters
across examined buffers and 500 rows. It includes unsaved and unnamed
documents, distinguishes equal filenames by path, refuses any stale
buffer/path/tab/query before switching, and preserves result-list
keyboard focus across valid tab jumps. No disk reads/writes or
replacement operations occur. The previous tab-bound Find/Replace
dialog is never retargeted. See [English](workspace.md#find-in-open-editors)
and [Czech](cs/find-open-editors.md) documentation.

The Native Make workflow pins the exact CI-qualified libai #73 checkout
`ef1003f05908500f8f2bd15454d1b3b1cac9945fc1125f0a04847630774de665`
and tree `db46492fae1d8b0d429c3ab2d5ccdaef0846672f885198b5b06f81f765c2a05f`.
Actual local GNU/BSD make AI-off/on each passed 162/162 headless cases
including 100 MiB, search 32/32. Installed GNU/BSD AI-on core 62/62
and search 32/32, BSD AI-off and CMake CONFIG installed search 32/32;
AI configuration/context entry points passed. Relocated CMake CONFIG
passed 20/20 non-network cases (seven fixtures deferred to hosted
qualification). The native Make test-entry host gate remains in effect;
no native FreeBSD host is claimed here.

Six actual new native Tk cases 127–132 cover dirty/unnamed/duplicate
editor results and real cross-tab keyboard focus, stale inactive editor,
closed and Save As path changes, limits, supplementary Unicode and
double-click, and preservation of the tab-bound Find/Replace dialog.
Prepared, not yet graphically run locally. No new runner, main/stable,
macOS or native FreeBSD qualification is claimed.

## Find All and direct FreeBSD test-entry qualification (2026-12-26)

The previous [PR #101](https://github.com/lukascernohorsky/IDE/pull/101)
tree `3397c0d37add26a0f3b2902ec6a13f355dfa782c` was qualified by
[Native Make #196](https://github.com/lukascernohorsky/IDE/actions/runs/51935385565)
on exact test checkout `1c90410784761ef04358bf4dca88eef25cebe673`.
All five jobs passed, with 119/119 native GUI cases on each of four Linux
lanes and 118/119 on Windows (one existing Unix-only exclusion).

Find All Matches now lists at most 500 literal nonoverlapping live-buffer
results with one-based line and column and a bounded preview, reports
truncation, and only activates a selected result if the exact live buffer,
tab and query remain current. The scan is limited to 1,048,576 characters;
normal Find is unchanged. The feature never reads or writes a file or
creates an Undo record. [English guide](workspace.md#find-all-results-in-the-current-document)
and [Czech guide](cs/find-all.md).

Direct `make check` now calls the existing actual FreeBSD kernel/userland
15.2-RELEASE minimum checker only on FreeBSD; CTest registers a single
FreeBSD-only setup fixture required by every test, including individually
selected tests. Build/configure/install remain unaffected. The existing
version parser has 17/17 modeled fixtures; an independent intentional-
rejection model uses the actual Make check rule (GNU/BSD make) and CTest
fixture to demonstrate build-only success and prevention of all selected
test execution. Model results are not native FreeBSD qualification.
No new runner or workflow is introduced.

The Native Make workflow pins libai #72's exact qualified checkout
`de8b44ff8ae9f7e29a4c89052101d8d178e8ecd3c3f1a6379fbda0cf0c9dd5b6`
and tree `27a5e82328b2d489d0e687779d3f47eaae002433cf28ac7144c324b1102684c5`.
Actual local GNU/BSD make AI-off/on each passed 160/160 headless cases
including 100 MiB, with new search cases 30/30. Installed GNU/BSD AI-on
core 62/62 and search 30/30, installed BSD AI-off and CMake CONFIG
search 30/30; AI configuration/context scripts passed. The relocated
CMake CONFIG build passed 20/20 selected non-network cases; 7 socket
fixtures remain for hosted testing. Six actual native GUI cases 120–125
cover literal current-buffer positions and activation, case-insensitive
Czech matching, stale snapshot/query/tab changes, bounded results and
document size, nonoverlapping end-of-document matching and supplementary Unicode endpoints. They are
prepared, not executed locally. New hosted CI, main/stable or macOS
qualification is not yet claimed.

[Native Make #197](https://github.com/lukascernohorsky/IDE/actions/runs/51941653917)
ran the first Find All candidate in all five lanes. Tests 121–125 passed
(including mouse/Unicode/stale and size cases), and 120 reported the
correct scan positions and initial cursor/selection. It failed because
the fixture attempted to force focus on the newly packed but unmapped
results tree; Return went to the editor and inserted a newline. The
fixture now maps the pane before taking and explicitly verifying the
actual keyboard focus. The production Find All action likewise maps the pane
then offers ordinary focus to the results list. A new keyboard test 126
verifies query focus for empty/no-match searches, activates the actual button
with Space and verifies result focus before Down/Return.
No expected result was relaxed; native retest is required.

## Open Editors and previous-active navigation (2026-12-26)

The previous [PR #100](https://github.com/lukascernohorsky/IDE/pull/100)
tree `48a97666623b6f200ea3477e19c1ad21836ed34c` was qualified by
[Native Make #195](https://github.com/lukascernohorsky/IDE/actions/runs/51928699733)
on exact test checkout `afed2a0671ee4d69c30a572008c2b0961d4877cd`.
All five jobs passed, with 114/114 native GUI cases on each of four Linux
lanes and 113/114 on Windows (one existing Unix-only exclusion).

This follow-up searches titles and full saved paths of live editor tabs.
Unnamed/modified tabs remain distinct, and the previous-active command
keeps only live notebook identities. Switching never opens a file from
disk, changes content, or modifies the saved-file history. See the
[workspace guide](workspace.md) and [Czech guide](cs/open-editors.md).
The existing Native Make workflow now pins the qualified libai #71 test
commit `85fc618d4e5b161cfb3615c3ab4a463ff5a3df5fa31ba30bcef8106cf741554a`
and tree `486925864111aaad6f8e96f4918ccef3db2bb543732dfca20643b5f81e9a5e8a`.
No additional workflow or runner was added.

Local native GNU/BSD make AI-off and AI-on passed 157/157 headless cases
each, including the 100 MiB test. AI-on used the actual freshly built,
physically relocated libai #71 package; configuration and context scripts
passed in both build and installed entry points. Installed core tests
passed 62/62 (BSD AI-off, GNU/BSD AI-on, CMake CONFIG); relocated CMake
CONFIG passed 20/20 selected cases, excluding seven socket fixtures to
be covered in hosted qualification. Two new core tests cover literal
matching, distinct identities and live history, while native Tk cases
115–119 cover real shortcut/menu activation, modified/unnamed/duplicate
tabs, previous-editor and stale-tab behavior, arrow keys and mouse
double-click. GUI cases are prepared, not executed locally. No new
hosted CI, main/stable or macOS update is claimed.

## Recently Closed Files candidate (2026-12-26)

The corrected Quick Open base [PR #99](https://github.com/lukascernohorsky/IDE/pull/99)
at `3336c7b6e672ada9fdee770d7190d47aecfc47ab` (tree
`9aec06ac018aa21a859c70c8a97cd74bf7eceeb0`) passed Native Make
[CI #194](https://github.com/lukascernohorsky/IDE/actions/runs/51922993466) 5/5
on exact test checkout `a493259d29d5a30e824ce71b4e966bfd87c4f18b`.
All four Linux jobs passed 110/110 GUI cases, Windows passed 109/110 with
one existing Unix-only exclusion; the two CMake lanes passed 27/27 each.
The original #193 double-click defect was fixed without weakening its real
GUI assertion. This does not qualify the new Recently Closed Files feature.

The new editor candidate adds File → Reopen Last Closed File (Ctrl+Shift+T,
Command+Shift+T on macOS) and an explicitly selectable list of the most recent
32 closed saved paths, only in the current IDE process. Approved close
records retain their logical cursor, not content. The normal opener reads
fresh disk content, refuses unavailable files and selects existing tabs
without replacing dirty buffers. Cancelled closes do not enter history;
unnamed tabs and discarded contents are never recorded. See the [English
guide](workspace.md#recently-closed-files) and [Czech guide](cs/recent-closed.md).

The new Native Make pin uses the exact tested libai #70 checkout
`41a8af18e928045700ad3c8155f5ee86aa68de120c39113a9f443d802bdb7ac4`
and tree `fb6b62a81139374e63f0b480159c88d862b4bab2bd2fef7eec8a5f851d24467e`,
matching [PR #70](https://github.com/lukascernohorsky/libai/pull/70) head
`cac9378ccadcaa1992db4e5b28f0ffced36de3e5b0068403b6ad69cb77574c18`.
[Native Make #80](https://github.com/lukascernohorsky/libai/actions/runs/51928120155)
and [C17 #186](https://github.com/lukascernohorsky/libai/actions/runs/51928120203)
passed all three jobs. Both checkout and source-tree guards remain mandatory.

Local Debian GCC 14.2/C17 and Tcl/Tk 8.6.16 (LC_ALL=C): GNU/BSD make
AI-off and AI-on each passed 155/155 headless tests (100 MiB included).
The AI-on builds link the actual freshly built, physically relocated
standalone libai #70 package from the independently verified exact source
tree. Installed BSD AI-off, GNU/BSD AI-on and CMake CONFIG IDE executables
passed core 60/60; AI config/context scripts also passed from build-tree
and installed GNU/BSD AI-on and installed CMake CONFIG entry points. The
relocated CONFIG build passed 20/20 selected CTest cases; seven socket
fixtures were not executed locally. New native Tk GUI cases 111–114 cover
keyboard/menu reopening with equal basenames, cursor and undo behavior,
cancelled batch closure and explicitly discarded changes, vanished files,
normal reopening, Save As and explicit history clearing. They are prepared
but not yet graphically executed. No new hosted CI, main/stable or macOS
change is claimed.

## Quick Open Tk double-click portability correction (2026-12-26)

Native Make [CI #193](https://github.com/lukascernohorsky/IDE/actions/runs/51922778072)
tested exact IDE checkout `b87c08ef7d845cdecf6f550305307d9d43185c60`,
tree `fc46c9da0a91687601ba49bdfc8027ce81737704`, identical to PR #99
head `f6eaf6c6ad5dce325230f58a5aa515e10528cc9c`. Both AI lanes verified
the exact qualified libai #69 checkout and tree. The five jobs failed
at the same real GUI regression 110: on Linux Tk 8.6.14, "expected
integer but got row"; Windows reported "bad screen distance row".
The new keyboard and refresh/stale selection GUI cases 108 and 109 passed
on all five jobs before this failure.

The production mouse handler now uses the established supported
`treeview identify item x y` API (as already used in the project file
tree), instead of the incompatible `identify row y` invocation, and
receives both real event coordinates. All existing test assertions and
the real double-click scenario 110 are unchanged. Tcl completeness and
fresh GNU make AI-off 153/153 headless tests (including 100 MiB) passed
locally. A single fresh Native Make qualification is required for the
corrected GUI handler; this is not yet a graphical success claim.

## Quick Open dependency qualification (2026-12-26)

The Quick Open draft [PR #99](https://github.com/lukascernohorsky/IDE/pull/99)
at `b4aafd1aab5093fc7d92f9f6f686de696ac2fc13` (tree
`e85c76d5952e2478c000aa590fa6e69c7671dd2d`) is requalified with libai
[PR #69](https://github.com/lukascernohorsky/libai/pull/69), draft head
`7138f973268b28129f9e2ff41da79404ce1078b662284eae165c13831e908650`.
The actual libai qualification checkout
`8e7c3ae76cc3e3838026d8d0b71f83946a8d3a9b2decb079da00654443fa45c8`
has identical source tree
`0d2322cdbcc374194a50b485d3af133b5d8b240d0b36dc5cc18921c88b8cdf35`;
[Native Make #79](https://github.com/lukascernohorsky/libai/actions/runs/51921613851)
and [C17 #185](https://github.com/lukascernohorsky/libai/actions/runs/51921613862)
passed all three jobs. Native Make now checks the exact tested libai commit
and tree before building.

An isolated copy of the exact source tree was built as the standalone libai
CMake 3.31.6 Release package and installed to a prefix subsequently moved
to a new path; the original prefix was absent when IDE was built. On Debian
GCC 14.2 / Tcl/Tk 8.6.16 (LC_ALL=C), GNU and BSD make AI-on each passed
153/153 headless tests (100 MiB included); core passed 58/58 using each
build-tree and independently installed IDE executable. Both AI config and
context scripts passed from both entry points. The actual relocated
CMake CONFIG path built successfully and passed 20/20 selected CTest cases
out of 27 registered, including the external libai probe. Its installed IDE
also passed core 58/58 and both AI config/context scripts. Seven socket-based
fixtures were not run locally; native GUI cases 108–110, the remaining
network-fixture cases and hosted platform qualification await the coordinated
CI. No extra macOS runner or main/stable change was made.

## Quick Open workspace candidate (2026-12-26)

The bookmark base [PR #98](https://github.com/lukascernohorsky/IDE/pull/98)
(`351f7d5b0a14bfe38cc88e11210d62d693dcbc94`, tree
`db5d4f3eb8a1d76cab9d6f37ad9c0ae652c96285`) passed Native Make
[CI #192](https://github.com/lukascernohorsky/IDE/actions/runs/51917989828)
5/5 at the exact tested checkout `7512a40091b47c2f136853eb2e4b8cfafca9ff45`.
Linux passed 107/107 GUI cases; Windows passed 106/107 with the existing
Unix-only exclusion. This does not qualify the new Quick Open feature.

The next candidate adds Navigate → Quick Open for #4: a bounded metadata-only
snapshot of an explicitly selected folder, literal case-insensitive filtering
with basename matches first, keyboard and mouse selection, explicit refresh,
and guarded activation through the existing editor opener. It does not read
file contents until selected, follow symlinks, change unsaved editors, save,
or execute workspace data. The scan is synchronous and is not race-free
filesystem confinement. It reports truncation and skipped entries; see the
[workspace guide](workspace.md).

Local Debian GCC 14.2/C17 and Tcl/Tk 8.6.16 passed 153/153 headless tests
(including the 100 MiB regression) with GNU and BSD make AI disabled and
GNU make AI enabled against the relocated qualified libai #68 package.
The installed AI-off entry point passed core 58/58. Five new headless cases
cover scanning, literal Unicode matching, result/entry/depth bounds, stale
paths and Unix symlink replacement. The three new native Tk GUI cases
108–110 cover keyboard navigation and reuse of dirty tabs, stale folder
guards/refresh, and real mouse opening of a literal filename. The Tk
scripts are complete, but these graphical cases have not yet been executed
in a graphical session or hosted CI. No main/stable changes, new runner or
release qualification are claimed.

## Editor bookmark candidate (2026-12-26)

Base draft [PR #97](https://github.com/lukascernohorsky/IDE/pull/97) at
`3f684de0733f21b798cc6fdc37e5e8aeafbeabf5` (tree
`1effb70b5164ce4241f8578e9876ef759940be45`) passed Native Make
[CI #191](https://github.com/lukascernohorsky/IDE/actions/runs/51915165940) 5/5
at exact test checkout `8a92159b38fe3c5a49d415d22ed8d1091075a62e`.
The next candidate adds session-only, tab-local bookmarks with bounded marks,
keyboard and menu navigation, visual gutter markers and reload cleanup.
Local Debian GCC/C17 with Tcl/Tk 8.6.16 passed all 148 headless tests
(including the 100 MiB regression) with GNU and BSD make AI disabled, and
with GNU make linked to the qualified libai #67 package. Installed AI-off
core tests passed 53/53. The separate AI config and context scripts also
completed locally with AI enabled; no new hosted workflow or actual GUI
session was run. Native Tk event regressions 104–107 are prepared but not yet
hosted-verified.
No main/stable changes or new platform qualification are claimed.

## Current candidate verification (2026-12-25)

The coordinated test branch [PR #51](https://github.com/lukascernohorsky/IDE/pull/51) was tested at exact commit `2a219b3430b0faa8e5e1f415244f6f3bdcc4140b`, corresponding to the draft stack through [PR #73](https://github.com/lukascernohorsky/IDE/pull/73) (`ad020f5c53d7abe686c4f3f622b25d5f11195146`, tree `754168b09b1cbdab85413ea7909f583eb9c0f8e5`). Its Native Make AI-on workflow pins standalone libai [PR #49](https://github.com/lukascernohorsky/libai/pull/49), commit `3c42e14156d503f1a1e7122716da592d91768fb7b764cfecb84ef6dfe3294c27`.

| Workflow | Result | Scope |
| --- | --- | --- |
| [Build and test #251](https://github.com/lukascernohorsky/IDE/actions/runs/51755767474) | 5/5 passed | Debian, FreeBSD, NetBSD, OpenBSD, Windows; AI disabled |
| [Native Make #183](https://github.com/lukascernohorsky/IDE/actions/runs/51755767480) | 5/5 passed | Linux GNU/BSD make, AI on/off; Windows AI off |
| [macOS #232](https://github.com/lukascernohorsky/IDE/actions/runs/51755767520) | 1/1 passed | CMake and Native Make sequentially on one runner, AI off; native Tk GUI events 75/75 |
| [CI smoke #75](https://github.com/lukascernohorsky/IDE/actions/runs/51755767524) | 1/1 passed | Smoke workflow |

The new draft [PR #74](https://github.com/lukascernohorsky/IDE/pull/74), commit `2adf8db59666f83d61cd11b3e50ac97500a7a432`, tree `7d4eb8be827a1ea36c2366f27ddce049b270aef1`, adds ascending/descending sorting of selected logical lines. Strict Debian GCC 14.2 C17 native builds with Tcl/Tk 8.6.16 passed 127/127 headless tests in both AI configurations, including the 100 MiB document; all four separate local AI fixture scripts with libai #49 also passed. New native Tk events 76–78 are **not yet hosted-verified**.

C01–C10 workspace and editor integration, including native process management and basic PTY/ConPTY, are implemented; consult [workspace](workspace.md) for limitations. AI chat with explicit local provider configuration is optional and its installed-libai fixture integration is qualified on Linux, not on all desktop platforms. Actual providers, Android/ChromeOS and a complete packaged release remain unqualified. BitKeeper/Git adapter, agent permission gateway, remote workspace, LSP/DAP and visual designer remain planned. See [roadmap](roadmap.md) for release gates. This is candidate evidence only; main/stable is not moved by a successful candidate run.

## Historical verification snapshot (2026-12-13)

Tested code commit: [6e2d094](https://github.com/lukascernohorsky/IDE/commit/6e2d094804ef592ccd0a861bcd0626267b3e133f).
[Build and test run 49119118099](https://github.com/lukascernohorsky/IDE/actions/runs/49119118099): overall **success** (all five desktop jobs). This is a historical snapshot, not a claim about later commits; see [live CI](https://github.com/lukascernohorsky/IDE/actions/workflows/ci.yml).

| Platform / toolchain | Evidence / status |
| --- | --- |
| Debian Trixie, GCC 14.2, Tcl/Tk 8.6 | Build, core CTest, GUI smoke test and installed runtime passed |
| macOS, Homebrew Tcl/Tk 9.1 | Build and 5/5 core tests passed, embedded Tcl 9.1.0 verified; graphical smoke test passed |
| FreeBSD 15.1, amd64, Tcl/Tk 8.6 | Build, 5/5 core tests, GUI and installed runtime passed |
| NetBSD 11.1 amd64 | Tcl/Tk 8.6.18; build, 5/5 core tests, GUI and installed runtime passed |
| OpenBSD 8.0 amd64 | Native VM CI added; pending |
| Windows Server 2025 runner, UCRT64 GCC, Tcl/Tk 8.6.18 | Native build, 5/5 core tests, GUI and installed-runtime checks passed; standalone DLL packaging not verified |
| Android native APK | Not implemented |
| ChromeOS Crostini / Android | Not tested |

## Historical functional status (2026-12-13)

| Component | State | Notes |
| --- | --- | --- |
| C17 executable, Tcl/Tk bootstrap | Verified on five desktop platforms | Headless and graphical startup |
| Single-document editor | Prototype, Debian smoke-tested | New/Open/Save/Save As, Tk undo/redo; full editor UI tests pending |
| Document I/O | Verified core tests on Debian, macOS, FreeBSD, Windows and NetBSD | UTF-8 BOM, uniform line endings, reject mixed EOL and detected external modification; no comprehensive race/durability guarantee |
| CMake installation | Verified on Debian | Default bin/share layout |
| Platform abstraction, tabs, workspace | Planned | #2, #3, #4 |
| Ollama and llama.cpp | Planned | #5 |
| BitKeeper and Git | Planned | #6 |
| AI agent modes, ACP, MCP, cloud adapters | Planned | #7 |
| SSH/SFTP, build/terminal, LSP/DAP | Planned | #8 |
| Visual GUI, TUI and web designer | Model, JSON, hierarchy/inspector editor, Tk snapshot and standalone GUI export; other adapters pending | #10–#13; specification in [visual-designer.md](visual-designer.md) |
| Mobile UX, packaging, WebPreview | Planned | #9 |

## Historical next action (2026-12-13)

1. Verify OpenBSD 8.0 native VM CI (issue #2); NetBSD verification passed.
2. Test Android and ChromeOS early ([#3](https://github.com/lukascernohorsky/IDE/issues/3)).
3. Only claim platform support once the relevant build/runtime checks pass.

Current platform verification task: [IDE-02](https://github.com/lukascernohorsky/IDE/issues/2).

## History

- [7ea8d98](https://github.com/lukascernohorsky/IDE/commit/7ea8d9867caf6f43d5cf27ea29782a1815269c7a): independent repository initialized.
- [a2a611c](https://github.com/lukascernohorsky/IDE/commit/a2a611c8a024800adb984c9b7da499301ba3d6a3): C/Tcl/Tk prototype and document tests.
- [8f7b784](https://github.com/lukascernohorsky/IDE/commit/8f7b784f257e518afd7621b058c34c5b46eed786): CI, Debian build and graphical smoke tests.
- [97c64fd](https://github.com/lukascernohorsky/IDE/commit/97c64fd84a00f0b27aa9171e21062afb00abedb4): minimum Tcl/Tk header version and attempted macOS discovery fix; Debian passed; macOS still failed.

- 2026-12-13: macOS discovery now reads the package's own library filenames rather than assuming a `libtk` prefix (Tcl 9 Tk can use `libtcl9tk`). CI also verifies the embedded Tcl major version. New run pending; issue #1 remains open.

- 2026-12-13: run 49087562302 proved correct Homebrew library selection (`libtcl9.1.dylib`, `libtcl9tk9.1.dylib`); Debian passed. Replaced removed `-encoding binary` with portable `-translation binary` and added a non-ASCII byte-level regression test. Full core matrix subsequently passed in run 49087657999.

- 2026-12-13: run 49087657999 verifies the binary-channel fix and non-ASCII byte round-trip on both Tcl versions. Added native FreeBSD 15.1 amd64 VM build/core/GUI/install checks using pinned vmactions/freebsd-vm v1.6.0, and a macOS GUI smoke test. New checks pending; issues #1 and #2 remain open.

- 2026-12-13: macOS GUI verified; FreeBSD compilation fails at X11/Xlib.h. Added visual designer requirements for GUI/TUI/web, four tracked issues and milestone 0.6 definitions. No designer implementation yet.

- 2026-12-13: run 49092654638 confirms libX11 installed and Tk headers found, but compilation cannot locate X11/Xlib.h. Added BSD-specific FindX11 and target include directory, without changing tests or hardcoding /usr/local. Native FreeBSD verification pending.

- 2026-12-13: run 49096149717 passed on Debian, macOS and FreeBSD. Added Windows native UCRT64 GCC/Ninja CI with package version logging, existing core and GUI tests, and installed-runtime checks. Windows result pending; no standalone DLL packaging claim.

- 2026-12-13: run 49107225348 passed all four desktop jobs; Windows Tcl/Tk 8.6.18 core (5/5), GUI and installed runtime verified. Added NetBSD 11.1 amd64 native VM CI with pkgsrc Tcl/Tk, core/GUI/install checks using pinned vmactions/netbsd-vm v1.5.3; verification pending.

- 2026-12-13: run [49111306655](https://github.com/lukascernohorsky/IDE/actions/runs/49111306655) passed Debian, FreeBSD, Windows and macOS; NetBSD failed before compilation because pkgsrc libXft requires native X11 libraries absent from the minimal VM. Install matching release X11 distribution sets with SHA512 checks before pkg_add; preserve all existing tests. New run pending.

- 2026-12-13: run [49113702105](https://github.com/lukascernohorsky/IDE/actions/runs/49113702105), commit `670b00e`, passed Debian, FreeBSD, Windows and macOS. NetBSD X11 and pkgsrc dependency preparation passed; GCC 12.5.0 detected, but sourcing tclConfig.sh under `set -u` failed on optional `_TCL_NOTHREAD`. Disable nounset only in Tcl/Tk config command substitutions, retain errexit and explicitly check nonempty library names and existing files. All build/core/GUI/install tests retained; new CI pending.

- 2026-12-13: run 49119118099 passed all five jobs, including NetBSD Tcl 8.6.18 (5/5 core tests, GUI and installed runtime). Added OpenBSD 8.0 native VM CI using pinned vmactions/openbsd-vm v1.4.9, with real build/core/GUI/install checks; package discovery and X11 availability pending verification.

## Historical implementation: #5 / B01

Last verified SHA: `7d3b042711a15e68578dc778c2bc01a87171915a`; [CI #13](https://github.com/lukascernohorsky/IDE/actions/runs/49125899106) succeeded. Android native APK/runtime remains unverified; defer device-dependent work without blocking desktop development.

Added bounded C17 NDJSON record framing with CRLF, fragmented UTF-8 bytes, callback failure and truncated EOF handling. Acceptance: CTest ndjson passes on the desktop matrix; tests exercise every two-chunk split and terminal failures. New CI pending; no local test result claimed. JSON decoding, HTTP and chat UI are not implemented. Next: JSON response decoding (#5).

## B02: bounded JSON tokenizer

2026-12-14: B01 verified at `8acf316cbbd318426d3a21e24937d3b5764bebe8` by [CI #14](https://github.com/lukascernohorsky/IDE/actions/runs/49240858978). Added allocation-free C17 JSON syntax validation and preorder tokens, strict UTF-8 and surrogate checks, 1 MiB input and 32-level depth limits, caller-owned token capacity and CTest regression coverage. Local compiler not run in this connector execution; CI pending. Duplicate keys remain syntactically accepted; next step must reject ambiguous provider fields and decode Ollama message.content/done/error. No HTTP or workspace access added.

## B02.2: Ollama reply decoding

2026-12-14: B02.1 verified at `1eaa3ba0b6d84864070f2f091078b7631d1be220` by [CI #15](https://github.com/lukascernohorsky/IDE/actions/runs/49293185494). Added bounded reply extraction, decoded UTF-8 including embedded NUL, strict field types and duplicate decoded-key rejection throughout objects. Caller-owned buffers; maximum 1024 tokens. Error replies must not mix chat fields. CTest coverage added; local compiler not run in connector execution; CI pending. Next: B03 serialization after green CI. No transport or workspace access.

## B03: Ollama chat request serialization

2026-12-14: B02.2 verified at `9cd1f9d5d487668a13e2730691171df3ad57e155` by [CI #16](https://github.com/lukascernohorsky/IDE/actions/runs/49305661391). Added allocation-free C17 chat request serializer with explicit lengths, system/user/assistant roles, streaming flag, strict UTF-8, control-byte escaping and bounded output (1 MiB, 1024 messages). Caller owns disjoint buffers. CTest covers exact wire format, parser round-trip, capacity and invalid inputs. Local compilation not performed in connector execution; CI pending. No HTTP, tools or workspace access. Next: B04 HTTP transport.

## B04: HTTP transport

2026-12-14: B03 verified at 0d920d967427f53a114bbcd01e8d0e2be1f43c40 by [CI #17](https://github.com/lukascernohorsky/IDE/actions/runs/49309800804). Added synchronous libcurl HTTP GET/JSON POST with streaming callback, response limit, timeout, status and transport errors, TLS verification, no proxy/redirect or URL credentials. System libcurl >=7.62 required; CI package lists updated. Loopback Tcl fixture tests POST, response limit and redirect rejection. Local compilation not performed; CI pending. GUI worker integration and cancellation remain later steps. No implicit network requests or workspace access. Next B05 provider interface.

- 2026-12-14: [CI #18](https://github.com/lukascernohorsky/IDE/actions/runs/49331221981), SHA `e5827c509776157843c83d3940ae67b7868e10b1`: FreeBSD, Debian, Windows, macOS and OpenBSD passed; NetBSD 11.1 GCC 12.5 built and passed all six CTests including HTTP, but installed executable failed to load libcurl.so.4 after CMake stripped runtime search paths. Preserve discovered external link directories in NetBSD install RPATH; no hardcoded pkgsrc prefix, no test changes. Local NetBSD verification unavailable; new CI pending. B05 remains gated on green CI.

## CI infrastructure separation

2026-12-14: [CI #19](https://github.com/lukascernohorsky/IDE/actions/runs/49334859256), SHA `591c1dda5a3498f0bc9c960d2e7fa1b434eaf171`: Debian, FreeBSD, NetBSD, OpenBSD and Windows passed; macOS cancelled without recorded steps (job 151932867436). Exact cancellation cause unconfirmed. NetBSD install RPATH fix verified. Separate macOS workflow with identical job and independent concurrency group; five-platform main development gate, macOS infrastructure cancellation tracked separately, at most three retries per SHA. Actual macOS test failures remain actionable; all release platforms must pass on release SHA. New workflow runs pending. Next B05 after main CI passes and no actual macOS failure.

## B05: provider interface

2026-12-15: SHA 3922aa9c60d4f478fc3c7c8fbbe42b12516882ee verified by [main CI #20](https://github.com/lukascernohorsky/IDE/actions/runs/49399314567) and [macOS CI #1](https://github.com/lukascernohorsky/IDE/actions/runs/49399314708), all six jobs successful. Added synchronous provider-neutral dispatch for model listing, chat and streaming, explicit adapter/context, length-bearing text, bounded request validation and unsupported-operation rejection without fallback. CTest exercises dispatch, binary-safe events, sink failure and invalid inputs with a test adapter. No production adapter or network call added; B06 implements model listing. Local compilation not performed in connector execution; new CI pending.

## B06: Ollama model listing

2026-12-15: B05 verified at 6f47941b8ab0721ee1ca701327aa5441811adce9 by [main CI #21](https://github.com/lukascernohorsky/IDE/actions/runs/49426653418) and [macOS CI #2](https://github.com/lukascernohorsky/IDE/actions/runs/49426653506), all six platforms successful. Added explicit synchronous Ollama tags adapter using existing HTTP transport and JSON decoder, bounded 1 MiB response, 4096 tokens and 1023-byte model names, duplicate decoded-key rejection and validation before model events. Caller supplies full tags URL and initializes HTTP. Chat/stream unsupported until later steps. Loopback and malformed-response tests added; local compilation not performed in connector execution; CI pending. Next B07.

## B07: Ollama non-streaming chat

2026-12-15: B06 verified at 2c68176d181ffad078ea5728f231b7255d00956c by [main CI #22](https://github.com/lukascernohorsky/IDE/actions/runs/49435488314) and [macOS CI #3](https://github.com/lukascernohorsky/IDE/actions/runs/49435488303), all six platforms successful. Added explicit chat URL, synchronous bounded POST with stream=false, full reply validation before content/done events, sink failure propagation and loopback tests for binary-safe content, incomplete replies, HTTP failure and missing configuration. Streaming and detailed error propagation remain later steps. No implicit network or workspace access. Local compilation not performed in connector execution; CI pending. Next B08.

## B08: Ollama streaming chat

2026-12-15: B07 verified at 6fb9d9685c53cac063a7bd7fbeec5011b8aba335 by [main CI #23](https://github.com/lukascernohorsky/IDE/actions/runs/49444288640) and [macOS CI #4](https://github.com/lukascernohorsky/IDE/actions/runs/49444288660), all six platforms successful. Added synchronous incremental NDJSON streaming with stream=true, bounded total response and record size (1 MiB), binary-safe content events, terminal done only after successful HTTP and framing completion, rejection of extra records, missing done, provider errors and truncated EOF. HTTP suppresses non-2xx body callbacks. Partial content may precede a later failure. Loopback regression tests added; local compilation not performed in connector execution; CI pending. Cancellation and asynchronous GUI integration remain later steps. Next B09.

## B09: cooperative cancellation

2026-12-15: B08 verified at 166f1e80ef751bee8ff4e970f66fcb0e407d7f93 by [main CI #24](https://github.com/lukascernohorsky/IDE/actions/runs/49460875420) and [macOS CI #5](https://github.com/lukascernohorsky/IDE/actions/runs/49460875414), all six jobs successful. Added optional caller-owned C17 atomic cancellation token, distinct cancellation results, libcurl progress and body checks, and Ollama event checks. Existing HTTP API remains available. Cancellation is cooperative; blocking DNS and callbacks may delay it, and already delivered events cannot be withdrawn. Tests cover pre-cancel and cancellation during streaming content. Local compilation not performed; new CI pending. GUI worker integration remains later work. Next B10.

- 2026-12-15: B09 SHA `0b552434267c92cb0db6fd9038e869fa11d471cb`: [main CI #25](https://github.com/lukascernohorsky/IDE/actions/runs/49463768254) and [macOS CI #6](https://github.com/lukascernohorsky/IDE/actions/runs/49463768249) failed. Debian GCC 14.2 log confirms two chat calls in ollama_tags.c (107, 113) passed a ninth cancellation argument to the legacy eight-argument HTTP API. Switch both to ide_http_request_cancel; preserve tests. Local compilation not performed; new push CI pending.

## B10: structured provider errors

2026-12-15: B09 fix verified at `db6303f152c8424cfdf1dda3a3773c9dd69be86a` by [main CI #26](https://github.com/lukascernohorsky/IDE/actions/runs/49473900425) and [macOS CI #7](https://github.com/lukascernohorsky/IDE/actions/runs/49473900382), all six platforms successful. Add distinct provider result categories for transport, timeout, HTTP status, response size limit, invalid protocol, provider-reported error, rejected event and allocation failure. Optional caller-owned diagnostic output is reset per dispatch, carries a numeric HTTP status only for HTTP rejection, and exposes fixed diagnostic messages rather than untrusted server text or URLs. Existing generic failure and cancellation results retained. Ollama tags/chat/stream tests assert exact result categories, status and cancellation. Local checkout unavailable (DNS); local compilation not performed. New push CI pending. No GUI bridge, automatic retry, cloud fallback or workspace access. Next B11 after green CI.

## B11: Tcl provider bridge

2026-12-15: B10 verified at `1e8aa897ba4744849a1b751edff7aaddbe601621` by [main CI #27](https://github.com/lukascernohorsky/IDE/actions/runs/49483671320) and [macOS CI #8](https://github.com/lukascernohorsky/IDE/actions/runs/49483671414), all six platforms successful. Add explicit synchronous ::ide::ai models|chat|stream url timeoutMs ?modelBytes messages? command. Messages are lists of role and standard UTF-8 byte array; result is a list of event-name/byte-array pairs. Use encoding convertto/convertfrom utf-8 at script boundary. Errors use Tcl errorCode {IDE AI numeric-code http-status}, fixed diagnostic text. No script evaluation of responses, no implicit network or workspace access. Bound timeout to 120 seconds and endpoint to printable ASCII 4096 bytes. Stream events buffered until success; no GUI-thread cancellation or asynchronous delivery yet (B12 must address this before interactive use). Added headless loopback bridge CTest with binary-safe content and error assertions. Local compilation not performed in connector execution; CI pending. Next B12 after green CI.

## B12: asynchronous Tk chat

2026-12-15: B11 verified at `5d709b040c55084f2fb859dbb76b774765520a86` by [main CI](https://github.com/lukascernohorsky/IDE/actions/runs/49485437912) and [macOS CI](https://github.com/lukascernohorsky/IDE/actions/runs/49485437794), all six platforms successful. Add one native joinable Tcl worker per interpreter, bounded copied request storage and append-only atomically published response buffer (1 MiB each), 25 ms Tk polling, cooperative cancellation and join on interpreter deletion before curl cleanup. No external Thread package, no Tcl objects shared with worker, no evaluation of provider content. Explicit endpoint/model and Send, Stop, Clear, bounded context, successful turns only in history, partial failures marked and excluded. Model selection is manual in B12; persistent configuration and discovery UI are later work. Loopback async tests exercise partial delivery, responsiveness, cancellation, provider/HTTP errors, bounds and shutdown. Local checkout blocked by DNS and Tcl development headers unavailable; local compilation and graphical chat interaction not verified. New CI pending. Cancellation and shutdown may wait for blocking DNS/libcurl. Next B13 after green CI.

- 2026-12-15: B12 SHA `f4b288bf1a16e6d85db9970cc0eff53adab30371`: [main CI](https://github.com/lukascernohorsky/IDE/actions/runs/49517220270) failed on Windows UCRT64 Tcl 8.6.18; FreeBSD, NetBSD, OpenBSD, Debian and [macOS CI](https://github.com/lukascernohorsky/IDE/actions/runs/49517220112) passed. [Windows log](https://github.com/lukascernohorsky/IDE/actions/runs/49517220270/job/152446957063) reports a child segmentation violation at 1.57 s in ai_async (11/12 tests passed) and a signedness warning. Likely cause: Tcl_JoinThread was passed NULL for its exit-code output; Windows Tcl 8.6 join code writes through that pointer (see generic/tclThreadJoin.c). Use valid int storage on every platform and fix the signedness comparison after validating n > 0. Add eight repeated completion/join cases and flushed phase markers; retain existing tests. No stack trace available, root cause not yet verified by a passing rerun. Local build unavailable (GitHub DNS resolution failed and Tcl development headers absent); new CI pending. B13 remains gated.

## B13: AI configuration and explicit model discovery

2026-12-15: B12 fix verified at `12fdd46466fb241ac83b56496a450f1267b0263b` by [main CI](https://github.com/lukascernohorsky/IDE/actions/runs/49526398566) and [macOS CI](https://github.com/lukascernohorsky/IDE/actions/runs/49526398632), all six platforms successful. Add versioned data-only bounded configuration, explicit save, platform user settings paths, validated HTTP(S) Ollama chat URL without credentials/query/fragment, model, timeout and request context byte limit. No implicit network at startup; model discovery is explicitly requested, uses the same native worker and same-origin tags path, and publishes bounded NUL-separated validated names. No workspace access or cloud fallback. Tests exercise persistence, invalid values, non-evaluation, size limits and asynchronous model success/HTTP failure. CI audit of B12 logs: FreeBSD 298 s, NetBSD 150 s, OpenBSD 114 s, Windows 88 s, Debian 48 s, macOS 20 s (first/last log timestamps, excluding queue). FreeBSD dependency setup consumes nearly all runtime, including 66 packages and LLVM/Mesa; core CTest only 2.76 s. Recommend separate CI-only change for verified cache/prepared VM options and timing, no test reduction or workflow changes in B13. Local checkout DNS failure; native build not run. New CI pending; next B14 after green CI.

## B14: desktop AI integration

2026-12-15: B13 verified at `5cffb84b8e178b1f986aa4644b7dd697bacb3c6a` by [Build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49555854748) and [macOS build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49555854782), all six desktop jobs successful. Add real Tk integration test to all six graphical jobs, preserving existing smoke and core checks. Explicit discovery, save, send, multi-turn history, HTTP failure exclusion, context limit and close are exercised through native worker and loopback HTTP. Fixture matches exact serialized prompts and rejects extra editor content. Existing headless tests cover cancellation and streaming. Real Ollama and llama.cpp not verified; issue #5 remains open. Local native build and GUI test not performed in connector environment; new CI pending.

## B15: shared llama-server request serialization

2026-12-15: B14 verified at `cff02ad091a7d462efd643844226e254dc40a382` by [Build and test #32](https://github.com/lukascernohorsky/IDE/actions/runs/49559797810) and [macOS build and test #13](https://github.com/lukascernohorsky/IDE/actions/runs/49559797859), all six desktop jobs successful. The text-only OpenAI-compatible llama-server /v1/chat/completions request uses the same model/messages/stream structure as Ollama (upstream: https://github.com/ggml-org/llama.cpp/blob/master/tools/server/README.md). Extract the existing bounded serializer into provider-neutral chat_request with the Ollama API preserved as a wrapper; no duplicate encoder or new dependency. Add exact wire-format, legacy equivalence, malformed UTF-8, invalid input and hard-limit regression tests. No HTTP adapter, SSE parsing, credentials, tools or runtime provider selection yet. Local checkout unavailable (DNS); local native build not run. New CI pending. Approved roadmap updated; next B16 after green CI.

## B16: bounded llama-server replies and SSE framing

2026-12-15: B15 verified at `edf8cdd3a07558c0cd61c3f3452264efcd265d74` by [Build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49567774986) and [macOS build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49567775012), all six desktop jobs successful. Reuse validated JSON string decoding helpers, add allocation-free single-choice text-only llama-server decoder with explicit lengths, decoded duplicate-key rejection, strict role/index/finish checks and remote-error flag without server text. Distinguish length/content-filter termination from normal stop. SSE parser supports fragmented LF/CRLF/CR and multiline data, 1 MiB total, caller-owned bounded buffers, required single [DONE], no data after terminal marker and terminal failure on truncated EOF or rejected callback. Unsupported tool calls, multiple choices and usage-only chunks are rejected; request serializer does not request usage chunks. Tests cover binary-safe content, Unicode, limits, malformed replies, every two-chunk split, byte-by-byte feeding and terminal errors. B17 must compose decoder, finish reason, SSE and HTTP status/cancellation before exposing success. No networking or new dependencies. Local native build not performed in connector execution; CI pending. Next B17 after green CI.

## B17: llama-server HTTP provider

2026-12-15: B16 verified at `cab83aa411423ab15d774e73ef5fea85af13b81d` by [Build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49574371035), all five main jobs successful. [macOS](https://github.com/lukascernohorsky/IDE/actions/runs/49574370920) queued at inspection, not verified and not a development blocker. Add explicit llama-server models/chat/stream adapter using shared bounded JSON serializer, validated single-choice replies, SSE [DONE] plus finish_reason validation and existing cancellation-aware HTTP transport. Validate all model IDs before emitting; no credentials, redirects, proxy, fallback or workspace access. Truncated completions fail without DONE; partial streamed content must be discarded from successful history. Loopback tests cover exact request payloads, model validation, ordinary chat, streaming, missing/early/extra terminal markers, length termination, remote and HTTP errors, sink rejection, cancellation and timeout. No GUI provider selection yet. Local native build and actual llama-server validation not performed in connector execution; CI pending. Next B18 after main gate passes; actual macOS failure blocks progress.

## B18: explicit provider selection

2026-12-15: B17 verified at `99508409d83b60668c647fdc96b9424ead5d9240` by [Build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49590804835), all five main jobs successful. [macOS](https://github.com/lukascernohorsky/IDE/actions/runs/49590804598) job cancelled without reported steps; cause unknown, not verified or blocking development. Add explicit llama commands to synchronous bridge and native worker, preserving existing Ollama calls. Settings version 2 adds provider, migrates version 1 data as Ollama without executing or rewriting on load, keeps existing settings path. Validate provider-specific chat suffix and derive model-list endpoint on same origin. GUI readonly provider selection, explicit save/discovery, disabled during active request; changing provider clears previous session, models and endpoint, and send session identity includes provider. No automatic fallback or network on selection. Tests cover legacy migration, provider validation, async llama model list/stream/truncation, synchronous model list and GUI provider switching. Local native build and actual provider tests not performed in connector environment; CI pending. Next B19 after green main CI.

## B19: bounded context planning

2026-12-15: B18 verified at `5e3516425b70444261698b367c6d36de31f0f66b` by [Build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49600841142) and [macOS build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49600841331), all six desktop jobs successful. Add pure Tcl context planner with configurable 32768 estimated token window and 4096 reply reserve, v1/v2 migration to settings v3, hard existing byte/message limits and newest contiguous whole-turn history. Current prompt is never truncated. GUI displays estimated input and output and omitted turn count. History selection committed only on successful response, hard retention cap after response. Estimate uses rounded UTF-8 bytes/4 plus approximate template overhead; not an actual tokenizer, guaranteed token upper bound, or server-side output cap. Provider-measured usage is unavailable in this stage and not fabricated. Tests cover Unicode byte counting, limits, migration and whole-turn trimming. No native build or local tests executed in connector environment; CI pending. Next B20 after green CI.

## B20: security review and hardening

2026-12-15: B19 at `071358680cd54c35beba0776536073cfebc50036` verified by [Build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49630025273), all five main jobs successful. [macOS](https://github.com/lukascernohorsky/IDE/actions/runs/49630025374) initially cancelled without steps; retry queued, cause unknown. Reviewed native provider dispatch, bounded JSON serialization and reply decoders, HTTP transport, asynchronous thread ownership and GUI history/configuration. Found native endpoint restrictions weaker than GUI, and Ollama ignored done_reason and non-text message fields. Enforce ASCII URL length, no query/fragment/backslash/control bytes in shared HTTP transport; existing userinfo/redirect/proxy/TLS restrictions preserved. Validate optional Ollama assistant role, reject nonempty tool calls and function calls, treat length termination as remote failure without DONE or history commit (legacy missing/empty reason retained for compatibility). Tests cover native URL rejection, malformed roles and unsupported tools, terminal reason and synchronous/asynchronous truncated streams. Remaining limitations: explicit user endpoint may be remote; no host sandbox or agent permissions yet; HTTP is plaintext if explicitly selected; token estimates are not actual usage; duplicate-key checks have bounded but quadratic cost; no fuzz/sanitizer runs, actual provider unavailable, local clone DNS failed. B20 CI pending; do not close #5 or claim full security certification. Next C01 after gate passes; actual server acceptance remains outstanding.

## C01: multi-document editor tabs

2026-12-16: B20 verified at `577bbea3c0f4763d413bf26626ad80b54093f0ed` by [Build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49637359473) (five desktop jobs) and [macOS build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49637359598) (macOS), all successful. Implement notebook tabs with independent text widgets, undo histories, paths, original bytes, BOM and EOL; dirty labels, explicit close/save/discard/cancel, quit checks for every tab, normalized-path duplicate prevention and Save As collision rejection. Preserve the existing document save safeguards. Extend existing GUI smoke test for multiple tabs, independent undo, save, BOM/EOL, external changes, duplicate paths and cancellation; adapt AI GUI sentinel to active editor widget. Native build/local GUI tests not performed: local Git checkout fails DNS resolution. New CI pending; C01 is not yet verified. Hard-link aliases are not detected; workspace/file tree and recovery are later stages. Next C02 after green CI. Issue #4 remains open.

2026-12-16: C01 SHA `0cb09136793725857c2233f8c9eef26e8615b6c1` failed [Build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49725957434) on all five platforms and [macOS build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49725959559). Debian core CTest passed 18/18; GUI smoke failed with Tcl expression syntax error (invalid character "." in $a.text); the same failure was observed in FreeBSD and macOS logs. Quote the concatenated widget pathname in the expression, retaining all regression assertions. Local Linux/Xvfb smoke test using manually copied Tcl editor/document sources and the corrected full smoke script passed on Tcl/Tk 8.6.16. Full native checkout/build unavailable because github.com DNS resolution failed in the local environment. New cross-platform CI pending; do not mark C01 verified or proceed to C02 until the development gate passes.

## C02: file tree

2026-12-16: C01 verified at `45f983e12b6730755d9a69f5def6d366db3c63c4` by [Build and test](https://github.com/lukascernohorsky/IDE/actions/runs/49727769580) and [macOS](https://github.com/lukascernohorsky/IDE/actions/runs/49727769684), all six desktop jobs successful. Add explicit folder chooser, read-only Tk tree, lazy one-level directory expansion, directories first, hidden files, refresh and file activation through existing document tabs. Skip symlinks and special files; no automatic scan at startup, no AI access, no project persistence. GUI regression extends existing smoke test with temporary nested directory, hidden file, literal metacharacters, lazy expansion, duplicate opening and refresh preserving open buffers. Directory enumeration is synchronous and unbounded per directory; large directories or slow mounts may stall UI. No filesystem sandbox or race-free path confinement is claimed. Local tests not executed in this run; new CI pending. Next C03 after green CI. Issue #4 remains open.

2026-12-16: C02 at `d3fd879151198c65d77fa6eafe56a1146a0a2cf4` passed [main CI #41](https://github.com/lukascernohorsky/IDE/actions/runs/49740382390) (Debian, FreeBSD, NetBSD, OpenBSD, Windows) and [macOS CI #22](https://github.com/lukascernohorsky/IDE/actions/runs/49740382410). C02 is verified; earlier limitations remain.

## C03

2026-12-20: Draft for #4. Add explicit project metadata and workspace selection No implicit file execution or scan; single active root; project switch preserves all open tabs. Local validation: Tcl 8.6 headless project tests 4/4; native GUI not tested. Cross-platform CI intentionally pending user approval; no release claim.

## C04

2026-12-20: Draft for #4. Add bounded lexical syntax highlighting C-family, Tcl/Python/shell and Erlang approximations, not full parsers; large documents are not colored; no LSP. Local validation: Tcl 8.6 lexical tests; GUI unverified. Cross-platform CI intentionally pending user approval; no release claim.

## C05

2026-12-20: Draft for #4. Add literal project search and reviewed editor replacement Searches saved files only; bounded file size, depth and result count, but synchronous glob/slow mounts may stall. Replaces one explicitly selected document in its unsaved editor, never mass-writes files. No race-free filesystem confinement. Local validation: Tcl 8.6 search tests 3/3; GUI unverified. Cross-platform CI intentionally pending user approval; no release claim.

## C06

2026-12-20: Draft for #4. Add opt-in recovery snapshots and detached restoration Autosaves a user-selected separate file; no automatic recovery at startup, source paths not reused. File contents may be sensitive, no encryption; optimistic check not race-free. Local validation: Tcl 8.6 recovery tests 4/4; GUI unverified. Cross-platform CI intentionally pending user approval; no release claim.

## C07

2026-12-20: Draft for #4. Add explicit asynchronous argv-only process channel No implicit shell, agent access, or redirection from user arguments; output is bounded per read. Portable cancellation, reliable child exit status, process groups and sandboxing are still outstanding; EOF does not prove child exit. Local validation: Tcl 8.6 real child fixture 2/2; BSD/Windows/macOS unverified. Cross-platform CI intentionally pending user approval; no release claim.

## C08

2026-12-20: Draft for #4. Add explicit project build and run task dialog Task metadata is never executed on load, requires confirmation, and runs with normal user permissions. Output bounded; process exit status remains unverified. No automatic task discovery. Local validation: Tcl 8.6 task tests 3/3; GUI unverified. Cross-platform CI intentionally pending user approval; no release claim.

## C09

2026-12-20: Draft for #4. Add explicit line-oriented interactive subprocess console This is a preliminary console, not a full terminal: no PTY/ConPTY, cursor control, resize, signal forwarding, password hiding or ANSI interpretation. Do not mark the terminal acceptance gate complete. Local validation: Tcl 8.6 interactive child test 1/1 after correcting literal pattern assertion; GUI unverified. Cross-platform CI intentionally pending user approval; no release claim.

## C10

2026-12-20: Draft for #4. Add integrated workspace and GUI regression coverage All new tests registered with existing CTest/GUI workflows. C07 native process lifecycle and C09 full terminal remain open; no acceptance closure or release claim. Local validation: Tcl 8.6: 22/22 headless tests across eight scripts; UI sources load; no native compiler build or GUI display available. Cross-platform CI intentionally pending user approval; no release claim.

## 2026-12-21 — C03–C10 integration, issue #4

Integrate PRs #14–#21 from 12abbee2cb0994990b1aff79c7d2e120e4582f7a, preserving the stack. Previous verified main d3fd879 passed [CI #41](https://github.com/lukascernohorsky/IDE/actions/runs/49740382390) and [macOS #22](https://github.com/lukascernohorsky/IDE/actions/runs/49740382410). C07 now uses native process groups or Windows Job Objects and direct child exit status. C09 includes PTY/ConPTY, keyboard input, resize, basic VT screen and a real terminal fixture. See workspace.md for remaining compatibility limits.

Linux local check with cc C17, warnings as errors, and Tcl 8.6.16 passed 28/28 tests across project, syntax, search, recovery, process, tasks, terminal and workspace. The local process bridge was loaded as a shared library using temporary declarations against the system Tcl runtime because development headers, CMake and the graphical test environment were unavailable. Native IDE build, GUI, Windows, macOS and BSD verification await CI on the integration SHA. Keep #4 open until acceptance evidence is available.

## 2026-12-24 — terminal character editing, issue #4

On draft base `5bf88781ce499981419182ce37be87fb95391563`, implement ANSI ICH (CSI @), DCH (CSI P) and ECH (CSI X) in the existing fixed-grid screen. Character and palette rows shift together; the cursor stays at the edit column, counts default to one and are limited to the remaining row. Erasure uses the existing default-cell convention. Debian local native build (C17, warnings as errors, Tcl 8.6.16, AI disabled) and all 104 headless tests, including the 100 MiB document test and 10 terminal tests, passed. Previous cross-platform qualification is recorded in [CI #243](https://github.com/lukascernohorsky/IDE/actions/runs/51626130257); this draft has not run desktop CI or graphical tests. No full terminal-emulation or release claim.

## 2026-12-24 — navigate project search results, issue #4

On draft base `07cdc260ed9057878f436fec09a228c07aae2bc2`, opening a search result moves the editor cursor to the first matching line and scrolls it into view. Recompute the position from the current buffer using the last search's literal query and case setting, so unsaved edits cannot make a reported disk line misleading. If the editor no longer contains a match, preserve its cursor and text and display a clear status message. The replace action retains its previous cursor/confirmation behavior. Debian native C17 AI-disabled build with warnings as errors, Tcl 8.6.16 and all 106 headless tests (including 100 MiB document and 19 search tests) passed. Added a native Tk widget regression for the changed-buffer case, but graphical verification and new desktop CI remain pending; previous [CI #243](https://github.com/lukascernohorsky/IDE/actions/runs/51626130257) covered a different source tree.

## 2026-12-24 — scrollable project search result list, issue #4

On draft base `a2f017e798470cd998d1aaaea9b9e0b60f48d780`, search rows display project-relative path names using whole path components while retaining absolute activation paths. The original result count and first matching line remain displayed. Horizontal and vertical Tk scrollbars make long names and many results accessible, and resizing the dialog expands its result list rather than the controls. Debian native C17 AI-disabled build with warnings as errors, Tcl 8.6.16 and all 108 headless tests (including 100 MiB document and 21 search tests) passed. Added GUI regression for 26 rows, long relative names and actual scrollbar commands; graphical execution and new cross-platform CI pending. Prior [CI #243](https://github.com/lukascernohorsky/IDE/actions/runs/51626130257) covered a different source tree.

## 2026-12-24 — editor line navigation, issue #4

On draft base `bb53f5d69513b080bd3fd249bc1f1fe9bff07dd7`, add Navigate → Go to Line (Ctrl+G/Command+G), a nonmodal line-number dialog that validates decimal input against the current document, preserves content and dirty state, and refuses navigation when the active document has changed. Fix the related editor tab-label issue where Tcl numeric coercion changed filenames such as 0005 and 0x10. Debian native C17 AI-disabled build with warnings as errors, Tcl 8.6.16 and all 110 headless tests (including 100 MiB document and two new line validation tests) passed. Added GUI regressions for menu action, keyboard, range/cursor/dirty state, tab switch and numeric filenames; GUI execution and current desktop CI pending. Prior [CI #243](https://github.com/lukascernohorsky/IDE/actions/runs/51626130257) covered a different source tree.

## 2026-12-24 — reload saved editor from disk, issue #4

On draft base `d15f48983add44a456ffedcf6f3afcccfe145827`, add File → Reload from Disk, available for saved tabs only. Modified buffers require explicit discard approval; a failed disk read/decode leaves the editor untouched. Successful reload retains the editor tab and clamps the prior cursor to the new document, clears undo and dirty state, refreshes the original bytes and encoding metadata for later saves, and schedules syntax highlighting. Debian native C17 AI-disabled build with warnings as errors, Tcl 8.6.16 and all 112 headless tests (including 100 MiB document and two new disk-reload tests) passed. Added GUI regression for menu, cursor, reload cancellation, accepted reload and untitled menu state; graphical execution and current desktop CI pending. Prior [CI #243](https://github.com/lukascernohorsky/IDE/actions/runs/51626130257) covered a different source tree.

## 2026-12-24 — editor indent/outdent, issue #4

On draft base `8135b95a694eb24a95ab859a40f739fd25b089cc`, add Edit → Indent Lines and Outdent Lines, with Ctrl/Command+] and Ctrl/Command+[ shortcuts. These operate on the selected complete lines or the current line, with a selection ending at column zero excluding the next line. Indentation adds four spaces; outdent removes one initial tab or up to four initial spaces, preserving the remaining content and line breaks. The operation retains a full-line selection or adjusts the single-line cursor and is grouped for undo. Debian native C17 AI-disabled build with warnings as errors, Tcl 8.6.16 and all 114 headless tests (including 100 MiB document and two new indentation tests) passed. Added GUI regression for menu, keyboard, selected-line boundaries and undo/redo; graphical execution and current desktop CI pending. Prior [CI #243](https://github.com/lukascernohorsky/IDE/actions/runs/51626130257) covered a different source tree.

## 2026-12-24 — reveal active editor in the project tree, issue #4

On draft base `4981c1292bc28e163fcd8eb001bf26308d1bc9d7`, add Navigate → Reveal in Project Tree (Ctrl/Command+Shift+E). Compare normalized path components, expand and select only the active file's ancestor chain, reconcile an already-loaded parent when its new child is missing, and focus the file tree. Untitled files, unavailable paths and files outside the open folder preserve selection and report a status message. Debian native C17 AI-disabled build with warnings as errors, Tcl 8.6.16 and all 116 headless tests (including 100 MiB document and two new project path tests) passed. Added GUI regression for menu, keyboard, lazy ancestor expansion, unchanged sibling state, newly added file and untitled handling; graphical execution and current desktop CI pending. Prior [CI #243](https://github.com/lukascernohorsky/IDE/actions/runs/51626130257) covered a different source tree.

## 2026-12-24 — explicit editor line-ending format and status, issue #4

On draft base `8a357ced01ea113757d8667168dee2dc29f3c9f6`, report UTF-8/BOM and LF/CRLF/CR in the editor status bar and add File → Save with Line Endings. The explicit save encodes the same normalized editor text using the chosen convention, preserves the existing BOM preference and external-change safeguard, and updates the editor's saved format and original bytes only after a successful write. Debian native C17 AI-disabled build with warnings as errors, Tcl 8.6.16 and all 118 headless tests (including 100 MiB document and two new format/snapshot tests) passed. Added GUI regression for menu, disk bytes, status and failed conversion with external changes; graphical execution and current desktop CI pending. Prior [CI #243](https://github.com/lukascernohorsky/IDE/actions/runs/51626130257) covered a different source tree.

## 2026-12-24 — explicit editor whitespace formatting, issue #4

On draft base `30a1e7759acc12198c276af8d41ea3cceba905d6`, add Edit → Trim Trailing Whitespace and Ensure Final Newline. Trim removes trailing ASCII spaces/tabs without changing internal or non-ASCII whitespace or existing line breaks. Ensure Final Newline adds one newline only to nonempty text without a final newline. Both act on the current editor only, preserve/clamp its cursor, are grouped separately for undo, do not add redundant edits on repetition, and do not write files. Debian native C17 AI-disabled build with warnings as errors, Tcl 8.6.16 and all 120 headless tests (including 100 MiB document and two new whitespace-format tests) passed. Added GUI regression for menu, cursor and independent undo; graphical execution and current desktop CI pending. Prior [CI #243](https://github.com/lukascernohorsky/IDE/actions/runs/51626130257) covered a different source tree.

## 2026-12-24 — coordinated IDE test readiness, issue #4

On draft base `2afdd40c0ce30bfcd46e31bbe7b662ab75cc544d`, execute the same full native Tk GUI event suite in the existing FreeBSD, NetBSD and OpenBSD jobs after their Xvfb readiness checks. Native Make already executes this suite on Linux, Windows and macOS; no additional runner/job or duplicate macOS workflow is introduced. Existing AI-disabled desktop builds and all other tests remain unchanged. Parsed CI YAML and checked the three BSD GUI calls plus unchanged job counts; all 45 Tcl source scripts were complete. Actual Debian AI-disabled strict C17 native build and 120/120 headless tests (including 100 MiB) passed. Separately built and installed libai from staged source tree `6502aad0ae236c3188a55023f6889aebe32444d94f8019974721d7d2c03bf4ee`, then compiled IDE base tree `690222ce81856d40d79aeb3c4ac5eaa649f63bf8` with that exact archive and headers: strict C17 AI-enabled build, 120/120 headless tests, and all four AI configuration/context/bridge/async test scripts passed (local deterministic HTTP fixture only). Graphical execution and cross-platform CI remain pending; prior [CI #243](https://github.com/lukascernohorsky/IDE/actions/runs/51626130257) covered a different source tree.

## 2026-12-24 — coordinated CI results and per-tab editor wrap, issue #4

On integration candidate `3dca418eb16ac707655f1ca915a39aa0f9515ba1` ([PR #51](https://github.com/lukascernohorsky/IDE/pull/51)), [Build and test #244](https://github.com/lukascernohorsky/IDE/actions/runs/51662374337) passed FreeBSD, NetBSD and OpenBSD (all three GUI suites 45/45), but Debian and Windows failed search-20/21 from a non-UTF-8 nested Tcl source. [Native Make #176](https://github.com/lukascernohorsky/IDE/actions/runs/51662374335) passed all four Linux make/bmake AI-on/off jobs (each GUI 45/45, both AI-enabled local tests completed); the Windows job failed only the same search tests. [macOS #225](https://github.com/lukascernohorsky/IDE/actions/runs/51662374398) ended with its job cancelled and no recorded steps or available log; the cause is unconfirmed and macOS is not verified. [PR #52](https://github.com/lukascernohorsky/IDE/pull/52) corrected the nested source encoding and passed locally; new CI remains pending.

On draft base `8738c70ab4cd2c7e48ec50e5b49bd12530c8b4ff`, add View → Word Wrap as a per-tab display setting. It wraps words, automatically removes/restores the horizontal scrollbar, retains the cursor and does not change document bytes, dirty state or format. Switching tabs updates the menu check state to match the selected widget. Debian native C17 AI-disabled build with warnings as errors, Tcl 8.6.16 and all 120 headless tests (including 100 MiB) passed with `LC_ALL=C`. Added GUI regression for per-tab toggle, scrollbar, cursor and unchanged document; the new GUI regression and cross-platform CI have not yet been executed.

## 2026-12-24 — save all modified editors, issue #4

On draft base `1c06ebb9f3cb327029b0508580130ba320fa81d5`, add File → Save All. Snapshot the notebook tab order, skip clean tabs, use ordinary per-tab save semantics for each modified tab, and stop/select the first tab whose save is cancelled or unsuccessful. Untitled tabs still require the regular save-file chooser, file-format metadata and outside-change checks are retained, and earlier successful saves are not rolled back. Successful Save All does not switch the active tab. Debian native C17 AI-disabled build with warnings as errors, Tcl 8.6.16 and all 120 headless tests (including 100 MiB) passed with `LC_ALL=C`. Added two real Tk GUI regressions for multi-tab saves, BOM preservation, clean untitled handling, external conflict, partial save and cancelled untitled chooser; new GUI regressions not executed locally. The previous coordinated run #245/#177/#226/#69 qualified the prior word-wrap tree, not this new draft.

## 2026-12-24 — preserve tabs on cancelled batch close, issue #4

On draft base `cc9546a2870caa87bf18d90616f19be0892bf5a4`, make Close Others and Close Tabs to the Right preflight every modified target before removing any editor; add File → Close All Tabs using the same operation. Cancellation or an unsuccessful save selects the affected tab and leaves the target set open, without undoing earlier successful saves. Check dirty state and the explicitly approved text after nested dialogs so later edits are not discarded without approval. Successful batch close retains a surviving active tab where possible, otherwise selects the designated fallback or creates a blank editor. Debian native C17 AI-disabled build with warnings as errors, Tcl 8.6.16 and all 120 headless tests (including 100 MiB) passed with `LC_ALL=C`. Added two real Tk regressions for save-then-cancel, successful close, invalid target and an intervening edit after approval. New graphical tests have not run locally; previous coordinated CI qualified a different tree.

## 2026-12-24 — duplicate current editor line, issue #4

On draft base `4e8f0b0f27d1b6e638271db755cde13f777025f2`, add Edit → Duplicate Current Line. It copies the current logical line below itself, retains the cursor column, clears selection and uses one undo group, without changing other documents or saving automatically. Debian native AI-disabled C17 forced rebuild with warnings as errors, Tcl 8.6.16 and all 120 headless tests (including 100 MiB) passed with `LC_ALL=C`. Tcl sources are complete. Added native Tk regressions for Unicode and selection, final line without a newline, empty document and independent undo; the new GUI tests have not run locally because a graphical display is unavailable.

## 2026-12-25 — move current editor line, issue #4

On draft base tree `94f54039b945c2e93d7f4109c61b784dc30a52a2` (PR #57), add Edit → Move Current Line Up / Down. It swaps adjacent logical lines without automatic save, preserves the cursor column, clears selection on successful moves and makes each text swap independently undoable. Movement beyond the document is a no-op; identical adjacent lines navigate without changing dirty state. Forced native C17 AI-enabled and AI-disabled builds with warnings as errors, and all 120 headless tests (including 100 MiB) passed with `LC_ALL=C` on both configurations. Added native Tk regressions for Unicode, boundary, final empty line, identical lines and independent undo; source completeness checked. GUI regressions not executed locally because a graphical display is unavailable.

## 2026-12-25 — delete current editor line, issue #4

On draft base tree `95b3a9173c8cd690c136c4e9afd5cd03c22e7395` (PR #58), add Edit → Delete Current Line. It deletes the cursor's logical line and the appropriate line separator, clears selection on successful edits, clamps the cursor column to the remaining text and groups each operation into one undo. The empty document is unchanged; files are not saved automatically. Forced AI-disabled native C17 with warnings as errors, and all 120 headless tests (including 100 MiB) passed with `LC_ALL=C`. Added two real Tk regressions for Unicode and selection, final and single lines, final empty line, no-op and independent undo; source completeness checked. GUI tests have not run locally because a graphical display is unavailable.

## 2026-12-25 — toggle editor line comments, issue #4

On draft base tree `b3e15ec08fd10a5ef275da41573f57e3abf38519` (PR #59), add Edit → Toggle Line Comments with textual //, # and % markers according to recognized saved filename syntax. Comments or uncomments the selected logical lines, or the cursor line, preserving blanks and indentation, without automatic save. Untitled, Makefile and unrecognized documents are unaffected; this is not a grammar-aware parser. Forced AI-disabled and AI-enabled native C17 with warnings as errors, and all 122 headless tests (including 100 MiB) passed with `LC_ALL=C` in both configurations. Added two pure Tcl regressions for marker types, Unicode, indentation, mixed comments, blanks and invalid marker, and two native Tk regressions for selection/undo/no automatic save and untitled no-op. Source completeness checked. GUI tests have not run locally because a graphical display is unavailable.

## 2026-12-25 — editor selection case conversion, issue #4

On draft base tree `b6ece542c82d9b6ad4cc465a8bc0084c61986040` (PR #61), add Edit → Uppercase Selection and Lowercase Selection with Tcl Unicode case mapping, retaining the selected range and one undo record per changed selection. No selection, multiple disjoint ranges, or identical output are no-ops; never save automatically. One pure Tcl test covers Unicode, whitespace and numeric text, and two native Tk regressions cover partial multiline selection, undo, and unchanged text. Forced native C17 AI-disabled and AI-enabled builds with warnings as errors passed; both ran all 123 headless tests (including the 100 MiB document) under `LC_ALL=C`. The AI-enabled build also passed all four local AI fixtures against the installed libai #41 candidate. Tcl source completeness checked; graphical runtime verification awaits desktop CI (no DISPLAY locally).

## 2026-12-25 — scoped trailing whitespace cleanup, issue #4

On draft base tree `7c93337ad8736276dcdfd5e4fa929d7197e7fbaa` (PR #62), add Edit → Trim Trailing Whitespace in Selected Lines. It reuses the established logical-line transform path and the existing ASCII trailing whitespace cleanup, without modifying other lines or implicitly saving. The current line is used without a selection; column-zero selection boundaries exclude the following line. The selected logical range is retained, and an unselected cursor is clamped only if past the shortened end. Two native Tk regressions cover scope, Unicode whitespace, undo/redo, cursor and unchanged text. Forced native C17 AI-disabled and AI-enabled builds with warnings as errors, both 123/123 headless tests (including 100 MiB), and all four local AI fixtures against the installed libai #42 candidate passed. Tcl completeness and staged whitespace check passed; GUI tests await desktop CI (no DISPLAY locally).

## 2026-12-25 — duplicate selected text, issue #4

On draft base tree `44d033016c3203e9c7749b337d70ef8aa0585ce9` (PR #64), add Edit → Duplicate Selection. It inserts exactly the selected characters directly after the original, selects the copy, and uses a separate undo record. The Tk-only final newline is excluded, and absent, empty, or disjoint selections are unchanged. Two native Tk tcltest regressions cover multiline Unicode, numeric-only content, selection endpoints and undo/redo. Forced strict native AI-off and AI-on C17 builds each passed 123/123 large headless tests; all four local AI fixtures against the installed libai #43 passed. Tcl completeness and staged whitespace checks passed; the native GUI fixtures await desktop CI (no DISPLAY locally).

## 2026-12-25 — select current logical line, issue #4

On draft base tree `bcbc686447ae180f5e44c461f7fd056657522dd8` (PR #65), add Edit → Select Current Line. It selects the complete logical line including a real newline, rather than a wrapped display row, without modifying content, cursor, save state or undo stack. A final empty logical line clears the selection; the implicit Tk newline is excluded. Two native Tk tcltest regressions cover multiline Unicode, empty and numeric lines, replacement of an existing selection, cursor preservation and unchanged undo history. Strict native AI-off and AI-on C17 builds each passed 123/123 large headless tests, and all four local AI fixtures against installed libai #44 passed. Tcl completeness and staged whitespace checks passed; GUI fixtures await desktop CI (no DISPLAY locally).

## 2026-12-25 — select current word, issue #4

On draft base tree `e4e01a03292cba62ea7074f96c40b519a77ab8ad` (PR #67), add Edit → Select Current Word. It replaces the existing selection with the Unicode word or identifier at the cursor, clearing the selection at punctuation, whitespace or the document end. Content, cursor, modified status and undo history stay unchanged. Two native Tk tcltest regressions cover Unicode identifiers, numeric-only words, punctuation, spaces and final document bounds. Strict native AI-off and AI-on C17 builds each passed 123/123 large headless tests, and all four local AI fixtures against installed libai #45 passed. Tcl completeness and staged whitespace checks passed; GUI fixtures await desktop CI (no DISPLAY locally).

## 2026-12-25 — select complete document, issue #4

On draft base tree `0912156cd46ea41b7c1896013c392cc6e03a40ee` (PR #68), add Edit → Select All for the active editor. It selects only real document text, including an actual trailing newline, and clears any selection in an empty document. Selection does not change content, insertion cursor, modified state or undo stack. Two native Tk tcltest regressions cover Unicode multiline text, retained undo/redo history, empty and clean tabs and unaffected content in another tab. Linux strict native C17 AI-disabled and AI-enabled builds each passed 123/123 large headless tests, and all four local AI fixtures against the installed libai #46 candidate passed. Tcl completeness and staged whitespace checks passed; GUI fixtures await desktop CI (no DISPLAY locally).

## 2026-12-25 — select current paragraph, issue #4

On draft base tree `ffb17fa5808217e63dfd42575a92e6e8ef4cf892` (PR #70), add Edit → Select Current Paragraph for consecutive nonblank logical lines, independent of wrapping. ASCII space/tab-only and empty lines separate paragraphs; the physical terminating newline is included but the implicit Tk newline is excluded. Empty or separator lines clear the selection. Two native Tk tcltest regressions cover Unicode multiline text, separator lines, final bounds, cursor and unchanged undo/modified state. Strict native C17 AI-off and AI-on builds each passed 123/123 large headless tests, and all four local AI fixtures against installed libai #47 passed. Tcl completeness and staged whitespace checks passed; GUI fixtures await desktop CI (no DISPLAY locally).

## 2026-12-25 — join logical editor lines, issue #4

On draft base tree `476152df47e3ad4d3674ac73ea78e9cdc4d37acb` (PR #71), add Edit → Join Lines for selected complete logical lines or the current line and its next neighbor. The explicit text operation removes ASCII whitespace at join boundaries and separates consecutive nonblank parts with one space, while preserving internal characters, first-line indentation and last-line trailing whitespace. A selection ending at column zero excludes the following line; a single selected line joins with its next neighbor. No following line or disjoint selection is a no-op. The edit is independently undoable, updates the cursor or selected range, and never saves automatically. Added two pure Tcl regressions and three native Tk regressions covering Unicode, blank lines, logical selection bounds, cursor and undo/redo. Strict Debian native C17 AI-disabled and AI-enabled builds each passed 125/125 headless tests (including 100 MiB) under LC_ALL=C; all four local AI fixtures against the installed libai #48 candidate passed. Tcl completeness and staged whitespace checks passed. Native graphical regressions await desktop CI (no DISPLAY locally); the prior qualified tree was tested in [Build #250](https://github.com/lukascernohorsky/IDE/actions/runs/51739829818), not this change.

## 2026-12-25 — sort selected logical lines, issue #4

On draft base tree `754168b09b1cbdab85413ea7909f583eb9c0f8e5` (PR #73), add Edit → Sort Selected Lines Ascending/Descending, restricted to a contiguous selection covering at least two logical lines. Tcl's case-sensitive, locale-independent string order preserves duplicates, numeric spelling, Unicode and exact original line contents. A selection ending at column zero excludes the following line; a real selected terminating newline is retained without selecting Tk's implicit newline. Unchanged sort, absent, single-line and disjoint selections are no-ops; each changed sort is independently undoable and never saves automatically. Added two Tcl regressions and three native Tk regressions for ascending/descending order, scope, cursor, original bytes and independent undo/redo. Strict Debian native C17 AI-disabled and AI-enabled builds each passed 127/127 headless tests (including 100 MiB) with LC_ALL=C; all four local AI fixtures against the installed libai #49 candidate passed. Tcl completeness and staged whitespace checks passed. Native graphical regressions await desktop CI (no DISPLAY locally).

## 2026-12-25 — remove duplicate selected logical lines, issue #4

On draft base tree `f1e6d9fcfb8c4616088568b7e643bc49de49f5b5` (PR #79), add Edit → Remove Duplicate Selected Lines. It retains the first occurrence of each exact logical line, including blank lines, without sorting, changing whitespace, case, Unicode or numeric spelling. Reuse the selected-line transform for both this operation and Sort Selected Lines; when duplicate removal shrinks the range, reselect the new logical endpoint and retain a real selected terminating newline, excluding Tk's implicit newline. No change or absent, single-line and disjoint selections are no-ops; each changed edit is grouped independently for undo and never saves automatically. Two new pure Tcl regressions and three native Tk regressions cover duplicate, blank and Unicode lines, exact spelling, shortened selection bounds, real/absent final newline and undo/redo. Strict Debian native C17 AI-disabled and AI-enabled builds each passed 129/129 headless tests (including 100 MiB) with LC_ALL=C; all four local AI fixtures against the installed libai #49 candidate passed. Tcl completeness and staged whitespace checks passed. Native graphical regressions await desktop CI (no DISPLAY locally).

## 2026-12-25 — optional editor column navigation, issue #4

On draft base tree `23a0a8b882d937d0f21052ef55e9c623f1a121c6` (PR #80), extend Navigate → Go to Line with an optional one-based logical column, retaining Ctrl+G/Command+G and the original line-start behavior if blank. Validate decimal input and the actual Tk line length before moving; leading zeroes remain decimal, and the position after the last character is allowed. Columns match the status bar's logical Tk index rather than visual cells (including tabs and wrapped text). Invalid input leaves the dialog and cursor unchanged; switching documents retains the existing guard. Navigation does not edit content, modify the saved state or create an undo record. Two Tcl tests and two native Tk regressions cover decimal bounds, omitted columns, Unicode, tabs, empty lines, cursor and unchanged document state. Strict Debian native C17 AI-disabled and AI-enabled builds each passed 131/131 headless tests (including 100 MiB) with LC_ALL=C; all four local AI fixtures against the installed libai #49 candidate passed. Tcl completeness and staged whitespace checks passed. Native graphical regressions await desktop CI (no DISPLAY locally).

## 2026-12-25 — expand leading indentation tabs, issue #4

On draft base tree `9a264f441ea3a24adff923493a52ccc0841dcf5c` (PR #81), add Edit → Expand Leading Tabs (4 Spaces), converting only leading ASCII tabs to the next four-column indentation stop. The explicit line-scoped action preserves existing spaces' indentation width, internal and trailing tabs, Unicode and line endings, uses selected logical lines or the cursor line, excludes a following column-zero line, and declines disjoint selections. An unselected cursor shifts only by added ASCII characters before it, while a selected range remains selected; no conversion when already converted, independent Undo, no automatic save. It is not language-aware (required Makefile recipe tabs should not be converted). Two new pure Tcl regressions and two native Tk regressions cover mixed indentation, exact preserved content, selected and unselected cursor, idempotence and undo/redo. Strict Debian native C17 AI-disabled and AI-enabled builds each passed 133/133 headless tests (including 100 MiB) with LC_ALL=C; all four local AI fixtures against the installed libai #49 candidate passed. Tcl completeness and staged whitespace checks passed. Native graphical regressions await desktop CI (no DISPLAY locally).

## 2026-12-25 — compress leading indentation, issue #4

On draft base tree `e1e73eb1415b3ec4cddd56a55aa21f31f7fb4ddd` (PR #82), add Edit → Compress Leading Indentation (4 Columns), canonicalizing leading ASCII spaces/tabs into complete four-column tabs and residual spaces. Share the indentation-width calculation with Expand Leading Tabs, preserving the four-column width, all nonindentation characters and line endings. Use selected logical lines or the cursor line, excluding a following column-zero line and declining disjoint selections. A cursor within a newly merged tab moves to the preceding representable boundary, while a content cursor retains its original content offset. Changed text is undoable as one edit; no conversion if already canonical, no automatic save, and no language-specific guarantees. Two pure Tcl and two native Tk regressions cover mixed indentation, exact content, round-trip expanded width, cursor mapping, selected scope, idempotence and undo/redo. Strict Debian native C17 AI-disabled and AI-enabled builds each passed 135/135 headless tests (including 100 MiB) with LC_ALL=C; all four local AI fixtures against the installed libai #49 candidate passed. Tcl completeness and staged whitespace checks passed. Native graphical regressions await desktop CI (no DISPLAY locally).

## 2026-12-25 — find in current editor, issue #4

On draft base tree `640fef1a2a6281982a254b115064de668436a458` (PR #83), add Edit → Find in Current Document (Ctrl+F/Command+F) for literal single-line terms up to 1024 characters. Search the live Tk text buffer, including unsaved edits, with Next/Previous, optional case matching, wrapping and selected results. Bind the modeless dialog to its original tab; tab changes, invalid input and missing matches leave the text and cursor unchanged. Searches do not alter content, modified state, or undo history. Use native Tk's literal search, without loading the complete document into another string or accessing project files. Preserve existing indexed Edit menu commands and override the platform text-widget Ctrl+F key binding. Two pure Tcl query regressions and two native Tk regressions cover literal punctuation, Unicode/case, both search directions and wrap, unsaved edits, failed searches, keyboard shortcut, tab guard and undo. Strict Debian native C17 AI-disabled and AI-enabled builds each passed 137/137 headless tests (including 100 MiB) with LC_ALL=C; all four local AI fixtures against the installed libai #49 candidate passed. Tcl completeness and staged whitespace checks passed. Native graphical regressions await desktop CI (no DISPLAY locally).

## 2026-12-25 — replace selected literal editor match, issue #4

On draft base tree `632c460548b8fb6acd452611081a352e571e43b7` (PR #84), add Replace selected match to the current-document Find dialog, with a literal single-line replacement entry (up to 1024 characters, empty means deletion). Revalidate the live contiguous selection against the query and case setting, reject stale/nonmatching selections, excessive or invalid input and tab changes, and leave identical output unchanged. An explicit successful replacement creates one grouped undo record, selects the inserted text and moves the cursor to its end, never saving files automatically. No replacement is implicit in Find and no project file access is added. Two pure Tcl and two native Tk regressions cover literal punctuation and Unicode, case-aware validation, no-op/guard paths, exact deletion and independent Undo/Redo. Strict Debian native C17 AI-disabled and AI-enabled builds each passed 139/139 headless tests (including 100 MiB) with LC_ALL=C; all four local AI fixtures against the installed libai #49 candidate passed. Tcl completeness and staged whitespace checks passed. Native graphical regressions await desktop CI (no DISPLAY locally).

## 2026-12-25 — FreeBSD 15.2-RELEASE minimum test qualification

On draft base tree `e12b7ed5145e170cba0562608db1a3f9fafcb8fe` (PR #85), audit all tracked CI/test scripts: the existing amd64 FreeBSD VM job in `.github/workflows/ci.yml` is the only hosted FreeBSD lane. Set its requested guest to 15.2 and gate before build/tests on the actual running kernel (`freebsd-version -r`) and installed userland (`freebsd-version -u`), requiring 15.2-RELEASE or newer RELEASE with an optional patch level. Do not accept older releases, STABLE/CURRENT, prereleases, malformed or missing versions; no fallback image. The same guard runs for FreeBSD via the portable Native Make CI entry point. Pin the VM action to [v1.6.1](https://github.com/vmactions/freebsd-vm/releases/tag/v1.6.1) (`ce0e1b31d546d0c27ad43c9ec18f10bca2487915`), whose release notes indicate 15.2 support; all existing build, CTest, graphical and installed runtime steps are otherwise unchanged, with no new job. On Debian, all 17 exact gate-command fixtures passed, both POSIX shell scripts passed syntax checks, Tcl CI source was complete and YAML comparison verified that four non-FreeBSD jobs and existing FreeBSD test steps are unchanged. The local Debian portable CI entry point also passed 139/139 headless tests and 46/46 installed-runtime core tests (GUI unavailable locally). These are local fixture/runtime checks, not a boot or actual FreeBSD 15.2 qualification. First hosted 15.2 VM run remains pending; historical 15.1 CI records stay intact.

## 2026-12-25 — coordinated libai #58 candidate qualification

On draft base tree `85c63e953aed87736cf17b052cb3333afd3da289` (PR #86), update only the existing Native Make AI-on dependency pin to standalone libai [PR #58](https://github.com/lukascernohorsky/libai/pull/58), exact commit `d86c1b259e36e31f98ed37272cd974bf68ba18122e021255225897abe29d135e`. No new runners or matrix jobs; the FreeBSD 15.2 minimum and existing desktop workflows are retained. On Debian 13, GCC 14.2 strict C17 builds (`-Wall -Wextra -Wpedantic -Werror`) with Tcl/Tk 8.6.16 compiled both native configurations using the actual installed libai #58 archive and headers for AI-on. Each passed 139/139 headless tests (including 100 MiB) and installation into a separate temporary DESTDIR, version check, and 46/46 installed-runtime core tests. All four AI config/context/bridge/async fixture scripts passed twice, once against the build-tree executable and once against the installed AI-enabled executable, using only deterministic local HTTP fixtures. All 17 FreeBSD release-gate fixtures passed; all 45 tracked Tcl scripts were complete; YAML comparison confirmed a pin-only workflow change. CMake, native GUI (new editor Tk events 76–91), non-Linux desktops, and the actual FreeBSD 15.2 guest are not locally qualified. Proceed with coordinated hosted validation only after the agreed dependency stage; this is not a main/stable or release claim.

### Test-result integrity and required UI coverage

The Tcltest GUI entry point preserves the failing-test count across
cleanup rather than allowing Tk cleanup to terminate successfully.
A modeled headless regression verifies both actual exit statuses.
Hosted Native Make requires a graphical runner; local headless runs
still skip GUI explicitly and do not qualify it. GUI smoke and AI
integration fail on background errors or timeout. AI-only GUI fixtures
now require AI support; former AI-off invocations are not counted as AI
tests. The existing GNU Linux AI-on/off Native Make lanes also enable
the 100 MiB document test. The GNU AI-on lane additionally builds CMake
with the same installed libai, runs CTest, and checks the AI GUI before
and after installation without adding a runner.

Local Debian 13 CMake AI-enabled configuration using the pinned
installed libai passed 27/27 CTest groups and 46/46 installed core
tests (large document explicitly enabled). Native Make AI-on headless
tests and installed AI fixtures passed; absence of a graphical runner
was rejected by the new mandatory setting. Native GUI and hosted
FreeBSD/macOS/Windows qualification remain pending.

The subsequent test-integrity candidate pins libai #59 (verified byte-identical
installed archive and public headers relative to #58). It checks that an intentionally
failing Tcltest process exits nonzero, requires a display for designated GUI lanes,
and runs the CMake AI-enabled configuration in the existing Linux AI lane. Local
CMake passed 27/27 and installed core checks passed 46/46; the native Tk desktop
and hosted runner checks still require CI.

## 2026-12-25 — downstream installed CMake package qualification

The optional CMake CONFIG mode requires an explicit libai prefix and the exact
0.1.0 package exported by libai #61. PREFIX remains the old explicit library
and header lookup; AI-off has no libai discovery. The existing GNU AI-on
workflow tests native PREFIX and a CMake-built physically relocated CONFIG
package sequentially on its existing runner, including an invalid-root
negative test and installed GUI fixture. Actual local CMake CONFIG/PREFIX
27/27 each, no-AI 9/9, and stale external libai_DIR rejected. GUI validation
remains pending hosted CI.

## Find Matches in Project dependency qualification (2026-12-26)

Native Make uses exact libai PR #74 test revision
`2d939956082c1f0141b3d8a3ebcec370861a8be3a5fe7200830fe36124c76baf`
and tree `a7deef873eb20fe07a93a472fd6371ea08c03bf747c832bbc9346253ba9a0e07`.
Libai Native Make #84 and C17 #190 completed all three jobs, including
the real library paths containing whitespace and the exact portable
pkg-config argument decoder. IDE was rebuilt against the same source
tree's fresh, physically relocated standard CMake package. GNU/BSD
AI-enabled headless suites each passed all 164 cases (including 34
search cases and the 100 MiB document). CMake CONFIG passed all 20
local non-network tests; seven hosted fixture tests and six new native
GUI cases remain pending. The GUI workflow is not started until Agent
qualification succeeds.

## Saved-snapshot comparison candidate (2026-12-26)

The parent candidate [PR #104](https://github.com/lukascernohorsky/IDE/pull/104)
(`c43ad11700f2caf577d0b1dc55a462470976b02f`, tree
`4bcb59266d1233d1c69f5a04ef1ca2dcefa7b72d`) completed
[Native Make #200](https://github.com/lukascernohorsky/IDE/actions/runs/51961118500)
5/5, including 138/138 GUI tests on each Linux lane and 137/138 on
Windows (one existing Unix-only exclusion), as well as both CMake
configuration routes (27/27). That is prior-tree evidence, not this change.

File → Compare with Saved Snapshot adds a bounded line-level comparison
of remembered original bytes and the live editor without any file reads
or writes. The model uses an exact LCS within a bounded matrix after
trimming equal ends, explicitly labels a coarse region at the budget
limit, and preserves numeric spelling, Unicode and final-newline presence.
The read-only native Tk panes display both snapshots; a navigation action
rechecks the exact original path/metadata and live buffer. Save, reload
and source close invalidate retained views. No VCS, AI, network, automatic
save, reload or undo operation has been introduced. This is a preparatory
editor comparison, not completion of VCS integration (#6).

Six new headless Tcl tests include an independent brute-force oracle for
961 small comparisons, exact reconstruction, decimal spelling, Unicode,
insert/delete/terminal newline, strict size limits and a nonexistent
baseline path. Seven new native Tk cases (139–145) exercise real menu
invocation, external rewrite of the fixture, exact jump, stale refresh,
save/reload/close invalidation, deleted EOF, oversized input and explicit
coarse fallback, and native keyboard/mouse navigation. Native graphical qualification awaits an actual display
runner; the local machine has no display.

Local Debian 13 / Tcl 8.6.16 builds using GCC strict C17
(`-Wall -Wextra -Wpedantic -Werror`) passed all 170/170 headless
tests in each of four GNU/BSD Make AI-off/on lanes (100 MiB document
regression enabled), plus 68/68 installed core tests in each lane.
The AI-enabled lanes used the prior candidate's exact qualified libai
#74 standard relocated package. AI configuration/context tests passed
locally and after installation, without provider requests. The fresh
CMake CONFIG build passed 20/20 non-network tests, and copied core and
UI comparison scripts match the source. GUI-exit result integrity passed
1/1; all new procedures compile and Tcl files are complete. No new hosted
run, real GUI, non-Linux platform, or seven existing network-fixture
results are claimed for this candidate.

### Saved-snapshot comparison dependency refresh

The candidate now pins libai PR #75 test checkout
`707581ba1664c870d140509592bc0c0f4fdd16e2753ddd9a7e7c5622d5a68a43`
and tree `0bc6aede458ca231191bf178686eb66fa5e21886b8650ac4b56606dd18465761`.
Libai Native Make #85 and C17 #191 completed all three jobs, including
the generated package output freshness checks. The fresh, relocated
standard package was used in GNU/BSD AI-on 170/170 and installed core
68/68 tests per lane, plus CMake CONFIG 20/20 non-network tests.
The seven native GUI cases remain pending hosted IDE qualification
after Agent succeeds.

## Workspace bookmark navigator (2026-12-26)

Native Make #201 qualified the preceding saved-snapshot candidate
(all five jobs pass; 145/145 native GUI cases on each Linux lane and
144/145 on Windows with one existing Unix-only skip).

The navigator lists actual open-editor Tk marks with literal filtering
over names, paths and bounded excerpts. It groups marks on the same logical
line and resolves the captured original mark identities again before
Jump or Remove. Closing/saving/reloading or explicitly modifying marks
invalidates affected captures; no file scan, VCS operation, AI action or
text/undo mutation. The first 64 tabs and at most 500 matching rows are
displayed. Four added core Tcl tests cover grouping, live identity,
Unicode/literal filtering and bounds; seven native Tk cases (146–152)
exercise real marks, dirty/unnamed editors, edit/undo, stale identity,
collapsed anchors, reload/close, limit and keyboard/mouse actions.

This candidate uses the exact libai PR #76 test checkout
`416950445ae71c7462913f4f0c5ace28709db0b2962f26b9f4d95e074a48e699`
and tree `618f9646046d3062ee129b4d8407db43d211792972f30f62463849385c0a30e4`.
Libai Native Make #86 and C17 #192 passed 3/3 including new custom
Make layout tests; Agent Native Make #118 and C17 #224 passed 3/3,
including 71/71 actual GUI tests in both Linux lanes.

Local strict C17 GNU/BSD Make AI-off/on each passed 174/174 headless
tests (100 MiB regression enabled) and 72/72 installed core tests.
The AI lanes used the freshly and physically relocated libai #76
standard CMake package. Local installed AI configuration/context
checks and the CMake CONFIG 20/20 non-network tests passed. The seven
new Tk cases still require native graphical qualification. Seven
existing network-fixture cases are deferred to the hosted suite.

### Live document statistics (candidate after PR #114)

The exact qualified outline candidate
`868f4b40054ff7685f9d62171f449adf4b9c12e6` passed Native Make #219
(5/5 jobs, 198/198 GUI cases per Linux lane and 197/198 on Windows
with one existing Unix-only skip). The new explicit View → Document
Statistics command provides bounded, read-only snapshot counts for
the live editor and exact selection. Empty/final logical rows,
space/tab handling, UTF-8 bytes and whitespace-separated tokens
are explicit; it does not read or write files or modify editor state.
Four pure Tcl tests and two native Tk event tests (199–200) cover the
new feature, including refresh after tab switch and oversized rejection.

GNU/BSD Make with AI-off and AI-on against the exact previously qualified
libai #85 relocated SDK each passed 242/243 local headless tests (one
existing opt-in 100 MiB test); native GUI qualification is pending because
the local Xvfb could not open a Unix socket. No provider traffic or new
runtime dependency. Candidate hosted status is pending.

The final AI-on candidate is pinned to libai #85 commit
`b815f032ff28758daa53e3eebba76dd38c918a4afe629198dbe327692edade7d`
and tree
`729f93a6055c64781d61553803d96827a495a60cb66682d8ba2b3eba50d02403`.
Fresh GNU/BSD AI-on runs passed 242/243 each (existing large opt-in skip);
the 100 MiB core run passed 129/129.

### Live whitespace review (candidate after PR #115)

The new View → Review Whitespace navigator follows the qualified
statistics candidate `3661508d099054b64dfa685400b946089ea77b6e`.
Actual lexical findings report exact one-based line and logical column
for trailing space/tab, mixed leading space/tab and lines beyond the
selected character limit; filters apply before the 500-row cap and
the true count is shown. Exact live-text and current-editor identity
checks precede navigation. The action never changes text, undo or
disk state. Four pure Tcl tests plus three native Tk event tests
(201–203) cover filter/limit changes, real Return, Back, stale
identity, bounds and snapshot release.

Local GNU/BSD Make AI-off and AI-on against the qualified libai #85
relocated SDK each passed 246/247 headless tests (one historical 100 MiB
opt-in skip); separately, the complete core and installed-runtime
core each passed 133/133 with the 100 MiB test enabled. Native Tk
execution remains pending hosted GUI qualification (the local Xvfb
cannot open a Unix socket). No provider calls, new runtime dependencies
or main-branch change.

The final AI-on candidate is pinned to libai #86 commit
`838c184b9a736936c246e39b6f694aa7b635650c7569300d3b2dead74bfe0e83`
and tree
`737e977151cfbfc96b7ab028654bc1c9e9d2f74cd5305aef4f6ce25a47a61740`.
Fresh GNU/BSD AI-on runs passed 246/247 each (existing large opt-in skip);
the 100 MiB core run passed 133/133.

### Direct saved-change navigation (candidate after PR #116)

The preceding exact candidate `bf301aedb6b0b46206f991b529236d2f2ec58c11`
passed [Native Make #226](https://github.com/lukascernohorsky/IDE/actions/runs/52050748850)
(5/5 jobs, Linux GUI203/203 and Windows GUI202/203 with the historical
Unix-only skip).

The new Navigate → Next/Previous Saved Change commands (editor
F4/Shift+F4) recompute the bounded remembered-snapshot diff for the
currently active named editor. Numerically ordered logical anchors
wrap once; deletions at EOF clamp to the real end and repeated anchors
do not cause false navigation. Current caret/no-op, coarse-region
label, oversized and unnamed rejection, history, and unchanged text,
selection, undo and remembered baseline are explicit. No disk read,
provider request or comparison window is involved.

Four pure Tcl tests plus four real Tk event tests (204–207) cover
these cases across menu and key entry points, including external disk
change, live recomputation and retained Undo. Local Linux Tcl 8.6.16
GNU/BSD Make with AI-off and AI-on against the exact qualified libai
#86 relocated SDK each passed 250/251 headless tests (one historical
opt-in 100 MiB skip); the full opt-in core and installed-runtime core
each passed 137/137. The original #116 executable failed the four new
pure tests and passed the earlier ones. Local Xvfb could not establish
a Unix listening socket; actual native Tk execution remains pending
hosted qualification. No new runtime dependency, platform claim or
main-branch promotion.

Final AI-on pin for this candidate: libai #87 commit
`70bae5312254e42657fa5f566d40da36810923be33dd0932db819bef0a0e23bf`,
tree `025ea69e5aef9266d924b6bcf2e73acedd4f6ec70435c7b451c2633645a12454`.
Fresh GNU/BSD AI-on runs passed 250/251 each (one historical opt-in);
the full installed and build-tree core passed 137/137.

### Restore one exact saved change (candidate after PR #117)

The preceding exact candidate `b07a678adc8025fa4b7ede0df966a486d2398b2b`
passed [Native Make #228](https://github.com/lukascernohorsky/IDE/actions/runs/52056446655)
(5/5 jobs).

The new **Revert Saved Change** button in the saved-snapshot comparison
restores only the explicitly selected exact logical-line region after
confirmation. A local range replacement keeps unrelated unsaved content
and anchors outside the range, handles an empty document, insertion,
deletion at EOF and real final newline, and forms one independently
undoable edit. Source editor identity, saved metadata, exact live text,
and selected change are rechecked before and after the modal. Stale and
switched sources, changed selections, cancelled confirmation, coarse
regions, disk comparisons and non-editable sources cannot cause edits.
The two comparison panes stay read-only; there is no disk I/O or save.

Four pure Tcl tests include 280 independently checked exact hunk splices
across 256 input pairs. Five real Tk tests (208–212) cover the button,
other dirty regions, live mark, Undo/Redo, external disk unchanged,
EOF/final newline, and confirmation guards. Linux Tcl 8.6.16 GNU/BSD Make
with `-Wall -Wextra -Wpedantic -Werror`, AI-off and AI-on against the
exact qualified libai #87 relocated SDK each passed 254/255 headless
tests (one historical 100 MiB opt-in skip). The opt-in core and installed
runtime each passed 141/141. Original #117 runtime fails exactly the four
new core tests, with the older tests passing. The local Xvfb could not
establish a Unix listener; native Tk tests await hosted qualification.
No new runtime dependencies, main promotion or platform claims.

### Project search file scope (candidate after PR #118)

The preceding exact candidate `8c9205f6d77df595d704c33788f2ab19ac58860b`
passed [Native Make #230](https://github.com/lukascernohorsky/IDE/actions/runs/52062789030).

Both the saved-file Project Search/Replace and the saved/live Find
Matches in Project dialogs now accept bounded optional include/exclude
file patterns. Shared pure Tcl matching uses only literal characters,
`*` and `?`, matches basenames or complete project-relative paths,
ignores path case and gives exclusions precedence. Nonmatching files
are filtered before content reads and the per-content search budgets;
the existing traversal, VCS and symlink guard remain. The status shows
filtered separately from skipped files. Scope edits clear old results;
the legacy replacement confirmation also rechecks the exact scope,
reviewed result and active editor before making an unsaved edit.
The legacy scanner preserves literal tilde-prefixed names and numeric
spellings and no patterns are interpreted as commands/filesystem paths.

Four pure Tcl tests cover wildcard semantics, literal metacharacters,
validation bounds and actual scanner read inventory. Three actual Tk
tests (213–215) cover filtering 206 files before the 200-content-file
budget, dirty editor overlay, stale scope/Return navigation and
replacement confirmation. Linux Tcl 8.6.16 GNU/BSD Make with strict
`-Wall -Wextra -Wpedantic -Werror`, AI-off and AI-on against the exact
qualified libai #88 relocated SDK each passed 258/259 headless tests
(one historical 100 MiB opt-in skip). Core opt-in and installed core
passed 141/141; search in the installed runtime passed 42/42.
The original #118 runtime failed exactly four new search tests and
passed older cases. The local Xvfb could not establish a Unix listener;
native GUI qualification remains pending. EN/CZ scope instructions
are updated; no new runtime dependency or main promotion.

### Filter and navigate listed project matches (candidate after PR #123)

The preceding exact candidate `7d344d59e9c9eb74cd43a68f08467c36947b38be`
passed all 12 hosted jobs: [Build and test (5/5)](https://github.com/lukascernohorsky/IDE/actions/runs/52099070038), [Native Make (5/5)](https://github.com/lukascernohorsky/IDE/actions/runs/52099070081), [macOS (1/1)](https://github.com/lukascernohorsky/IDE/actions/runs/52099069971) and [Smoke (1/1)](https://github.com/lukascernohorsky/IDE/actions/runs/52099070070). The hosted synthetic checkout `773ce4f610d7c68d89d85f8f739d4962f95bdaff` had identical tree `9b8b29f8e9a7d34cc9684e9684981db155e01c68`. Native FreeBSD 15.2 passed; on macOS Tcl 9.1 the project tests passed 13/13 and GUI 221/221, and Windows GUI passed 220/221 with one historical Unix-only skip.
The project match review now supports bounded literal post-search filtering
of displayed path, source, position and excerpt, without rereading files or
changing the reviewed search scope. Previous/Next wrap through visible
row identities and reuse the exact stale-source check; hidden rows cannot
jump and all hidden rows are released on invalidation. EN/CZ instructions
explain the distinction between scanning and filtering. Native GUI regressions
exercise dirty live navigation, wrap, no-read filtering, and stale saved
matches. Three pure Tcl regressions verified literal filtering, bounds and
navigation order; the original executable passes 45/48 (all three new tests
fail) while the new executable passes 48/48. Linux Tcl 8.6.16 strict GNU and
BSD Make AI-enabled/disabled against the exact libai #93 relocated SDK
passed 278/278 each (including opt-in large tests). All four installed
project search runs passed 48/48 under C locale. Both actual native
`ci/run.tcl` entrypoints passed 435/435 headless cases and local AI fixtures;
CMake PREFIX and relocated CONFIG passed 27/27 each, AI-off 9/9. The local Xvfb could not
establish a Unix listener, so new actual Tk test execution awaits hosted
qualification. This follow-up has not yet been qualified by hosted CI.

### Downstream typed non-content response metadata (PR #124 follow-up)

Candidate base `6bee10b6c740f4ec5cc5684db9957f1e7e2be246` retained all
ordinary editor changes. The native AI-on workflow now pins standalone
libai PR #94 commit `0d04782e1637b1712bca2c252ec96bfdfd1c8e77ba3e773753533e66546f43b0`
with exact tree `a1d4a3e5e86eb853914e8a6ce83baf2f57ac54aa876c847816a2a3b195f5288c`.
The optional app uses unchanged provider event interfaces: native
synchronous and asynchronous fixtures require visible-only content from
both Ollama and llama.cpp, reject metadata-only and wrongly typed frames,
and exercise ordinary chat follow-up history without replaying metadata.
No external provider access, production request or configuration change
was added. Real Tk controls and conversation-history assertions await
hosted GUI qualification; coordinated CI must qualify libai before IDE.
Local Linux Tcl 8.6.16 strict GNU/BSD AI-on/off each passed 278/278;
both actual native entrypoints with #94 relocated SDKs passed 435/435
headless tests plus the native synchronous/asynchronous loopback fixtures.
CMake PREFIX and physically relocated CONFIG each passed 27/27; AI-off
passed 9/9. Under C locale the new async metadata tests passed. The old
exact #93 executable reproduced protocol error 8 with empty visible
output for the valid metadata-leading response from each provider.
All six new async cases passed with #94 (both success replies yield only
`alphabeta`, both metadata-only and both bad-type replies are rejected).
The local Xvfb could not establish a Unix listener, so no local native
Tk runtime result is claimed.

### Project Symbols (candidate after PR #124)

Exact preceding candidate `17566a6fc28a8ff2d718179cb89d77bda8d5aa28`
passed all 12 hosted jobs: [Build and test 5/5](https://github.com/lukascernohorsky/IDE/actions/runs/52102170057), [Native Make 5/5](https://github.com/lukascernohorsky/IDE/actions/runs/52102170219), [macOS 1/1](https://github.com/lukascernohorsky/IDE/actions/runs/52102170048), [Smoke 1/1](https://github.com/lukascernohorsky/IDE/actions/runs/52102170135). The synthetic checkout `52dbf15d9aa74062628741332550fe8b822e5930` had identical tree `a371b9f943ed363baf1fd5fb3fc928a396c5ecbb`. GUI passed 223/223 on Linux, BSD and macOS, 222/223 on Windows (historical Unix-only skip); the preceding libai94/Agent105/IDE stack passed all 19 jobs. The new Navigate → Project Symbols
picker indexes bounded lexical declarations using the existing C/C++, Tcl
and Markdown outline scanner and Quick Open name resolver. It prefers
named open buffers over saved files, independently of modified state. It
filters the bounded index without I/O, refuses stale paths, changed saved
bytes, changed live content or identity, and opens an exact verified saved
snapshot only if a matching editor is not already open. No source code is
evaluated, edited or written. Limits are explicit, not semantic language
server indexing. EN/CZ instructions document restrictions and behavior.

Four new standard Tcl tests passed, including actual eligible file reads,
UTF-8 and dirty overlay, exact original-byte and live identity guards, and
file/row/combined-read boundaries. The previous exact binary passes
144/148 core tests; the four new regressions fail only there. Linux Tcl
8.6.16 strict GNU/BSD AI-on/off each passed 282/282 with opt-in large tests
and exact libai #94 SDKs. All four installed core runs under C locale
passed 148/148. Both actual native entrypoints passed 443/443 reported
headless cases and native AI fixtures. CMake PREFIX and physically
relocated CONFIG passed 27/27 each, AI-off 9/9. Local Xvfb could not
establish a listener, so real Tk GUI cases 224–225 await hosted runs.
This follow-up is not yet hosted-qualified.

### Compatibility with additive libai sampling interface

The Project Symbols implementation is unchanged. The native AI-on workflow
pins libai #95 commit `3f4244af030407a28aeaaeecf024483486de83424d1a54d34fe62a6f37fcb19d`,
tree `ac2cf2ec3d587ddc41926ca7def27d278587794e7720a64fdccaf656508ec618`.
The optional SDK introduces opt-in sampling fields; IDE does not expose or set them
in this candidate. Its existing context and reserve fields remain local
planning settings. No new runtime request, fallback or server-default
mutation is introduced. Existing synchronous and asynchronous HTTP
fixtures check exact default JSON request bodies (no sampling fields) for
both providers, including typed response metadata and model/runtime queries.
Against the exact #95 relocated SDKs, Linux Tcl 8.6.16 strict GNU/BSD
AI-on/off passed 282/282 each. C-locale async and synchronous fixtures
passed on both AI-on builds. The actual native entrypoints passed 443/443
reported headless cases plus loopback checks. CMake PREFIX and physically
relocated CONFIG passed 27/27 each, AI-off 9/9. Native GUI and hosted
qualification remain pending; no actual external provider was contacted.

### Explicit optional chat sampling preferences (candidate after PR #125)

The preceding exact candidate `bbcbe09a941a36207f79193e31595af38a4f548e`
passed all 12 hosted jobs: [Build and test 5/5](https://github.com/lukascernohorsky/IDE/actions/runs/52107423253), [Native Make 5/5](https://github.com/lukascernohorsky/IDE/actions/runs/52107423254), [macOS 1/1](https://github.com/lukascernohorsky/IDE/actions/runs/52107423408), [Smoke 1/1](https://github.com/lukascernohorsky/IDE/actions/runs/52107423269). The synthetic checkout `723b5661134213d0adaf9e7c8cb286326a061285` has identical tree `cc74e7cdf76a40806065ef676d7343aeb1013795`. GUI passed 225/225 on Linux/BSD/macOS and 224/225 on Windows (historical Unix-only skip); FreeBSD 15.2 kernel/userland and native CMake gates passed.

The new optional sampling settings use a version-4 data-only settings file,
with migration from versions 1–3 to unchanged server defaults. Native Tk
Apply/Cancel/Reset supports explicit portable temperature/top-p in integer
thousandths and integer top-k/seed. Stale or invalid drafts and active
requests cannot apply changes; Save settings remains explicit. The C worker
copies and validates settings again using libai #95's optional API; existing
plain paths are unchanged and unsupported older builds fail explicitly
before a worker starts if enabled fields are requested. No automatic request,
provider fallback or context/generation default mutation was added.

The sampling candidate uses the exact libai #96 dependency
commit `224717638c91c903a0eb6b85038e722139bb503510608d2d4331de6836224da7`,
tree `d4a2560646597bc24580d1124bc49a67f7999e63ae82a873beb37d8e1cc9746f`.
The optional structured-response API is not enabled by IDE; explicit sampling
and default plain-text chat behavior remain unchanged.


The following local candidate extends the same model-preferences dialog
with optional JSON-object response format via libai #96. Version 5 data
settings migrate versions 1–4 to plain text without modifying sampling.
Object requests are explicitly chosen and copied into the worker along
with sampling. Both providers retain default text requests unchanged;
validated object content is shown as literal transcript text, with no
schema inference, command execution or fallback. Hosted macOS qualification
of preceding #126 was cancelled before running; no replacement macOS job
is started here.

The next exact dependency pin is libai #97 commit
`160c35170d53ce02774f7e06c5313cd498741439c24eb9e91d635251a8088b24`,
tree `d23d7bd259c060d37551de365247be3ec1b6674205641939aa7241818f981365`.
The IDE does not enable its stop-list feature; existing sampling and
response-format requests retain the same explicit wire behavior.

The local stop-preferences candidate extends version 6 settings, retaining
sampling and response-format choices on migration from versions 1–5. Four
optional escaped UTF-8 fields preserve exact bytes including spaces, tab,
CR and LF. Both the Tcl configuration and native async bridge reject invalid
values, and the worker owns its copied stop bytes. The exact libai #97
stop constructors are used only for an explicitly nonempty list, alongside
sampling and optional JSON object mode. Returned text is not truncated
client-side. Older libai builds reject explicit stops before contact.

This candidate pins libai #98 commit
`ef92a23206902402c04edfbcee57bdcee0682d3831a5c7b7ac1ea1e890d44b55`,
tree `1a13cb4468694fd57541082214542b5ff508dade3e2032ba4567f90a68cb6571`.
The previous #127 coordinated stack completed all 19 hosted jobs,
including the final macOS result. The current stop-preferences candidate
does not enable additional libai features.

The downstream llama JSON regression now follows the #98 decoder contract:
an empty tool-call list is a no-op, not an actual call; nonempty calls and
tool-call completion reasons are still rejected. The older SDK rejection
case remains covered. No tool execution or new editor feature is enabled.

The next local project-tree milestone adds explicit, exclusive creation of
one empty file or folder in a captured project directory. Native root and
parent identities are rechecked and POSIX descendant traversal uses
directory-relative no-follow opens; Windows keeps checked non-reparse
directory handles without delete sharing through exclusive creation.
The modeless dialog never retargets on selection or root changes, refuses
open-document aliases, and preserves existing tabs. Newly created files
open as empty snapshots; tree reconciliation preserves expanded siblings.
The existing tree's direct glob-tail join mishandled a literal leading
tilde; use a literal join and label instead. No deletion, rename, recursive
creation or automatic project write is introduced.

Final local project-creation qualification against libai #99
`13c9603881bc8a38f4ff8dec6aec9caa6b44363acc05dc2d244f08b784eff4d3`
(tree `7796f4ec70cfcdc3a0c3bf42d41f0c6c23b4cde29f85b0897964ce19e1a42025`):
strict GNU/BSD Make AI-off and AI-on builds and installed project tests
passed (19/19 project tests per lane, including independent process
contention); both native headless entry points and relocated SDK checks
passed. CMake OFF/PREFIX/CONFIG passed 9/27/27 tests. Native GUI and
Windows filesystem paths require hosted platform qualification; the
local headless Linux environment did not run native Tk events.
The new libai cache-details interface is not consumed by IDE yet.

Hosted #129 exposed a shared Tk tree identity regression. Unconditional
./ protection in Tcl file join retained a literal dot component for ordinary
names (but not leading-tilde names), making tree lookup, reveal and captured
directory selection inconsistent. Use a single literal-child helper that
adds ./ only for a leading tilde. Existing GUI assertions remain unchanged;
project-create-7 additionally checks canonical ordinary and tilde paths
and actual exclusive creation. Native cross-platform requalification pending.

The actual macOS #129 runner also failed both CMake and native Make
because strict POSIX feature selection hides Darwin's O_NOFOLLOW
declaration. Enable _DARWIN_C_SOURCE locally in the native source before
headers, preserving every no-follow check. Apple header reference:
https://github.com/apple/darwin-xnu/blob/main/bsd/sys/fcntl.h .
Native macOS compilation must be verified by the next hosted run.

The next hosted exact build passed all five Build and five Native Make
jobs. macOS compiled, but Tcl 9.1 GUI alone found another literal-tilde
identity mismatch (227/228). TIP 602 removed tilde expansion in Tcl 9;
the ./ escape must therefore only be inserted for tilde paths classified
as non-relative by the runtime. Headless/GUI expected paths now use
independent canonical lexical names instead of assuming Tcl 8
normalization. Reference: https://core.tcl-lang.org/tips/doc/main/tip/602.md .
No GUI acceptance value was relaxed.

The next local AI chat candidate adds explicit session-only measured
completion details. Default requests and the native five-element poll
contract are preserved; a separate opt-in start and six-element poll
publish accepted terminal counts only. Invalid/cancelled/stale replies
expose no details. Actual isolated Ollama and llama-compatible async
fixtures cover known, zero, absent, cache-only, malformed, HTTP rejection,
cancel, and unchanged legacy wire. Older libai #98 compiles and rejects
the explicit new feature before contacting an endpoint.
Pinned dependency: libai #100 eb5f6d31c6bc32c7a03261f76a8c5b18a75080d510cfa5c1457e5761b20490f1
tree 9639952f4380ea2743c8ae8365a3bc35c1797d096b66852e2adcb8ed9f485152.
Hosted native GUI and platform qualification are pending.

### Hosted #130 qualification

The exact #130 candidate `8651bef954a5581aea5abaaf8536f664a81e41ad`
was checked out as synthetic merge `4793b15a76d5ce7d6c972e2c35a71a69a3b21fa1`
with identical tree `5687792405f556ed4a434e4cfa00bb8812f2bba7`.
[Native Make 5/5](https://github.com/lukascernohorsky/IDE/actions/runs/52136560806),
[Build and test 5/5](https://github.com/lukascernohorsky/IDE/actions/runs/52136560812),
[Smoke 1/1](https://github.com/lukascernohorsky/IDE/actions/runs/52136560742)
and [macOS 1/1](https://github.com/lukascernohorsky/IDE/actions/runs/52136560688)
passed. Actual native Tcl/Tk 9.1 on macOS, Linux and BSD GUI 228/228;
Windows GUI 227/228 (one planned Unix-only skip), project tests 20/20
except Windows 18/20 (two planned skips). FreeBSD kernel and userland
were both 15.2-RELEASE. Both AI-on lanes checked the exact libai #100
commit/tree and ran actual isolated async and AI GUI fixtures. CMake
PREFIX/CONFIG passed 27/27 each. The coordinated libai #100 (3/3),
Agent #111 (4/4) and IDE #130 (12/12) stack passed 19/19. No main
or stable promotion is implied.

### Project tree literal filename filter

The next candidate keeps a session-only explicit filter for file names,
with separate draft and applied terms, preserves visible directory identities
and never enumerates closed subtrees solely for filtering. Reopening an
already loaded directory reconciles its current visible children. Explicit
Reveal clears an incompatible filter; creation is refused while filtering,
including a previously captured dialog. The native workflow pins libai #101
`bbe65ecc5509514dd8f66634f580af190bccd1d6e0e806b4a199b5c317a9faf0`, tree `bb40a32b5603cc606136a6f53806159eaf8440e754d74da839c662e3c3397427`.
Local and hosted qualification of this new candidate are separate from #130.

Local project tests passed 22/22 in all four strict GNU/BSD Make
AI-on/off lanes. The existing native headless suites and explicit local AI
async and bridge fixtures passed. CMake OFF/PREFIX/CONFIG passed 9/27/27.
The installed SDK was physically relocated. Actual Tk GUI tests for the
filter (including reopening collapsed folders and creation refusal) remain
pending hosted qualification; the local graphical environment was unavailable.


### Hosted #131 qualification

The exact #131 candidate `c844e34aa02a3ed94d71e9ab9d72ff280f4a8503`
was checked out as synthetic merge `b843307801c9adcc3f1568593d9de9832ccb1d0f`
with identical tree `e532d37222b72481974c5b836de9697f04a7a490`.
[Native Make 5/5](https://github.com/lukascernohorsky/IDE/actions/runs/52146439083),
[Build and test 5/5](https://github.com/lukascernohorsky/IDE/actions/runs/52146439135),
[Smoke 1/1](https://github.com/lukascernohorsky/IDE/actions/runs/52146439042),
and [macOS 1/1](https://github.com/lukascernohorsky/IDE/actions/runs/52146439101)
passed. Actual native GUI 230/230 on Linux, BSD and macOS (Tcl/Tk 9.1);
Windows 229/230 with the prior Unix-only skip. Project tests passed
22/22 on Linux, BSD and macOS; Windows 20/22 with two planned skips.
FreeBSD kernel and userland were 15.2-RELEASE. Both AI-on lanes pinned
the exact libai #101 SHA/tree and ran actual cache-summary, cache-detail
and isolated AI GUI fixtures. CMake PREFIX/CONFIG each passed 27/27.
The coordinated libai #101 (3/3), Agent #112 (4/4) and IDE #131 (12/12)
stack passed 19/19. No main or stable promotion is implied.

### Close Saved Unpinned Tabs

The next local workspace candidate introduces explicit clean named-tab
cleanup through the File menu and tab context menu. Pinned, modified,
unnamed and inconsistent baseline tabs are excluded. It neither reads nor
writes files, prompts to discard or save, and checks exact remembered
buffer text again before removing tabs. Reuses ordinary close lifecycle.
Native GUI qualification remains pending.

Final local strict GNU and BSD Make AI-on/off native builds passed:
core 149/150 (one historical skip), project 22/22, syntax 25/25, search
48/48, recovery 15/15, process 11/11, tasks 10/10, terminal 10/10,
workspace 2/2 in all four lanes. The AI-enabled builds linked the exact
physically relocated libai #101 SDK. The local mocked Tk adapter tested
the production cleanup/close-batch entry points in six cases; the old
candidate lacked the command. Actual GUI coverage is pending hosted
qualification, not replaced by the mock. The new GUI scenario exercises
both menus, Unicode/BOM/CRLF, preserved dirty/pinned/unnamed/contradictory
tabs and the no-prompt recheck. No hosted CI or main promotion was done.

## 2026-12-27 — native #132 and initial visual model (#10)

The preceding saved-tab-cleanup candidate #132 (`30c116aa789919d4b097b5ec5b613ef1436ea5a2`, tree `f1a2d5d1db975ed8038a2479cf79ca6f8c051e25`) completed 11/12 hosted jobs: Build 52152720880 5/5, Native 52152720829 5/5 and smoke 52152720765 1/1. macOS run 52152720797 job 161267170348 was cancelled while queued (no logs), not a code failure or a qualified macOS build. Native Linux/BSD GUI 231/231, Windows 230/231 (existing planned skip); project 22/22 Linux/BSD, 20/22 Windows (planned skips). FreeBSD kernel/userland 15.2-RELEASE, exact libai #101 in the AI builds, GNU CMake PREFIX/CONFIG 27/27. No main promotion.

The new #10 first step is the data model only (`library/core/designer.tcl`). Its 17 headless cases pass on real IDE with strict GNU/BSD Make AI-on/off using the existing relocated exact libai #101, installed executable, and CMake AI-off (10/10) and AI-on PREFIX (28/28). Internal canonical Tcl lists remain data, never evaluated; the specified JSON `.ideui` persistence and GUI/adapter output remain unimplemented. See [visual designer](visual-designer.md) and [Czech documentation](cs/visual-designer.md). No native GUI changes or new runtime dependencies; hosted qualification pending.

### Designer hierarchy editor candidate (third #10 step)
The implementation adds the native File menu, shared hierarchy and
typed-property inspector, bounded undo/redo, and explicit file-save
workflow with saved-byte comparison and dirty-close handling. No target
preview or generated application has been qualified. Headless editor
tests extend the designer suite from 26 to 32; native Tk menu and control
tests are also included. Native graphical qualification requires CI.

## 2026-12-28 — native hierarchy and first Tk preview (#11)

Hierarchy candidate #135 (bd4721bb469ebe3ff87754260a2a25e66697246f,
tree 79f474688943403e6adc257cef40b05705cba140) passed Native Make
[run #261](https://github.com/lukascernohorsky/IDE/actions/runs/52188124669):
5/5 actual jobs (GNU/BSD AI on/off and Windows), designer 32/32 and
native Tk designer-ui 2/2 on all five. Both CMake external SDK
PREFIX and CONFIG 28/28 against exact libai #101. No macOS run or
main promotion for this candidate.

The next candidate adds a bounded, explicit native Tk snapshot
preview for GUI designs, with a pure adapter plan and separate
allowlisted rendering. It never evaluates model data or callbacks,
loads resources or changes the live model. It includes seven new
headless plan tests and two real native GUI cases; native GUI
qualification for this new candidate is pending.

## 2026-12-28 — standalone Tk source export

Preview candidate #136 (f9201c9a4711add3f4f2e88efa504fcdc42b21b0,
tree 4dee420b6895b65125622303e8b191822d878bc6) passed actual Native
[run #263](https://github.com/lukascernohorsky/IDE/actions/runs/52195023139)
5/5, designer 39/39 and native designer-ui 4/4 in every lane.
GNU-on CMake external SDK PREFIX and CONFIG each 28/28; both AI lanes
qualified exact libai #101. No macOS or main promotion.

The next #11 candidate adds explicit standalone Tcl/Tk output, reusing
the native renderer rather than creating a second incompatible layout
implementation. It supports portable literal Unicode data, stable
widget ID mapping and guarded regeneration of remembered exact
generated bytes, without touching handwritten behavior. Five new
headless tests cover the generated source and file contracts; a new
GUI test launches a generated inert form in a separate ordinary Tcl
interpreter, exercises actual native widgets and resize, and checks
that no model callbacks execute. Hosted qualification remains pending.

Native #265 initially passed all four Linux lanes, but Windows standalone
test reported a native form mismatch. The separate test runner was
written in UTF-8 and started through the operating system's default Tcl
script encoding. A plain Tcl interpreter using CP1252 reproduces the
wrong expected literal; specifying the same expected Unicode codepoints
as ASCII Tcl escapes decodes identically in both UTF-8 and CP1252.
The generated source was already ASCII. The corrected test keeps the
exact Unicode, layout, entry, callback and resize assertions, and
requires the independent test runner itself to be ASCII. A fresh native
CI run is required to verify this diagnosis on Windows.

The corrected #137 (0b53575637b4145f6ae194a52cb929ce76dfe459,
tree f09c8ae2fb038fdfdc3abec89c53bebf951f736c) passed actual Native
[run #267](https://github.com/lukascernohorsky/IDE/actions/runs/52202972025)
5/5, designer 44/44 and designer-ui 5/5 including independent Windows
and Linux Tcl/Tk applications. Both AI lanes used exact libai #101;
GNU-on CMake external PREFIX and CONFIG each 28/28.

## 2026-12-28 — initial terminal cell adapter

The #12 initial milestone adds the shared fixed-cell plan, explicit
read-only Tk preview, separate C17/ncursesw static output and exact-byte
regeneration guard. Bounds and overlap are checked, hidden subtrees
are suppressed, and clipping is reported/refused before export.
This first adapter explicitly rejects unsupported display-width input and
does not implement focus or interactive terminal controls. Five new
headless cases exercise the plan and source boundaries; a new native
GUI case checks the actual preview/export. One existing Linux Native
Make lane additionally compiles the generated fixture against real
ncursesw and verifies initial output, shrink/expand, clean exit and
termios restoration in a PTY. Actual hosted results remain pending.

Native #269 exposed a pre-existing Tk treeview API misuse in the
designer: the inspector expanded multiple item IDs into separate
arguments to `delete`, which expects one list. The earlier cases had
at most one field when clearing it. Both designer tree deletion sites
now pass a list; the TUI GUI case explicitly switches between a root
with two properties and its leaf and back before preview/export.
The headless suite passed 49/49; the corrected native run is required
for the real Tk and PTY qualification.

Native #271 passed 5/5 for exact #138 head
7746e619b943030d4718ee2f16b9c28778133aa2 and tree
5f59d4888640aca74daef9b56ad14797c8d1ada0. All five jobs passed
designer 49/49 and native designer-ui 6/6; GNU/off compiled actual
ncursesw output and verified the independent PTY resize and restoration
marker. [Native #271](https://github.com/lukascernohorsky/IDE/actions/runs/52209402634).
This is an initial static TUI qualification only.

## 2026-12-28 — initial semantic web source export

The next #13 candidate adds standalone responsive HTML/CSS and explicit
read-only source review, reusing the guarded exact-byte output path.
Seven new headless cases and one native designer UI case cover literal
data, labels, list/table structure, responsive container choices,
unsupported fields, hidden/disabled controls, external edits and
invalidation. An independent offline HTML parser checked an actual
generated fixture (16 checks); the local Chromium executable is
unavailable and browser rendering has not been qualified. There is no
JavaScript execution, browser launch or external asset loading. Hosted
qualification is pending; browser and full visual-editor acceptance
remain open.

Local strict GNU/BSD Make (AI off and on) and the actual installed
executable passed designer 56/56. Local CMake AI-off passed 10/10 and
AI-on external qualified libai #101 passed 28/28. Local graphical
qualification is not available; the native GUI case awaits CI.

Native #273 passed the actual new web tests (designer 56/56 and
designer-ui 7/7) in all five lanes, but GNU/off failed the existing
terminal fixture at the small-terminal redraw checkpoint. The web
adapter and its source review passed; the complete run did not.
The correction asks ncurses for a full refresh on KEY_RESIZE, rather
than depending on optimized writes from the previous screen. The
PTY test also removes inherited LINES/COLUMNS size overrides,
checks the actual kernel-reported dimensions after each resize,
and reports captured terminal bytes on timeout. No resize or restore
assertion is removed. Local headless and dump-only tests pass; the
native curses runtime requires a fresh actual CI run.

Native #274 again failed at the actual shrink checkpoint. The new
diagnostic observed exactly 23 trailing bytes of the *initial* frame
and no resize output, despite the PTY ioctl confirming 5 rows.
Thus a full redraw after KEY_RESIZE is not sufficient if that event
does not reach the application. On POSIX ncurses builds with
TIOCGWINSZ, the generated runtime now checks actual terminal
dimensions after bounded input waits, calls resizeterm only on a real
change, and redraws. The usual KEY_RESIZE path remains, and a
poll error or hangup stops the loop instead of treating it as a
timeout. Non-POSIX builds retain the original blocking event path.
The PTY test remains unchanged. Actual local headless and dump-only
checks pass; full native qualification is pending.

Native #276 passed 5/5 for #139 head
4c916e1fce115f2bab14e75172157c0643aaa5b7 and tree
9d574e37b4c7510d1012580ba299a2132f9cf23f; designer 56/56 and
designer-ui 7/7 in every lane, actual PTY resize and terminal
restoration in GNU/off, and both external libai CMake checks 28/28.
[Native #276](https://github.com/lukascernohorsky/IDE/actions/runs/52218015189).
Browser rendering remains unqualified.

## 2026-12-28 — terminal focus and local form state (#12)

The next export candidate adds keyboard traversal in design order,
disabled-parent inheritance, bounded ASCII entry append/backspace and
checkbox/radio selection with parent-local groups. All changes remain
process-local and resize retains state. Button callbacks, resources and
user code remain inert. The original source and design are unaffected;
`--dump` still reports the original snapshot. Two plan tests verify
metadata, disabled/hidden states and mutually exclusive radio defaults.
The C state test uses the actual generated state functions and the
native PTY test sends real keystrokes, checks resulting screen text,
shrinks and expands the terminal, and verifies restoration. Local
headless 58/58, GNU Make check (all ordinary suites), strict C17
state and dump checks passed, including empty and disabled-only
state fixtures and all three UBSan runs.
Native ncursesw headers are unavailable locally; the actual PTY
qualification is pending hosted Linux CI. Advanced terminal widgets,
Unicode display-width handling, other terminal backends and browser
preview remain unqualified.

Native #279 passed 5/5 for #140 head
2a60747f489b400b3ad093f38ca419b0b1c7e9eb and tree
df3df9c45e4de58bdbd02959a00073ca246d628e. Every lane passed designer
58/58 and designer-ui 7/7. GNU/off real generated state 3/3 and
terminal PTY key/resize/restore passed. Both AI-on used exact libai
#101; GNU/on external CMake PREFIX and CONFIG each 28/28.
[Native #279](https://github.com/lukascernohorsky/IDE/actions/runs/52223731630).

## 2026-12-28 — bounded Latin wide terminal cells (#12)

Printable ASCII and a deliberately restricted range of precomposed
Latin letters (including Czech) are represented by numeric code points
and actual wide ncursesw cells. The exported runtime validates the
locale's width before entering curses, and distinguishes printable
wide-character input from special key codes numerically overlapping
Unicode. Unsupported combining, control and wide characters are not
silently treated as one cell; model data remains unchanged. The plain
UTF-8 dump is locale-independent. Local headless 59/59, strict generated
state 3/3, and independently specified ASCII and Latin dumps passed.
The real Linux PTY tests now include a Czech label, literal U+0104
input, single-character backspace, resize state preservation and clean
restoration. A C locale must refuse a Latin form before terminal
takeover. Hosted native qualification is pending; general Unicode
width, other terminal backends and browser rendering remain open.

## 2026-12-28 — coordinated libai #105 and native scrollbar candidate

Libai #105 exact proof checkout
`3e75ef5b504db1c3ae2bdf722847e05bc4080414d702385e742690077054cbbf`
(tree `1a1efce954fddacd8cc17aa4d45a75b8bce002695f8c177c93cf689efdd151a9`)
passed Native Make #156 and C17 #262 (3/3).
The native AI-on workflow now pins that exact proof. Actual GNU/BSD
make passed designer 77/77 in all four local AI-on/off combinations;
CMake passed 10/10 off and 28/28 on with physically relocated libai #105.
No local graphical qualification is claimed; native Linux and Windows
scrollbar and standalone runtime tests still require coordinated CI.

## 2026-12-29 — optional native radio groups

Based on #151 (`1084cb939b67a8a8dbaf031d202d857062189151`). A
native radio may opt into a named sibling-local group using
`radiogroup`, unique nonempty literal `value`, and optional boolean
`selected`. The inert plan validates all members before creation and
assigns numeric leader slots. The shared renderer and standalone
export use one native Tk variable per group. Legacy independent radio
controls stay unchanged. No model callback or resource is run.

Strict local C17 GNU and BSD Make checks passed, including designer
86/86 in both AI-off and AI-on configurations with the exact libai
#105 SDK. CMake passed 10/10 off and 28/28 on. Native GUI and
independent Tcl/Tk export event tests are prepared; there was no local
GUI display, so hosted native qualification remains pending.
No additional runtime dependency or release readiness is claimed.

Native #303: model tests passed 86/86 and native radio test 17 passed,
but all five jobs failed standalone test 5 at the existing weighted-grid
resize check after the fixture's natural size grew with the added radios.
The original weighted-grid test is restored byte-for-byte; independent
standalone radio export test 18 verifies native exclusivity, disabled
controls, initial Unicode value, literal values and separate group.
The isolated model and ASCII export preflight passed. Native
requalification remains pending.

## 2026-12-29 — native spinbox and progress bar

The shared designer model and renderer now support bounded integer
spinboxes and determinate progress bars in native Tk preview and exported
forms. Validation checks range, increment, initial value, orientation,
length and the proper control-specific properties. Spinbox uses readonly
or disabled native state and no wrapping. Values reset on rebuild. No
model callback is executed and no new dependency is introduced.

Strict C17 GNU and BSD Make passed in both AI modes, each with designer
88/88. CMake passed 10/10 without AI and 28/28 against the qualified libai
#105 SDK. Separate real native preview/standalone tests 19 and 20 were
added without changing the existing weighted-grid fixture. Native
hosted GUI qualification remains pending; there was no local display.

## 2026-12-29 — typed semantic web form controls

The web designer now exports native allowlisted input types, required,
readonly and checked booleans, and single selects with bounded literal
choice lists. Existing text inputs retain their default. Stable sibling
label associations include selects; blank or hidden labels use the
existing accessible-name fallback. Disabled states propagate; values
remain escaped data. The restrictive CSP, non-submitting button behavior,
no external resources and no callbacks remain unchanged.

Strict C17 GNU and BSD Make passed in both AI modes, each with designer
91/91; CMake passed 10/10 without AI and 28/28 against the qualified
libai #105 SDK. The actual native headless fixture exported typed controls
and a local independent HTML parser verified types, booleans, associated
label, escaped options and CSP. This is not browser qualification.
Native Tk source-review and standalone export test 21 is a separate
fixture; local display unavailable, hosted qualification pending.

## 2026-12-29 — native web fieldsets and radio groups

Native fieldset with first direct text-only legend, accessible fallback
and inherited disabled state, native radio groups by literal name and
form owner (not visual parent), and optional bounded textarea rows and
cols are supported by the same data-only HTML exporter. Invalid group
metadata, duplicate selections/values, misplaced legends and out-of-range
dimensions are refused. Existing default form controls remain unchanged.
No external resources, form action, evaluated callback or script is added.

Strict C17 GNU and BSD Make passed in both AI modes, each designer 94/94;
CMake passed 10/10 without AI and 28/28 against the qualified libai #105
SDK. The actual native headless launcher exported the expanded web
fixture, and an independent local HTML parser verified first legend,
radio form ownership and checked states, textarea dimensions, escaped
values and CSP. Browser operation is not claimed. A separate native Tk
source-review/export test 22 is prepared; local display unavailable.

### Semantic web table and document outline stage

The web designer now exports literal table captions as direct table
children, scoped native header cells, and explicit heading levels 1–6.
Existing data cells and automatic heading levels retain their behavior.
Invalid parent/order, scope and level are rejected; the passive source
review and standalone export introduce no scripts or external requests.

Strict GNU and BSD Make passed in each AI mode (97/97 designer tests);
CMake/CTest passed 10/10 without AI and 28/28 against the qualified
libai #105 SDK. The actual native headless launcher exported a standalone
fixture, independently checked for valid table hierarchy, semantic
heading tags, caption escaping, legacy form semantics and restrictive
CSP using a local standard-library HTML parser. Native Tk review/export
test 23 is prepared for hosted GUI qualification; local display and an
actual browser were not used.

### Accessible web form help and text constraints

Controls can now refer to a literal nonblank sibling paragraph through
a stable aria-describedby association. Empty buttons receive an
accessible title/ID fallback. Native bounded text length attributes
preserve initial values and existing defaults, with strict applicability
and range checks. No external resources, scripts or form submission
were introduced.

Strict GNU and BSD Make passed with AI disabled and enabled against
libai #105 (100/100 designer tests in all four cases); CMake/CTest
passed 10/10 without AI and 28/28 with AI. The actual native headless
launcher exported the expanded web fixture. Independent standard-library
HTML parsing confirmed help associations, lengths, accessible button
fallback, native form/table structure and restrictive CSP. Native Tk
source-review/export test 24 is prepared for hosted GUI qualification;
an actual browser and local display were not available.

### Native bounded web numeric controls

The passive web designer now exports native number and range inputs,
using typed minimum, maximum and increment with a canonical unsigned
decimal initial value. Bounds and step alignment are validated; no
silent correction is made. Inapplicable properties are refused, existing
GUI numeric behavior and web text defaults remain unchanged, and no
active code or external form submission is added.

Strict GNU/BSD Make with AI disabled and enabled against libai #105
passed 103/103 designer tests in all four cases, including 1,120 small
domain comparisons against an independent allowed-value enumeration.
CMake/CTest passed 10/10 without AI and 28/28 with AI. The actual native
headless launcher exported the fixture; independent standard-library
HTML parsing confirmed numeric input types and native attributes,
associated labels and help, unchanged form/table semantics and CSP.
Native Tk source-review/export test 25 is prepared; local display and an
actual browser were not used.

### Responsive web designer container settings

Grid containers can now select 1–6 equal tracks or keep auto-fit.
Flex containers can select row/column direction and main-axis
distribution; both support bounded gaps and cross-axis alignment.
The original narrow-viewport single-column rule remains effective
and column flex no longer uses the mobile row-basis rule. Typed
layout fields reject incompatible managers and arbitrary CSS;
DOM order, accessible associations and passive export are unchanged.

Strict GNU/BSD Make with AI disabled and enabled against libai #105
passed 106/106 designer tests in all four cases; CMake/CTest passed
10/10 without AI and 28/28 with AI. The actual native headless launcher
exported the expanded fixture. Independent standard-library HTML
parsing confirmed the responsive classes, bounded style attributes,
legacy form/table semantics and restrictive CSP; browser layout itself
is not qualified. Native Tk inspector/apply/refusal/review/export test
26 is prepared; local display and an actual browser were not available.

### Native grouped and multiple-choice web selection

The web designer supports explicit native option and optgroup nodes,
literal unique values, bounded option inventories and optional
multi-selection/size. Initial selection and visibility are validated
on export; disabled options/groups use native attributes. Existing
items/value single-choice mode retains its prior defaults and format.
No external resources, scripts or form submission were introduced.

Strict GNU/BSD Make with AI disabled and enabled against libai #105
passed 110/110 designer tests in all four cases; CMake/CTest passed
10/10 without AI and 28/28 with AI. The actual native headless launcher
exported a grouped multiple-select fixture. Independent standard-library
HTML parsing confirmed option/optgroup parentage, selected/disabled
attributes, escaped values and labels, previous form/layout semantics,
and restrictive CSP. Native Tk builder/review/export test 27 is
prepared; local display and an actual browser were not available.

### Native web disclosure containers

The web designer supports native details/summary widgets for optional
form content, with a typed initial expansion value, mandatory visible
first summary, and nested ordinary content. Disabling the group disables
contained form controls without falsely disabling the local toggle.
The passive source review and standalone export introduce no scripts,
callbacks, external resources or submission.

Strict GNU/BSD Make with AI disabled and enabled against libai #105
passed 113/113 designer tests in all four cases; CMake/CTest passed
10/10 without AI and 28/28 with AI. The actual native headless launcher
exported an expanded/nested disclosure fixture. Independent
standard-library HTML parsing confirmed hierarchy, initial open state,
escaped summary and nested form labels, retained prior form semantics,
and restrictive CSP. Native Tk inspector/review/export test 28 is
prepared; local display and an actual browser were not available.

### Native web progress and meter elements

The web designer supports native passive progress and meter indicators,
including indeterminate progress, bounded decimal values, optional
meter thresholds, linked labels and descriptions. The model rejects
out-of-range values before export. Existing form semantics, literal
escaping and no-script/no-network export remain unchanged.

### Native local datalist suggestions

Textual web inputs can now refer to sibling datalist widgets with
explicit static option children, preserving their initial value and
ordinary editable behavior. References, bounded unique nonempty values,
visibility and native disabled options are validated. Datalists have no
initial selection and never perform a remote lookup. Existing select
widgets and all native GUI/TUI behavior remain unchanged.

Strict GNU/BSD Make with AI disabled and enabled against libai #105
passed 119/119 designer tests in all four cases, including 26 invalid
datalist structures/references and the 32-option boundary.
CMake/CTest passed 10/10 without AI and 28/28 with AI. The actual
native headless launcher exported a datalist fixture; an independent
standard-library HTML parser verified stable list associations, literal
values, disabled unselected options, unchanged initial values,
prior form/indicator semantics and restrictive CSP. Native Tk builder/
inspector/review/export test 30 is prepared; local display and an
actual browser were not available.

### Native canonical local date and time fields

The web designer supports native date and time inputs with canonical
Gregorian dates and minute-precision local times, optional inclusive
bounds, explicit unfilled initial state and existing accessible labels
and readonly/required semantics. Invalid dates, bounds, minute values
and inapplicable properties are refused; validation is independent of
the host clock, locale and timezone. The passive export introduces no
scripts, network requests or submission actions.

Strict GNU/BSD Make with AI disabled and enabled against libai #105
passed 122/122 designer tests in all four cases, including 48 invalid
cases and 1,933 Gregorian/month and minute-boundary comparisons.
CMake/CTest passed 10/10 without AI and 28/28 with AI. The actual
native headless launcher exported a date/time fixture; independent
standard-library HTML parsing and date/time checks verified canonical
values, inclusive bounds, stable labels/help, required/readonly,
prior controls and restrictive CSP. Native Tk inspector/invalid
edit/review/export test 31 is prepared; local display and an actual
browser were not available.

### Native month, ISO week and local date-time fields

The web designer supports canonical months, ISO week-year/month boundaries
and local date-time values to minute precision. Years remain bounded to
0001–9999, and week 53 is admitted only in a corresponding ISO week-year.
The prior temporal bounds and passive export semantics are unchanged.
All four strict GNU/BSD Make AI OFF/ON configurations passed 125/125
designer tests, including 37 rejected calendar/property combinations and
816 week-boundary comparisons. An independent standard-library check of
all 9,999 year results agreed exactly. CMake/CTest passed 10/10 without AI
and 28/28 against installed libai #106. Native launcher export was parsed
independently for all three new input types, bounds, and no script.
Native Tk inspector/review/export test 32 is prepared for hosted display;
the local tests did not execute a browser or GUI display.

### Native local color editing and static palettes

The web designer supports the native color input with canonical
opaque lowercase RGB values and optional sibling datalist palette.
All palette values are validated, initial values remain independent
of the palette, and unsupported properties are refused. Existing
labels/help, disabled state, textual datalist and other controls
remain unchanged. Source review/export introduce no scripts,
external resources, network requests or submission actions.

Strict GNU/BSD Make with AI disabled and enabled against libai #105
passed 128/128 designer tests in all four cases, including 28 rejected
color/palette cases and 768 representative byte-channel combinations.
CMake/CTest passed 10/10 without AI and 28/28 with AI. The actual
native headless launcher exported a color/palette fixture; independent
standard-library HTML parsing verified the canonical values, local
datalist association, label/help, previous controls and restrictive
CSP. Native Tk inspector/invalid edit/review/export test 33 is
prepared; local display and an actual browser were not available.

### Native local form reset and static result output

The web designer supports explicit local reset-only buttons in forms
and native static output widgets, including bounded stable input
associations within a form, accessible label/help and escaped literal
result values. Submit mode is refused and no calculation or event
handler is generated. Existing button semantics and other controls
remain unchanged; passive source review/export introduces no scripts,
external resources or network/submission actions.

Strict GNU/BSD Make with AI disabled and enabled against libai #105
passed 131/131 designer tests in all four cases, including 21 invalid
mode/reference cases. CMake/CTest passed 10/10 without AI and 28/28
with AI. The actual native headless launcher exported a form result
fixture; independent standard-library HTML parsing verified native
output association and literal value, local reset-only button, previous
controls and restrictive CSP. Native Tk inspector/invalid mode/review/
export test 34 is prepared; local display and an actual browser
were not available.

### Native ordered and descending web lists

The web designer exports native ordered lists with five numbering
styles, an optional explicit start, descending order and per-item
ordinal overrides. Model validation rejects incompatible properties
and moving an overridden item into an incompatible parent; nested and
legacy unordered lists retain their own semantics. Hidden items omit
their subtrees. Source review remains passive.

Strict GNU/BSD Make with AI OFF/ON against installed exact libai #108
passed 134/134 designer tests in all four cases, including 25 rejected
edits/property combinations and 40 numbering/start/direction fixtures.
The native Tk inspector/review/export test 35 is prepared; local
display/browser execution was not available. Hosted qualification is
pending and no release-platform claim is made.

### Native table cell spans

The native web adapter exports bounded colspan and rowspan for
ordinary and header cells. A visible-slot geometry check rejects
overlap and span overflow before export, leaves existing span-free
tables unchanged and validates nested tables separately. Typed
property validation and hidden-row/cell semantics are covered.

Strict GNU/BSD Make with AI OFF/ON against installed exact libai #109
passed 138/138 designer tests in all four cases, including 26 invalid
property/geometry cases, 128 two-row slot fixtures and a legacy
33-column control. The actual native launcher exported a merged-cell
fixture, independently parsed for native attributes, visible rows,
literal text and no scripts. Tk inspector/review/export test 36 is
prepared; local display/browser execution was unavailable. Hosted
qualification remains pending.

### Duplicate selected designer subtrees

The native hierarchy has a Duplicate selected button for all three
targets. It clones the entire selected non-root subtree as the next
sibling, uses deterministic collision-free bounded IDs, remaps only
known internal reference fields, preserves literal data, selects
the clone and records one undo/redo step. The old model and export
files are unchanged. Existing adapter layout/group validation still
applies.

Strict GNU/BSD Make with AI OFF/ON against installed exact libai #110
passed 143/143 designer tests in all four cases, including cross-
target reference/geometry/export cases, long/colliding IDs, full
model refusal and undo/redo. Actual native launcher exported a
duplicated web form; independent HTML parsing confirmed distinct
IDs, remapped labels, help, datalists and output associations,
literal field names/values, and no scripts or callbacks.
Native Tk hierarchy/preview/undo test 37 is prepared but not
executed locally (no display); hosted qualification remains pending.

### Rename selected widget IDs

The native hierarchy editor supports explicit ID renaming, including
the root, while preserving tree order, parent links and all known
incoming stable-ID references across GUI/TUI/web. Duplication and
rename share the reference mapping semantics. No-op, collision,
invalid ID and unknown widget failures are atomic; literals and
external files are unchanged.

Strict GNU/BSD Make with AI OFF/ON against installed exact libai #111
passed 147/147 designer tests in all four cases. Strict CMake/CTest
passed the 10/10 AI OFF and 21/21 executed offline AI ON checks
(seven socket-backed fixtures excluded locally). Native launcher
exported a renamed web form; independent HTML parsing confirmed
updated label/help/datalist/output references and preserved literal
field name/value. Native Tk hierarchy/preview/undo test 38 is
prepared; the actual local GUI suite was attempted but Xvfb could
not establish local display sockets. Hosted GUI/browser qualification
remains pending.

### Coordinated native CI dependency follow-up (libai #115)

The Native make AI-enabled checkout and its commit/tree verification
now pin qualified libai #115
`30ac97d8347cb30a6b5892f3b1802d2c3de23b3294f50019fff27bbc4228c296`,
tree `ffd19c36afc70dc75c7bf65819cbb79a951e151cc96fd77837fd31d072dc54a4`.
This updates only the CI dependency identity; the earlier #114
qualification evidence above refers to its original SDK and remains
unchanged. All three native/C17 libai jobs passed in runs
[52767582705](https://github.com/lukascernohorsky/libai/actions/runs/52767582705)
and [52767582724](https://github.com/lukascernohorsky/libai/actions/runs/52767582724).

The exact libai #115 revision built locally with strict C17 warnings,
installed its 29 public headers and static archive, and passed the
installed public API and text completion consumer tests. IDE based on
`35247eb45f25897268253ca565f1403815499de8` was then built AI-enabled
against that installed SDK on Debian 13, GNU make, Tcl 8.6.16.
The native argv/byte fixture passed; 474 of 480 headless Tcl cases
passed, with six BitKeeper-only cases skipped because its executable
was unavailable and zero failures (including the opt-in large-document
case). AI configuration passed 13/13 and context planning assertions
completed successfully, in both the build and installed IDE. Installed
core and designer checks passed 151/151 and 147/147 respectively.
GUI, BSD make and socket-backed AI/provider fixtures were not executed
locally for this dependency update. Hosted integrated qualification
with the new pin is still required; no release or promotion asserted.

### Targeted macOS qualification follow-up

After integration into main, all 17 non-macOS CI jobs passed. The native
macOS job timed out in the aggregate 180-second CTest VCS test; its
subsequent standalone suite ran the same 32 fixtures, with 26 passing
and six optional BitKeeper cases skipped. CTest now registers each
explicit VCS case separately on macOS, with the original 180-second
deadline per case, independent working directories and the shared
repository-test resource lock. The selector checks the complete fixture
inventory and exactly one matching case; a genuinely unmet constraint
returns CTest's explicit skip status, not a pass. Native Make still runs
the complete original suite. The standalone Tk resize test on Aqua now
uses bounded applied-geometry checks and the form's natural size before
requiring actual frame/listbox growth and the original row/column
weights. The other platforms retain the existing geometry test.
Actual Aqua requalification is still needed; no claim of a macOS pass.
Local GNU Make/Tcl 8.6 full VCS: 26 passed, six expected skips, zero
failures. A real separate CMake/CTest build with split mode enabled
registered exactly all 32 fixture names and ran 26 successfully, with
six explicit optional skips and no failures (81 seconds total).
The default non-macOS CMake configuration still registers one full VCS
test. Selected-case validation accepted ordinary real Git and pure
parser cases, rejected an unknown case and a mismatched inventory, and
returned 77 only for the missing optional BitKeeper constraint.
