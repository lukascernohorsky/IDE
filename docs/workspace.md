# Workspace (C03–C10)

On Unix, the portable C/POSIX locale (or no selected locale) uses UTF-8
filesystem paths in the IDE. This prevents a Unicode filename from being
converted into a different literal filename such as one containing `?`.
Startup tries installed UTF-8 locale aliases using the native CTYPE
locale API before Tcl initializes. If none is installed it retains Tcl's
native encoding, accepting it only if already UTF-8. The inherited locale
environment is restored before the interpreter or child tasks start;
explicitly selected other locales and Windows retain Tcl's platform encoding. Use a UTF-8 locale for Unicode filenames; arbitrary
non-UTF-8 filesystem bytes are not guaranteed to be representable. If the
portable locale cannot initialize UTF-8 path encoding, startup fails
explicitly instead of risking a lossy filename conversion.

The project format is a versioned Tcl list, never a script: `version 1 name {Example}`. Project root is the directory containing the chosen project file; switching and closing projects do not discard open editors. The folder tree browses existing files and supports explicit exclusive creation of new files and folders. Project files and task data are created exclusively, not silently overwritten.

## Filter the project tree

Enter a literal file-name fragment above the tree and select **Filter**
(or press Enter). Matching ignores case, not spaces or punctuation.
Directories remain visible; only immediate files within open directories
are filtered. Opening a directory applies the current filter, and existing
open-folder identities are retained. The filter is session-local and resets
when the shown project folder changes. Clear (or Escape in the filter
entry) restores all file names. Reveal in Project Tree clears a filter
that would hide the requested file. Clear the filter before New File or
New Folder, including before applying an already open creation dialog.
The filter never changes files or reads their contents.

## Create files and folders from the project tree

Use **New File** or **New Folder** above the project tree (also under
Project). Select a directory or a file whose parent should receive the new
entry; without a selection the shown folder is used. The dialog displays
the captured destination and accepts a single filename component. Cancel
does nothing. Create makes one empty regular file or directory; it never
overwrites an entry, creates intermediate directories, moves or deletes
anything. The new file opens as an empty editor and the new entry is
revealed in the existing tree without rebuilding other expanded paths.
Other tabs, including dirty buffers, are untouched.

Names preserve initial spaces, Unicode and literal brackets, and a leading
tilde is literal. For portability, reject separators, control characters,
Windows device names and ADS syntax, trailing dot/space, VCS administrative
names/directories and names exceeding 255 UTF-8 bytes. Actual filesystem
restrictions may be stricter. An open editor whose path matches the proposed
name even under case-folding also blocks creation, including an editor
whose saved file was externally removed.

Changing the shown folder, even away and back, invalidates the dialog.
Native parent/root identities are captured and rechecked immediately before
creation. On POSIX, the native operation opens every selected descendant
relative to a directory descriptor with no symlink following and uses
exclusive file creation or mkdirat. On Windows, checked non-reparse-point
directory handles are kept open without delete sharing through exclusive
CreateFile/CreateDirectory. An entry created by another process after the
dialog opened cannot be overwritten. These are local filesystem operations,
not a system-wide security sandbox; the original approved directory identity
is guarded, but another privileged process can still mutate the namespace
after creation. If the destination subsequently changes, IDE does not open
the changed file as a new editor. Filesystem failures are reported in the
dialog and never treated as successful creation.

[Český návod](cs/project-create.md).

## Workspace layout (metadata only)

**Project → Save Workspace Layout** creates a new, explicit `.idesession`
file. It records the current project's named regular files in tab order,
logical cursor positions, pin flags and active selection. It never writes
editor text, unsaved edits, clipboard, history or absolute project paths.
Unnamed, outside-project, unavailable or nonregular tabs are skipped. The
status reports the saved count and skipped count. An existing layout or
source file is never overwritten; choose a fresh filename. Use explicit
Recovery, not a layout, to retain unsaved document contents.

**Project → Open Workspace Layout** reads and validates the data-only
manifest, then asks before opening its files in the *currently selected
project folder*. Relative components allow a project to be relocated.
Traversal, VCS administrative folders and symlink components are rejected.
Choose the intended project before opening a layout. Changed layout bytes
or a changed workspace during confirmation invalidate approval. Existing
open editors, including dirty buffers, retain their content, cursor and
pin state. New tabs use current saved bytes, clamp stored positions to the
current text, and restore their pin flags; the active saved entry is selected
if available, otherwise the previous active editor is retained. No tabs
are closed or source files written. The status reports opened, reused and
skipped counts.

The manifest is versioned Tcl list *data*, never evaluated. It supports
64 named files, up to 25 path components and 4096 UTF-8 bytes per path,
64 KiB total metadata and bounded decimal cursor indices. Restore permits
at most 1 MiB per file and 8 MiB total actual reads including excess-byte
checks. Missing, invalid, oversized or inaccessible files are skipped.
Filesystem rechecks are optimistic, not an atomic sandbox; concurrent
external filesystem changes are not locked. The operation is synchronous
and explicit; no automatic restore or filesystem polling is added.


Navigate → Go to Line (Ctrl+G, or Command+G on macOS) moves the cursor to a specified logical line and optional column in the current editor. A blank column moves to the start of the line, as before. Both values are one-based decimal; leading zeroes are harmless. The column uses Tk's logical text position (matching the status bar), not wrapped display rows, tab expansion or visual cells. The position immediately after the final character is valid. Invalid or out-of-range values are reported in the dialog without changing the document, and switching tabs prevents pending navigation from acting on a different document.

Edit → Find in Current Document (Ctrl+F, or Command+F on macOS) searches the active editor's current text, including unsaved edits, rather than files on disk. Enter a literal single-line term (up to 1024 characters), optionally turn off Match case, then use Next/Previous or Return/Shift+Return. The search starts from the insertion cursor or the appropriate edge of the current selection and wraps once at the document boundary. It selects a match, moves the cursor, and reports when it wrapped; an empty/invalid term or no match does not change the editor. The dialog is bound to the document it was opened for: reopen it after switching tabs. Searching does not edit content, alter save state or create undo entries. This is separate from project search, which scans saved files.

