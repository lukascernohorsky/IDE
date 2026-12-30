# Local version control (IDE-06)

[Česky](cs/vcs.md) · [Workspace](workspace.md)

This draft supplies a local Git and BitKeeper workflow independent of AI. It is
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
5. **BitKeeper:** for a tracked saved file use **BK edit** to acquire a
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
   retrying. No push, pull, merge, delete, reset, undo, checkout-switch or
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
  it cannot overwrite another commit's branch update. Merge/rebase/cherry-pick/
  revert/bisect states are explicitly refused for writes. Conflicting status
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
successes. See `progress.md` for exact current execution evidence. Windows,
FreeBSD and macOS support remains subject to their own hosted test results.
