---
title: Adjustment Type
description: Coded reasons for stock-in / stock-out adjustments — used by the inventory-adjustment module's manual postings; physical count and spot check do not set it.
published: true
date: '2026-12-02T14:29:43.000Z'
tags: master-data, adjustment-type, configuration, carmen-software
editor: markdown
dateCreated: 2026-05-16T08:00:00.000Z
---

# Adjustment Type

> **At a Glance**
> **Owner:** Product Admin &nbsp;·&nbsp; **Table:** `tb_adjustment_type` &nbsp;·&nbsp; **Used by:** inventory-adjustment's manual Stock-In / Stock-Out forms, Wastage Reporting, the POS sale stock-out (code `SALE`) and physical count's `eop_in` / `eop_out` rollup — nullable FK; never touched by spot check &nbsp;·&nbsp; Coded reason for a manually-entered stock-in / stock-out movement.

![Adjustment Type screen](/screenshots/master-data/adjustment-type.png)

## 1. What & Who

Adjustment types classify *why* a stock balance moves up or down — write-off, write-on, spoilage, theft, transfer error, etc. `adjustment_type_id` on `tb_stock_in` / `tb_stock_out` is **nullable**, and it is populated by the [inventory-adjustment](/en/inventory/inventory-adjustment) module's manual Stock-In / Stock-Out forms (picking a reason is required there) and by the system writers listed below. The `type` discriminator (`stock_in` / `stock_out`) lets the catalogue be filtered by direction there.

**Who else writes it (re-verified 2026-12-02).** [physical-count](/en/inventory/physical-count)'s variance rollup stamps the BU's oldest active `eop_in` (overage stock-in) / `eop_out` (shortage stock-out) row, found by `type`, not code (`findEopAdjustmentType`, `physical-count.service.ts`); if a needed row is missing the submit is refused before any write. The POS sale import (`stock-out-poster.ts`) uses the active `stock_out` row coded `SALE`, and [wastage-reporting](/en/inventory/inventory-adjustment/wastage-reporting) stamps the reason the user picks. [spot-check](/en/inventory/spot-check) is the only count module that never touches this table: its `submit()` creates no `tb_stock_in`/`tb_stock_out` row at all. Deactivating or deleting the only `eop_in` / `eop_out` row therefore blocks physical-count submit.

**Maintained by** Product Admin. **Read by** any developer or tester working on adjustments, physical count, or spot check posting paths.

## 2. Common Tasks

| Task | Where | Notes |
|---|---|---|
| Add a new reason | Configuration → Master Data → Adjustment Type → **New** | Set `code`, `name`, and `type` (`stock_in` or `stock_out`) |
| Deactivate a reason | Same screen → toggle `is_active` | Historical rows still resolve the name; hidden from new pickers |
| Edit description | Edit dialog | `code`, `name`, `type` should not change after first use |
| Check which reason a posting used | Open the stock-in/out record, look at the reason field | Snapshot via FK |

## 3. Validation & Errors

| Symptom / Message | Cause | Action |
|---|---|---|
| `ADJUSTMENT_TYPE_ALREADY_EXISTS` (catalog; dialog shows it under **Code**) | Duplicate `code` on a non-deleted row | Pick a different code or reactivate the existing row |
| "Type required" | Form submitted without `stock_in` / `stock_out` | Pick the direction — the UI filters by it |
| **Unconfirmed** — no delete guard or type-lock found | A direct read of `adjustment-type.service.ts`'s `delete()` and `update()` this pass found **no** check for existing stock-in/out references before soft-delete, and **no** check preventing `type` from being changed on `update()` — `...data` is spread straight into the Prisma update with only a code-uniqueness check. A prior version of this page asserted both as enforced server errors | Treat "cannot delete — referenced by postings" and "type cannot be changed" as **not enforced** until re-verified; inactivating or retyping a reason already in use will currently succeed |

## 4. Edge Cases

- **Direction flip after use is possible today.** No code blocks it — `update()` accepts a new `type` on an already-referenced row. This would corrupt direction-based reporting for existing postings; treat the prior "the system rejects it" claim as unconfirmed.
- **Deletion of a referenced reason currently succeeds.** `delete()` is an unconditional soft-delete (`is_active: false` + `deleted_at`) with no FK-reference check — historical rows still resolve the name via the (soft-deleted) FK either way.
- **GL account per adjustment type lives elsewhere.** Which account an adjustment posts to is set per location x item group x adjustment type in [chart-of-account-mapping](/en/inventory/master-data/chart-of-account-mapping) (GL tab, `movement = adjustment`), not on this record.
- **Direction filtering** is at the picker — stock-in screens never see `stock_out` rows and vice versa.

