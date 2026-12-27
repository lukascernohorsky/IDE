# Vizuální návrhář: datový základ

[English specification](../visual-designer.md)

První část #10 je společný interní datový model GUI/TUI/webu v Tcl, načítaný skutečným IDE i v režimu headless. Podporuje stabilní identifikátory widgetů, jeden kořen, pořadí sourozenců, základní typované vlastnosti a rozvržení, pojmenované callbacky, zdroje a metadata. Operace přidání, přesunu, odstranění a úpravy vracejí novou hodnotu; neplatná změna nezmění původní model. Validace odmítá duplicity, neznámé položky, cykly, chybějící rodiče a smíchané správce geometrie v jednom GUI kontejneru. Unicode, závorky, dolar a hranaté závorky zůstávají doslovným textem. Omezení: 512 uzlů, hloubka 64, 1 MiB dokument a 4096 bajtů hodnoty.

Tento krok **není hotový vizuální editor**. Interní Tcl seznamy se neukládají jako `.ideui`; požadovaný neexekuovatelný JSON dokument, jeho čtení/zápis, vizuální paleta, drag & drop, skutečný náhled, undo a export jsou další etapy. Návrh nevyhodnocuje kód, nespouští ani nenačítá zdroje. Testy `tests/designer.test` běží nativním IDE přes Make, CMake i nainstalovaný program. Nové runtime závislosti nejsou potřeba.
