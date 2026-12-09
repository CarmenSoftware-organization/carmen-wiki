---
title: Fixed Asset
description: Fixed-asset accounting beside inventory — Asset Category master, Asset Register (acquisition and opening-balance documents that create one asset row per unit), monthly Depreciation Run, and the GL settings they post through. Asset Disposal is a workflow type only; no document exists yet.
published: true
date: 2026-12-09T12:00:00.000Z
tags: fixed-asset, accounting, inventory, carmen-software
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# Fixed Asset

> **At a Glance**
> **Module purpose:** Registers purchased or brought-forward fixed assets (one document = one code, one category, N units), depreciates them month by month, and posts both steps to the General Ledger as journal vouchers (`source = asset`) &nbsp;·&nbsp; **Audience:** Developers and QA working on the accounting side of Carmen Blue; Finance / Fixed-Asset Accountant, Approver, Finance Manager, Sysadmin &nbsp;·&nbsp; **Scope:** an **accounting module that sits beside inventory** — no stock movement, no costing-layer write; it touches inventory only through shared infrastructure (workflow engine, running codes, dimensions, GL periods) &nbsp;·&nbsp; **Key entities/tables:** `tb_asset_category`, `tb_asset_register`, `tb_asset`, `tb_asset_depreciation_run`, `tb_asset_depreciation_line` (+ `tb_asset_register_dimension`, `tb_asset_dimension`, both never written today) &nbsp;·&nbsp; **Document status:** `draft` → `in_review` → `posted` → `void` (`enum_asset_register_status`); depreciation run `posted` → `void` &nbsp;·&nbsp; **Frontend:** top-level module `/asset` (Register `/asset/register`, Depreciation `/asset/depreciation`, Close Period `/asset/close-period`), master at `/config/asset-category`, GL settings at `/general-ledger/settings` &nbsp;·&nbsp; **Permissions:** `accounting.asset` (`view`, `post`, `void`), `accounting.config.asset` (`view`, `create`, `update`, `delete`, `close`, `reopen`) &nbsp;·&nbsp; **Sub-pages:** 4 &nbsp;·&nbsp; **Not built:** Asset Disposal document (workflow type only), transfer, revaluation, tax depreciation, capitalisation from an AP invoice.
>
> **Verified 2026-12-09 against** `carmen-turborepo-backend` `6979c2c4b` (asset commits `0c8feb338`, `1f6e06c01`, `164e918a9`, `b200beafd`, `3b3ada3b6`, `cf11648e2`, `cd9ded2f3`, all 2026-12-04) **and** `carmen-frontend` `e91a9ad7` (`41bd82f9`, `c544e9b9`, `44c4d223`, `7722abdc`, `e0a5bc70`). The design spec `docs/superpowers/specs/2026-12-04-asset-register-disposal-design.md` is marked *draft* and **differs from the code in several places** — this wiki follows the code; the differences are listed in [01 — Data Model § 5](/en/inventory/fixed-asset/01-data-model).

No screenshots are embedded: `assets/screenshots/inventory/` has no asset folder yet.

## 1. Overview

Fixed Asset is the newest accounting module (Asset Category master, Asset Register and Depreciation Run all landed 2026-12-04). It follows the pattern of AP and AR: a document with a draft → review → posted lifecycle that never writes the ledger itself but hands balanced lines to the GL subledger facade (`GlSubledgerPostingService.postFromSource`), which creates the journal voucher and is idempotent per `(source, source_ref_type, source_ref_id)`.

The module has four working parts:

| Part | What it is | Page |
|---|---|---|
| **Asset Category** | Config master: default useful life, depreciation method, salvage %, and the three GL accounts (asset cost, accumulated depreciation, depreciation expense) | `/config/asset-category` |
| **Asset Register** | Document: one code, one category, quantity N. On post it creates N `tb_asset` rows (`<code> - 0001` … `<code> - 000N`) and, for a `normal` register, one JV `Dr asset account / Cr asset clearing account`. A register of type `opening` brings an asset forward from the old system: units are created with their accumulated depreciation and **no JV is posted** | `/asset/register` |
| **Depreciation Run** | One run per GL period (1–12): previews what is due, then posts one JV grouped by category (`Dr depreciation expense / Cr accumulated depreciation`) and moves every unit's `accum_dep`. Needs `accounting.asset:post`, no workflow | `/asset/depreciation` |
| **Asset GL settings** | `gl_setting.asset_clearing_account_id` (required before a normal register can post) and `gl_setting.asset_jv_prefix_id`, in the "Fixed assets" section of Accounting Settings | `/general-ledger/settings` |

