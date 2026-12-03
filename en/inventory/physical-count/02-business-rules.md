---
title: Physical Count — Business Rules
description: Validation, calculation, authorization, posting, and cross-module rules for physical counts.
published: true
date: '2026-12-02T14:29:43.000Z'
tags: physical-count, business-rules, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T14:00:00.000Z
---

# Physical Count — Business Rules

> **At a Glance**
> **Rule families:** `PHC_VAL_*` validation &nbsp;·&nbsp; `PHC_AUTH_*` permission &nbsp;·&nbsp; `PHC_CALC_*` calc &nbsp;·&nbsp; `PHC_POST_*` posting &nbsp;·&nbsp; `PHC_XMOD_*` cross-module
> **Rule count:** 22 rules, re-verified against `physical-count.service.ts` / `physical-count-period.service.ts` / `period-end.validate.ts`
> **Audience:** Test author + developer — every rule ID is anchored from `04-test-scenarios*` pages
> **Status lifecycle:** § 5.1 carries a point-by-point Live Code vs planning-document discrepancy table

## 1. Overview

This page catalogues the operational rules actually enforced by the **physical-count module** — the three-level document tree (`tb_physical_count_period` → `tb_physical_count` → `tb_physical_count_detail`) and the single-screen-family flow (list → entry → review → submit) described in [physical-count/03-user-flow](/en/inventory/physical-count/03-user-flow). Every rule below was checked against `physical-count.service.ts`, `physical-count-period.service.ts`, `period-end.validate.ts`, and the frontend components in `../carmen-frontend/routes/inventory-management/physical-count/`; rules that appeared in earlier drafts of this page with no matching code (recount, tolerance thresholds, location transaction-lock, GL posting, a distinct Approver/Auditor/Sysadmin surface) have been removed rather than kept as unconfirmed scaffolding, since a repo-wide search found zero supporting code for any of them. Rule IDs follow `PHC_VAL_*` (validation), `PHC_CALC_*` (calculation), `PHC_AUTH_*` (authorization), `PHC_POST_*` (posting), `PHC_XMOD_*` (cross-module).

Two structural notes colour every rule below. **First**, the variance rollup at final Submit writes directly into `tb_stock_in`/`tb_stock_out` (the tables [inventory-adjustment](/en/inventory/inventory-adjustment) also uses) at `completed`, bypassing that module's Save/Commit service path — but, since the 2026-10 code, it **posts each line itself** through `executeAdjustmentIn` / `executeAdjustmentOut`, so a `tb_inventory_transaction` row exists per line; the documents carry the BU's `eop_in` / `eop_out` adjustment type and no linkage field back to the count (see [physical-count/01-data-model](/en/inventory/physical-count/01-data-model) § 1/§ 3). **Second**, there is no `carmen/docs` source for `PHC_*` rules; § 5.1 below instead compares the live code against two aspirational planning documents from the E2E repo that describe a materially different, not-yet-built design.

## 2. Validation Rules

Rule IDs follow `PHC_VAL_NNN`.

