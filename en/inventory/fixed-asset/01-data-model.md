---
title: Fixed Asset — Data Model
description: Tables, fields, constraints, enums and relationships of the Fixed Asset module (category, register, unit, depreciation run and line), plus the differences from the draft design spec.
published: true
date: 2026-12-09T12:00:00.000Z
tags: fixed-asset, data-model, inventory, carmen-software
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# Fixed Asset — Data Model

> **At a Glance**
> **Tables:** 7 (`tb_asset_category`, `tb_asset_register`, `tb_asset_register_dimension`, `tb_asset`, `tb_asset_dimension`, `tb_asset_depreciation_run`, `tb_asset_depreciation_line`) &nbsp;·&nbsp; **Enums:** 5 new (`enum_asset_depreciation_method`, `enum_asset_register_type`, `enum_asset_register_status`, `enum_asset_status`, `enum_asset_depreciation_run_status`, see § 4) plus `enum_accounting_module.asset`, `enum_gl_jv_source.asset`, `enum_workflow_type.asset_register` / `asset_disposal` &nbsp;·&nbsp; **Source:** tenant schema `packages/prisma-shared-schema-tenant/prisma/schema.prisma` at backend `6979c2c4b` (2026-12-09); migrations `20261204100000_asset_category`, `20261204120000_asset_register`, `20261205100000_asset_depreciation_run` &nbsp;·&nbsp; **Never written today:** the two `*_dimension` tables.

## 1. Overview

All amounts on `tb_asset` and the depreciation tables are in the **base currency** of the business unit. `tb_asset_register` keeps both the document-currency amounts (`unit_cost`, `total_amount`) and the base ones (`base_unit_cost`, `base_total_amount`, `salvage_value`, `opening_accum_dep`). Net book value is **not stored**: it is `cost − accum_dep`, computed on read.

Every document table carries `doc_version` (optimistic concurrency, see [doc-version](/en/inventory/system-config/doc-version)) and `created_*` / `updated_*` / `deleted_*` audit columns. `info` (JSONB) exists on all main tables and is used only as a free bag.

## 2. Entities

### 2.1 `tb_asset_category`

| Field | Prisma type | Nullable | Description |
|---|---|---|---|
| `id` | `String @db.Uuid` | No | PK |
| `code` | `VarChar(20)` | No | Upper-cased and trimmed on create; **cannot change** afterwards (the update DTO has no `code`) |
| `name`, `name_local` | `VarChar` | name No / local Yes | Display names |
| `useful_life_months` | `Int` | Yes | Default life for new registers; `null` for `none` |
| `depreciation_method` | `enum_asset_depreciation_method` | No (default `straight_line`) | `none` = land, no depreciation |
| `salvage_rate` | `Decimal(5,2)` | No (default 0) | % of the unit cost, default salvage of a register; forced to 0 when method is `none` |
| `asset_account_id` | `Uuid` FK → `tb_chart_of_accounts` | No | Debited when a normal register posts |
| `accum_dep_account_id` | `Uuid` FK | Yes | Credited by a depreciation run; required unless method is `none` |
| `dep_expense_account_id` | `Uuid` FK | Yes | Debited by a depreciation run; required unless method is `none` |
| `is_active` | `Boolean` (default true) | No | An inactive category cannot be chosen on a register |
| `note`, `info` | | Yes | |

