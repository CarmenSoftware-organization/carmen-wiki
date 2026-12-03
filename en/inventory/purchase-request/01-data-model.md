---
title: Purchase Request — Data Model
description: Entities, fields, relationships, and enums for the purchase-request module.
published: true
date: '2026-12-02T13:22:10.000Z'
tags: purchase-request, data-model, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T09:00:00.000Z
---

# Purchase Request — Data Model

> **At a Glance**
> **Tables:** `tb_purchase_request` &nbsp;·&nbsp; `tb_purchase_request_detail` &nbsp;·&nbsp; `tb_purchase_request_detail_dimension` (per-line analytical dimensions, 2026-11) &nbsp;·&nbsp; `tb_purchase_request_comment` &nbsp;·&nbsp; `tb_purchase_request_detail_comment` &nbsp;·&nbsp; `tb_purchase_request_template` / `_detail` (recurring orders)
> **Audience:** Developer / Auditor (dev reference)
> **Key FKs:** header `→ tb_workflow`; detail `→ tb_product` / `tb_vendor` / `tb_pricelist_detail` / `tb_location` / `tb_delivery_point` / `tb_unit` ×3 (requested + approved + FOC); many-to-many bridge to PO via `tb_purchase_order_detail_tb_purchase_request_detail`
> **Audit pattern:** standard `created_*` / `updated_*` / `deleted_*`; three-qty per line (`requested` / `approved` / FOC); per-line `history` / `stages_status` JSON for workflow

> **Source of truth:** Backend Prisma schema. Always read these first when writing or updating this page:
> - `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma`
> - `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma`
>
> The `generated/client/schema.prisma` files under each package are auto-generated copies and not authoritative.

## 1. Overview

The purchase-request module owns seven tenant-schema entities: the document header (`tb_purchase_request`), its line items (`tb_purchase_request_detail`), the per-line dimension junction (`tb_purchase_request_detail_dimension`, 2026-11 — it replaced the JSON `dimension` columns the header and detail carried until the JSON-dimension retirement), workflow / activity-log comments at both header and line level (`tb_purchase_request_comment`, `tb_purchase_request_detail_comment`), and a reusable template pair (`tb_purchase_request_template`, `tb_purchase_request_template_detail`) for recurring requests such as monthly market-list orders. Workflow stage tracking is not a separate table — it lives inline on the header as JSON columns (`workflow_history`, `workflow_current_stage`, `stages_status`) plus a foreign key into the shared `tb_workflow` configuration table, while the persisted timeline of submit/approve/reject/send-back events is captured through the comment table.

**Concurrency:** updates to this document use [system-config/doc-version](/en/inventory/system-config/doc-version) optimistic locking — the client must echo the current `doc_version` on save or receive a `409 Conflict`.

**API shape vs. column shape (2026-09-17):** the tables below are the persisted, denormalised columns (`product_id` + `product_name`, `vendor_id` + `vendor_name`, …). The gateway no longer exposes them flat — `@Serialize` collapses every reference into an object (`product: { id, name, local_name, code }`, `vendor: { id, name }`, `location: { id, name, code }`, `requested_unit` / `approved_unit` / `foc_unit` / `inventory_unit` / `tax_profile` / `delivery_point`: `{ id, name }`, `currency: { id, code }`, `pricelist_detail: { id }`, header `requestor` / `department` / `workflow: { id, name }`) and adds a computed `last_price` per line. See Section 2.5.

**Pending-queue view:** `sys_v_my_pending` (migration `20260916030000_add_sys_v_my_pending`) projects `tb_purchase_request` rows that are still `draft` / `in_progress` into the cross-document queue documented in [my-approval](/en/inventory/purchase-request/my-approval); it adds a GIN index `ix_pr_user_action_execute` on `(user_action -> 'execute')`.

The PR sits upstream of [purchase-order](/en/inventory/purchase-order) in the procure-to-pay chain. Approved PR lines are linked to the resulting PO line through the bridge table `tb_purchase_order_detail_tb_purchase_request_detail` (one PO line can fan in from many PR lines for consolidation; one PR line can fan out across multiple POs for partial conversion). PR detail rows also reference [product](/en/inventory/product), [vendor-pricelist](/en/inventory/vendor-pricelist), `tb_tax_profile`, `tb_currency`, `tb_unit`, `tb_location`, `tb_delivery_point`, and `tb_vendor`, denormalising lookup fields (codes, names, snapshot prices) onto the line at submission time so historical PR data remains stable even when master records change. All PR entities live in the tenant Prisma schema; the Backstage schema contains no purchase-request models.

## 2. Entities

The relationships below mirror §3 (`tb_*` tables, exact names, cardinality) — start here for the shape before reading the column tables per entity.

```mermaid
graph LR
    wf["tb_workflow"]
    pr["tb_purchase_request"]
    prd["tb_purchase_request_detail"]
    prc["tb_purchase_request_comment"]
    prdc["tb_purchase_request_detail_comment"]
    prt["tb_purchase_request_template"]
    prtd["tb_purchase_request_template_detail"]
    prod["tb_product"]
    ven["tb_vendor"]
    pld["tb_pricelist_detail"]
    pod["tb_purchase_order_detail"]

    wf -->|"1 : N"| pr
    pr -->|"1 : N"| prd
    pr -->|"1 : N"| prc
    prd -->|"1 : N"| prdc
    prd -->|"N : 1"| prod
    prd -->|"N : 1"| ven
    prd -->|"N : 1"| pld
    prd -->|"N : N"| pod
    wf -->|"1 : N"| prt
    prt -->|"1 : N"| prtd
    prtd -->|"N : 1"| prod
```

