---
title: Dimension
description: Accounting dimensions (tb_dimension, tb_dimension_value) maintained at /config/dimension and stamped on PR, PO, GRN, SR and stock-in/out lines. The old schema-only custom-field system was dropped in 2026-11.
published: true
date: '2026-12-02T13:43:21.000Z'
tags: system-config, dimension, configuration, carmen-software
editor: markdown
dateCreated: 2026-05-16T08:00:00.000Z
---

# Dimension

> **At a Glance**
> **Owner:** Finance / Sysadmin &nbsp;·&nbsp; **Screen:** `/config/dimension` (Config sidebar "Dimensions", licence `configuration.dimension`) &nbsp;·&nbsp; **Tables:** `tb_dimension`, `tb_dimension_value`, per-account rules `tb_gl_account_dimension_rule` (+ `_value`), and one `*_detail_dimension` table per document line type &nbsp;·&nbsp; **Endpoints:** `api/config/:bu_code/dimensions`, `…/dimension-values`, `…/account-dimension-rules`, `…/line-dimension-rules` &nbsp;·&nbsp; **Used by:** PR, PO, GRN, SR, stock-in/stock-out (inventory adjustment) lines, plus JV, AP and AR lines.

## Status (re-verified 2026-12-02 against backend `0439c1646`, frontend `25536c17`)

Earlier versions of this page (2026-07 to 2026-09) described a **schema-only custom-field system**: `tb_dimension` keyed by `key`/`type`, a `tb_dimension_display_in` place matrix, a `dimension` JSONB column on about 65 tables, and a `dimension-comment` feature. That system is **gone**:

| Change | Migration (tenant) | Date |
|---|---|---|
| Old `tb_dimension`, `tb_dimension_display_in`, `tb_dimension_comment` and `enum_dimension_display_in` dropped | `20261116100000_drop_legacy_dimension` | 2026-11-16 |
| Legacy `dimension` JSON column reset to `[]`, then dropped from 81 tenant tables (7 unique indexes rebuilt without it) | `20261116110000_reset_dimension_json`, `20261117150000_drop_dimension_json` | 2026-11-16 / 17 |
| Line-dimension tables added for procurement and inventory documents | `20261117090000_procurement_line_dimension`, `20261117120000_inventory_line_dimension` | 2026-11-17 |
| GL dimension tables renamed `tb_gl_dimension` → `tb_dimension`, `tb_gl_dimension_value` → `tb_dimension_value` | `20261117160000_rename_gl_dimension` | 2026-11-17 |
| Typed line values (`value_text`, `value_number`, `value_date`, `value_boolean`, exactly one non-null) | `20261117170000_dimension_typed_values` | 2026-11-17 |
| Optional `tb_dimension_value.description` | `20261201130000_dimension_value_description` | 2026-12-01 |

So the name `tb_dimension` now means the **accounting dimension** master. The GL side (rules on JV, AP and AR lines) is summarised in [general-ledger](/en/inventory/general-ledger) § 1.1; this page covers the master screen and the parts that touch inventory documents.

## 1. What & Who

A dimension is an analysis tag (for example a project, an outlet or a job code) that a document line can carry in addition to its account and cost center. Each dimension has a **data type**: `string` ("Text", max 20 characters), `number` (max 20 digits), `date`, `boolean`, or `lookup` ("List" — the value is picked from `tb_dimension_value` rows). The type is stored in `tb_dimension.info.data_type` and defaults to `lookup`.

Whether a line needs a dimension is decided **per account**: `tb_gl_account_dimension_rule` sets `mandatory`, `optional` or `prohibited` for each (account, dimension) pair, with optional default and allowed values for list dimensions. The rule is edited on the chart-of-accounts form ([chart-of-accounts](/en/inventory/master-data/chart-of-accounts)).

**Maintained by** Finance or Sysadmin on `/config/dimension`. **Read by** the line forms of the documents below and by the GL posting checks.

## 2. Common Tasks

| Task | Where | Notes |
|---|---|---|
| Create a dimension | Config → Dimensions → **New** | `code` ≤ 20 chars, unique among live rows; pick the data type |
| Add list values | Dimension dialog → values table | `code` ≤ 30 chars, `name`, optional `description` (2026-12-01), optional `effective_from` / `effective_to`, `is_active` |
| Change a dimension's data type | Dimension dialog | Refused once any document line stores a value for it (`GL_DIMENSION_TYPE_IN_USE`); refused for a non-list type while an account rule configures defaults or allowed values (`GL_DIMENSION_CONFIG_NOT_LOOKUP`) |
| Deactivate a dimension | `is_active` off | Refused while documents use it (`GL_DIMENSION_IN_USE`) |
| Require or forbid a dimension on an account | Chart-of-accounts form → dimension rules | `mandatory` / `optional` / `prohibited`; see [chart-of-accounts](/en/inventory/master-data/chart-of-accounts) |
| Turn line dimensions on for inventory documents | BU config keys | `dimension.start-from` (`none` \| `pr` \| `po` \| `grn` — the first procurement document whose lines carry dimensions), `dimension.sr.enabled`, `dimension.ia.enabled`; see [purchase-request](/en/inventory/purchase-request), [purchase-order](/en/inventory/purchase-order), [store-requisition](/en/inventory/store-requisition) |

