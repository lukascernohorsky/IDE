# Nastavení odsazení editoru

**Edit → Indentation Settings** patří otevřené záložce editoru. Vyber
šířku 2, 4 nebo 8 mezer; výchozí jsou 4. Explicitní **Indent Lines**
a **Outdent Lines** pracují s vybranými logickými řádky, případně
aktuálním řádkem. Řádek na začátku následujícího výběru se nezahrnuje.
Jedno Undo vrátí celou změnu.

- **Copy Indentation on Enter** volitelně zkopíruje přesné úvodní ASCII
  mezery a tabulátory při vložení nebo nahrazení výběru. Neprovádí
  syntaktické odhady.
- **Spaces on Tab** volitelně vloží mezery k další zvolené tabulační
  pozici pouze v úvodním odsazení. Při výběru řádků Tab a Shift-Tab
  odsazují a odsadí celý blok v jedné vratné operaci. Uvnitř obsahu
  zůstává standardní tabulátor. Opt-in vizuální šířka respektuje zoom.
- Pro Makefile, jeho známé varianty a příponu .mk jsou automatické
  mezery vypnuté; tabulátor receptu zůstává doslovný. Save As znovu
  posoudí název souboru a zachová uloženou volbu živé záložky.
- Expand Leading Tabs / Compress Leading Indentation zůstávají pevně
  na čtyřech sloupcích. Jde o výslovné konverze, nikoli změnu při uložení.

Ve výchozím stavu se Enter i Tab chovají nativně. Nastavení se
neukládá na disk a neprovádí automatické ukládání ani změnu formátu.
Po zavření záložky zaniknou její volby.

[English workspace guide](../workspace.md#indentation-settings).
