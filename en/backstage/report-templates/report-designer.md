---
title: Report Template — Report Designer
description: The Carmen Report Designer — template_format lock, designer overlay, CarmenReport XML, editing features (schema-driven property panel, Check panel, band/element settings, chart binding), engine print behaviour, server-side PDF and Excel, QR and revision.
published: true
date: 2026-12-15T12:00:00.000Z
tags: book/backstage, report-templates, report-designer
editor: markdown
dateCreated: 2026-12-02T12:19:10.000Z
---

# Report Template — Report Designer

> **At a Glance**
> **Formats:** `fastreport` (`.frx` XML) · `carmen_report_designer` (`<CarmenReport>` XML) — column `template_format`, chosen on create, then locked &nbsp;·&nbsp; **Editor:** full-screen `CarmenReportDesignerOverlay`, lazy-loaded from `carmenReportDesigner/` (pure TypeScript engine; inside the **reporting plugin** since 2026-12-04, `../carmen-backstage-plugin-reporting/carmenReportDesigner/`, mounted at `src/plugins/reporting/carmenReportDesigner/`; earlier `src/carmenReportDesigner/`) &nbsp;·&nbsp; **Data sources:** `POST api-system/report-templates/designer-sources?bu_code=` (`report_template.read`) &nbsp;·&nbsp; **Render:** micro-report → `report-render` Node CLI → PDF on micro-file

## 1. Overview

A report template's `content` is written in one of two formats. **FastReport** is the original `.frx` XML. **Carmen Report Designer** is Carmen's own band-based layout, edited visually in the browser and stored as `<CarmenReport>` XML. Both live in the same `content` column; `template_format` says which one it is. Existing FastReport templates can be copied into the designer format with **Duplicate** or **Convert to Carmen Report** ([UI Screens §5.6–5.7](/en/backstage/report-templates/ui-screens)).

## 2. `template_format` and its lock

| Rule | Detail |
|---|---|
| Values | `fastreport` (default), `carmen_report_designer` |
| When chosen | **Template format** select on the create form (required); read-only afterwards |
| Lock | Update or restore of a snapshot with another format → `400 REPORT_TEMPLATE_FORMAT_LOCKED` (8050005) |
| Content check | Content that does not match the format → `400 REPORT_TEMPLATE_CONTENT_FORMAT_MISMATCH` (8050006) |
| Older backends | When a response omits `template_format`, the SPA guesses it from the content |

**Content matches format** (`contentMatchesFormat`):

```
empty content                                   → matches either format
designer content = root element <CarmenReport>  (BOM, <?xml?>, comments, DOCTYPE skipped)
                   or legacy JSON with a "bands" array
carmen_report_designer accepts designer content only
fastreport             accepts anything that is not designer content
```

The format is included in every version snapshot, so restoring an old version can never switch it.

## 3. The designer tab and overlay

For designer-format templates the edit page's right pane gains a **Carmen Report Designer** tab, between Dialog XML and Content XML. It shows whether content exists ("This template was built with the Carmen Report Designer." / "No content yet…") and, while editing, **Open Carmen Report Designer** or **Build with Carmen Report Designer**; in view mode it says "Press Edit to open the Carmen Report Designer."

| Behaviour | Detail |
|---|---|
| Opening | Content is parsed first; unreadable content toasts "Cannot open the Carmen Report Designer: …" and jumps to the Content XML tab |
| Overlay | Full screen over the page; hint "Changes go into Content. Press Save on the page to keep them." Page shortcuts (Ctrl/Cmd+S, Esc) are off while it is open |
| Save & close | Writes the design into the form's `content`; the template is saved only by the page's **Save Changes** |
| Cancel | Restores the content from when the overlay opened, after a "Discard Carmen Report Designer changes?" confirm when something changed |
| Data sources | Loaded from the BU in the Data Source section's "browse in BU" picker; without a BU, paste sample JSON in the designer's Data panel (those rows are saved with the template) |
| Dataset sources | Other list templates can be picked as `dataset` sources (at most 5) |
| Preview parameters | Dialog control names become `Param.<name>`; BU values come from the probe BU |
| Saving invalid content | Blocked: "Not saved. The Content is not valid: …", opens the Content XML tab with line and column |

## 4. CarmenReport XML

```
<CarmenReport ...>
  <Page .../>            paper, margins, orientation
  <DataSources>          json | api | database | host | dataset; at most one role="main"
  <Parameters>
  <Styles>
  <Variables>
  <Overlay>              elements drawn on every page
  <Band ...>             one per band, in order; each lists its elements
  <Pages>                design pages
  <Unplaced>             elements not on any band
</CarmenReport>
```

- Element types: `text`, `rectangle`, `line`, `image`, `barcode`, `qrcode`, `chart`, `table`, `subreport`, `crosstab`.
- An element is written in full at the first band that lists it; later references are `<Ref id="…"/>`.
- Attributes equal to their default are omitted; characters illegal in XML are dropped.
- Legacy JSON (`{"bands": [...]}`) from before the XML format is still accepted as designer content.

