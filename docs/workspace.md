# Workspace (C03–C10)

The project format is a versioned Tcl list, never a script: `version 1 name {Example}`. Project root is the directory containing the chosen project file; switching and closing projects do not discard open editors. The folder tree is read-only. Project files and task data are created exclusively, not silently overwritten.

Navigate → Go to Line (Ctrl+G, or Command+G on macOS) moves the cursor to the start of a line in the current editor. Line numbers are one-based decimal; a leading zero is harmless. Invalid or out-of-range values are reported in the dialog without changing the document, and switching tabs prevents the pending navigation from acting on a different document.

Navigate → Reveal in Project Tree (Ctrl+Shift+E, or Command+Shift+E on macOS) expands the ancestor folders of the active saved file in the open project folder, selects it and focuses the tree. Other collapsed folders remain collapsed. A new file in an already-expanded folder is reconciled when necessary. Untitled files or files outside the current folder leave the tree selection unchanged.

File → Reload from Disk refreshes a saved editor from the current file, including its line endings and UTF-8 BOM. Unsaved documents cannot be reloaded; modified editors require explicit discard confirmation. A missing or unreadable file leaves the editor unchanged. Reload resets the undo history and establishes the new disk snapshot for later saves.

Edit → Indent Lines (Ctrl+], or Command+] on macOS) adds four spaces to every selected line; Outdent Lines (Ctrl+[, or Command+[) removes one leading tab or up to four leading spaces. Without a selection the current line is edited. A selection ending at the start of the next line does not include that next line. Undo restores the whole operation at once.

The editor status bar reports cursor position, UTF-8/BOM and the line-ending format. File → Save with Line Endings explicitly writes the current document using LF, CRLF or CR while preserving its existing UTF-8 BOM preference; plain Save retains the last successfully saved format. The editor text remains normalized and external disk-change checks still apply.

Edit → Select All selects the complete active document, including a real final newline but excluding the implicit Tk newline. An empty document has no selection. Content, cursor, save state and undo history stay unchanged.

Edit → Select Current Word replaces the old selection with the word at the insertion cursor, using Tk Unicode word boundaries (letters, digits and underscore). Punctuation, whitespace or the document end clears the selection. Content, cursor, save state and undo history are unchanged.

Edit → Select Current Line replaces the selection with the cursor’s logical line, including its terminating newline if present. It excludes the implicit editor-only final newline; a final empty line leaves no selection. Content, cursor position, modified status and undo history stay unchanged.

Edit → Select Current Paragraph selects the consecutive nonblank logical lines surrounding the insertion cursor, irrespective of display wrapping. Empty lines or lines containing only ASCII spaces and tabs separate paragraphs; on such a line the selection is cleared. A real ending newline is included, but the implicit Tk newline is excluded. Content, cursor, save state and undo history stay unchanged.

Edit → Duplicate Current Line inserts a copy immediately below the cursor's logical line (not the wrapped display row), including an empty line or a final line without a newline. Selection is cleared and the cursor keeps its column on the copy. The operation changes only the active editor and is undoable as one edit.

Edit → Duplicate Selection copies the selected characters exactly after the original, without inserting a separator or the editor's implicit final newline. The new copy stays selected, including multiline text, and Undo restores the original. No selection leaves the editor unchanged; there is no automatic save.

Edit → Move Current Line Up / Down swaps the cursor's logical line with its adjacent line (including empty or final lines), retains the column, clears selection on a successful move and is undoable as one edit. At the first or last line, movement beyond the document is a no-op. Identical adjacent lines move the cursor without dirtying the editor.

Edit → Delete Current Line removes the cursor's logical line (not the selected text or wrapped display row), including the following line break where possible, or the preceding break for the final line. It clears selection, retains the column as far as the remaining line permits, and is independently undoable. An empty document is unchanged.

Edit → Toggle Line Comments uses the saved filename's recognized C-family (`//`), hash-comment (`#`) or Erlang (`%`) syntax. It comments every nonblank selected line (or the cursor line if unselected), preserving indentation, or removes a single marker and optional following space when every nonblank line is already commented. It excludes a selection ending at the start of the next line, keeps blank lines, and is one undoable edit without automatic save. Untitled, Makefile and unrecognized documents are unchanged. This is a textual operation, not a language parser; review the resulting source.

Edit → Uppercase Selection / Lowercase Selection applies Tcl's Unicode case mapping to the selected characters only, including multiline selections. The converted range remains selected, and each change can be undone separately. No selection or already matching case leaves the editor unchanged; there is no automatic save.

Edit → Trim Trailing Whitespace removes only ASCII spaces and tabs at the end of each line; it leaves internal whitespace, Unicode spaces and existing line breaks unchanged. Use it deliberately where trailing spaces are meaningful (for example Markdown hard line breaks). Edit → Trim Trailing Whitespace in Selected Lines applies the same operation to the selected logical lines (or the cursor line if unselected), excluding a next line when the selection ends at its start. Edit → Ensure Final Newline adds one LF to normalized nonempty text only if no final newline exists. Both act on the whole active editor, are independently undoable, and are never applied automatically on save.

View → Word Wrap wraps long lines at word boundaries without editing the text; the horizontal scrollbar is hidden while wrapping and restored when wrapping is disabled. This is a per-tab, session-only view setting, not a document format.

File → Save All saves the currently open modified tabs in notebook order using the ordinary document-save rules. Clean tabs are skipped; a dirty untitled tab opens the usual Save As dialog. If a save is refused, fails or is cancelled, the IDE selects that tab and stops, leaving later tabs untouched. Earlier successful saves remain committed to disk. A successful Save All keeps the current tab selected.

File → Close All Tabs and the tab menu's Close Others / Close Tabs to the Right ask about every modified target before removing any tab. A cancelled save or discard decision leaves all target tabs open. If a target is modified after its earlier confirmation, the operation also stops so the new edits can be reviewed. Earlier successful saves remain on disk. A successful Close All leaves a new blank editor.

Syntax highlights common C-family, hash-comment languages and Erlang tokens; it is an approximation, not a grammar or language server. Files above 262144 characters are not highlighted. Search is literal and case-sensitive by default; uncheck Match case to ignore case using Tcl Unicode case conversion. Searches scan saved UTF-8 files only, skips VCS administrative directories and non-regular entries, and is limited to 1 MiB per file, 5000 examined entries, 24 levels and 200 matching files. Results show the total literal match count and the first matching line (one-based) in each saved file. Enumeration itself is synchronous. Replacement uses the last search case setting and changes one selected editor after confirmation and leaves the changes unsaved; existing dirty editors are rejected. Saving still uses document safeguards.

Recovery is explicitly enabled for a user-selected new separate file. It records editor contents every 30 seconds; up to 64 tabs / 2 MiB. It is not encrypted. Stop recovery and delete the recovery file manually when no longer needed. Restore opens detached, unsaved tabs, never silently writes original files. The check for outside modifications is optimistic, not an atomic filesystem compare-and-swap.

Task configuration (`.idetasks`) is a data-only Tcl list: `version 1 build {/absolute/tool arg} run {}`. Load and save are explicit; running a task requires explicit confirmation. No shell is added, Tcl pipeline/redirection tokens are rejected, and the executable must be an absolute path (native .exe on Windows). Child processes run with the user's permissions; this is not an agent permission boundary or a sandbox.

## Native process and terminal support

Build and Run use native pipes. The IDE reports the direct child exit code or signal, including failures after output closes. Stop requests SIGTERM for the Unix process group and terminal foreground group, with SIGKILL after one second if the leader remains active. A descendant that changes sessions or outlives the leader can escape group cleanup. Windows starts the child suspended, assigns a Job Object and terminates the job on Stop. Execution uses the current user account. No AI command interface is enabled.

Project → Terminal opens a PTY on Unix or ConPTY on supported Windows systems. Choose an absolute executable and arguments, confirm Start, then type directly in the terminal. Ctrl-C sends the interrupt character. Use Stop to terminate the session. Closing the window hides an active session. The screen supports cursor positioning, erasing, scrolling, basic foreground colors, arrow keys and resize. It assumes single-cell characters and lacks full xterm support, alternate screens and scrollback. Unsupported control strings are ignored. Input is capped at 64 KiB and post-exit draining is bounded. Slow filesystems can delay launch.

## Tests

Build with CMake and run CTest; the existing main and macOS workflows execute graphical smoke tests as well as native core/fixture tests. On Linux use an X server or Xvfb for graphical smoke. Tests exercise data schema validation, file replacement, external changes, lexical offsets, recovery, subprocess output and interactive input, workspace integration and GUI selection. Do not equate headless Tcl fixture results with native or cross-platform verification. The terminal test includes a real pseudoconsole round trip and resize.
