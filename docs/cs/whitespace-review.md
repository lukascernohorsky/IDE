# Kontrola bílých znaků

Nabídka **View → Review Whitespace** zobrazí jednotlivá místa, kde
řádek končí mezerou či tabulátorem, kde jsou v odsazení smíšeny mezery
a tabulátory nebo kde je překročen limit délky (80/100/120/160 logických
znaků). Vychází z aktuálního textu editoru, včetně neuložených změn.
Jde o lexikální kontrolu, nikoli syntaktické chyby; např. odsazení
Makefile může být záměrné. Tabulátor je jeden znak, nikoli vizuální
počet sloupců.

Filtr typu nálezu se použije před omezením na 500 zobrazených nálezů;
celkový počet je uveden. Dokumenty nad 262 144 znaků jsou odmítnuty.
**Go**, Enter nebo dvojklik přejdou na přesnou pozici. **Navigation
Back** obnoví předchozí pozici. Po změně textu, karty či názvu souboru
použijte **Refresh Current Editor**. Funkce nemění obsah, historii
zpět, soubory ani schránku a nespouští AI.