## 3. Validation & Errors

From `packages/error-catalog/reference/error-codes.md`. The codes keep their `GL_` prefix after the table rename.

| Code (HTTP) | Cause |
|---|---|
| `GL_DIMENSION_DUPLICATE_CODE` (409) | Dimension `code` already exists |
| `GL_DIMENSION_IN_USE` (409) | Deactivating or deleting a dimension that documents use |
| `GL_DIMENSION_TYPE_IN_USE` (422) | Changing the data type after values were stored |
| `GL_DIMENSION_VALUE_TYPE_MISMATCH` (422) | A line value doesn't match the dimension's data type |
| `GL_DIMENSION_REQUIRED` / `GL_DIMENSION_PROHIBITED` (422) | A line breaks the account's `mandatory` / `prohibited` rule |
| `GL_DIMENSION_VALUE_INVALID` (422) | The list value is inactive, out of its effective dates, or belongs to another dimension |
| `GL_DIMENSION_VALUE_NOT_ALLOWED` (422) | The account allows only some values of this dimension |
| `GL_DIMENSION_VALUE_IN_CONFIG` (409) | Deleting a value that is an account's default or allowed value |

## 4. Edge Cases

- **Old data is not migrated.** Anything stored in the dropped `dimension` JSON columns was reset to `[]` and then removed. Line dimensions start from the new `*_detail_dimension` tables only.
- **Codes are snapshots.** Line dimension rows keep `dimension_code` and `value_code` as text next to the ids, so a later rename of a dimension or value doesn't change what an old line shows.
- **The permission key is reused.** `configuration.dimension` (`create` / `update` / `delete` on the gateway controllers) used to guard only the dropped comment routes; it now guards the dimension master.

---

## 5. Data Model (Dev)

Tenant schema at backend `0439c1646`. Field-level detail of the GL-side tables is in [general-ledger](/en/inventory/general-ledger) § 2.

```
tb_dimension        (id, code ≤20, name, name_local?, description?, is_active,
                     info { data_type }, doc_version, audit columns)
                     unique (code, deleted_at)
tb_dimension_value  (id, dimension_id → tb_dimension, code ≤30, name, name_local?,
                     description?, effective_from?, effective_to?, is_active,
                     doc_version, audit columns)
<doc>_detail_dimension  — one row per (document line, dimension):
                     dimension_id, dimension_value_id?  (list type)
                     value_text? | value_number? | value_date? | value_boolean?
                     exactly one of the five value columns is non-null
                     dimension_code, value_code (snapshots)
  <doc> ∈ purchase_request, purchase_order, good_received_note,
          store_requisition, stock_in, stock_out,
          gl_jv, gl_budget, ap_invoice, ar_invoice
```

## 6. Business Rules

- **Per-account rules decide.** A line's required dimensions come from the account it posts to (`master/dimension/line-dimension/`), not from the document type.
- **BU switches decide where lines start carrying dimensions** (`dimension.start-from`, `dimension.sr.enabled`, `dimension.ia.enabled` in `tb_business_unit.config`).
- **List values have effective dates.** A value outside `effective_from` / `effective_to` or inactive is refused on new lines.

## 7. Cross-References

- [general-ledger](/en/inventory/general-ledger) § 1.1 — dimension tables, routes and the JV-side enforcement.
- [master-data](/en/inventory/master-data) — the Config → Dimension screen in the master-data screen list.
- [chart-of-accounts](/en/inventory/master-data/chart-of-accounts) — per-account dimension rules.
- [purchase-request](/en/inventory/purchase-request), [purchase-order](/en/inventory/purchase-order), [store-requisition](/en/inventory/store-requisition) — line dimensions on inventory documents.

## 8. References

- **Prisma:** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `model tb_dimension`, `model tb_dimension_value`, `enum enum_dimension_type`; migrations listed in the Status table.
- **Backend:** `apps/micro-business/src/master/dimension/` (`dimension.service.ts`, `dimension-value.service.ts`, `account-dimension-rule.service.ts`, `line-dimension/`); gateway `apps/backend-gateway/src/config/config_{dimensions,dimension-values,account-dimension-rules,line-dimension-rules}/`.
- **Bruno:** `collections/carmen-inventory/config/{dimensions,dimension-values,account-dimension-rules,line-dimension-rules}/`.
- **Frontend:** `../carmen-frontend/routes/config/dimension/` (`dimension-page.tsx`, `dimension-dialog.tsx`, `dimension-values-table.tsx`, `dimension-data-types.ts`); menu entry in `constant/module-list.ts`.
- **E2E:** none found under `../carmen-frontend-e2e/tests/` for the dimension screen.
