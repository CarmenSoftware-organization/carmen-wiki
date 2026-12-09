---
title: Widget Workspace Dashboard
description: The live /dashboard — a personalised drag-and-drop workspace (container-width 1/6/12/24-column grid) where each user pins dataset-backed widgets (KPI, gauge, pie, bar, line, area, table) and status-pipeline cards from the micro-data catalog.
published: true
date: '2026-12-09T12:00:00.000Z'
tags: dashboard, widget-workspace, kpi, carmen-software
editor: markdown
dateCreated: 2026-06-04T00:00:00.000Z
---

# Widget Workspace Dashboard

> **At a Glance**
> **Route:** `/dashboard` &nbsp;·&nbsp; **For:** All operator roles post-login &nbsp;·&nbsp; **Status:** **Live** — backed by real API endpoints; dataset content depends on the micro-data dataset registry &nbsp;·&nbsp; **Scope:** Personal — each user's own saved widget layout, per business unit &nbsp;·&nbsp; **License feature:** `dashboard.widget` (`constant/module-list.ts`; license catalog `app:dashboard-widgets`)

![Widget Workspace Dashboard screen](/screenshots/dashboard/widget-workspace.png)

## Implementation status (re-verified 2026-11-28)

**2026-11-28 re-verification.** New since 2026-10-27, all live: **(1) "Add widget" popup** — the header button and the empty-state button open a two-page `AddWidgetDialog` (gallery with sample thumbnails grouped by collapsible module sections → customise page with a live preview above the same param/display/chart-type form as the gear dialog, 2026-11-04/08/09); **(2) container-query grid** — columns now follow the width of the page container, not the screen: 1 / 6 / 12 / 24 columns (the 24-column tier at ≥ 150 rem ≈ 4K fits 8 KPI cards per row, 2026-11-13/18); **(3) honest cards** (2026-11-18) — the comparison line under a KPI states exactly what it compares (`delta_kind` from micro-data), money cards show the BU's primary currency code instead of an assumed `฿`, and failed data queries render an error card with Retry (only 404 still hides the card silently) — see § 1.7; **(4) BU-list param lookups** (`lookup`/`multi`/`max` descriptors, 2026-11-03) with friendly labels for owner-scope, time-range and "within N days" horizon options; **(5)** per-type **size options and minimums** in the display form (2026-11-05 `widget-display.ts`), matrix datasets render as grouped bars / multi-line (time axis only) / table, and the dataset registry gained receiving-desk, work-queue/YTD, rejected-count and expiring/expired families (2026-11-25/26).

**2026-10-27 re-verification** against FE `391062b5`, backend `c9d788829`, micro-data `c9aa145`. New since 2026-09-22, all live: a shared **BU widget section** above the personal grid (§ 1.4), **bilingual widget titles** `title_i18n` (§ 1.5), **document links inside table widgets** and the **`inventory.slow-moving`** dataset (§ 1.6), the **empty-state add button** (`aa8c8689`), chart readability at every card size (`44d451fa`) and a one-line status-group header on narrow screens (`4050fa6b`). The shared card/dialog components moved from `routes/dashboard/` to `components/dashboard-widget/` (`5d271cb9`). The page-level text below was re-checked; references to the old file locations are corrected.

**2026-09-22 verification (kept).**