---

## 5. Data Model (Dev)

Source: tenant schema.

### 5.1 `tb_adjustment_type`

| Field | Prisma Type | Nullable | Description |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `code` | `String @db.VarChar` | No | Short code (e.g. `SPOIL`, `THEFT`, `WO`). |
| `name` | `String @db.VarChar` | No | Display name. |
| `type` | `enum_adjustment_type` | No | `stock_in` or `stock_out`. |
| `description` | `String? @db.VarChar` | Yes | Free text. |
| `chart_of_accounts_id` | `String? @db.Uuid` | Yes | Counter-account hint added by `20261016140000_account_mapping_contra_defaults`; **no FK**. Accepted on create/update and validated as an active, postable [chart-of-accounts](/en/inventory/master-data/chart-of-accounts) row (`422 GL_ACCOUNT_NOT_POSTABLE` otherwise). **Nothing reads it:** the account-mapping resolver dropped its adjustment-type fallback (commit `db3544c76`), and the frontend removed the picker again (`bd572120`, "nothing reads it"). Treat as vestigial. |
| `is_active` | `Boolean?` | Yes | Active flag. |
| `note`, `info` | — | Yes | Standard metadata (the JSON `dimension` column was dropped 2026-11-17, migration `20261117150000_drop_dimension_json`). |
| `doc_version` | `Int` | No | Optimistic-lock version (default `0`). |
| Audit columns | — | Yes | `created_*`, `updated_*`, `deleted_*`. |

**Constraints:** `@@unique([code, deleted_at])` map `AT1_code_u`. Index on `code`. Reverse relations to `tb_stock_in` and `tb_stock_out`.

`enum_adjustment_type` values: `stock_in`, `stock_out` (user-facing — appear in this picker), plus `eop_in`, `eop_out` (end-of-period types: the frontend dialog offers only `stock_in` / `stock_out`, but physical-count submit requires an active row of each — see § 1). See [inventory-adjustment/01-data-model](/en/inventory/inventory-adjustment/01-data-model) § 4 for the full enum.

## 6. Business Rules

- **Uniqueness.** `code` is unique among non-deleted rows (DB-enforced).
- **Deletion guards — unconfirmed.** No reference check was found in `delete()`; soft-delete succeeds unconditionally even when stock-in/out rows point to the reason.
- **Validation.** `code`, `name`, and `type` are required on create. `update()` does not block changing `type` after first use — confirmed absent, not just unconfirmed.
- **Lifecycle.** Inactive reasons stay readable on historical adjustments; hidden from new-adjustment pickers.
- **Direction filtering.** UI pickers filter by `type` — the discriminator never needs re-filtering downstream.
- **Default sort.** `GET /adjustment-types` with no `?sort=` returns `code:asc, name:asc, id:asc` (`adjustment-type.service.ts`, `withDefaultSort`, 2026-09-13).

## 7. Cross-References

- [inventory-adjustment](/en/inventory/inventory-adjustment) — every manual Stock-In / Stock-Out line carries an adjustment-type FK; the only module that actually sets it.
- [physical-count](/en/inventory/physical-count) — its variance rollup creates `tb_stock_in`/`tb_stock_out` rows directly, stamped with the BU's active `eop_in` / `eop_out` adjustment type (`PHC_POST_002`).
- [chart-of-account-mapping](/en/inventory/master-data/chart-of-account-mapping) — one GL mapping row per active adjustment type.
- [spot-check](/en/inventory/spot-check) — its `submit()` does not create `tb_stock_in`/`tb_stock_out` rows at all, so it never references this table.

## 8. References

- **Prisma:** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `tb_adjustment_type` (line ~3322), `enum_adjustment_type` (~3315) at backend `0439c1646`.
- **E2E:** `../carmen-frontend-e2e/tests/031-adjustment-type.spec.ts` + `docs/test-cases/gaps/031-adjustment-type-gap.md`.
- **Frontend:** `../carmen-frontend/routes/config/adjustment-type/`.
