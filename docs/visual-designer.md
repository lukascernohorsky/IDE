# Visual interface designer (hierarchy editor and persistence, visual canvas planned)

## Scope and architecture
Add an IDE-native designer written in Tcl/Tk with C services where needed. A shared, versioned and non-executable JSON document (.ideui) describes a typed widget tree, stable IDs, layout constraints, properties, events, resources and target capabilities. Target adapters provide widget catalog, validation, layout, preview and deterministic code export. Target-specific metadata must round-trip; no implicit lossy conversion between GUI, TUI and web. Keep runtime dependencies of generated applications independent of IDE.

## Shared visual editor
- Palette grouped by widget type; drag/drop into nested containers, selection/multiselect, alignment, snapping, resize handles, reorder, copy/paste, delete, undo/redo.
- Canvas, hierarchy/DOM tree, property inspector, event editor, layout inspector, code preview and diagnostics; keyboard-accessible alternatives to mouse operations.
- Save/reopen, reusable components/templates, custom widgets via plugins, themes, resource management and localization keys.
- Show layout constraints and invalid states rather than silently forcing absolute positioning. Stable IDs and human-readable deterministic serialization suitable for BitKeeper and Git.
- Separate generated files from handwritten callbacks/behavior. Do not overwrite user code when regenerating. Import only supported subsets and report limitations; arbitrary code is not round-trippable.
- AI may read/edit designs or generate callbacks only within the configured permissions and review gateway. Opening a design never evaluates its contents or launches commands.

## Native GUI target
Initial target Tcl/Tk 8.6 and 9.x, including Tk and ttk widgets: windows, frames, labels, buttons, entries, comboboxes, check/radio buttons, text, lists, trees, notebook, paned windows, canvas, menu, scrollbars and dialogs. Support grid/pack/place with per-container manager rules, row/column weights, padding, minimum sizes, resizing and focus order. Prefer grid for adaptive layouts; optional place for absolute positioning. Real Tk preview and standalone Tcl/Tk source output; optional C embedding skeleton. Later optional GTK/Qt or other toolkits through adapters, not mandatory core dependencies.

## Terminal UI target
Design in character cells, not pixels; selectable terminal size (80x24, 120x40 or custom), resizing, min sizes, alignment, border, color and Unicode display-width rules. Palette includes labels, input fields, buttons, check/radio, lists, tables, menus, forms, panels, progress bars, status line and dialog. Focus traversal, keyboard shortcuts, terminal capability checks and optional mouse. Initial standalone C17/ncursesw export with menu/form/panel when available. Preview simulated canvas and real PTY; restore terminal on exit/error. Later optional PDCurses or other adapters after verifying platform capabilities. Terminal backend availability differs by target OS.

## Web target
Semantic HTML5 palette: structural elements (header, nav, main, section, article, footer), headings, text, links, images, icons, cards, buttons, form controls, tables, lists and reusable components. DOM tree, element attributes, CSS box model, typography, colors, borders, spacing, CSS variables and classes. Flexbox and Grid, responsive breakpoints with phone/tablet/desktop/custom viewport; visual editing updates constraints and DOM order rather than relying on pixel coordinates. Preview hover/focus/disabled states and responsive sizes; accessibility labels, keyboard navigation, contrast checks and semantic landmarks.
- Export standalone HTML, CSS and JavaScript with no mandatory framework or runtime. Separate generated markup/styles from user-authored behavior; optional template/framework adapters (including Zotonic templates) later.
- Live preview via optional platform WebPreview or external browser; actual browser rendering is authoritative, not a Tk approximation. No mandatory Gecko. Explicit preview permission for executing local JS; isolate untrusted content, do not automatically fetch remote assets or expose local credentials.
- Import supported static HTML/CSS subset without executing JavaScript; preserve unsupported content separately or report it. No promise of arbitrary HTML/CSS/JS round-trip.
- Local assets and reusable components; form validation and event binding without hard-coded backend service.

## Delivery and gates
1. #10 shared model, validation, drag/drop canvas and inspector, persistence/undo tests.
2. #11 Tk/ttk adapter, actual preview, standalone Tcl output with layout/resize and escaping tests.
3. #12 ncursesw adapter, cell-based preview and PTY-tested C export.
4. #13 web adapter, semantic responsive layout, standalone HTML/CSS/JS export, real browser preview at several widths, accessibility and escaping tests.
Milestone 0.6; prototypes may be developed earlier once editor/workspace foundation is stable. All three are required before the milestone is complete. Test on supported platforms, including touch-friendly editing on Android/ChromeOS where feasible; desktop mouse is primary and keyboard alternatives required. The internal model foundation below is implemented; the full visual editor and all three adapters remain planned.

## Internal model foundation (first #10 step)

`library/core/designer.tcl` is loaded by the actual IDE in both native headless and GUI modes. It defines a version-1 internal model with a target (`gui`, `tui`, `web`), stable ASCII identifiers, an ordered rooted tree, typed simple properties/layout, callback identifiers, resources and literal target metadata. The initial palettes are limited to explicitly listed types and containers. The root and each parent are validated, duplicate or unknown fields are rejected before Tcl dictionary normalization, sibling order is deterministic, and missing/orphan/cyclic/over-depth nodes are refused. GUI siblings cannot mix explicit geometry managers. Maximum 512 nodes, depth 64, 1 MiB document and 4096-byte literal values; no NUL. Metadata is never interpreted as an expression, resource path or command.

Pure operations `new`, `add`, `move`, `remove`, `set_field`, `normalize`, `validate`, `serialize_internal` and `parse_internal` return new values. The previous value is retained on an invalid edit. Internal Tcl list roundtrip is literal data only, tested with Unicode, brackets, dollar signs and braces. The internal Tcl representation remains separate from the JSON file format. The persistence layer below implements explicit save and load; render, preview, export, drag/drop, visual inspector and undo are not implemented. Full adapter catalogs, target-specific layout semantics, GUI editor and undo follow separately.

