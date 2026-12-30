# Lokální správa verzí (IDE-06)

[English / architektura](../vcs.md) · [Pracovní prostředí](../workspace.md)

Vývojová integrace BitKeeperu a Gitu je nezávislá na AI. Nainstalujte nativní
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
worktree, alternáty a rozpracované merge/rebase či další podobné operace nejsou
podporovány pro zápis; konfliktní Git stav je viditelný.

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
je v [anglickém popisu](../vcs.md), skutečně provedené testy v [progress](../progress.md).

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

Řešení konfliktu nespouští ani nedokončuje merge. Upravuje pouze existující
třístranný konflikt běžného textového UTF-8 souboru. Před zápisem se znovu
kontrolují původní bajty souboru, HEAD i všechny tři identity v indexu.
Dotčený editor musí být uzavřený. Společný zapisovač dokumentů zachovává
kódování, konce řádků a oprávnění. Poté se výslovně připraví pouze daný
soubor; pokud staging selže, již uložený výsledek se automaticky nemaže.
Binární konflikty, konflikty přidání/mazání s chybějící verzí, rozdílné
režimy souboru a neodstraněné značky konfliktu jsou odmítnuty.
Vytvoření závěrečného merge/rebase/cherry-pick commitu zůstává mimo IDE;
běžný commit záměrně nemění metadata probíhající operace.

Backend je v `library/core/vcs-git-tools.tcl`, GUI v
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
