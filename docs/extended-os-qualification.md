# Extended IDE OS qualification (opt-in)

The ordinary Build and test, Native make, macOS and defensive workflows
remain unchanged. The new `Extended OS qualification` workflow is deliberate:
only a manual dispatch or a push to the explicit group refs starts it:

- `tests/ide-extended-os-qualification-unix-*`: 8 Linux/BSD jobs.
- `tests/ide-extended-os-qualification-desktop-*`: 2 macOS/Windows jobs.
- `tests/ide-extended-os-qualification-all-*`: all 10 jobs.

Manual dispatch uses the same three groups (default `unix`). The final
summary requires success for each selected job aggregate and skipped for
each unselected aggregate; the two existing matrix aggregates always select
both members together. Only `all` may produce `IDE_FULL_PLATFORM_QUALIFIED`. Draft PRs and
normal branches do not start a second complete matrix. The macOS job shares
the existing `ide-macos-arm64` concurrency group.

| Host | Tcl/Tk | Compiler/build tools |
| --- | --- | --- |
| Ubuntu 24.04 | 8.6 | GCC / GNU make; Clang / BSD make (two Linux jobs) |
| Ubuntu 24.04 | 9.0.3 | pinned Tcl/Tk source, native make/CMake |
| Debian 13 (trixie container) | 8.6 | native GNU make/CMake |
| FreeBSD 15.2 (actual VM) | 8.6 and 9.x (two jobs) | system C compiler, native BSD make/CMake |
| NetBSD 11.1 (actual VM) | 8.6 | pkgsrc, native BSD make/CMake |
| OpenBSD 8.0 (actual VM) | 8.6 | system tools, native BSD make/CMake |
| macOS hosted runner | 9 | Homebrew, native make/CMake |
| Windows 2025 | installed UCRT64 8 or 9 major, recorded | native UCRT64 GCC, make and CMake/Ninja |

Ten qualifying jobs, each executing both AI-off and AI-on builds in
independent native and CMake build outputs. Linux BSD make is a build-tool
portability check, not an actual BSD host. The actual FreeBSD 15.2 workflow
does not represent a test of STABLE/CURRENT/BETA/RC. Those versions remain
eligible through the existing native version gate; earlier and malformed
kernel/userland versions are still rejected.

Each job checks the exact standalone libai source commit and tree, executes
the existing libai native Make validation and staged SDK install on Unix,
and native UCRT CMake/Ninja/CTest SDK validation and installation on Windows.
Both stage the exact same archive/header prefix and its installed artifacts
are checked before use. The IDE then uses that
SDK for the AI-on paths. Debian's container provenance reads use only
per-command Git trust for the two exact checkout paths, never a global or
wildcard exception; the pinned commit/tree checks remain required.
The IDE's native `configure.tcl` is exercised
without substituting hardcoded Tcl/Tk native flags. The existing
`ci/run.tcl --require-gui` entrypoint runs the full native tests and real
Tk window event, designer, VCS and provider-independent AI fixtures; large
100 MiB document tests are enabled. CMake runs its full CTest suite and
staged installation separately for both profiles. GUI smoke, events,
designer and VCS fixtures run on both CMake-built and installed binaries;
the real launch-profile harness checks all three modes in both binary
locations. The native cursor GUI fixture is explicitly run in notepad,
editor and IDE modes at each location, with AI both disabled and enabled.
Installed CMake binaries also execute the headless launch-profile and
cursor contract tests in addition to the existing core and designer
tests. The native CI entry point retains its built/staged profile and
cursor fixtures. AI-on runs the local mock HTTP GUI fixture. Existing optional BitKeeper
fixture constraints remain visible, rather than being silently reclassified
as passed. No provider or external model is needed.

An additional actual-runtime fixture checks and prints the embedded Tcl and
Tk versions, actual host OS/machine architecture, executable path and actual
compiled AI profile for each native and CMake build and staged installation.
The expected host OS and interpreter major are checked before compilation.
Compiler versions and build commands are recorded. Each command must exit
successfully before the final `IDE_EXTENDED_OS_QUALIFIED` marker. The workflow
requires a real graphical environment; it never converts missing graphics
into a success. VM output is retained in the Actions step log and hosted
runner output is also uploaded as an artifact when available.

