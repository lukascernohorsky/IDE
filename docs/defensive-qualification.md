# Defensive qualification (Linux)

The separate manual **Linux defensive qualification** workflow supplements,
not replaces, the normal CI matrix. It uses two fresh AI-disabled CMake
builds and never contacts a real model provider.

1. GCC produces per-function stack-usage reports for production sources
   at Release optimization, with stack protector and fortified libc
   checks enabled. The initial per-frame budget is 32 KiB. Missing,
   empty, invalid or unbounded reports fail rather than disappearing from
   the inventory. This is a per-function estimate, not proof of total
   recursive or thread stack usage. Review the report before changing a
   budget; investigate growing frames instead of automatically raising it.
   At the current exact stable source, local GCC Release compilation
   recorded 29 production frames; the largest was 18,608 bytes.
2. A separate native build enables AddressSanitizer, UndefinedBehaviorSanitizer,
   leak detection, fail-fast error reporting and frame pointers. Run the
   existing ordinary headless and native GUI tests with private fixtures.
   A leak or sanitizer failure must be investigated, not suppressed.
3. The CI retains the stack report and CTest evidence. An absent sanitizer
   runtime, unexecuted tests or skipped optional prerequisites is not a pass.

The local ASan/UBSan executable built successfully, but LeakSanitizer
was blocked by the local environment and the complete instrumented run
is not qualified. The manual hosted lane retains leak detection.

The original desktop checks and platform qualifications remain mandatory.
The first lane does not qualify AI-enabled builds, external libai, other
operating systems, a production service or a public release. The other
components must independently qualify their instrumented builds before
joint AI-enabled testing.

**Česky:** Samostatné ručně spouštěné CI doplňuje běžné testy pro Linux bez
AI. První sestavení měří velikost rámců zásobníku (výchozí limit 32 KiB),
druhé provádí běžné testy s ASan, UBSan a kontrolou úniků paměti. Chybějící
či neomezené výstupy nebo nálezy znamenají neúspěch, nikoli výjimku. Limit
jednoho rámce nedokazuje bezpečnost celé rekurze nebo zásobníku vlákna.
Stávající platformní testy zůstávají povinné.

Follow-up: the 16 KiB process-poll scratch buffer now belongs to the existing
interpreter-owned process pool. The same bounded native reads are copied
into independent Tcl bytearrays before the command returns. This avoids
per-poll allocation and does not change process limits or permissions.
Actual local fortified GCC Release compilation still reports 29 production
frames: the process bridge command fell from 18,608 to 2,224 bytes, and the
largest remaining frame is 4,704 bytes. The native process suite passed
12/12 including multi-chunk 40 KiB output, independent concurrent child
exit statuses and retained earlier bytearray contents. The normal local
AI-off CTest suite passed 12/12; optional BitKeeper-dependent cases and
hosted sanitizer/GUI qualification remain separately tracked.

**Česky:** Vyrovnávací paměť čtení procesu je nyní součástí existujícího
objektu interpretu. Rámec příkazu klesl z 18 608 na 2 224 B, největší
zbývající produkční rámec má 4 704 B. Běžné limity, výstup a oprávnění
se nemění; 12/12 testů procesu prošlo včetně nezávislého zachování dat
z více bloků a současného běhu dvou lokálních procesů.

The explicitly selected test ref
`tests/ide-native-qualification-defensive-20261231` runs this initial
instrumented lane before the workflow reaches the default branch. The
existing Native make matrix on that ref also qualifies AI-enabled builds
with exact candidate libai #117
`edc407412f21973e9b158b499519dc36e7456bed6a9049c41794d846e0a5372e`.
This is a candidate pin, not a stable release claim. Normal draft pushes,
macOS and stable refs do not trigger this defensive workflow.

First hosted result: Native make #377 passed all five jobs and the
instrumented CTest stage passed all 12 suites. The GUI stage accidentally
ran `gui-exit.test` through the IDE even though that test is a Tclsh driver
which launches child Tclsh scripts. Both child exit codes were usage errors
(2). LeakSanitizer also reported 30,845 bytes in 1,081 allocations through
Tk/Fontconfig. Invoke the driver with Tclsh as in `ci/run.tcl`, and allow
successful GUI test scripts to return after destroying the last window;
failed tests raise an error so the native main routine also returns nonzero
through its ordinary interpreter deletion and Tcl finalization path. The
exit-status regression now checks the successful return as well as failure.
Run all four GUI entries even if one fails, retain each transcript, and
fail the job if any command fails (including the sanitizer exit status).
No sanitizer reporting or leak detection is disabled. Hosted GUI verification
is still required; dependency lifetime leaks may remain.