Headless Make, CMake and installed executable run `tests/designer.test`; this proves current data operations and explicit persistence, not native GUI or generated application behavior. No new runtime dependency.

## Version-1 .ideui persistence (second #10 step)

The native IDE now provides `::ide::designer::serialize_json`,
`parse_json`, `load_file` and `save_file`. These are explicit model
APIs, not an automatic editor or preview. The UTF-8 JSON object has
numeric version 1, target/root strings, an ordered nodes array, resource
and metadata objects. Each node has a stable ID, type, parent (JSON null
only for the root), properties, layout, events and metadata. Boolean
properties use JSON true/false, integer properties and layout dimensions
use JSON numbers, and textual values, resource references and callback
identifiers remain strings. Serialization is deterministic, with one
widget per line and stable object field order. Unknown or duplicate keys
(including escaped equivalent keys) and incorrect JSON types are refused
before normalization.

The existing bounded C JSON parser is built into the IDE under a distinct
private symbol, including AI-disabled builds. It validates raw UTF-8 and
syntax, then returns typed literal data to Tcl. Bounds are 1 MiB UTF-8,
65,536 tokens, 32 JSON nesting levels, 512 model nodes and 64 tree levels.
The serializer enforces the same byte and token budgets; values remain
subject to the existing model limits. File writes use a complete temporary
sibling followed by a rename, after model validation. Opening a document
does not evaluate callbacks, execute code, or load resources. There is no
new runtime dependency.

The 26 designer regressions cover actual JSON roundtrips across GUI/TUI/web,
Unicode and escaped characters (including supplementary code points),
typed data, stable serialization, bounds, duplicate fields and explicit
file save/reopen with preservation of the old file after an invalid edit.
Local GNU/BSD Make AI on/off and installed executable pass; strict CMake
AI-off 10/10 and AI-on 28/28 against the exact external libai candidate
also pass. These are headless/local results, not native GUI or export
qualification. The visual canvas, inspectors, undo/redo and target
adapters remain next steps.

## Interactive hierarchy and inspector (third #10 step)

Open **File → New Form → GUI, TUI or Web**, or **File → Open Form**
for a version-1 `.ideui`. A separate Tk window displays stable widget
IDs and types in a hierarchy. Select an item or enter a parent ID, then
choose a type, enter a unique ID and optional sibling rank, and use
**Add child**, **Move selected** or **Remove selected**. The inspector
lists the selected field group (properties, layout, events or metadata).
Enter a key and value and explicitly press **Apply** (or **Remove field**); invalid edits
leave the model and history unchanged. Closing or replacing a modified
form, or quitting the IDE, requires confirmation.

Undo and redo retain up to 32 validated snapshots; new edits after undo
discard redo history. Save writes a complete temporary sibling and
checks the exact bytes originally read before replacing the current file.
Save As requires a new filename; a changed or removed original cannot
be silently replaced. Literal model data is never executed or rendered
as target code. These are hierarchy and property editing tools, not
drag-and-drop rendering, actual target preview, or code export.

The headless editor regressions cover history, literal model edits,
saved state, external changes and new-file preservation. Native Tk
regressions exercise real menus and controls, save/reopen and dirty
closure. Full target preview and adapter export remain separate work.

## Native Tk snapshot preview (first #11 step)

In a GUI form, choose **Preview**. The separate Tk window displays the
current validated snapshot as real Tk/ttk widgets. It is not a generated
application and never runs event identifiers, opens resource paths, or
writes the model. Visible entry values and control state are local to the
window. Edits, undo/redo, opening a different form or closing the editor
invalidate the preview. This section describes the GUI adapter; see the TUI milestone below. Web source review and initial export are described below; real browser preview remains planned.

The preview supports the bounded native catalog, nested frames, notebook
pages and horizontal/vertical paned frames. Normal container children
inherit their explicit sibling geometry manager (default grid). The
implemented subset is grid row/column/span/weight/padding, vertical pack
with padding and place x/y/width/height in pixels; notebook/paned children
must be frames, and use the container's own geometry. Each live control has
a generated numeric Tk path, not the model ID. Hidden containers omit their
subtree. Unsupported properties/layout fields stay in the model and are
counted in the preview notice. The adapter limits a preview to 128 widgets
with bounded dimensions, padding and coordinates; larger documents remain
editable. There is no event or resource adapter, scroll linkage, adaptive
layout editor or Tcl source export yet. Headless plans and native Tk tests
are distinct qualifications.

## Deterministic standalone Tcl/Tk export (#11)

In a GUI form, choose **Export Tcl/Tk** and a `.tcl` destination.
The exported source is self-contained: it contains the same fixed
allowlisted widget/layout renderer used by the native preview, and
the validated plan as portable ASCII-encoded UTF-8 data. Base64 encodes
data, not instructions; there is no eval of the plan. Non-ASCII labels,
Tcl brackets, dollars, braces and escaped text survive unchanged even
on hosts whose default script encoding is not UTF-8. Resources,
event identifiers and metadata are not executed or loaded; the form's
`.ideui` is the canonical human-readable document.

Run a generated GUI directly with an installed Tcl/Tk 8.6 or newer:

    tclsh form.tcl

For handwritten behavior, source the separate generated file and
explicitly build the UI. The returned dictionary maps stable model IDs
to actual Tk widget paths; for example, if the form has a button named
`saveButton`:

    source -encoding utf-8 form.tcl
    set widgets [::ide_generated_form::build .]
    [dict get $widgets saveButton] configure -command {puts "Saved"}