> Diagram adapted from `carmen/docs/app/procurement/purchase-requests/DD-purchase-requests.md` · verified against `carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` (2026-09-28) · Changes: rewritten as `graph LR` per allow-list (`erDiagram` renders blank on this wiki); replaced the source's conceptual entities (`PURCHASE_REQUESTS`, `PURCHASE_REQUEST_ITEMS`, `PR_APPROVALS`, `PR_ATTACHMENTS`, `PR_COMMENTS`, `APPROVAL_STAGES`, `DEPARTMENTS`, `LOCATIONS`, `USERS`, `CURRENCIES`, `INVENTORY_ITEMS`) with the actual `tb_*` tables from this page's own §3 Relationships; dropped `PR_APPROVALS`/`APPROVAL_STAGES` (approvals are inline JSON on the header, not a separate table) and `PR_ATTACHMENTS`/`INVENTORY_ITEMS` (no PR-specific attachment table; inventory is a live read, not a stored FK); added the PR↔PO bridge and the template lines already documented on this page.

### 2.1 tb_purchase_request

PR document header. Carries reference number, requestor and department context, workflow snapshot, base-currency totals, and audit columns. One header has many detail rows and many comments.

| Field | Prisma Type | Nullable | Description |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key, generated via `gen_random_uuid()`. |
| `pr_no` | `String @db.VarChar` | No | Human-readable PR reference number. A draft carries a placeholder `DRAFT-` + 8 zero-padded digits (per-tenant counter in `tb_application_config`; migration `20261124100000_draft_no_standard` converted the old `draft-{n}` form); the first submit replaces it with the running-code number — see [02-business-rules](/en/inventory/purchase-request/02-business-rules) `PR_VAL_001`. |
| `pr_date` | `DateTime @db.Timestamptz(6)` | Yes | Document date the requestor selects on submission. |
| `description` | `String @db.VarChar` | Yes | Free-text description / justification entered on the header. |
| `workflow_id` | `String @db.Uuid` | Yes | FK into `tb_workflow` — selects the approval-chain definition this PR follows. |
| `workflow_name` | `String @db.VarChar` | Yes | Snapshot of the workflow name at submission. |
| `workflow_history` | `Json @db.JsonB` | Yes | Append-only timeline of stage transitions; default `[]`. Each entry holds `stage`, `action`, `message`, `by`, `at`. |
| `workflow_current_stage` | `String @db.VarChar` | Yes | Slug of the stage currently holding the PR. |
| `workflow_previous_stage` | `String @db.VarChar` | Yes | Slug of the stage that just released the PR. |
| `workflow_next_stage` | `String @db.VarChar` | Yes | Slug of the next stage in the chain. |
| `user_action` | `Json @db.JsonB` | Yes | Pending-action metadata, default `{}`. `{ "execute": [{ "user_id": "<user-id>" }, ...] }` listing who can act next — the pending-queue predicate matches `user_action -> 'execute' @> '[{"user_id": …}]'` (`my-pending.sql.ts`); the Prisma comment still shows the older `{ id }` key. |
| `last_action` | `enum_last_action` | Yes | Last action taken on the document; default `submitted`. |
| `last_action_at_date` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp of `last_action`. |
| `last_action_by_id` | `String @db.Uuid` | Yes | User id who performed `last_action`. |
| `last_action_by_name` | `String @db.VarChar` | Yes | Snapshot of the actor's name. |
| `pr_status` | `enum_purchase_request_doc_status` | Yes | Document status; default `draft`. |
| `requestor_id` | `String @db.Uuid` | Yes | User id who raised the PR. |
| `requestor_name` | `String @db.VarChar` | Yes | Snapshot of the requestor's display name. |
| `department_id` | `String @db.Uuid` | Yes | Department the PR belongs to. |
| `department_name` | `String @db.VarChar` | Yes | Snapshot of the department name. |
| `base_net_amount` | `Decimal @db.Decimal(15, 5)` | No | Roll-up of line `base_net_amount`; default `0`. |
| `base_total_amount` | `Decimal @db.Decimal(15, 5)` | No | Roll-up of line `base_total_price` (net + tax); default `0`. |
| `note` | `String @db.VarChar` | Yes | Free-text note attached to the header. |
| `info` | `Json @db.JsonB` | Yes | Extension bag for tenant-specific header attributes; default `{}`. |
| `doc_version` | `Int @db.Integer` | No | Optimistic-concurrency version counter; default `0`. |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Creation timestamp; defaults to `now()`. |
| `created_by_id` | `String @db.Uuid` | Yes | User id who created the row. |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Last-update timestamp; defaults to `now()`. |
| `updated_by_id` | `String @db.Uuid` | Yes | User id who last updated the row. |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Soft-delete timestamp; non-null means logically deleted. |
| `deleted_by_id` | `String @db.Uuid` | Yes | User id who soft-deleted the row. |

**Constraints:** `@id` on `id`. FK `workflow_id → tb_workflow.id` (`NoAction` on delete/update).
**Indexes:** `@@unique([pr_no, deleted_at])` as `PR0_pr_no_u`; `@@index([pr_no])` as `PR0_pr_no_idx`; `@@index([requestor_id])` as `PR0_requestor_id_idx`.

