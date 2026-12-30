# Vizuální návrhář: datový základ

[English specification](../visual-designer.md)

První část #10 je společný interní datový model GUI/TUI/webu v Tcl, načítaný skutečným IDE i v režimu headless. Podporuje stabilní identifikátory widgetů, jeden kořen, pořadí sourozenců, základní typované vlastnosti a rozvržení, pojmenované callbacky, zdroje a metadata. Operace přidání, přesunu, odstranění a úpravy vracejí novou hodnotu; neplatná změna nezmění původní model. Validace odmítá duplicity, neznámé položky, cykly, chybějící rodiče a smíchané správce geometrie v jednom GUI kontejneru. Unicode, závorky, dolar a hranaté závorky zůstávají doslovným textem. Omezení: 512 uzlů, hloubka 64, 1 MiB dokument a 4096 bajtů hodnoty.

Tento krok **není hotový vizuální editor**. Interní Tcl model je oddělený od skutečného JSON formátu. Vizuální paleta, drag & drop, skutečný náhled, undo a export jsou další etapy. Návrh nevyhodnocuje kód, nespouští ani nenačítá zdroje. Testy `tests/designer.test` běží nativním IDE přes Make, CMake i nainstalovaný program. Nové runtime závislosti nejsou potřeba.

## Skutečné ukládání a čtení .ideui (druhá část #10)

Nativní IDE má nyní explicitní modelové funkce `serialize_json`,
`parse_json`, `load_file` a `save_file`. Formát je UTF-8 JSON verze 1,
se stabilním pořadím polí a jedním widgetem na řádek. Kořen má rodiče null;
booleovské vlastnosti jsou true/false, celočíselné hodnoty jsou čísla
a text, zdroje, metadata i jména callbacků zůstávají řetězci.
Neznámé nebo duplicitní klíče a nesprávné typy jsou odmítnuty.

Stávající C parser je přeložen pod vlastním symbolem i ve variantě bez AI,
bez další závislosti. Omezení: 1 MiB UTF-8, 65 536 tokenů, 32 úrovní JSON,
512 uzlů a 64 úrovní stromu. Zápis připraví kompletní dočasný soubor
ve stejném adresáři před přejmenováním a validuje model před zápisem.
Otevření dokumentu nevyhodnotí kód ani nenačte zdroje.

Lokálně prošlo 26 kontrol návrháře v GNU/BSD Make s AI i bez AI
a v nainstalovaném IDE. Přísný CMake: 10/10 bez AI, 28/28 s AI.
Nejde o hotový vizuální editor nebo test skutečného náhledu; další jsou
plátno, inspektory, undo/redo a výstupní adaptéry.

## Interaktivní strom a inspektor (třetí část #10)

V nabídce **File → New Form → GUI, TUI nebo Web** založíte návrh;
**File → Open Form** otevře existující `.ideui`. Samostatné okno Tk
zobrazuje strom stabilních identifikátorů a typů. Vyberte rodiče,
zadejte typ, jedinečný identifikátor a případně pořadí sourozence;
tlačítka umožňují přidání, přesun a odstranění podstromu.
Inspektor upravuje vlastnosti, rozvržení, události a metadata doslovně
a změnu uloží do modelu až **Apply**, položku odstraní **Remove field**. Neplatná úprava nemění model
ani historii. Zavření, nahrazení návrhu či ukončení IDE s neuloženými
změnami vyžaduje potvrzení.

Undo/Redo uchovávají nejvýše 32 validovaných stavů. Save kontroluje
přesné původní bajty a neuloží změnu do externě upraveného nebo
odstraněného souboru; Save As vyžaduje nový název. Zápis připraví
dočasný soubor před přejmenováním. Otevření návrhu nespouští žádný
kód ani nenačítá zdroje. Plátno drag & drop, skutečné náhledy a výstup
pro jednotlivé cíle zatím nejsou hotové.

## Nativní náhled Tk (#11)

V návrhu GUI zvolte **Preview**. Samostatné okno vykreslí ověřený snímek
modelu skutečnými ovládacími prvky Tk/ttk. Nespouští události, nenačítá
zdroje ani nezapisuje změny do modelu. Úpravy vstupů a stav ovládacích prvků
jsou pouze v náhledu; změna modelu, undo/redo, otevření nebo zavření návrhu
náhled zneplatní. Tato část popisuje GUI; počáteční náhled TUI je popsaný níže. Web zatím náhled nemá.

Podporovány jsou vnořené kontejnery, notebook a panedwindow s potomky typu
frame a omezená podmnožina grid, svislého pack a place. Skryté kontejnery
nevykreslí potomky. Nepodporované vlastnosti se v modelu zachovají a náhled
zobrazí jejich počet. Limit náhledu je 128 prvků, s omezenými rozměry a
souřadnicemi; větší návrhy zůstávají editovatelné. Export zdrojového kódu,
propojení událostí a další adaptéry teprve přijdou.

## Samostatný export Tcl/Tk (#11)

V návrhu GUI použijte **Export Tcl/Tk** a vyberte soubor `.tcl`.
Výstup obsahuje stejný nativní renderer jako náhled a ověřený plán
jako ASCII kódovaná UTF-8 data. Český text zůstane přesný i na systému
s jiným výchozím kódováním; výrazy Tcl se nevyhodnocují. Události,
metadata a zdroje se nespouštějí ani nenačítají.

    tclsh form.tcl

Vlastní logiku udržujte v odděleném souboru. Příkaz `source` pouze
definuje vytvořené rozhraní; `::ide_generated_form::build .` jej
výslovně sestaví a vrátí slovník stabilních ID a cest widgetů, na které
můžete připojit vlastní callbacky. Otevření návrhu ani samotný export
v IDE vygenerovaný program nespustí.

Opakovaný identický export soubor nepřepisuje. V aktuální relaci lze
regenerovat předchozí výstup pouze pokud se jeho uložené bajty nezměnily.
Cizí, ručně upravený nebo neznámý soubor se odmítne; exportujte do nového
souboru. Doprovodná ručně psaná logika zůstává mimo výstup. Jde o
omezený nativní GUI adaptér; drag/drop, další adaptéry a přímé mapování
událostí z modelu zůstávají dalšími etapami.

