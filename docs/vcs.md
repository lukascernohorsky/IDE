# Local version control (IDE-06)

[Česky](cs/vcs.md) · [Workspace](workspace.md)

The integrated stable development baseline supplies a local Git and BitKeeper workflow independent of AI. It is
not a remote repository client. Install a supported native `bk` or `git`
executable and put its installation directory on an absolute PATH entry outside
the project. IDE does not install VCS tools or run project-provided executables.

## User guide

1. Open a project folder. Use **Project → Version Control**. If the repository
   is above the selected folder, IDE asks before using that containing root.
   When both direct markers exist, `bk` is the first choice; use the selector
   to choose Git. The read-only **Repository Information** remains a separate
   marker/HEAD inspection that never launches a tool.
2. **Refresh** shows local changes, including ignored files, with literal
   filenames and backend-specific flags. **Repository / branches** reports
   tool version and local revision/branch information. Git lists local refs;
   BitKeeper uses changeset/file revisions and repository copies rather than
   Git branch/index semantics. **Repository history** lists recent changesets
   or commits. **File history** and **Diff** use one selected file, or the
   active named editor if no row is selected. Double-click a row to show diff.
   **Open editor** opens the selected saved file, reusing an existing tab;
   unsaved editor buffers are not written or changed by VCS operations.
3. For a revision comparison, copy full Git object IDs or numeric BitKeeper
   file revisions from history into From/To revision and choose **Compare**.
   Git can compare the whole repository when no file or active editor is
   selected. BitKeeper requires one file. Binary differences are indicated by
   the VCS's native diff; binary bytes are not rendered as editor text.
4. **Git:** select changed files and choose **Prepare / review commit**.
   Confirm explicitly to update the real local index using `git add -A --`
   only for the selected paths. Previously staged files remain staged and are
   included in the review. With no selection the existing index is reviewed.
   The dialog displays the complete staged set and its cached diff. A second
   explicit confirmation with a nonempty message is required to create a
   commit. On cancellation the index is unchanged by the commit step; the
   previously confirmed staging is retained. The commit records the exact
   reviewed tree and advances the reviewed branch from its reviewed parent
   with a compare-and-swap ref update. A changed index, HEAD or configuration
   before confirmation invalidates the review. A failed ref update does not
   advance the branch (an unreachable commit object may remain).
5. **BitKeeper (CLI fallback):** for a tracked saved file use **BK edit** to acquire a
   native checkout for editing when needed; this is separately confirmed and
   is refused when the IDE editor has unsaved changes. Select new, modified,
   or pending files and **Prepare / review commit**. Explicitly confirm
   creating pending deltas using `bk new` or `bk delta`, as applicable. This
   is not staging and can change checked-in file revisions/permissions. Each
   preparation uses the fixed delta comment `IDE-preparation`; the user edits
   the changeset comment in the review dialog. Previously pending deltas are
   not automatically included: the selected files' exact pending revisions
   and their diffs from the previous committed file revision are reviewed.
   A second explicit confirmation creates the changeset using the documented
   `sfile|rev` list on stdin. A cancelled review or partial error leaves the
   pending deltas in place, never deletes or undoes them. Renames/deletions
   performed outside IDE with `bk mv`/`bk rm` are represented by their pending
   metadata and can be reviewed and committed; IDE never performs the move or
   deletion itself. BitKeeper does not generate a line diff for a metadata-only
   rename/deletion; the dialog identifies both paths and revision.
6. Refresh to see the new status or select Repository history to verify the
   commit. Errors are shown in the detail pane. A failed/limited operation may
   have completed part of explicit preparation, so inspect the status before
   retrying. No automatic push, pull, merge, delete, reset, undo or
   history rewriting is performed by this UI.

## Architecture and security boundaries

- `library/core/vcs.tcl` owns discovery, relative-path validation, adapter
  dispatch, argv-only native asynchronous execution, UTF-8 output validation,
  time and output limits; `vcs-git.tcl` and `vcs-bk.tcl` implement separate
  capability semantics. `library/ui/vcs.tcl` owns the native Tk panel and
  explicit user approval dialogs. `process.tcl` adds opt-in byte output to
  the existing C17 native process bridge. Terminal and task text decoding are
  unchanged. There is no dependency on libai or Agent.
