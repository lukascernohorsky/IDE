# Vytváření souborů a složek v projektu

[English](../workspace.md#create-files-and-folders-from-the-project-tree) · [README](../../README.md)

Nad stromem projektu použij **New File** nebo **New Folder**, případně
stejné příkazy v nabídce Project. Vyber složku nebo soubor, jehož nadřazenou
složku chceš použít; bez výběru se použije zobrazený kořen. Dialog ukazuje
zachycený cíl a přijímá jedinou součást názvu. Cancel nic nezmění. Create
vytvoří jeden prázdný běžný soubor či složku, nepřepíše existující položku,
nevytváří mezilehlé složky, nic nepřejmenovává ani nemaže. Nový soubor
otevře jako prázdný editor a položku zvýrazní ve stávajícím stromu.
Ostatní karty včetně neuložených změn zůstanou nedotčeny.

Počáteční mezery, Unicode, závorky a vlnovka na začátku názvu jsou
doslovné. Kvůli přenositelnosti odmítáme oddělovače cest, řídicí znaky,
rezervovaná jména zařízení Windows, ADS, tečku či mezeru na konci,
správní jména/složky verzovacích systémů a názvy nad 255 bajtů UTF-8.
Skutečný souborový systém může mít přísnější omezení. Pokud již otevřený
editor odkazuje na stejnou cestu (i po porovnání bez rozlišení velikosti
písmen), operace se odmítne, i když původní soubor mezitím zmizel.

Změna kořenové složky, i tam a zpět, zneplatní dialog. Nativní identita
kořene a cílové složky se zachytí a znovu ověří těsně před vytvořením.
POSIX otevírá každou vybranou podsložku relativně k deskriptoru adresáře
bez následování symbolických odkazů a používá výhradní vytvoření
souboru nebo mkdirat. Windows drží ověřené handly adresářů bez reparse
pointů a bez sdílení mazání až do výhradního CreateFile/CreateDirectory.
Položku vytvořenou jiným procesem po otevření dialogu nelze přepsat.
Nejde o celosystémový bezpečnostní sandbox: jiný privilegovaný proces
může po operaci změnit jmenný prostor. Pokud se cíl následně změní, IDE
jej neotevře do nového editoru. Chyby souborového systému se zobrazí
v dialogu, nikoli jako nepravdivý úspěch.

## Filtrování projektového stromu

Nad stromem zadejte doslovnou část názvu souboru a stiskněte Filter
nebo Enter. Velikost písmen se nerozlišuje, mezery a interpunkce
zůstávají doslovné. Adresáře zůstávají viditelné; filtrované jsou pouze
soubory v otevřených složkách. Po otevření další složky se použije
aktuální filtr. Clear nebo Escape v poli filtru obnoví celý seznam;
změna projektu filtr vynuluje. Reveal skrytého souboru filtr zruší.
Před vytvořením souboru či složky, včetně již otevřeného dialogu,
filtr nejprve zrušte. Filtrování nemění soubory ani nečte jejich obsah.