## Terminálový náhled a samostatný export C (#12)

### Výběrové seznamy GUI a TUI

V inspektoru vyberte pole **properties**, klíč `items` a zadejte
doslovný Tcl seznam, například `Alfa {Beta dva} Gama`. Vlastnost
`value` určuje počáteční vybraný popisek (např. `Beta dva`); prázdná
hodnota vybere první položku. Seznam se nikdy nevyhodnocuje jako
Tcl skript. Obsahuje 1–32 různých neprázdných jednořádkových popisků
do 120 znaků; platí také limit bajtů modelu. Počáteční hodnota musí
být jednou z položek. GUI využívá nativní Tk listbox a neměnitelný
combobox v náhledu i samostatném exportu. Bez vlastnosti `items` se
zachovává původní chování s jedinou hodnotou.

### Tabulky GUI a TUI

Přidejte prvek GUI `treeview` nebo TUI `table`. V inspektoru v poli
`properties` nejprve nastavte `columns`, např. `{Název položky} Kusy`,
poté `rows` jako doslovný seznam řádků, např. `{Čaj 2} {{Kávová zrna} 1}`.
Povolených je 1–8 různých neprázdných záhlaví a nejvýše 32 řádků;
každý má právě tolik buněk, kolik je sloupců. Limit záhlaví je 80 znaků
a buňky 120 znaků. Prázdné buňky jsou povoleny, řídicí znaky nikoli.
Platí i limit bajtů modelu. Text se nikdy nevyhodnocuje.

Nativní Tk náhled i export obsahují skutečnou tabulku se záhlavím
a hodnotami. Výběr je místní. Kliknutí na záhlaví povoleného sloupce
řadí přirozeně vzestupně, sestupně a poté obnoví původní pořadí.
Šipka označuje směr; jiný sloupec začíná vzestupně. Shodné hodnoty
zachovávají původní pořadí a vybraný řádek si ponechá stejné ID.
Řazení mění pouze otevřený náhled či běžící aplikaci, nikoli návrh
ani exportovaný zdroj. Zakázaná tabulka výběr ani řazení neumožňuje.
TUI vykreslí statický nadpis, zarovnané záhlaví, oddělovač a řádky.
Výchozí výška je počet datových řádků plus tři, příliš úzký či nízký
prostor se odmítne. Pro TUI platí původní omezení jednobuněčných znaků.
Editace řádků, řazení a rolování tabulky v TUI a vlastní události
zůstávají plánované. Bez záhlaví a řádků zůstane původní zástupný prvek.

V **File → New Form → TUI** nastavte kořenové `width` a `height`
(výchozí 80×24, také 120×40, vlastní rozměry 20–200 sloupců × 5–80 řádků).
**Preview** zobrazí neměnnou matici znakových buněk. Pozice
`x`/`column`, `y`/`row` (nemíchat ekvivalenty), rozměry a okraje
`padx`/`pady` se zadávají v inspektoru; děti leží uvnitř rámu panelu.
Bez pozice se prvky řadí svisle. Překryvy sourozenců a přesahy se odmítají.
Ořez popisku je v náhledu oznámen a před exportem je nutné zvětšit pole.

**Export C/ncurses** vytvoří samostatný program v C17. Pro
sestavení použijte systémové vývojové knihovny ncursesw:

```sh
cc -std=c17 $(pkg-config --cflags ncursesw) form.c -o form \
  $(pkg-config --libs ncursesw)
./form
./form --dump
```

Při nedostatečné velikosti terminálu se zobrazí upozornění; změna velikosti
obnoví scénu včetně upravených hodnot. Tab a Shift+Tab přepínají mezi
viditelnými povolenými ovládacími prvky v pořadí návrhu. Mezerník nebo
Enter mění zaškrtávací volbu nebo vybere jednu radiovolbu společného
rodiče. TUI seznam s `items` má výchozí výšku jednoho řádku nadpisu
plus jednoho řádku na položku. Menší `height` (nejméně dva řádky)
vytvoří rolovací výřez s viditelnou počáteční volbou. Aktuální volbu
značí `>`; šipky nahoru/dolů mění výběr bez přetáčení a podle potřeby
posouvají výřez. Zakázané seznamy se přeskakují, volba a výřez zůstávají
při změně velikosti i fokusu. Všechny položky včetně skrytých musí
vyhovovat šířce a podporovaným znakům. Statické tabulky jsou dostupné; interaktivní tabulky a menu zůstávají plánované. Pole přijímá tisknutelný ASCII text a předem složená latinská
písmena (včetně české diakritiky) do dostupné šířky a Backspace
maže poslední znak. Je-li zadán pouze placeholder, slouží jako počáteční
zobrazený text. Tlačítka mají fokus, ale nespouštějí žádné akce.
Escape ukončí program s obnovou terminálu; q/Q funguje mimo textové pole
nebo při upozornění na malý terminál. Stav je pouze v běžícím programu,
návrh a zdrojové soubory se nemění.
Export nepřepisuje cizí soubory ani ručně upravený kód a nespouští callbacky
či zdroje z modelu. Před spuštěním širokoznakového ncursesw na Unixu
program ověří, že každý znak zabírá v aktuálním locale právě jednu buňku.
Pro český text použijte vhodné UTF-8 locale. Omezený rozsah latinky
U+00C0–U+017F vylučuje násobení a dělení, kombinované znaky, CJK,
emoji a řídicí znaky. Příkaz `--dump` vypisuje deterministický UTF-8 text
i v locale C. Unicode v samotném modelu zůstává zachován.
Pokročilé prvky, editace, obecná šířka Unicode, barvy,
adaptivní rozvržení a kvalifikace dalších terminálových backendů zůstávají
otevřené. IDE samo novou závislost na ncursesw nemá.

## Počáteční webový export HTML/CSS (#13)

V **File → New Form → Web** lze vytvořit sémantickou hierarchii stránky
a formuláře. **Review HTML** zobrazí pouze čitelný neměnný zdrojový kód,
nikoli náhled v prohlížeči. **Export HTML** vytváří jeden samostatný
soubor UTF‑8 .html s vloženým CSS, bez závislosti na IDE či frameworku.
Změna návrhu zneplatní otevřený náhled zdroje.

