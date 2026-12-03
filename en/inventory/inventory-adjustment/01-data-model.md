---
title: Inventory Adjustment — Data Model
description: Entities, fields, relationships, and enums for the inventory-adjustment module.
published: true
date: '2026-12-02T13:54:48.000Z'
tags: inventory-adjustment, data-model, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T13:00:00.000Z
---

# Inventory Adjustment — Data Model

> **At a Glance**
> **Tables:** `tb_adjustment_type` (reason classifier) &nbsp;·&nbsp; `tb_stock_in` / `tb_stock_in_detail` (inbound) &nbsp;·&nbsp; `tb_stock_out` / `tb_stock_out_detail` (outbound) &nbsp;·&nbsp; per-level `_comment` tables
> **Audience:** Developer / Auditor (dev reference)
> **Key FKs:** `stock_in_detail.inventory_transaction_id` / `stock_out_detail.inventory_transaction_id → tb_inventory_transaction` (populated at post); detail `→ tb_product`; header `→ tb_location` / `tb_adjustment_type`. There is no FK or JSON link from [physical-count](/en/inventory/physical-count) rollup documents back to the count (spot-check writes none)
> **Audit pattern:** standard `created_*` / `updated_*` / `deleted_*`; **two parallel document trees, no shared `tb_inventory_adjustment` parent** — direction gated by `tb_adjustment_type.type ∈ {stock_in, stock_out}`

> **Source of truth:** Backend Prisma schema. Always read these first when writing or updating this page:
> - `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma`
> - `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma`
>
> The `generated/client/schema.prisma` files under each package are auto-generated copies and not authoritative.

## 1. Overview

The Inventory Adjustment module is the **document layer** for manual stock-in / stock-out corrections — write-offs, write-ons, found stock, and expiry / damage / breakage adjustments that do not flow through a procurement (GRN) or consumption (Store Requisition) document. Unlike the other document-centric modules, the adjustment module **does not own a single `tb_inventory_adjustment` model** in the canonical Prisma schema: the persisted shape is **two parallel document trees** — `tb_stock_in` (inbound / write-on direction) and `tb_stock_out` (outbound / write-off direction) — joined by a shared classifier table `tb_adjustment_type` that carries a `code` / `name` (e.g. `FOUND_STOCK`, `BREAKAGE`) and is keyed by `enum_adjustment_type` (`stock_in` / `stock_out` / `eop_in` / `eop_out`).

Both `tb_stock_in` and `tb_stock_out` follow the standard document spine — header (`si_no` / `so_no`, `si_date` / `so_date`, location, adjustment-type, `doc_status`, workflow columns, comments) plus child detail rows (per product, with `qty`, `cost_per_unit`, `total_cost`, `expired_at` on the stock-in side, and the `inventory_transaction_id` back-reference to the [inventory](/en/inventory/inventory) ledger). **Since 2026-07-30 (`281a16399`) `StockInService.create()` / `StockOutService.create()` write `doc_status = draft`** and touch nothing in the ledger; `commit()` (`PATCH /{id}/commit`) is the posting event — it writes a `tb_inventory_transaction` row of `inventory_doc_type = stock_in` / `stock_out` per line, stamps `inventory_transaction_id` on the detail, and flips the header to `completed`. `voidStockIn` / `voidStockOut` set `voided` (plus `deleted_at`); `in_progress` and `cancelled` exist on the shared `enum_doc_status` but are never written by this module. **Per-line dimensions (2026-11)** hang off each detail row through the junction tables `tb_stock_in_detail_dimension` / `tb_stock_out_detail_dimension` (typed value columns, `@@unique([stock_in_detail_id|stock_out_detail_id, dimension_id])`); the old JSON `dimension` columns on the headers, details and `tb_adjustment_type` were dropped when line dimensions moved to these tables (`36b4abf27`, `6eb676345`), and the detail dedupe key shrank to `[stock_in_id|stock_out_id, product_id, deleted_at]`. Lot data lives on the inventory transaction side (`current_lot_no` / `from_lot_no` on `tb_inventory_transaction_detail`, `lot_no` / `lot_index` on `tb_inventory_transaction_cost_layer`, system-generated in the `{location_code}{YYMM}{seq4}` format from `buildLotNo`), **not** on the stock-in / stock-out detail row itself, and there is no lot-selection UI anywhere in this module's frontend.

The module sits **between the operations floor and the inventory ledger**. [physical-count](/en/inventory/physical-count)'s `submit()` creates `tb_stock_in` (overage) / `tb_stock_out` (shortage) rows directly at `doc_status = completed` with the BU's `eop_in` / `eop_out` `adjustment_type_id` — and, since the 2026-10 code, **posts them through `executeAdjustmentIn/Out`** in the same transaction (re-verified 2026-10-27; the 2026-09-22 "never calls the ledger" finding no longer holds), so they carry an `inventory_transaction_id` like committed manual documents. The POS sale import is a third producer of `tb_stock_out` (type `SALE`, `sales_consumption_id` set). [wastage-reporting](/en/inventory/inventory-adjustment/wastage-reporting)'s write-off creates a `tb_stock_out` per location and commits it through `executeAdjustmentOut` in the same call. Every manual commit calls the same shared `InventoryTransactionService` (`executeAdjustmentIn` / `executeAdjustmentOut`) that GRN, SR, and period-end also use, feeding [costing](/en/inventory/costing) for FIFO layer creation / weighted-average refresh. No GL/journal code exists in this module — the 2026-09 GL core (`tb_gl_jv*`) has no hook from stock-in / stock-out.

