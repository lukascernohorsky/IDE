# Development rules
- New C17/Tcl/Tk IDE; no OpenKomodoIDE code. Tcl/Tk 8.6 and 9.x are targets.
- Prioritize FreeBSD, Debian Trixie, Android and ChromeOS; also support other BSDs, Windows and macOS. Isolate OS-specific code. No mandatory Bash, Python, Node.js, Gecko, JVM or Qt runtime for the core.
- BitKeeper is primary; Git is a peer adapter. Never assume Git staging semantics apply to BitKeeper.
- Prioritize Ollama native API and llama.cpp server; separate model providers from agent adapters (ACP, Codex app-server, Claude, Vibe, MCP). Chat has no implicit workspace access. All file/command/network permissions must be enforced, not merely displayed.
- Prefer small, reviewable commits and tests. Do not claim unsupported platforms or stubbed functionality as complete. Do not disable tests to make CI pass.
- Preserve user files and existing changes. No credentials in repository or logs; no automatic cloud fallback or telemetry.
- Document decisions and limitations. Keep dependencies pinned and auditable; prefer system libraries.

## Progress reporting (required)
- Before changing code, read docs/progress.md, docs/roadmap.md, CHANGELOG.md and open issues; inspect the current main SHA and its latest build/test workflow. If CI is running, do not start a competing code change.
- Prioritize verified failures before new functionality. Work on one actionable issue at a time; link the issue in commit messages and record the precise result.
- Every functional change must update docs/progress.md and CHANGELOG.md in the same commit (or a follow-up documentation commit). Update roadmap status when a gate changes. Record the tested SHA, CI run URL, platform/toolchain, results, limitations and next step. Never mark a pending result as passed.
- Close issues only when their acceptance criteria are actually verified; use an issue comment for evidence and outstanding limitations. Preserve milestone assignments and user-created issues. Keep README status aligned with the progress record.
- Do not create duplicate issues or milestones; consult existing ones. Do not assign arbitrary deadlines.

## Visual interface designer
- Implement the shared declarative designer and separate GUI, TUI and web adapters as specified in docs/visual-designer.md (issues #10–#13).
- Keep designs versioned, deterministic, non-executable and portable; never evaluate untrusted design files. Keep generated output separate from user-written behavior; preserve user code on regeneration.
- Initial targets: Tcl/Tk 8.6/9.x, C17/ncursesw and semantic HTML/CSS/JavaScript. Extend via adapters, not mandatory external runtimes. Web preview is optional and isolated; no mandatory Gecko.
- Do not let a preview implicitly grant AI or script execution permissions; validate generated output and exercise real GUI, PTY and browser tests before claiming support.

## CI infrastructure exception
- Main development gate is Build and test (Debian, FreeBSD, NetBSD, OpenBSD, Windows) for the exact main SHA. macOS build and test runs separately with unchanged tests. Only a cancelled macOS job with no executed steps may be treated as infrastructure-blocked, never as passed. Retry that job at most three times per SHA; do not retry active jobs. Investigate actual macOS build/test failures before new functionality. Require successful checks on every declared release platform for the release SHA.