Podporovány jsou sémantické prvky stránky, nadpisy, text, seznamy a
tabulky, vstupní pole a tlačítka. Popisek může přes vlastnost name
odkazovat na stabilní ID sourozeneckého vstupního pole. Neplatné
vnoření tabulky, seznamu nebo formuláře se odmítne. Obrázek je zatím
pouze popsaný zástupný prvek, odkaz nemá cíl. Metadata kořene
language nastavují jazyk dokumentu, např. cs-CZ. Skryté
podstromy se nevypisují a zakázané ovládací prvky zůstávají zakázané.

U kontejneru nastavte layout.manager na flow, flex nebo
grid. Flex se zalamuje, Grid automaticky přizpůsobí počet sloupců
a při malé šířce přejde na jeden sloupec. Rozměry a okraje jsou
omezené; nepodporované atributy zůstanou v návrhu a jejich počet
je oznámen. Návrhový text se bezpečně převádí na literální HTML data.
Žádný JavaScript, vzdálené zdroje, odesílání formuláře ani callbacky
se nevykonávají. Ručně psanou logiku udržujte odděleně: cizí či
změněný výstup se automaticky nepřepisuje.

Skutečné vykreslení v prohlížeči, klávesnicová přístupnost při různých
šířkách, editor stylů, import HTML, lokální zdroje, JavaScript a drag/drop
zůstávají dalšími etapami. #13 se zatím neuzavírá.

### Typované sémantické webové ovládací prvky

U prvku `input` nastavte `inputtype` na `text` (výchozí), `search`,
`email`, `tel`, `url`, `checkbox` nebo `radio` (viz skupiny níže).
Výchozí textové pole zůstává
nezměněné. Jde o nativní prvky HTML, nikoli náhražku v Tk.
`value` a `placeholder` jsou doslovné řetězce; checkbox a radio místo
placeholderu přijímají logické `checked` (0 nebo 1); checkbox bez
`value` má hodnotu `on`. `required` (0 nebo 1) platí pro input, textarea a select;
`readonly` pouze pro textová pole a textarea. Obě vlastnosti nemohou
být současně zapnuté. `enabled=0` zakáže nativní prvek včetně zděděného
stavu rodiče. Typy soubor, skrytý prvek, obrázek, tlačítko a odeslání
nejsou povolené.

Prvek `select` používá `items`: doslovný seznam 1–32 jedinečných
neprázdných jednořádkových popisků o maximálně 120 znacích, např.
`Praha {Brno okolí}`. Shodné `value` vybere jednu položku, bez hodnoty
nebo s prázdnou hodnotou se vybere první položka. Popisek je zároveň
escapovanou hodnotou položky. Seznam musí být doplněn před exportem.
Vlastnost `name` prvku `label` odkazuje na ID sourozeneckého select,
input či textarea; viditelný popisek nesmí odkazovat na skrytý prvek.
Bez viditelného neprázdného popisku vznikne přístupný název podle
textu, titulu, jména nebo ID. Obsah a atributy se exportují pouze jako
escapovaná data se stávající omezující CSP, bez akcí formuláře,
navigace, skriptů, zdrojů či odesílání do sítě. Review HTML zobrazuje
pouze zdroj a export je samostatný soubor UTF-8; skutečné vykreslení a
nativní validace v prohlížeči zatím nejsou kvalifikovány.

### Nativní webové skupiny a rozměry textové plochy

`fieldset` je sémantická skupina HTML. Volitelný textový prvek
`legend` musí být jejím prvním přímým potomkem a nemá další potomky.
Bez viditelného neprázdného legendu má skupina přístupný název podle
`title` nebo ID. Zakázaný fieldset má nativní příznak disabled a stav
se dědí na vykreslené ovládací prvky. Fieldset podporuje rozvržení flow,
flex a grid; skutečné rozvržení v prohlížeči zatím není ověřeno.
Vnořené formuláře zůstávají zakázané.

Pro `input` s `inputtype=radio` nastavte neprázdné doslovné `name` a
`value`, volitelně logické `checked` a `required`. Stejné jméno u stejného
formuláře tvoří jednu nativní skupinu HTML, i mezi různými fieldsety či
kontejnery. Mimo formulář sdílejí stejné názvy společnou skupinu bez
vlastníka. Opakovaná hodnota, více výchozích voleb ve skupině nebo
individuálně skrytá zvolená radiovolba se odmítnou. Skrytý předek
skryje celý podstrom; ověřují se všichni členové skupiny. Samostatné
formuláře mohou mít stejné názvy i hodnoty nezávisle. Není zapotřebí
skript ani callback. U textarea lze volitelně nastavit `textrows` (1–40)
a `textcolumns` (1–120), což vytvoří nativní atributy rows a cols.
Dosavadní výchozí hodnoty i víceřádkový doslovný text zůstávají zachovány.
Export stále neobsahuje akci formuláře, externí zdroj, skript ani síťový
přenos.

### Adaptivní mřížka nativního GUI

V inspektoru layoutu GUI lze nastavit nezávislé celočíselné hodnoty
`rowweight` a `columnweight` (0–100) a `sticky` (kombinace n, s, e, w,
nebo prázdná pro vycentrování). Výslovná váha přebíjí starší zkratku
`weight` na dané ose, včetně nuly. Zkratka nadále nastavuje obě osy.
Prvek přes více řádků/sloupců přispívá do každé obsazené části; použije
se nejvyšší požadovaná váha viditelných prvků nezávisle na pořadí.
Skryté prvky prostor nepožadují. Váhy jsou lokální pro kontejner.
Ostatní správci geometrie zachovávají stávající chování. Pro roztažitelný
editor použijte sticky=nsew a kladné váhy, pro pevnou lištu rowweight=0.
Náhled i samostatný Tcl/Tk export používají stejný renderer; změna
velikosti okna nemění model.

### Nativní posuvníky GUI

