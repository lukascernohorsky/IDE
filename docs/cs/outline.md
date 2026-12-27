# Osnova dokumentu

Navigate → Document Outline zobrazí omezenou lexikální osnovu
aktuálního pojmenovaného editoru včetně neuložených změn.
Podporuje Markdown (`.md`, `.markdown`: nadpisy ATX mimo
ohraničené bloky kódu), Tcl/Tk (`.tcl`, `.tk`: kandidáty doslovných
deklarací `proc` s argumenty ve složených závorkách) a C/C++
(běžné definice funkcí na nejvyšší úrovni mimo komentáře, řetězce
a prototypy). Nejde o úplný parser jazyka; nevyhodnocuje Tcl,
makra ani podmíněný překlad. Pokročilé šablony a jmenné prostory
C++ nebo víceřádkové literály Tcl mohou způsobit vynechání či
chybnou detekci. Není prováděn kód, čteny jiné soubory,
ukládán obsah ani kontaktován poskytovatel AI.

Limit je 262 144 znaků dokumentu, prvních 500 nalezených položek
a 240 znaků názvu položky. Filtr je doslovný a nerozlišuje velikost
písmen. Go, Enter a dvojklik přejdou na logický řádek a úspěšný
přechod se uloží do navigační historie. Změna karty, obsahu,
uložení pod jiným názvem, znovunačtení nebo zavření vyžaduje
obnovu před použitím zastaralého řádku. Close nebo Escape uvolní
snímek bez změny zdrojového textu, výběru a stavu uložení.
