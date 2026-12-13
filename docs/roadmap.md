# Roadmap
0. Foundation: C/Tcl bridge, Tk editor, tests, CI.
1. Platform feasibility: Tcl/Tk 8.6 and 9.x, FreeBSD/Linux/Windows/macOS, Android native APK prototype (NDK and supported Tk port), ChromeOS Crostini and Android runtime. Do not claim Android support from a desktop build.
2. Workspace, file tree, tabs, document model, search, syntax, safe process abstraction.
3. HTTP/JSON provider contracts; Ollama and llama.cpp streaming chat first; cloud adapters later.
4. BitKeeper CLI backend, Git alternative, status/diff/history/commit/merge with capability flags.
5. Agent permission gateway, patch review, isolated processes, bounded native agent loop, ACP/Codex/Claude/Vibe adapters and MCP.
6. Remote workspace over SSH/SFTP; remote builds, AI agents, LSP and DAP.
7. Mobile UX, packaging, security and performance tests.
8. Optional WebPreview; platform engine only, no mandatory Gecko.
