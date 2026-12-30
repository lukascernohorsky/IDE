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
5. **BitKeeper:** tlačítkem **BK edit** lze po potvrzení připravit sledovaný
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
Výstup je omezen 512 KiB a 30 sekundami na příkaz. Příprava je omezena na 48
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
