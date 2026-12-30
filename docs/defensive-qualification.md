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
