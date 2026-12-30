# Lokální správa verzí (IDE-06)

[English / architektura](../vcs.md) · [Pracovní prostředí](../workspace.md)

Integrace BitKeeperu a Gitu je součástí ověřeného stabilního vývojového bodu a je nezávislá na AI. Nainstalujte nativní
`bk` či `git` a přidejte jeho instalační adresář do absolutní položky PATH
mimo projekt. IDE nástroje neinstaluje a nespouští projektové skripty.

## Použití

1. Otevřete složku projektu a zvolte **Project → Version Control**. Nachází-li
   se repozitář výše, IDE se zeptá na použití jeho kořene. Pokud má složka oba
   typy metadat, jako první se nabídne BitKeeper. Přepínačem lze zvolit Git.
   Starší **Repository Information** je samostatná kontrola značek a HEAD bez
   spuštění VCS nástroje.
2. **Refresh** zobrazí změny včetně ignorovaných souborů a příznaků VCS.
   **Repository / branches** zobrazí verzi nástroje a lokální revize/větve.
   BitKeeper používá vlastní číslování revizí a changesetů, nikoli index Gitu.
   **Repository history** zobrazí historii repozitáře, **File history** a
   **Diff** jednoho vybraného souboru (nebo aktivního pojmenovaného editoru,
   pokud není vybrán řádek). Dvojklik otevře diff; **Open editor** použije
   existující kartu nebo otevře soubor. Neuložený obsah editoru není zapisován.
3. Pro porovnání zkopírujte do polí From/To revision plné identifikátory Git
   nebo číselné revize souboru BitKeeperu a stiskněte **Compare**. Git může
   porovnávat i celý repozitář bez vybraného souboru/aktivního editoru.
   Binární změny jsou označeny nativním diffem, nikoli zobrazeny jako text.
4. **Git:** označte změněné soubory a použijte **Prepare / review commit**.
   Výslovně potvrďte přípravu skutečného indexu. Zahrnuty jsou i dříve
   připravené soubory a celý obsah indexu se zobrazí v dialogu. Bez výběru se
   pouze zkontroluje existující index. Teprve potvrzení neprázdné zprávy
   vytvoří lokální commit. Změna indexu, HEAD či konfigurace před potvrzením
   znamená neplatný náhled. Commit zapisuje přesný strom a posune schválenou
   větev z ověřeného rodiče atomickou podmíněnou aktualizací reference.
   Při zrušení se index automaticky nevrací zpět.
5. **BitKeeper (CLI náhradní varianta):** tlačítkem **BK edit** lze po potvrzení připravit sledovaný
   soubor pro editaci; u neuloženého editoru je operace odmítnuta. Vyberte
   nové, změněné nebo pending soubory a použijte **Prepare / review commit**.
   Potvrzená příprava vytvoří pending delty (`bk new`/`bk delta`) s komentářem
   `IDE-preparation`; nejde o staging Gitu. Náhled obsahuje identifikátory
   a diff proti předchozí revizi. Teprve druhé potvrzení se zadanou zprávou
   vytvoří changeset s přesně vybranými pending revizemi. Nevybrané delty
   zůstávají pending. Při zrušení nebo chybě se již vytvořené delty neodstraňují.
   Přejmenování a odstranění provedené jiným nástrojem (`bk mv`, `bk rm`)
   lze zkontrolovat a commitnout; IDE je samo neprovádí. U čisté změny názvu
   či odstranění nemusí nativní diff obsahovat změny řádků, proto se zobrazí
   původní/cílová cesta a revize.
6. Aktualizujte stav nebo otevřete historii pro ověření výsledku. Chyby a
   omezení jsou zobrazeny v detailním panelu; při chybě přípravy ověřte, co
   již proběhlo. Žádné automatické push, pull, merge, reset, mazání nebo
   přepis historie se neprovádí.

## Vrstva VCS a omezení

