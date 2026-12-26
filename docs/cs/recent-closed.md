# Nedávno zavřené soubory

[English](../workspace.md#recently-closed-files)

V nabídce **File → Reopen Last Closed File** znovu otevřete naposledy zavřený
uložený soubor. Klávesová zkratka je **Ctrl+Shift+T**, na macOS
**Cmd+Shift+T**. Nabídka **File → Recently Closed Files** nabízí až 32
různých naposledy zavřených souborů od nejnovějšího. Příkaz **Clear History**
vymaže pouze tento seznam, nikoliv soubory či otevřené karty. Historie je
dočasná, po ukončení IDE se neuchovává.

Do seznamu přibývají pouze soubory, jejichž zavření bylo skutečně dokončeno.
Zrušené zavření jedné nebo více karet nezapisuje nic. Karty bez uloženého
souboru se nezaznamenávají. U již uložených souborů se zaznamená cesta a
logická pozice kurzoru, nikoli text, historie Undo, záložky nebo zahozené
neuložené úpravy.

Opětovné otevření načte aktuální obsah souboru z disku. Kurzoru se obnoví
původní pozice, nejvýše po konec kratšího souboru. Existující otevřená karta
se pouze vybere, aniž by se změnily její neuložené úpravy nebo kurzor. Pokud
soubor zmizel, není čitelný nebo byla poslední část cesty nahrazena symbolickým odkazem, položka
zůstane pro pozdější pokus. Běžné otevření nebo úspěšné **Save As** na stejnou
cestu položku odstraní ze seznamu. Žádné automatické ukládání ani obnova
zahozených změn se neprovádí; jde o navigaci, nikoliv náhradu mechanismu
Recovery Autosave.

Aktuální stav ověření je v [přehledu vývoje](../progress.md#recently-closed-files-candidate-2026-12-26).
