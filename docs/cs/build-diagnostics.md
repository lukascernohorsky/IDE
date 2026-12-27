# Diagnostika sestavení

V nabídce **Project → Build Diagnostics** nebo tlačítkem Diagnostics
v panelu Build Output lze otevřít seznam hlášení GCC, Clang a MSVC
z poslední spuštěné úlohy. Zpracovávají se pouze úplná běžná textová
hlášení. Uchovává se nejvýše 65 536 Tcl znaků výstupu, seznam zobrazí
nejvýše 200 hlášení. Při běhu či změně výstupu použijte Refresh.

Volbou **Open Source** se přejde na začátek příslušného logického
řádku souboru v zachyceném pracovním prostoru. Sloupec kompilátoru
slouží jako údaj, nikoli odhad pozice znaku. Relativní cesty se
vyhodnocují proti kořenu úlohy, ne proti odhadnutému vnořenému adresáři.
Neaktuální záznamy, neexistující soubory, cesty mimo projekt,
metadata, symbolické odkazy a příliš velké dosud neotevřené soubory
se odmítají. Existující upravený editor se znovu použije beze změny
textu a bez uložení. Navigátor sám nespouští příkazy, AI ani ukládání.