Opening the form or exporting it in IDE does **not** run this source.
A sourced generated module itself defines the UI without building it
unless explicitly launched as the application's main script. Keep the
handwritten application in a different file; export does not edit it.
Identical generated source is a no-op on re-export. In the current
designer session, explicit regeneration of a previously exported file
checks its exact saved bytes again before replacing it via a complete
temporary sibling. Edited, unrecognized or nonregular files are refused;
after reopening a form, choose a new filename if the previous output
differs. This is optimistic local-file checking, not a race-free lock.

The supported widget/layout subset is the same as the preview. Neither
export nor preview implements model-defined handlers, resource fetching,
drag/drop, advanced focus management or interactive TUI/web rendering. The native
test runs an exported inert fixture in a separate ordinary Tcl/Tk process
without the IDE, and checks literal controls, callback nonexecution and
actual resize. Local headless tests cover determinism, exact plan
roundtrip, new-file protection and safe regeneration.

### Listbox, combobox and terminal list choices

Use the inspector's **properties** field, **Key** `items`, and enter
literal Tcl-list data, for example `Alpha {Beta two} Gamma`. Choose the
initial selected label using `value` (for example `Beta two`); leaving
it empty selects the first item. The data is parsed as a list, never
evaluated as Tcl code. There must be 1–32 unique, nonempty single-line
labels of at most 120 characters each; the existing model byte limit
also applies. An initial value that is not in the list is rejected.
Native GUI listboxes and readonly comboboxes use real Tk controls in
both preview and standalone export. Without `items`, the prior
single-value behavior is unchanged.

### Native and terminal tables

Add a GUI `treeview` or TUI `table`. In the inspector, set the
`properties` key `columns` first, for example `{Item name} Qty`, then
`rows` as a literal list of rows, for example `{Tea 2} {{Coffee beans} 1}`.
There may be 1–8 unique nonempty headings and at most 32 rows, each
with exactly one cell per heading. Headings are limited to 80 characters
and cells to 120; empty cells are permitted, but control characters and
the existing model byte limits are enforced. The data is not evaluated.

The GUI adapter uses actual Tk treeview headings and values with generated
stable column and row IDs in both preview and exported Tcl source.
Selection is local. Click an enabled column heading to sort naturally
ascending, descending, then restore the original row order. The arrow
indicates the current direction; selecting another column starts ascending.
Equal keys retain their original row order, and the selected row ID is
preserved. Sorting changes only the running view, not the model or exported
source. Disabled tables are not selectable or sortable. The TUI adapter
renders a static title, aligned headings, separator and rows using fixed
one-cell Latin text. The default table height is three lines plus the
row count. A too-narrow or too-short rectangle is refused rather than
dropping cells; use a larger field as needed. Interactive row editing,
sorting and scrolling in TUI, and custom behavior remain planned. Without
columns or rows, the original placeholder remains.

## Terminal cell snapshot and standalone C export (#12)

Choose **File → New Form → TUI**, edit the root `width` and `height`
(80x24 by default, 120x40 supported, custom 20–200 columns by 5–80 rows),
and choose **Preview**. The read-only fixed-width text view shows the
exact exported cells. Use the existing inspector to set `x`/`column`
and `y`/`row` (do not mix aliases), `width`, `height`, `padx` and
`pady`. Dimensions in layout override properties. Children are positioned
relative to the inside of a panel or form; unspecified coordinates flow
vertically in declared sibling order. Sibling overlap (including margins)
and out-of-bounds rectangles are rejected. Hidden containers suppress
descendants. The IDE snapshot remains static. A clipped label is visible
in the preview with a count; export refuses clipped fields.

**Export C/ncurses** explicitly writes a standalone `.c` file. Like
Tk export, it does not overwrite unrelated or externally changed output;
a known identical file is a no-op and current-session generated bytes may
be explicitly regenerated. Display cells are numeric Unicode literals,
never C syntax, callback code or formatting directives. The generated source is
independent of IDE, does not execute resources or user behavior, and
has a fixed screen with a small-terminal notice. Resize redraws the
canvas and preserves interactive state. Tab and Shift-Tab traverse visible,
enabled buttons, entries and choices in design order, wrapping at either
end. Space or Enter toggles the focused checkbox or selects a radio.
Radio controls with the same direct parent form one group; inconsistent
multiple initial selections are rejected. A terminal list with `items`
defaults to one heading row plus one row per item. Set a smaller `height`
(at least two rows) to create a scrolling viewport; the initial selection
is visible and Up/Down scrolls only as needed without wrapping. The current
item is marked with `>`; disabled lists are skipped. Selection and viewport
survive resizing and focus changes. All items, including off-screen items,
must fit the list width and the supported terminal alphabet. Tables and
menus remain planned. Disabled parents disable their
descendants. The entry accepts printable ASCII and precomposed Latin letters
at the end of its bounded
value, Backspace deletes the final character, and the placeholder fallback
is used as initial displayed text. Escape quits; q/Q quits outside an
entry and also in the small-terminal notice. The button receives focus
but does not run a callback. All edits are temporary process-local state:
the .ideui design and source are never rewritten. The one-cell renderer
supports printable ASCII and precomposed Latin letters from the bounded
U+00C0–U+017F alphabet (excluding multiplication/division signs). On Unix
the wide ncursesw runtime verifies each cell with the active locale's
`wcwidth` before taking over the terminal, and validates incoming cells.
Use a suitable UTF-8 locale for Czech or other Latin accents. Combining
marks, unsupported characters, CJK, emoji and control sequences are
rejected rather than miscounted. The original .ideui model preserves its
Unicode text unchanged; Windows wide-cell terminal support is not qualified.

On Unix with the C compiler and system ncursesw development package:

```sh
cc -std=c17 $(pkg-config --cflags ncursesw) form.c -o form \
  $(pkg-config --libs ncursesw)
./form
./form --dump
```

