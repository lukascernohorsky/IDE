# Porovnání dokumentu s uloženým snímkem

Zvol **File → Compare with Saved Snapshot** v pojmenovaném editoru.
V samostatném okně pouze pro čtení se nalevo zobrazí poslední znění
zapamatované při úspěšném otevření, uložení nebo načtení souboru, napravo
aktuální obsah editoru včetně neuložených změn.

Nejde o nové čtení disku. Pokud jiný program soubor přepsal nebo
odstranil, uložený snímek se tím nezmění. Ochrana proti přepsání
externě změněného souboru a postup Reload from Disk zůstávají beze změny.

- V seznamu vyber změněný rozsah logických řádků; obě verze se
  zvýrazní a posunou na příslušné místo. Zobrazené zalomení řádků
  výsledek neovlivní.
- **Go to Change**, Enter nebo dvojklik přejde na odpovídající řádek
  aktuálního editoru. Při odstranění posledních řádků se kurzor přesune
  nejvýše na skutečný konec dokumentu.
- Před přechodem se ověří totožnost editoru, poslední uložený snímek
  a přesný aktuální text. Pokud se text mezitím změnil, starý výsledek
  se zruší. Stiskni **Refresh**.
- Úspěšné uložení nebo načtení z disku zruší staré porovnání;
  zavření zdrojového editoru nebo okna uvolní zapamatovaný obsah.
  Nové vyvolání příkazu z jiného uloženého editoru výslovně změní zdroj.

Porovnání zachovává velikost písmen, mezery, tabulátory, Unicode a zápis
čísel. U každé verze je vidět kódování a BOM, formát konců řádků i
přítomnost koncového odřádkování. Limit každé verze činí 1 MiB v UTF-8
a 10 000 logických řádků. Přesné porovnání nejprve vynechá shodný
začátek a konec a použije nejvýše 100 000 buněk porovnávací matice.
Při překročení limitu se zobrazí výslovně označený **hrubý odlišný
rozsah** bez tvrzení, že každý řádek uvnitř je změněný.

Nic se automaticky nemění, neukládá, nečte z disku ani nespouští.
Nejde o porovnání revizí BitKeeperu/Gitu nebo aplikaci záplat.

[Anglická dokumentace](../workspace.md#compare-with-saved-snapshot)
