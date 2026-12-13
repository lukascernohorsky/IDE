# Development rules
- New C17/Tcl/Tk IDE; no OpenKomodoIDE code. Tcl/Tk 8.6 and 9.x are targets.
- Prioritize FreeBSD, Debian Trixie, Android and ChromeOS; also support other BSDs, Windows and macOS. Isolate OS-specific code. No mandatory Bash, Python, Node.js, Gecko, JVM or Qt runtime for the core.
- BitKeeper is primary; Git is a peer adapter. Never assume Git staging semantics apply to BitKeeper.
- Prioritize Ollama native API and llama.cpp server; separate model providers from agent adapters (ACP, Codex app-server, Claude, Vibe, MCP). Chat has no implicit workspace access. All file/command/network permissions must be enforced, not merely displayed.
- Prefer small, reviewable commits and tests. Do not claim unsupported platforms or stubbed functionality as complete. Do not disable tests to make CI pass.
- Preserve user files and existing changes. No credentials in repository or logs; no automatic cloud fallback or telemetry.
- Document decisions and limitations. Keep dependencies pinned and auditable; prefer system libraries.