The optional `IDE_TUI_DUMP_ONLY` compile define provides only the UTF-8
screen dump without curses, independently of the current locale.
It is not terminal runtime qualification.
The main IDE gains no dependency on ncursesw. Advanced entry editing,
menus/forms, general Unicode display width, colors, adaptive cell layout, mouse
and Windows/Android terminal backends remain open; #12 must not be closed
for this milestone. The PTY qualification checks real key input, changed
state, resize preservation, and terminal restoration on Linux.

## Initial standalone web markup and source review (#13)

Choose **File → New Form → Web** and use the shared hierarchy and
inspector. **Review HTML** is an explicit, read-only snapshot of the
actual exported source; it is not a browser or visual preview. Editing
the model invalidates the snapshot. **Export HTML** writes one portable
UTF-8 .html file with inline generated CSS and no IDE or framework
dependency, external URLs, scripts, or model event handlers.

The initial catalog maps structural widgets to semantic HTML5, including
header/nav/main/section/article/footer, heading (first visible heading
h1, subsequent headings h2), text, buttons, input, textarea, list/item
and table/row/cell. Table row groups and list nesting are explicit;
invalid nesting, multiple main landmarks and nested forms are refused.
An image is an inert accessible placeholder and a link has no destination.
A label's name can name a sibling input or textarea ID; otherwise
it is literal inline text. Inputs have accessible names even if no
associated label exists; disabled controls and hidden subtrees are
respected. The root's language metadata is a validated language tag
(default en; for example cs-CZ). Single-line inputs refuse line breaks;
textarea values support multiline text.

Set a flow container's layout.manager to flow, flex or grid.
This is the container's child layout (not a child's absolute position).
Flex wraps; Grid auto-fits columns and becomes single-column at narrow
widths. Width caps width, height sets a minimum height, and padx
and pady are bounded padding in pixels; layout values override
properties. Other fields, resources and callbacks remain in the model
and the source review reports the count not exported. There is no
pixel-positioning or responsive breakpoint editor yet. A restrictive
document CSP blocks external assets, scripts and form submission.
Keep handwritten behavior separate; the export neither interprets
metadata nor silently adds application code.

As with Tcl/Tk and C output, an identical export is a no-op; an explicit
regeneration may replace only the exact prior bytes remembered in this
session. Other existing or modified files are refused. The seven new
headless tests exercise semantic structure, UTF-8/escaping, validation
and preservation, and a native Tk case checks the actual review/export.
For later independent browser qualification, generate an inert sample:

    IDE_WEB_FIXTURE=/path/to/new-form.html ./native-build/ide --headless --script tests/designer-web-fixture.tcl

Actual independent HTML parser checks are not equivalent to browser
responsive layout, keyboard focus or accessibility verification. No
browser has yet been qualified for this candidate; no automatic browser
launch, JavaScript output, assets, import, full DOM/style editing or
drag-and-drop is claimed. Issue #13 and milestone 0.6 remain open.

### Typed semantic web form controls

Set `inputtype` on an `input` to `text` (default), `search`, `email`,
`tel`, `url`, `checkbox` or `radio` (see grouped controls below). The
default text input remains unchanged.
These are native HTML controls, not simulated Tk widgets. `value` and
`placeholder` are literal strings; checkboxes and radios instead accept boolean
`checked` (0 or 1); checkboxes use `on` when their value is absent. `required`
(0 or 1) applies to input, textarea and select; `readonly` applies only
to the text-like inputs or textarea. Readonly and required cannot both
be enabled. `enabled=0` disables native controls, including inherited
container state. No file, hidden, image, button or submit input types
are accepted by this property.

Add a `select` with `items` as a literal list of 1–32 unique nonempty
single-line labels of at most 120 characters, such as `Praha {Brno okolí}`.
A matching `value` chooses one item; an absent or empty value selects
its first item. The literal label is also the escaped option value.
Complete the list before review or export. A `label` can name a sibling
select, input or textarea ID through `name`; visible labels may not
refer to hidden controls. When no visible nonblank label is associated,
the adapter supplies the accessible name from text, title, name or ID.
All text and attributes remain escaped data with the restrictive CSP;
no form action, navigation, script, resource or network submission is
created. Review HTML is source-only and export is standalone UTF-8;
actual browser rendering and native validation are not yet qualified.

### Native web grouping and textarea dimensions

A `fieldset` is a native semantic group. Add an optional `legend`
as its first direct child; this is a text-only element with no children.
When its legend is absent, blank or individually hidden, the exported
fieldset gets an accessible name from its title or ID. A disabled
fieldset is emitted as native disabled, and the same inherited disabled
state applies to the whole rendered subtree. Use ordinary child layout
on the fieldset (flow, flex or grid); actual browser layout is still
unqualified. Nested forms remain forbidden.

For an `input` with `inputtype=radio`, specify nonempty literal `name`
and `value`, then optional `checked` and `required` booleans. Radios
with exactly the same name and form owner belong to the same native
HTML group, even across different fieldsets or containers. Outside
forms, equal names share the ownerless group. The adapter refuses
repeated values, more than one checked member in a group, or an
individually hidden checked radio. Hidden ancestors omit their subtree;
all group members are considered in validation. No callback or script
implements grouping; options are actual radio controls. Separate forms
may use the same names, values and initial selections independently.
Use `textrows` (1–40) and `textcolumns` (1–120) on textarea to emit
native rows and cols. Both are optional; previous defaults and multiline
literal values remain unchanged. The source-only export still has no
form action, external resource, script or network transport.

### Adaptive native GUI grid