| Rule ID | Condition | When enforced | Error / behaviour |
| ------- | --------- | ------------- | ----------------- |
| `PHC_VAL_001` | `tb_physical_count_period.status` must already be `counting` for the target period. | Create count document (`POST /physical-counts`) | Reject with `"Physical Count Period is not in counting status"`. The transition to `counting` is made by **Start Period Close** (`POST /period-ends/start-counting`, `PeriodEndService.startCounting`, 2026-08-27), which itself refuses while any GRN not `committed`/`voided`, any stock-in / stock-out not `completed`/`cancelled`/`voided`, or any numbered SR at `draft`/`in_progress` is dated in the period (`PERIOD_END_START_COUNTING_BLOCKED`, 422). The frontend (`pc-component.tsx`) never sends the create while `period.status !== "counting"` — it shows the "Counting has not started" dialog with **Go to Period End** instead. |
| `PHC_VAL_002` | `location_id` must reference an existing, non-deleted `tb_location`. | Create count document | Reject with a location-not-found error. The `create()` method does **not** independently check `location_type` or `is_active`/`physical_count_type` — the list screen only ever offers locations already filtered by `findCurrent()` (`location_type ∈ {inventory, consignment}`, `is_active = true`, and — unless "include not-counted" is checked — `physical_count_type = yes`), so the location-type restriction is enforced by what the UI shows, not by the create endpoint itself. |
| `PHC_VAL_003` | If a `tb_physical_count` already exists for `(period, location)`, `create()` does not create a duplicate — it re-runs the product union and appends any newly-qualifying lines to the existing document, then returns that document's `id`/`doc_version`. | Create count document (idempotent path) | No error; acts as an implicit "resume/refresh" rather than a conflict. |
| `PHC_VAL_004` | Every `tb_physical_count_detail` line must have `counted_at != null` before the document can be submitted. | Submit (`PATCH .../submit`) | Reject with `"<N> products have not been counted yet"`. Both **Save** (`PATCH .../save`) and **Submit for Review** (`PATCH .../review`, for a line it receives that was never stamped) set `counted_at`; an already-stamped line keeps its original time — see [physical-count](/en/inventory/physical-count) § 3. |
| `PHC_VAL_005` | `actual_qty` is parsed client-side with `Math.max(0, Number.parseFloat(raw) || 0)` (`entry-item-row.tsx`) — negative input is clamped to `0` before it ever reaches the API. No matching server-side minimum check was found in `physical-count.service.ts`. | Line entry (client-side only) | Non-numeric or negative input is silently clamped to a valid number in the UI; an emptied field becomes `null` (not counted), not `0`. Not confirmed as independently enforced by the backend. |
| `PHC_VAL_006` | `tb_physical_count.status === completed` blocks **Save**, **Submit for Review**, and **Submit** (`"Physical Count is already completed"`) and blocks **Delete** (`"Cannot delete completed Physical Count"`). | Save / Review / Submit / Delete | Reject with the quoted message. There is no equivalent guard on **Update** (`PATCH .../physical-counts/:id`, the legacy `description`-only edit) — it accepts a description change on a `completed` document if called directly, though this route is not reachable from the real navigation flow (see [physical-count](/en/inventory/physical-count) § 1). |
| `PHC_VAL_007` | Every `save`/`update`/`review`/`submit` call must supply the current `doc_version`; a mismatch against the stored value is converted by the shared `@TryCatch` decorator into a `409`-style `ALREADY_EXISTS` result. | Save / Update / Review / Submit | Reject on `doc_version` mismatch; increment on success. See [system-config/doc-version](/en/inventory/system-config/doc-version). |

> **Not found in code (removed from this catalogue):** a tolerance-threshold percentage or absolute-quantity check driving a "flag for recount" state; a distinct recount action performed by "a different counter"; a location-level transaction lock blocking GRN/SR/other postings while a count is `in_progress`; a "blind count" toggle hiding book quantity from the counter (the entry screen simply never renders `on_hand_qty` to the counter at all, by page design, not a configurable toggle).

## 3. Calculation Rules

Rule IDs follow `PHC_CALC_NNN`. Quantity fields are `Decimal(20, 5)` on `tb_physical_count_detail.on_hand_qty` / `actual_qty` / `diff_qty`.

