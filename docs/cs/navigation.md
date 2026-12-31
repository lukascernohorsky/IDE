# Historie navigace v editoru

**Navigate → Navigation Back** a **Navigation Forward** umožní vrátit
se k pozici před výslovným přechodem na řádek, výsledek hledání, záložku,
blok porovnání, soubor z Quick Open nebo položku Open Editors. Při
návratu se zapamatuje aktuální kurzor, i když byl ručně přesunut.

Úspěšný nový přechod zahodí větev dopředu; neúspěšný či totožný přechod
ji nemění. Každý směr obsahuje nejvýše 64 pozic této relace. Zavření nebo
opětovné načtení editoru odstraní jeho staré pozice; Uložit jako zachová
identitu otevřeného editoru. Běžné přepínání karet a ruční pohyb kurzoru
historii nevytvářejí. **Clear Navigation History** oba směry vymaže.

Historie je pouze v paměti, neotevírá soubory a neuchovává jejich text,
výběry ani záznamy undo. Návrat nemění obsah dokumentu ani výběr.

[English guide](../workspace.md#navigation-back-and-forward)


## Zavření uložených nepřipnutých karet

File → Close Saved Unpinned Tabs nebo stejný příkaz v kontextové nabídce
karty zavře pouze pojmenované nepřipnuté karty, které nejsou upravené
a jejichž aktuální text odpovídá zapamatovanému uloženému obsahu.
Připnuté, rozpracované i nepojmenované karty (včetně prázdných) zůstávají
otevřené. Příkaz nic nečte ani nezapisuje na disk a nevyžaduje potvrzení
uložení nebo zahození změn; nekontroluje aktuální stav souboru na disku.
Zavřené pojmenované karty se zapisují do historie nedávno zavřených souborů;
opětovné otevření načte aktuální obsah z disku. Po zavření všech karet vznikne
běžná prázdná karta.

[English guide](../workspace.md#close-saved-unpinned-tabs)

## Rychlé otevření souboru

Navigate → Quick Open (Ctrl+P nebo Cmd+P) řadí přesnou relativní
cestu a přesný název před začátkem a částí názvu, následované shodami
pouze v cestě. Nerozlišuje velikost písmen ani nevyhodnocuje vzory.
Refresh znovu načte seznam a zachová vybraný soubor, pokud je stále
viditelný; po jeho odstranění vybere první výsledek. Změna dotazu
vybere první výsledek podle nového pořadí. Původní omezení načítání
a kontrola při otevření souboru zůstávají.

[English guide](../workspace.md#quick-open)
