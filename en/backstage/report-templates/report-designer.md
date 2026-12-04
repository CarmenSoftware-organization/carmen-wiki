---
title: Report Template — Report Designer
description: The Carmen Report Designer — template_format and its lock, the designer overlay, CarmenReport XML, editing features (Check panel, band settings, exports), engine print behaviour, QR link and revision stamp.
published: true
date: 2026-12-04T02:30:00.000Z
tags: book/backstage, report-templates, report-designer
editor: markdown
dateCreated: 2026-12-02T12:19:10.000Z
---

# Report Template — Report Designer

> **At a Glance**
> **Formats:** `fastreport` (`.frx` XML) · `carmen_report_designer` (`<CarmenReport>` XML) — column `template_format`, chosen on create, then locked &nbsp;·&nbsp; **Editor:** full-screen `CarmenReportDesignerOverlay`, lazy-loaded from `src/carmenReportDesigner/` (pure TypeScript engine) &nbsp;·&nbsp; **Data sources:** `POST api-system/report-templates/designer-sources?bu_code=` (`report_template.read`) &nbsp;·&nbsp; **Render:** micro-report → `report-render` Node CLI → PDF on micro-file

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
| Output | PDF stored on micro-file; link valid 1 h, file kept 720 h |
| Designer data | `POST /api/:buCode/report/designer-sources` (proxied by the Backstage gateway) returns the sources the designer opens with |

| Error | HTTP | When |
|---|---|---|
| `REPORT_RENDER_UNAVAILABLE` | 503 | Renderer binary missing or not runnable |
| `REPORT_TEMPLATE_INVALID` | 422 | Content cannot be parsed as designer content |
| `REPORT_RENDER_FAILED` | 502 | The renderer exited with an error |

## 6. Designer editing features (added 2026-12-02 → 2026-12-03)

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

Excel and CSV exist only in the browser. micro-report and the `report-render` CLI still produce PDF only.

## 7. Engine and print behaviour (added 2026-12-02 → 2026-12-03)

These run in the shared engine, so they apply to the designer preview and to micro-report prints once micro-report vendors a rebuilt `report-render` (micro-report `0d68f08`…`c798120`).

| Feature | Behaviour |
|---|---|
| Multiple data bands | Every data band prints, in band order, each over its own source. A group header belongs to the next data band below it; group footers and detail bands belong to the data band before them. `RowNumber` / `AbsRowNumber` count within each band's own rows. The report footer sees the first data band's rows. A data band bound to a source the template does not declare is ignored |
| Nested groups | Each distinct `groupExpression` is one level, in band order, with a header and footer per level. Group and sort keys can be field names or `=formulas` |
| Multi-column | Data, detail and group bands flow into columns; other bands span the full width |
| Tables | Split across pages at row boundaries and repeat the header row. Cells still ignore vertical align, borders and word wrap |
| Conditional formats | Apply background, font colour, bold, italic and underline. Borders are stored but not drawn |
| Drawing | Text vertical align, underline and borders; rotation; rounded rectangles; dashed/dotted lines; image fit (contain / cover / fill); QR error level L/M/Q/H |
| Subreports | The child report prints once per parent row and continues on the next page at child-row boundaries. One level only (a nested subreport prints empty). At most 5000 rows per instance ("N more rows not printed"). micro-report puts child templates and rows under `__subreports` in `data.json` |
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
| A server print needs Excel or CSV | Not available; micro-report renders PDF only |
| Several data bands, data-only export | Columns come from the first data band; rows of the other bands are fitted into those columns |

## 9. References

- `../carmen-backstage/src/pages/ReportTemplateEdit.tsx`, `src/pages/reportTemplates/{CarmenReportDesignerOverlay,templateFormat}.tsx`, `src/utils/designerReport.ts`, `src/carmenReportDesigner/` (engine, `convert/frx`, `cli/report-render.ts`, `utils/{validateReport,formulaCatalog,exportGrid}.ts`, `engine/{params,subreports,fontFamilies,overlay}.ts`, `lib/components/PropertyPanel/{BandConditions,TextEditorDialog,SubreportProperties}.tsx`)
- `../carmen-backstage/docs/report-designer/fastreport-gap-matrix.md` (feature-by-feature comparison with FastReport, rechecked 2026-12-03)
- `../carmen-backstage/docs/superpowers/specs/2026-11-30-report-designer-xml-format-design.md`, `2026-11-30-report-designer-in-tree-design.md`, `designer-preview-sample-data-design.md`, and the 2026-12-02 / 2026-12-03 specs (`report-qr-revision`, `report-excel-layout-csv`, `report-validate-panel`, `report-expression-tree`, `report-band-conditions-ui`, `report-shrink-bottom-keepgroup`, `report-text-auto-shrink`, `report-engine-date-functions`, `report-designer-honest-settings`)
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/report-template/` (`contentMatchesFormat`, `SNAPSHOT_FIELDS`); migration `20261130100000_report_template_format`
- `../micro-report/` — designer render dispatch, `designer-sources`, `service/designer_params.go` (`reportParams`), `service/designer_render.go`, `service/template_report_revision.go` (`revisionStamp`), vendored `report-render/`
- [Report Templates](/en/backstage/report-templates), [Data Model](/en/backstage/report-templates/data-model), [XML Spec](/en/backstage/report-templates/xml-spec), [UI Screens](/en/backstage/report-templates/ui-screens)