The matrix plan test verifies both AI profiles, distinct build/install paths,
actual GUI fixture commands, Windows suffixes, the same SDK prefix and
fail-closed wrong-host/wrong-Tcl controls. Local Tcl 8.6 plan tests and modeled
runtime-receipt checks were run before publishing this draft. Actual remote
matrix results are still pending; nothing here claims a previously untested
platform has passed. Fedora/Alpine are candidates for the next distribution
expansion once their actual supported Tcl/Tk package and GUI environment have
been established. The existing sanitizer and VCS tests remain required.

## Česky

Rozšířený běh spouštějte vědomě po kvalifikaci závislostí (libai → Agent →
IDE). Nemění běžné CI ani stable. Skupiny unix (8 úloh), desktop (2 úlohy)
a all (10 úloh) se ověřují jednotlivě; pouze úplný běh smí zaznamenat
full-platform úspěch a každý vybraný job musí projít. Nevybrané úlohy musí
být skutečně přeskočeny. Obsahuje 10 úloh, skutečné Ubuntu
24.04, Debian 13, FreeBSD 15.2, NetBSD 11.1, OpenBSD 8.0, macOS a Windows
UCRT64. Na Ubuntu jsou navíc GCC/GNU make a Clang/BSD make; BSD make na
Linuxu není test BSD operačního systému. Tcl/Tk 8.6 a 9 testujeme výslovně
mimo jiné ve FreeBSD a Ubuntu. Jedna úloha provede oba režimy AI zapnuto
a vypnuto, nativní make, samostatný CMake, plné nativní a CTest testy,
instalaci do oddělené cesty, skutečné grafické testy a lokální mock AI.
Testujeme i 100MiB dokumenty. Sestavené i instalované CMake binárky
spouštějí skutečné tři režimy IDE a grafický test nativního kurzoru
samostatně v notepad/editor/ide, s AI zapnutou i vypnutou. Instalované
CMake binárky navíc ověřují nativní kurzor a profily v headless režimu;
běžné nativní testy zůstávají beze změny. Každý skutečný binární výstup ověřuje verze
Tcl/Tk a režim AI; zaznamená se OS, architektura a překladač. Chybějící GUI
ani chybný režim není úspěch. Existující volitelné testy BitKeeperu zůstávají
případně vykázány jako přeskočené. Nevyžaduje se skutečný poskytovatel AI.
Výsledek FreeBSD RELEASE není důkaz kvalifikace STABLE/CURRENT/BETA/RC.

Před zveřejněním draftu proběhlo sedm lokálních Tcl testů plánu, čtyři
modelové kontroly výpisu reálného runtime a kontrola YAML/shell syntaxe.
Skutečný rozšířený běh čeká na koordinaci; neprohlašujeme ho za hotový.

Doplněné lokální kontroly: stejný prefix SDK pro Unix Make i Windows
CMake/Ninja, odmítnutí chybějících artefaktů SDK, výběr skupin a odmítnutí
72 neplatných výsledkových kombinací včetně neúplného all běhu. Skutečné
hostované výsledky zůstávají neověřené.

