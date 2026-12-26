# Vyhledání jednotlivých výskytů v projektu

[English](../workspace.md#find-matches-in-project) · [README](../../README.md)

**Navigate → Find Matches in Project** (Ctrl+Shift+G, na macOS Cmd+Shift+G)
zobrazí jednotlivé doslovné výskyty v právě vybrané projektové složce.
Na rozdíl od souhrnného Search and Replace je toto okno pouze pro čtení
a navigaci. U souboru otevřeného v editoru hledá v živém textu včetně
neuložených změn místo uloženého souboru. Do výsledků nepatří nepojmenované
karty ani karty mimo projekt; pro ně slouží Find in Open Editors.
Řádek zobrazuje relativní cestu, zdroj (Saved file, Live editor,
Live editor (modified)), logický řádek a sloupec od jedné a výňatek.

Enter v dotazu nebo Search spustí explicitní vyhledávání, Match case
rozlišuje velikost písmen. Platí omezení Quick Open (5 000 položek,
hloubka 24, bez následování symbolických odkazů a vynechání systémových
složek správy verzí). Obsahově se zkoumá nejvýše 200 cest a zobrazuje
nejvýše 500 nepřekrývajících se výskytů. Uložený soubor je omezen na
1 048 576 bajtů a celkový rozpočet 8 388 608 bajtů včetně kontrolního
bajtu každého čtení; živý editor na 1 048 576 znaků a celkem 4 194 304
znaků. Neplatné UTF-8, nedostupné a příliš velké položky se přeskočí.
Stavová zpráva uvádí počet zkoumaných/přeskočených souborů a dosažení
limitů.

Šipky, Enter, dvojklik či Go to Selected Match přejdou na odpovídající
text. IDE předem ověří stejnou složku a cestu, nezměněné původní bajty
uloženého souboru nebo přesný aktuální živý editor včetně obsahu. Pokud
se výsledek mezitím změnil, seznam se vymaže a je nutné hledat znovu.
Otevřené editory se nenačítají znovu, zavřené živé editory se neotevírají
a soubory se neukládají. Fokus zůstává v seznamu pro další přechody;
Escape nebo Close jej vrátí do editoru. Změna dotazu vymaže výsledky.
Žádný text se nenahrazuje, neupravuje ani nevytváří záznamy Undo.
