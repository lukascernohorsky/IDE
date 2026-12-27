# Vizuální návrhář: datový základ

[English specification](../visual-designer.md)

První část #10 je společný interní datový model GUI/TUI/webu v Tcl, načítaný skutečným IDE i v režimu headless. Podporuje stabilní identifikátory widgetů, jeden kořen, pořadí sourozenců, základní typované vlastnosti a rozvržení, pojmenované callbacky, zdroje a metadata. Operace přidání, přesunu, odstranění a úpravy vracejí novou hodnotu; neplatná změna nezmění původní model. Validace odmítá duplicity, neznámé položky, cykly, chybějící rodiče a smíchané správce geometrie v jednom GUI kontejneru. Unicode, závorky, dolar a hranaté závorky zůstávají doslovným textem. Omezení: 512 uzlů, hloubka 64, 1 MiB dokument a 4096 bajtů hodnoty.

Tento krok **není hotový vizuální editor**. Interní Tcl model je oddělený od skutečného JSON formátu. Vizuální paleta, drag & drop, skutečný náhled, undo a export jsou další etapy. Návrh nevyhodnocuje kód, nespouští ani nenačítá zdroje. Testy `tests/designer.test` běží nativním IDE přes Make, CMake i nainstalovaný program. Nové runtime závislosti nejsou potřeba.

## Skutečné ukládání a čtení .ideui (druhá část #10)

Nativní IDE má nyní explicitní modelové funkce `serialize_json`,
`parse_json`, `load_file` a `save_file`. Formát je UTF-8 JSON verze 1,
se stabilním pořadím polí a jedním widgetem na řádek. Kořen má rodiče null;
booleovské vlastnosti jsou true/false, celočíselné hodnoty jsou čísla
a text, zdroje, metadata i jména callbacků zůstávají řetězci.
Neznámé nebo duplicitní klíče a nesprávné typy jsou odmítnuty.

Stávající C parser je přeložen pod vlastním symbolem i ve variantě bez AI,
bez další závislosti. Omezení: 1 MiB UTF-8, 65 536 tokenů, 32 úrovní JSON,
512 uzlů a 64 úrovní stromu. Zápis připraví kompletní dočasný soubor
ve stejném adresáři před přejmenováním a validuje model před zápisem.
Otevření dokumentu nevyhodnotí kód ani nenačte zdroje.

Lokálně prošlo 26 kontrol návrháře v GNU/BSD Make s AI i bez AI
a v nainstalovaném IDE. Přísný CMake: 10/10 bez AI, 28/28 s AI.
Nejde o hotový vizuální editor nebo test skutečného náhledu; další jsou
plátno, inspektory, undo/redo a výstupní adaptéry.
