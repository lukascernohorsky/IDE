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