### 2.2 tb_purchase_request_detail

PR line item. Carries product reference, qty / unit triples (requested, approved, FOC), vendor and pricelist snapshot, tax and discount, line totals in both transaction and base currency, and per-line workflow stage history.

| Field | Prisma Type | Nullable | Description |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `purchase_request_id` | `String @db.Uuid` | Yes | FK to `tb_purchase_request.id`. Nullable to support draft lines unattached to a header. |
| `sequence_no` | `Int` | Yes | Line ordering within the PR; default `1`. Every read of a PR returns its lines `orderBy: { sequence_no: 'asc' }` (`purchase-request.service.ts:166`, 2026-09-18). |
| `location_id` | `String @db.Uuid` | Yes | Store / location needing the item. |
| `location_code` | `String @db.VarChar` | Yes | Snapshot of location code. |
| `location_name` | `String @db.VarChar` | Yes | Snapshot of location name. |
| `delivery_point_id` | `String @db.Uuid` | Yes | Specific delivery point. |
| `delivery_point_name` | `String @db.VarChar` | Yes | Snapshot. |
| `delivery_date` | `DateTime @db.Timestamptz(6)` | Yes | Required delivery date for this line. |
| `product_id` | `String @db.Uuid` | No | FK to `tb_product.id`. Required. |
| `product_code` | `String @db.VarChar` | Yes | Snapshot of product code. |
| `product_name` | `String @db.VarChar` | Yes | Snapshot. |
| `product_local_name` | `String @db.VarChar` | Yes | Localised product name snapshot. |
| `product_sku` | `String @db.VarChar` | Yes | Snapshot of SKU. |
| `inventory_unit_id` | `String @db.Uuid` | Yes | Inventory base unit at submission. |
| `inventory_unit_name` | `String @db.VarChar` | Yes | Snapshot. |
| `description` | `String @db.VarChar` | Yes | Line description (often overrides product name for free-text lines). |
| `comment` | `String @db.VarChar` | Yes | Line-level comment. |
| `vendor_id` | `String @db.Uuid` | Yes | FK to `tb_vendor.id` — the allocated vendor for this line. |
| `vendor_name` | `String @db.VarChar` | Yes | Snapshot. |
| `pricelist_detail_id` | `String @db.Uuid` | Yes | FK to `tb_pricelist_detail.id` — the pricelist row the price came from. |
| `pricelist_no` | `String @db.VarChar` | Yes | Snapshot of pricelist reference number. |
| `pricelist_unit` | `String @db.VarChar` | Yes | Snapshot of pricelist UoM. |
| `pricelist_price` | `Decimal @db.Decimal(20, 5)` | Yes | Snapshot of unit price from pricelist; default `0`. |
| `pricelist_type` | `enum_pricelist_compare_type` | Yes | How this price was selected (`automatic` default). |
| `currency_id` | `String @db.Uuid` | Yes | FK to `tb_currency.id` — transaction currency. |
| `currency_code` | `String @db.VarChar` | Yes | Snapshot. |
| `exchange_rate` | `Decimal @db.Decimal(15, 5)` | Yes | Transaction-to-base exchange rate; default `1`. |
| `exchange_rate_date` | `DateTime @db.Timestamptz(6)` | Yes | Effective date of the exchange rate snapshot. |
| `requested_qty` | `Decimal @db.Decimal(20, 5)` | Yes | Qty in requested UoM; default `0`. |
| `requested_unit_id` | `String @db.Uuid` | Yes | UoM the requestor entered. |
| `requested_unit_name` | `String @db.VarChar` | Yes | Snapshot. |
| `requested_unit_conversion_factor` | `Decimal @db.Decimal(20, 5)` | Yes | Conversion factor to inventory base UoM. Resolved server-side on create / save (`PR_VAL_019` in [02-business-rules](/en/inventory/purchase-request/02-business-rules)). |
| `requested_base_qty` | `Decimal @db.Decimal(20, 5)` | Yes | `requested_qty × requested_unit_conversion_factor`. |
| `approved_qty` | `Decimal @db.Decimal(20, 5)` | Yes | Qty in approved UoM; may differ from `requested_qty`. The server only rejects negative values (`verify-approve.ts:172-181`) — no upper bound. |
| `approved_unit_id` | `String @db.Uuid` | Yes | UoM used for the approved qty. |
| `approved_unit_name` | `String @db.VarChar` | Yes | Snapshot. |
| `approved_unit_conversion_factor` | `Decimal @db.Decimal(20, 5)` | Yes | Conversion factor to base UoM. Resolved server-side on create / save (`PR_VAL_019` in [02-business-rules](/en/inventory/purchase-request/02-business-rules)). |
| `approved_base_qty` | `Decimal @db.Decimal(20, 5)` | Yes | `approved_qty × approved_unit_conversion_factor`. |
| `foc_qty` | `Decimal @db.Decimal(20, 5)` | Yes | Free-of-charge qty in FOC UoM; default `0`. A line may be FOC-only (`requested_qty = 0`, `foc_qty > 0`) — accepted at submit since 2026-09 (`purchase-request.validate.ts:105-131`). |
| `foc_unit_id` | `String @db.Uuid` | Yes | UoM for FOC qty. |
| `foc_unit_name` | `String @db.VarChar` | Yes | Snapshot. |
| `foc_unit_conversion_factor` | `Decimal @db.Decimal(20, 5)` | Yes | Conversion factor to base UoM. Resolved server-side on create / save (`PR_VAL_019` in [02-business-rules](/en/inventory/purchase-request/02-business-rules)). |
| `foc_base_qty` | `Decimal @db.Decimal(20, 5)` | Yes | `foc_qty × foc_unit_conversion_factor`. |
| `tax_profile_id` | `String @db.Uuid` | Yes | FK to `tb_tax_profile.id`. |
| `tax_profile_name` | `String @db.VarChar` | Yes | Snapshot. |
| `tax_rate` | `Decimal @db.Decimal(15, 5)` | Yes | Effective tax rate; default `0`. |
| `tax_amount` | `Decimal @db.Decimal(20, 5)` | Yes | Tax amount in transaction currency. |
| `base_tax_amount` | `Decimal @db.Decimal(20, 5)` | Yes | Tax amount in base currency. |
| `is_tax_adjustment` | `Boolean` | Yes | `true` when the user manually overrode the tax amount; default `false`. |
| `is_tax_included` | `Boolean` | No | `true` when the line's `pricelist_price` is **VAT-inclusive** (the Inc VAT toggle on the line) — `qty × price` is then the gross and the shared pricing function derives the pre-VAT net from it; default `false`. Carried onto the PO line on conversion. |
| `discount_rate` | `Decimal @db.Decimal(15, 5)` | Yes | Discount rate %; default `0`. |
| `discount_amount` | `Decimal @db.Decimal(20, 5)` | Yes | Discount amount in transaction currency. |
| `base_discount_amount` | `Decimal @db.Decimal(20, 5)` | Yes | Discount amount in base currency. |
| `is_discount_adjustment` | `Boolean` | Yes | `true` when the user manually overrode the discount; default `false`. |
| `sub_total_price` | `Decimal @db.Decimal(20, 5)` | Yes | `pricelist_price × approved_qty` (transaction currency). |
| `net_amount` | `Decimal @db.Decimal(20, 5)` | Yes | `sub_total_price − discount_amount`. |
| `total_price` | `Decimal @db.Decimal(20, 5)` | Yes | `net_amount + tax_amount`. |
| `base_price` | `Decimal @db.Decimal(20, 5)` | Yes | `pricelist_price × exchange_rate`. |
| `base_sub_total_price` | `Decimal @db.Decimal(20, 5)` | Yes | `base_price × approved_qty`. |
| `base_net_amount` | `Decimal @db.Decimal(20, 5)` | Yes | `base_sub_total_price − base_discount_amount`. |
| `base_total_price` | `Decimal @db.Decimal(20, 5)` | Yes | `base_net_amount + base_tax_amount`. |
| `history` | `Json @db.JsonB` | Yes | Per-line stage timeline (`seq`, `name`, `status`, `to_stage`, `message`, `by_id`, `by_name`, `at_date`); default `[]`. |
| `stages_status` | `Json @db.JsonB` | Yes | Per-line stage cursor — array of `{ seq, name, status }`; default `{}`. |
| `current_stage_status` | `String @db.VarChar` | Yes | Working copy of the current stage status. The Prisma schema declares `enum_stage_action { submit, approve, reject, review, pending }` (May 2026 enum-cleanup pass) intended to type this column; the column itself remains `String?` until a planned migration validates historical values and retypes it. Treat values outside `enum_stage_action` as legacy data that the migration will normalise. |
| `info` | `Json @db.JsonB` | Yes | Extension bag; default `{}`. |
| `doc_version` | `Int @db.Integer` | No | Optimistic-concurrency version; default `0`. |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Creation timestamp. |
| `created_by_id` | `String @db.Uuid` | Yes | Creator id. |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Last-update timestamp. |
| `updated_by_id` | `String @db.Uuid` | Yes | Updater id. |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Soft-delete timestamp. |
| `deleted_by_id` | `String @db.Uuid` | Yes | Soft-delete actor id. |

