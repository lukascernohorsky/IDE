# Velikost běhového kontextu Ollama

V Local AI Chat vyberte model Ollama a stiskněte **Refresh runtime
(/api/ps)**. Akce provede jediné výslovně vyžádané asynchronní GET na
stejném serveru a prefixu cesty jako nastavená adresa chatu; přesná koncová
cesta `/api/chat` se změní na `/api/ps`. Jiné adresy se nezkoušejí.
Porovnává se přesný název vybraného modelu, bez odvozování aliasů nebo
změny velikosti písmen. Neodesílá se text editoru, konverzace ani dotaz
pro model a akce žádný model nenačítá.

**Configured tokens** určuje místní cíl pro odhad kontextu. Není to skutečná
ani na serveru vyžádaná velikost kontextu. **Runtime context** samostatně
zobrazuje poslední úspěšně zjištěný stav: počet tokenů, načtený model bez
údaje o velikosti, nebo nenačtený model. Při chybě zůstane poslední údaj pro
nezměněné nastavení a zobrazí se stav chyby. Změna nastavení či projektu
údaj zneplatní, i když ještě probíhá dotaz. Stop dotaz zruší a pozdní
výsledek se nepoužije. Po zavření chatu se pozorování zahodí.

Nejde o měření využitých tokenů ani záruku budoucí kapacity. Nemění se cíl
odhadu, rezerva ani parametry generování. Automatické dotazování serveru
neprobíhá. Funkce není dostupná v llama.cpp nebo starším libai bez této
podpory; sestavení IDE bez AI nepotřebuje libai.

## Kontextové údaje modelu

Tlačítko **Model context (/api/show)** je samostatný výslovný dotaz
na vybraný model Ollama. Použije stejný ověřený server a prefix
cesty, koncovku `/api/chat` nahradí `/api/show`. POST obsahuje
pouze přesný identifikátor modelu a `verbose:false`, nikoli zprávy,
text editoru, konfigurovaný limit ani rezervu. Model se nenačítá
a žádný další dotaz se automaticky nespouští.

**Model maximum** je maximální kontext architektury z metadat modelu;
**serving limit** je samostatně hlášený limit požadavku. Ani jeden
není aktivní alokace z `/api/ps` či měření využitých tokenů. Chybějící
údaje se neodhadují. Konfigurovaný cíl, rezerva a parametry generování
se nemění. Obnovení údajů modelu nepřepisuje poslední pozorování běhu.
Při chybě zůstane poslední údaj pro nezměněný výběr; změna nastavení
nebo pracovního prostoru, zrušení a zavření chatu zneplatní pozdní
výsledky. Funkce není dostupná v llama.cpp nebo libai bez této podpory.

## Oddělená metadata odpovědi

Se samostatným libai s podporou metadat se Ollama `message.thinking`
a llama.cpp `delta.reasoning_content` považují za oddělená typovaná
metadata, nikoli za viditelný text asistenta. IDE zobrazuje a ukládá do
historie pouze události s obsahem, i pokud metadata a obsah přijdou v
jednom rámci. Odpovědi s pouhými metadaty bez viditelného obsahu a
chybně typovaná metadata neprojdou kontrolou protokolu a nevytvoří
ukončenou zprávu asistenta. Text přímo v poli `content` se necenzuruje;
IDE nevyžaduje od serveru žádné zdůvodnění ani nepřidává dotazy či změny
nastavení.

[English documentation](../ai-runtime-context.md)

## Měřené tokeny dokončené odpovědi

V okně Local AI chat je volitelný přepínač **Report measured tokens**
(výchozí stav vypnuto, jen pro aktuální relaci). Je-li libai kompatibilní,
zobrazí po úspěšném dokončení odpovědi skutečně nahlášené vstupní,
výstupní, cachované a necachované tokeny. Cachované jsou podmnožinou
vstupních, nejde o další tokeny. Známá nula se vypíše jako nula,
chybějící údaje zůstanou nenahlášené. Odhad a nastavený limit kontextu
se nezmění.

U llama.cpp zapnutá volba přidává požadavek na údaje o využití v rámci
stávajícího streamu, vypnutá zachovává původní zprávy. Žádné další HTTP
požadavky se nedělají; u starého SDK je přepínač nedostupný. Clear, Stop,
změna modelu/URL/pracovní složky/předvoleb či chyba odpovědi zneplatní
zobrazený údaj. Údaje z neukončeného streamu se nezveřejní. Měření ani
stav volby se neukládají do konfigurace či exportu.

### Velikost viditelné odpovědi

S podporou textového výstupu libai (#105) chat po úspěšném dokončení
zobrazuje přesný počet viditelných bajtů UTF-8 a logických řádků. CRLF
se počítá jako jeden konec řádku (LF); započítá se i poslední neprázdný
neukončený řádek. Prázdná odpověď má nula bajtů a řádků. Nejde o odhad
tokenů ani zalomené řádky zobrazení. Při zrušení, chybě nebo dotazu na
modely/kontext se metriky odpovědi nezveřejní. Průběžný výstup a historie
zůstávají beze změny, bez dalšího bufferu. Starší SDK údaj nezobrazují,
sestavení bez AI zůstává stejné.

## Místní filtr seznamu modelů

Po výslovném **List models** filtr **Filter models** seřadí doslovné
shody v už načteném seznamu: přesný identifikátor, začátek, potom výskyt
uvnitř názvu (ASCII bez rozlišení velikosti, v rámci pořadí zachovává
pořadí poskytovatele). Zachovává duplicity i přesné identifikátory.
Psaní do filtru nemění vybraný model ani nespouští požadavek; jeho
smazání obnoví původní seznam. Změna poskytovatele nebo adresy zneplatní
seznam i rozpracované načtení. Volitelná funkce libai #118 se používá
jen pokud je dostupná; se starším SDK zůstane nefiltrovaný výběr.
Při překročení limitu se zachová původní seznam.