| Rule ID | Formula |
| ------- | ------- |
| `PHC_CALC_001` (variance qty) | `diff_qty = actual_qty − on_hand_qty` per line, computed server-side both by `save()` (against whatever `on_hand_qty` is currently stored) and by `reviewItems()` (against a freshly-recomputed live `on_hand_qty`). |
| `PHC_CALC_002` (on-hand recomputation) | `reviewItems()` computes `on_hand_qty` for **every** line as the counted period's cost-layer balance at the count's `location_id` — `getLocationOnHand` (`location-on-hand.helper.ts`): `Σ in_qty − Σ out_qty` over non-deleted `tb_inventory_transaction_cost_layer` rows with `at_period` = the code of the count's period (`getCountedPeriod`: count → `physical_count_period_id` → `tb_inventory_period.period`); a product with no layers reads `0`. The balance is therefore the period's brought-forward stock plus its own movements, excluding movements already posted into a later period and rows of voided documents (the old `tb_inventory_transaction_detail` sum counted both). It is recomputed at the moment "Submit for Review" is clicked, not frozen when the sheet was created. The product pool at `create()` / `refresh()` uses the same helper. `reviewItems()` also stamps `counted_at` / `counted_by_id` on lines being counted for the first time (fix `4eb1abfa5`, 2026-08-27) — before that fix a sheet counted only through the review step was rejected by `submit()` as "not counted". |
| `PHC_CALC_003` (progress) | `product_counted` is recomputed on every `save()`/`reviewItems()` call as the count of lines with `counted_at` set — the same definition `submit()` gates on (an earlier `reviewItems()` counted non-zero `actual_qty`, so the header could claim every line counted while submit refused the document); `product_total` is the count of lines on the sheet (set at create/refresh time). The entry screen's percent-complete figure is `Math.round(counted / total × 100)`, computed client-side from the same numbers. |
| `PHC_CALC_004` (rollup cost) | At final `submit()`, **overage** lines are priced once per submit via `CostingService.getCostsPerUnit()` with the method the BU saved as *Default price for added items* (`si.cost-from`; `getUsableCostingMethod` → default `last_cost`, and `average` only on an average-costed BU, else fallback with a warning), cut off at the end of the counted period's last business day and scoped to the counted period; `total_cost = cost_per_unit × diff_qty`. **Shortage** lines are not priced in advance: `executeAdjustmentOut` consumes lots (FIFO) or applies the average at that moment and `getPostedCost` copies the posted `cost_per_unit` / `total_cost` onto the stock-out line (its `note` ends `@ <cost> (<ledger method>)`). The old per-BU `physical_count_costing_method` key is no longer read. |

## 4. Authorization Rules

Rule IDs follow `PHC_AUTH_NNN`.

| Rule ID | Rule |
| ------- | ---- |
| `PHC_AUTH_001` | Every list, create, save, review, submit, refresh, delete, and comment action in this module is gated by one CRUD permission key: `inventory_management.physical_count` (`constant/permissions.ts`). No distinct create-only, approve-only, or read-only permission variant was found for this module. |
| `PHC_AUTH_002` | No zone-based, location-scoped-to-user, or "assigned counter" restriction was found in `physical-count.service.ts` — any user holding the module permission can open, enter, and submit any count document. A generic `tb_location_user` table exists in the schema for location-level access grants elsewhere in the product, but no reference to it was found anywhere in this module's own service code; treat a "counter is scoped to their assigned location" claim as unconfirmed for this module specifically. |
| `PHC_AUTH_003` | No Approver/Finance Reviewer, Auditor, or Sysadmin permission, route, or workflow stage exists for this module — the "review" and final "submit" steps are both performed by the same permission-gated user who did the counting, in the same session. |

## 5. Posting Rules

Rule IDs follow `PHC_POST_NNN`. "Posting" in this module means the variance-rollup transaction that fires inside `submit()` — document creation **and** ledger posting.