**Constraints:** `@id` on `id`. FKs: `purchase_request_id → tb_purchase_request.id`; `product_id → tb_product.id` (required); `vendor_id → tb_vendor.id`; `pricelist_detail_id → tb_pricelist_detail.id`; `tax_profile_id → tb_tax_profile.id`; `currency_id → tb_currency.id`; `location_id → tb_location.id`; `delivery_point_id → tb_delivery_point.id`; three named `@relation` FKs into `tb_unit` for requested / approved / FOC unit. Back-relation: `tb_purchase_request_detail_dimension` (per-line analytical dimensions, § 2.6).
**Indexes:** `@@unique([purchase_request_id, product_id, location_id, deleted_at])` as `PR1_purchase_request_product_location_u` (the `dimension` member was removed with the JSON-dimension drop on 2026-11-17); `@@index([product_id])` as `PRD1_product_id_idx`; `@@index([location_id])` as `PRD1_location_id_idx`; `@@index([location_id, product_id])` as `PRD1_location_product_idx`; `@@index([purchase_request_id])` as `PRD1_purchase_request_id_idx`.

Comment / attachment tables for this module are documented separately — see [01a — Data Model — Comment Tables](/en/inventory/purchase-request/01a-data-model-comments).

**Delete semantics:** a PR is never hard-deleted. `DELETE /:bu_code/purchase-requests/:id` (and `DELETE …/batch`) stamps `deleted_at` on the header and on each detail row — duplicate-key detail rows get staggered timestamps so the partial unique index `PR1_purchase_request_product_location_u` is not violated (`purchase-request.service.ts:1753-1850`, batch path). Only `draft` rows can be deleted, and only by the owner (`created_by_id` or `requestor_id`, `common/helpers/document-ownership.helper.ts`) or a Backstage super-admin.

