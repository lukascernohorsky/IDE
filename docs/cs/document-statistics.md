# Statistika dokumentu

V nabídce **View → Document Statistics** se zobrazí snímek aktuálně
otevřeného editoru včetně neuloženého textu a případného výběru.
Tabulka uvádí počet logických znaků Tcl, bajtů UTF-8 normalizovaného
textu, řádků, prázdných řádků (mezery a tabulátory), řádků zakončených
mezerou či tabulátorem, délku nejdelšího řádku, počet tokenů oddělených
bílými znaky a přítomnost závěrečného odřádkování. Prázdný dokument má
jeden logický řádek; závěrečný nový řádek vytváří prázdný řádek.
Počet bajtů nezahrnuje BOM ani převod konců řádků pro zápis na disk.
Znaky nejsou počítány jako grafémové clustery. Výběr se počítá přesně,
bez rozšíření na celé řádky.

Po změně textu, výběru či karty použijte **Refresh Current Editor**.
Větší texty než 262 144 znaků se neanalyzují. Funkce nemění text,
historii zpět, schránku ani soubory a nespouští AI.