Asset Disposal exists **only as a workflow type** (`asset_disposal`, added 2026-12-03). There is no table, endpoint or document for it; the menu entry `/asset/disposal` opens the generic accounting-document shell, not a real disposal screen. The wiki documents only that absence — see [Business Rules § 8](/en/inventory/fixed-asset/02-business-rules).

## 2. Scope: an accounting module beside inventory

The Inventory book documents General Ledger "only where it touches inventory" ([General Ledger](/en/inventory/general-ledger)). Fixed Asset is documented at full depth by owner decision (2026-12-09) even though it moves no stock, because developers and testers working on the GL, period close and workflow engine meet it constantly:

- Its posting goes through the same facade as AP and AR — see [GL Posting and the Inventory Seam](/en/inventory/general-ledger/gl-posting) for `postFromSource`, `reverseBySource` and `GL_JV_IMMUTABLE`.
- Its period gate is the per-module GL period (`tb_gl_period_module`, `module = asset`) described in the General Ledger landing § 1.1 and § 2; the Asset module closes and reopens independently of AP and AR.
- Its approval routing is the `asset_register` workflow type documented in [system-config/workflow](/en/inventory/system-config/workflow).
- Its `enum_gl_jv_source.asset` value, declared long before this module, is now **written** (by register post and depreciation post).
- Nothing in inventory (GRN, adjustments, costing) creates an asset: the register is filled in by hand, and `source_doc_ref` is a free-text reference, not a foreign key.

## 3. Entity List

| Entity | Purpose | Managed by | Implementation |
|---|---|---|---|
| `tb_asset_category` | Category master with default life / method / salvage % and three account ids | Finance (`accounting.config.asset`) | Real screen `/config/asset-category`, soft delete, blocked while a live register uses it |
| `tb_asset_register` | The acquisition / opening-balance document | Fixed-Asset Accountant, approvers by workflow stage | Real screens `/asset/register`, `/asset/register/:id` |
| `tb_asset` | One row per unit, created on post; never edited directly | System (register post, depreciation run, void) | Visible as the "Units (Asset No.)" tab of a posted register; **no stand-alone asset list screen** |
| `tb_asset_depreciation_run` / `tb_asset_depreciation_line` | One run per period and its per-unit lines | Finance Manager (`accounting.asset:post` / `void`) | Real screens `/asset/depreciation`, `/asset/depreciation/:id` |
| `tb_asset_register_dimension`, `tb_asset_dimension` | Dimension values for register / unit | — | Tables exist; **no code writes or reads them** |
| Asset Disposal | Sale / scrap / write-off of a unit | — | **Not implemented** — workflow type only |

## 4. Personas

The module has no role of its own; these personas are labels for the permission and workflow combinations that appear in the code. They are used by the user-flow and test-scenario pages.

| Persona | What they do | Needs |
|---|---|---|
| **Fixed-Asset Accountant** | Maintains categories, creates and submits registers, previews and (with the post permission) posts depreciation | `accounting.config.asset:create/update/delete`, `accounting.asset:view`; a workflow stage with the `create` role |
| **Approver** | Approves, sends back or rejects a register that is `in_review` | A stage with the `approve` role on the active `asset_register` workflow |
| **Finance Manager** | Posts and voids depreciation runs, voids posted registers, closes the Asset period | `accounting.asset:post`, `accounting.asset:void`, `accounting.config.asset:close/reopen` |
| **Sysadmin** | Sets the asset clearing account and JV prefix, the register number format, the creator-may-approve switch, and the `asset_register` workflow | `configuration.app_config` edit, workflow admin, Default Setting access |

