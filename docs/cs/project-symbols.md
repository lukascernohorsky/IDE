# Symboly projektu

[English](../workspace.md#project-symbols) · [README](../../README.md)

**Navigate → Project Symbols** vytvoří výslovný lexikální seznam symbolů
běžných souborů ve zvolené projektové složce. Používá stejné rozpoznávání
funkcí C/C++, procedur Tcl/Tk a nadpisů Markdown jako Document Outline.
Řádek zobrazuje název, relativní cestu, logický řádek, druh a zdroj (saved
nebo live). Otevřený pojmenovaný editor má přednost před diskem včetně
neuložených změn. Nepojmenované karty, soubory mimo projekt, nepodporované
přípony a adresáře správy verzí se nezahrnují. Symbolické odkazy se
nenásledují. Kód se nevyhodnocuje ani nesestavuje; nejde o LSP, úplný
parser či databázi referencí nebo všech symbolů C++.

Filtr vyhledává doslovný podřetězec bez rozlišení velikosti písmen
v již vytvořených názvech, druzích, cestách nebo zdrojích (nejvýše 256
znaků na řádku). Další soubory nečte. Go, Enter nebo dvojklik přejde
na symbol; po úspěchu se seznam zavře a Navigation Back vrátí předchozí
živou pozici. Před přechodem IDE znovu ověří cestu a přesné uložené bajty
nebo totožnost živého editoru a jeho celý obsah. Nově otevřený editor
se použije pouze při shodě s ověřeným uloženým textem. Při změně zdroje
se výsledky vymažou; Refresh Project Symbols vytvoří nový seznam. Po
změně projektu okno znovu otevři. Žádné soubory se nezapisují, editor
se neukládá ani se nezahazují změny.

Limity: 5 000 procházených položek, hloubka 24, 100 pokusů o čtení
rozpoznaných souborů, společný rozpočet 2 097 152 jednotek: uložené bajty
(včetně kontrolního bajtu každého pokusu) plus živé znaky. Jednotlivý zdroj má limit 262 144
bajtů nebo živých znaků; seznam nejvýše 500 symbolů. Stav uvádí počet
zkoumaných a přeskočených souborů a dosažení limitu. Jde o výslovné
synchronní zpracování bez automatického procházení na pozadí. Ověření
souborů není atomický sandbox. Platí omezení Document Outline: složitější
syntaxe C++ nebo Tcl a netypické nadpisy se nemusí rozpoznat.
