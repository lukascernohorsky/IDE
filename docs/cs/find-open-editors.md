# Vyhledávání v otevřených editorech

[English](../workspace.md#find-in-open-editors) · [README](../../README.md)

**Navigate → Find in Open Editors** (Ctrl+Shift+F, na macOS Cmd+Shift+F)
vyhledává doslovné nepřekrývající se výskyty ve všech právě otevřených
editorech, včetně neuložených změn a nepojmenovaných karet. Shodná jména
souborů rozlišíte podle celé uložené cesty. Neprohledává projektové složky
ani soubory na disku. Je to samostatné okno bez možnosti nahrazování;
nemění vazbu stávajícího dialogu Find/Replace na jeho dokument.

Vyhledávání spustíte Enter v dotazu nebo tlačítkem Search. Prohledává
se nejvýše prvních 64 karet v jejich pořadí, 1 048 576 znaků na dokument,
celkem 4 194 304 znaků a nejvýše 500 výsledků. Překročení limitů a
přeskočené editory se zobrazí ve stavové zprávě. Výsledek obsahuje název
editoru, cestu (pokud je dostupná), logický řádek a sloupec od jedné a
krátký výňatek textu. Volba Match case řídí rozlišení velikosti písmen.

Pomocí šipek, Enter, dvojkliku nebo Go to Selected Match přepnete na již
otevřenou kartu a označíte odpovídající text. Fokus zůstává v seznamu
výsledků, takže můžete pokračovat dalšími výsledky. Escape nebo Close
vrátí fokus do editoru. Změna dotazu nebo volby Match case seznam vymaže.
Po změně textu, zavření nebo přejmenování karty spusťte hledání znovu:
IDE před přechodem ověří přesnou kartu, cestu, dotaz a obsah dokumentu.
Zavřenou kartu z výsledku znovu neotevře; text nemění, neukládá a
nevytváří záznamy Undo.