See [XML Spec §3.4](/en/backstage/report-templates/xml-spec) for how this sits beside FastReport content.

## 5. Rendering in micro-report

| Step | Detail |
|---|---|
| Dispatch | `IsDesigner()` on the template routes it to the designer renderer instead of FastReport |
| Data | List templates: query rows go to the `role="main"` source. Parameters: `Param.<dialog control>` plus `Report.QrLink`, `Report.Revision` (§7.1), and 13 BU keys — `BU.Code`, `BU.Name`, `BU.HotelName`, `BU.HotelAddress`, `BU.HotelTel`, `BU.HotelEmail`, `BU.CompanyName`, `BU.CompanyAddress`, `BU.CompanyTel`, `BU.CompanyEmail`, `BU.TaxNo`, `BU.BranchNo`, `BU.Logo` (data URI) |
| Renderer | `report-render` Node CLI (`REPORT_RENDER_BIN`), time zone the BU's or Asia/Bangkok, locale `th`, fonts from the 9-family catalogue (§6.4) |
| Output | PDF stored on micro-file; link valid 1 h, file kept 720 h. **Excel (list templates only, since 2026-12-04):** the same CLI run with `--format xlsx` returns the workbook bytes in the response (no micro-file); see §6.6 |
| Designer data | `POST /api/:buCode/report/designer-sources` (proxied by the Backstage gateway) returns the sources the designer opens with |

| Error | HTTP | When |
|---|---|---|
| `REPORT_RENDER_UNAVAILABLE` | 503 | Renderer binary missing or not runnable |
| `REPORT_TEMPLATE_INVALID` | 422 | Content cannot be parsed as designer content |
| `REPORT_RENDER_FAILED` | 502 | The renderer exited with an error |

## 6. Designer editing features (added 2026-12-02 → 2026-12-09)

### 6.1 Text and the Edit text dialog

- Each text element has one **Text** field with an editor button. Older content that kept the value in a separate `expression` or `dataField` is moved into `content` when the report loads. Text that starts with `=` is a formula.
- Double-click or right-click a text element on the canvas to open the **Edit text** dialog (carmen-backstage `041c88bc`). The dialog is mounted outside the canvas, so the browser's own right-click menu still works inside it.
- The dialog's insert list is a collapsible tree: Data → source → field, Parameters, Business unit, system variables, and Functions by category. A search expands only the branches that match. Clicking an item inserts it at the caret.
- The function catalog holds 42 functions and identifiers, each with Thai/English help and an example (`utils/formulaCatalog.ts`; `bun run check:report-engine` fails if the catalog drifts from the engine).
- A problem line under the editor updates as you type (`validateExpressionText`). The dialog does not check field names; the Check panel does.

### 6.2 Check panel

A dock tab labelled **Check**, with a count badge (`utils/validateReport.ts`, `ValidatePanel.tsx`).

| Group | Content |
|---|---|
| Expression problems | Static checks: `syntax`, `unknownFunction`, `unknownField`, `unknownParam`, `unknownName` |
| Converter notes | Warnings the FRX converter wrote into `report.reviewNotes`; each can be ticked as reviewed |
| Attach notes | For templates converted before notes were stored: loads the original FRX through the host (`loadFrxSourceOptions` / `loadFrxSource`) and attaches its converter notes |

When the dock is narrower than 280 px, the tab labels collapse to icons so Check stays reachable.

### 6.3 Band settings (property panel)

| Setting | Applies to | Behaviour |
|---|---|---|
| Print if | Any band | Formula, e.g. `={Amount} > 0`; stored as `expressions.visible` |
| Filter rows | Data bands only | The engine filters and sorts data bands only, never detail bands |
| Sort list | Data bands only | Field or `=formula`, ascending/descending, move up/down, add, remove |
| Keep together | Any band | Keeps the band with the next band only |
| Keep group together | Group header | Starts a new page before a group that would be split but fits on one page; a group longer than a page still splits |
| Can shrink | Band | The band shrinks to its lowest remaining element, or to 0 when none is left |
| Print on bottom | Report summary only | Pinned to the bottom of the last page above the page footer; moves to a new page when it does not fit |

Band edits in the panel are undoable. The newer settings are stored as `<Extra>` keys, so an older `report-render` ignores them rather than failing.

### 6.4 Text, subreport and overlay settings

