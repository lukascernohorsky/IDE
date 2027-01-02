# Launch profiles / Režimy spuštění

A single native IDE executable can be opened in three profiles. No option
preserves the existing full IDE, including its previous CLI behavior.

```sh
ide --mode=notepad notes.txt
ide --mode=editor main.c config.tcl
ide --mode=ide
ide
ide --mode=notepad -- -notes.txt
```

The same normal document opener is used for every profile. Multiple existing
regular files open in tabs in order; an already-open file is selected instead
of opening a second copy, and a filename beginning with a dash is accepted
after `--`. The current document format, save protection and explicit save
semantics are unchanged. `--headless --script path`, `--version` and
`--help` remain available; graphical file arguments are not accepted in
headless mode. The launch profile stays fixed for that application process. In all three graphical profiles, the chosen
Appearance palette is applied to IDE-owned dialogs and popup menus when
they are created; switching back to System restores original native
menu options on Windows/Aqua. The full IDE's ANSI terminal retains a
readable fixed-dark content surface. See the [native appearance
plan](native-appearance-plan.md) for qualification and limitations.


| Function | Notepad | Editor | IDE (default) |
| --- | --- | --- | --- |
| New/open/save/save as/save all, tabs, reopen closed files, undo/redo/clipboard, find and replace | Yes | Yes | Yes |
| UTF-8/BOM preservation, LF/CRLF/CR, word wrap, zoom, optional line numbers, document statistics | Yes | Yes | Yes |
| Syntax highlighting, indentation, document outline, bookmarks and navigation, compare and file tools | No | Yes | Yes |
| Folder browser, new files/folders, quick open, folder search and replace | No | Yes | Yes |
| Project workspace layout, VCS, forms, build/run settings, terminal and build diagnostics | No | No | Yes |
| Local AI chat | No | No | Only in AI-enabled build |

The menu, toolbar, panes and key bindings are actually selected for the
profile. The lower profiles do not load the full project-session, VCS,
designer, process/task/terminal UI, or AI runtime; their associated launch
commands are unavailable. Editor has a plain folder tree without VCS
decorations or VCS actions. Notepad does not apply programming syntax
highlighting, even when opening source files. A standard editing context
menu and direct Undo/Redo/Cut/Copy/Paste commands use the same Tk text
widget as other editing operations. This is an application UI/capability
profile, **not an execution sandbox**: explicitly running a Tcl script
still executes with the user's permissions.

Appearance, open documents, undo history, recent closed tabs and navigation
state are private to each running process. No new automatic settings or
session writes have been introduced. Full IDE workspace layouts remain
explicitly selected/created files and are not loaded or changed by the
reduced profiles. Optional recovery in each profile still requires an
explicit file chosen by the user; originals are not overwritten. Existing
AI settings are read only by the full AI-enabled IDE. The same normal save
rules apply to documents in every profile.

All three profiles offer **File > Save with Encoding**. Select UTF-8
without BOM or UTF-8 with BOM to explicitly save the current document,
or select the corresponding Save As entry to choose another file. This
changes only the UTF-8 BOM, preserving the current line ending and the
editor's exact text, cursor and selection. Existing normal Save and
Save with Line Endings retain the selected document's encoding. Cancelling
Save As, a failed write, or the existing changed-on-disk guard leaves the
document metadata and original bytes unchanged. No background conversion
or automatic save occurs; other character encodings remain unsupported.


The notepad is a first Mousepad-like profile, not full Mousepad parity:
native printing/print preview, arbitrary encoding selection and conversion,
persistent per-profile preferences and richer file-type/syntax preferences
remain future work. The current text reader supports UTF-8 with optional BOM,
and existing line-ending handling; it does not pretend to support arbitrary
encodings. Native interactive debugger integration is also not implemented
yet; the full IDE preserves the existing build/run/terminal/diagnostics
functions without inventing a debugger command.

The native entrypoint's runtime-profile Tcltest spawns all modes, checks
default compatibility, rejects invalid launch options and verifies absent
full application command families in reduced modes. The separate graphical
fixture starts each real profile with the same two ordinary command-line
files and checks profile-specific controls and actual editing/save/find/
runtime behavior. The native GUI CI executes this fixture for built and
staged executables. Headless results alone are not GUI qualification.

## Česky

Spouštění jediného programu:

- `ide --mode=notepad notes.txt`: jednoduchý poznámkový blok s kartami,
  otevřením a uložením, Undo/Redo, schránkou, hledáním a nahrazováním,
  UTF-8/BOM, konci řádků, zalamováním a změnou velikosti textu.
- `ide --mode=editor main.c`: editor souborů a zdrojového kódu se syntaxí,
  navigací, čísly řádků, odsazením, rychlým otevřením, stromem složky,
  porovnáním a nástroji pro soubory. Bez projektového buildu, terminálu,
  VCS a AI.
- `ide --mode=ide` nebo pouze `ide`: dosavadní plné prostředí, projekty,
  VCS, návrhář formulářů, build/run, terminál a diagnostika, případně AI.
  Skutečný integrovaný debugger zatím není.

Režim se určuje při spuštění, nikoliv změnou vzhledu. Soubory lze předat
v každém grafickém režimu, včetně více souborů a názvu s počáteční
pomlčkou po `--`. Nižší režimy neaktivují příkazy plné IDE, ale nejsou
bezpečnostní sandbox pro Tcl skripty. Otevřené soubory, vzhled a historie
jsou oddělené podle procesu; nižší režimy neotevírají ani nepřepisují
uložené rozložení původního IDE. Záchranný soubor je stále výslovná volba
uživatele. Běžné ukládání a ochrana souborů zůstávají stejné.

Ve všech třech režimech lze přes **File > Save with Encoding** výslovně
uložit UTF-8 bez BOM nebo s BOM; volby Save As umožní zvolit jiný soubor.
Mění se pouze BOM, nikoli konce řádků, text, kurzor či výběr. Další běžné
uložení zachová zvolenou variantu. Zrušení dialogu, chyba zápisu nebo
změna původního souboru na disku nezmění metadata otevřeného dokumentu
ani původní bajty. Nejde o automatickou konverzi ani podporu dalších
znakových kódování.


Poznámkový blok se má postupně přiblížit Mousepadu. Nativní tisk a náhled
tisku, konverze dalších kódování a trvalé preference jednotlivých profilů
zatím chybějí; podporujeme stávající UTF-8 s volitelným BOM a konce řádků.
Skutečný debugger je další vývojový cíl. Testy spouštějí všechny tři režimy
přímo z CLI; grafické testy otvírají skutečná okna, soubory a nabídky.