**Constraints (migration):** `assetcategory_salvage_rate_chk` (0–100); `assetcategory_depreciable_chk` (a depreciable method needs life > 0 and both depreciation accounts); partial unique `assetcategory_code_live_u` on `code` where `deleted_at IS NULL` (a deleted category's code can be reused); `@@unique([code, deleted_at])`.
**Indexes:** `assetcategory_asset_account_idx`, `assetcategory_accum_dep_account_idx`, `assetcategory_dep_expense_account_idx`.

### 2.2 `tb_asset_register`

One document = **one code, one category, quantity N**. There is no line table.

| Field | Prisma type | Nullable | Description |
|---|---|---|---|
| `code` | `VarChar(30)` | No | Document number **and** the base of every Asset No. A `DRAFT-` placeholder until submit in auto mode; typed by the user in manual mode. **Unique including soft-deleted rows** (`assetregister_code_u`) so a deleted draft still holds its code |
| `register_type` | `enum_asset_register_type` | No (default `normal`) | `normal` / `opening` |
| `doc_status` | `enum_asset_register_status` | No (default `draft`) | `draft` / `in_review` / `posted` / `void` |
| `doc_date` | `Date` | No | Register date; becomes `acquisition_date` of every unit; selects the GL / Asset period for submit and post |
| `name`, `description` | `VarChar` | name No | |
| `source_doc_ref` | `VarChar(50)` | Yes | Free-text origin (for example an AP invoice number); no foreign key |
| `asset_category_id` | `Uuid` FK | No | |
| `quantity` | `Int` | No | 1 – 9,999 (`MAX_REGISTER_QUANTITY`; Asset No. pads the unit number to 4 digits); DB `assetregister_quantity_chk` ≥ 1 |
| `useful_life_months`, `depreciation_method`, `depreciation_start_date` | `Int?`, enum, `Date?` | life/start Yes | Default from the category; copied to units. Blank start = register date |
| `currency_id`, `currency_code`, `exchange_rate`, `base_currency_id`, `base_currency_code` | | No | Document currency (default: BU base currency, rate 1) and base currency |
| `unit_cost`, `total_amount` | `Decimal(20,5)` | No | Document currency. `total_amount = unit_cost × quantity` |
| `base_unit_cost`, `base_total_amount` | `Decimal(20,5)` | No | `base_unit_cost = round2(unit_cost × exchange_rate)`; `base_total_amount = base_unit_cost × quantity` |
| `salvage_value` | `Decimal(20,5)` | No | **Per unit, base currency**; default `round2(base_unit_cost × category.salvage_rate / 100)` |
| `opening_accum_dep`, `opening_as_of_date` | `Decimal(20,5)`, `Date?` | as-of Yes | Per unit, base currency; only for `opening` registers |
| `department_*`, `location_*` | id + code + name (`VarChar`) | Yes | Snapshots taken at save; no FK |
| `gl_jv_id`, `gl_jv_no`, `posted_at`, `posted_by_id` | | Yes | Set on post (`gl_jv_*` stay null for `opening`) |
| `void_at`, `void_by_id`, `void_reason`, `void_gl_jv_id` | | Yes | Set on void |
| `workflow_*`, `user_action`, `last_action*` | | Yes | Same workflow columns as AP / AR documents |
| `attachments`, `info` | `Json` | Yes | |

**Constraints (migration):** `assetregister_quantity_chk`, `assetregister_amount_chk`, `assetregister_salvage_chk`, `assetregister_opening_chk`, `assetregister_opening_amount_chk`, `assetregister_life_chk` (amounts ≥ 0, 0 ≤ salvage ≤ base unit cost, opening fields only on opening registers, a depreciable method needs life > 0).
**Indexes:** `assetregister_category_idx`, `assetregister_status_date_idx (doc_status, doc_date)`, `assetregister_gl_jv_idx`.

### 2.3 `tb_asset` (one row per unit)

Created only by register post; "never edit directly" is a stated design rule (changes come from a register, a depreciation run or, later, a disposal).

| Field | Prisma type | Nullable | Description |
|---|---|---|---|
| `asset_no` | `VarChar(40)` | No | `<register code> - 0001` … `<register code> - 000N` (`buildAssetNos`). Unique including soft-deleted rows |
| `asset_register_id`, `unit_no` | `Uuid` FK, `Int` | No | `@@unique([asset_register_id, unit_no])`; DB `asset_unit_no_chk` ≥ 1 |
| `asset_category_id`, `name` | | No | Copied from the register |
| `acquisition_date` | `Date` | No | = register `doc_date` |
| `depreciation_start_date`, `useful_life_months`, `depreciation_method` | | start/life Yes | Copied from the register |
| `cost` | `Decimal(20,5)` | No | = register `base_unit_cost` |
| `salvage_value` | `Decimal(20,5)` | No | Per unit |
| `accum_dep` | `Decimal(20,5)` | No | Brought-forward + system-charged depreciation. DB `asset_amount_chk`: 0 ≤ salvage ≤ cost, 0 ≤ accum_dep ≤ cost − salvage |
| `opening_accum_dep` | `Decimal(20,5)` | No | The brought-forward part, kept apart so a void can tell whether the system ever depreciated the unit |
| `last_depreciated_period_id` | `Uuid?` FK → `tb_gl_period` | Yes | GL period of the last charge; set by a run, restored on void |
| `status` | `enum_asset_status` | No (default `active`) | `active` / `fully_depreciated` / `disposed` |
| `disposed_at` | `Date?` | Yes | DB `asset_disposed_chk`: `status = 'disposed'` ⇔ `disposed_at IS NOT NULL`. **Nothing sets it yet** |
| `department_*`, `location_*` | | Yes | Snapshots copied from the register |
| `serial_no`, `warranty_end_date` | `VarChar(50)?`, `Date?` | Yes | Columns exist; **no code writes them** |

**Indexes:** `asset_category_status_idx`, `asset_status_idx`, `asset_department_idx`.

### 2.4 `tb_asset_depreciation_run`

| Field | Prisma type | Nullable | Description |
|---|---|---|---|
| `gl_period_id` | `Uuid` FK → `tb_gl_period` | No | Regular period 1–12 only (`assetdeprun_period_no_chk`) |
| `fiscal_year`, `period_no` | `Int` | No | Copies of the period for display / sorting |
| `run_date` | `Date` | No | **Last day of the period**; the JV date |
| `status` | `enum_asset_depreciation_run_status` | No (default `posted`) | `posted` / `void` |
| `asset_count`, `total_amount` | `Int`, `Decimal(20,5)` | No | Units charged and total (base currency) |
| `gl_jv_id`, `gl_jv_no`, `posted_at`, `posted_by_id` | | Yes | |
| `void_at`, `void_by_id`, `void_reason`, `void_gl_jv_id`, `void_gl_jv_no` | | Yes | `assetdeprun_void_chk`: `status = 'void'` ⇔ `void_at IS NOT NULL` |
| `note` | `VarChar` | Yes | Up to 500 chars on the API |

**Constraints:** partial unique `assetdeprun_period_posted_u` on `gl_period_id` **where `status = 'posted'`** (a voided run frees the period); `assetdeprun_amount_chk`.

### 2.5 `tb_asset_depreciation_line`

| Field | Prisma type | Description |
|---|---|---|
| `asset_depreciation_run_id` | FK, cascade | |
| `asset_id`, `asset_category_id` | FK | `@@unique([asset_depreciation_run_id, asset_id])` |
| `amount` | `Decimal(20,5)` | The charge (may span several months when catching up); `assetdepline_amount_chk`: `amount > 0` and `accum_dep_after = accum_dep_before + amount` |
| `accum_dep_before`, `accum_dep_after` | `Decimal(20,5)` | |
| `status_before`, `status_after` | `enum_asset_status` | Lets a void restore the unit exactly |
| `last_depreciated_period_id` | `Uuid?` | The unit's value before this run (null = never charged) |

### 2.6 `tb_asset_register_dimension` and `tb_asset_dimension`

Same shape as other dimension tables (`dimension_id`, typed `value_text` / `value_number` / `value_date` / `value_boolean`, `dimension_value_id`, `dimension_code`, `value_code`; unique per parent + dimension). **No application code reads or writes either table** (`git grep` over `apps/` finds none), so a register carries no dimensions and the depreciation JV groups by category only.

### 2.7 Configuration stored elsewhere

| Where | Key | Meaning |
|---|---|---|
| `tb_application_config` `gl_setting` | `asset_clearing_account_id` (uuid) | Credit side of a normal register JV; missing → `GL_SETTING_ACCOUNT_MISSING` (422) at post |
| `tb_application_config` `gl_setting` | `asset_jv_prefix_id` (uuid) | Voucher prefix for `source = asset`, falling back to `auto_jv_prefix_id` |
| BU config (Default Setting) | `asset.register-number-format` | `auto` (default) or `manual` |
| BU config (Default Setting) | `asset.register.allow-creator-approve`, `asset.disposal.allow-creator-approve` | Boolean, default false; the disposal key has no consumer yet |
| `tb_config_running_code` | `ASSET-REGISTER` (seed `FA{ASSET-CATEGORY}{yyMM}{4-digit running}`), `ASSET-DISPOSAL` (seed `FD{yyMM}{4-digit}`, unused) | Register number series; draft counter key `asset_register_running_no` |

## 3. Relationships

```
tb_chart_of_accounts ◄── tb_asset_category (asset / accum_dep / dep_expense account)   1 : many
tb_asset_category    ◄── tb_asset_register                                              1 : many
tb_asset_register    ◄── tb_asset                (one row per unit, created on post)   1 : N (quantity)
tb_asset_register    ◄── tb_asset_register_dimension                                    1 : many (unused)
tb_asset             ◄── tb_asset_dimension                                             1 : many (unused)
tb_gl_period         ◄── tb_asset_depreciation_run     (1 posted run per period)        1 : 0..1 posted
tb_asset_depreciation_run ◄── tb_asset_depreciation_line ──► tb_asset                   1 : many, many : 1
tb_gl_period         ◄── tb_asset.last_depreciated_period_id
tb_gl_period_module (module = asset) — per-module close state of periods 1–12
tb_gl_jv_header ◄── gl_jv_id on register and run  (source = asset; source_ref_type asset_register | asset_depreciation)
```

```mermaid
graph LR
  COA["tb_chart_of_accounts"] --> CAT["tb_asset_category"]
  CAT --> REG["tb_asset_register"]
  REG --> AST["tb_asset (unit)"]
  PER["tb_gl_period"] --> RUN["tb_asset_depreciation_run"]
  RUN --> LINE["tb_asset_depreciation_line"]
  AST --> LINE
  RUN --> JV["tb_gl_jv_header"]
  REG --> JV
```

## 4. Enums

- **`enum_asset_depreciation_method`**: `straight_line` / `declining_balance` / `none` — `none` is for land.
- **`enum_asset_register_type`**: `normal` (new acquisition; posts a JV) / `opening` (brought forward; units created, **no JV**).
- **`enum_asset_register_status`**: `draft` / `in_review` / `posted` / `void` — the same set as `enum_ap_invoice_status`.
- **`enum_asset_status`**: `active` / `fully_depreciated` / `disposed` — `disposed` is declared but unreachable until a disposal document exists.
- **`enum_asset_depreciation_run_status`**: `posted` / `void` (the draft spec said `draft` / `posted` / `voided`; the code has two values and no stored draft — preview is computed, not saved).
- **`enum_accounting_module`**: `ap` / `ar` / `asset` — period-close modules.
- **`enum_gl_jv_source`**: includes `asset`; JV `source_ref_type` strings are `asset_register` and `asset_depreciation`.
- **`enum_workflow_type`**: includes `asset_register` and `asset_disposal` (migration `20261203100000_asset_workflow_types`).

## 5. Divergences from the draft design spec

The spec (`2026-12-04-asset-register-disposal-design.md`, marked "draft, awaiting review") is the only design document; no `carmen/docs` folder covers Fixed Asset. Where it and the code disagree, the code is documented:

| # | Item | Spec says | Code has | Action |
|---|---|---|---|---|
| 1 | Run status enum | `draft` / `posted` / `voided` | `posted` / `void` | Follow code |
| 2 | Permissions | `accounting.asset.register` / `.disposal` / `.depreciation` sub-resources | One resource `accounting.asset` with `view`, `post`, `void` only | Follow code ([Business Rules § 4](/en/inventory/fixed-asset/02-business-rules)) |
| 3 | Dimensions copied register → unit and used by the depreciation JV | Yes | Tables exist, nothing copies or reads them | Documented as not implemented |
| 4 | Void a depreciation run | "only the newest run of each asset" | Blocked when **any** later posted run exists; plus a per-unit "moved" check | Follow code |
| 5 | Opening register through workflow? | Open question 2 | Goes through the same `asset_register` workflow as a normal one | Follow code |
| 6 | `tb_asset_disposal`, `gl_setting` gain / loss keys | Planned | Absent from schema and `gl_setting` zod | Disposal not implemented |
| 7 | Run JV "by department / dimension" | Planned | By category only | Follow code |
| 8 | Category `salvage_rate` | "optional" | `NOT NULL DEFAULT 0` | Follow code |

## 6. References

- **Primary:** tenant `schema.prisma` (models at lines ~3304–3620), the three migrations above.
- **Secondary:** backend `docs/superpowers/specs/2026-12-04-asset-register-disposal-design.md` (draft); `docs/superpowers/specs/2026-11-26-ar-asset-running-codes-design.md` (numbering).
- Related wiki pages: [General Ledger](/en/inventory/general-ledger) § 2 (`tb_gl_period_module`), [workflow](/en/inventory/system-config/workflow).