| Setting | Behaviour |
|---|---|
| Shrink to Fit (`autoShrink`, `autoShrinkMinSize`) | The font shrinks until the text fits its box, in both PDF and preview. A word longer than the box is still broken mid-word |
| Can shrink (text) | Empty text is removed and draws nothing |
| Hide zeros (`hideZeros`) | Zero values print blank |
| Font family | One of 9 families: Sarabun, Noto Sans Thai, Noto Serif Thai, Prompt, Kanit, IBM Plex Sans Thai and three Liberation families. Unknown and legacy names open as Sarabun. Glyphs missing from a family fall back to Sarabun |
| Subreport → Report | Designer-format templates only, listed through the host ("Available when opened from Backstage") |
| Subreport → master / child field | Both are required: "Pick both a master field and a child field, or this subreport prints nothing." |
| Subreport → parameters | Name / Expression rows passed down to the child report |
| Overlay / Watermark | Show overlay, Image, Opacity, and **Show in PDF only** (hides the canvas copy; the PDF always prints it) |

### 6.5 Keyboard

Ctrl/⌘+X cuts, Ctrl/⌘+A selects every element on the open page, and the arrow keys nudge by 1 px (Shift: 10 px; the grid step when snapping). A run of nudges is one undo step, and deleting several elements is one undo step. Shortcuts are ignored inside inputs, dialogs, the preview, and while a popup menu is open.

### 6.6 Preview, viewer and export

- **Page navigator** (first / previous / page box of M / next / last) in the designer preview and in `CarmenReportViewer`. It is hidden when there is only one page.
- The Viewer takes a `parameters` prop, compared by value. No screen uses the Viewer yet.
- **Export** in the designer and viewer:

| Export | Output |
|---|---|
| PDF | Same engine as the server render |
| Export Excel (layout) | Sheet "Report": columns from element edges, merged cells, styles, numbers as numbers; plus one raw-data sheet per data source |
| Export Excel (data only) | Sheet "Data": data-band rows with headers taken from the best-aligned header band. Long digit strings stay text. Currency text such as `฿1,234.50` or `1,234.50 บาท` is read as a number |
| Export CSV | Data-band rows, UTF-8 with BOM, CRLF line ends. Cells starting with `=`, `+`, `-` or `@` are guarded against formula injection |

