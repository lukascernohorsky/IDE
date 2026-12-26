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
