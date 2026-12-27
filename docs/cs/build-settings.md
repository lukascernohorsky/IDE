# Nastavení sestavení a spuštění

V nabídce **Project → Build Settings** lze zadat argumenty příkazů Build a Run
jako datový seznam Tcl, například `/usr/bin/make -j2`. V horní části okna je
uvedena složka projektu. Soubor `.idetasks` se načítá jako data, nikoli skript.
Příkazy se spouštějí bez shellu a je nutná absolutní cesta ke spustitelnému
souboru (na Windows nativní .exe).

- **Save** uloží nastavení jen pokud se zdrojový soubor od načtení nezměnil.
- **Reload** načte aktuální soubor z vybraného projektu; **Close** a Reload
  vyžadují potvrzení před zahozením rozepsaných změn.
- Při spuštění se čistý koncept automaticky obnoví podle uložených dat.
  Změněný koncept se nesmí tiše přepsat při změně souboru nebo projektu.
- Build, Run i Clean vyžadují potvrzení konkrétního příkazu a pracovní složky.
  Změna nastavení během potvrzení spuštění zablokuje; příkaz znovu zkontrolujte
  a potvrďte. Lze výslovně spustit i dosud neuložený koncept.
- Chybějící soubor může nabídnout výchozí make, neplatný soubor nikoli.

Kontrola souboru je optimistická, nikoli atomický zámek souborového systému.
Proces má oprávnění uživatele; nejde o sandbox ani oprávnění agenta.

[English workspace documentation](../workspace.md#native-process-and-terminal-support)