U posuvníku lze nastavit volitelné vlastnosti `orientation` na
`vertical` (výchozí) či `horizontal` a `scrolltarget` na stabilní ID
sourozeneckého prvku. Text, listbox, treeview a canvas podporují obě osy;
entry pouze vodorovnou. Vodorovná vazba vypne zalamování textu, aby bylo
možné posouvat dlouhé řádky. Na každé ose cíle smí být jeden viditelný
posuvník. Chybějící, nevhodný, nesourozenecký nebo skrytý cíl viditelného
posuvníku náhled/export odmítne. Po přesunu či smazání cíle posuvník
přepojte nebo odstraňte. Canvas potřebuje neprázdnou oblast scrollregion.
Nepřipojený posuvník zachovává původní svislou orientaci bez příkazu;
staré vlastnosti name a value se neinterpretují novým způsobem.
Náhled i samostatný Tcl/Tk export používají tytéž obousměrné nativní
vazby bez vyhodnocování uživatelských skriptů.

Koordinovaný kandidát používá libai #105 (ověřený checkout
`3e75ef5b504db1c3ae2bdf722847e05bc4080414d702385e742690077054cbbf`,
strom `1a1efce954fddacd8cc17aa4d45a75b8bce002695f8c177c93cf689efdd151a9`)
pouze v režimu s AI. Lokální GNU i BSD make prošly v obou režimech
všemi 77/77 testy návrháře; CMake prošlo 10/10 bez AI a 28/28 s fyzicky
přemístěným balíčkem #105. Skutečné grafické ovládání posuvníků a
samostatný vygenerovaný Tk program ještě čekají na hostované ověření;
testy bez zobrazení je nenahrazují.

### Nativní ovládání klávesou Tab

Volitelná logická vlastnost `tabstop` s hodnotou `0` vynechá
interaktivní GUI prvek při pohybu Tab/Shift-Tab, hodnota `1` jej zařadí,
pokud je aktivní a viditelný. Podporována jsou tlačítka, vstupní pole,
zaškrtávací a přepínací tlačítka, text, seznamy, comboboxy a tabulky
treeview. Bez vlastnosti se zachová výchozí chování Tk. Nativní pořadí
odpovídá hierarchii a pořadí sourozenců; skryté a deaktivované prvky
se vynechají. Platí pro náhled i samostatný Tcl/Tk export.
Nejde o vlastní klávesové vazby, přesun aktuálního fokusu ani spouštění
modelového textu. Vlastnost není podporována pro neinteraktivní prvky,
prázdný zástupný treeview, TUI a webové formuláře.

### Nativní skupiny s nadpisem a oddělovače

Prvek `labelframe` seskupuje ovládací prvky do rámečku s vlastním
rozvržením a vahami mřížky. Nadpis je `title`, případně `text`, jinak ID.
Volitelná vlastnost `labelanchor` určuje polohu nadpisu na okraji
(nw, n, ne, en, e, es, se, s, sw, ws, w, wn; výchozí nw). Skupina se
roztahuje jako frame a může obsahovat vnořené prvky a skupiny.
Notebook a paned nadále vyžadují potomky typu frame; skupinu vložte
uvnitř stránky. Samostatný `separator` je oddělovač, vlastnost
`orientation` je horizontal (výchozí) nebo vertical. V grid je výchozí
sticky ew vodorovně, ns svisle; lze jej změnit. Náhled i samostatný export
použijí skutečné ttk prvky. Skrytá skupina skryje celý podstrom. Nadpis
je doslovný text Unicode, žádné modelové callbacky se nespouštějí.
Bez dalších runtime závislostí.

### Výchozí záložka a orientace děleného okna

Nativnímu `notebook` nastavte v inspektoru vlastnost `selectedtab` na ID
existujícího přímého potomka typu `frame`, nikoli jeho popisek či pořadí.
Náhled i samostatně exportovaný formulář při vykreslení zvolí tuto záložku.
Změna pořadí výběr zachová. Chybějící, přesunutou, nevhodnou nebo samostatně
skrytou záložku náhled/export odmítne; odebráním vlastnosti nebo nastavením
prázdné hodnoty zůstane výchozí první viditelná záložka. Skrytý `notebook`
nevykreslí celý podstrom. Pozdější přepnutí záložky v náhledu nemění model.

U `paned` přijímá `orientation` hodnoty `horizontal` (původní výchozí) a
`vertical`. Každý přímý potomek typu `frame` zachovává dosavadní
`layout.weight` (0–100, výchozí 1), včetně nuly pro panel, který nezískává
další prostor. Hodnoty modelu se nevyhodnocují jako Tcl; náhled i export
používají stejné ověřené číselné cesty a nativní prvky ttk.

### Nativní skupiny radiovoleb

Nativnímu `radiobutton` nastavte nejprve neprázdnou doslovnou hodnotu
`value` a poté v inspektoru volitelnou vlastnost `radiogroup` na
identifikátor (například `mode`). Radiovolby stejné skupiny pod stejným
přímým rodičem sdílejí lokální nativní proměnnou Tk. Každý člen skupiny
má odlišnou hodnotu, i když je skrytý. Volitelné `selected` je logická
hodnota 0 nebo 1; nejvýše jeden člen smí být výchozí volbou a nesmí být
samostatně skrytý. Pokud není vybrán žádný člen, skupina začíná bez
výběru. Zakázaný člen může být výchozí volbou, ale nelze jej vybrat
interaktivně, dokud je zakázaný. Skrytý předek stále skryje celý podstrom.
Různé názvy skupin u téhož rodiče nebo stejné názvy u různých rodičů
zachovávají nezávislé výběry.

Před odebráním nebo vyprázdněním `radiogroup` odeberte `selected`;
tím se obnoví dosavadní nezávislé chování radiovoleb, které zůstává
výchozí. Náhled/export odmítne rozporné hodnoty či výchozí výběr před
vytvářením prvků. Interakce mění jen vykreslený formulář, nikoli uložený
návrh; opětovné otevření náhledu obnoví počáteční výběr. Samostatný
export používá stejný renderer a vlastní aplikační kód může získat
sdílenou proměnnou vlastností Tk `-variable`. Názvy skupin nejsou názvy
proměnných Tcl: klíč vychází z číselných slotů a cest nativních
kontejnerů. Hodnoty zůstávají doslovným textem Unicode, bez spuštění
modelových callbacků.

