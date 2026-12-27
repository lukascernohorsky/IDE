# Rozložení pracovního prostoru (pouze metadata)

**Project → Save Workspace Layout** vytvoří nový výslovně vybraný soubor
`.idesession`. Uloží pořadí otevřených pojmenovaných souborů aktuálního
projektu, logickou pozici kurzoru, připnutí karty a aktivní kartu.
Neukládá obsah editoru, neuložené změny, schránku, historii ani absolutní
cestu projektu. Nepojmenované karty, soubory mimo projekt, nedostupné a
nepravidelné soubory se přeskočí. Stavový řádek uvádí počty. Existující
soubor se nepřepíše, zvolte nový název. Pro obnovu rozepsaného obsahu
použijte samostatnou funkci Recovery.

**Project → Open Workspace Layout** načte a ověří datový soubor a po
potvrzení otevře soubory v právě vybrané složce projektu. Relativní
cesty umožňují přesun projektu. Cesty mimo projekt, administrativní
adresáře správy verzí a symbolické odkazy jsou odmítnuty. Pokud se
soubor rozložení nebo projekt během potvrzení změní, akce se zruší.
Otevřené editory (včetně neuložených změn) si ponechají text, kurzor
a připnutí. Nové karty načtou současná uložená data, obnoví připnutí
a nastaví kurzor na platnou pozici. Aktivuje se uložená dostupná karta,
jinak zůstane předchozí aktivní editor. Žádné karty se nezavírají
ani se nepřepisují zdrojové soubory. Stav uvádí otevřené, znovu použité
a přeskočené soubory.

Formát je verzovaný seznam dat Tcl, nikoli spustitelný skript. Limit
je 64 souborů, 25 komponent a 4096 bajtů UTF-8 na cestu, 64 KiB metadat,
1 MiB na čtený soubor a celkem 8 MiB skutečného čtení včetně kontrolních
bajtů. Nedostupné, neplatné a příliš velké položky se přeskočí.
Kontroly souborového systému jsou optimistické, ne atomický zámek
ani sandbox. Automatické načítání ani průběžné obnovování se nepřidává.

[English workspace documentation](../workspace.md#workspace-layout-metadata-only)
