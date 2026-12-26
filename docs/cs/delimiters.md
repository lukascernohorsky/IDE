# Navádění mezi závorkami v editoru

**Navigate → Go to Matching Delimiter** přejde mezi spárovanými
kulatými, hranatými a složenými závorkami na kurzoru či bezprostředně
před ním a zaznamená přechod do historie navigace. **Edit → Select
Enclosing Delimiters** označí sousední spárované závorky nebo nejvnitřnější
pár obsahující kurzor včetně závorek samotných. Pozici kurzoru přitom
nezmění. Neúspěšná operace ponechá kurzor i výběr.

Oba příkazy čtou pouze aktuální otevřený text, bez zápisu, diskového
přístupu nebo změny historie undo. Limit je 262 144 znaků Tcl.
Pro soubory C/C++ ignoruje přibližná lexikální analýza obvyklé komentáře
a řetězcové i znakové literály včetně raw řetězců; nejde o úplný parser
ani zpracování maker. U ostatních typů a nepojmenovaných souborů
probíhá doslovné párování, nikoli jazykově specifické zpracování komentářů.

[English guide](../workspace.md#matching-delimiters-and-enclosing-selection)