### Nativní číselné ovládací prvky

Katalog GUI obsahuje nativní `spinbox` s volitelnými vlastnostmi
`minimum` (0), `maximum` (100), `increment` (1) a `value` (výchozí
minimum), dále `width`, `enabled` a `tabstop`. Zadávají se nezáporná
celá čísla 0 až 65535 bez úvodních nul. Minimum je menší než maximum,
krok se vejde do rozsahu a výchozí hodnota leží uvnitř mezí.
Nativní režim pouze pro čtení umožňuje změny šipkami bez přetáčení;
zakázaný prvek uživatel nemůže měnit.

Nativní ukazatel průběhu `progressbar` přijímá `maximum` (100),
`value` (0), `orientation` (horizontal nebo vertical, výchozí horizontal)
a `length` (1–1024 pixelů, výchozí 100). Svislý ukazatel používá
výchozí grid sticky ns, vodorovný ew. Náhled i samostatný export používají
stejný nativní renderer; nové vykreslení obnoví hodnoty modelu. Ve
vygenerované aplikaci lze prvky měnit vlastním aplikačním kódem.
Model nevyvolává callbacky a nejsou nutné další závislosti.

### Sémantické popisky tabulek, záhlaví a úrovně nadpisů

Volitelný textový prvek `caption` vložte jako prvního přímého potomka
webové tabulky `table`, před její řádky `row`. V řádku vyberte prvek
`headercell` pro jednoduché záhlaví a `cell` pro data. Výchozí záhlaví
je nativní `th scope="col"`; pro řádkové záhlaví nastavte `headerscope`
na `row`. Popisky a záhlaví jsou textové listy bez potomků; neplatná
kombinace rodiče a pořadí se při exportu odmítne. Popisek leží mimo
generované tbody. Pokročilé slučování buněk a výslovné odkazy na záhlaví
pomocí ID zatím nejsou implementovány. Dřívější tabulky s datovými
buňkami zůstávají platné a používají původní nativní td.

U nadpisu lze výslovně nastavit celé číslo `headinglevel` 1–6 a získat
h1–h6. Bez nastavení zůstává dřívější pravidlo: první viditelný nadpis h1,
další h2. Pro vlastní hierarchii nastavte požadované úrovně výslovně.
Hierarchii a záhlaví je nutné zkontrolovat z hlediska přístupnosti;
nejde o ověření skutečným prohlížečem či asistivní technologií. Kontrola
HTML zůstává pasivní a export nepřidává skripty ani externí požadavky.

### Přístupná nápověda u polí a omezení délky textu

Vedle prvku input, textarea, select či button vytvořte neprázdný textový
prvek `text` a vlastnost `describedby` ovládacího prvku nastavte na jeho
stabilní ID. Export vytvoří odkaz aria-describedby na příslušný odstavec.
Jde o doplňující nápovědu, nikoli náhradu přístupného názvu prvku.
Chybějící, prázdný nebo nesourozenecký popis se odmítne; viditelný prvek
nesmí odkazovat na samostatně skrytý odstavec. Popis nemůže být libovolný
fragment HTML ani URL. Tlačítko bez textu dostane přístupný název podle
vlastnosti title nebo ID.

U textových vstupů (text, search, email, tel a url) a textarea lze zadat
celá čísla `minlength` (0–4096) a `maxlength` (1–4096). Minimum nesmí být
vyšší než maximum. Export používá nativní atributy prohlížeče, nemění
uloženou počáteční hodnotu a nezaručuje její platnost dle pravidel
prohlížeče. Nezavádí odesílání formuláře. Tyto vlastnosti se odmítnou
pro checkbox, radio, select a jiné cíle; prvek bez omezení zachovává
své dosavadní výchozí chování.

### Nativní číselné vstupy a posuvníky

U webového vstupu nastavte `inputtype` na `number` nebo `range`.
Druhý typ je nativní posuvník prohlížeče. Použijte celočíselné
vlastnosti `minimum` (výchozí 0), `maximum` (výchozí 100) a
`increment` (výchozí 1); počáteční hodnota je ve výchozím stavu
minimum. Výslovná hodnota zůstává řetězcem v návrhu, musí však být
kanonickým nezáporným desetinným celým číslem 0 až 65535. Meze musí
být vzestupné, krok nesmí překročit interval a počáteční hodnota musí
ležet mezi mezemi a odpovídat kroku od minima. Export vytváří nativní
atributy min/max/step/value; počáteční hodnota se automaticky
nezaokrouhluje ani neořezává. Záporné a desetinné hodnoty tato etapa
zatím nepodporuje.

Číselný vstup podporuje dosavadní popisky, nápovědu, required a readonly.
Posuvník podporuje popisky, nápovědu a vypnutí, ale odmítá required,
readonly a placeholder (nativní range je nepodporuje). Číselné vstupy
nepodporují checked ani textová omezení délky. Chování dřívějších GUI
spinbox a progressbar ani běžného webového textového vstupu se nemění.
Při úpravě typu a hodnoty se neplatné mezistavy odmítají.

Kontrola webu zůstává pasivním výpisem HTML. Samostatný export používá
nativní prvky bez skriptu, externích zdrojů či odesílání formuláře.
Ověření skutečným prohlížečem a asistivní technologií je samostatný krok.

### Responzivní rozvržení webových kontejnerů

Vyberte kontejner (např. main, section, div či form), v inspektoru
přepněte na **layout** a nejprve nastavte manager na grid nebo flex.
Poté lze použít tyto volitelné vlastnosti rozvržení:

| Vlastnost | Použití | Hodnoty |
| --- | --- | --- |
| webcolumns | grid | 1–6 stejně širokých sloupců, jinak auto-fit |
| webgap | grid, flex | mezery 0–64 pixelů |
| webalign | grid, flex | start, center, end, stretch (příčná osa) |
| webdirection | flex | row nebo column; výchozí row |
| webjustify | flex | start, center, end, between, around, evenly (hlavní osa) |