Společné Tcl rozhraní v `library/core/vcs.tcl` používá stávající nativní C17
procesovou vrstvu s jednotlivými argumenty, bez skládání shellových příkazů.
Adaptéry jsou oddělené v `vcs-git.tcl` a `vcs-bk.tcl`, GUI v `library/ui/vcs.tcl`.
Nativní procesy obsluhuje smyčka událostí Tk, takže při čekání nezablokují editor.
Výstup CLI je omezen 512 KiB a 30 sekundami na příkaz. Příprava je omezena na 48
souborů, historie Git na 100 commitů, BK na 20 changesetů. Při více než 48
pending souborech nebo 64 deltách jednoho souboru BK požaduje menší rozsah.
Názvy s mezerami, hranatými závorkami a Unicode jsou literální; odmítají se
neplatné UTF-8, nové řádky v názvech, symbolické odkazy či administrativní
složky pro zápis. BK navíc odmítá oddělovače pipe/tab ve vstupu commitu.

Git: pouze běžné přímé `.git`, SHA-1/SHA-256, ASCII názvy HEAD; detached HEAD
je možné číst, ne commitovat. Globální konfigurace se nepoužívá; nastavte
`user.name` a `user.email` lokálně. Neznámé lokální volby včetně include,
filtrů, fsmonitoru, externích diffů a dílčích klonů se odmítají. Konfigurace
a HEAD jsou znovu kontrolovány. Hooky a podpisy jsou zakázány, síťové protokoly
a lazy fetch vypnuty. Commituje se přesný strom pomocí `commit-tree` a
podmíněného `update-ref`, nikoli aktuální případně změněný index. Submoduly,
worktree, alternáty a rozpracované merge/rebase či podobné operace se pro zápis
odmítají. Výjimkou jsou samostatné ruční vyřešení podporovaných konfliktů
a výslovně potvrzené Finish merge již zahájeného běžného dvourodičovského
merge. IDE merge samo nezahajuje; konfliktní Git stav je viditelný.

BitKeeper: používá se `gfiles`, nikoli síťově závislý `bk status`, dále nativní
`sfiles`, `prs`, `changes -S`, `diff`, `edit`, `new`, `delta` a `commit -S`.
Triggerům se zabrání pomocí `BK_NO_TRIGGERS=1`. Před commitem se ověří
vybrané pending delty, jejich klíče, řetězec revizí a aktuální changeset.
Složité nested repozitáře, BAM, RESYNC/konfliktní oblasti, nelineární či merge
pending delty a špatně umístěné soubory se odmítají. Chybějící pracovní soubor
nemusí znamenat odstranění, může jít o neprovedený checkout. Ignorované
prořezané složky nelze nástrojem gfiles vyjmenovat. Čtení stavu může aktualizovat
běžné VCS cache, nikoli vytvářet revize.

