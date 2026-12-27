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

Pole **Filter listed results** zužuje již zobrazené výsledky doslovným
podřetězcem v cestě, zdroji, pozici či výňatku bez rozlišení velikosti
písmen (nejvýše 256 znaků na jednom řádku). Nečte soubory ani nehledá
mimo zkrácené výňatky. Vymazáním pole se obnoví původní pořadí; stav
zachová limity hledání a zobrazí počet viditelných výskytů. **Previous
Match** a **Next Match** cyklicky přecházejí mezi viditelnými řádky se
stejnou kontrolou aktuálnosti zdroje. Samotné filtrování neotevírá karty.
Nové Search filtr vymaže; změna rozsahu nebo vymazání výsledků uvolní
viditelné i skryté řádky.

## Kódování názvů souborů na Unixu

V základním prostředí C/POSIX nebo bez nastaveného jazykového prostředí
používá IDE pro názvy souborů UTF-8. Unicode název se tak nepřevede
ztrátově na jiný soubor s doslovným otazníkem. Při startu se ověří
dostupné varianty UTF-8 prostředí pomocí nativního CTYPE API. Pokud
žádná není dostupná, původní kódování Tcl se přijme jen tehdy, je-li
již UTF-8. Proměnné prostředí se obnoví před spuštěním interpretu i
podřízených procesů. Výslovně
vybrané jiné prostředí a Windows si ponechají kódování platformy Tcl.
Pro názvy v Unicode používejte UTF-8; libovolné neplatné bajty názvů
nemusí být reprezentovatelné. Pokud UTF-8 v C/POSIX nelze inicializovat,
IDE raději ukončí start s chybou.

## Omezení vyhledávání podle souborů

**Project → Search and Replace** (uložené soubory) i **Navigate → Find
Matches in Project** (uložené soubory a živé editory) mají nepovinná
pole **Include files** a **Exclude files**. Vzory odděluj středníkem,
například `*.c;*.h` a `generated/*;test_*`. Vzor s lomítkem `/`
porovnává celou cestu relativní ke kořeni projektu (i v systému
Windows), bez lomítka pouze název souboru v libovolném podadresáři.
Velikost písmen se u cest nerozlišuje bez ohledu na volbu vyhledávání
textu. `*` odpovídá libovolnému počtu znaků, u cesty i lomítkům;
`?` právě jednomu znaku. Ostatní znaky včetně hranatých závorek a
zpětných lomítek jsou doslovné. Prázdné Include znamená všechny
soubory, prázdné Exclude nic nevylučuje; vyloučení má vždy přednost.

Každé pole má limit 16 neprázdných vzorů, 160 znaků na vzor a 1024
znaků celkem; okrajové mezery se odstraní. Vzory se nikdy nepředávají
jako příkazy ani jako glob souborového systému. Neodpovídající soubory
se nečtou a nespotřebují rozpočet obsahu. Zůstávají pevné limity
procházení, omezení symbolických odkazů a vynechání adresářů správy
verzí. Stavový řádek odděluje filtrované soubory od chyb čtení.
U souhrnného Search and Replace samotných přesně 200 odpovídajících
souborů nebo 5 000 prozkoumaných položek ještě neznamená neúplný
výsledek. Příznak Limited se nastaví, až když další odpovídající soubor
nebo další procházená položka překročí příslušný limit, případně je
omezena hloubka adresářů. Další neodpovídající či filtrované soubory
se mohou zkoumat v rámci limitu; počet prozkoumaných položek nikdy
nepřesáhne 5 000. Přeskočené soubory zůstávají vykázány samostatně.
Změna pole zruší staré výsledky; stiskni Search nebo Return v poli.
Změna rozsahu během potvrzení náhrady ji zruší. Nově otevřené okno
má prázdné filtry; nastavení se neukládá na disk.