The GUI layout inspector accepts independent integer `rowweight` and
`columnweight` (0–100), plus `sticky` (any combination of n, s, e, w,
or empty to center). Explicit directional weights override the old
`weight` shorthand on that axis, including zero. The shorthand continues
to set both axes. Each spanning widget contributes its weight to every
occupied track; the maximum visible request for each track wins
independently of sibling order. Hidden widgets do not request space.
Weights remain local to each container. Other geometry managers retain
their existing behavior; unsupported fields are reported, not executed.
For an expanding editor, choose sticky=nsew and positive row/column
weights, with rowweight=0 for a fixed toolbar. Preview and standalone
Tcl/Tk export share the same renderer; resize does not change the model.

### Native GUI scrollbars

On a scrollbar set the optional `orientation` property to `vertical`
(the default) or `horizontal` and `scrolltarget` to the stable ID of its
sibling widget. Text, listbox, treeview and canvas support both axes;
entry supports horizontal only. Horizontal binding switches text
wrapping off so long lines can scroll. One visible scrollbar may claim
each target axis; missing, inappropriate, non-sibling or hidden targets
for visible bars are rejected at preview/export. Rebind or remove a
scrollbar when moving/deleting its target. Canvas requires a nonempty
scrollregion for visible scrolling. An unbound scrollbar retains its
previous vertical default and no command. Existing 'name' and 'value'
properties are not reinterpreted. Both preview and standalone Tcl/Tk
export use the same reciprocal native scrolling callbacks and remain
inert with respect to user-supplied scripts.

The coordinated qualification candidate uses libai #105 (proven checkout
`3e75ef5b504db1c3ae2bdf722847e05bc4080414d702385e742690077054cbbf`,
tree `1a1efce954fddacd8cc17aa4d45a75b8bce002695f8c177c93cf689efdd151a9`)
in the AI-on lanes only. Local GNU and BSD make each passed 77/77
designer cases in both AI modes; CMake passed 10/10 with AI off and
28/28 with the physically relocated #105 package. The real graphical
scrollbar interaction and standalone generated Tk runtime remain
pending hosted qualification; the headless tests do not replace them.

### Native keyboard tab stops

Set the optional boolean `tabstop` property to `0` to skip an
interactive GUI control during Tab/Shift-Tab traversal, or `1` to include
it when enabled and visible. It is supported for buttons, entries,
check/radio buttons, text, lists, comboboxes and table treeviews. Omit
the property to preserve native Tk defaults. Native traversal follows
the generated widget hierarchy and sibling order; it skips hidden
controls and disabled controls even when the flag is set. This applies
both to preview and standalone Tcl/Tk export. It does not install custom
key bindings, change text widget editing keys, move current focus, or
execute callbacks from model text. The property is not supported on
noninteractive widgets, placeholder treeviews, TUI or web forms.

### Native labeled groups and separators

Use `labelframe` in a GUI form to group controls visually while retaining
independent child layout and grid weights. The heading uses `title`, then
`text`, then the widget ID; optional `labelanchor` positions it around the
border (nw, n, ne, en, e, es, se, s, sw, ws, w, wn; default nw). The
container expands like a frame and can contain nested controls or groups.
Notebook and paned pages still require ordinary `frame` children; place
a label frame inside a page. Use `separator` as a leaf control with
`orientation` horizontal (default) or vertical. In grid, default sticky
is ew for horizontal and ns for vertical; explicit sticky overrides it.
Both elements are actual ttk widgets in preview and standalone export.
Hidden groups hide their entire subtree. Captions are literal Unicode
text and no model callback is executed. No new runtime dependency.

### Notebook startup page and split orientation

For a native `notebook`, set `selectedtab` in the properties inspector to
an existing direct `frame` child ID, not its title or position. The preview
and generated standalone form select that page when rendered. Reordering
pages preserves the choice. Missing, moved, non-page or individually hidden
choices are rejected by preview/export; remove the property or set it to an
empty value to keep the native first-visible-page default. A hidden notebook
still omits its whole subtree. Later interactive tab switching is local to
the rendered form and does not edit the model.

For `paned`, `orientation` accepts `horizontal` (the unchanged default) or
`vertical`. Each direct frame child retains its existing `layout.weight`
(0–100; default 1), including zero for a pane that does not receive additional
space. Model data is not evaluated as Tcl. Preview and standalone export use
the same validated numeric widget slots and native ttk controls.

### Native radio groups

For a native `radiobutton`, optionally set `value` to a nonempty
literal string, then set `radiogroup` in the properties inspector to
a bounded identifier (for example `mode`). Radios with the same group
under the same immediate parent share a local native Tk variable.
Use different values for all members, including hidden ones. Optional
`selected` is a boolean (0 or 1); at most one member may be initially
selected, and it may not be individually hidden. A group with no
selected member starts with no selection. A disabled radio may be
initially selected, but cannot be chosen interactively while disabled.
A hidden ancestor still omits the whole subtree. Use separate group
names for multiple independent groups in one container; identical group
names under different containers are independent.

Remove `selected` before removing or emptying `radiogroup` to return
to the previous independent-radio behavior. That behavior remains the
default for existing models. Preview/export reject contradictory group
values or selections before creating widgets. Interaction updates only
the rendered form, never the saved design; reopening preview restores
the initial selection. Standalone forms use the same renderer, and
handwritten application code may access the shared native variable
through a radio's `-variable` option. Group names are not Tcl variable
names; numeric widget slots and native container paths form the variable
key. Values remain literal Unicode text, with no model callback execution.

### Native numeric controls

The GUI catalog includes a native `spinbox` with optional `minimum` (0),
`maximum` (100), `increment` (1) and `value` (initially the minimum),
plus `width`, `enabled`, and `tabstop`. Enter canonical nonnegative
integers between 0 and 65535. Minimum must be below maximum; increment
must fit the range and the initial value must be within its bounds.
The native readonly control accepts arrow changes without wraparound;
a disabled spinbox does not accept user changes.

