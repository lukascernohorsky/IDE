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

## Změny na disku mimo IDE

**File → Review Open File Changes** provede pouze na vyžádání přehled
prvních 64 pojmenovaných otevřených editorů. Rozlišuje shodné bajty,
změněný text, samotnou změnu BOM/konců řádků, nepodporované kódování,
chybějící či nepřístupný soubor a překročené limity. Na soubor připadá
nejvýše 1 MiB, na přehled 4 MiB včetně kontrolního bajtu očekávaného konce.
Přehled neukládá kopie souborů ani automaticky nenačítá editory.

**Compare with Current Disk** porovná zvolený soubor s aktuálním
editorem, včetně neuložených změn. Před navigací do editoru se ověří,
že se nezměnil editor ani právě porovnané bajty disku. Pokud ano,
je nutné použít Refresh. Původní porovnání s uloženým snímkem se nemění.
Čtení je synchronní a pomalý souborový systém může operaci zdržet;
kontrola metadat detekuje běžné změny během čtení, nikoli všechny souběhy.
Nejde o automatický reload, zápis ani náhradu ochrany při ukládání.

## Přímý přechod mezi změnami

**Navigate → Next Saved Change** (F4) a **Previous Saved Change**
(Shift+F4) pokaždé znovu vypočtou omezené porovnání s uloženým
snímkem právě aktivního pojmenovaného editoru. Samostatné okno není
nutné. Kurzor přejde na začátek následujícího či předchozího odlišného
rozsahu, na hranici dokumentu se směr cyklicky přetočí. Odstranění na
konci souboru ukotví kurzor na skutečném konci textu. Pokud je kurzor
už na jediném odlišném rozsahu, přesun ani záznam historie nevznikne.

Stavový řádek ukazuje pořadí rozsahu a případné přetočení nebo výslovně
označený hrubý rozsah při překročení limitu přesného porovnání.
Nezměněný, nepojmenovaný nebo příliš velký dokument se nepřesune.
Navigation Back/Forward vrátí kurzor. Snímek je zapamatovaný obsah
od posledního úspěšného otevření, uložení nebo načtení; nedochází
k novému čtení disku, změně textu, výběru, historie Undo, souborů
ani schránky. Klávesy fungují v editoru, modifikované systémové
zkratky zůstávají nativní.

## Obnovení jedné uložené změny

V okně **Compare with Saved Snapshot** vyber přesný odlišný rozsah a
stiskni **Revert Saved Change**. Po potvrzení se obnoví jen tento
rozsah z posledního zapamatovaného snímku. Ostatní neuložené změny
a obsah mimo rozsah zůstanou v editoru, na konci dokumentu se správně
zachovají skutečná logická odřádkování; nastavení kódování a konců
řádků souboru se nemění. Celá operace tvoří jeden krok Undo
v původním editoru; soubor na disku se neukládá ani nečte.

Zdrojový editor musí být aktuálně vybraný. Před potvrzením i po něm
se ověří totožnost karty, uložený snímek, aktuální text i vybraný
rozsah. Po změně zdroje nebo textu je třeba znovu provést Refresh;
při zrušení se nic nezmění. Hrubé odlišné rozsahy, porovnání s
aktuálním diskem a editor pouze pro čtení tímto způsobem obnovit nelze.