Generované CSS používá pevné třídy a omezené hodnoty, nikoli libovolný
CSS kód. Výslovný počet sloupců vytváří stejně široké sloupce; všechny
gridy včetně tohoto se při dosavadní šířce okna 36rem přepnou na jediný
sloupec. Sloupcový flex při této šířce nepoužívá šířku řádkového flexu.
Bez nových vlastností fungují dosavadní auto-fit grid a zalamující flex.
Nastavení nemění pořadí uzlů DOM ani vazby popisků a vnořené kontejnery
mají nezávislé nastavení. Skutečné chování při různých šířkách okna
a kontejneru vyžaduje ověření prohlížečem.

Před změnou manageru odstraňte nekompatibilní vlastnosti; inspektor
neplatné mezistavy odmítá bez změny modelu. Kontrola zdroje zůstává
pasivní, export nepřidává skripty, externí zdroje ani cíle odesílání.

### Nativní skupiny možností a vícenásobný výběr

Webový select může používat buď původní doslovný seznam `items`
(s volitelnou jedinou hodnotou `value`), nebo výslovné potomky.
Ve druhém režimu items a value selectu ponechte nenastavené.
Přidejte `option` přímo pod select nebo `optgroup` pod select a
jeho potomky option. Vlastnost text určuje viditelný popisek možnosti
nebo skupiny. Volitelná hodnota option.value je doslovná reprezentace
hodnoty (výchozí je text); hodnoty musí být jedinečné v celém selectu
včetně skrytých možností. Prázdná hodnota je povolena, například pro
zakázanou počáteční výzvu k výběru. Popisky skupin musí být jedinečné;
popisky jsou neprázdné a popisky/hodnoty jednořádkové, nejvýše 120 znaků.
Výslovný strom podporuje celkem 1–32 možností.

Vlastnost `optionselected` nastavte na 1 u počáteční volby. Je-li na
selectu `multiple` rovno 1, může být vybrán libovolný počet viditelných
možností včetně žádné. Jinak je povolena nejvýše jedna výslovná volba;
pokud chybí, vybere se první viditelná povolená možnost (nebo první
viditelná, pokud jsou všechny zakázané). Vybraná zakázaná možnost může
sloužit jako výzva; skrytou počáteční volbu export odmítne. Skrytá
skupina se nevykreslí včetně potomků. `selectrows` 1–16 v obou režimech
nastavuje nativní size. Zakázaná možnost/skupina má příznak disabled;
zakázaný select ho dědí na výslovné potomky. Původní režim seznamu
zůstává beze změny a vícečetný výběr v něm není povolen.

Paleta a stromový editor nabízí option i optgroup; sestavte strom
před kontrolou/exportem, neúplný či smíšený strom bude odmítnut.
Vazby popisků a nápovědy zůstávají na vnějším selectu. Export je
datový HTML bez odesílání, skriptů či externích zdrojů. Interaktivní
chování v prohlížeči a přístupnost vyžadují další ověření.

### Nativní rozbalovací skupiny pro volitelný obsah

Přidejte kontejner `details` pro volitelnou nápovědu, pokročilá
nastavení či vedlejší pole rozsáhlého formuláře. Jeho prvním přímým
potomkem musí být `summary` s viditelným neprázdným jednořádkovým
textem (1–120 znaků); summary je pouze textový prvek bez potomků.
Za ním následuje běžný obsah stromu, včetně vnořených details a
formulářových polí. Vlastnost details `expanded` nastavte na 1 pro
počáteční rozbalení, jinak ji ponechte nenastavenou nebo nastavte 0.
Rozbalování poskytuje nativní prvek prohlížeče bez skriptů, callbacků,
externích zdrojů či odesílání formuláře.

Summary nelze zakázat ani samostatně skrýt. Zakázání details či jeho
předka zakáže formulářové prvky uvnitř, ale nativní rozbalování zůstane
dostupné pro prohlédnutí obsahu. Skrytí details vynechá celý podstrom.
Přímé nastavení layout manageru pro details není podporováno; použijte
vnořený div s rozvržením flow, flex nebo grid. Neplatný či neúplný
summary se při kontrole/exportu odmítne. Rozbalení je pouze počáteční
doslovná vlastnost; lokální změny v prohlížeči se neukládají do IDE.
Ověření klávesnicí a asistivní technologií je samostatný krok.

### Nativní ukazatele průběhu a měřené hodnoty

Prvek `progress` ukazuje dokončení úlohy a `meter` měřenou
hodnotu v omezeném rozsahu. Export používá nativní HTML bez skriptů,
síťových požadavků, odesílání formulářů nebo automatického sledování.
Hodnoty zachycují stav z návrhu, nikoliv živá data.

Výchozí `maximum` průběhu je 100. Bez `value` je průběh neurčitý,
jinak musí být hodnota celočíselná od 0 do maxima. Měřidlo má
výchozí `minimum` 0, `maximum` 100 a bez hodnoty použije minimum.
Volitelné `meterlow`, `meterhigh` a `meteroptimum` určují prahy.
Všechny hranice a hodnoty používají desítková nezáporná celá čísla
nejvýše 65535; nesouhlasící rozsahy, prahy a cizí vlastnosti se odmítnou.

Přístupný název poskytne sourozenecký `label` odkazující na ID
ukazatele, případně `text` či `title`. Popis lze připojit pomocí
`describedby`. Ukazatele nejsou interaktivní, zůstanou čitelné uvnitř
zakázané skupiny a skrytý ukazatel se neexportuje.

### Nativní lokální návrhy hodnot ve vstupu

Přidejte `datalist` jako sourozence textového vstupu (text, search,
email, tel nebo url). Přidejte 1–32 přímých potomků `option`; každý
má neprázdný jednořádkový text a volitelnou doslovnou hodnotu (výchozí
je text). Hodnoty musí být neprázdné a jedinečné, popisky i hodnoty
nejvýše 120 znaků. Skryté možnosti se neexportují, zakázané mají
příznak disabled a seznam musí obsahovat nejméně jeden viditelný
povolený návrh. Datalist nepodporuje stav vybrání ani optgroup:
jde o návrhy, nikoli výběrový seznam. Vlastnost vstupu `suggestions`
nastavte na stabilní ID datalistu. Export vytvoří nativní atribut
list; viditelný vstup musí odkazovat na viditelného povoleného
sourozence. Více sourozeneckých vstupů může použít stejný datalist.
Datalist skrytý v návrhu se neexportuje (běžný nativní datalist
není sám viditelný, dokud prohlížeč nezobrazí návrhy).