### 2.3 tb_purchase_request_template

Header for a reusable PR template (e.g. a weekly market-list set). Templates do not themselves enter a workflow — they seed new PRs.

| Field | Prisma Type | Nullable | Description |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `name` | `String @db.VarChar` | No | Template name. |
| `description` | `String @db.VarChar` | Yes | Free-text description. |
| `workflow_id` | `String @db.Uuid` | Yes | FK into `tb_workflow` — default workflow for PRs spawned from this template. |
| `workflow_name` | `String @db.VarChar` | Yes | Snapshot of workflow name. |
| `is_active` | `Boolean` | Yes | Whether the template is selectable; default `true`. |
| `note` | `String @db.VarChar` | Yes | Free-text note. |
| `info` | `Json @db.JsonB` | Yes | Extension bag; default `{}`. |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Creation timestamp. |
| `created_by_id` | `String @db.Uuid` | Yes | Creator id. |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Last-update timestamp. |
| `updated_by_id` | `String @db.Uuid` | Yes | Updater id. |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Soft-delete timestamp. |
| `deleted_by_id` | `String @db.Uuid` | Yes | Soft-delete actor id. |

**Constraints:** `@id` on `id`. FK `workflow_id → tb_workflow.id`.
**Indexes:** `@@unique([name, workflow_id, deleted_at])` as `PRT1_name_workflow_id_u`; `@@index([workflow_id])` as `PRT1_workflow_id_idx`; `@@index([name])` as `PRT1_name_idx`.

### 2.4 tb_purchase_request_template_detail

Line item belonging to a PR template. Schema mirrors `tb_purchase_request_detail` for the fields a template needs to seed — product, location, requested qty / unit, FOC, tax, discount, currency — but deliberately omits approval-side fields (`approved_qty`, `approved_unit_*`, workflow `history`, `stages_status`) and the `vendor_id` / `pricelist_detail_id` columns; those are set at PR creation time, not stored on the template.

| Field | Prisma Type | Nullable | Description |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `purchase_request_template_id` | `String @db.Uuid` | Yes | FK to `tb_purchase_request_template.id`. |
| `location_id` | `String @db.Uuid` | Yes | Store / location. |
| `location_code` | `String @db.VarChar` | Yes | Snapshot. |
| `location_name` | `String @db.VarChar` | Yes | Snapshot. |
| `delivery_point_id` | `String @db.Uuid` | Yes | Delivery point. |
| `delivery_point_name` | `String @db.VarChar` | Yes | Snapshot. |
| `product_id` | `String @db.Uuid` | No | FK to `tb_product.id`. Required. |
| `product_code` | `String @db.VarChar` | Yes | Snapshot. |
| `product_name` | `String @db.VarChar` | Yes | Snapshot. |
| `product_local_name` | `String @db.VarChar` | Yes | Snapshot. |
| `product_sku` | `String @db.VarChar` | Yes | Snapshot. |
| `inventory_unit_id` | `String @db.Uuid` | Yes | Inventory base unit. |
| `inventory_unit_name` | `String @db.VarChar` | Yes | Snapshot. |
| `description` | `String @db.VarChar` | Yes | Line description. |
| `comment` | `String @db.VarChar` | Yes | Line comment. |
| `currency_id` | `String @db.Uuid` | Yes | FK to `tb_currency.id`. |
| `currency_code` | `String @db.VarChar` | Yes | Snapshot. |
| `exchange_rate` | `Decimal @db.Decimal(15, 5)` | Yes | Default exchange rate; default `1`. |
| `exchange_rate_date` | `DateTime @db.Timestamptz(6)` | Yes | Effective date. |
| `requested_qty` | `Decimal @db.Decimal(20, 5)` | Yes | Default requested qty; default `0`. |
| `requested_unit_id` | `String @db.Uuid` | Yes | Requested UoM. |
| `requested_unit_name` | `String @db.VarChar` | Yes | Snapshot. |
| `requested_unit_conversion_factor` | `Decimal @db.Decimal(20, 5)` | Yes | Conversion factor. |
| `requested_base_qty` | `Decimal @db.Decimal(20, 5)` | Yes | Default base qty. |
| `foc_qty` | `Decimal @db.Decimal(20, 5)` | Yes | Default FOC qty. |
| `foc_unit_id` | `String @db.Uuid` | Yes | FOC UoM. |
| `foc_unit_name` | `String @db.VarChar` | Yes | Snapshot. |
| `foc_unit_conversion_factor` | `Decimal @db.Decimal(20, 5)` | Yes | Conversion factor. |
| `foc_base_qty` | `Decimal @db.Decimal(20, 5)` | Yes | Default base FOC qty. |
| `tax_profile_id` | `String @db.Uuid` | Yes | FK to `tb_tax_profile.id`. |
| `tax_profile_name` | `String @db.VarChar` | Yes | Snapshot. |
| `tax_rate` | `Decimal @db.Decimal(15, 5)` | Yes | Default tax rate. |
| `tax_amount` | `Decimal @db.Decimal(20, 5)` | Yes | Default tax amount. |
| `base_tax_amount` | `Decimal @db.Decimal(20, 5)` | Yes | Default base tax amount. |
| `is_tax_adjustment` | `Boolean` | Yes | Default tax-adjustment flag. |
| `discount_rate` | `Decimal @db.Decimal(15, 5)` | Yes | Default discount rate. |
| `discount_amount` | `Decimal @db.Decimal(20, 5)` | Yes | Default discount amount. |
| `base_discount_amount` | `Decimal @db.Decimal(20, 5)` | Yes | Default base discount amount. |
| `is_discount_adjustment` | `Boolean` | Yes | Default discount-adjustment flag. |
| `is_active` | `Boolean` | Yes | Whether this template line is enabled; default `true`. |
| `info` | `Json @db.JsonB` | Yes | Extension bag; default `{}`. |
| `doc_version` | `Int @db.Integer` | No | Optimistic-concurrency version; default `0`. |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Creation timestamp. |
| `created_by_id` | `String @db.Uuid` | Yes | Creator id. |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Last-update timestamp. |
| `updated_by_id` | `String @db.Uuid` | Yes | Updater id. |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Soft-delete timestamp. |
| `deleted_by_id` | `String @db.Uuid` | Yes | Soft-delete actor id. |