**Česky:** Běžné CI #377 prošlo 5/5, instrumentované headless testy 12/12.
Test ukončení GUI byl omylem spuštěn přes IDE namísto Tclsh. Po opravě
se úspěšný GUI test vrací do nativního ukončení interpretu, neúspěšný vrací
chybu. LeakSanitizer zůstává zapnutý; odstranění hlášených úniků Tk/Fontconfig
musí potvrdit další skutečný GUI běh.

Second hosted result: all five native CI #379 jobs succeeded. Instrumented
headless CTest passed 12/12, the Tclsh GUI exit driver 1/1, GUI events 232/232,
designer 38/38 and GUI VCS 6/6 executed (6 optional prerequisites skipped).
The three actual GUI processes nevertheless each reported exactly 30,845
bytes in 1,081 allocations through Tk/Fontconfig after normal cleanup.
This repeated stack pattern suggests a toolkit lifetime issue; it does not
establish that IDE has no leaks. The standalone `tk_lifetime_baseline.c`
control links only the same Tcl/Tk dependencies, not IDE code. An explicit
Linux-only diagnostic workflow runs independent headless, bare Tk, and
ordinary widget/font cases under ASan/UBSan/LSan with normal destroy,
interpreter deletion and Tcl finalization. Each completion marker and exit
status is retained. The control is not a suppression or acceptance waiver:
any failure makes its job fail, and the original full IDE defensive lane
remains mandatory. The ordinary local control built and returned success
headless; actual GUI and instrumented execution require the hosted runner.

**Česky:** Všechny funkční testy druhého instrumentovaného běhu prošly
(6 volitelných případů VCS přeskočeno). Tři GUI procesy po standardním
ukončení stále hlásí shodný nález Tk/Fontconfig. Samostatný malý program
bez kódu IDE porovnává obyčejný Tcl, Tk a běžné widgety/fonty; uchová
výsledky i návratové kódy. Nejde o výjimku z kvalifikace a detekce úniků
zůstává zapnutá.

Independent baseline #1 on Ubuntu 24.04 (Tcl/Tk 8.6.14, Fontconfig
2.15.0, Xft 2.3.6) completed headless and bare Tk with exit 0. The ordinary
widget/font case reached the after-finalization marker, then LeakSanitizer
reported 24,664 bytes in 843 allocations, with allocation stacks through
Tk/Xft/Fontconfig even though this executable links no IDE code. That
establishes a dependency-side component of the original report, but not
that all 30,845 bytes from the IDE are the same allocations.