Počáteční hodnota vstupu zůstává stejná a nemusí být v seznamu.
Nativní typová omezení a zobrazení návrhů se liší dle prohlížeče;
nejde o vzdálené vyhledávání ani vynucený výběr. Kontrola zdroje
zůstává pasivní bez skriptů, externích zdrojů či odesílání formuláře.
Ověření skutečným prohlížečem a asistivní technologií je samostatný krok.

### Nativní vstupy místního data a času

U webového vstupu nastavte `inputtype` na `date` nebo `time`.
Neprázdné datum musí mít kanonický formát YYYY-MM-DD (roky 0001–9999)
a platný gregoriánský měsíc/den včetně přestupných roků. Neprázdný
čas má formát HH:MM v místním 24hodinovém dni (00:00–23:59).
Sekundy, časová pásma a místní formáty hodnot tato etapa nepodporuje.
Pro nevyplněný vstup ponechte hodnotu nenastavenou nebo prázdnou,
i u povinného pole. Validace nevyužívá aktuální hodiny, časové pásmo
ani místní nastavení.

Volitelné řetězce `temporalmin` a `temporalmax` mají stejný formát
jako typ vstupu. Lze nastavit jednu nebo obě meze; minimum nesmí
převýšit maximum a neprázdná počáteční hodnota musí ležet včetně mezí
uvnitř intervalu. Časový interval nepřechází přes půlnoc. Export
vytváří nativní atributy min/max a doslovnou hodnotu bez převodu
či automatické opravy. Dosavadní přístupné popisky, nápověda,
required, readonly a vypnutí fungují beze změny; placeholder,
checked, suggestions a textová omezení délky se na tyto typy nevztahují.
Běžné webové textové a číselné vstupy zůstávají beze změny.

Prohlížeč poskytuje vlastní lokální ovládání data/času; vzhled a
interaktivní chování závisí na prohlížeči a lokalizaci a vyžadují
samostatné ověření. Kontrola zdroje zůstává pasivní bez JavaScriptu,
externích zdrojů, síťových dotazů či odesílání.


### Další nativní kalendářní vstupy

Použijte `month` (YYYY-MM), `week` (ISO YYYY-Www) nebo `datetime-local`
(YYYY-MM-DDTHH:MM), roky 0001–9999. Týden 53 je povolen jen v roce,
který jej skutečně obsahuje. Platí stejné volitelné inkluzivní meze
a možnost prázdné výchozí hodnoty; datum s časem se nepřevádí mezi
časovými pásmy. Popisy, nápověda, povinnost a režim pouze pro čtení
fungují stejně jako u data a času. Export obsahuje statické nativní
HTML vstupy bez skriptů, síťových požadavků nebo odesílání formuláře.

### Nativní místní výběr barvy a paleta

U webového vstupu nastavte `inputtype` na `color`. Jeho počáteční
hodnota je kanonická neprůhledná barva sRGB ve formátu `#rrggbb`
(šest malých šestnáctkových číslic, při nenastavené hodnotě výchozí
`#000000`). Výslovně prázdná hodnota, zkratka, názvy barev, velká
písmena, alfa a libovolný CSS řetězec se odmítnou; žádná normalizace
ani vyhodnocování CSS neprobíhá. Nativní výběr prohlížeče používá
dosavadní popisky, nápovědu a vypnutí. Required, readonly, placeholder,
checked a textové omezení délky se nepoužívají, protože prvek má
vždy barevnou hodnotu.

Barevný vstup může použít existující vlastnost `suggestions` s ID
sourozeneckého datalistu jako statickou místní paletu. Všechny
hodnoty možností včetně skrytých/zakázaných musí mít stejný kanonický
formát neprůhledného RGB; viditelný popisek možnosti může být
srozumitelným názvem. Aktuální barva nemusí být členem palety.
Datalist lze sdílet s textovými vstupy bez změny jejich chování.

Jde pouze o místní nativní editaci prohlížečem bez externího
vyhledávání, skriptů či odesílání formuláře. Kontrola zdroje zůstává
pasivní. Vzhled výběru a dostupnost návrhů barev závisí na prohlížeči
a vyžadují samostatné ověření prohlížečem a asistivní technologií.

### Nativní místní obnovení formuláře a výsledek

Volitelná vlastnost webového tlačítka `buttonmode` může být `button`
(dosavadní výchozí režim bez vlastní akce) nebo `reset`. Reset musí
být uvnitř formuláře. Nativní reset prohlížeče obnoví výchozí hodnoty
prvků daného formuláře, nikdy formulář neodešle ani nezmění model IDE.
Režim submit se odmítne. Text, přístupný popisek a vypnutí tlačítka
fungují beze změny.

Přidejte prvek `output` pro statický výsledek nebo souhrn formuláře.
Zobrazuje doslovnou hodnotu value, volitelný text/title je přístupný
název, pokud na něj neodkazuje sourozenecký label. Výchozí name je ID
prvku. Volitelný doslovný seznam Tcl `outputfor` uvádí 1–8 jedinečných
stabilních ID prvků input, textarea nebo select ve stejném formuláři,
i v různých skupinách; mimo formulář musí jít o sourozence. Viditelný
výsledek nesmí odkazovat na skryté prvky návrhu. Export vytváří
nativní atribut HTML for; běžné popisky a describedby nápověda zůstávají.
Vazba výsledek nepočítá ani nezavádí obsluhu událostí. Hodnota output
zůstává statická i při úpravě vstupů v prohlížeči.

Kontrola zdroje zůstává pouze pro čtení. Export nepřidává skripty,
externí zdroje, síťové dotazy ani odesílání. Nativní reset, klávesnicové
ovládání a asistivní technologie vyžadují samostatné ověření prohlížečem.

### Nativní číslované a sestupné seznamy