Re-verified against `carmen-frontend`, `carmen-turborepo-backend` and `micro-data` at HEAD. Since the 2026-07 pass the page grew four features, all live: **(1)** per-widget render switching (`widget_type` on `PATCH`, validated by micro-data against the dataset's shape, 2026-09-07 `74e3c795`), **(2)** a gauge card plus a **12-column grid with a per-widget size** stored in a new `display` JSONB column (2026-09-07 `493c78f0`; tenant migration `20260907143700_add_dashboard_widget_display`, micro-data migration `130_dash_widget_display`), **(3)** per-widget lazy loading — each card fetches its own value only when scrolled into view (`db046517`), and **(4)** a widget **parameter/display dialog** plus full-width **status-group cards** (`f72f951c`). One correction to the previous version of this page: the backend that serves this page is **micro-data (Go, HTTP)**, not `micro-cluster` over TCP — see §5.

## 1. What & Who

The Widget Workspace is the **only page on the `/dashboard` route** — there is no separate set of named domain sub-pages behind it. (A prior version of this wiki claimed it "replaces" six mock pages at `/dashboard/pr`, `/dashboard/po`, etc.; those never existed as routes — see the sibling [dashboard/main](/en/inventory/dashboard/main), [pr](/en/inventory/dashboard/pr), etc. pages, each flagged as historical-only.) The page renders a personalised, drag-and-drop grid of widgets, each bound to a dataset from the micro-data catalog.

> **Naming note (corrected 2026-07-16, backend attribution corrected 2026-09-22):** The real backend tables are `tb_dashboard_personal_widget` (this page's data — tenant schema, `packages/prisma-shared-schema-tenant/prisma/schema.prisma` `model tb_dashboard_personal_widget`: `dataset_id`, `widget_type`, `title`, `order_index`, `params`, `display`, scoped by `user_id`) and its sibling `tb_dashboard_bu_widget` (BU-scoped, shown in the section described in § 1.4 — see [reporting-audit/widget](/en/inventory/reporting-audit/widget)). Both are read and written by the **micro-data** Go service (`micro-data/controller/dashboard_controller.go`, `/api/dashboard/personal-widgets*`); the NestJS gateway's `DashboardPersonalWidgetsService` is a thin HTTP proxy that now must attach the shared `x-internal-token` (`INTERNAL_RPC_SECRET`) on every call — micro-data guards every route except `/health`, `/` and Swagger with `GinInternalAuth` (`micro-data/routes/routes.go`; gateway fix `c94a625ed`, 2026-09-21 — without the header the whole dashboard answers 401). A prior version of this note cited four other tables as real — **all four are gone or never existed**: `tb_widget_dashboard`, `tb_widget_dashboard_item`, and `tb_widget_default_layout` never appear in any Prisma schema or in micro-data/micro-report; `tb_widget_workspace` briefly existed (migration `20260512180928_widget_system_replace_dashboard`) and was dropped by `20260521040013_remove_widget_system`.

**Layout (`routes/dashboard/dashboard-component.tsx`, `components/dashboard-widget/sortable-widget-item.tsx`):**
- Greeting header (time-of-day + user full name) rendered from user profile.
- **BU widget section** ("Business unit dashboard", § 1.4) directly under the greeting.
- "Saved Widgets" section with a live count of renderable cards and the "+ Add widget" button, which opens the `AddWidgetDialog` popup instead of the old inline picker: **page 1** is a gallery of sample-thumbnail cards grouped by collapsible module sections (collapsed by default, all expanded while searching; search box included), **page 2** shows the selected dataset with a live preview from real BU data on top and the same param/display/chart-type form as the gear dialog below ("Back" returns to the gallery in its previous state; the add button is double-submit-guarded).
- **Status-group cards** (if any) render first, full-width, outside the drag grid — see §1.2.
- The widget grid is a CSS grid whose **column count follows the width of its container** (`@container` on the wrapping section, `WIDGET_GRID_CLASS` in `components/dashboard-widget/widget-display.ts`) — **1 column on mobile, 6 at ≥ 38 rem, 12 at ≥ 64 rem (`@5xl`), 24 at ≥ 150 rem (4K)** — with fixed **4 rem rows** (`auto-rows-[4rem]`). Each card spans `display.width` columns × `display.height` rows (`gridClasses()`), clamped to the per-type minimum (`minSizeFor()`); on the 6-column tier a card narrower than half a row spans 3 columns, wider cards take the full row. A screen too narrow for the sidebar does not shrink the grid — only the container matters. Cards are sorted by `order_index`.
- Each card is draggable via `@dnd-kit/core` (6 px activation distance). Collision detection is `pointerWithin` with a `closestCorners` fallback (`bc38a34c`) so unequal-size cards land where the pointer is; dropping reorders the list and PATCH-updates `order_index` optimistically (`(index + 1) * 10`).
- Each card's data is fetched **only when the card scrolls into view** (`useInViewport` → `onVisible`), one query per widget (`useQueries`). A failed query is **not** silently dropped any more (2026-11-18): only HTTP 404 (dataset unknown in this BU) removes the card without a trace; any other error (500 / network / rejected params) keeps the card in place as an error card ("failed to load" + **Retry** button). The same applies to BU-section cards, which previously stuck as skeletons forever.
- Hover controls per card: drag handle · **chart-type dropdown** (only when more than one render is available) · **gear** (opens the param/display dialog; shown whenever the dataset is still in the catalog) · delete.
- Empty state: shown only when the user has no personal widgets, no status-group cards **and** the BU section is empty (`buEmpty`, so it does not flash before the BU section loads). It carries an "add widget" button that opens the same picker as the header button (`pickerOpen` state); the KPI / Pie / Bar chips are decoration, not buttons.

### 1.1 Widget shapes and render types

The dataset is the owner of its **shape** (data kind); the **render** (`widget_type`) is a widget-level, user-changeable choice. micro-data advertises the compatible set per dataset as `supported_renders` (`micro-data/service/dashboard/dashboard.go` `SupportedRenders()`), and the frontend intersects it with the cards it can actually draw (`components/dashboard-widget/render-support.ts` `RENDERERS`):

| Shape (dataset) | Backend `supported_renders` | Frontend cards | Default on add |
|---|---|---|---|
| `scalar`, `scalar_delta` | `kpi`, `gauge` | `kpi`, `gauge` | `kpi` |
| `time_series` | `line`, `area`, `bar`, `sparkline` | `line`, `area`, `bar` | `line` |
| `categorical` | `bar`, `pie`, `table` | `pie`, `bar`, `table` | `pie` |
| `ranked` | `bar`, `table` | `pie`, `bar`, `table` | `bar` |
| `table` | `table` | `table` | `table` |
| `matrix` | `bar`, `line`, `table`, `heatmap` | `bar` (grouped), `line` (only over a time axis), `table` | `bar` |

The picker (`SUPPORTED_SHAPES` in `components/dashboard-widget/widget-shape.ts`) offers all seven shapes — matrix datasets are pickable since 2026-11-05. A dataset may also declare `default_render`, which wins as the default when the intersected card set allows it (`defaultWidgetTypeFor`). `enum_dashboard_widget_type` still has 9 values (`kpi`/`line`/`area`/`bar`/`pie`/`heatmap`/`gauge`/`table`/`sparkline`); `sparkline` and `heatmap` have no card in the frontend. A `line`/`area` render is only offered for a `matrix` whose x dimension is a time axis (`period`/`day`/`month`/`date`, `render-support.ts` `TIME_DIMENSIONS`) — a saved widget whose axis is a status/location list is drawn as grouped bars instead of a misleading line, and `area` fills the space under the line while `line` does not. Switching the render is optimistic in the cache and `PATCH`es `{ widget_type }`; micro-data answers **400** when the shape cannot be drawn that way (`micro-data/service/widget_service.go` `validateRender()` — e.g. a pie of a scalar).

### 1.2 Status-group cards

A status-group card is a **frontend-only encoding** stored as an ordinary personal-widget row (`routes/dashboard/status-group.ts`): `dataset_id = "group@document.{pr|po|sr}-count"`, `params.statuses` (comma list), `params.time_range` (`@today` / `@3days` / `@7days` / `@1month`) and `params.owner_visibility` (`@everyone` / `@current_user`). The AddWidgetDialog lists them as six extra entries ("PR/PO/SR summary (status pipeline)" × everyone/mine); selecting a preset skips the config form — its customise page shows the live card as the preview and Add creates it with fixed params (`time_range @today`). micro-data never executes the `group@` id — the card itself calls `POST /api/{bu}/dashboard-lab/datasets/document.{doc}-by-status` with those params and lays the counts out as a pipeline of status tiles (read-only — the tiles carry no navigation handler at HEAD; the card header has a time-range dropdown and a delete button). Default status sets: PR `draft, in_progress, approved, completed`; PO `draft, in_progress, approved, sent_or_print, completed` (PO enum change 2026-09-14); SR `draft, in_progress, completed`. Group cards are not part of the drag grid.

### 1.3 Parameters and display settings

Datasets that declare `params[]` show a config form in the AddWidgetDialog's customise page before the widget is created (a saved widget is edited through the same fields in `WidgetConfigDialog`); parameterised datasets may be pinned more than once (e.g. a 30-day and a 365-day trend). Only the `dashboard-lab` catalog endpoint returns descriptors: `name`, `label`, `type` `text|int`, `required`, `default`, `options`, and since 2026-11-03 `lookup` (pick values from the BU's own lists — category, location, vendor, department, or report periods via `inventory_period`), with `multi` and `max` capping how many may be picked; the stored value is a comma-joined id list. Options get friendly labels instead of raw tokens: owner-scope `@everyone`/`@current_user` → "Everyone"/"Mine", `@` time-range tokens → "Current period"/"Last period" (a multi-period picker additionally hides a period code already covered by a selected token, so the same period cannot be ticked twice), params named `*_within` look forward and render "Within N days" horizons, other known options and status enums are translated; optional params with no meaningful default get an "All" choice. The same dialog edits **display** settings for every widget: size (`width × height` from a per-type list — `widget-display.ts` `SIZE_OPTIONS`, each type's list starts at its minimum), `decimals` (0–4), and for gauges `min`, `max` and one `thresholds[0] {value, color}`. Defaults when unset: `kpi` 3×2, `gauge` 3×3, `pie`/`bar`/`line`/`area` 6×3, `table` 12×4; a size below the type's minimum is clamped on render (relevant after a render switch), and switching the chart type in the form clears a size the new type does not offer (`fitDisplayToType`). `display` is stored opaquely — micro-data checks only that it is a JSON object ≤ 8 KB (`maxDisplayBytes`), so the frontend can add keys without a backend release. (The gateway swagger text still describes an older `width: 1|2|4, height: "sm"|"md"|"lg"` shape — the frontend's `types/dashboard-widget.ts` `WidgetDisplay` is the authority.)

### 1.4 BU widget section (shared by everyone in the business unit)

`BuWidgetSection` (`components/dashboard-widget/bu-widget-section.tsx`) renders the rows of `tb_dashboard_bu_widget` for a `module`: `main` on `/dashboard`, and `procurement`, `inventory`, `product`, `config`, `vendor-management`, `operation-plan` or `store-operation` at the foot of the matching module dashboard (`routes/{procurement,inventory-management,product-management,vendor-management,store-operation,operation-plan,config}/…-dashboard.tsx`). It reuses the same card, size, param and render-switch components as the personal grid.

| Aspect | Behaviour |
|---|---|
| Who sees it | Everyone in the BU, same set (rows live in the BU's tenant schema, no `user_id`) |
| Who edits | `useCan(PERMISSIONS.dashboard.bu_widget.{create,update,delete})` = `dashboard.bu_widget:create/update/delete`; without them the cards are read-only (no handle, gear, delete). Backend enforces the same keys with `@Permission` on `POST`, `PATCH reorder`, `PATCH :id`, `DELETE :id` (`dashboard-bu-widgets.controller.ts:139,171,203,236`); the two `GET`s have none |
| Visibility | Hidden entirely when the list call fails with no cached data (backend not deployed), or when the BU has no widgets and the viewer cannot create |
| Ordering | `order_index` ascending; drag-reorder sends `PATCH …/dashboard-widgets/bu/reorder` (bulk, micro-data `POST /api/dashboard/bu-widgets/reorder`); new rows get `last + 10` |
| Data | One lazy `GET …/dashboard-lab/widgets/{id}/data?scope=bu` per card, through the same concurrency queue (`runWidgetDataTask`) as personal widgets |
| Platform default | The list response carries `deploy_state { deployed_version, deployed_at, customized_at }`. A platform admin can deploy a default set (Backstage dashboard-templates → micro-data `POST /api/dashboard/bu-widgets/deploy`, `skip_customized` or `overwrite`; an empty set is refused). Any manual change stamps `customized_at`; the first edit per page load shows a warning toast that future platform updates will no longer apply automatically (`dashboard.buWidget.customizeWarning`) |
| Storage | `tb_dashboard_bu_widget` gained a nullable `module` (`NULL` = main page) and a single-row `tb_dashboard_bu_widget_deploy` (`id = 1`) — micro-data migration `131_dash_bu_widget_module`, tenant migration `20261006100100_dashboard_bu_widget_module_deploy` (both `IF NOT EXISTS`). BUs that already had BU widgets are seeded as customised |
| Personal vs BU | A `PATCH` on a personal widget that sends only `module` is a 400; `module` is meaningful for BU widgets only |

### 1.5 Bilingual titles (`title_i18n`)

A widget's title is `{ en, th? }` (`LocalizedTitle`). The dialog lets the user set an English and an optional Thai name; saving sends both `title` (= `en`, for older backends) and `title_i18n`. **New widgets no longer store the dataset name as `title`** (`afcf28b2`/`79e1c8aa`): with no custom title the card shows the dataset's translated name (94 dataset names are translated in the FE message files), falling back to the catalog name then the `dataset_id`. A legacy row whose title equals the dataset name with no Thai text is treated as "not customised" (`customWidgetTitle`, `components/dashboard-widget/widget-title.ts`), otherwise Thai users would see English titles forever. Backend rules (micro-data `service/widget_title.go`, migration `132_dash_widget_title_i18n`): only locales `en` and `th`; `en` is required when any title is given; values are trimmed and capped at 255 characters; `null`, `{}` or blanks clear the title; the legacy `title` column is dual-written as `title_i18n.en`. Existing rows were backfilled to `{ "en": title }`.

### 1.6 Table widgets: row links and the slow-moving dataset

Table-shaped widgets can open the source document. Two mechanisms, both resolved in the frontend (micro-data only sends ids — `components/dashboard-widget/table-row-link.ts`):

- **Whole-row links** (`docHref`) for datasets in a small map (`components/dashboard-widget/table-row-link.ts`), using the hidden `id` column: `document.pr-table`, `document.pr-sent-back`, `document.pr-rejected`, `document.po-sent-back`, `document.po-rejected`, `document.sr-sent-back`, `document.sr-rejected`, `document.sr-awaiting-approval`, `document.sr-awaiting-issue`, `procurement.slowest-pr-approvals`, `procurement.slowest-po-approvals`, `procurement.po-expected-deliveries`, `procurement.po-overdue`, `procurement.po-partially-received`, `procurement.po-over-received`, `procurement.pr-awaiting-po`, `workflow.my-pending-pr`, `inventory.physical-count-by-location`. A `ranked` dataset that carries document ids in its row extras also becomes row-linked when rendered as a table (the converter lifts the id into the hidden column).
- **Cell links** (`cellDocHref`, 2026-10-22) for a column with `link { doc_type, doc_id, title? }`: the cell links to the document named by two other columns. Types mapped: `good_received_note` → `/procurement/goods-receive-note/{id}`, `credit_note` → `/procurement/credit-note/{id}`, `store_requisition` → `/store-operation/store-requisition/{id}`, `stock_in` / `stock_out` → `/inventory-management/inventory-adjustment/{id}?type=stock-in|stock-out`. Any other type renders as plain text.

`inventory.slow-moving` (micro-data `service/dashboard/slow_moving.go`, shape `table`, group `inventory`) lists, **one row per product for the whole BU**, products whose stock has not moved for at least N days, largest value first. Params: `days` (30 / 60 / 90 / 180, default 30), `limit` (10 / 20 / 50 / 100, default 20) and a context-injected `calculation_method` taken from the BU (`fifo`, `average`, `average_per_location`), passed to the SQL function `f_inventory_slow_moving_product`. "Moved" = any real document (RC, CN, SR, SI, SO, EOP-IN, EOP-OUT) at any location, by document date; period open/close carries do not count; "slow" = last movement on or before today − N (Asia/Bangkok) or never moved. Columns: Product ID, Product, Last Active, Type (cell-linked to the last document), Idle (days), On Hand, Unit, Amount. The matching report is the Slow Moving Report (see [reporting-audit/report](/en/inventory/reporting-audit/report)). Also changed in micro-data: inventory-side dashboards now exclude voided documents (`cadf401`, 2026-10-01), and datasets can receive the BU's `@calculation_method` or an `@bu_config:<key>` value as a source parameter.

### 1.7 What a card states about its own numbers (2026-11-18 "honest widgets")

Card chrome now says exactly what the card computes instead of approximating (`components/dashboard-widget/dashboard-widget-grid.tsx`, `widget-labels.ts`; micro-data `service/dashboard/delta.go` `delta_kind`, `service/dashboard/dimension.go`):

| Element | Behaviour |
|---|---|
| Comparison line under a KPI | Caption follows the backend's `meta.delta_kind`: `aged` (pending-document cards) — "N aged beyond N days" (`params.aging_days`, default 7; it is a **part** of the main value, not a previous period, and the line disappears when nothing is aged); `previous_window` — vs the previous equally long window; `compare_period` — vs the period chosen in `compare_to` (translated token); none — the generic caption. A zero difference shows **no line at all**. The line is kept to one row (`h-4`, no wrapping). |
| Currency | All money values are the **BU's primary currency** (unit token `currency`); the suffix on KPI/gauge numbers is the BU currency code from the profile (`useBaseCurrencyCode`, e.g. `THB`), never a hard-coded `฿` — a BU without a known currency prints no code. Money charts/tables additionally show the currency code as a badge next to the card title. Legacy unit `"฿"` is still accepted. |
| Money decimals | A KPI/gauge whose unit is currency defaults to **2 decimal places** when the user has not set `decimals`; the comparison diff is rounded the same way. Table columns of type `currency` render 2 decimals on every row. |
| Percent | Unit `percent` (micro-data `UnitPercent`, a 0–100 share such as on-time delivery) prints as a percentage; a gauge with no `display.max` uses a fixed 0–100 scale instead of an estimate (`gaugeRange`, `widget-display.ts`). |
| No value | A KPI or gauge whose data is `{ value: null }` shows a "No data" card (`isNoValueScalar`, `types/dashboard-widget.ts`), not 0 or 0%. |
| Headers and axes | Column headers and axis names come from `meta.dimension`/`meta.series_dimension` ("Status", "Vendor", …) instead of a generic "Label"; status and priority values are translated to locale names; a table's value header states the unit ("Amount (THB)"). |
| Card header | The dataset's `description` (author-facing notes like "(proxy)") moved behind an ⓘ tooltip; a status-filtered `document.*` widget swaps its icon for the workflow status tile. |


### 1.8 Datasets added 2026-12-01

micro-data `9a4fdaa`, `ca7e3ac` and `7b7370a` (merged as `656e6af`) added these catalog entries; the frontend labels them in `messages/{en,th}.json` and `widget-labels.ts` (FE `368559ae`, `6fa1dd82`, `41582172`):

| Dataset id | Shape | What it counts |
|---|---|---|
| `document.sr-awaiting-issue` | `table` | SRs approved and waiting to be issued; a row opens the SR (whole-row link) |
| `document.sr-awaiting-issue-count` | `scalar` | Count of the same SRs |
| `inventory.physical-count-incomplete-locations` | `scalar` | Locations that take part in the stock take whose count for the current inventory period is not completed — not started yet or still counting |
| `inventory.physical-count-completed-locations` | `scalar` | Same location set, count completed. **Rule change (`7b7370a`):** it now uses the same active-period rule as `-incomplete-locations` — a location takes part when it is active, not `direct`, and has `physical_count_type = yes` — so **completed + incomplete = the locations in the stock take**. Before, completed counted the locations whose **latest count's status** was `completed`, and the pending tile was document-based, so it could show 0 while locations were still to be counted |
| `inventory.value-total` / `inventory.value-by-category` | `scalar` / `categorical` | Inventory value, in total and by category |
| `inventory.consumption-by-category` | `categorical` | Consumption value by category |
| `inventory.uncommitted-docs` / `inventory.uncommitted-docs-by-type` | `scalar` / `categorical` | Documents not yet committed; the by-type chart uses the new dimension `document_type` (GRN draft/saved, Stock In, Stock Out, SR and CN in draft/in_progress) |
| `procurement.po-on-time-delivery`, `procurement.po-order-completeness` | `scalar`, unit `percent` | Delivery performance as 0–100 |
| `procurement.spend-vs-budget` | `scalar`, unit `percent`, param `calculation_method` (new 2026-12-07, micro-data `9561da8`; FE `794fb460`) | **Actual Spend vs Budget** — receipts of the current **GL fiscal year** as a share of that year's budget. Year = the GL fiscal year holding today (`tb_gl_period` periods 1–12, Asia/Bangkok; the inventory periods are not used because GL and inventory fiscal years can differ). Actual = Good Received Notes `committed` (or already `saved` when the BU costs by `average` / `average_per_location`) plus `completed` Stock In, dated in that year, GRN value = net after discount, before tax, base currency; consignment locations left out. Budget = the **whole year's** budget (not year to date) of the highest revision that has lines, only lines on accounts receipts post to (GL `grn` account mapping + product `inventory` / `direct` accounts). No GL year or no budget on those accounts = `null` (the card shows *no data*, not 0% or ∞). The KPI card draws it as a **horizontal bar** with "N% of total budget used" (`SHARE_BAR_CAPTION`, FE `82029850`); above 100% the bar stays full and red and the number says by how much; other `percent` KPIs stay a plain number |
| `procurement.purchasing-by-vendor.fiscal-ytd` | `categorical` (vendor) | PO value per vendor from the start of the fiscal year to date, by order date, default 5 rows. `procurement.po-by-vendor-top` stays all-time |

Also in `7b7370a`: `purchasing-by-department` labels a PO line that has no PR behind it `no_pr` (shown as "Not specified (PO not from a PR)") instead of `unknown`; a PR with no department is still `unknown`.

**Audience**

- **Any logged-in user** — every operator builds their own workspace per business unit. There is no predefined layout; the workspace starts empty and grows as the user pins widgets.
- **Developers** — the compositing layer is `dashboard-component.tsx`; card rendering is `SortableWidgetItem` → `WidgetRouter` (`components/dashboard-widget/dashboard-widget-grid.tsx`).

## 2. Tiles & Drill-downs

The Widget Workspace has no fixed tile set — the grid is fully dynamic and personal to each user:

| Widget Card | Data source | Add via |
|---|---|---|
| Any pinned dataset (6 shapes) | `GET /api/{bu}/dashboard-lab/widgets/{widget_id}/data?scope=personal` — micro-data loads the widget's stored `dataset_id` + `params` and returns `{ meta, data }` | "+ Add widget" picker (+ param dialog when the dataset has params) |
| Status-group card | `POST /api/{bu}/dashboard-lab/datasets/document.{doc}-by-status` with `{ params: { time_range, owner_visibility } }` | "+ Add widget" picker → "PR/PO/SR summary (status pipeline)" |
| `table`-shaped datasets (e.g. `document.pr-table`) | Rows carry a hidden `id` column (`TableColumn.type = "id"`, micro-data `dbfde10`) so a row click opens the document (`3bd0b68f`) | picker |

Tile colours follow the dataset id prefix (`inventory.*` → Inventory Management, otherwise Procurement) via `inferModuleName` / `inferSubTile` in `components/dashboard-widget/widget-shape.ts`.

## 3. Common Questions

| Question | Answer |
|---|---|
| Why does the page show a greeting rather than tiles? | The workspace loads the user's saved widget list — if empty, it shows the empty-state prompt. Add at least one widget via the "+ Add widget" picker. |
| Where do the available datasets come from? | The AddWidgetDialog queries `GET /api/{bu}/dashboard-lab/datasets` (`hooks/use-dashboard-dataset.ts`, `CACHE_STATIC`) — the code-registered registry in `micro-data/service/dashboard/registry.go`; see [system-config/dashboard-dataset](/en/inventory/system-config/dashboard-dataset). |
| Why can I add the same dataset twice? | Only datasets **with** parameters can be pinned more than once; parameter-less datasets already pinned are excluded from the picker (`excludeIds`). |
| Why is the chart-type button missing on a card? | Only one render is available for that shape after intersecting `supported_renders` with the frontend cards (e.g. `table`). |
| Why did switching to gauge/pie fail? | micro-data rejected the render for that dataset's shape (400, `validateRender`); the list is re-fetched and the card reverts. |
| Can I reset my layout to the default? | Not exposed in UI. No default-layout table exists (`tb_dashboard_personal_widget` has no seed concept — each user's grid starts empty). |
| Why does drag-and-drop sometimes revert? | Reordering is optimistic — the TanStack Query cache is updated immediately, then one PATCH per moved widget fires. If a PATCH fails a toast error appears; the cache is not automatically reverted for reorders (type switches and group time-range changes do invalidate on error). |
| Why is a widget I pinned in another BU missing here? | Widgets are stored in the BU's tenant schema and datasets resolve per BU; a widget whose dataset 404s in the current BU is silently dropped from the grid (`renderable` filter). Any other load failure is the opposite — the card stays and shows an error card with a Retry button (§1). |
| Where is `order_index` stored? | On the `tb_dashboard_personal_widget` row, incremented by 10 per slot. |

## 4. Troubleshooting

| Symptom | Cause | Action |
|---|---|---|
| Whole page shows a load error / every dashboard 401s | Gateway → micro-data call missing `x-internal-token` (`INTERNAL_RPC_SECRET` mismatch between services) | Ops: align `INTERNAL_RPC_SECRET` across backend-gateway and micro-data (`c94a625ed`) |
| `GET /api/me/dashboard-widgets?bu_code=` returns 500 | Backend-side (see `routes/dashboard/CLAUDE.md` in the frontend repo — reproduced direct and via proxy) | Report to the backend team; the page degrades to the error banner |
| Workspace loads but shows no widgets | User has no saved widgets yet | Click "+ Add widget" to pin at least one dataset |
| "+ Add widget" picker shows an empty list | Catalog fetch failed, or all parameter-less supported datasets are already pinned | Check `GET /api/{bu}/dashboard-lab/datasets`; parameterised datasets can still be added |
| KPI or gauge shows "No data" | The dataset returned `{ value: null }` (nothing to measure, e.g. no deliveries in the window) — shown as "No data", not 0% | Widen the time range or check the source documents |
| Card stays a skeleton | The card has not entered the viewport yet (lazy load), or its data query is pending | Scroll to it; check the per-widget `dashboard-lab/widgets/{id}/data` call |
| Card shows "failed to load" with a Retry button | Its data query failed with a non-404 error (500 / network / rejected params) | Click Retry; if it persists, check the `dashboard-lab/widgets/{id}/data` response for the underlying cause |
| Gauge shows an odd scale | `display.max` not set — the frontend estimates a rounded max above the current value (`gaugeRange()`, `isEstimated`); a `percent` gauge is the exception and always uses 0–100 | Set `max` (and `min`) in the gear dialog |
| Save in the gear dialog fails with 400 | `display` over 8 KB, or `params` failed the dataset's param validation | Reduce the display object; check `params` against the dataset descriptors |
| Drag-and-drop does not activate | Pointer moved less than 6 px before release (activation constraint) | Press and drag at least 6 px before releasing |
| Order reverts after refresh | PATCH request failed | Check the browser console for the toast error; backend validation on `order_index` (must be ≥ 0) |

---

## 5. Data Sources (Dev)

All personal-widget calls carry `?bu_code=` because the rows live in the selected BU's tenant schema (`routes/dashboard/use-my-dashboard-widgets.ts`).

- **Saved widget list** — `GET /api/me/dashboard-widgets?bu_code=` → `{ items: WidgetConfig[], count }`. Hook: `useMyDashboardWidgets` (`CACHE_DYNAMIC`).
- **Widget value** — `GET /api/{bu}/dashboard-lab/widgets/{widget_id}/data?scope=personal` → `{ meta, data }` (gateway `dashboard-lab.controller.ts` `widgetData`, micro-data `/api/dashboard-lab/widgets/{id}/data`; `scope` defaults to `bu`). Query options: `myDashboardWidgetDataQueryOptions(buCode, widgetId, enabled)` — `enabled` flips when the card is in view. Bruno: `_uncategorized/dashboard-lab/GET-widget-data-dashboard-lab.bru`.
- **Dataset catalog** — `GET /api/{bu}/dashboard-lab/datasets` → `{ items: DashboardDataset[], count }` with `params[]` descriptors and `supported_renders[]` per dataset (`6dfe58992`). Hook: `useDashboardDatasets` (`CACHE_STATIC`). Bruno: `GET-list-dashboard-lab.bru`.
- **Preview / group tiles** — `POST /api/{bu}/dashboard-lab/datasets/{dataset_id}` with `{ params }` → `{ meta, data }`. Hook: `useDashboardDatasetPreview`. Bruno: `POST-preview-dashboard-lab.bru`.
- **Create widget** — `POST /api/me/dashboard-widgets?bu_code=` with `{ dataset_id, widget_type, title?, title_i18n?, order_index?, params?, display? }` → `{ id }` (201); the AddWidgetDialog customise page sends `title` + `title_i18n` only when a custom title was entered, and status-group presets are created with `title` = preset name plus their fixed params. Hook: `useCreateMyDashboardWidget`.
- **Update widget** — `PATCH /api/me/dashboard-widgets/{id}?bu_code=` with any of `{ title, title_i18n, order_index, params, widget_type, display }` — `params` and `display` **replace** the whole object (not merge); `widget_type` is validated against the dataset shape (400). Hook: `useUpdateMyDashboardWidget`. Bruno: `_uncategorized/dashboard-widgets/PATCH-update-dashboard-widgets-dashboard-widgets.bru`.
- **Bulk reorder** — `PATCH /api/me/dashboard-widgets/reorder?bu_code=` with `{ items: [{ id, order_index }] }` (atomic, micro-data `PersonalReorder` in one transaction) — exists on the gateway and in Bruno (`PATCH-reorder-dashboard-widgets-dashboard-widgets.bru`, renamed from `PATCH-reorder-dashboard-widgets.bru` in Bruno `758dca4`) but the page currently issues one `PATCH /{id}` per moved widget instead.
- **Delete widget** — `DELETE /api/me/dashboard-widgets/{id}?bu_code=` (soft delete). Hook: `useDeleteMyDashboardWidget`.
- **Bundled alternative (unused by this page)** — `GET /api/{bu}/dashboard-widgets/me` returns the same personal list with `{ meta, data }` attached per item in one round-trip (`system-widgets.controller.ts` `@Get('me')`); no frontend caller.
- **Backend table:** `tb_dashboard_personal_widget` (tenant schema) — `id`, `user_id`, `dataset_id` (VarChar 100), `widget_type` (`enum_dashboard_widget_type`), `title`, `order_index` (default 0), `params` (JSONB), `display` (JSONB, added by `20260907143700_add_dashboard_widget_display` / micro-data `130_dash_widget_display.up.sql`, `IF NOT EXISTS` on both sides so either migration path may run first), `doc_version`, standard audit columns; index `[user_id, deleted_at]`. Served by **micro-data** (`controller/dashboard_controller.go` → `service/widget_service.go` → `db/widget_repo.go`), fronted by `backend-gateway`'s `DashboardPersonalWidgetsController` (`api/me/dashboard-widgets`, `KeycloakGuard` + `x-app-id`) whose service `fetch`es `http://DATASET_SERVICE_HOST:DATASET_SERVICE_HTTP_PORT/api/dashboard/personal-widgets…` with the `x-internal-token` header. No default/seed layout exists.

- **BU widgets** — see § 1.4: `GET/POST /api/{bu}/dashboard-widgets/bu[?module=]`, `PATCH/DELETE …/bu/{id}`, `PATCH …/bu/reorder`; hooks in `hooks/use-bu-dashboard-widgets.ts`.

## 6. Refresh Cadence

- **Widget list** — `CACHE_DYNAMIC` (TanStack Query, staleTime 1 min). Refetched on focus; no polling.
- **Widget data** — one query per widget, `CACHE_DYNAMIC`, started when the card first enters the viewport; a param/display save invalidates only that widget's data query.
- **Catalog** — `CACHE_STATIC` (the registry is code, changes only on deploy).
- **Reorder / render switch / group time-range** — optimistic cache update, then PATCH; the list is invalidated on error for render switch and time-range, not for reorder.

## 7. Related Modules

- [reporting-audit/widget](/en/inventory/reporting-audit/widget) — data-model reference for the widget tables (BU + personal), micro-data endpoints, validation rules
- [system-config/dashboard-dataset](/en/inventory/system-config/dashboard-dataset) — the code-registered dataset catalog that populates the picker
- [purchase-request/my-approval](/en/inventory/purchase-request/my-approval) — the real, live approval inbox (`/procurement/approval`); the status-group "mine" preset is the closest dashboard equivalent
- [dashboard/my-pending](/en/inventory/dashboard/my-pending), [dashboard/my-approval](/en/inventory/dashboard/my-approval), [dashboard/pr](/en/inventory/dashboard/pr), [dashboard/main](/en/inventory/dashboard/main) — **historical only**; demo files deleted 2026-06-27, never routed

## 8. Reference Sources

- **Route:** `../carmen-frontend/routes/dashboard/dashboard.route.tsx`
- **Composition:** `../carmen-frontend/routes/dashboard/dashboard-component.tsx` (grid, dnd, lazy visibility set, add/config/type-switch handlers)
- **Cards & helpers:** `routes/dashboard/status-group.ts` + `status-group-card.tsx`; `components/dashboard-widget/sortable-widget-item.tsx` (drag handle, render dropdown, gear, delete, error card), `add-widget-dialog.tsx` (two-page picker) + `widget-config-form.tsx` + `use-widget-config-state.ts` + `widget-lookup-field.tsx` (BU-list params) + `widget-sample-thumb.tsx`/`widget-sample-data.ts` (gallery previews) + `widget-module.ts` (gallery grouping), `bu-widget-section.tsx`, `widget-config-dialog.tsx` + `widget-param-fields.tsx` + `widget-display-fields.tsx`, `widget-shape.ts`, `widget-title.ts` + `use-widget-title.ts`, `table-row-link.ts`, `widget-display.ts` (grid sizes, per-type options, gauge range, thresholds), `widget-labels.ts` (dimension/unit/currency labels), `render-support.ts` (shape ↔ render, time-axis rule), `dashboard-widget-grid.tsx` (`WidgetRouter`, cards, `LazyWidget`, delta captions)
- **Hooks:** `routes/dashboard/use-my-dashboard-widgets.ts` (moved out of `hooks/` on 2026-08-28, `0d9757f3`), `hooks/use-dashboard-dataset.ts`
- **Types:** `types/dashboard-widget.ts` (`WidgetConfig`, `WidgetDisplay`, `DatasetParam`, `TableColumn`, shape guards), `types/dashboard-dataset.ts` (`supported_renders`)
- **API constants:** `constant/api-endpoints.ts` → `MY_DASHBOARD_WIDGETS`, `MY_DASHBOARD_WIDGET_BY_ID`, `DASHBOARD_LAB_DATASETS`, `DASHBOARD_LAB_DATASET_EXEC`, `DASHBOARD_LAB_WIDGET_DATA`
- **Gateway:** `../carmen-turborepo-backend/apps/backend-gateway/src/application/dashboard-widgets/dashboard-personal-widgets.controller.ts` + `.service.ts` (HTTP proxy, `x-internal-token`), `swagger/response.ts` (`WidgetUpdateRequestDto.widget_type`/`display`), `dashboard-lab/dashboard-lab.controller.ts` (`GET widgets/:widget_id/data`)
- **micro-data:** `../micro-data/controller/dashboard_controller.go`, `service/widget_service.go` (`validateRender`, `validateDisplay`, 8 KB cap), `service/dashboard/dashboard.go` (`SupportedRenders`), `service/dashboard/lab.go` (catalog with `params`/`supported_renders`), `service/dashboard/delta.go` (`delta_kind` behind §1.7 captions), `service/dashboard/dimension.go` (dimension tokens behind card headers), `service/dashboard/document.go` (`document.*` datasets, table rows with `id`), `model/dashboard.go`, `migrations/tenant/130_dash_widget_display.up.sql`
- **Prisma:** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `tb_dashboard_personal_widget`, `tb_dashboard_bu_widget`, `tb_dashboard_bu_widget_deploy` (`:7040`), `enum_dashboard_widget_type`; migration `20260907143700_add_dashboard_widget_display`
- **Bruno:** `../carmen-turborepo-backend-bruno/collections/carmen-inventory/_uncategorized/dashboard-lab/*`, `_uncategorized/dashboard-widgets/*` (`GET-me`, `PATCH-reorder-dashboard-widgets-dashboard-widgets`, `PATCH-update`, `POST-create`, `GET-module-config`)
- **Backend design (historical):** `../carmen-turborepo-backend/docs/superpowers/archive/widget/2026-05-12-widget-backend-design.md`
