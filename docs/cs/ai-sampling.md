# Volitelné parametry vzorkování v chatu

[English](../ai-sampling.md) · [README](../../README.md)

V Local AI Chat otevři **Model preferences…**. Temperature, top-p, top-k
a seed jsou nezávislé nepovinné parametry. Prázdné pole se do požadavku
neposílá; vybraný lokální server ponechá výchozí hodnotu. Ve výchozím
nastavení jsou všechna pole prázdná. Nula je výslovná hodnota, nikoli
prázdné pole.

| Pole | Rozsah celého čísla | Příklad |
| --- | --- | --- |
| Temperature ×1000 | 0–2000 | `700` znamená 0,700 |
| Top-p ×1000 | 0–1000 | `875` znamená 0,875 |
| Top-k | 1–2147483647 | `40` |
| Seed | 0–2147483647 | `0` je výslovný seed |

Používej desetinné číslice bez počátečních nul (vyjma `0`), znamének,
mezer, exponentů a desetinných teček. Hodnoty v tisícinách nezávisí na
národním prostředí. Seed je požadavek, nikoli záruka determinismu;
server nebo model může parametry odmítnout nebo vykládat odlišně. IDE
neodhaduje podporu serveru, neopakuje požadavek bez parametrů ani
automaticky nepřepíná poskytovatele.

**Apply** ověří a nastaví návrh pro následující výslovné odeslání; **Cancel**
ponechá předchozí hodnoty. **Reset** vymaže pole návrhu; Apply pak vrátí
výchozí hodnoty serveru. Samostatné **Save settings** uloží použité
hodnoty do místního datového souboru verze 5. Starší verze 1–3 se načtou
s prázdnými parametry; verze 4 zachová vzorkování a nastaví text.
Starší IDE bez podpory verze 5 nový formát nepřečte. Přepnutí poskytovatele výslovně zvolené společné hodnoty
nemění: před odesláním zkontroluj zobrazené nastavení.

Při změně nastavení chatu, modelu, pracovního prostoru nebo probíhajícím
požadavku se čekající Apply odmítne; okno zavři a znovu otevři. Otevření,
Apply, Reset, uložení, migrace ani zjištění dostupnosti rozhraní nekontaktují
server. Nastavení se týká jen výslovného požadavku chatu; seznam modelů,
kontextové dotazy, lokální cílový počet tokenů, rezerva a plánování kontextu
se nemění. U staršího libai bez tohoto API neprázdné uložené parametry
zablokují Send a nezahodí se tiše. Reset a Apply je vymažou; běžný chat
s výchozími hodnotami zůstane funkční. Sestavení bez AI neobsahuje rozhraní
chatu ani tuto závislost.

Nativní most znovu ověří celočíselné rozsahy, zkopíruje parametry do
vlastnictví pracovního vlákna a použije sampling rozhraní jen pro
výslovně nastavené hodnoty. Izolované HTTP testy ověřují přesný objekt
`options` Ollama a vrchní pole llama.cpp, nepřítomnost výchozích hodnot,
odmítnutí chybných parametrů před spuštěním vlákna a chybu serveru bez
náhradního požadavku. Tk testy pokrývají neplatný, zrušený a zastaralý
návrh, výslovné ukládání a reset i viditelnou odpověď obou poskytovatelů.
Testy nekontaktují žádný externí server.


## Formát odpovědi

Stejné okno nabízí **text** (výchozí) nebo **json_object**. Druhá volba
výslovně žádá Ollama o `format: "json"` nebo llama.cpp o
`response_format: {"type":"json_object"}`, případně společně se vzorkováním.
Apply, Cancel, Reset a Save fungují stejně místně; Reset vybere text. Verze 5
ukládá formát, verze 1–4 migrují na text. Server může požadavek odmítnout,
IDE neopakuje požadavek v jiném režimu. Libai ověří úplný objekt JSON před
zveřejněním bajtů (nejvýše 1 MiB, omezená hloubka, 1024 tokenů parseru, žádné
duplicitní klíče). Chybný nebo neúplný objekt selže bez zobrazení částečného
JSON. Platný obsah zůstává prostým textem asistenta, nikoli příkazem,
schématem, spustitelnou instrukcí ani automatickou úpravou editoru.
Nejde o záruku faktické správnosti nebo shody s uživatelským schématem.

Starší libai neumí požadovat objekt JSON. Pokud je neprázdná volba JSON
uložena, Send ji odmítne, dokud není výslovně použit text. Prostý chat
a podporované vzorkování zůstávají dostupné. Seznam modelů a kontextové
dotazy se nemění.