A native determinate `progressbar` accepts `maximum` (100), `value` (0),
`orientation` (horizontal or vertical, default horizontal) and `length`
(1–1024 pixels, default 100). A vertical bar defaults to grid sticky ns;
horizontal defaults to ew. Both controls share the native preview and
standalone export renderer. Rebuilding restores the initial model values;
handwritten application code may explicitly update the generated widgets.
No model callback is executed and no new dependency is required.

### Semantic table captions, headers and heading levels

Use an optional literal `caption` as the first direct child of a web
`table`, before its `row` nodes. Within each row choose `headercell`
for a simple header and `cell` for data. The header uses native
`th scope="col"` by default; set `headerscope` to `row` for a row
header. Captions and header cells are text-only leaves, and invalid
parent/order combinations are rejected at export. Captions sit outside
the generated tbody. Advanced spanning and explicit ID-linked headers
are not implemented. Existing tables containing only data cells remain
valid and retain their native td elements.

A heading may explicitly set integer `headinglevel` to 1–6, yielding
h1–h6. Unspecified headings preserve the original first-visible h1 /
later h2 rule; set the desired levels explicitly for an authored outline.
Review your hierarchy and table headers for accessibility; this does not
constitute browser or assistive-technology qualification. HTML review
remains passive and export introduces no script or external requests.

### Accessible field help and text limits

Add a nonblank `text` node as a sibling of an input, textarea, select
or button, then set the control's `describedby` to that text node's stable
ID. The exporter generates an aria-describedby reference to the
paragraph. This supplies additional help, not a replacement for the
control's accessible label. Missing, blank or non-sibling descriptions
are rejected; visible controls cannot refer to an individually hidden
paragraph. The description cannot be an arbitrary HTML fragment or URL.
An otherwise unnamed button gets an accessible name from its title or ID.

Textual inputs (text, search, email, tel and url) and textarea may specify
integer `minlength` (0–4096) and `maxlength` (1–4096), with minimum no
greater than maximum. These map to native browser attributes. They do
not trim the stored initial value or promise that it satisfies browser
validation, and no submit action is generated. Checkbox, radio, select,
other targets and malformed bounds reject these properties. Existing
controls without constraints retain their defaults.

### Native numeric inputs and sliders

Set a web input's `inputtype` to `number` or `range`. The latter
is a native browser slider. Reuse the integer properties `minimum`
(default 0), `maximum` (default 100) and `increment` (default 1);
the initial value defaults to the minimum. The explicit value remains
a string in the design file, but must be a canonical decimal unsigned
integer, from 0 to 65535. Bounds must increase, the increment must fit
the interval, and the initial value must be within the bounds and on
the step grid starting at the minimum. The exporter emits native
min/max/step/value attributes; it never silently clamps or rounds the
initial value. Negative or fractional values are not supported in this
initial numeric stage.

A number input supports the existing label, help, required and readonly
properties. A range input supports labels, help and disabled state but
rejects required, readonly and placeholder (unsupported by native
range elements). Neither numeric input supports checked or textual
length constraints. Existing GUI spinbox and progress bar semantics
and default web text input behavior remain unchanged. Set type and
value deliberately; editing invalid intermediate combinations is refused.

Web review stays a read-only HTML snapshot. The standalone export uses
native controls, with no script, external resource or submission action.
Actual browser and assistive-technology qualification remain separate.

### Responsive web container layout controls

Select a flow container (e.g. main, section, div or form), switch the
inspector to **layout**, and first set manager to grid or flex. Then
apply these optional layout fields:

| Field | Applies to | Values |
| --- | --- | --- |
| webcolumns | grid | 1–6 equal-width columns, otherwise auto-fit |
| webgap | grid, flex | 0–64 pixels of gap |
| webalign | grid, flex | start, center, end, stretch (cross-axis alignment) |
| webdirection | flex | row or column; default row |
| webjustify | flex | start, center, end, between, around, evenly (main-axis distribution) |

The generated CSS uses fixed classes and bounded values, not arbitrary
CSS supplied by the designer. Explicit grid columns use equal tracks;
all grids, including explicit ones, collapse to a single column at the
existing viewport breakpoint (36rem). Column-oriented flex avoids the
wide-row child basis at that breakpoint. The default auto-fit grid and
wrapping flex continue to work when fields are absent. These settings
never reorder DOM nodes or alter label associations, and nested
containers retain independent settings. Actual behavior at differing
viewport and container widths needs browser qualification.

Remove incompatible fields before changing the manager; the inspector
rejects invalid intermediate combinations without changing the model.
The source review remains passive and export adds no scripts,
external resources, or submission destinations.

### Native grouped and multiple selection controls

A web select can use either its original literal `items` list (and
optional single `value`), or explicit child widgets. To use the latter,
leave items and the select's value unset. Add `option` directly to
select, or add an `optgroup` beneath select and its option children.
Use properties.text for each visible option or group label. An option's
optional value is the literal submitted-value representation (default:
its text); values must be unique across all options in the select,
including hidden options. Empty value is permitted, e.g. for a disabled
initial placeholder. All group labels must be unique; labels are
nonblank, and labels/values are single-line, at most 120 characters.
The explicit tree supports 1–32 options in total.

Set `optionselected` to 1 on an initial choice. With the optional select
property `multiple` set to 1, any number of visible options may start
selected, including none. Otherwise at most one explicit selection is
permitted; absent one, the first visible enabled option (or first
visible option when all are disabled) is selected. A selected disabled
option is allowed for a placeholder; hidden initial selections are
refused. An individually hidden group omits its whole subtree. Use
`selectrows` 1–16 on either mode to request the native size attribute.
A disabled choice/group emits native disabled; a disabled select
disables its explicit descendants. Existing literal list mode remains
unchanged and does not permit multiple selection.