In the same Find dialog, type literal replacement text (up to 1024 characters, single line; empty deletes the match) and select Replace selected match or press Return in the replacement field. The IDE rechecks that the current contiguous selection still equals the search term under the Match case setting. A missing, changed or disjoint selection, invalid replacement, tab switch or identical output leaves the document unchanged. A successful replacement selects the inserted text, moves the cursor to its end, creates one independent Undo record and remains unsaved. Next continues from that result; no replacement occurs during Find itself and no file is written.

Navigate → Reveal in Project Tree (Ctrl+Shift+E, or Command+Shift+E on macOS) expands the ancestor folders of the active saved file in the open project folder, selects it and focuses the tree. Other collapsed folders remain collapsed. A new file in an already-expanded folder is reconciled when necessary. Untitled files or files outside the current folder leave the tree selection unchanged.

File → Reload from Disk refreshes a saved editor from the current file, including its line endings and UTF-8 BOM. Unsaved documents cannot be reloaded; modified editors require explicit discard confirmation. A missing or unreadable file leaves the editor unchanged. Reload resets the undo history and establishes the new disk snapshot for later saves.

## Indentation settings

Edit → Indent Lines (Ctrl+], or Command+] on macOS) adds the selected
indentation width (2, 4 or 8 spaces, default 4) to every selected line;
Outdent Lines (Ctrl+[, or Command+[) removes one leading tab or up to
that many leading spaces. Without a selection the current line is
edited. A selection ending at the start of the next line does not
include that next line. Undo restores the whole operation at once.

Edit → Indentation Settings applies to the current live editor tab.
**Copy Indentation on Enter** optionally copies the exact leading ASCII
spaces and tabs before insertion or selected replacement; no syntax
heuristics are used. **Spaces on Tab** optionally moves to the next
logical indentation stop in leading whitespace, or indents/outdents
selected logical lines with Tab/Shift-Tab as one undoable edit.
An interior Tab retains native behavior. Makefile names and .mk files
disable automatic spaces and preserve literal recipe tabs; Save As
reevaluates the filename, while the stored per-tab preference remains.
The opt-in visual tab width follows font zoom. Defaults leave native
Return and Tab behavior unchanged. Settings apply to live tabs only,
not files, a global default or automatic saves.

Edit → Expand Leading Tabs (4 Spaces) converts tabs only in leading ASCII indentation to spaces up to the next four-column indentation stop, including mixed spaces and tabs. It acts on the selected logical lines (or the current line if unselected); the next line is excluded when the selection ends at its start. The original line breaks, internal/trailing whitespace and content are preserved. An unselected cursor follows only the converted indentation before it; a selected range remains selected. No conversion is automatic on save, and Undo restores the whole operation. This is a fixed indentation convention, not a change to Tk's rendered tab width or a language-aware transformation: do not expand required recipe tabs in Makefiles.

Edit → Compress Leading Indentation (4 Columns) is the complementary conversion: canonicalize the leading ASCII space/tab prefix to complete four-column tabs plus remaining spaces. It preserves the same four-column indentation width, internal/trailing whitespace and content, working on selected logical lines or the current line. If a cursor is inside a newly merged tab, it moves to the preceding representable indentation boundary; a cursor within the content retains its offset. One Undo restores the original text; no automatic save or syntax-aware conversion is performed.

The editor status bar reports cursor position, UTF-8/BOM and the line-ending format. File → Save with Line Endings explicitly writes the current document using LF, CRLF or CR while preserving its existing UTF-8 BOM preference; plain Save retains the last successfully saved format. The editor text remains normalized and external disk-change checks still apply.

Edit → Select All selects the complete active document, including a real final newline but excluding the implicit Tk newline. An empty document has no selection. Content, cursor, save state and undo history stay unchanged.

Edit → Select Current Word replaces the old selection with the word at the insertion cursor, using Tk Unicode word boundaries (letters, digits and underscore). Punctuation, whitespace or the document end clears the selection. Content, cursor, save state and undo history are unchanged.

Edit → Select Current Line replaces the selection with the cursor’s logical line, including its terminating newline if present. It excludes the implicit editor-only final newline; a final empty line leaves no selection. Content, cursor position, modified status and undo history stay unchanged.

Edit → Select Current Paragraph selects the consecutive nonblank logical lines surrounding the insertion cursor, irrespective of display wrapping. Empty lines or lines containing only ASCII spaces and tabs separate paragraphs; on such a line the selection is cleared. A real ending newline is included, but the implicit Tk newline is excluded. Content, cursor, save state and undo history stay unchanged.

Edit → Duplicate Current Line inserts a copy immediately below the cursor's logical line (not the wrapped display row), including an empty line or a final line without a newline. Selection is cleared and the cursor keeps its column on the copy. The operation changes only the active editor and is undoable as one edit.

Edit → Duplicate Selection copies the selected characters exactly after the original, without inserting a separator or the editor's implicit final newline. The new copy stays selected, including multiline text, and Undo restores the original. No selection leaves the editor unchanged; there is no automatic save.

Edit → Join Lines joins selected logical lines or the current line and its next neighbor. It replaces whitespace at join boundaries with one ASCII space between nonblank parts, preserving other whitespace and Unicode. A selection ending at column zero excludes the next line; if only one line is selected, it joins with its next neighbor. A selection retains the joined text, otherwise the cursor moves to the join point. No following line or disjoint selection is unchanged. Undo restores the original content.

Edit → Sort Selected Lines Ascending / Descending sorts two or more contiguous selected logical lines using Tcl's case-sensitive string order. Duplicates, numeric spelling, Unicode and exact original line contents are preserved. A selection ending at column zero excludes the following line, and a real selected ending newline is retained without including Tk's implicit newline. No selection, one line, disjoint selection or already matching order is unchanged. A changed sort retains the selected range and is independently undoable. Neither Join nor Sort saves automatically.

Edit → Remove Duplicate Selected Lines keeps the first occurrence of each selected logical line, without sorting. Lines differing in case, spaces, Unicode or numeric spelling remain distinct. Identical blank lines are duplicates too. Only a contiguous selection of at least two complete logical lines is eligible; a selection ending at column zero excludes the next line. The shortened result remains selected and preserves any real selected terminating newline. No change leaves the editor and undo history untouched; one Undo restores a changed selection's original text. This operation never saves automatically.

Edit → Move Current Line Up / Down swaps the cursor's logical line with its adjacent line (including empty or final lines), retains the column, clears selection on a successful move and is undoable as one edit. At the first or last line, movement beyond the document is a no-op. Identical adjacent lines move the cursor without dirtying the editor.

Edit → Delete Current Line removes the cursor's logical line (not the selected text or wrapped display row), including the following line break where possible, or the preceding break for the final line. It clears selection, retains the column as far as the remaining line permits, and is independently undoable. An empty document is unchanged.

Edit → Toggle Line Comments uses the saved filename's recognized C-family (`//`), hash-comment (`#`) or Erlang (`%`) syntax. It comments every nonblank selected line (or the cursor line if unselected), preserving indentation, or removes a single marker and optional following space when every nonblank line is already commented. It excludes a selection ending at the start of the next line, keeps blank lines, and is one undoable edit without automatic save. Untitled, Makefile and unrecognized documents are unchanged. This is a textual operation, not a language parser; review the resulting source.

Edit → Uppercase Selection / Lowercase Selection applies Tcl's Unicode case mapping to the selected characters only, including multiline selections. The converted range remains selected, and each change can be undone separately. No selection or already matching case leaves the editor unchanged; there is no automatic save.

Edit → Trim Trailing Whitespace removes only ASCII spaces and tabs at the end of each line; it leaves internal whitespace, Unicode spaces and existing line breaks unchanged. Use it deliberately where trailing spaces are meaningful (for example Markdown hard line breaks). Edit → Trim Trailing Whitespace in Selected Lines applies the same operation to the selected logical lines (or the cursor line if unselected), excluding a next line when the selection ends at its start. Edit → Ensure Final Newline adds one LF to normalized nonempty text only if no final newline exists. The whole-document trim and final-newline operations act on the active editor as a whole; the selected-lines trim is scoped as described above. All are independently undoable and never applied automatically on save.

View → Word Wrap wraps long lines at word boundaries without editing the text; the horizontal scrollbar is hidden while wrapping and restored when wrapping is disabled. This is a per-tab, session-only view setting, not a document format.

View → Line Numbers optionally shows logical line numbers in every editor
tab (off by default; session-wide only). Wrapped continuation rows are
not numbered again. The gutter follows vertical scrolling, the current
editor font and appearance without modifying text, selection, cursor,
undo state or the file format.

Navigate → Bookmarks provides temporary per-tab bookmarks at logical lines.
Toggle Bookmark (Ctrl+F2, Command+F2 on macOS) marks or unmarks the cursor line.
Next Bookmark (F2) and Previous Bookmark (Shift+F2) move to the next or previous
marked line, wrapping at either end. Clear Bookmarks in Tab removes only the
active tab's marks. When line numbers are visible, the gutter shows colored
markers beside bookmarked lines. Ctrl-click (Command-click on macOS) on a gutter
row toggles its bookmark without moving the cursor or changing the selection.
Navigation also works with the gutter hidden.
Bookmarks follow ordinary insertions and deletions as Tk text marks; deleting
marked lines can collapse their anchors onto one surviving line. They are
positional aids, not persistent source-code identities. At most 256 anchors are
kept per tab. They are not saved to disk, do not edit the text or undo history,
and disappear on a successful reload or when their tab is closed.

### Show All Open Bookmarks

Navigate → Bookmarks → Show All Open Bookmarks opens a workspace list of
the retained bookmarks in open editors, including dirty and unnamed tabs.
Filter the saved path, editor title or a short (up to 120 characters) line
excerpt literally, without reading files. At most the first 64 open tabs
and 500 matching rows are displayed. Multiple marks collapsed onto one
logical line appear as one row. Refresh explicitly captures current lines
and excerpts; save, reload, close and explicit bookmark changes invalidate
affected captured rows. Jump and Remove revalidate the original mark
identities against the live editor. If a mark was removed/recreated or
the captured group now identifies multiple lines, choose a refreshed row
instead. Jump changes only the active tab and cursor; Remove removes marks
on the current logical line without touching text, undo or disk. Closing
the navigator immediately drops its captured excerpts.

File → Save All saves the currently open modified tabs in notebook order using the ordinary document-save rules. Clean tabs are skipped; a dirty untitled tab opens the usual Save As dialog. If a save is refused, fails or is cancelled, the IDE selects that tab and stops, leaving later tabs untouched. Earlier successful saves remain committed to disk. A successful Save All keeps the current tab selected.

File → Close All Tabs and the tab menu's Close Others / Close Tabs to the Right ask about every modified target before removing any tab. A cancelled save or discard decision leaves all target tabs open. If a target is modified after its earlier confirmation, the operation also stops so the new edits can be reviewed. Earlier successful saves remain on disk. A successful Close All leaves a new blank editor.

Syntax highlights common C-family, hash-comment languages, Erlang and Makefile tokens; it is an approximation, not a grammar or language server. Files above 262144 characters are not highlighted. Search is literal and case-sensitive by default; uncheck Match case to ignore case using Tcl Unicode case conversion. Searches scan saved UTF-8 files only, skips VCS administrative directories and non-regular entries, and is limited to 1 MiB per file, 5000 examined entries, 24 levels and 200 matching files. Results show the total literal match count and the first matching line (one-based) in each saved file. In the saved-file
Search and Replace dialog, reaching exactly 200 matching files or 5000
examined entries does not by itself mean the result is limited. The flag
is set if another match or eligible entry would exceed the respective
cap, or directory depth is limited. Further nonmatching or filtered files
may be examined within the entry bound to distinguish these cases.
The examined count never exceeds 5000; skipped files remain separately
reported. Enumeration itself is synchronous. Replacement uses the last search case setting and changes one selected editor after confirmation and leaves the changes unsaved; existing dirty editors are rejected. Saving still uses document safeguards.

Recovery is explicitly enabled for a user-selected new separate file. It records editor contents every 30 seconds; up to 64 tabs / 2 MiB. It is not encrypted. Stop recovery and delete the recovery file manually when no longer needed. Restore opens detached, unsaved tabs, never silently writes original files. The check for outside modifications is optimistic, not an atomic filesystem compare-and-swap.

Task configuration (`.idetasks`) is a data-only Tcl list: `version 1 build {/absolute/tool arg} run {}`. Open Project → Build Settings to edit the argument lists. The dialog displays
its bound workspace. Reload explicitly reads current settings for the selected
workspace; Close or Reload asks before discarding a changed draft. A clean
draft automatically picks up changed saved settings before a task starts.
A dirty draft is not silently replaced when the file or workspace changes;
Save refuses an externally changed file and Reload lets you review it.
A task command still needs explicit confirmation of its exact argument list
and working directory, including an unsaved draft. If the file, draft,
workspace or active task changes during confirmation, launch is refused;
review and confirm again. Missing configuration may suggest a plain make
command; invalid configuration does not silently fall back. These checks are
optimistic, not atomic filesystem locking. No shell is added, Tcl pipeline/redirection tokens are rejected, and the executable must be an absolute path (native .exe on Windows). Child processes run with the user's permissions; this is not an agent permission boundary or a sandbox.

## Native process and terminal support

Build and Run use native pipes. The IDE reports the direct child exit code or signal, including failures after output closes. Stop requests SIGTERM for the Unix process group and terminal foreground group, with SIGKILL after one second if the leader remains active. A descendant that changes sessions or outlives the leader can escape group cleanup. Windows starts the child suspended, assigns a Job Object and terminates the job on Stop. Execution uses the current user account. No AI command interface is enabled.

On supported macOS SDK/runtime combinations (Clang, macOS 10.15 or
later), ordinary pipe/batch commands use the OS `posix_spawn` path
instead of a user-space fork child. The native working-directory
action, new session/process group, closed inherited descriptors and
default child signal settings retain the existing argv-only contract.
No shell or parent-directory change is introduced. Actual PTYs and
unsupported SDK/runtimes retain the existing fork path; its pre-exec
acknowledgement pipe is now bounded to ten seconds on a monotonic
clock. A launch failure closes the temporary descriptors and reaps only
its own child. This is not a command-runtime timeout and does not
promise a deadline for the OS spawn/fork call itself. The native process
fixture records separate receipts for exact command output and each
ownership/rejection postcondition rather than merging failures into a
single generic message. A real fork positively validates the atfork
counter used to check the Darwin ordinary spawn route.

After an exact rejected Darwin spawn (ENOENT, no process handle), the
standalone fixture observes ECHILD for up to one second because the
kernel's internally reaped child may initially be pending. Returning
a PID, a wait error or remaining pending at the deadline still fails;
successful and final ownership checks remain immediate. A pipe-gated
real child exercises the pending and reapable failure guards. This
observation belongs only to the fixture, not the IDE process manager.

**CZ:** Podporovaná macOS používají pro běžné příkazy nativní
`posix_spawn`, bez spuštění shellu a bez změny pracovního adresáře
IDE. Samostatná relace/skupina procesu, signály a uzavření zděděných
deskriptorů zůstávají zachovány. Skutečné PTY a nepodporované SDK
používají stávající fork; jeho čekání na potvrzení spuštění již není
neomezené. Jde o desetisekundovou mez pouze před exec, nikoli délku
běžícího příkazu ani záruku proti zablokování samotného systémového
volání. Po chybě se uklízí pouze vlastní spuštěný proces a jeho
deskriptory. Test vypisuje samostatné výsledky pro přesný binární
výstup, odmítnutí neexistujícího programu/adresáře, vlastnictví
deskriptorů a úklid procesů. Skutečný fork navíc ověřuje funkci
počítadla atfork; nativní spuštění přes Darwin nesmí tento
callback volat. Po přesném odmítnutí spuštění v Darwin (ENOENT,
bez objektu procesu) izolovaný test čeká nejvýše sekundu na ECHILD.
Vrácené PID, jiná chyba nebo dosud živý potomek po uplynutí meze
zůstávají selháním. Úspěšná spuštění i závěrečná kontrola nadále
vyžadují okamžité ECHILD; správce procesů v IDE se nemění.
Skutečná kvalifikace macOS je vyžadována v CI.


Project → Terminal opens a PTY on Unix or ConPTY on supported Windows systems. Choose an absolute executable and arguments, confirm Start, then type directly in the terminal. Ctrl-C sends the interrupt character. Use Stop to terminate the session. Closing the window hides an active session. The screen supports cursor positioning, erasing, scrolling, basic foreground colors, arrow keys and resize. It assumes single-cell characters and lacks full xterm support, alternate screens and scrollback. Unsupported control strings are ignored. Input is capped at 64 KiB and post-exit draining is bounded. Slow filesystems can delay launch.

## Tests

Build with CMake and run CTest, or use Native Make via configure.tcl and make check for the headless suite. Existing desktop and Native Make workflows run graphical smoke and native Tk event tests (CMake-only Debian/Windows and standalone smoke are not the full event suite). On Linux use an X server or Xvfb for graphical execution; see the [README](../README.md) for configuration commands. Tests exercise data schema validation, file replacement, external changes, lexical offsets, recovery, subprocess output and interactive input, workspace integration and GUI selection. Do not equate headless Tcl fixture results with native or cross-platform verification. The terminal test includes a real pseudoconsole round trip and resize.

Replace all in current document acts only on the current editor (including
unsaved edits) after explicit confirmation and a second check of the selected
tab, query and text. It creates a single Undo operation and does not save.
The input and result are limited to 1,048,576 characters; individual Find and
Replace remain available for larger documents.

Move Selected Lines Up/Down and Duplicate Selected Lines operate on a
contiguous selected logical-line block (including interior blank lines).
They preserve the real final-newline convention, select the moved/copied
block, group each edit into one Undo operation and never save automatically.
A selection ending at column zero excludes the next line. Disjoint selections
and selections consisting only of Tk's artificial final newline are invalid
for the line-formatting/comment/join actions and leave the editor unchanged.

View → Larger Editor Text, Smaller Editor Text and Reset Editor Text Size
change only the shared editor font. All open and newly created document tabs
use the same size, while terminal and build-output fonts retain the platform
default. Use Ctrl+Plus/Equals, Ctrl+Minus and Ctrl+0 when the editor has focus
(Command instead of Ctrl on macOS). Zoom is bounded in the original font
units and reset restores the initial platform size. It does not change text,
selection, cursor, modification status, undo history or save behavior.

Qualification: the preceding editor features were tested by Native Make #185
(run 51821039752): all four Linux lanes passed 95/95 GUI cases, while Windows
passed 94/95 with one Unix-only case excluded. This does not qualify macOS or
BSD on that candidate. The two new editor-font GUI cases require a fresh real
GUI run; the headless font-size policy has independent regression coverage.

## Quick Open

Navigate → Quick Open (Ctrl+P, Command+P on macOS) opens a filename picker for
the explicitly selected project folder. Enter a literal filename or relative
path; matching ignores case. Exact relative paths and filenames rank first,
then filename prefixes and interior matches, then path-only prefixes and
interior matches. Each rank keeps dictionary order. Punctuation such as
brackets is not interpreted as a pattern.
Leave the field empty to list files. Up/Down in the query select a result;
Return, Open or a row double-click opens it. Escape cancels. An already-open
document is selected without reloading or replacing any unsaved edits.

The picker indexes metadata, not content, and starts a fresh snapshot each
time it opens. Refresh rescans the original folder and retains the selected
file if it is still visible; if it is gone, the first ranked result is
selected. Changing the query selects the first ranked result. The filter
operates on the snapshot between scans. It skips non-regular entries, symlinks and
.git, BitKeeper and SCCS entries; it examines at most 5,000 eligible entries
and descends at most 24 levels. It displays up to 200 matches and reports
match count, truncation and skipped entries. Filenames are handled according
to Tcl's system filesystem encoding. Enumeration itself is synchronous, so
unusually large directories or slow mounts can delay opening or refresh.
A changed workspace, deleted file or directory replaced with a symlink is
rejected at activation. These checks are not race-free filesystem confinement.
No file is written, renamed or executed. The existing document opener still
enforces normal text decoding and file size limits.

Eight headless regression cases and four native Tk GUI cases cover these
operations, including exact ranking, the 200-result cap and refresh
selection. The new GUI refresh test still awaits graphical qualification.

## Recently Closed Files

[Český návod](cs/recent-closed.md)

File → Reopen Last Closed File (Ctrl+Shift+T, Command+Shift+T on macOS)
reopens the most recently closed saved file. File → Recently Closed Files
lets you select one of up to 32 distinct saved paths with newest first;
Clear History forgets the list without affecting any open editor or file.
The list is temporary and is not saved across IDE restarts. Long menu labels
are shortened for display, but each entry retains the full path.

Only a successfully approved close contributes to history, including a
saved file whose unsaved edits were explicitly discarded. A cancelled
single or batch close records nothing, and unnamed tabs are never recorded.
No document text, undo history, bookmarks or discarded changes are retained
in this list. Reopening loads the current saved file content using the
regular opener and restores its previous logical cursor, clamped if the
file is shorter. It does not write the file. If the file is temporarily
unavailable or unreadable, the entry remains available for a later retry.
A final path entry replaced by a symbolic link is not followed by this action. Regular Open
or successful Save As to that same path consumes the entry. If a matching
tab is already open, its current text and cursor are kept and it is selected
without reloading. This is not a recovery/autosave feature.

Two headless tests and four native GUI scenarios (111–114) cover the feature;
see [development progress](progress.md#recently-closed-files-candidate-2026-12-26)
for the current verification state.

Navigate → Open Editors (Ctrl+Shift+O or Cmd+Shift+O) switches among tabs
already open in the current notebook, including unnamed and modified
documents. Search titles or full saved paths literally, case-insensitively;
the rows follow notebook order and distinguish equal filenames by path.
Unnamed editors show their current tab number. Use Up/Down, Return,
double-click or Switch; Escape cancels. Refresh updates the rows if tabs
change while the window is open. An editor closed since it was listed is
not reopened; select another live row. Unlike Quick Open, this action does
not traverse or read any file or reload, save, close, or change a buffer.

Navigate → Previous Active Editor (Ctrl+Shift+Y or Cmd+Shift+Y) returns to
the previous still-open selected tab. Repeating toggles the two most recent
editors; closed tabs are removed from the history. No history is persisted.

### Find All results in the current document

In the existing Edit → Find in Current Document dialog, **Find All Matches**
lists literal nonoverlapping matches in the current live buffer, including
unsaved edits. Each result includes a one-based logical line and column and
a short line excerpt. Match case is shared with Next/Previous; the search
term is not interpreted as a pattern or regular expression. This does not
read a file, change the document, create Undo entries, or replace matches.

The scan is deliberately explicit and bounded: a buffer of at most
1,048,576 characters, up to 500 result rows (the status reports if more
exist). Normal Next/Previous Find remains available for larger buffers.
Use the result list with arrow keys, Return, double-click, or **Go to
Selected Match** to select the matching text in the editor. Its cursor moves
only after an explicit result activation. Clear Results hides the list.
Changing the query or Match case clears the snapshot; after editing, run
Find All again. A result cannot jump into changed text or another editor:
the IDE checks the exact live snapshot and refuses stale positions.

### Find in Open Editors

Navigate → Find in Open Editors (Ctrl+Shift+F, or Cmd+Shift+F on macOS)
searches literal nonoverlapping matches in already open live editor buffers.
Saved paths distinguish duplicate filenames; unnamed and modified documents
are included. The separate window does not scan project directories or
read saved files, and does not change
the tab binding of an existing Find/Replace dialog.

Search explicitly using Return in the query field or Search. The combined
scan is bounded to the first 64 open tabs in notebook order, 1,048,576
characters per document, 4,194,304 characters across examined buffers, and
500 result rows. Oversized or over-budget buffers are skipped, and the
status gives scan/skip counts and reports reached limits. Each row gives the
editor, saved path if any, one-based logical line/column and a short excerpt.
Case-insensitive matching is optional. No regex or file I/O is performed.

Select a result with Up/Down, Return, double-click or Go to Selected Match.
The corresponding existing tab is selected, and only its matching text
and cursor are selected/moved. The result list retains keyboard focus
across the explicit tab jump; Escape or Close returns to the editor.
Changing the query or Match case clears the results. After edits, closing
or renaming a tab, search again: an activation is refused unless the exact
tab, saved path, query and current buffer match its snapshot. The editor
never reopens a closed file. Navigation alone does not modify content.

To make a deliberate bulk edit, enter a literal single-line replacement
(up to 1024 characters; empty deletes the matches), then select
**Preview Replace Listed Matches...**. The preview lists exact original
and replacement text; select or deselect rows. Only selected, changed
listed ranges are applied, never results omitted by search limits.
**Apply Selected (Unsaved)** asks for explicit confirmation and rechecks
all selected buffers and ranges before and after the dialog. A stale
buffer, changed selection or closed/reloaded editor refuses the operation
before edits. Output remains limited to 1,048,576 characters per editor
and 4,194,304 characters combined. Changes remain unsaved, and one Undo
per affected editor restores the prior text. An unexpected widget failure
may stop a partially completed edit; the status gives completed ranges so
you can Undo the affected editors. No project files are written.


### Scope project searches by file patterns

Both **Project → Search and Replace** (saved-file search) and
**Navigate → Find Matches in Project** (individual saved/live matches)
have optional **Include files** and **Exclude files** fields. Use
semicolon-separated patterns, for example `*.c;*.h` and
`generated/*;test_*`. A pattern with `/` matches the entire
project-relative path (using forward slashes on every platform);
without a slash it matches the basename in any directory. The path
comparison ignores case independently of the text matching option.
`*` matches zero or more characters, including slash in relative-path
patterns, and `?` one character. All other characters, including
brackets/backslashes, are literal. A blank include list allows all
files; blank exclude excludes none. Any exclusion overrides inclusion.

Each field supports at most 16 nonempty patterns, each up to 160
characters, and 1024 characters total, with surrounding pattern spaces
trimmed. Patterns never become filesystem glob queries or commands.
Excluded/other nonmatching regular files are not read and do not
consume live/saved content budgets. The ordinary bounded traversal,
hidden VCS-directory exclusions and symlink rules still apply. The
result status reports filtered files separately from read errors and
search limits. Editing either field clears old results; press Search
or Return in a filter field. In the saved-file search, changing scope
while replacement confirmation is open also cancels that replacement.
No scope setting writes files or persists between newly opened dialogs.

### Find Matches in Project

Navigate → Find Matches in Project (Ctrl+Shift+G, or Cmd+Shift+G on macOS)
lists individual literal match locations under the explicitly selected folder
instead of the aggregate saved-file Search and Replace results. The separate
window has no replacement controls. Only regular files indexed by the
existing Quick Open traversal are considered (5,000 directory entries,
depth 24; excluded version-control directories and symbolic links are not
followed). An indexed path that is open in an editor uses its current live
buffer, including unsaved edits, in place of saved content. Unnamed editors
and editors outside that project are not part of this scope; use Find in
Open Editors for them. Each row displays the relative path, source
(Saved file, Live editor, or Live editor (modified)), one-based logical
line and column and a short excerpt.

Search explicitly with Return in the query field or Search; match case is
optional. The content scan considers at most 200 indexed paths and displays
at most 500 nonoverlapping results. Each saved file is limited to 1,048,576
bytes, with a combined budget of 8,388,608 bytes including one growth
sentinel per read attempt; live text is limited to 1,048,576 characters per
editor and 4,194,304 characters in total. Invalid UTF-8, unavailable,
oversized and over-budget files are skipped. The status shows scan and skip
counts and whether limits were reached. The scan does not open tabs or
write files.

Use Up/Down, Return, double-click or Go to Selected Match. The IDE verifies
the same project root and indexed path, then checks the exact source:
saved bytes still match the scan and any newly opened editor has identical
text, or the same live tab still has its original path and full buffer.
Stale results are cleared rather than reopening a closed editor or selecting
wrong text. A saved match opens the verified existing file without re-reading
it outside the bounded check; an open editor is reused without reload.
The keyboard focus stays in the results list for repeated navigation, and
Escape/Close returns to the editor. Search/query changes invalidate results.
No replacement, save, document edit or Undo record is created.

**Filter listed results** narrows the existing snapshot by a literal,
case-insensitive substring in the displayed path, source, position or
excerpt (up to 256 single-line characters). It does not search beyond
those shortened excerpts or cause any file read. Clear the field to
restore the original result order; the status retains the scan limits
and displays how many listed matches are visible. **Previous Match** and
**Next Match** wrap through only visible rows and jump using the same
exact stale-source check. Filtering alone never opens an editor. A fresh
Search clears the result filter; changing search scope or clearing the
results discards both visible and hidden rows.

## Compare with Saved Snapshot

File → Compare with Saved Snapshot opens a separate, read-only view
for a named editor. The saved side is exactly the remembered UTF-8
snapshot from the most recent successful open, save or reload; no file
is read from disk. The editor side is the current live buffer, including
unsaved changes. This distinction matters if an external program has
changed or deleted the file: the comparison is **not** a disk check, and
the usual save/reload conflict checks remain unchanged.

The list shows changed logical-line regions side by side (not display
wraps). Select one to highlight and scroll each version independently.
Go to Change, Return, or double-click jumps to its current editor line,
or the real document end for a deletion past the last line. The action
rechecks the exact editor identity, saved metadata and live text first.
If the editor changed since comparison, navigation refuses and discards
the stale comparison; select Refresh to compute it again. Successful
save/reload invalidates the remembered display, and closing the source
or comparison releases its retained text. Opening the command from a
different saved editor explicitly changes the comparison source.

The line comparison preserves case, whitespace, tab characters,
Unicode and numeric spelling. The panes also show saved encoding/BOM,
line-ending format and final-newline presence; the real final empty
logical line is distinguished from no final newline. Both versions
are limited to 1 MiB UTF-8 and 10,000 logical lines. The exact
longest-common-subsequence calculation first trims equal prefixes and
suffixes and uses at most 100,000 matrix cells. If the differing middle
exceeds that limit, the UI clearly labels a single **coarse differing
region** rather than pretending its interior is an exact diff.
There are no automatic edits, saves, disk reads, VCS commands or
patch applications. This is snapshot review, not a BitKeeper/Git diff.
See [Czech guide](cs/compare-saved.md).


### Restore one exact saved change

In **File → Compare with Saved Snapshot**, select one exact changed
region and choose **Revert Saved Change**. Confirm the named source
editor: only the selected region is restored from the remembered
baseline, preserving the other unsaved changes and real logical newlines. File
encoding and line-ending settings are unchanged.
Undo in the source editor reverses this single edit. The two preview
panes remain read-only, and the action neither reads nor saves files.

The source editor must still be active. Its identity, saved metadata,
exact live text and selected hunk are checked before and after the
confirmation dialog. A stale selection or changed source is refused,
and cancellation leaves everything unchanged. Coarse differing
regions, current-disk comparisons and non-editable editors cannot be
restored by this command.

### Move between saved changes directly

**Navigate → Next Saved Change** (F4) and **Previous Saved Change**
(Shift+F4) recompute the bounded remembered-snapshot comparison on each
invocation using the active named editor. No comparison window is
required. They move strictly forward/backward from the logical caret
to the start of the next/previous changed region, wrapping once at the
document ends. A deletion past the last line lands at the real text
end, not a phantom newline. Repeated anchors are collapsed; if the
caret is already at the only changed region, no jump is recorded.
The status reports the region number, wrapping or the coarse-region
limitation. Clean, unnamed and over-limit editors do not move.

Navigation Back/Forward works with these commands. The remembered
snapshot is not a new disk read; even a deleted or externally changed
file does not retarget navigation. Saving/reloading changes that
baseline. No text, selection, Undo state, files or clipboard are
changed and no provider is contacted. The keys apply to editor
widgets, leaving modifier-specific platform shortcuts native.

### Navigation Back and Forward

Use **Navigate → Navigation Back** or **Navigation Forward** to return to
a location visited before an explicit jump (Go to Line, find-result or
bookmark navigation, comparison hunks, Quick Open, or Open Editors).
The current caret is remembered when moving backward or forward, even
after manual movement. A successful new jump branches the history;
failed or same-position jumps do not. Each direction keeps at most 64
positions in this session. Close and reload discard the corresponding
old live editor locations; Save As keeps the same live identity.
History does not open files, retain document text, alter selections or
undo records, or persist between sessions. **Clear Navigation History**
discards both directions. Ordinary tab clicks and cursor movement do
not populate navigation history.

### Matching delimiters and enclosing selection

**Navigate → Go to Matching Delimiter** jumps between matching
parentheses, square brackets or braces at the caret or immediately
before it. The jump participates in Navigation Back/Forward.
**Edit → Select Enclosing Delimiters** selects the adjacent matched pair
or the innermost matching pair containing the caret, including both
delimiters, without moving the caret. These operations only inspect the
active live text; no disk access, edit, undo change or automatic scan.
An unmatched or crossing pair is not repaired, and a failed operation
preserves the current selection. Both commands are explicitly bounded
to 262,144 Tcl characters. C/C++ source extensions use conservative
lexical shielding for ordinary comments, strings, character literals
and raw strings (not a parser, not macro/preprocessor semantics).
Other and unnamed files use literal textual matching, not
language-specific comments, template or regex interpretation.

## Document Outline

Navigate → Document Outline is a bounded, lexical view of the current
named editor, including unsaved edits. Supported extensions are
Markdown (`.md`, `.markdown`: ATX headings outside fenced code),
Tcl/Tk (`.tcl`, `.tk`: literal `proc` candidates with braced argument
lists), and C/C++ (conventional top-level function definitions, ignoring
comments, strings and prototypes). It does not evaluate Tcl, C macros
or conditional compilation and is not a full language parser; advanced
C++ templates/namespaces or Tcl multiline literal declarations may be
omitted or mistaken for a declaration. It never reads other files,
writes source, executes code or contacts a provider.

Scan is limited to 262,144 characters; at most the first 500 detected
entries are shown, each title capped at 240 characters. Filter the
indexed results by a literal case-insensitive query and use Go, Return
or double-click to navigate to a logical line. A tab switch, changed
live text, Save As, reload or close requires refresh before a stale
row can be used. The existing navigation history records a successful
jump. Close or Escape releases the snapshot and does not change the
document, selection or save state.

## Project Symbols

**Navigate → Project Symbols** builds an explicit lexical symbol index for
regular files in the selected project folder. It reuses Document Outline's
C/C++ function, Tcl/Tk procedure and Markdown heading recognizers. Each
row shows the symbol, relative file path, logical line, kind and whether
it came from saved bytes or a live editor. A named open editor is read
in preference to its file, including unsaved edits. Unnamed, outside-root,
unsupported-extension and VCS administrative files are not included.
Symbolic links are not followed. No source is evaluated or compiled; this
is not an LSP, parser, reference index or general C++ symbol database.

Type a literal case-insensitive substring in the filter (up to 256
single-line characters) to narrow the already indexed symbol names, kinds,
relative paths or sources. Filtering does not read files. Select a row
and press Go, Return or double-click to jump; the picker closes after a
successful jump and Navigation Back returns to the previous live position.
Before jumping, the IDE re-resolves the original path and verifies exact
saved bytes or the same live tab and complete reviewed text. A newly
opened editor is reused only when its text still equals the verified saved
snapshot. A stale selection clears the index; Refresh Project Symbols
rescans the chosen folder. Reopen the picker after changing the project.
Neither scanning nor navigating writes files, saves or discards edits.

The index considers at most 5,000 directory entries, depth 24, and
100 eligible source-file attempts and a combined budget of 2,097,152 units:
saved bytes (including a one-byte growth sentinel per attempted read)
plus live characters. Each file is limited to 262,144 bytes or live
characters, and the index retains at most 500 symbols. Invalid text,
unavailable or oversized files are skipped; the status reports scanned,
skipped and limit counts. The index is explicit and synchronous, not
background polling, and uses optimistic filesystem rechecks rather than
race-free confinement. The lexical recognizers have the same limits as
Document Outline; unusual C++ definitions, generated source, complex Tcl
syntax and headings outside supported conventions may not be recognized.

## Document statistics

Choose **View → Document Statistics** for a read-only snapshot of the
current live editor (including unsaved text) and its selected text, if any.
The table reports Tcl logical characters, UTF-8 bytes of LF-normalized
text, logical editor rows (an empty document has one row, and a final
newline creates a final empty row), space/tab-only blank lines, rows
ending in space/tab, longest row in characters, whitespace-delimited
tokens and final-newline presence. Neither the BOM nor an on-disk
line-ending conversion is counted; characters are not grapheme clusters.
Selection counts follow the exact selected substring, not complete lines.
Refresh Current Editor explicitly recomputes after edits, tab or selection
changes. A 262,144-character limit prevents large-document scans.
No files, clipboard, undo history, editor text or AI services are changed.
See the [Czech guide](cs/document-statistics.md).

## Review whitespace

Choose **View → Review Whitespace** to locate individual trailing
spaces/tabs, mixed leading spaces and tabs, or lines exceeding the
selected 80/100/120/160 logical-character limit. The current live editor,
including unsaved text, is the source. These are lexical findings and
may be intentional (for example Makefile indentation); they are not
syntax errors. Filter by finding type before the result limit so that
later findings of interest are still reachable. At most 500 matching
findings are shown (the total is reported); documents over 262,144
characters are refused. Tabs count as one character, not visual cells.
Go, Return or a double click navigates to the precise logical position;
Navigation Back restores the previous position. Changed text, saved
identity, switched or closed tabs require refresh before navigation.
No files, clipboard, undo history, editor text or AI services are changed.
See the [Czech guide](cs/whitespace-review.md).


## Close saved unpinned tabs

Use File → Close Saved Unpinned Tabs or the same tab context-menu action
to reduce clutter without discarding edited documents. Only named,
unpinned tabs with a clear modified flag and live text identical to the
remembered saved snapshot are removed. Pinned tabs, unsaved edits and
unnamed tabs, even empty ones, remain. No disk reads, writes or save/discard
prompts are performed; this is not a check of current on-disk contents.
Closed named tabs use the normal Recently Closed Files history, which
reopens current disk contents. If every tab closes, the normal empty
editor is created.

[Český návod](cs/navigation.md#zavření-uložených-nepřipnutých-karet)

## Repository information / Informace o repozitáři

Project → Repository Information classifies direct `.git` and `BitKeeper` markers in the selected folder. For a conventional direct Git metadata directory, it reads at most 4097 bytes of a single-link regular `HEAD` file (4096-byte content limit), without following the marker or HEAD symlink/reparse point. It displays the declared ASCII branch reference or a detached 40/64-hex object identifier. Missing, unsupported or oversized entries are reported without displaying raw contents. Gitdir files, worktree indirection, Git config, ref targets and BitKeeper contents are not read; no VCS tools or network operations are invoked. This is a local metadata observation, not proof of reference existence, repository validity, working-tree status or an atomic snapshot.

Projekt → Repository Information klasifikuje přímé značky `.git` a `BitKeeper` ve zvolené složce. U běžného přímého adresáře Git čte nejvýše 4097 bajtů běžného souboru `HEAD` s jediným pevným odkazem (limit obsahu 4096 bajtů); nenásleduje symbolické odkazy značky ani HEAD nebo přípojné body Windows. Zobrazí deklarovanou větev v ASCII nebo identifikátor objektu v režimu detached (40/64 hexadecimálních znaků). Chybějící, nepodporované nebo nadměrné položky se zobrazí bez surového obsahu. Nečte soubory gitdir, nepřímá pracovní prostředí, konfiguraci Git, cíle referencí ani obsah BitKeeperu; nespouští VCS nástroje ani síťové operace. Jde o místní údaj metadat, nikoli o důkaz existence reference, platnosti repozitáře, stavu pracovního stromu ani atomický snímek.

## Local version control / Lokální správa verzí

Use Project → Version Control for the explicit native Git/BitKeeper workflow.
See the [user and architecture guide](vcs.md) and [český návod](cs/vcs.md).
Repository Information above is still tool-free and does not change repository state.