| Rule ID | Rule |
| ------- | ---- |
| `PHC_POST_001` | On `submit()`, the service partitions the detail rows with `diff_qty ≠ 0` by sign: all positive-variance lines go into **one** new `tb_stock_in`; all negative-variance lines go into **one** new `tb_stock_out`. Lines with `diff_qty = 0` produce no rollup row. Both headers are inserted with `doc_status: enum_doc_status.completed` directly (there is no draft or approval stage, unlike the manual Stock In/Out screens, which create a `draft` and post on **Commit**), numbered with `reserveStockDocumentNumbers` (`STOCK-IN` / `STOCK-OUT`) from the counted period's end date. |
| `PHC_POST_002` | The headers carry the BU's active **`eop_in`** (stock-in) / **`eop_out`** (stock-out) adjustment type, found by `type` (oldest active, non-deleted row first), not by code. If a needed type does not exist the submit is refused before any write: ``No active adjustment type of type <eop_in\|eop_out> for this business unit`` (`INVALID_ARGUMENT`). Neither the header's nor any detail row's `info` JSON field is populated — there is **no** structured linkage back to the source `tb_physical_count`; the only connective tissue is the `description` (``Physical Count Adjustment - Period yyyy-MM``) and per-line `note` strings. |
| `PHC_POST_003` | `submit()` **does** call `InventoryTransactionService.executeAdjustmentIn` (overage; with `doc_date` = the counted period's end so the layer is stamped into that period) and `executeAdjustmentOut` (shortage), line by line, inside the same `$transaction` that creates the documents and flips the count to `completed`; each detail row is written with its `inventory_transaction_id`. A failure — notably `Insufficient stock. Requested: …, Available: …` when the location no longer holds the shortfall — aborts the whole submit, leaving the count `in_progress`. *(Reverses the 2026-09-22 finding "submit never posts to the ledger"; re-verified 2026-10-27 at `physical-count.service.ts` `submit()` / `postAdjustmentIn` / `postAdjustmentOut`.)* |
| `PHC_POST_004` | Once `submit()` succeeds, `tb_physical_count.status` becomes `completed` and `completed_at`/`completed_by_id` are stamped; the document is then rejected by `save()`/`reviewItems()`/`submit()`'s own completed-guard (`PHC_VAL_006`) — any further correction requires raising a fresh, independent adjustment through [inventory-adjustment](/en/inventory/inventory-adjustment), not a re-open of the count. |

## 5.1 Live Code vs Planning-Document Discrepancies

No `carmen/docs` catalogue of `PHC-*` rules exists for this module. The closest available reference is a planning-stage document in the E2E repo, `docs/persona-doc/System Process/tx-08-physical-stocktake.md` (version 1.1.1, 2026-04-27) — a BRD-style design note, **not** an automated test or confirmed-shipped behaviour. Direct reading of the current implementation shows it diverges from that document on nearly every substantive point:

> Diff legend: 🔵 planning-document only (no matching code) · 🔴 live code differs from the planning document's description

| Topic | Planning document (`tx-08-physical-stocktake.md`) | Live code | Diff |
|---|---|---|---|
| Transaction type | "Posted as its own **Physical Stocktake transaction type** — **not** a Stock In/Out adjustment." | `submit()` creates literal `tb_stock_in`/`tb_stock_out` rows typed `eop_in` / `eop_out` — the mechanism the planning document says it is not. No distinct physical-count transaction type exists on `enum_transaction_type`; the ledger rows are ordinary `adjustment_in` / `adjustment_out`. | 🔴 |
| Ledger effect | Variance "changes QOH", "adjusts lots", triggers "Cost Calculation" (AVCO re-average / FIFO layer add). | Mostly implemented since the 2026-10 code: `submit()` posts via `executeAdjustmentIn/Out` (§ `PHC_POST_003`), so on-hand changes, a cost layer is added (overage) or lots are consumed / the average applied (shortage). Still absent: a distinct stocktake transaction type, GL posting, and a `FINALIZED` step. | 🔴 |
| Status lifecycle | Three states: `IN PROGRESS → COMPLETED → FINALIZED`, where `FINALIZED` means "variance adjustments posted to GL" and is required for End Period Close Stage 3. | `enum_physical_count_status` has three values (`pending`, `in_progress`, `completed`) but no `finalized` value and no GL-posting step anywhere in the codebase; `completed` is the terminal state. The real period-end gate (`period-end.validate.ts`'s `validatePhysicalCount`) only checks for `status = completed` at each required location — there is no separate GL-posted milestone to satisfy. | 🔴 |
| Transaction lock | "Transactions at a location are locked while the Physical Count is IN PROGRESS" — GRN, CRN, SR, Issues, Sales, Stock In/Out adj all blocked. | No matching guard was found anywhere in the GRN, SR, or stock-in/out services — a repeat, targeted search for a physical-count check in those modules returned zero hits. | 🔵 |
| Tolerance / recount | Implied by an earlier draft of this wiki page, not actually present in `tx-08`. | No tolerance percentage, absolute-quantity threshold, or recount flow exists in either the frontend or backend for this module. | 🔵 |
| Positive-variance lot handling | "New lot created (or existing lot adjusted up — TBC)." | The overage posts a new layer through `executeAdjustmentIn` at the `si.cost-from` price (lot number from `buildLotNo` in the counted period); no existing lot is adjusted up. | 🔴 |

**Recommendation for testers:** treat `tx-08-physical-stocktake.md` as a design aspiration, not a spec of current behaviour. Assertions in test scenarios should be written against the live `enum_physical_count_status` values and the confirmed rollup mechanics above (EOP-typed SI/SO plus ledger posting), not against `FINALIZED`/GL posting/location-lock language.

## 6. Cross-Module Rules

Rule IDs follow `PHC_XMOD_NNN`.

| Rule ID | Rule |
| ------- | ---- |
| `PHC_XMOD_001` | **→ [inventory-adjustment](/en/inventory/inventory-adjustment)**: the rollup at Submit writes directly into that module's `tb_stock_in`/`tb_stock_out` tables (typed `eop_in` / `eop_out`), bypassing its Save/Commit service path but posting through the same ledger helpers — see § 5 above. |
| `PHC_XMOD_002` | **→ [inventory](/en/inventory/inventory)**: the rollup posts to the ledger itself (`PHC_POST_003`): on-hand at the count's location moves by the variance, stamped into the counted period; on-hand used for the variance is read from the same cost layers (`PHC_CALC_002`). Period close (`closeCurrent`) then carries the corrected balance forward. |
| `PHC_XMOD_003` | **→ [system-config/period](/en/inventory/system-config/period)**: `period-end.validate.ts`'s `validatePhysicalCount` blocks period close until every required location (`location_type ∈ {inventory, consignment}`, `physical_count_type = yes`, `is_active = true`) has a `completed` `tb_physical_count` under the closing period. This is the one confirmed, real cross-module gate this module participates in. |
| `PHC_XMOD_004` | **→ [spot-check](/en/inventory/spot-check)**: a separate module and document tree for narrower, partial counts; not a child of `tb_physical_count_period` and not otherwise linked in the schema. |

## 7. References

- **Primary:** `../carmen-turborepo-backend/apps/micro-business/src/inventory/physical-count/physical-count.service.ts` (create/refresh/save/reviewItems/submit/delete/update), `.../physical-count-period/physical-count-period.service.ts` (findCurrent/create/update), `.../location-on-hand.helper.ts` (`getLocationOnHand`), `.../posted-cost.helper.ts` (`getPostedCost`), `.../period-end/period-end.validate.ts` (`validatePhysicalCount`).
- **Secondary (aspirational, not implemented):** `../carmen-frontend-e2e/docs/persona-doc/System Process/tx-08-physical-stocktake.md`.
- **Frontend:** `../carmen-frontend/routes/inventory-management/physical-count/` (`pc-component.tsx`, `pc-entry-component.tsx`, `pc-review-component.tsx`; the shared `../shared/entry-item-row.tsx`); `constant/permissions.ts`.
- **E2E:** `../carmen-frontend-e2e/tests/` — no dedicated `750-physical-count` spec exists, but counting is exercised through the real screens by the opt-in period-close specs `921-period-close-count.spec.ts` and `922-period-close-verify.spec.ts` (TC-PE-51xxxx / 52xxxx: count every location, EOP-IN / EOP-OUT compensation documents dated on the period's last day, their cost vs the BU's `si.cost-from`, system quantity = balance at the end of the counted period); run with `bun run test:period-close` (see [inventory/period-end](/en/inventory/inventory/period-end) § 8); manual catalog `docs/test-cases/750-physical-count.md` (41 cases, re-verified 2026-09-20); the period-end gap catalog `docs/test-cases/gaps/900-period-end-gap.md` (TC-PE-31xxxx) covers the Start-button unlock.
- Related rule sets: [inventory-adjustment/02-business-rules](/en/inventory/inventory-adjustment/02-business-rules) (the tables the rollup writes into), [inventory/02-business-rules](/en/inventory/inventory/02-business-rules) (ledger semantics — the rollup posts into it), [system-config/period](/en/inventory/system-config/period) (the real cross-module gate, `PHC_XMOD_003`).