Prvek webového návrhu `list` zůstává standardně odrážkovým seznamem.
Nastavte `listmode` na `ordered` pro nativní číslovaný seznam.
Vlastností `listnumbering` lze vybrat `decimal`, `upper-alpha`,
`lower-alpha`, `upper-roman` nebo `lower-roman`. Volitelný
`liststart` určuje kanonické kladné desítkové počáteční číslo
(1–65535). Nastavte `listreversed` na 1 pro sestupné číslování
(výchozí hodnota 0). Bez počátečního čísla platí výchozí pravidla
HTML, včetně počtu skutečně exportovaných položek u sestupného
seznamu. Skrytá položka se vůbec neexportuje.

Položka `item` v číslovaném seznamu může mít vlastní `itemordinal`
(1–65535); další číslování se řídí pravidly HTML. Vnořené seznamy jsou
nezávislé. Všechny hodnoty jsou omezená doslovná data modelu; export
negeneruje vlastní HTML značky z uživatelských řetězců, vlastní CSS
čítače, síťové požadavky ani skripty. Editor odmítne přesun položky
s vlastním pořadovým číslem do nečíslovaného seznamu i mimo seznam.
Před změnou režimu na nečíslovaný odstraňte vlastní čísla položek
a ostatní vlastnosti číslování.

Původní nečíslované seznamy se exportují beze změny. Zdrojová
kontrola je pouze pro čtení; skutečné číslování a přístupnost vyžadují
ověření prohlížečem a asistivní technologií.

### Nativní sloučené buňky tabulek

Prvek webové tabulky `cell` nebo `headercell` může mít vlastnosti
`cellcolspan` a `cellrowspan`, kladná celá čísla od 1 do 32.
Export vytváří nativní atributy colspan a rowspan; rozsah záhlaví
zůstává nezávislý. Nejde o stejnojmenné položky rozložení GUI mřížky.
Bez vlastnosti buňka zabírá jednu pozici a atribut se nevypisuje.

Tabulka s alespoň jedním viditelným explicitním sloučením se
ověřuje podle skutečně exportovaných řádků a buněk. Skryté řádky,
buňky a podstromy nezabírají žádnou pozici. Sloučení přes řádky
zahrnuje uvedený počet viditelných řádků, nesmí přesáhnout poslední
exportovaný řádek a sloučení přes sloupce se nesmí překrývat s již
obsazenou pozicí. Nativní umístění hledá první volný sloupec.
Tabulky s explicitním sloučením mají nejvýše 32 sloupců; tabulky
bez viditelného explicitního sloučení zachovávají původní chování
bez nového omezení. Vnořené tabulky se ověřují nezávisle;
neúplně vyplněné řádky jsou nadále možné.

Inspektor ihned odmítá chybné hodnoty vlastností. Pokud jednotlivé
platné úpravy společně tvoří dosud neplatnou geometrii tabulky,
kontrola zdroje či export namísto neplatného překrývajícího se HTML
ohlásí chybu. Upravte řádky a sloučení do platného stavu. Export je
deterministický, doslovný a pasivní, nepřidává skripty, vlastní
značky, síťové požadavky ani interaktivní náhled prohlížeče.
Ověření prohlížeče a asistivní technologie zůstává samostatné.

### Duplikování podstromu návrhu

Vyberte v hierarchii prvek mimo kořen a stiskněte **Duplicate
selected**. Celý podstrom se vloží ihned za původní jako sourozenec.
Zachová se pořadí potomků, typy prvků, doslovné vlastnosti,
rozložení, události a metadata. Nový podstrom se vybere automaticky,
původní zůstane beze změny. Kořen nelze duplikovat. Jde o jedinou
ověřovanou operaci undo/redo; neplatná úprava nemění historii.

Editor rezervuje deterministická ID s příponou `-copy`, `-copy2`
atd. Podle potřeby zkrátí pouze předponu původního ID na limit
64 znaků. ID se nesrazí s existujícími ani současně vytvářenými ID.
Známé vnitřní vazby na stabilní ID (vybraná záložka a cíl posuvníku
v GUI; cílový prvek popisku, nápovědy, datalistu a výsledku na webu)
přesměruje na kopie. Vnější vazby se zachovají; názvy polí a skupin,
libovolné doslovné řetězce, zdroje a identifikátory událostí se
nevyhodnocují jako ID ani se nespouštějí.

Duplikování je strukturální úprava modelu, nikoli automatická úprava
rozložení. Pokud je třeba, upravte pevné souřadnice mřížky, place
nebo terminálu a skupiny radiotlačítek ve stejném rozsahu. Platí
dosavadní ověřování cílovým náhledem a exportem. Duplikování nemění
dříve exportované soubory a ruší zobrazený náhled stejně jako jiné
úpravy. Uložení a opětovné otevření používají stejný formát JSON
verze 1, bez schránky, skriptů, sítě či nových závislostí.

### Přejmenování ID prvku se zachováním vazeb

Vyberte prvek v hierarchii, zadejte nové jedinečné ID do pole **ID**
a stiskněte **Rename selected to ID**. Výslovně se změní ID, nikoli
umístění prvku. Aktualizují se odkazy potomků na rodiče i identifikátor
kořene dokumentu, pokud byl přejmenován. Přejmenovaný prvek se vybere.
Známé příchozí vazby na stabilní ID v celém modelu se přesměrují podle
stejných pravidel jako při duplikování podstromu. Doslovné hodnoty,
názvy formulářových polí a skupin, události, zdroje a metadata zůstanou
beze změny. Neprovádí se nahrazování textu ani spouštění kódu.

Nové ID používá dosavadní pravidla (1–64 znaků, začíná písmenem ASCII;
dále písmena ASCII, číslice, podtržítko, tečka a pomlčka). Duplicitní
či neplatné ID se odmítne bez změny modelu a historie. Stejné ID je
operace bez změny. Úspěšné přejmenování tvoří jeden krok undo/redo,
ruší otevřený náhled a automaticky nemění uložený návrh ani existující
export. Uložení či export proveďte výslovně. Ručně napsané vnější vazby
na staré exportované ID mohou vyžadovat ruční úpravu. Zůstává formát
JSON verze 1.