The palette and tree editor expose option and optgroup; build the
tree before reviewing/exporting, since incomplete or mixed trees are
refused. Stable labels/help remain associated to the outer select.
Native browser controls are generated as data-only HTML; there is no
submission action, script, or external resource. Interactive browser
and accessibility behavior are not yet qualified.

### Native local disclosures for optional information

Add a `details` container for optional help, advanced settings, or a
long form's secondary fields. Its first direct child must be a
`summary` with a visible, nonblank one-line text label (1–120
characters); the summary is text-only. Content follows it in the
normal tree, including nested details and ordinary form controls.
Set the details property `expanded` to 1 for an initially expanded
section, or leave it unset / set 0 for an initially closed section.
The browser's native details/summary widget provides local toggling;
no script, callback, external resource or submission action is added.

The summary cannot be disabled or individually hidden. Disabling a
details container or an ancestor disables contained form controls,
but the native disclosure toggle remains usable so the content can
still be inspected. Hiding the details container omits the entire
subtree. Layout manager fields do not apply directly to details;
use an inner div with flow, flex or grid for custom content layout.
Malformed or incomplete summaries are refused during review/export.
The expansion state is an initial literal property only; browser-local
changes are not written back to the IDE. Browser keyboard and
assistive-technology qualification remain separate.

### Native read-only progress indicators and meters

Add a `progress` element for a task's completion and a `meter` for a
measured quantity in a bounded range. Both use native HTML elements
without scripts, requests, form submission, or polling. The values
are snapshots from the design, not live monitoring data.

For progress, `maximum` defaults to 100. A missing `value` produces
native indeterminate progress; an explicit value must be an integer
from 0 to maximum. Meter `minimum` defaults to 0, `maximum` to 100
and a missing value to minimum. Optional `meterlow`, `meterhigh`
and `meteroptimum` describe native thresholds. Bounds and values are
canonical unsigned decimal integers, limited to 65535; inconsistent
ranges, thresholds and unrelated properties are rejected.

Use a sibling `label` linked by name to the indicator ID, or provide
`text` or `title` for its accessible name. An ordinary sibling help
paragraph may be linked with `describedby`. These display-only elements
remain readable inside disabled groups and are omitted when hidden.

### Native local input suggestions

Add a `datalist` sibling of a textual input (text, search, email, tel
or url). Add 1–32 direct `option` children; each has a nonblank
single-line text label and optional literal value (defaults to text).
Values must be nonempty and unique, labels and values at most 120
characters. Hidden options are omitted, disabled options are marked
disabled, and the list must contain at least one visible enabled
suggestion. Selection state and optgroup are not supported in a
datalist: it is a collection of suggestions, not a select widget.
Set the input's property `suggestions` to the datalist's stable ID.
The exporter associates it with the native HTML list attribute; a
visible input must reference a visible enabled sibling datalist.
Multiple sibling inputs can share it. A designer-hidden datalist is
not emitted (the normal native datalist is itself non-visible until
the browser displays suggestions).

The initial input value is unchanged and need not equal a suggestion.
Native browser type-specific constraints and actual suggestion
availability vary by browser; there is no remote lookup or forced
selection. Source review remains passive with no scripts, external
resources or submission destinations. Browser usability and assistive
technology qualification remain separate.

### Native local date and time inputs

Set a web input's `inputtype` to `date` or `time`. A nonempty
date value must be canonical YYYY-MM-DD (years 0001–9999), with valid
Gregorian month/day and leap-year rules. A nonempty time is canonical
HH:MM in a local 24-hour day (00:00–23:59). Seconds, timezones and
locale-specific value strings are not supported in this initial stage.
Leave the value unset or empty for an unfilled input, including a
required input. Validation uses no current clock, timezone or locale.

Use optional `temporalmin` and `temporalmax` string properties in the
same format as the input type. One or both may be set; the minimum
cannot exceed the maximum and a nonempty initial value must be inside
the inclusive bounds. A time range cannot wrap across midnight.
The source renderer emits native min/max attributes and the literal
value, without conversion or correction. Existing accessible labels,
help, required, readonly and disabled state work as before; placeholder,
checked, suggestions and textual length constraints do not apply.
The regular web text and numeric input types remain unchanged.

The browser provides its native local date/time editing UI; appearance
and interactive behavior depend on browser/locale and require separate
qualification. Source review stays passive: no JavaScript, external
resources, network lookups or submission destinations.


### Additional native calendar inputs

Use `month` (YYYY-MM), `week` (ISO YYYY-Www) or `datetime-local`
(YYYY-MM-DDTHH:MM), with years 0001–9999. ISO week 53 is accepted only
in a year that actually contains it. The same optional inclusive bounds
and unfilled initial state apply; datetime-local has no offset or time
zone conversion. Labels, help, required and readonly behave as for
date/time. The exported controls are static native HTML inputs, with
no scripts, network or form submission behavior.

### Native local color picker and palette

Set a web input's `inputtype` to `color`. Its initial value is a
canonical opaque sRGB literal `#rrggbb` (six lowercase hexadecimal
digits, default `#000000` if unset). Explicit empty values, shorthand,
named colors, uppercase, alpha and arbitrary CSS strings are refused;
no normalization or CSS evaluation occurs. The native browser color
picker uses the ordinary label, help and disabled state. Required,
readonly, placeholder, checked and text length constraints do not
apply, because this control always has a color value.

A color input may also set the existing `suggestions` property to a
sibling datalist for a static local palette. All option values,
including hidden/disabled options, must use the same canonical opaque
RGB format; the visible option label can be a human-readable name.
The current color need not be a palette member. A list can be shared
with textual inputs while retaining their existing behavior.