**Constraints:** `@id` on `id`. FKs: `purchase_request_template_id → tb_purchase_request_template.id`; `product_id → tb_product.id` (required); `currency_id → tb_currency.id`; `tax_profile_id → tb_tax_profile.id`; `location_id → tb_location.id`; two named `@relation` FKs into `tb_unit` for requested and FOC unit.
**Indexes:** `@@unique([purchase_request_template_id, product_id, location_id, deleted_at])` as `PRT1_purchase_request_template_product_location_u`; `@@index([purchase_request_template_id, product_id, location_id])` as `PRT2_purchase_request_template_product_location_idx`; `@@index([purchase_request_template_id])` as `PRT2_purchase_request_template_idx`.

### 2.5 API response shape (gateway serializer)

`apps/backend-gateway/src/common/dto/purchase-request/purchase-request.serializer.ts` defines what the REST layer returns for a PR; it is **not** a 1:1 view of the columns above. Pseudo-shape of one detail line as returned by `GET /:bu_code/purchase-requests/:id`:

```
detail {
  id, purchase_request: { id }, sequence_no,
  location: { id, name, code }, location_type, delivery_point: { id, name }, delivery_date,
  product: { id, name, local_name, code }, product_sku,
  inventory_unit: { id, name }, description, comment,
  vendor: { id, name }, pricelist_detail: { id }, pricelist_no, pricelist_unit,
  pricelist_price, pricelist_type, last_price: { cost_per_unit, ... } | null,
  currency: { id, code }, exchange_rate, exchange_rate_date,
  requested_qty, requested_unit: { id, name },
  approved_qty,  approved_unit:  { id, name },
  foc_qty,       foc_unit:       { id, name },
  tax_profile: { id, name }, tax_rate, tax_amount, is_tax_adjustment,
  discount_rate, discount_amount, is_discount_adjustment,
  sub_total_price, net_amount, total_price,
  current_stage_status, history[], dimensions[], doc_version, created_at, updated_at
}
header {
  id, pr_no, pr_date, pr_status, description, doc_version,
  requestor: { id, name }, department: { id, name }, workflow: { id, name },
  workflow_history[], workflow_current_stage, workflow_next_stage, workflow_previous_stage,
  last_action, info, audit..., purchase_request_detail[],
  hidden_fields: ('price_per_unit' | 'total_price')[],        // [] unless the caller's stage hides prices
  stage_actions: { approve, reject, sendback } | null         // detail only; false = the stage switched that action off
}
// list rows carry hidden_fields too; hidden keys are null, not absent
```

The frontend types mirror this (`../carmen-frontend/types/purchase-request.ts` — `product: EntityRef | null`, `vendor: EntityRef | null`, …; commit `f303dd96`, 2026-09-17). Create / save payloads still send the flat `*_id` fields; the gateway's `@ExpandRefs` resolves them. The same collapse applies to `tb_purchase_request_template` (Section 2.4): `workflow`, `product`, `location`, `requested_unit`, `foc_unit`, `currency`, `delivery_point`, `inventory_unit` are objects on the wire (commit `16069088`). Since 2026-11 each detail line also carries `dimensions[]` — the `LineDimensionResponseSchema` projection of the child table in § 2.6 (`dimension_id`, `dimension_code`, `dimension_value_id`, the typed value fields and the value's display label); save / approve payloads accept the same `dimensions[]` array per line.

### 2.6 tb_purchase_request_detail_dimension

Per-line analytical dimensions (2026-11). One row per (line, dimension); replaces the JSON `dimension` columns the header and detail carried until the `feature/inventory-line-dimension` epic dropped them (`chore/retire-dimension-json`, 2026-11-17 — the JSON columns were removed from 81 tables). Populated from the PR form's per-line dimension strip and validated at submit against the dimension rules of the account each line resolves from the **AP** side of the BU's account mapping (`mapping_type = AP`, `movement = grn`) (see [02-business-rules](/en/inventory/purchase-request/02-business-rules) `PR_VAL_020`).

