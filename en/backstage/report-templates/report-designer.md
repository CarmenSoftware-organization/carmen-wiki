---
title: Report Template — Report Designer
description: The Carmen Report Designer format — template_format and its lock, the in-tree designer overlay and data sources, the CarmenReport XML layout, and how micro-report renders designer templates to PDF.
published: true
date: 2026-12-02T12:19:10.000Z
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
| Data | List templates: query rows go to the `role="main"` source. Parameters: `Param.<dialog control>` plus 13 BU keys — `BU.Code`, `BU.Name`, `BU.HotelName`, `BU.HotelAddress`, `BU.HotelTel`, `BU.HotelEmail`, `BU.CompanyName`, `BU.CompanyAddress`, `BU.CompanyTel`, `BU.CompanyEmail`, `BU.TaxNo`, `BU.BranchNo`, `BU.Logo` (data URI) |
| Renderer | `report-render` Node CLI (`REPORT_RENDER_BIN`), time zone the BU's or Asia/Bangkok, locale `th`, Sarabun fonts |
| Output | PDF stored on micro-file; link valid 1 h, file kept 720 h |
| Designer data | `POST /api/:buCode/report/designer-sources` (proxied by the Backstage gateway) returns the sources the designer opens with |

| Error | HTTP | When |
|---|---|---|
| `REPORT_RENDER_UNAVAILABLE` | 503 | Renderer binary missing or not runnable |
| `REPORT_TEMPLATE_INVALID` | 422 | Content cannot be parsed as designer content |
| `REPORT_RENDER_FAILED` | 502 | The renderer exited with an error |

## 6. Edge Cases

| Case | Behaviour |
|---|---|
| Changing the format of a saved template | Not possible in the UI; the API answers `REPORT_TEMPLATE_FORMAT_LOCKED`. Use Duplicate / Convert instead |
| Pasting `.frx` into a designer template | Save refused with `REPORT_TEMPLATE_CONTENT_FORMAT_MISMATCH` |
| No probe BU set | Designer opens with no live sources; sample JSON pasted in the Data panel is used and saved |
| Data-source load fails | Designer still opens; "Could not load data sources: …" |

## 7. References

- `../carmen-backstage/src/pages/ReportTemplateEdit.tsx`, `src/pages/reportTemplates/{CarmenReportDesignerOverlay,templateFormat}.tsx`, `src/utils/designerReport.ts`, `src/carmenReportDesigner/` (engine, `convert/frx`, `cli/report-render.ts`)
- `../carmen-backstage/docs/superpowers/specs/2026-11-30-report-designer-xml-format-design.md`, `2026-11-30-report-designer-in-tree-design.md`, `designer-preview-sample-data-design.md`
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/report-template/` (`contentMatchesFormat`, `SNAPSHOT_FIELDS`); migration `20261130100000_report_template_format`
- `../micro-report/` — designer render dispatch and `designer-sources`
- [Report Templates](/en/backstage/report-templates), [Data Model](/en/backstage/report-templates/data-model), [XML Spec](/en/backstage/report-templates/xml-spec), [UI Screens](/en/backstage/report-templates/ui-screens)