This is native local browser editing only, with no external lookups,
scripts or form submission. The source review is passive. The visual
picker and availability of datalist color suggestions depend on the
browser and need independent browser/assistive-technology qualification.

### Native local form reset and result output

A web button's optional `buttonmode` may be `button` (the unchanged
default, no authored behavior) or `reset`. A reset button must be
inside a form. The browser's native reset resets that form's controls
to their initial values; it never submits a form or updates the IDE
model. Submit mode is not accepted. The button's text/accessibility
label and disabled state work as before.

Add an `output` widget to display a static form result or summary.
Its literal value is displayed, and its optional text/title is the
accessible name if no sibling label refers to it. Its name defaults
to the widget ID. The optional `outputfor` literal Tcl list names
1–8 unique stable IDs of input, textarea or select controls in the
same form, even in different groups; outside forms the referenced
controls must be siblings. A visible output cannot refer to
designer-hidden controls. The exporter generates the native HTML
for attribute; ordinary labels and describedby help remain supported.
The association does not compute a result or install an event handler.
The output value remains static even if a browser user edits inputs.

The source review remains read-only. Export generates no scripts,
external resources, network requests or submission actions. Native
reset behavior, keyboard navigation and assistive-technology behavior
require independent browser qualification.

### Native numbered and descending lists

A web `list` remains an unordered bullet list by default. Set
`listmode` to `ordered` for a native ordered list. Set `listnumbering`
to one of `decimal`, `upper-alpha`, `lower-alpha`, `upper-roman` or
`lower-roman` to select the HTML numbering style. Optional `liststart`
sets a canonical positive decimal start (1–65535). Set `listreversed`
to 1 for descending browser numbering (0 by default). If no start is
specified, native HTML defaults apply, including counting visible
exported items for a reversed list. An individually hidden item is
omitted completely.

An `item` under an ordered list can set `itemordinal` (1–65535) to
override its ordinal; subsequent numbering follows native HTML rules.
Nested lists are independent. All values are literal bounded model
data; no custom markup, CSS, counters, network access or scripts are
generated. The editor rejects changes that would leave an ordinal on
an item moved into an unordered or non-list parent. Remove the item
override and the other ordered-only fields before changing a list
back to unordered.

Legacy unordered lists export exactly as before. Source review is
read-only and native HTML numbering and accessibility remain subject
to browser and assistive-technology qualification.

### Native spanning table cells

A web `cell` or `headercell` may optionally set `cellcolspan`
and `cellrowspan` to positive integers from 1 to 32. The HTML
export emits native colspan and rowspan; heading scope stays
independent. These are not the GUI grid layout's rowspan/colspan
fields. A missing property occupies one slot without emitting
a span attribute.

A table with at least one visible explicit span is validated against
its actually exported rows and cells. Hidden rows/cells and their
subtrees do not occupy slots; a rowspan extends through the specified
number of visible rows, cannot extend past the last exported row,
and colspan cannot overlap a previously occupied slot. The native
placement starts at the first free column in each row. Tables using
explicit spans are bounded to 32 columns; tables without explicit
visible spans retain legacy layout without this new bound. Nested
tables are checked independently. Ragged rows remain possible.

The inspector rejects malformed properties immediately. For valid
typed edits whose combined table geometry is still incomplete,
source review/export reports the geometry error rather than emitting
invalid overlapping HTML. Add or remove rows and spans until the
table is valid. Export is deterministic, literal and passive: no
scripts, custom markup, network requests or interactive browser
preview are added. Browser/assistive-technology qualification remains
separate.

### Duplicate a designer subtree

Select a non-root widget in the hierarchy and press **Duplicate
selected**. The entire subtree is inserted immediately after the
original as a sibling, preserving its child order, widget types,
literal properties, layout, events and metadata. The new subtree
is selected automatically; the original is unchanged. The root
cannot be duplicated. This is one validated undo/redo operation and
invalid edits cannot mutate current history.

The editor reserves deterministic IDs with `-copy`, `-copy2` and
later suffixes as needed, truncating only the source ID prefix to
remain within 64 characters. Existing and newly allocated IDs
cannot collide. Known internal stable-ID references (GUI notebook
selected tab and scrollbar target; web label target, help text,
datalist and output associations) are remapped to the cloned nodes.
References to nodes outside the subtree are retained; field names,
group labels, arbitrary literal strings, resource names and event
identifiers are not interpreted as IDs or executed.

Cloning is a structural model edit, not an automatic layout
adjustment. Review retained explicit grid/place or terminal
coordinates and same-scope radio groups if they require adjustment.
The existing target preview/export validation remains authoritative
for these constraints. Existing export files are not changed by
duplicating, and a displayed preview is invalidated as for any
other edit. Save/reopen round-trip uses the same version-1 JSON
format; no clipboard, scripts, network or new dependencies are
involved.

### Rename a widget ID with reference preservation

Select a widget, enter its new unique ID in the **ID** field and
press **Rename selected to ID**. This explicitly changes the ID
without moving the widget. Child parent links and the document root
(if renamed) are updated, and the renamed widget is selected. All
incoming known stable-ID references across the model are remapped,
using the same rules as subtree duplication. Literal property
values, form field names, group labels, events, resources and
metadata remain unchanged; no text substitution or code execution
occurs.

The new ID follows the existing identifier rules (1–64 characters,
starts with an ASCII letter; thereafter ASCII letters, numbers,
underscore, period or hyphen). Duplicate and invalid IDs are
refused without affecting the model or history. Renaming to the
current ID is a no-op. A successful rename is one undo/redo step,
invalidates an existing preview, and never modifies a saved form or
an existing export automatically. Save or export explicitly; an
external handwritten reference to an old exported ID may need
manual adjustment. The same version-1 JSON format is retained.