- Tool subprocesses do not receive inherited `GIT_*`, `BK_*` or `_BK_*`
  variables, and PATH is limited to absolute entries outside the selected
  repository. No shell is constructed from paths, arguments or commit text.
  The native process API collects byte output, checks lossless UTF-8 conversion
  and delivers status through Tcl callbacks. A command has a 30-second,
  512-KiB output limit. Selection is bounded to 48 files; Git history to 100
  commits and BitKeeper changeset history to 20 changesets. A BitKeeper status
  with more than 48 pending files or a file with over 64 deltas is refused
  rather than partially representing a pending graph. Limit failures are
  explicit. Editors remain usable while subprocesses execute.
- Git supports direct, conventional `.git` directories, SHA-1/SHA-256 object
  IDs, ASCII HEAD branch references and detached HEAD inspection. Writes
  require a branch. System/global config is excluded; a strict allowlist of
  local basic core options, object format, identity and inert remote/branch
  metadata is checked and the exact local config bytes rechecked before
  commands. Use local `user.name` and `user.email` if needed. Unknown settings,
  includes, external filters, filesystem monitor config, partial clones,
  gitdir/worktrees, alternate object stores and submodule commits are refused.
  Commands disable hooks (including reference-transaction), signing, external
  diff/textconv, lazy fetching, protocols, recursive submodule inspection and
  automatic maintenance. `commit-tree` writes the reviewed tree with its
  reviewed parent and `update-ref` advances only the captured branch via CAS;
  it cannot overwrite another commit's branch update. Except for the separate
  manual conflict-resolution and explicitly confirmed Finish merge tools for
  a supported already initiated conventional two-parent merge, merge/rebase/
  cherry-pick/revert/bisect states are refused for writes. IDE does not start
  a merge. Conflicting status
  entries remain visible. Global Git identity/preferences are not silently
  imported. Pre-existing staged content is explicitly presented in review.
- BitKeeper uses documented local `root -S`, `gfiles`, `sfiles`, `prs`,
  `changes -S`, `diff`, `edit`, `new`, `delta`, and `commit -S -Y file -`.
  Never use `bk status`, which can query parents. `BK_NO_TRIGGERS=1` and
  `BK_NO_FILE_GLOB=1` are applied to each invocation. Pending file identities
  and keys, revision chain, previous pathname and ChangeSet key are checked
  before committing; the selected `sfile|rev` records are cross-checked with
  `sfiles -pC`. Nested collections, BAM repositories, RESYNC/conflict areas,
  pending merge/nonlinear revision graphs, and misplaced files are refused.
  A missing gfile is not assumed to be a deletion (it can be not checked out).
  Pruned ignored directories cannot be enumerated by gfiles. BitKeeper's
  existing repo configuration and ordinary native checkout/locking behavior
  still apply. Status may update normal VCS caches, but no revision is created
  by a read operation.
- Only local user-selected repository roots are supported. Filenames with
  spaces, brackets and valid Unicode are data, not globs; NUL-framed status
  lists preserve names and rename direction. Invalid UTF-8, newline-containing
  names, administrative components and symlink paths are not used in write or
  editor operations. BitKeeper's line-list commit format additionally rejects
  pipe/tab delimiters. These checks and the native VCS locks are not an OS
  sandbox: do not use repositories actively modified by an untrusted process,
  a malicious filesystem or a simultaneously changing checkout. Metadata and
  config checks are optimistic; the Git ref CAS and exact tree reduce commit
  races but cannot make arbitrary filesystem/checkout changes atomic. Do not
  treat an untrusted VCS executable or repository as safe to open merely
  because IDE applies these restrictions.

## Tests and qualification