FreeBSD's prior `tcl90`/`tk90` names failed during Agent Unix CI #1 package
installation. The official FreeBSD ports
[rename](https://cgit.freebsd.org/ports/commit/Mk?id=441bc7f0904b21b777c7a8815a10476b5faaa71d)
now supplies Tcl/Tk 9.x through `lang/tcl` and `x11-toolkits/tk`.
The FreeBSD Tcl 8.6 lane retains its existing layout. The Tcl 9 lane uses
[pkg query](https://man.freebsd.org/cgi/man.cgi?query=pkg-query) to find
unique real files owned by these installed package origins: the interpreter,
Tcl/Tk config scripts, their declared libraries and headers. It checks the
actual interpreter minor against both configs; missing, ambiguous or mismatched
paths fail. CMake receives these real paths while the ordinary native build
still uses its own configure detection. This is a prerequisite correction,
not a claim that the IDE FreeBSD Tcl9 lane has passed.

Česky: FreeBSD Tcl/Tk 9 po přejmenování portů hledá skutečnou verzi a
jednoznačné soubory v nainstalovaných balících, nikoli pevné cesty 9.0.
Tcl/Tk 8.6 zůstává beze změny. GUI a oba AI profily nejsou oslabeny;
nový IDE běh čeká na skutečnou kvalifikaci.

The combined develop integration adds plan assertions for the four real
launch-profile GUI harness invocations, twelve cursor GUI invocations
(three modes × two AI configurations × built/installed CMake executables)
and four installed headless profile/cursor contract invocations. These are
planned real GUI tests, not evidence that the remote matrix has completed.

## Coordinated SDK revision

CI #6 used standalone libai `48cbe2cbbd5e03b51e60c4b0b9681646933ede6572966855c847998097dddb80` (tree
`7f50e25a38d26213249ebf90b71cdb27936eeb9781ce1e4cf481152327cd8d2b`) for both the ordinary Native make workflow and the extended
matrix at that time. Exact SDK qualification was recorded by
[desktop CI #6](https://github.com/lukascernohorsky/libai/actions/runs/53039031609)
and [Unix CI #7](https://github.com/lukascernohorsky/libai/actions/runs/53046008816),
covering two desktop and five Unix platform jobs. Linux prerequisite packages
now explicitly include the comparison and archive tools needed by the SDK.
The IDE does not build an Agent binary in these jobs: Agent qualification
against the exact same SDK remains a coordinated prerequisite, not a second
runtime dependency or an implicit Agent pin. Select the IDE qualification
only after the required Agent result has succeeded; this proposed SDK update
alone is not IDE qualification.

Česky: Oba běhy IDE používají přesný kvalifikovaný libai commit a strom
uvedený výše; dvě desktopové a pět unixových úloh SDK prošly. Linuxové
závislosti výslovně instalují porovnávací nástroje. Agent se do IDE
nepřipojuje jako automatická runtime závislost. Rozšířenou kvalifikaci IDE
spouštějte až po ověření všech požadovaných úloh Agenta se stejným SDK.

## First matrix run follow-up

The first actual extended run on 3a8411dc recorded a common designer fixture
failure on Debian 13, FreeBSD 15.2 (8.6 and 9.1) and OpenBSD 8.0: the
standalone export tests looked only for an unversioned `tclsh`, despite
the lanes already successfully running versioned Tcl/Tk. All three native
export fixtures still execute a separate plain Tcl process. CI now passes
the actual selected interpreter path and the fixture validates its Tcl
major/minor before use. Manual fixture runs also discover versioned shell
names. Missing or incompatible interpreters fail; no assertion is waived.

The BSD guests had no Git in PATH, so their Git VCS tests were skipped
(including the otherwise successful NetBSD lane). Install Git as a test
prerequisite in each BSD guest and enforce the existing mandatory Git
and SHA-256 support guard in every extended lane. Optional BitKeeper
fixtures remain separately reported. These repairs require new hosted
qualification; they do not retroactively qualify the first run.

Česky: První běh odhalil chybějící neversionované jméno Tcl shellu na
Debianu, obou FreeBSD variantách a OpenBSD. Testy nadále spouštějí samostatný
skutečný Tcl shell odpovídající verzi daného běhu a při nenalezení selžou.
V BSD VM chyběl Git, takže i jinak zelený NetBSD přeskočil Git VCS testy.
Git je nyní testovací předpoklad všech rozšířených úloh včetně podpory
SHA-256, nikoliv nová povinná runtime závislost. BitKeeper zůstává volitelný.
Opravy teprve vyžadují nový skutečný kvalifikační běh.

## macOS GUI VCS isolation

The second extended run (868fa4b) completed nine platform lanes, but its
macOS job was cancelled after the CMake AI-off build's GUI events passed
233/233. The next GUI VCS invocation produced no result; the native AI-off
GUI VCS invocation earlier in that same job had passed six Git fixtures
with six optional BitKeeper skips. The exact blocking operation is not
known from that log. The Tcl event-loop watchdog alone cannot interrupt
a blocked native call or synchronous subprocess.

The macOS extended lane now runs the same complete twelve GUI VCS fixtures
as isolated CTest processes with unique working directories, an external
180-second timeout per case, and explicit test start/pass/skip diagnostics.
The selector validates the complete named-case inventory, rejects unknown
or duplicated cases, and only permits an explicit skip for optional
BitKeeper fixtures. The existing required Git guard stays enabled.
Native Make's extended invocation and both CMake-built and staged
executables use this mechanism for AI-off and AI-on. Other operating
systems retain their existing GUI VCS invocation. CMake/CTest is already
a qualification dependency, not an IDE runtime requirement. This is
test isolation and diagnostic hardening, not proof of a fixed macOS defect:
the real macOS runner must qualify the resulting candidate.

Česky: Druhý běh prošel na devíti úlohách, macOS byl přerušen po
233/233 GUI events a bez výsledku následující GUI VCS úlohy. Přesná
blokující operace není z logu známá. Na macOS se proto spustí všech
dvanáct stejných GUI VCS případů samostatně přes CTest s vlastním
pracovním adresářem, vnějším limitem 180 sekund a jmenovitým výpisem.
Povinné Git testy a volitelný stav BitKeeperu zůstávají zachovány;
ostatní operační systémy si ponechají stávající volání GUI testů.
Skutečný opravený macOS běh musí teprve projít.

## macOS native headless VCS isolation

The fourth extended qualification (7ba45179) completed eight platform
lanes. On macOS all AI-off native and CMake headless and GUI VCS cases
completed; the AI-on native Make invocation reached the headless VCS
suite but produced no result before the job was cancelled. The log does
not identify a particular operation or establish a production root cause.
The test's synchronous launch and coroutine callback are distinct
possible blocking points: its normal VCS deadline begins after launch
returns.

The explicit extended macOS Make check now uses the same external
180-second per-case CTest deadline as its already-split CMake headless VCS
suite. All 32 named cases run on the actual native Make-built IDE
executable, in separate processes and unique working directories; the
rest of make check remains intact. CTest validates its inventory, detects
failed or timed-out cases and reports optional BitKeeper skips explicitly.
When Git qualification is required, a skipped required VCS case is an
error. The selected fixtures log operation start, launch-return and
completion receipts without logging command arguments or source content.
The aggregate headless suite also reports case names and fails on
background callback errors.

The ordinary Make check and all other platform invocations retain their
aggregate suite. This diagnostic isolation does not claim that a native
macOS process-launch defect has been repaired. Actual hosted
qualification of every selected fixture remains required.

Česky: Čtvrtá kvalifikace se na macOS zastavila až v nativním headless
VCS testu s AI zapnutou. Všech 32 případů se proto ve výslovném macOS
extended Make běhu spouští samostatně nad skutečnou nativní binárkou,
se stávajícím 180sekundovým vnějším limitem, bez vynechání povinných Git
testů. Ostatní make check testy zůstávají. Při zablokování bude vidět
jméno případu i fáze VCS operace; timeout není úspěch a skutečnou příčinu
nelze bez nového běhu potvrdit.

## macOS launch-boundary stack diagnostic

In extended CI #6 (10b8e441), the isolated native AI-on macOS
`vcs-git-4` case timed out at its second prepare operation, before the
launch-return receipt. The first prepare, commit, file rename and status
had completed. The worker starts by rediscovering the repository and
validating Git configuration; the first native Git subprocess starts
before the VCS coroutine yields and arms its command deadline. The log
therefore narrows the stall to the pre-yield launch path but cannot yet
identify a production root cause.

Selected VCS fixtures trace only the entry/return of the real native
start, release and stop commands, without logging commands' arguments
or results. For the previously affected native extended macOS case only,
an independent wrapper samples the still-running IDE and its immediate
children after 30 seconds, checking actual parent ownership before
sampling. Native test status remains authoritative, and the existing
external 180-second CTest failure deadline is unchanged. The sampler
is diagnostic only; the actual assertion inventory is unchanged, and
ordinary production process behavior is not modified.

Česky: CI #6 izolovalo zablokování před návratem druhé operace prepare.
Nová diagnostika zaznamená vstup a návrat skutečného nativního procesu;
na macOS po 30 sekundách ve stejném případu pořídí stack vlastního
testového procesu a jeho přímých potomků. Nejde o nový timeout ani
změnu produkčního kódu. Stávající 180sekundový CTest limit a všechny
povinné testy zůstávají.

## Earlier coordinated SDK candidate (CI #8 and #15)

The earlier complete IDE qualification pinned standalone libai `bd4a5cddbe056a9a0e861521ce474560739206f80d9d4cc6dae9b7ad2118ca5e`
(tree `1478a940f191ecc3ee01aaa71ba5747c631215900d78d47aaab7a8ec1b00b222`) in both Native make and the extended OS workflow.
[libai CI #8](https://github.com/lukascernohorsky/libai/actions/runs/53130258877)
passed all seven native platforms. [Agent CI #15](https://github.com/lukascernohorsky/agent/actions/runs/53132544961)
passed all seven against that same SDK. That advanced the tested coordinated SDK candidate; no Agent binary or GUI
dependency was introduced in libai. This is a historical dependency receipt,
not qualification of the current IDE candidate.

Česky: předchozí kandidát CI IDE používal stejnou přesnou revizi libai jako
úspěšné CI #8 knihovny a CI #15 Agenta. Jde o historické výsledky,
nikoli kvalifikaci nynějšího kandidáta.

### Full HD GUI profile regression

The virtual X11 displays used by the native and extended profile launchers
are explicitly configured for 1920 × 1080. The BSD extended lanes use the
same resolution for their manually started Xvfb servers. The profile
fixture checks the actual screen size; the required Full HD runs fail
if the requested resolution is not supplied by the display. Each launched
notepad, editor and full IDE profile tests 900 × 600 → 1600 × 900 → 900 ×
600 window resizing, mapped editor geometry, unchanged tabs/document,
insertion point, selection and modified state. Built and staged binaries
are covered by the existing profile launch matrix. On native displays
with smaller logical dimensions the Full HD-specific case is explicitly
skipped, and the screen size is reported in the test log; other profile
tests still run. No runtime GUI dependency is added.

## Current coordinated SDK receipt

The existing Native Make and extended OS workflows pin standalone libai
commit `72da4b01101a926e5b22ab673a3a88a12b38eff75c14a3f008a02436fa9a3d39`
and tree `785fb1a2915b0b1231b715986b99efc4200e61f90f63c4f8c6830275e4fbe08c`.
[libai extended CI #10](https://github.com/lukascernohorsky/libai/actions/runs/53191277136)
passed all seven native platforms and its selected-scope summary.
[Agent extended CI #29](https://github.com/lukascernohorsky/agent/actions/runs/53221230499)
passed all seven native platforms and its qualification summary for exact
commit `511560f33bb44346566e87c084b0c2aaef20b7dfbbe8cb11572eba3d58e33db3`
and tree `96b836070a503cc1b8abb37e030c95cd96b5883f9fa6be740c55fcda2bb7e7e5`
against that same SDK. The actual Windows job reports GUI 150/150 and
text 169/169, including the expanded long-draft paging regression.
These are dependency qualification receipts only, not IDE results. IDE
uses the verified libai source pin directly; it does not fetch or link an
Agent executable. The combined IDE appearance and Full HD profile candidate
still requires its own full platform matrix. Stable tags are unchanged.

**CZ:** Rozšířené CI #10 libai a #29 Agenta prošlo na všech sedmi nativních
platformách i v souhrnné kontrole. Windows Agent ověřil 150/150 GUI a
169/169 textových testů. IDE používá stejnou přesnou revizi libai; Agent
není novou povinnou build ani runtime závislostí. Úplná kvalifikace IDE
včetně Full HD a všech tří režimů musí teprve proběhnout. Dosavadní
stabilní tagy se nemění.

### Full HD qualification follow-up (IDE CI #9)

[IDE extended CI #9](https://github.com/lukascernohorsky/IDE/actions/runs/53222039134)
recorded actual 1920 × 1080 X11 displays and the expected 900 × 600,
1600 × 900, 900 × 600 client geometries in all three modes on the
Linux Tk 8.6.16/9.0.3 and FreeBSD Tk 9.1.0 lanes. The existing GUI event
suite then failed its early new-document keyboard shortcut (232/233
passed), so this is not complete IDE qualification. The shortcut fixture
previously attempted to force focus before settling pending notebook
remapping and did not verify its actual keyboard recipient. The revised
fixture settles that work, requires a viewable editor and positively
asserts focus before generating the same real Ctrl/Cmd+N key event.
The exactly-one-new-tab assertion and the Full HD display/layout tests
remain unchanged. The next actual GUI CI must confirm the repair.

**CZ:** CI #9 skutečně změřilo 1920 × 1080 a změny velikosti oken ve
všech třech režimech. Starší test klávesové zkratky založení dokumentu
selhal, proto není celý kandidát kvalifikován. Test nyní před skutečnou
klávesovou událostí ověří viditelný editor a jeho fokus; počet nových
záložek i rozlišení zůstávají beze změny. Opravu musí potvrdit CI.