## 5. Lifecycle at a Glance

```
Asset Register (tb_asset_register.doc_status)

  draft ──submit──► in_review ──approve (last stage)──► posted ──void──► void
    │                  │  │
    │                  │  └─review (send back)─► draft / earlier stage
    │                  └────reject (reason)────► void
    ├──submit, no active workflow or single-stage──────► posted   (post happens inside submit)
    ├──delete (never submitted only)──► soft-deleted
    └──void (already submitted, reason)──► void

Depreciation Run (tb_asset_depreciation_run.status)

  (preview) ──post──► posted ──void (newest run, asset period open, no unit moved)──► void
```

Details and every pre-condition are in [03 — User Flow § 2](/en/inventory/fixed-asset/03-user-flow).

## 6. Cross-Module Dependencies

| Depends on | For | Where documented |
|---|---|---|
| [general-ledger](/en/inventory/general-ledger) | JV creation / reversal through the subledger facade; JV prefix; GL period and Asset module period gate | [gl-posting](/en/inventory/general-ledger/gl-posting) |
| [system-config/workflow](/en/inventory/system-config/workflow) | `asset_register` workflow (one active per BU; routing on `total_amount` = Acquisition cost); `asset_disposal` type exists but has no document | workflow page |
| [system-config/running-code](/en/inventory/system-config/running-code) | `ASSET-REGISTER` numbering (tokens `{ASSET-CATEGORY}`, `{DEPARTMENT}`); `ASSET-DISPOSAL` type is seeded but unused | running-code page |
| [system-config/company-profile](/en/inventory/system-config/company-profile) | Default Setting keys `asset.register-number-format`, `asset.register.allow-creator-approve`, `asset.disposal.allow-creator-approve` | company-profile page |
| [system-config](/en/inventory/system-config) | Asset Category row (config screen) and the Accounting Period close for the Asset tab | system-config § 3 |
| Chart of accounts (see [general-ledger § 1.1](/en/inventory/general-ledger)) | Category accounts must be postable and in the right COA category | [01 — Data Model](/en/inventory/fixed-asset/01-data-model) |
| Department / Location masters | Snapshot (id, code, name) copied onto the register and its units | [01 — Data Model](/en/inventory/fixed-asset/01-data-model) |

## 7. Pages in This Module

- [01 — Data Model](/en/inventory/fixed-asset/01-data-model) — Tables, fields, constraints, enums, relationships, and the differences from the draft design spec.
- [02 — Business Rules](/en/inventory/fixed-asset/02-business-rules) — Validation, depreciation math as pseudo-code, authorization, posting / JV lines, period gates, Asset Disposal status.
- [03 — User Flow](/en/inventory/fixed-asset/03-user-flow) — Document lifecycle plus flows for Asset Category, Asset Register, Depreciation Run, GL settings.
- [04 — Test Scenarios](/en/inventory/fixed-asset/04-test-scenarios) — Scenarios by persona, edge-case matrix, unit-test and E2E mapping (there are no E2E tests).

## 8. References

- **Backend:** `apps/micro-business/src/asset/{asset-category,asset-register,asset-depreciation}/`, `apps/backend-gateway/src/application/{asset-register,asset-depreciation}/`, `apps/backend-gateway/src/config/config_asset-categories/`, migrations `20261203100000_asset_workflow_types`, `20261204100000_asset_category`, `20261204120000_asset_register`, `20261205100000_asset_depreciation_run`.
- **Frontend:** `routes/accounting/asset/*`, `routes/config/asset-category/*`, `routes/accounting/settings/accounting-settings-form.tsx`, `constant/module-list.ts` (menu), `routes/router.tsx` (`asset` and `config/asset-category` routes).
- **Spec (draft, partly superseded by code):** `carmen-turborepo-backend/docs/superpowers/specs/2026-12-04-asset-register-disposal-design.md`.
- **E2E:** `carmen-frontend-e2e` has **no asset tests**; its `docs/test-cases/COVERAGE.md` lists `/asset`, `/asset/register`, `/asset/disposal` and `/config/asset-category` as "none".