The next diagnostic adds a **separate** standalone executable, with a
build-only Fontconfig development package, to test the library's documented
[`FcFini`](https://fontconfig.pages.freedesktop.org/fontconfig/fontconfig-devel/)
finalization API after the standalone process has destroyed its Tk windows,
deleted its interpreter and finalized Tcl. Retain the original three
unmodified controls and record the extra mode's before/after markers and
actual exit status. This is an experiment on a disposable process; a failure
or assertion is evidence, not something to hide. Do not call this cleanup
API from production IDE without establishing that every participating
library has released its references. No runtime dependency or release
qualification rule is changed; leak detection remains active.

**Česky:** Samostatné Tk s widgety na Ubuntu 24.04 vykázalo 24 664 B v 843
alokacích i bez kódu IDE. Další izolovaný test porovná zdokumentované
ukončení Fontconfig až po ukončení Tcl/Tk. Nemění běžný program, nezavádí
povinnou runtime závislost a nezakazuje hlášení úniků.

Independent baseline #2 confirmed that `FcFini` returns after normal Tcl/Tk
finalization but only reduces the standalone widget report from 24,664 B
in 843 allocations to 24,324 B in 840 allocations. Remaining direct
allocations include the `FcFontRenderPrepare` → `Tk_AllocFontFromObj`
path. This is not a suitable production cleanup fix.

The third independent diagnostic compares the same ordinary controls
against the installed Tcl/Tk 8.6 and the Tcl/Tk 9.0.3 revisions already
pinned by VCS qualification. In separate processes the cycle controls
create, display, measure fonts, destroy the same five ordinary widgets
and drain pending events 1, 16 or 64 times before destroying the root and
finalizing the interpreter. Compare final LeakSanitizer counts for the
same cycle operation to distinguish growth from a fixed shutdown cost.
A flat final count is not proof of zero peak memory growth, and a passing
standalone control cannot qualify the complete IDE. Record actual linked
toolkit versions, each completion marker and exit status; all controls
retain ASan/UBSan/LSan and nonzero outcomes remain failures. No changes
to production IDE or release acceptance.

**Česky:** Ukončení Fontconfig snížilo samostatný nález jen o 340 B a
nebylo přidáno do IDE. Další samostatné porovnání používá Tcl/Tk 8.6 a
stejné připnuté Tcl/Tk 9.0.3 jako stávající kvalifikace VCS. Běžné widgety
se vytvoří a zničí v jednom interpretu 1, 16 nebo 64krát, zpracují se
čekající události a až poté se ukončí celý proces. Porovnají se skutečné
hlášené alokace, verze knihoven, dokončení cyklů a návratové kódy.
Detekce úniků zůstává zapnutá; ani čistý samostatný test nenahrazuje
plnou kvalifikaci IDE.

Baseline #3 completed all widget cycle markers on both actual linked
toolkits. The final LeakSanitizer reports for 1, 16 and 64 cycles were
identical for each toolkit: 24,664 bytes in 843 allocations on 8.6.14,
and 320 bytes in 3 allocations on 9.0.3. On 9.0.3 the same 320-byte
report also occurs with bare Tk, via Fontconfig/Expat initialization;
headless Tcl has exit 0. No accumulating final leak was observed in
this particular widget workload. This does not establish zero peak
memory growth or prove that IDE's own allocations are all released.

The follow-on explicit test ref runs actual IDE (AI disabled) with the
same pinned Tcl/Tk 9.0.3 and ASan/UBSan/LSan options as the existing
8.6 IDE lane, including the complete registered native CTest suite and
the GUI exit, events, designer and VCS entries. Retain independent
exit codes and logs even when one entry fails. Verify exact toolkit
linkage and version. This is supplementary Linux qualification;
the 8.6 defensive lane and release criteria remain unchanged.

**Česky:** Samostatné běhy po 1, 16 i 64 cyklech vykázaly shodný
konečný únik 24 664 B na 8.6.14 a 320 B na 9.0.3. U Tk 9 se stejných
320 B objevilo již při pouhé inicializaci Tk. Další izolovaný
instrumentovaný běh ověří skutečné IDE s Tk 9. Zůstává povinná
i původní kvalifikace Tk 8.6, bez vypínání detekce úniků.

The actual IDE Tcl/Tk 9 comparison #1 passed 11 of 12 registered CTest
entries and all assertions in the three native GUI suites (232/232
events, 38/38 designer, 6/6 executed GUI VCS with 6 optional skips).
Each GUI process reported 320 bytes in 3 allocations, matching the
independent Tk 9 control. This is not a clean sanitizer result.
The sole native regression was process-12: the ordinary child
output fixture returned exit 1 instead of 0, and the required chunk
count and exact 40 KiB payload were absent. The fixture still requested
the removed Tcl 9 `-encoding binary` alias
([TIP 699](https://core.tcl-lang.org/tips/doc/main/tip/699.md)).
Use binary translation alone, preserving the original payload and
every native assertion. No production process code or sanitizer
options have changed. The full targeted comparison must confirm the fix.

**Česky:** Běh skutečného IDE s Tk 9 vykázal pouze 320 B/3 alokace
v každém GUI procesu; funkční GUI kontroly prošly. Selhal jediný
nativní test process-12, jehož pomocný skript stále používal v Tcl 9
odstraněné kódování `binary`. Nastavení binárního překladu stačí v
obou řadách; původní kontrola přesných 40 KiB a všechny ostatní
asserty zůstávají beze změny. Instrumentovaná kvalifikace zůstává
neúspěšná, dokud skutečně neprojde.

The second actual IDE Tk 9 comparison passed all 12 CTest entries,
including the corrected process fixture, and every executed GUI
assertion. Each GUI process still reports the same 320-byte,
three-allocation Fontconfig shutdown finding. The job still fails
with leak detection enabled.

The remaining independent diagnostic compares ordinary Fontconfig
initialization and its documented finalization without linking Tcl,
Tk or IDE; it also checks bare Tk and ordinary widgets with the same
pinned Tk 9, invoking FcFini only after the standalone process has
destroyed the root, deleted the interpreter and finalized Tcl. All
four actual exit statuses, completion/cleanup markers, toolkit
linkages and sanitizer output remain visible. A clean disposable
control cannot establish ownership in a production application or
justify adopting global cleanup there. Both native IDE defensive
lanes and the no-suppression rule are unchanged.

**Česky:** Druhé skutečné CI s Tk 9 potvrdilo opravu procesního testu
(12/12 CTest); všechny provedené GUI kontroly prošly. Zůstal shodný
nález 320 B/3 alokace. Poslední samostatné porovnání ověří samotný
Fontconfig a Tk 9 s dokumentovaným ukončením Fontconfig až na konci
nezávislého procesu. Nejde o novou produkční závislost či odstranění
kontrol paměti.

The separate Fontconfig/Tk9 diagnostic (run 52945525844) completed all
four modes. Plain Fontconfig 2.15 initialization alone reported 320 B
in three allocations, without Tcl/Tk or IDE. Ordinary Fontconfig
initialization followed by `FcFini()`, and pinned Tk 9.0.3 bare and
widget runs followed by `FcFini()` after the standard Tcl/Tk teardown,
all exited 0 with both cleanup markers. The pure initialization mode
exited 1, so that diagnostic correctly failed overall.

A separate, explicitly selected Linux AI-off IDE qualification uses a
test-only linker wrapper to call the real IDE main and require one actual
Tcl_Finalize before calling FcFini after successful return from the three
named GUI fixtures. The existing ordinary executable, headless tests,
ASan/UBSan/LSan options, and Tk 8.6 qualification remain unchanged. The
private comparison is not a distributable variant: it does not establish
safe global Fontconfig shutdown for extensions, AI-enabled builds or all
production platforms. No leak suppression is introduced.

**Česky:** Samostatný Fontconfig 2.15 bez IDE či Tcl/Tk vykázal přesně
320 B ve třech alokacích. S `FcFini()` prošel čistě, stejně jako dvě
zkoušky Tcl/Tk 9.0.3. Následující izolovaný běh ověří skutečné ukončení
IDE s testovacím obalem a stejným nastavením sanitizérů, nikoli novou
produkční závislost. Běžné sestavení ani povinné kontroly nemění.


### Actual IDE Tcl/Tk 9 finalization comparison #3

[Run 52954373948](https://github.com/lukascernohorsky/IDE/actions/runs/52954373948)
completed successfully on Linux with the exact pinned Tcl/Tk 9.0.3,
AI disabled and the explicit test-only finalization wrapper. CTest
passed 12/12; GUI exit 1/1; GUI events 232/232; designer UI 38/38;
GUI VCS 6/6 executed with six optional skips. All five command exit
statuses are zero. Each of the three named GUI processes displayed
exactly one before/after FcFini marker and exited with leak detection
enabled, without a reported ASan, UBSan or LSan error. The corresponding
unwrapped comparison #2 had the same functional results but failed
with 320 bytes in three allocations per GUI process.

This closes the narrow Linux AI-off shutdown experiment, not the
production qualification. The other required Tcl/Tk 8.6 defensive
lane still has its reported allocation findings. Keep the unwrapped
ordinary executable and its tests unchanged; do not treat the
diagnostic as permission to finalize a shared library globally in
production or to suppress findings. Separate AI-enabled and other
platforms require their own qualification.

**Česky:** Třetí cílený běh skutečného IDE s Tcl/Tk 9.0.3 na Linuxu
(bez AI) prošel: CTest 12/12, GUI 232/232, designer 38/38, GUI VCS
6/6 provedených a šest volitelných přeskočených. Všechny návratové
kódy byly nulové; tři GUI procesy mají po jednom páru značek
ukončení Fontconfig a žádný hlášený nález ASan/UBSan/LSan.
Jde pouze o experimentální testovací sestavení. Původní povinná
kvalifikace Tk 8.6 zůstává neúspěšná a produkční ukončování
Fontconfig se tímto nemění.

The next Native make candidate combines Quick Open ranking (#181) with
the exact qualified libai #118 SDK:
`8bb5a4c44005720d4872d210a0c3a549f3d91899199c7d9d30f677b616e9c18f`
(tree `ea70c6de82bd78a4f8dc44b97e90d328b5da5eec5d9a0144fbd85a4e2e33983e`).
The SDK passed all four qualification jobs; Agent #148 on the same SDK
passed all five, including FreeBSD 15.2-RELEASE. IDE's Native make
qualification remains independent; the pinned Tk9 lifetime diagnostic
is not a production Tk8.6 leak qualification.

**Česky:** Kandidát #181 využívá přesně kvalifikovanou libai #118 (4/4)
stejně jako Agent #148 (5/5, včetně FreeBSD 15.2-RELEASE). Nové
ověření Native make pro IDE zůstává samostatné. Diagnostika Tk9
neprokazuje čistou produkční konfiguraci Tk8.6.