**Server-side Excel (added 2026-12-04, carmen-backstage `d92e805a`, micro-report `2dda42e`, backend `d7fcd7893`).** `report-render <report> <data.json> -o out.xlsx --format xlsx` writes a workbook with two sheets, the report layout (`addLayoutSheet`, the same layout grid as the browser's Export Excel) and the data (`addDataSheet`). It reads no fonts, and the sheet names come from the CLI's locale strings (`excelLayoutSheet`, `excelDataSheet`). `--format` accepts only `pdf` (default) or `xlsx`.

| Layer | Endpoint | Behaviour |
|---|---|---|
| Backstage gateway | `POST /api/:bu_code/reports/export-excel` body `{ template_id, filters }` | Passes the bytes through untouched from micro-report; sets `Content-Disposition`, `X-Row-Count` and `Access-Control-Expose-Headers: Content-Disposition, X-Row-Count` so a cross-origin SPA can read them. Fallback file name `export.xlsx`. 400 when the template cannot be exported |
| micro-report | `POST /api/:buCode/report/export-excel` | `ExportExcel`: loads the template, **only a Carmen Report Designer list template** (`IsDesigner()` and `template_type = list`, else `ErrExcelNotSupported` → 400), requires **`allow_run`** (not `allow_export`, and no Export XML is needed; a run-disabled template answers the usual `REPORT_TEMPLATE_UNAVAILABLE` `run_disabled`), builds the same rows and parameters as a PDF print, renders with format `xlsx`, checks the output starts with the zip magic `PK\x03\x04`. File name `<slug>_<yyyyMMdd_HHmmss ICT>.xlsx`, header `X-Row-Count` = number of main rows |
| Template list | `has_excel` per template | `true` for designer list templates with `allow_run` on, so a client can show the button |

Excel for a **form** template, a FastReport template, or a template with `allow_run` off is not available server-side. A deploy needs micro-report's vendored `report-render` rebuilt from `d92e805a` or later (micro-report `25f6c3c`); an older binary rejects `--format`.

### 6.7 Element settings added 2026-12-04

| Setting (property panel) | Applies to | Behaviour |
|---|---|---|
| **Grow to band bottom** (`growToBottom`, `<Extra>`; FastReport `GrowToBottom`) | Any element | When the band grows (a neighbour's text wraps), the element is stretched down to the band's laid-out height, so cells of one row keep one height. An element already reaching the bottom is unchanged. When a band is split across pages each part fits its stretched cells to that part's height; a cell that starts below the part keeps its own height |
| **Move down when above grows** (`shiftMode`, `<Extra>`; FastReport `ShiftMode`) | Any element | `Always` (default, unset): moves down with growth of an element above it. `Never`: stays where designed. `Only when directly below` (`whenOverlapped`): moves only if it overlaps the grown element horizontally. Applies to elements that started below the grown element's old bottom |
| **Conditional format borders** | Text and rectangle elements | A conditional format now sets a border per edge (top / bottom / left / right, style, colour and, since reporting 1.1.0, width; "none" removes the edge so the element's own one shows). An edge a format leaves unset keeps the element's own; later formats win. Only text and rectangle print borders, so only they get the rows |
| **Table cell** vertical align, borders, word wrap | Table cells | The PDF now honours them. Vertical align `top` / `bottom` / middle (default); the cell's own borders are drawn over the grid line; word wrap defaults to **on** when unset and only an explicit `false` keeps text on its own lines. The preview and the panel match (the default switch shows on, new cells are created with it on) |
| **Chart data binding** | Chart | **Category field** turns each distinct value of a field (first appearance order) into a category; every series has a **Value field** and an **Aggregate** (Sum, Count, Average, Min, Max; unset = Sum). Blank category field = the old fixed data, edited as comma-separated **Categories** and **Values**. Series can be added and removed (at least one stays). Aggregates follow the formula engine's Sum / Avg / Min / Max / Count: `Count` with no value field counts rows, with one counts non-null values; non-numeric values are skipped; an empty bucket is 0 |

Both `growToBottom` and `shiftMode` are stored as `<Extra>` keys, so an older `report-render` ignores them. A chart is "bound" when `categoryField` is set and at least one series has a value field or counts; the engine binds it from the data band's rows before drawing, in micro-report as well (carmen-backstage `229021e2`, `fc5ac046`, `971e088d`).

### 6.8 Schema-driven property panel (reporting 1.1.0–1.1.1, 2026-12-09)

**Why it changed.** On templates converted from FastReport, users reported that values went "missing" in the property panel. An audit on 2026-12-09 found no save/load loss: unknown keys round-trip through `<Extra>`. What was missing were **controls**: each element type's panel was hand-written, so a property the converter writes or the engine reads could have no row. Reporting 1.1.0 (plugin PRs #2–#4) replaced the hand-written panels with a **property schema** rendered by one generic renderer. 1.1.1 fixed the side labels and segmented buttons that clipped "Bottom". The report model, XML format, engine and FRX converter did not change, so a template that is opened and saved without edits stays byte-identical.

#### 6.8.1 What the user sees

| Area | Behaviour |
|---|---|
| Sections | Fixed order: **Basic**, **Layout**, **Text**, **Font**, **Appearance**, **Border**, **Padding**, **Data**, **Behavior**. A section with no rows for the element is not shown. The bespoke sections (chart, table and cell, subreport) and **Conditional Format** follow |
| Rows added for FRX gaps | **Print On** (`printOn`, a check list of band types; "Print only in these band types. Leave all unchecked to print everywhere."), **Auto Size** on text (`autoSize`), border **width** per edge (text, table cell, conditional format), per-side **Borders** on rectangles ("Per-side borders; overrides Border colour/width."), **Line Width** (`lineWidth`, px), a data field picker on barcode and QR code, QR **size** |
| Values outside a list | A stored value that is not one of a select's options (for example a barcode format such as `QR` from FRX) is shown as an extra option, so opening the panel never rewrites it |
| Units | Lengths (position, size, padding) follow the ruler unit and show it as a suffix; other numbers show `px`, `pt`, `°` or `%` |
| Help | Every row label has one line of help text (EN and TH) as its tooltip. The search box matches label **and** help text |
| Layout | Label column 38% (at least 96 px), long labels wrap. Wide rows (Text, Border, Padding, Print On) put the label on its own line. Below 280 px panel width, every row stacks label above editor |
| Collapsed sections | Remembered per section while the designer is open, also across selection changes. Not saved in the report |
| Several elements selected | Only rows that every selected element type has are shown. A value that differs between elements shows `—` ("Mixed"). An edit writes to every selected element as **one** undo step and changes only the edited field, so changing font size on three texts keeps each one's family, bold and colour. Composite editors (borders, padding) show mixed per side. The ƒ (expression) buttons, the Edit text dialog, the bespoke sections and Conditional Format are hidden |
| Band rows | Shown only for band types they apply to: group expression on group header and group footer; data source, filter and sort on the data band; Print on bottom on the report footer; Keep group together on the group header. Other band rows show on every band |
| Borders | Picking a style on an absent edge creates it with width 1 and black. After that, changing style, width or colour writes only that field (before 1.1.0 a style change reset width to 1 and colour to black). Style `none` removes the edge; width and colour are disabled on an absent edge |
| Defaults | An optional property shows its default when absent; choosing the default removes the key again, and a number editor that was focused but not changed writes nothing |

**Undo.** Element edits coalesce: a new undo snapshot starts when the selection changes or after a pause of 1 s or more, so typing a number is one step. Switch, select, segmented and check-box picks are always their own step. An action that writes nothing records no step. Band edits follow the same 1 s rule per band and field set. Data source changes are not in undo history (same as add and remove).

**Data sources (Data tab).** JSON, API and database sources now have an **Edit** button after they are added. The inline form edits the name, plus URL and GET/POST for an API source, or connection string and SQL query for a database source. **Save**, or Enter in a one-line field, saves (Enter is ignored while a Thai or other IME is composing), Escape cancels. An empty name shows "Name is required", a name another source uses shows "Another source already uses this name". A rename shows "Expressions that use the old name must be updated": expressions are **not** rewritten. Changing the URL, method, connection string or query fetches the field list again.

**Chart fixed data.** Comma-separated values that are not numbers show "Not a number: …" under the input and are not stored. Before 1.1.0 they were stored as 0.

#### 6.8.2 Where the schema lives (developer)

```
carmen-backstage-plugin-reporting/carmenReportDesigner/lib/components/PropertyPanel/
  schema/types.ts          PropDef, EditorKind, SectionId, SECTION_ORDER, Coverage<T>, NotInPanel
  schema/common.ts         rows every element has (name, x, y, width, height, rotation,
                           visible, locked, growToBottom, shiftMode, printOn)
  schema/<type>.ts         one Coverage per element type: text, rectangle, line, image, barcode,
                           qrcode, crosstab, chart, table, subreport
  schema/index.ts          schemaFor(type) = common rows + type rows
  schema/editors.tsx       one editor per EditorKind
  schema/SchemaSections.tsx  renders the rows as sections, computes mixed values
  schema/multi.ts          sharedDefs (multi-select), valueOf (mixed check)
  schema/borders.ts        bordersWrites (the border rules above)
  bandApplies.ts           BAND_PROP_APPLIES (band row -> band types)
  ElementProperties.tsx    schema sections, then bespoke editors, then Conditional Format
  PropertyPanel.tsx        snapshotForElements / editBand (undo bursts)
carmenReportDesigner/store/designerState.ts   updateElements(ids, writes), propSectionOpen
carmenReportDesigner/utils/pathWrite.ts        getPath / setPath on dotted paths
carmenReportDesigner/i18n/{en,th}.ts           props.<label> and props.<help> strings
```

A row is one `PropDef`:

```
PropDef {
  key       dotted path into the element, e.g. "font.size", "padding.top"
            (also the expressions key when bind is set)
  label     i18n key under props        help   i18n key under props (tooltip)
  section   basic | layout | text | font | appearance | border | padding | data | behavior
  editor    text | textarea | number | length | color | switch | select | segmented
            | field | fontFamily | bandTypes | padding | borders
  unit?     ruler | px | pt | deg | pct
  options?  [{ value, label }]          bind?   show the ƒ expression button
  showIf?   (element) -> boolean        optional? + default?   absent <-> default
  min? max? step?                       wide?   label on its own line
}
Coverage<T> = for every key of the element type: PropDef[] or { notInPanel: "reason" }
```

**Adding a property to an element type:**

1. Add the field to the element interface. `bun run typecheck` now fails until the type's `Coverage` in `schema/<type>.ts` names the key, because `Coverage<T>` maps every key of the type.
2. In `schema/<type>.ts` give the key one or more `PropDef`s, or `{ notInPanel: "reason" }` when it is edited elsewhere (for example `zOrder` by the arrange commands, `expressions` by the ƒ buttons, `chartData` and `tableData` by bespoke editors).
3. Add the `label` and `help` strings to `carmenReportDesigner/i18n/en.ts` and `th.ts` (the designer's own catalog, not the plugin's `i18n/`).
4. Use `optional: true` with a `default` when an absent key must stay absent, so existing templates stay byte-identical.
5. A new write path must go through `snapshotForElements` in `PropertyPanel.tsx`, never call `pushHistory` itself. Writes are `{ path, value }` pairs applied per element by `updateElements`, never a whole sub-object copied from the first element.

Bespoke editors kept outside the schema: chart type and series (`ChartProperties`), table and cell (`TableProperties`, `CellProperties`), subreport report picker, master/child fields and parameters (`SubreportProperties`), Conditional Format (`ElementProperties`), band conditions (`BandConditions`), detail band binding, and data sources (`DataSourcePanel`). Band rows are not in the schema either; they are filtered by `BAND_PROP_APPLIES`. Search is still the DOM pass in `propGridFilter.ts`, now also matching each row's help text.

**Not in the panel by design:** editors for `Report.parameters`, `styles` and `variables`. The converter writes them empty and the engine does not read them for printing (parameter values come from the Dialog XML `Param.*` and `BU.*`).

## 7. Engine and print behaviour (added 2026-12-02 → 2026-12-04)

These run in the shared engine, so they apply to the designer preview and to micro-report prints once micro-report vendors a rebuilt `report-render` (micro-report `0d68f08`…`c798120`). (2026-12-15) The reporting 1.1.0–1.2.0 releases changed no engine, converter or CLI file, so §7 is unchanged and micro-report needs no new `report-render` for them.

| Feature | Behaviour |
|---|---|
| Multiple data bands | Every data band prints, in band order, each over its own source. A group header belongs to the next data band below it; group footers and detail bands belong to the data band before them. `RowNumber` / `AbsRowNumber` count within each band's own rows. The report footer sees the first data band's rows. A data band bound to a source the template does not declare is ignored |
| Nested groups | Each distinct `groupExpression` is one level, in band order, with a header and footer per level. Group and sort keys can be field names or `=formulas` |
| Multi-column | Data, detail and group bands flow into columns; other bands span the full width |
| Tables | Split across pages at row boundaries and repeat the header row. Cells print vertical align, borders and word wrap (since 2026-12-04, §6.7) |
| Conditional formats | Apply background, font colour, bold, italic, underline and, since 2026-12-04, borders per edge (text and rectangle elements; §6.7) |
| Drawing | Text vertical align, underline and borders; rotation; rounded rectangles; dashed/dotted lines; image fit (contain / cover / fill); QR error level L/M/Q/H |
| Subreports | The child report prints once per parent row and continues on the next page at child-row boundaries. One level only (a nested subreport prints empty). At most 5000 rows per instance ("N more rows not printed"). micro-report puts child templates and rows under `__subreports` in `data.json` |
| Rounding | `Round`, `Format` and number masks round a half **away from zero** after first reducing the value to 15 significant digits, like .NET Framework and Excel: `1.005` → `1.01`, `-2.5` → `-3` (`toFixed` alone printed `1.00`). Magnitudes of 1e15 and above, and non-finite values, fall back to `toFixed` (carmen-backstage `2b88cc36`) |
| Sums | `Sum`, `Avg` and `RunningSum` (formula engine, renderer, chart and crosstab) add like C# `decimal`: each value reduced to 15 significant digits, then summed as whole numbers of the smallest decimal place, so `0.1 + 0.2` is exactly `0.3` and `5.10 + -5.10` is exactly `0` (a condition such as `Sum(...) == 0` holds). Values in exponent form, more than 9 decimals, or a total past 2^53 fall back to float addition (carmen-backstage `40d62eff`) |
| Overlay | Drawn on every page, centred, scaled to fit, at the set opacity |
| Date functions | `Now`, `Today`, `Date(y,m,d)`, `ToDate(text, mask?)`, `Year` / `Month` / `Day` / `Hour` / `Minute` / `Second` / `DayOfWeek`, `AddDays` / `AddMonths` / `AddYears`, `DateDiff`. Dates inside text functions print as date text; `+` / `-` on dates gives blank (use `AddDays` / `DateDiff`) |
| Date masks | `yyyy yy bbbb bb` (`bbbb` = Buddhist year), `MMMM MMM MM M dddd ddd dd d HH H hh h mm ss tt`; `[th]` / `[en]` picks the language of month, day and AM/PM names; `'…'` is literal text; out-of-range dates are rejected |
| Number masks | `pos;neg;zero` sections, e.g. `#,##0.00;(#,##0.00)` prints `(5.00)`. `%` multiplies by 100 (`0.0%`). Text around the number prints as written (`฿#,##0.00`, `#,##0.00 บาท`); negatives get `-` before the whole value (`-฿5.00`). Separators are always `,` and `.` |
| System variables | `PageNumber`, `TotalPages`, `RowIndex`, `RowNumber` (restarts in each innermost group, FastReport `Row#`), `AbsRowNumber` (`AbsRow#`). `[PageNumber]` in plain text prints literally; use it in a `=` formula |

### 7.1 QR link and revision stamp

FastReport prints get a record QR code and a revision stamp injected by micro-report at print time. Designer templates now get the same through two parameters (carmen-backstage `6bdb47a6`, `b4e30c66`, `ad50cbfa`; micro-report `c798120`).

| Parameter | Value | Sent when |
|---|---|---|
| `Report.QrLink` | `<FRONTEND_BASE_URL>/qr/<type>/<id>?bu=<bu_code>` | List prints of a single record (`filters.PrintSingle`) and document prints that carry a link. Exported and emailed PDFs (`ExportReportWithExternalData`) get `""` |
| `Report.Revision` | `Rev. <revision> (dd/MM/yyyy)`, the date being the template's last save in ICT; no date part when unknown | Every designer print; `""` when the template has no revision |

- micro-report always sends both keys (`reportParams`, `service/designer_params.go`). The engine reads a missing key as `""`, never as the literal `[Report.QrLink]`.
- A `qrcode` element whose value is empty draws nothing in the PDF and the preview. The design view still shows a placeholder so it can be placed.
- Both parameters appear in the designer's insert tree with help text. The preview fills in sample values so you can see where they land.
- **The FRX converter adds them** as ordinary, editable elements:
  - a `qrcode` element named `QrLink` (value `[Report.QrLink]`, level `L`, about 44 FastReport units) in free space at the top right of the first band printed on page one (report title, else page header). With no free space, it adds no QR and leaves an info note.
  - a separate grey text `[Report.Revision]` just right of every `Print On [Date]` text, on the same band. With no room, it skips it and leaves an info note. The Print On text itself is not changed.
- **Deploy order:** micro-report first, then Backstage. An older `report-render` prints the literal `[Report.QrLink]` when the parameter is missing.

### 7.2 FRX converter additions

| FRX input | Converted to |
|---|---|
| `AutoShrink="FontSize"` | Text `autoShrink` |
| Total built as `[x] != "" ? 1 : 0` (FastReport counts empty strings) | `Sum('=If(({x} ?? "") != "", 1, 0)')` |
| `ChildBand` under a group header | The next group header of the same group |
| `TextRenderType="HtmlTags"` | `<br>` → line break; `<b>` / `<i>` / `<u>` removed with an info note; other tags warn |
| CheckBox with `HideIfUnchecked="true"` | A ✓ text in IBM Plex Sans Thai, visible when the expression is true |
| `HideZeros` | Text `hideZeros` |
| Script `bool` flags set once, unconditionally | Substituted into the formulas |
| `[Row#]` / `[AbsRow#]` | `RowNumber` / `AbsRowNumber` |
| Currency / Percent / Custom formats | Number masks (th-TH when `UseLocale`) |
| Date masks | Kept th-TH (`yyyy` → `bbbb`, Thai month and day names) |
| GroupHeader `KeepTogether`, `CanShrink`, ReportSummary `PrintOnBottom` | The settings in §6.3 |
| `DataHeaderBand` with `KeepWithData="true"` | The group header gets `keepTogether`, so the header is not left alone at the foot of a page |
| `ShiftMode` (`Never`, `WhenOverlapped`) and `GrowToBottom` | The element settings in §6.7 |
| Number field next to `+` (the print service sends Postgres NUMERIC as text) | Wrapped in `ToNumber`, so `[X.NetAmt] + [X.Discount]` adds instead of joining text, unless the other side is text |
| Integer columns, `[Row#]`, counts and Sum/Min/Max of an integer column | Typed as whole numbers: joined to text they print without decimal zeros, `ToString()` is plain text, and integer columns beside `+` are wrapped in `ToNumber` |
| `<Total Name="Sum_X"` / `"Group_X"` with `Expression="0"` that micro-report rewrites to a sum of column X | Trusted as an exact total when X is a main-source column, `Sum_` is in the report summary and `Group_` in the only group footer; otherwise it still warns |
| Number mask on a number field, `ToLower` / `ToUpper` / `Trim` on text, any translation that cannot differ from C# | Translated quietly: an **info** note, not a "Check it" review note (classified by operand type, not formula text) |
| Converter warnings | Written to `report.reviewNotes` and listed in the Check panel |

Still not converted: Table, Barcode, Matrix and Subreport objects, data-band `StartNewPage`, and C# date methods.

## 8. Edge Cases

| Case | Behaviour |
|---|---|
| Changing the format of a saved template | Not possible in the UI; the API answers `REPORT_TEMPLATE_FORMAT_LOCKED`. Use Duplicate / Convert instead |
| Pasting `.frx` into a designer template | Save refused with `REPORT_TEMPLATE_CONTENT_FORMAT_MISMATCH` |
| No probe BU set | Designer opens with no live sources; sample JSON pasted in the Data panel is used and saved |
| Data-source load fails | Designer still opens; "Could not load data sources: …" |
| v2 copy converted before 2026-12-03 | Has no QR or revision stamp, and no Shrink to Fit, Can shrink or Keep group together from its FRX. Re-convert it or add the settings by hand |
| Subreport with only a report picked | Prints nothing until both master and child fields are set |
| Subreport inside a subreport | The inner one prints empty |
| A server print needs Excel | Available for designer **list** templates with `allow_run` on (§6.6). Form templates, FastReport templates and run-disabled templates are refused (400 / `run_disabled`) |
| A server print needs CSV from a designer template | Not from the designer: CSV is the separate Export XML path (`allow_export` + Export XML), and the browser's own CSV export |
| Excel export on a server with an old `report-render` | Not verified against an old binary: it predates `--format`, so the run is expected to fail (a render error, §5 `REPORT_RENDER_FAILED`). Redeploy micro-report with the vendored CLI rebuilt |
| Total that sums to a float residue (for example `0.30000000000000004`) | No longer occurs for `Sum` / `Avg` / `RunningSum`; they add as decimals (§7) |
| Several data bands, data-only export | Columns come from the first data band; rows of the other bands are fitted into those columns |
| Converted FRX template where a value "disappeared" in the panel | Before reporting 1.1.0 the value was in the file but had no row (for example `lineWidth`, border width, rectangle `borders`, `printOn`, `autoSize`, barcode/QR data field). Since 1.1.0 every element key has a row or a documented `notInPanel` reason (§6.8) |
| Data source renamed in the Data tab | Expressions that use the old name are not rewritten; the form says so. Fix them by hand or with the Check panel (§6.2) |
| Elements of different types selected | Only the rows all of them share are editable; chart, table, subreport and Conditional Format sections and the ƒ buttons are hidden until one element is selected |
| Non-number in a chart's fixed Values | Shown as "Not a number: …" and not saved (before 1.1.0 it was saved as 0) |

## 9. References

- **Path note (2026-12-04 plugin split):** the paths in the next bullet that start `src/pages/`, `src/utils/` or `src/carmenReportDesigner/` are now `pages/`, `utils/` and `carmenReportDesigner/` inside `../carmen-backstage-plugin-reporting/` ([Plugin Architecture](/en/backstage/plugins/architecture) §7). Host scripts (`scripts/build-report-render.ts`, `scripts/check-report-engine.ts`) stay in carmen-backstage. Paths for files not named here were not re-checked after the move.
- `../carmen-backstage/src/pages/ReportTemplateEdit.tsx`, `src/pages/reportTemplates/{CarmenReportDesignerOverlay,templateFormat}.tsx`, `src/utils/designerReport.ts`, `src/carmenReportDesigner/` (engine, `convert/frx`, `cli/report-render.ts`, `utils/{validateReport,formulaCatalog,exportGrid,formulaEngine}.ts`, `engine/chartData.ts`, `engine/pdf/table.ts`, `engine/{params,subreports,fontFamilies,overlay}.ts`, `lib/components/PropertyPanel/{BandConditions,TextEditorDialog,SubreportProperties}.tsx`)
- `../carmen-backstage/docs/report-designer/fastreport-gap-matrix.md` (feature-by-feature comparison with FastReport, rechecked 2026-12-03)
- `../carmen-backstage/docs/superpowers/specs/2026-11-30-report-designer-xml-format-design.md`, `2026-11-30-report-designer-in-tree-design.md`, `designer-preview-sample-data-design.md`, and the 2026-12-02 / 2026-12-03 specs (`report-qr-revision`, `report-excel-layout-csv`, `report-validate-panel`, `report-expression-tree`, `report-band-conditions-ui`, `report-shrink-bottom-keepgroup`, `report-text-auto-shrink`, `report-engine-date-functions`, `report-designer-honest-settings`)
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/report-template/` (`contentMatchesFormat`, `SNAPSHOT_FIELDS`); migration `20261130100000_report_template_format`
- `../micro-report/` — designer render dispatch, `designer-sources`, `service/designer_params.go` (`reportParams`), `service/designer_render.go`, `service/template_report_revision.go` (`revisionStamp`), vendored `report-render/`
- [Report Templates](/en/backstage/report-templates), [Data Model](/en/backstage/report-templates/data-model), [XML Spec](/en/backstage/report-templates/xml-spec), [UI Screens](/en/backstage/report-templates/ui-screens)
- Excel and rounding/sum changes: carmen-backstage `d92e805a`, `2b88cc36`, `40d62eff`; element settings `0b17e686`, `8350e44a`, `d99eb3b8`, `4fd072da`, `e4311588`, `ba016042`; FRX converter `e8a37418`, `e05dee86`, `028ce734`, `d982265e`, `4b7c1af8`, `42d199b3`, `4d8ff9a4`; gap matrix `docs/report-designer/fastreport-gap-matrix.md` (`95670030`).
- Property panel (2026-12-15): `../carmen-backstage-plugin-reporting/carmenReportDesigner/lib/components/PropertyPanel/` (`schema/`, `bandApplies.ts`, `ElementProperties.tsx`, `PropertyPanel.tsx`, `DataSourcePanel.tsx`, `ChartProperties.tsx`, `chartData.ts`, `PropertyPanel.css`), `store/designerState.ts`, `utils/pathWrite.ts`, `i18n/{en,th}.ts`, read at reporting `52aaa4a` (1.2.0; property panel in 1.1.0 `6cf837c`, 1.1.1 `cdd84a8`). Design and plans: `../carmen-backstage/docs/superpowers/specs/2026-12-09-report-property-panel-schema-design.md`, `docs/superpowers/plans/2026-12-09-report-property-panel-schema-pr{1,2,3}.md` (carmen-backstage `65b0d9c2`, `28909f0e`, `8989ccd0`, `f4e59574`).
- micro-report `controller/report_controller.go` (`exportExcel`), `service/designer_render.go` (`ExportExcel`, `designerListInput`), `service/render/designer_renderer.go` (`FormatXLSX`); backend gateway `apps/backend-gateway/src/application/reports/reports.{controller,service}.ts` (`export-excel`, commit `d7fcd7893`).