## 2. Entities

### 2.1 tb_adjustment_type

The **reason-code classifier** for both `tb_stock_in` and `tb_stock_out` documents. A reason-code row carries a `code` (e.g. `BREAKAGE`, `FOUND_STOCK`), a human-readable `name`, the constrained direction via `enum_adjustment_type` (four values — see Section 4), and a free-text `description`. Reason codes are maintained on a separate master-data screen (`/config/adjustment-type`, [master-data/adjustment-type](/en/inventory/master-data/adjustment-type)) and, at adjustment-document creation time, drive reason-list filtering by direction (the form's lookup sends an active-only + `type` filter to the server). The table now has a nullable `chart_of_accounts_id` (contra GL account, no Prisma relation; accepted by the create/update DTO): no GL entry is ever posted from it, but the physical-count submit reads it to fill mandatory dimension defaults on the compensating stock-in / stock-out lines it creates, and it participates in the per-account dimension enforcement of an IA commit through the account mapping (which is keyed by `adjustment_type_id`). No document-required or quality-check flag exists — `info` is present in the schema but no code in this module reads or writes recognised keys on it (the old JSON `dimension` column was dropped with the 2026-11 line-dimension refactor).

| Field | Prisma Type | Nullable | Description |
| ----- | ----------- | -------- | ----------- |
| `doc_version` | `Int @db.Integer` | No | Optimistic-concurrency counter; default `0`. |
| `id` | `String @db.Uuid` | No | Primary key; `gen_random_uuid()`. |
| `code` | `String @db.VarChar` | No | Reason-code mnemonic, e.g. `BREAKAGE`, `FOUND_STOCK`. Unique within `deleted_at`. |
| `name` | `String @db.VarChar` | No | Display name for picker UI. |
| `type` | `enum_adjustment_type` | No | Direction classifier: `stock_in` or `stock_out` for user-raised adjustments (the form's lookup filters the reason list by this column server-side, together with `is_active` — see § 3 note 1); `eop_in` / `eop_out` are period-end-reserved values not offered by this module's reason picker. See Section 4 for the full enum. |
| `chart_of_accounts_id` | `String @db.Uuid` | Yes | Contra GL account of this adjustment type (no Prisma relation). Validated by the adjustment-type service (must be an active, non-header/non-summary account). Not used to post GL; read by the physical-count submit to default the compensating lines' mandatory dimensions, and resolved as an account-mapping key during IA-commit dimension enforcement. |
| `description` | `String @db.VarChar` | Yes | Free-text explanation. |
| `is_active` | `Boolean` | Yes | Default `true`. Inactive reasons are hidden from new-document pickers but remain readable on historical documents. |
| `note` | `String @db.VarChar` | Yes | Free-text note. |
| `info` | `Json @db.JsonB` | Yes | Extension bag; default `{}`. No recognised keys found read or written anywhere in this module's frontend or backend. |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Creation timestamp; defaults to `now()`. |
| `created_by_id` | `String @db.Uuid` | Yes | Creator id. |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Last-update timestamp. |
| `updated_by_id` | `String @db.Uuid` | Yes | Updater id. |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Soft-delete timestamp; non-null hides the row from new-document pickers. |
| `deleted_by_id` | `String @db.Uuid` | Yes | Soft-delete actor id. |

**Constraints:** `@id` on `id`. Back-relations: many `tb_stock_in`, many `tb_stock_out`, many `tb_account_mapping`.
**Indexes:** `@@unique([code, deleted_at])` as `AT1_code_u`; `@@index([code])` as `AT1_code_idx`.

### 2.2 tb_stock_in

The **inbound adjustment document header**. One row per stock-in event, carrying the document number (`si_no`), document date (`si_date`), location (the destination of the inbound), the chosen `adjustment_type`, the `doc_status` column, a set of workflow columns, and the standard audit-trail columns. Comments hang off `tb_stock_in_comment`; per-product detail rows hang off `tb_stock_in_detail`. **The `workflow_*` and `user_action` columns exist on this table but `stock-in.service.ts` never sets or reads them** — this module has no workflow orchestrator call anywhere in its create/update/void code, so these columns are dead scaffolding shared with the workflow-driven modules (GRN, PO, SR) rather than an active feature here.

| Field | Prisma Type | Nullable | Description |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `si_date` | `DateTime @db.Timestamptz(6)` | Yes | Document date. Validated client-side against the current period window (Zod, `ia-form-schema.ts`) **and** server-side on create and commit — must fall inside an `open`/`locked` `tb_inventory_period` (`assertDateInOpenPeriod`, `STOCK_IN_DATE_OUTSIDE_OPEN_PERIOD`, 422); commit refuses a null date (`STOCK_IN_DATE_REQUIRED`). When create gets no date it defaults inside the active period. Under FIFO a stock-in may not be dated before the latest posted receipt of the same product at the same location in the period (`STOCK_IN_DATE_BEFORE_LATEST_RECEIPT`, 422, checked at create, save and commit). Drives `si_no` numbering and the ledger's `at_period`. |
| `si_no` | `String @db.VarChar` | Yes | Human-readable stock-in number; unique within `deleted_at`. Reserved at create from `si_date` by `reserveStockDocumentNumbers` (type `STOCK-IN`) inside the creating transaction. |
| `description` | `String @db.VarChar` | Yes | Header-level free-text description; optional (max 256 chars client-side), not required. |
| `adjustment_type_id` | `String @db.Uuid` | Yes | FK to `tb_adjustment_type.id` (`onDelete: NoAction`). The reason picker filters to `type = stock_in` rows client-side; the backend only checks the referenced row exists, not its `type`. |
| `adjustment_type_code` | `String @db.VarChar` | Yes | Snapshot of the chosen reason code. |
| `doc_status` | `enum_doc_status` | No | Schema default `draft` — and `create()` now writes exactly that. `commit()` → `completed`; `voidStockIn()` → `voided` (+ `deleted_at`). `in_progress` and `cancelled` are never assigned by this module (see [02 — Business Rules](/en/inventory/inventory-adjustment/02-business-rules) § 5). `update()` rejects any payload `doc_status ≠ draft` (`STOCK_IN_STATUS_CHANGE_NOT_ALLOWED`). |
| `location_id` | `String @db.Uuid` | Yes | FK to `tb_location.id` — destination location for the inbound. |
| `location_code` | `String @db.VarChar` | Yes | Snapshot of the location code. |
| `location_name` | `String @db.VarChar` | Yes | Snapshot of the location name. |
| `workflow_id` | `String @db.Uuid` | Yes | Unused by this module (see note above). |
| `workflow_name` | `String @db.VarChar` | Yes | Unused by this module. |
| `workflow_history` | `Json @db.JsonB` | Yes | Unused by this module; default `{}`. |
| `workflow_current_stage` | `String @db.VarChar` | Yes | Unused by this module. |
| `workflow_previous_stage` | `String @db.VarChar` | Yes | Unused by this module. |
| `workflow_next_stage` | `String @db.VarChar` | Yes | Unused by this module. |
| `user_action` | `Json @db.JsonB` | Yes | Unused by this module; default `{}`. |
| `last_action` | `enum_last_action` | Yes | Schema default `submitted`; not observed to be transitioned by this module's service. |
| `last_action_at_date` | `DateTime @db.Timestamptz(6)` | Yes | Not observed to be set by this module's service. |
| `last_action_by_id` | `String @db.Uuid` | Yes | Not observed to be set by this module's service. |
| `last_action_by_name` | `String @db.VarChar` | Yes | Not observed to be set by this module's service. |
| `note` | `String @db.VarChar` | Yes | Free-text note. |
| `info` | `Json @db.JsonB` | Yes | Extension bag; default `{}`. `create()` passes the client-supplied value through unmodified (`info: item.info || null`); no recognised keys are interpreted by this module's backend. `voidStockIn()` stores the void reason on it as `info.void_reason`. |
| `doc_version` | `Int @db.Integer` | No | Optimistic-concurrency counter; default `0`. Checked on the update `where` clause. |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Creation timestamp. |
| `created_by_id` | `String @db.Uuid` | Yes | Creator id. |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Last-update timestamp. |
| `updated_by_id` | `String @db.Uuid` | Yes | Updater id. |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Soft-delete timestamp. **`voidStockIn()` sets this alongside `doc_status = voided`** in the same update call — voiding a document also soft-deletes it, so a voided document drops out of every query that filters `deleted_at: null`, including the list and detail endpoints (both filter on it). A voided Stock-In is not just badge-flagged; it becomes unfetchable through the normal API once voided. |
| `deleted_by_id` | `String @db.Uuid` | Yes | Soft-delete actor id. |

**Constraints:** `@id` on `id`. FKs: `adjustment_type_id → tb_adjustment_type.id` (`NoAction`); `location_id → tb_location.id` (`NoAction`). Back-relations: many `tb_stock_in_detail`, many `tb_stock_in_comment`.
**Indexes:** `@@unique([si_no, deleted_at])` as `SI1_si_no_u`; `@@index([si_no])` as `SI0_si_no_idx`.

### 2.3 tb_stock_in_detail

The **per-product detail line on a stock-in document**. One row per affected product line; carries `qty` (positive for inbound), `cost_per_unit`, `total_cost`, and the back-reference `inventory_transaction_id` that links to the [inventory](/en/inventory/inventory) ledger row. Because posting happens at commit (§ 1), `inventory_transaction_id` is populated on every real row — there is no draft-then-post window in which it stays null. `cost_per_unit` is user-entered on this screen (pre-filled from the BU's `si.cost-from` pricing setting as a starting suggestion) and is what the ledger actually uses to build the new cost layer. Comments and attachments per detail line hang off `tb_stock_in_detail_comment`; per-line dimensions hang off `tb_stock_in_detail_dimension`.

| Field | Prisma Type | Nullable | Description |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `inventory_transaction_id` | `String @db.Uuid` | Yes | FK to `tb_inventory_transaction.id` — `null` while the document is a `draft`; stamped by `commit()` in the same transaction as the ledger write. |
| `stock_in_id` | `String @db.Uuid` | No | FK to `tb_stock_in.id`. |
| `sequence_no` | `Int` | Yes | Line ordering within the document; default `1`. |
| `description` | `String @db.VarChar` | Yes | Free-text description for the line. |
| `comment` | `String @db.VarChar` | Yes | Free-text comment for the line. |
| `product_id` | `String @db.Uuid` | No | FK to `tb_product.id`. Required; must resolve to an existing `tb_product` row or `create()` rejects with `"Product not found: <ids>"`. |
| `product_code` | `String @db.VarChar` | Yes | Snapshot of the product code. |
| `product_name` | `String @db.VarChar` | Yes | Snapshot of the product name. |
| `product_local_name` | `String @db.VarChar` | Yes | Localised snapshot. |
| `product_sku` | `String @db.VarChar` | Yes | SKU snapshot. |
| `qty` | `Decimal @db.Decimal(20, 5)` | Yes | Inbound quantity in base UoM. Client-side Zod requires `qty >= 0` (relaxed from `>= 1`; fractional quantities accepted); default `0`. |
| `cost_per_unit` | `Decimal @db.Decimal(20, 5)` | Yes | Unit cost in base currency, user-entered on the Stock-In line (pre-filled from the BU's `si.cost-from` setting as a suggestion, editable); default `0`. Passed straight through to `executeAdjustmentIn` as the new layer's cost. |
| `total_cost` | `Decimal @db.Decimal(20, 5)` | Yes | `qty × cost_per_unit`, computed client-side; default `0`. |
| `expired_at` | `DateTime @db.Timestamptz(6)` | Yes | Line expiry (migration `20260731120000_add_inflow_price_expiry`; DTO/swagger since 2026-08-03). Accepted on create, save and the detail endpoints and returned by `GET /details`; the shipped form has no input for it. |
| `note` | `String @db.VarChar` | Yes | Free-text note. |
| `info` | `Json @db.JsonB` | Yes | Extension bag; default `{}`. Passed through unmodified by `create()`; no recognised keys interpreted (no lot/expiry fields — this module has no lot-entry UI). |
| `doc_version` | `Int @db.Integer` | No | Optimistic-concurrency counter; default `0`. The FE sends it back with every updated line on `/save` (omitting it makes `/save` answer `stock_in_detail.update.N.doc_version: Required`). |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Creation timestamp. |
| `created_by_id` | `String @db.Uuid` | Yes | Creator id. |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Last-update timestamp. |
| `updated_by_id` | `String @db.Uuid` | Yes | Updater id. |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Soft-delete timestamp. |
| `deleted_by_id` | `String @db.Uuid` | Yes | Soft-delete actor id. |

**Constraints:** `@id` on `id`. FKs: `inventory_transaction_id → tb_inventory_transaction.id` (`NoAction`); `product_id → tb_product.id` (`NoAction`); `stock_in_id → tb_stock_in.id` (`NoAction`). Back-relations: many `tb_stock_in_detail_comment`, many `tb_stock_in_detail_dimension` (cascade delete with the line).
**Indexes:** `@@unique([stock_in_id, product_id, deleted_at])` as `SIT1_stock_in_product_u` (the old `dimension` column left the dedupe key when line dimensions became rows); `@@index([stock_in_id, product_id])` as `SIT2_stock_in_product_idx`; `@@index([stock_in_id])` as `SIT2_stock_in_idx`.

Comment / attachment tables for this module are documented separately — see [01a — Data Model — Comment Tables](/en/inventory/inventory-adjustment/01a-data-model-comments).

### 2.4 tb_stock_out

The **outbound adjustment document header**. Mirror-image of `tb_stock_in` with `so_no` / `so_date`. Identical (and identically unused — see § 2.2) workflow / status / audit fields; same comment / detail / detail-comment children.

| Field | Prisma Type | Nullable | Description |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `so_date` | `DateTime @db.Timestamptz(6)` | Yes | Document date. |
| `so_no` | `String @db.VarChar` | Yes | Human-readable stock-out number; unique within `deleted_at`. Reserved at create from `so_date` by `reserveStockDocumentNumbers` (type `STOCK-OUT`) inside the creating transaction. |
| `description` | `String @db.VarChar` | Yes | Header-level description; optional. |
| `adjustment_type_id` | `String @db.Uuid` | Yes | FK to `tb_adjustment_type.id` (`onDelete: NoAction`). Reason picker filters to `type = stock_out` server-side (together with `is_active`). |
| `adjustment_type_code` | `String @db.VarChar` | Yes | Snapshot. |
| `doc_status` | `enum_doc_status` | No | Schema default `draft` — written by `StockOutService.create()`; `commit()` → `completed` (after the on-hand pre-check and the ledger write); `voidStockOut()` → `voided` (+ `deleted_at`). Same lifecycle as `tb_stock_in` (§ 2.2). |
| `location_id` | `String @db.Uuid` | Yes | FK to `tb_location.id` — source location for the outbound. |
| `location_code` | `String @db.VarChar` | Yes | Snapshot. |
| `location_name` | `String @db.VarChar` | Yes | Snapshot. |
| `workflow_id` | `String @db.Uuid` | Yes | Unused by this module. |
| `workflow_name` | `String @db.VarChar` | Yes | Unused by this module. |
| `workflow_history` | `Json @db.JsonB` | Yes | Unused by this module; default `{}`. |
| `workflow_current_stage` | `String @db.VarChar` | Yes | Unused by this module. |
| `workflow_previous_stage` | `String @db.VarChar` | Yes | Unused by this module. |
| `workflow_next_stage` | `String @db.VarChar` | Yes | Unused by this module. |
| `user_action` | `Json @db.JsonB` | Yes | Unused by this module; default `{}`. |
| `last_action` | `enum_last_action` | Yes | Schema default `submitted`; not observed to be transitioned by this module. |
| `last_action_at_date` | `DateTime @db.Timestamptz(6)` | Yes | Not observed to be set by this module. |
| `last_action_by_id` | `String @db.Uuid` | Yes | Not observed to be set by this module. |
| `last_action_by_name` | `String @db.VarChar` | Yes | Not observed to be set by this module. |
| `note` | `String @db.VarChar` | Yes | Free-text. |
| `info` | `Json @db.JsonB` | Yes | Extension bag; passed through unmodified, no recognised keys. `voidStockOut()` stores the void reason on it as `info.void_reason`. |
| `doc_version` | `Int @db.Integer` | No | Default `0`. |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Creation timestamp. |
| `created_by_id` | `String @db.Uuid` | Yes | Creator id. |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Last-update timestamp. |
| `updated_by_id` | `String @db.Uuid` | Yes | Updater id. |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Soft-delete timestamp. |
| `deleted_by_id` | `String @db.Uuid` | Yes | Soft-delete actor id. |

**Constraints:** `@id` on `id`. FKs: `adjustment_type_id → tb_adjustment_type.id` (`NoAction`); `location_id → tb_location.id` (`NoAction`); `sales_consumption_id → tb_sales_consumption.id` (stock-outs produced by a Sales Consumption). Back-relations: many `tb_stock_out_detail`, many `tb_stock_out_comment`.
**Indexes:** `@@unique([so_no, deleted_at])` as `SO1_so_no_u`; `@@index([so_no])` as `SO0_so_no_idx`.

### 2.5 tb_stock_out_detail

The **per-product detail line on a stock-out document**. Similar shape to `tb_stock_in_detail`, but `cost_per_unit`/`total_cost` are **not set by `create()`** (they stay `0` while the document is a `draft`). The grid hides the `cost_per_unit` column for Stock-Out when editing. At **commit** the ledger resolves the real cost — FIFO consumes the oldest layers first, Average uses the current average (per location on `average_per_location`) — and `getPostedCost` copies the posted `cost_per_unit` / `total_cost` back onto the detail row together with `inventory_transaction_id` (same for wastage write-off, POS-sale stock-outs and a count's shortfall lines).

| Field | Prisma Type | Nullable | Description |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `inventory_transaction_id` | `String @db.Uuid` | Yes | FK to `tb_inventory_transaction.id`; `null` on a `draft`, stamped by `commit()`. |
| `stock_out_id` | `String @db.Uuid` | No | FK to `tb_stock_out.id`. |
| `sequence_no` | `Int` | Yes | Line ordering; default `1`. |
| `description` | `String @db.VarChar` | Yes | Free-text. |
| `comment` | `String @db.VarChar` | Yes | Free-text. |
| `product_id` | `String @db.Uuid` | No | FK to `tb_product.id`. |
| `product_code` | `String @db.VarChar` | Yes | Snapshot. |
| `product_name` | `String @db.VarChar` | Yes | Snapshot. |
| `product_local_name` | `String @db.VarChar` | Yes | Localised snapshot. |
| `product_sku` | `String @db.VarChar` | Yes | SKU snapshot. |
| `qty` | `Decimal @db.Decimal(20, 5)` | Yes | Outbound quantity, entered positive on the form; default `0`. Client-side Zod requires `qty >= 0` (relaxed from `>= 1`). At commit the service pre-checks Σ qty per product against on-hand (`STOCK_OUT_INSUFFICIENT_STOCK`). |
| `cost_per_unit` | `Decimal @db.Decimal(20, 5)` | Yes | `0` on a draft (the form shows only an estimate, and the estimate is **not** persisted — FE-5: a reopened draft reads Cost/Unit `0.00`); set to the **posted** unit cost (absolute value) at commit (see note above). |
| `total_cost` | `Decimal @db.Decimal(20, 5)` | Yes | `0` on a draft; set to the **posted** total cost (absolute value) at commit, like `cost_per_unit`. The frontend's client-side preview (`useProductCostByLocationQty`) is never persisted. |
| `note` | `String @db.VarChar` | Yes | Free-text. |
| `info` | `Json @db.JsonB` | Yes | Extension bag; default `{}`. Passed through unmodified; no recognised keys (no lot-override field — this module has no lot UI). |
| `doc_version` | `Int @db.Integer` | No | Default `0`. The FE sends it back with every updated line on `/save`, same as the stock-in side. |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Creation timestamp. |
| `created_by_id` | `String @db.Uuid` | Yes | Creator id. |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Last-update timestamp. |
| `updated_by_id` | `String @db.Uuid` | Yes | Updater id. |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Soft-delete timestamp. |
| `deleted_by_id` | `String @db.Uuid` | Yes | Soft-delete actor id. |

**Constraints:** `@id` on `id`. FKs: `inventory_transaction_id → tb_inventory_transaction.id` (`NoAction`); `product_id → tb_product.id` (`NoAction`); `stock_out_id → tb_stock_out.id` (`NoAction`). Back-relations: many `tb_stock_out_detail_comment`, many `tb_stock_out_detail_dimension` (cascade delete with the line).
**Indexes:** `@@unique([stock_out_id, product_id, deleted_at])` as `SOT1_stock_out_product_u`; `@@index([stock_out_id, product_id])` as `SOT2_stock_out_product_idx`; `@@index([stock_out_id])` as `SOT2_stock_out_idx`.

## 3. Relationships

```
tb_adjustment_type  (reason-code master — stock_in or stock_out direction; the picker filters server-side by type + is_active)
    │  enum_adjustment_type ∈ {stock_in, stock_out, eop_in, eop_out}
    │
    ├─1──*──► tb_stock_in   (inbound adjustment document — draft at creation, completed at commit, voided by void)
    │           │
    │           ├─1──*──► tb_stock_in_detail   (per-product line, cost_per_unit user-entered)
    │           │           │
    │           │           ├──► tb_inventory_transaction (inventory_transaction_id, stamped at commit)
    │           │           ├──► tb_product
    │           │           ├─1──*──► tb_stock_in_detail_comment
    │           │           └─1──*──► tb_stock_in_detail_dimension (per-line dimension rows, unique per dimension_id)
    │           │
    │           ├─1──*──► tb_stock_in_comment (header comments)
    │           └──► tb_location  (location_id — destination of inbound)
    │
    └─1──*──► tb_stock_out  (outbound adjustment document — draft at creation, completed at commit, voided by void)
                │
                ├─1──*──► tb_stock_out_detail   (per-product line, cost_per_unit/total_cost 0 until commit stamps the posted cost)
                │           │
                │           ├──► tb_inventory_transaction (inventory_transaction_id, stamped at commit)
                │           ├──► tb_product
                │           ├─1──*──► tb_stock_out_detail_comment
                │           └─1──*──► tb_stock_out_detail_dimension (per-line dimension rows, unique per dimension_id)
                │
                ├─1──*──► tb_stock_out_comment
                ├──► tb_sales_consumption (sales_consumption_id — set on stock-outs a Sales Consumption produced)
                └──► tb_location  (location_id — source of outbound)


commit() writes the ledger rows in one transaction (create stays a draft):
    ▼
tb_inventory_transaction  (header: inventory_doc_type ∈ {stock_in, stock_out},
                                   inventory_doc_no = tb_stock_in.id / tb_stock_out.id)
    │
    └─1──*──► tb_inventory_transaction_detail  (qty signed by direction,
                                                  cost_per_unit, total_cost,
                                                  from_lot_no / current_lot_no)
                │
                └─1──*──► tb_inventory_transaction_cost_layer
                            (enum_transaction_type ∈ {adjustment_in, adjustment_out},
                             lot_no, lot_seq_no, in_qty / out_qty,
                             cost_per_unit, average_cost_per_unit)
```

Notes:

- **Two parallel document trees, one classifier.** `tb_stock_in` and `tb_stock_out` are independent Prisma models with the same shape; the `tb_adjustment_type` row's `type` column filters which reasons appear on which document's picker (a server-side `type` + `is_active` filter since the lookup moved to server search), but the backend's header validation only checks that the referenced `tb_adjustment_type` row exists — it does not re-check `type` matches the document's direction, so a direct API call with a mismatched-direction reason is still not rejected server-side.
- **Per-line dimensions are rows, not JSON.** `tb_stock_in_detail_dimension` / `tb_stock_out_detail_dimension` store one row per dimension of a line (`dimension_id` unique per line, typed value columns `value_text` / `value_number` / `value_date` / `value_boolean`, plus `dimension_value_id`, `dimension_code`, `value_code`); they cascade-delete with their line. The FE sends `dimensions` on create / save only for lines the user edited (`dimensions_dirty`), and the IA-commit checkpoint reads the stored rows (see [02 — Business Rules](/en/inventory/inventory-adjustment/02-business-rules)). The dimension master itself is `tb_dimension` (renamed from `gl_dimension`, `6eb676345`) — out of this module's scope.
- **Inventory-transaction back-reference is populated at commit.** Each detail row carries `inventory_transaction_id` as a nullable FK: it is `null` for the whole life of a `draft` and is stamped by `commit()` in the same transaction that writes the ledger rows (`executeAdjustmentIn` / `executeAdjustmentOut`). A `completed` document normally has it set — physical-count rollup rows now get it too (that path posts). Exception: an average-method stock-in dated in a later period completes at commit **without** movements (`isHeldUntilBroughtForward`) and stays `null` until the period close posts it (`postHeldStockIns`). The reverse link is by id only — there is no Prisma `@relation` from the ledger back to the adjustment line.
- **No lot data anywhere in this module's UI.** Lot identity (`current_lot_no` / `from_lot_no` on `tb_inventory_transaction_detail`, `lot_no` / `lot_index` on `tb_inventory_transaction_cost_layer`) is generated mechanically by the ledger (`{location_code}{YYMM}{seq4}` format from `buildLotNo`) — there is no lot-picker, lot-entry field, or expiry-date field anywhere in `ia-item-fields.tsx` / `ia-item-table.tsx` / `ia-form-schema.ts`.
- **`adjustment_type_code` is a snapshot, not a live join.** Both documents persist the snapshot code on the header for performance and audit; deleting / renaming the reason code after posting does not retroactively change the historical document.
- **All explicit `@relation` FK declarations use `onDelete: NoAction, onUpdate: NoAction`** — referential integrity is preserved by application-level soft-delete (`deleted_at`), not by cascade.

## 4. Enums

- **`enum_adjustment_type`**: direction classifier on `tb_adjustment_type.type`. Four values, no default declared:
  - `stock_in` — filters into the Stock-In reason picker.
  - `stock_out` — filters into the Stock-Out reason picker.
  - `eop_in` / `eop_out` — the end-of-period types the physical-count rollup stamps on its documents (seeded as `EOP-IN` / `EOP-OUT`). The merged `inventory-adjustments` gateway list now labels each stock-in / stock-out row by its adjustment type (`getAdjustmentTypeKinds` → `labelRow`) so these rows show as `eop_in` / `eop_out`, and a `type` filter keeps only rows with that label; if the type lookup fails rows fall back to plain `stock_in` / `stock_out`. Not offered by either creation screen's reason picker.
- **`enum_doc_status`**: document lifecycle column on `tb_stock_in.doc_status` / `tb_stock_out.doc_status`. Schema default `draft`. Five values exist on the shared enum; three are assigned by this module's own code:
  - `draft` — written by `create()` (`POST /stock-ins` | `/stock-outs`); the only editable / removable state. A draft dated in the period blocks **Start Period Close**.
  - `in_progress` — never assigned anywhere in this module's code.
  - `completed` — written by `commit()` (`PATCH /{id}/commit`) after the ledger rows are posted; read-only thereafter.
  - `cancelled` — never assigned anywhere in this module's code.
  - `voided` — assigned by the void endpoint (`voidStockIn` / `voidStockOut`), which posts the reversal legs for a committed document and sets `deleted_at` in the same update — so a voided document disappears from list/detail queries. The UI offers **Void** only in Edit mode (drafts); voiding a posted document is API-only.
- **`enum_last_action`**: column exists (`submitted`, `approved`, `reviewed`, `rejected`, default `submitted`) but is not observed to be read or written by `stock-in.service.ts` / `stock-out.service.ts`.
- **`enum_comment_type`**: on `tb_stock_in_comment.type` / `tb_stock_in_detail_comment.type` / `tb_stock_out_comment.type` / `tb_stock_out_detail_comment.type`. Default `user`. Two values: `user`, `system`.

## 5. Notes on carmen/docs

`../carmen/docs/inventory-adjustment/` describes a design centred on a single `InventoryAdjustment` entity with an embedded `items[]`/`lots[]` array, GL journal-entry postings, and a threshold-gated multi-role approval chain (Store Keeper → Inventory Controller → Finance). None of that matches the current implementation:

| # | carmen/docs framing | What the code actually does |
|---|------|------|
| 1 | Single `InventoryAdjustment` entity with a `type: 'IN' \| 'OUT'` discriminator. | Two independent tables, `tb_stock_in` and `tb_stock_out`, with no shared parent — confirmed accurate framing to keep, see § 3. |
| 2 | `AdjustmentReason` interface with `type: 'IN' \| 'OUT' \| 'BOTH'`, `requiresDocument`, `requiresQualityCheck`, `glAccount` fields. | `tb_adjustment_type` has only `code`, `name`, `type` (`enum_adjustment_type`, no `BOTH` value), `description`, `is_active`, `note`. No `glAccount`/`requiresDocument`/`requiresQualityCheck` field exists, and no code anywhere in the frontend or backend reads or writes those key names inside the `info` JSON (the table's `dimension` JSON column was dropped in migration `20261117150000_drop_dimension_json`) — this is not a JSON-vs-column distinction, the concept itself is absent. |
| 3 | Three-state `Draft → Posted → Void` lifecycle with threshold-based approval routing to Inventory Controller / Finance. | The three states are now real (`draft` → `completed` via commit → `voided` via void), but there is no approval routing at all: anyone with the module permission commits; a repo-wide search finds zero `threshold` hits in this module's backend code. See § 4. |
| 4 | Embedded `journalEntries: JournalEntry[]`. | No GL/journal code exists anywhere in this module (or, per the module map's earlier passes, anywhere in the backend for GRN/PO/SR either). Adjustments are a pure quantity/value ledger movement. |
| 5 | Reference number implied to be the record `id`. | The human-readable reference is `si_no` / `so_no`, generated via the running-code service; `id` is the UUID primary key. |
| 6 | "Supporting documents must be attached" for certain reasons. | Comments (`tb_stock_in_comment`/`tb_stock_out_comment`, with an `attachments` JSON array) are real and freely usable, but no validation rule ties any reason code to a required attachment — the concept of a reason flagging "requires document" does not exist in the schema or the code. |

## 6. References

- **Primary (source of truth):** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` (`tb_adjustment_type`, `tb_stock_in`, `tb_stock_in_detail`, `tb_stock_in_comment`, `tb_stock_in_detail_comment`, `tb_stock_out`, `tb_stock_out_detail`, `tb_stock_out_comment`, `tb_stock_out_detail_comment`; enums `enum_adjustment_type`, `enum_doc_status`, `enum_last_action`, `enum_comment_type`).
- **Backend services:** `apps/micro-business/src/inventory/stock-in/stock-in.service.ts`, `.../stock-out/stock-out.service.ts` (`create` → draft, `update` → `/save`, `commit`, `voidStockIn` / `voidStockOut`, `getStockMovements`), `.../inventory-period.helper.ts` (date guards), `.../inventory-transaction/inventory-transaction.service.ts` (`executeAdjustmentIn`/`executeAdjustmentOut`), `apps/backend-gateway/src/application/stock-ins/`, `stock-outs/` (`GET /`, `GET /:id`, `GET /:id/stock-movements`, `POST /`, `PATCH /:id/save`, `PATCH /:id/commit`, `…/:id/void`, `GET /:id/print-viewer`, `…/details` CRUD), `inventory-adjustments/` (read-only gateway merge of stock-in + stock-out for the list view and print viewer).
- **Frontend:** `../carmen-frontend/routes/inventory-management/inventory-adjustment/` (`ia-form.tsx`, `ia-form-hero.tsx`, `ia-form-schema.ts`, `ia-item-fields.tsx`, `use-ia-item-table.tsx`, `use-inventory-adjustment.ts`, `ia-component.tsx`), `constant/inventory-adjustment.ts` (`IA_STATUS_CONFIG`: draft / in_progress / completed / voided icons).
- **Bruno:** `../carmen-turborepo-backend-bruno/collections/carmen-inventory/inventory/stock-in/`, `inventory/stock-out/`, `inventory/inventory-adjustment/`.
- **Secondary (concept cross-check, superseded by the code — see § 5):** `../carmen/docs/inventory-adjustment/INV-ADJ-Overview.md`, `INV-ADJ-PRD.md`, `INV-ADJ-Business-Requirements.md`, `INV-ADJ-Business-Logic.md`, `INV-ADJ-Component-Structure.md`.
- E2E: `tests/731-inventory-adjustment.spec.ts` (document flow, TC-IADJ-70xxxx / 71xxxx) and `tests/732-inventory-adjustment-stock.spec.ts` (stock / cost / void outcomes, TC-IADJ-80xxxx / 81xxxx / 82xxxx), helpers `tests/helpers/ia-api.ts` + `tests/helpers/ia-cost.ts`; manual catalog `../carmen-frontend-e2e/docs/test-cases/730-inventory-adjustment.md` (60 cases); `tests/031-adjustment-type.spec.ts` covers only the reason-code master-data screen.
- Related modules: [inventory](/en/inventory/inventory) (shared ledger — `tb_inventory_transaction` / `tb_inventory_transaction_detail` / `tb_inventory_transaction_cost_layer`), [costing](/en/inventory/costing) (FIFO layer creation on Stock-In, FIFO consumption / weighted-average recompute on Stock-Out), [physical-count](/en/inventory/physical-count) (creates `tb_stock_in`/`tb_stock_out` rows directly on variance commit — see the module landing page § 2), [product](/en/inventory/product).