| Field | Prisma Type | Nullable | Description |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `purchase_request_detail_id` | `String @db.Uuid` | No | FK to `tb_purchase_request_detail.id`; `onDelete: Cascade`. |
| `dimension_id` | `String @db.Uuid` | No | FK to `tb_dimension.id` (the dimension master: `code` VarChar(20), `name`, `is_active`). |
| `value_text` | `String @db.VarChar(20)` | Yes | Typed text value. |
| `value_number` | `Decimal @db.Decimal(20, 5)` | Yes | Typed number value. |
| `value_date` | `DateTime @db.Date` | Yes | Typed date value. |
| `value_boolean` | `Boolean` | Yes | Typed boolean value. |
| `dimension_value_id` | `String @db.Uuid` | Yes | FK to `tb_dimension_value.id` when the value is a lookup option. |
| `dimension_code` | `String @db.VarChar(20)` | No | Snapshot of the dimension code. |
| `value_code` | `String @db.VarChar(30)` | No | Snapshot of the value code. |
| `created_at` / `created_by_id` | timestamp / uuid | Yes | Creation audit only — the junction rows are replace-on-write, never updated. |

**Constraints:** `@@unique([purchase_request_detail_id, dimension_id])` as `purchaserequestdetaildimension_u`. Twin tables exist for the other scoped documents: `tb_purchase_order_detail_dimension`, `tb_good_received_note_detail_dimension`, `tb_store_requisition_detail_dimension`, `tb_stock_in_detail_dimension`, `tb_stock_out_detail_dimension`. Whether a document carries rows at all is the BU's line-dimension scope (`dimension.start-from` in `tb_business_unit.config`, [02-business-rules](/en/inventory/purchase-request/02-business-rules) §6).

## 3. Relationships

```
tb_workflow
    │  1
    │
    │ * workflow_id
    ▼
tb_purchase_request ──1──*──► tb_purchase_request_comment
    │  1
    │
    │ * purchase_request_id
    ▼
tb_purchase_request_detail ──1──*──► tb_purchase_request_detail_comment
    │
    │ FK references (denormalised snapshots on the row)
    ├──► tb_product           (required, product_id)
    ├──► tb_vendor             (vendor_id)
    ├──► tb_pricelist_detail   (pricelist_detail_id)
    ├──► tb_tax_profile        (tax_profile_id)
    ├──► tb_currency           (currency_id)
    ├──► tb_location           (location_id)
    ├──► tb_delivery_point     (delivery_point_id)
    └──► tb_unit  ×3           (requested_unit_id, approved_unit_id, foc_unit_id — named relations)

tb_purchase_request_detail ──*──*──► tb_purchase_order_detail
    via bridge tb_purchase_order_detail_tb_purchase_request_detail
    (po_detail_id, pr_detail_id) — many PR lines can fan into one PO line
    (consolidation); one PR line can fan into many PO lines (partial conversion).

tb_workflow
    │
    │ * workflow_id
    ▼
tb_purchase_request_template
    │
    │ * purchase_request_template_id
    ▼
tb_purchase_request_template_detail
    │
    ├──► tb_product           (required)
    ├──► tb_currency
    ├──► tb_tax_profile
    ├──► tb_location
    └──► tb_unit  ×2           (requested_unit_id, foc_unit_id)
```

Notes:

- **Header → detail** is 1-to-many. The detail's `purchase_request_id` is nullable, which permits orphan / scratch lines but is enforced 1-to-many in practice by the application layer.
- **Header → comment** and **detail → comment** are both 1-to-many. The comment table is the persistent record of workflow activity; the JSON columns on the header (`workflow_history`, `stages_status`) are the in-place cursor.
- **PR → PO** is many-to-many via `tb_purchase_order_detail_tb_purchase_request_detail` to support both PR consolidation (multiple PRs → one PO) and partial conversion (one PR → multiple POs).
- **Template → template_detail** mirrors header → detail but is one-to-many for seeding only; templates do not have their own approval chain.
- All `@relation` FK declarations use `onDelete: NoAction, onUpdate: NoAction`, so referential integrity is preserved by application-level soft-delete (`deleted_at`) rather than cascade.

## 4. Enums

- **`enum_purchase_request_doc_status`**: `draft` (`ร่าง` — initial editable state, no commitment), `in_progress` (`กำลังดำเนินการ` — submitted and traversing the approval chain), `voided` (`โมฆะ` — terminal state; written **only** by the approver Reject path, `purchase-request.service.ts:2201`. A draft the requestor abandons is soft-deleted, not voided, and no administrative "void" endpoint exists — see [03-user-flow](./03-user-flow) § 2), `approved` (`อนุมัติ` — chain complete, ready for procurement conversion), `completed` (`เสร็จสิ้น` — fully converted to PO and closed). The previously-separate `cancelled` value was dropped in the May 2026 enum-cleanup pass; all termination paths now converge on `voided`.
- **`enum_purchase_order_type`**: `manual` (PO created directly by procurement without an upstream PR), `purchase_request` (PO sourced from one or more PRs via the conversion flow — also the default value on `tb_purchase_order.po_type`, which is why PR-sourced is the standard procure-to-pay path).
- **`enum_last_action`**: `submitted`, `approved`, `reviewed`, `rejected` — used by `tb_purchase_request.last_action` to capture the most recent workflow action.
- **`enum_comment_type`**: `user` (human-authored comment), `system` (auto-generated activity-log entry written by the workflow engine).
- **`enum_pricelist_compare_type`**: referenced by `tb_purchase_request_detail.pricelist_type` to describe how the price snapshot was selected (default `automatic` — see [vendor-pricelist](/en/inventory/vendor-pricelist) for the full enum values).
- **`enum_stage_role`**: `create`, `approve`, `purchase`, `issue`, `view_only` — used by the shared `tb_workflow` configuration to label what each stage allows; surfaces on the PR through the `workflow_*` columns.

