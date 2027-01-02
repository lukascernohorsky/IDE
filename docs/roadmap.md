# Roadmap

Release targets, not promised dates. The [coordinated stable development snapshot](progress.md#coordinated-stable-development-baseline-2026-12-30) is a qualified baseline, not a release or completion of all roadmap stages. A stage is complete only after its acceptance tests pass. See [progress](progress.md) for actual verification and [issues](https://github.com/lukascernohorsky/IDE/issues) for detailed tasks.

| Target | Scope | Status | Issues |
| --- | --- | --- | --- |
| 0.1 | Foundation: C/Tcl/Tk, editor prototype, CI; FreeBSD, Linux, Windows, macOS, Android native APK and ChromeOS feasibility | In progress; Debian, macOS, FreeBSD and Windows core/GUI tests passed; NetBSD core/GUI tests passed; OpenBSD core/GUI tests passed | [#1](https://github.com/lukascernohorsky/IDE/issues/1), [#2](https://github.com/lukascernohorsky/IDE/issues/2), [#3](https://github.com/lukascernohorsky/IDE/issues/3) |
| 0.2 | Workspace, file tree, tabs, document model, search, syntax, safe process abstraction | In progress; C01–C10 integrated with native process management and basic PTY/ConPTY, stable desktop baseline verified on 11 hosted jobs, including workspace and native GUI regressions | [#4](https://github.com/lukascernohorsky/IDE/issues/4) |
| 0.3 | HTTP/JSON, Ollama and llama.cpp streaming chat; BitKeeper primary and Git alternative, capability-aware status/diff/history/commit/merge | In progress; local AI chat and provider selection implemented through optional standalone libai; candidate Linux Native Make AI-on fixtures verified. Actual provider acceptance and non-Linux AI-on qualification outstanding; local Git/BitKeeper status, history, diff and confirmed commits plus Git staging, revision graph, changesets, branches, blame and manual text conflict resolution integrated in the stable development baseline, including explicit completion of existing conventional two-parent merges; full native backend qualification and remote operations outstanding | [#5](https://github.com/lukascernohorsky/IDE/issues/5), [#6](https://github.com/lukascernohorsky/IDE/issues/6) |
| 0.4 | Cloud adapters, agent permission gateway, patch review, bounded internal agent, ACP/Codex/Claude/Vibe/Goose and MCP | Planned | [#7](https://github.com/lukascernohorsky/IDE/issues/7) |
| 0.5 | SSH/SFTP remote workspace, build/test tasks, terminal, remote agents, LSP and DAP | Planned | [#8](https://github.com/lukascernohorsky/IDE/issues/8) |
| 0.6 | Visual interface designer: shared model and drag/drop editor, Tcl/Tk GUI, C/ncurses TUI, HTML/CSS/JS web output | Model, hierarchy editor, JSON, native Tk snapshot and standalone GUI export; initial fixed-cell TUI snapshot and interactive C export candidate; initial semantic responsive HTML/CSS export and source review, browser preview pending | [#10](https://github.com/lukascernohorsky/IDE/issues/10), [#11](https://github.com/lukascernohorsky/IDE/issues/11), [#12](https://github.com/lukascernohorsky/IDE/issues/12), [#13](https://github.com/lukascernohorsky/IDE/issues/13) |
| 1.0 | Mobile UX, cross-platform packaging, security/performance, optional platform WebPreview, documentation | Planned | [#9](https://github.com/lukascernohorsky/IDE/issues/9) |

## Joint native appearance programme (UI-N01–UI-N09)

The approved [native appearance plan](native-appearance-plan.md) applies to all IDE launch profiles and is coordinated with Agent. Prioritize UI-N09 (system cursor theme and size on first main/dialog window map), then the shared, independently shipped appearance package and remaining adaptive appearance work. Qualification is per exact platform, toolkit and candidate; no new mandatory runtime dependency and no libai GUI dependency. The UI-N03 contrast slice covers IDE-owned syntax and selection colors; exact native GUI platform qualification remains required, and full native accessibility preference integration is outstanding. The next candidate initializes IDE-owned dialog, Text and menu appearance at creation and preserves native menu defaults and terminal content colors; exact hosted GUI qualification remains required.

## Release gates

Development CI uses Debian, FreeBSD, NetBSD, OpenBSD and Windows; macOS runs independently. FreeBSD test qualification requires 15.2 or newer (kernel and userland, RELEASE with patch levels, STABLE, CURRENT or numbered BETA/RC), never an older or malformed version; the stable baseline and exact PR #125 candidate passed native FreeBSD 15.2 testing; later revisions require their own qualification. Infrastructure-only macOS cancellations do not block development or count as success. Actual macOS failures require investigation. All declared release platforms must pass on the exact release SHA.

- 0.1: actual tested desktop foundation with Tcl/Tk 8.6 and 9.x, early Android/ChromeOS feasibility evidence; document unsupported platforms.
- 0.2: reliable multi-document project editing; regression tests for safe saving and process boundaries.
- 0.3: provider protocol and streaming tests; real BitKeeper/Git integration fixtures. Chat does not implicitly expose source code.
- 0.4: enforced permissions, isolation, audit, cancellation, diff review and no automatic cloud fallback.
- 0.5: tested remote development and language/debug protocols.
- 0.6: visually create, save, reopen, preview and deterministically generate standalone GUI, TUI and web applications; verify native GUI, terminal PTY and browser behavior. See [specification](visual-designer.md).
- 1.0: verified release builds for declared target platforms including Android and both ChromeOS variants, package and security verification, user documentation. WebPreview is optional; no mandatory Gecko.

No dates are assigned until there is sufficient implementation evidence. Milestone grouping is described by [milestones.json](milestones.json).

## Historical approved implementation stages (2026-12-15)

IDE-05 (#5): B15 shared llama-server request serialization; B16 bounded JSON reply and SSE framing; B17 model listing and provider adapter; B18 explicit provider/model selection and GUI settings; B19 bounded context/token accounting (distinguish estimates from provider measurements); B20 security audit and actual provider validation when available. No implicit workspace access, external tool execution or cloud fallback.

IDE-04 (#4): C01 document tabs; C02 file tree; C03 projects/workspace; C04 syntax highlighting; C05 project search/replace; C06 session recovery and safe autosave; C07 portable process abstraction; C08 build/run tasks; C09 terminal; C10 integration/regression tests. Complete this before granting agents access to workspace.

Then IDE-06 (#6): BitKeeper primary, Git peer backend, capability-aware status/diff/history/commit/branch/merge. Then IDE-07 (#7): explicit permissions, audit and review gateway, agent adapters. Keep Android/ChromeOS feasibility and subsequent milestones in scope.

Separate CI-only optimization: measure dependency setup and evaluate verified FreeBSD package caching/prepared VM options without weakening tests or release gates. Do not mix with functional stages.

Explicit local VCS marker inspection remains available. The separate Version Control panel implements local Git and BitKeeper status, history, revision comparisons and confirmed commit workflow; BitKeeper uses native GUI first, Git has original BitKeeper-style graphical tools and explicit completion of existing conventional two-parent merges. See [VCS guide](vcs.md). Full native backend qualification (explicit prerequisites skipped in Windows/BSD and BitKeeper-only cases in Linux/macOS), unsupported merge shapes and separately authorized remote operations remain outstanding.
