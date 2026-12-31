# Vyhledání všech výskytů v otevřeném dokumentu

[English](../workspace.md#find-all-results-in-the-current-document) · [README](../../README.md)

V dialogu **Edit → Find in Current Document** zvolte **Find All Matches**.
IDE zobrazí nepřekrývající se doslovné výskyty v právě otevřeném editoru,
včetně neuložených změn, s číslem logického řádku, sloupce a krátkým
výňatkem z řádku. Volba Match case je společná s Next/Previous; hledání
neinterpretuje regulární výrazy. Číslování řádků a sloupců začíná od jedné.

Výsledky jsou záměrně omezené: dokument do 1 048 576 znaků a nejvýše
500 zobrazených výskytů. Pokud jich je více, stavová zpráva to oznámí.
Běžné Next/Previous funguje i v rozsáhlejších dokumentech. Šipky vyberou
výsledek, Enter, dvojklik nebo Go to Selected Match označí odpovídající
text v editoru. Clear Results seznam skryje. Samotné vyhledávání text
neukládá, nemění a nevytváří záznamy Undo.

Po změně dotazu nebo přepnutí Match case se výsledky vymažou. Po úpravě
dokumentu spusťte Find All znovu: před přechodem na výsledek IDE porovná
aktuální obsah se snímkem původního hledání a odmítne neplatný výsledek
či přechod do jiné karty.

Při přímém spouštění testů pomocí `make check` nebo CTest na FreeBSD je
požadován běžící kernel i userland ve verzi nejméně 15.2 (RELEASE,
STABLE, CURRENT, BETA nebo RC; výsledky se evidují podle skutečné větve).
Tato kontrola nemění samotné sestavení ani instalaci.