## 5. Divergences from carmen/docs

The legacy `data-models.md` document describes TypeScript front-end interfaces (`PurchaseRequest`, `PurchaseRequestItem`, etc.), not Prisma entities. The interfaces have a different shape and naming convention from the persisted schema; the items below capture material differences that downstream documentation must reconcile.

| # | Item | carmen/docs says | Prisma has | Action |
|---|------|------------------|------------|--------|
| 1 | Document status values | `enum DocumentStatus { Draft, Submitted, InProgress, Completed, Rejected }` | `enum_purchase_request_doc_status { draft, in_progress, voided, approved, completed }` | Treat Prisma as canonical. `Submitted` in the UI maps to `in_progress`; `Rejected` is not a stored status (rejection terminates the chain and the PR is `voided`); `approved` exists in Prisma but not in the carmen/docs enum; `voided` has no carmen/docs counterpart. The `cancelled` value was present in earlier revisions of this wiki and earlier schema iterations but was dropped in the May 2026 enum-cleanup pass — all termination paths now converge on `voided`. Update `02-business-rules` and the front-end status enum accordingly. |
| 2 | PR type | TypeScript `enum PRType { GeneralPurchase, MarketList, AssetPurchase, ServiceRequest }` | No `pr_type` / `type` column on `tb_purchase_request`; the schema carries no enumerated PR type. PR-type behaviour is currently configured indirectly via workflow selection and the `info` extension field. | Either add a Prisma `pr_type` column + enum (preferred, requires migration), or document the workaround that PR type is encoded under `info.pr_type`. Decision pending; flag for backend architecture review. |
| 3 | Workflow stages | TypeScript `enum WorkflowStage { requester, departmentHeadApproval, purchaseCoordinatorReview, financeManagerApproval, generalManagerApproval, completed }` | No fixed stage enum. Stages are user-configurable rows in `tb_workflow` referenced through `tb_purchase_request.workflow_id`; the current stage slug is stored as `workflow_current_stage` (string), and the role-per-stage label uses `enum_stage_role` (`create / approve / purchase / issue / view_only`). | Document the configurable workflow as canonical; the carmen/docs enum represents only one default configuration. |
| 4 | Workflow status | TypeScript `enum WorkflowStatus { pending, approved, rejected }` distinct from document status | No separate workflow-status column. `tb_purchase_request.last_action` (`submitted / approved / reviewed / rejected`) covers the same intent. | Drop the front-end `WorkflowStatus` enum in favour of `last_action` + `workflow_current_stage`. |
| 5 | Line status | TypeScript `PurchaseRequestItemStatus = "Pending" \| "Accepted" \| "Rejected" \| "Review"` | `tb_purchase_request_detail` has no scalar status field; per-line state is stored in the `stages_status` JSON column and `current_stage_status` string. The schema now declares `enum_stage_action { submit, approve, reject, review, pending }` (May 2026 cleanup pass) intended to type `current_stage_status`, but the column itself remains `String?` until a planned migration validates historical values — see Section 2.2 field row and Section 4 for the enum body. | Migration to retype `current_stage_status` as `enum_stage_action` is pending. After migration, the front-end's `PurchaseRequestItemStatus` set will map directly: `Pending → pending`, `Accepted → approve`, `Rejected → reject`, `Review → review`. |
| 6 | Vendor on header | `PurchaseRequest.vendor: string; vendorId: number` (header-level vendor) | Vendor is a **line-level** denormalised reference (`tb_purchase_request_detail.vendor_id` / `vendor_name`). The header has no vendor column. | Front-end "header vendor" must be derived (e.g. show the first line's vendor or `Mixed`); update the interface. |
| 7 | `deliveryDate` on header | Present on `PurchaseRequest` | Header has no `delivery_date`. Each line carries its own `tb_purchase_request_detail.delivery_date`. | Same as above — derived field, not stored. |
| 8 | Reference number format | Documented as `PR-2301-0001` | `tb_purchase_request.pr_no` is `VarChar` with no format constraint at the DB level; format is enforced by the application. | Note that the format is application-policy, not schema-enforced. |

## 6. References

- **Primary (source of truth):** Prisma schemas listed in the header callout — concretely `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` (all PR models) and `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` (renamed from `-platform` in 2026-10; verified to contain no PR models).
- **Secondary (concept cross-check):** `../carmen/docs/purchase-request-management/data-models.md` — TypeScript front-end interfaces; divergences captured in Section 5.
- Related modules: [purchase-order](/en/inventory/purchase-order) (conversion target), [product](/en/inventory/product) (line product reference), [vendor-pricelist](/en/inventory/vendor-pricelist) (price + tax snapshot source), [inventory](/en/inventory/inventory) (on-hand context for the requestor).