`make check`/`bmake check` run `tests/vcs_process.c` and `tests/vcs.test`;
CTest registers both. The latter uses actual temporary local Git and BitKeeper
repositories when the tools exist and explicitly reports missing-tool skips.
`ci/run.tcl` runs `tests/gui-vcs.test` under the same real Tk GUI gate as the
existing GUI suite. It exercises native menu/button/tree actions, confirmation
refusal and actual history in both systems. A native display and installed
VCS tools are required for full qualification; missing prerequisites are not
successes. The [stable development baseline](progress.md#coordinated-stable-development-baseline-2026-12-30) passed IDE 11/11 hosted jobs. The four Linux Native Make lanes and macOS ran VCS 26/32 and GUI VCS 6/12 (six optional BitKeeper-dependent skips in each suite). Windows and the FreeBSD, NetBSD and OpenBSD desktop lanes ran VCS 7/32 (25 skips); native Windows GUI VCS ran 0/12. Missing prerequisites are not successful tests. Full backend qualification on every platform remains outstanding. See the progress record for exact runs and platform prerequisites.

## BitKeeper's native Tcl/Tk tools (preferred)

A GUI-capable installation is discovered via the actual installed `bk bin`,
its package data layout (`.bk-data-path` where present), native tool scripts
and the bundled or system Wish interpreter. This is a conservative availability
probe; the installed BitKeeper launcher performs the final display/runtime
check. Missing tools or launch errors do not silently run a mutating fallback.

The repository panel, editor tab and text context menus, and the file tree
expose the same local actions:

| Tool | Invocation from repository root |
| --- | --- |
| Check-in / commit | `bk citool` or `bk citool ./selected-file …` |
| Diff / compare | `bk difftool ./file` or `bk difftool -r1.1 -r1.2 ./file` |
| History | `bk revtool` or `bk revtool ./file` |
| Changesets | `bk csettool` (browse within the tool) |
| Two-way merge | `bk fmtool ./left ./right ./new-output` |
| Three-way merge | `bk fm3tool -n -l1.1 -r1.2 ./file` (read-only), or `bk fm3tool -o ./new-output -l1.1 -r1.2 ./file` |
| Help | `bk helptool` |

For BitKeeper, the primary Prepare, Diff, Compare and History controls prefer
these native windows when available; the **BitKeeper tools** menu always retains
explicit CLI-backed choices. Select a saved file(s), enter numeric revisions in
From/To where requested and confirm opening the native tool. Citool provides
its own selection, comments, review and check-in/commit controls. IDE neither
sends keystrokes to it nor performs a commit on its behalf. For fmtool choose
two existing files and a new output file inside the selected repository.
For fm3tool use the selected tracked file and its two file revisions; choose a
new output file or read-only preview. Fm3tool computes automerged portions in
its own buffer; only a user-initiated save may write output. IDE never passes
the force-overwrite option, starts `bk resolve`, or applies a merged file.
The tools themselves are interactive applications, not sandboxed previews:
their own explicitly invoked actions (including possible writes) remain
under the user's control. Do not edit the same saved files concurrently.
IDE declines to start a native tool while a project editor is modified.

Without GUI, citool falls back to the existing pending-delta review, difftool
and revtool/csettool to native CLI status/diff/history, helptool to
`bk help -p citool`, fmtool to read-only `bk ndiff -u` of two selected files,
and fm3tool to read-only revision diff. No CLI fallback automatically merges
or overwrites files. Deleted/missing working files use the common CLI pane;
native tools requiring working files are refused for those paths.

The GUI process is started by the same C17 argv-only bridge from the captured
repository root, never by constructing shell text. `bk` waits for its Wish
child (see BitKeeper `src/bk.c:launch_wish`). The interactive command has no
30-second timeout; diagnostic output stays bounded. When the process exits
(successfully or not), the project tree and repository status refresh without
changing editor buffers. The IDE disables competing VCS operations until
the process exits, not normal editor work. Triggers and legacy upgrade nags
are disabled (`BK_NO_TRIGGERS=1`, `BK_NEVER_NAG=1`). This integration uses
the installed native tools, not copies of BitKeeper scripts. The CLI
conservative standalone-repository gate remains in effect; automatic
or direct in-place RESYNC conflict resolution, nested/BAM repositories and
renametool/fixtool/setuptool are not implemented.

Arguments and behavior were checked against the user's BitKeeper source
commit `31a94a6108ddc2aa95f56c71899ccbfd50a50d92`, including native manual
pages, Tcl GUI argument parsing, Wish resolution and save handlers.
`tests/vcs.test` uses real repositories for native adapter routing,
literal arguments, refusal, CLI fallback, cwd isolation and help.
`tests/gui-vcs.test` exercises actual Tk panel/context menus on a graphical
runner. The opt-in native BitKeeper GUI tests require an isolated authenticated X11
test display and GUI-capable BitKeeper; run on that display with
`IDE_TEST_BK_GUI=1` and the normal GUI test command. Use a fresh test HOME
and BK_DOTBK pointing to its .bk directory for isolated BitKeeper fixture
setup. The tests observe only newly opened Wish windows, verify native citool
file selection and explicit two-click changeset confirmation, and open
help, diff, revision history, changeset and both merge tools without saving
merge output. Each native process exit is followed by a repository refresh.

## IDE-native Git graphical tools

With Git selected, the Git toolbar in the common VCS panel provides the
following native Tcl/Tk views. The VCS menu and file/editor context menus
also enter the appropriate installed backend; BitKeeper continues to use its
native tools first.

| Tool | Operation |
| --- | --- |
| Commit | Select changed rows, **Stage** or **Unstage** (each confirmed). **Review index** opens the complete staged diff and explicit commit-message/confirmation dialog. |
| Diff | Choose **head** (saved files vs HEAD), **worktree** (saved files vs index) or **index** (index vs HEAD). Select one row or clear selection for repository scope. From/To compares full revision IDs. |
| Revisions | Structured author/date/message/ID list and actual Git topology graph, local branches and tags. Select a revision for a changeset or to fill From/To for comparison. File revisions are available in the context menu. |
| Changeset | Commit metadata, changed files including rename origins, whole or selected-file patch. Merge commits are compared to their first parent; root commits to the empty tree. |
| Branches | Local branch names, full IDs, current branch and dirty count; explicitly create at HEAD or switch to a selected existing local branch. |
| Blame | Committed HEAD line attribution with author and full revision ID; open the selected line's changeset. |
| Resolve conflict | Three read-only stage-1/base, stage-2/ours and stage-3/theirs views plus editable saved-file result. Choose an input or manually edit, preview changed lines, then explicitly save/stage the result. |

Unstage uses `git restore --staged --source=HEAD` for an existing HEAD; on
an unborn branch it removes selected index entries only with
`git update-index --force-remove`. Neither command discards saved file data.

After Git writes, status is refreshed and the project tree/status indicator
shows the most recently refreshed changes. The main editor buffers remain
untouched. Branch switching is deliberately conservative: close all open
repository editors first; the index and working tree must be clean (ignored
files are never overwritten), the target an existing local branch without
gitlinks or symlinks. No force-switch, reset, deletion, remote fetch or
automatic merging. Branch creation is at the current HEAD; no tracking
branch is configured.

### BitKeeper-style workflow

Git Difftool opens a separate native Tk window with two aligned, colored
panes, original line numbers, synchronized vertical scrolling, a file selector,
Previous/Next file and difference controls, and a raw Git patch tab.
Choose **compact** (three lines of context) or **full**, and **exact**,
**eol** (ignore trailing whitespace), **amount** (ignore changes in
whitespace amount), or **all** (ignore all whitespace), then select
**Compare**. The previously captured scope is used: live HEAD/index/saved
working-tree mode reads the current saved state, while From/To and
Changeset comparisons retain their full revision IDs and selected paths.
Changing selection in the VCS panel does not retarget an opened Difftool.
Full context is supplied by Git itself; if the output limit is exceeded,
the previous patch is kept and an error is shown. Binary, combined and
metadata-only changes are not reconstructed as ordinary text. The aligned
view is additionally limited to 16,000 patch lines; the raw patch remains
available. Difference navigation visits actual changed runs, even inside
a single full-context hunk. The line-number prefixes and missing-side
placeholders are excluded from literal **Find** (left/right/both, optional
case matching, wraps within the selected file; first 2,000 matches shown).
Use Ctrl+F and F3/Shift+F3 for search, Alt+Up/Down for differences, and
Alt+Left/Right for files. All operations are read-only and asynchronous.
Git Citool places the complete staged-file tree and editable commit comment
above the resizable patch pane, with the Commit/Difftool/Cancel actions on
the right, following the native BitKeeper check-in layout. Selecting a file
locates its unique literal patch header; unusually quoted or ambiguous names
remain selectable in Difftool. Review never changes which entries are staged.
The commit review offers the same Difftool without bypassing confirmation;
context/whitespace recomparison is disabled there so the exact reviewed
index patch remains immutable. Search and navigation remain available.
Revision tool provides a clickable parent DAG with dashed edges to omitted
history, the revision list and selected metadata/refs. The graph and list
share a vertical viewport, including mouse wheel over the graph; Enter on
the selected revision opens its changeset. Changeset places files
beside the patch and can open Difftool. The merge view offers synchronized
input scrolling, conflict-marker navigation and result preview. The layout
and interaction follow BitKeeper's workflow, not a pixel-identical copy.
Blame presents CRLF attribution as line text without changing committed or
working-file bytes. Repository-local `core.autocrlf` is honored; global and
system Git configuration remain deliberately isolated, so configure required
line-ending policies in the selected repository itself.

### Completing an existing merge

IDE never starts a merge. The conflict tool accepts simple regular-file text,
add/add and modify/delete conflicts in an existing conventional two-parent
merge. Text is editable only with compatible modes, UTF-8 and two present
sides; unresolved markers are refused. Binary or mode conflicts can choose
an exact ours/theirs stage; an absent side means explicit deletion of that
one conflicted path, with separate confirmation. Large blobs show metadata,
small binary previews show up to 64 bytes; no text reconstruction occurs.
The original file bytes, mode, merge metadata and index identities are
rechecked; close the affected editor first. The shared writer preserves text
encoding, line endings and permissions. If a separate staging step fails,
the saved result is reported rather than silently rolled back.

When all conflicts are resolved, **Finish merge** reviews the complete index,
exact tree, two ordered parent IDs, first-parent diff and commit message.
Even an unchanged tree may record a meaningful merge parent. A second
explicit confirmation revalidates the preview, takes the conventional index
lock, records the exact tree and parents, and advances the branch by ref CAS.
Git's metadata-only `merge --quit` clears the in-progress merge without
starting a merge, aborting, resetting, or checking out files. Autostash,
octopus, squash, rebase/cherry-pick/revert, detached HEAD and unsupported
conflict shapes remain refused. If the branch advances but metadata cleanup
fails, the error includes the recorded commit ID; inspect the state using Git
outside IDE, do not retry as a new commit. No automatic history rewriting,
hooks, signing or remote operations.

All new Git operations use `library/core/vcs-git-tools.tcl` and
`library/core/vcs-git-merge.tcl`, dispatched
through the same checked coroutine/argv-only process bridge. The views in
`library/ui/vcs-git.tcl` reuse the common VCS status, confirmation, commit
review and native Tk event loop. History is capped at 100 commits, output
at 512 KiB per command, conflict text at 512 KiB and saved conflict snapshots
at 8 MiB; the shared line comparison
can show a coarse changed region for large text. Repository changes during
an asynchronous operation remain subject to the existing optimistic checks
and Git locks; not a sandbox against concurrent hostile processes.

### Design provenance and license

The original IDE implementation is Apache-2.0. The functional arrangement
of separate check-in, diff, revision, changeset and merge views was informed
by the user's BitKeeper source at
`31a94a6108ddc2aa95f56c71899ccbfd50a50d92`. The specific files reviewed,
each with an Apache-2.0 header, are under `src/gui/`:

| File | Copyright in source header (BitMover, Inc) |
| --- | --- |
| citool.tcl | 2009–2016 |
| difftool.tcl | 1999–2006, 2008–2016 |
| revtool.tcl | 1998–2006, 2008–2016 |
| csettool.tcl | 1999–2006, 2008–2011, 2013–2016 |
| fmtool.tcl | 1998–2006, 2011–2012, 2014–2016 |
| fm3tool.tcl | 2001–2006, 2008–2014 |

The BitKeeper root LICENSE and NOTICE were reviewed; fm3tool also contains
additional Larry McVoy copyright notices. No source, assets or third-party
components from any of these scripts were copied or adapted verbatim,
and no Gitk or git-gui code is incorporated. The IDE copyright/license
remains unchanged; the upstream BitKeeper installation retains its own
LICENSE and NOTICE. Future direct reuse must preserve the applicable
copyright, LICENSE, NOTICE and modified-file notices.
