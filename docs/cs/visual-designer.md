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
náhled zneplatní. Model TUI a webu zatím nativní náhled nemá.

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