Nejde o systémový sandbox. Neotevírejte nedůvěryhodné repozitáře/nástroje jako
bezpečné jen kvůli těmto kontrolám; kontrola souborů a konfigurace je optimistická
vůči souběžným externím změnám. Nativní zámky VCS a podmíněný Git ref update
nenahrazují izolaci celého souborového systému. Detail implementace a testování
je v [anglickém popisu](../vcs.md), skutečně provedené testy v [aktuálním přehledu](../progress.md#coordinated-stable-development-baseline-2026-12-30).

Stabilní vývojový bod `stable/ci-2026-12-30` prošel 11/11 úloh IDE, nikoli
všemi jednotlivými testy všech nástrojů. Čtyři linuxové Native Make úlohy
a macOS provedly VCS 26/32 a GUI VCS 6/12 (v každé sadě šest přeskočených
volitelných případů BitKeeperu). Windows a FreeBSD/NetBSD/OpenBSD
provedly VCS 7/32 (25 přeskočených), nativní Windows GUI VCS 0/12.
Přeskočení nenahrazuje úspěšný test; úplné ověření obou systémů správy
verzí na všech platformách zůstává další etapou.

## Přednostní používání nativního GUI BitKeeperu

IDE využívá nainstalovaný BitKeeper a jeho Tcl/Tk nástroje; nekopíruje jejich
implementaci. Dostupnost kontroluje pomocí skutečného `bk bin`, adresáře dat
balíčku, skriptů nástrojů a systémového či přibaleného Wish. Konečnou kontrolu
spuštění a displeje provádí vlastní launcher BitKeeperu.

Stejné akce jsou v panelu **Version Control → BitKeeper tools**, kontextovém
menu karty/textu editoru i ve stromu souborů:

| Nástroj | Použití |
| --- | --- |
| `bk citool [./soubor …]` | Výběr, review, komentář, check-in a commit v nativním okně |
| `bk difftool ./soubor` | Diff pracovního souboru; pro dvě revize `-r1.1 -r1.2` |
| `bk revtool [./soubor]` | Historie souboru nebo repozitáře |
| `bk csettool` | Prohlížení changesetů |
| `bk fmtool ./levý ./pravý ./nový-výstup` | Ruční dvoucestné sloučení |
| `bk fm3tool -n -l1.1 -r1.2 ./soubor` | Třícestné porovnání bez zápisu; pro nový výstup `-o ./výstup` místo `-n` |
| `bk helptool` | Nativní nápověda |

Pro BitKeeper se tlačítka **Prepare / review commit**, **Diff**, **Compare**
a historie přednostně přesměrují na nativní nástroje. Menu zachovává i výslovné
CLI volby popsané v předchozí kapitole. Před otevřením IDE požádá o potvrzení;
v citool vybíráte a potvrzujete vlastní check-in/commit v aplikaci BitKeeperu.
IDE nespouští commit automaticky ani neposílá klávesové události.
U fmtool vyberete dva uložené vstupy a nový výstupní soubor uvnitř repozitáře;
u fm3tool vyberete soubor, vyplníte číselné revize From/To a zvolíte nový výstup
nebo režim pouze pro čtení. Fm3tool automaticky vypočítá nekonfliktní části
v náhledu; zápis výsledku vyžaduje uživatelskou akci. IDE nepředává `-f`,
nespouští `bk resolve` ani nepřepisuje pracovní soubor výsledkem sloučení.

Bez GUI se použije pending workflow pro citool, nativní CLI diff a historie,
`bk help -p citool` pro nápovědu, `bk ndiff -u` pro porovnání dvou
vybraných souborů a revizní diff místo fm3tool. CLI varianta nikdy automaticky
neslučuje. Pro odstraněné či chybějící pracovní soubory použijte společný panel.
Při chybě spuštění GUI se zobrazí chyba; zápisová CLI operace se sama nespustí.

Nativní proces běží samostatně z kořene vybraného repozitáře s oddělenými
argumenty. Na rozdíl od CLI není ukončen po 30 sekundách. IDE během jeho práce
neblokuje editor a po ukončení obnoví strom a stav repozitáře i při chybě.
Neukládá neuložené editory; nativní nástroj nad repozitářem s neuloženými
změnami editoru odmítne otevřít. Nativní aplikace může po vaší vlastní akci
zapisovat, nejde o sandbox. Triggerům a automatickému upgradu je zabráněno
proměnnými `BK_NO_TRIGGERS=1` a `BK_NEVER_NAG=1` (druhá potlačuje
kontrolu/nabídku upgradu, nikoli výslovně vyžádaný upgrade).

Argumenty byly ověřeny ve zdrojovém kódu BitKeeperu
`31a94a6108ddc2aa95f56c71899ccbfd50a50d92`. Přímé dokončování RESYNC,
nested/BAM a renametool/fixtool/setuptool zůstávají další etapou. Skutečné GUI
BitKeeperu vyžaduje dostupný Wish a displej. Volitelné testy všech sedmi nativních oken se spouštějí s `IDE_TEST_BK_GUI=1`
na izolovaném autentizovaném displeji X11 a s testovacím HOME a BK_DOTBK
(vlastní adresář .bk v tomto HOME). Ověřují i skutečný changeset z citool
po dvojím potvrzení a zavření nástrojů merge bez zápisu výsledku.
Přesné výsledky skutečně provedených testů jsou v [progress](../progress.md).

## Vlastní nativní Git GUI v IDE

Po výběru Gitu se ve společném VCS panelu zobrazí vlastní nástroje Tcl/Tk.
Přístup je také z nabídky **VCS** a kontextových nabídek editoru a stromu.
Pro BitKeeper se stále přednostně používají jeho nativní aplikace.

| Nástroj | Použití |
| --- | --- |
| Commit | Označit soubory, potvrdit **Stage** nebo **Unstage**, zvolit **Review index**, zkontrolovat celý index a diff, zadat zprávu a potvrdit lokální commit. |
| Diff | **head** – uložené soubory proti HEAD, **worktree** – proti indexu, **index** – index proti HEAD. Vyberte jeden soubor nebo zrušte výběr pro celý repozitář. From/To umožňuje porovnat revize. |
| Revisions | Seznam revizí, autoři, data, zprávy, identifikátory a skutečný graf historie z Gitu, lokální větve a tagy. Vybraný commit otevře Changeset nebo se použije v From/To. Historie souboru je v kontextové nabídce. |
| Changeset | Metadata commitu, seznam souborů včetně původních názvů, diff celého commitu či zvoleného souboru. Merge commit se porovnává s prvním rodičem, první commit s prázdným stromem. |
| Branches | Aktuální i ostatní lokální větve, identifikátory a počet změn. Po potvrzení vytvořit větev od HEAD nebo přepnout na existující lokální větev. |
| Blame | Autorství řádků uložených v commitu HEAD, autor a identifikátor; přechod na changeset vybraného řádku. |
| Resolve conflict | Tři vstupy přímo z indexu Git: base, ours, theirs. Editovatelný výsledek, volba celé verze, náhled změněných řádků a samostatné potvrzení uložení a stagingu. |

Unstage používá u existujícího HEAD `git restore --staged --source=HEAD`,
u prázdné větve odstraní pouze vybrané položky indexu příkazem
`git update-index --force-remove`. Obsah uložených souborů se nemaže.

Po zápisu prostřednictvím Gitu se obnoví stav repozitáře, indikátor a strom
projektu. IDE nepřepisuje živé buffery editorů. Přepnutí větve vyžaduje
uzavření všech editorů daného repozitáře, čistý index i pracovní strom,
existující lokální větev bez gitlinků a symbolických odkazů. Ignorované
soubory nepřepisuje. Neprovádí force switch, reset, mazání, vzdálené operace
ani automatické slučování.

### Ovládání blízké BitKeeperu

Git Difftool má samostatné nativní Tk okno, dva zarovnané barevné panely,
původní čísla řádků, synchronizovaný posun, výběr souboru, předchozí/další
soubor a rozdíl a záložku s patchem Gitu. Zvolte **compact** (tři řádky
kontextu) nebo **full** (úplný kontext textových bloků) a režim mezer
**exact** (přesně), **eol** (ignorovat mezery na konci), **amount** (ignorovat
změnu množství mezer) nebo **all** (ignorovat všechny mezery). Tlačítko
**Compare** zopakuje porovnání původně zvoleného rozsahu: živý HEAD/index/
uložený pracovní strom načte aktuální uložený stav, From/To a Changeset
zachovají identifikátory revizí a vybrané cesty. Další výběr v panelu VCS
otevřený Difftool nepřesměruje. Úplný kontext dodává nativní Git, nic se
nedoplňuje odhadem. Při překročení limitu se zachová předchozí patch a
zobrazí chyba. Binární, kombinované a čistě metadatové změny se
nekonstruují jako běžný text. Zarovnané zobrazení má limit 16 000 řádků
patche; původní patch je přístupný. Navigace přechází mezi skutečnými
bloky změn i v jediném velkém hunku. **Find** vyhledává doslovně vlevo,
vpravo nebo na obou stranách, volitelně s rozlišením velikosti písmen;
čísla řádků a prázdné zástupné řádky se neprohledávají. Prochází cyklicky
prvních 2 000 výskytů ve vybraném souboru. Ctrl+F, F3/Shift+F3 slouží
k hledání, Alt+Up/Down k rozdílům a Alt+Left/Right k souborům.
Operace pouze čtou a probíhají asynchronně. Git Citool obsahuje úplný seznam připravených souborů
a zprávu nad výškově nastavitelným patchem, akce Commit/Difftool/Cancel
jsou vpravo podle rozvržení nativního BitKeeper citool. Výběr souboru přejde
na jeho jednoznačnou hlavičku patche; neobvyklé názvy lze zvolit přímo v
Difftool. Náhled nemění index. Stejný Difftool lze otevřít z potvrzovacího
dialogu commitu, kde je nové porovnání kontextu/mezer zakázáno a přesný
náhled indexu se nemění. Vyhledávání a navigace zůstávají dostupné.
Revtool zobrazuje klikací graf skutečných rodičovských vazeb, seznam
revizí, podrobnosti a reference; přerušované hrany značí nezobrazenou historii.
Graf a seznam mají společný svislý posun (také kolečkem na grafu);
Enter otevře changeset vybrané revize.
Changeset má vedle seznamu souborů patch a tlačítko Difftool. Merge nabízí
synchronizovaný posun vstupů a přechod mezi značkami konfliktů ve výsledku.
Rozvržení a pracovní postup jsou inspirovány BitKeeperem, nejde o
pixelově shodnou kopii. Sémantika Gitu zůstává zachována.
Blame zobrazuje řádky CRLF bez koncového CR, ale nemění bajty souboru.
Respektuje lokální `core.autocrlf`; globální a systémová konfigurace Gitu je
záměrně izolována, proto požadovanou politiku konců řádků nastavte v repozitáři.

### Dokončení již zahájeného merge

IDE merge samo nezahajuje. Podporuje běžný dvourodičovský merge, konflikt
textu, add/add a modify/delete běžných souborů. Text je editovatelný pouze při
kompatibilním režimu, UTF-8 a obou přítomných stranách; značky konfliktu
musí být odstraněny. Binární konflikt nebo rozdíl režimu lze vyřešit přesnou
volbou ours/theirs. Chybějící strana znamená výslovně potvrzené odstranění
pouze tohoto konfliktního souboru. Malý binární náhled zobrazí až 64 bajtů
hexadecimálně, velké objekty pouze metadata. Kontrolují se původní bajty,
režim, indexové identity a metadata merge; editor je nutné uzavřít.
Při selhání stagingu se již uložený výsledek automaticky nemaže.

Po vyřešení všech konfliktů **Finish merge** zobrazí přesný strom indexu,
oba rodiče v pořadí, diff vůči prvnímu rodiči a zprávu. I shodný strom může
zaznamenat druhého rodiče. Po novém potvrzení se znovu ověří náhled,
zamkne index, zapíše přesný commit a větev se posune pomocí CAS.
Nativní `git merge --quit` odstraní pouze metadata probíhajícího merge:
nejde o zahájení merge, abort, reset ani checkout. Autostash, octopus,
squash, rebase/cherry-pick/revert, detached HEAD a nepodporované tvary
konfliktu jsou odmítnuty. Pokud commit vznikne, ale úklid metadat selže,
IDE vypíše jeho identifikátor; stav zkontrolujte mimo IDE a neopakujte commit.
Žádný automatický přepis historie, hooky, podpisy či vzdálené operace.

Backend je v `library/core/vcs-git-tools.tcl` a
`library/core/vcs-git-merge.tcl`, GUI v
`library/ui/vcs-git.tcl`. Používají stávající C17 asynchronní procesovou
vrstvu s jednotlivými argumenty, nezávislou na AI. Historie je omezena na
100 revizí, výstup jednoho příkazu a text konfliktu na 512 KiB. Při velkém
rozdílu může společný porovnávací algoritmus označit jednu širší oblast.
Kontroly nenahrazují izolaci před cizím procesem souběžně měnícím repozitář.

### Původ návrhu a licence

Nové Git GUI je původní kód IDE pod Apache-2.0. Funkční členění vychází z
nástrojů `citool.tcl`, `difftool.tcl`, `revtool.tcl`, `csettool.tcl`,
`fmtool.tcl` a `fm3tool.tcl` v adresáři `src/gui/` BitKeeperu na commitu
`31a94a6108ddc2aa95f56c71899ccbfd50a50d92`. Hlavičky všech šesti souborů
jsou Apache-2.0, byly ověřeny LICENSE a NOTICE; fm3tool navíc obsahuje
označení copyrightu Larryho McVoye. Přesná označení jsou v [anglické
dokumentaci](../vcs.md#design-provenance-and-license). Žádný zdrojový kód,
grafická aktiva ani další komponenty BitKeeperu, Gitk či git-gui nebyly
převzaty. Při budoucím přímém převzetí je nutné zachovat příslušné copyright,
LICENSE, NOTICE a označení změn.
