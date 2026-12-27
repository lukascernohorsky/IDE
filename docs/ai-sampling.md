# Optional chat sampling preferences

[Česky](cs/ai-sampling.md) · [README](../README.md)

In Local AI Chat choose **Model preferences…**. Temperature, top-p,
top-k and seed are independent optional preferences. Blank fields leave
that setting entirely absent from the request (the selected local server
retains its default). All fields are blank by default; zero is a value,
not the same as a blank field.

| Field | Accepted decimal integer | Example |
| --- | --- | --- |
| Temperature ×1000 | 0–2000 | `700` means 0.700 |
| Top-p ×1000 | 0–1000 | `875` means 0.875 |
| Top-k | 1–2147483647 | `40` |
| Seed | 0–2147483647 | `0` is an explicit seed |

Use decimal digits only, without leading zeros (except `0`), signs,
whitespace, exponents or decimal points. The fixed-point representation
avoids locale-dependent conversion. A seed is a request, not a guarantee
of determinism; a server or model can reject or interpret preferences
differently. The IDE does not infer remote support, retry without settings,
or switch providers automatically.

**Apply** validates and sets the draft for subsequent explicit Send actions;
**Cancel** leaves the previous preferences unchanged. **Reset** clears all
draft fields; use Apply to return to server defaults. The separate
**Save settings** control persists the applied values locally in version 6
of the data-only settings file. Versions 1–3 are accepted with all sampling
fields omitted; version 4 retains sampling values and defaults to text. An
older IDE without the version-6 reader cannot use the new file format. Switching providers does not silently change the explicitly
chosen common preferences: review the displayed values before sending.

If the chat configuration, model or workspace changes, or a request is active
when Apply is invoked, the pending draft is refused; close and reopen
it to review the intended settings. No Apply, Reset, Save, open, migration
or capability check contacts a provider. The settings only affect the
explicit chat request; model listing, model and runtime-context refresh,
local configured token target, reserve and context planning are unaffected.
For builds with older libai that lack this API, saved nonempty preferences
block sending rather than being silently dropped; Reset and Apply in the
dialog clears them, and ordinary default chat remains available. Builds
without AI have no chat/sampling interface or dependency.

The native bridge validates these integer limits again, copies the option
values into its worker-owned request, and only selects the sampling provider
when at least one option is explicitly set. Deterministic isolated HTTP
fixtures check exact Ollama `options` and llama.cpp top-level sampling
fields, absent defaults, invalid values before a worker starts, and server
rejection without fallback. Native Tk fixtures exercise invalid/cancelled/
stale drafts, explicit save/reset and both providers' ordinary visible
assistant responses. No external provider is contacted by these tests.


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

## Stop sequences

Use up to four Stop fields in Model preferences, in their displayed order.
Each nonempty value must contain 1–256 UTF-8 bytes. Blank fields are omitted;
leaving all fields blank does not send an empty stop array or clear server
defaults. Spaces are literal, including initial/trailing spaces. Type
`\n` for LF, `\r` for CR, `\t` for TAB, and `\\` for a literal backslash.
These four escapes are the only substitutions; brackets, dollar signs and
quotes remain literal. Other ASCII control characters, NUL, DEL, malformed
UTF-8, duplicate sequences and oversize values are rejected.

Apply changes the next explicit Send. Cancel keeps the previous values,
Reset clears the drafts, and Save settings persists the applied list in
version 6. Versions 1–5 migrate to an omitted list without changing sampling
or response format. Provider switching preserves the preference. The worker
copies validated bytes and sends a stop array together with any selected
sampling/format fields: Ollama places it in `options.stop`, llama.cpp in
top-level `stop`. The client does not truncate returned text, infer triggers,
repeat the request without stops, or contact a provider just to apply settings.
A server may reject or ignore these preferences; JSON object mode still
requires a complete valid object if a stop makes output incomplete.

Older libai versions lack the stop API. A saved nonempty list blocks Send
until all Stop fields are cleared and applied. Text and other supported
preferences remain independent. Stop strings are stored locally in the
data-only settings file, so do not use confidential values.
