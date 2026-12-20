# Workspace draft (C03–C10)

The project format is a versioned Tcl list, never a script: `version 1 name {Example}`. Project root is the directory containing the chosen project file; switching and closing projects do not discard open editors. The folder tree is read-only. Project files and task data are created exclusively, not silently overwritten.

Syntax highlights common C-family, hash-comment languages and Erlang tokens; it is an approximation, not a grammar or language server. Files above 262144 characters are not highlighted. Search is literal and case-sensitive, scans saved UTF-8 files only, skips VCS administrative directories and non-regular entries, and is limited to 1 MiB per file, 5000 examined entries, 24 levels and 200 matching files. Enumeration itself is synchronous. Replacement changes one selected editor after confirmation and leaves the changes unsaved; existing dirty editors are rejected. Saving still uses document safeguards.

Recovery is explicitly enabled for a user-selected new separate file. It records editor contents every 30 seconds; up to 64 tabs / 2 MiB. It is not encrypted. Stop recovery and delete the recovery file manually when no longer needed. Restore opens detached, unsaved tabs, never silently writes original files. The check for outside modifications is optimistic, not an atomic filesystem compare-and-swap.

Task configuration (`.idetasks`) is a data-only Tcl list: `version 1 build {/absolute/tool arg} run {}`. Load and save are explicit; running a task requires explicit confirmation. No shell is added, Tcl pipeline/redirection tokens are rejected, and the executable must be an absolute path (native .exe on Windows). Child processes run with the user's permissions; this is not an agent permission boundary or a sandbox.

The C07 process abstraction and C09 console are preliminary. EOF is not proof of process exit or success. Native POSIX process management and Windows process handles, tested cancellation, reliable exit status, PTY/ConPTY, terminal emulation, resize and signal handling remain acceptance blockers. Before completing IDE-04 or granting AI agents workspace access, address these blockers in focused follow-up changes. Other limitations: single workspace root, no race-free confinement, no automatic cloud access, no implicit AI workspace access.

## Tests

After approval, build with CMake and run CTest; the existing main and macOS workflows execute graphical smoke tests as well as native core/fixture tests. On Linux use an X server or Xvfb for graphical smoke. Tests exercise data schema validation, file replacement, external changes, lexical offsets, recovery, subprocess output and interactive input, workspace integration and GUI selection. Do not equate headless Tcl fixture results with native or cross-platform verification. All CI checks pending approval, and no issue closed until acceptance evidence is available.
