---
title: Fixed Asset — Business Rules
description: Validation, depreciation calculation (pseudo-code), authorization, posting / JV lines, period gates and cross-module rules for Asset Category, Asset Register and Depreciation Run. Asset Disposal is not implemented.
published: true
date: 2026-12-09T12:00:00.000Z
tags: fixed-asset, business-rules, inventory, carmen-software
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# Fixed Asset — Business Rules

> **At a Glance**
> **Rule groups:** `FA_VAL_*` validation &nbsp;·&nbsp; `FA_CALC_*` calculation &nbsp;·&nbsp; `FA_AUTH_*` permission &nbsp;·&nbsp; `FA_POST_*` posting &nbsp;·&nbsp; `FA_XMOD_*` cross-module &nbsp;·&nbsp; **Rule IDs are this wiki's labels** (the code uses error-catalog codes, shown in the right-hand column) &nbsp;·&nbsp; **Source:** `apps/micro-business/src/asset/*` at backend `6979c2c4b`; frontend `routes/accounting/asset/*` at `e91a9ad7`.

## 1. Overview

Three services own the rules: `AssetCategoryService`, `AssetRegisterService` (+ `AssetRegisterPosting`) and `AssetDepreciationService`. Pure rules (no database) live in `asset-category.logic.ts`, `asset-register.logic.ts` and `asset-depreciation.logic.ts` and have unit specs. Every amount is a `Prisma.Decimal` rounded half-up to 2 decimals; there is no floating-point arithmetic in the backend.

## 2. Validation Rules

### 2.1 Asset Category

| Rule ID | Condition | When enforced | Error / behaviour |
|---|---|---|---|
| `FA_VAL_001` | `code` is trimmed, upper-cased, 1–20 chars, unique among live categories | create | 409 `ASSET_CATEGORY_DUPLICATE_CODE` |
| `FA_VAL_002` | A depreciable method (`straight_line`, `declining_balance`) needs `useful_life_months` > 0 **and** both `accum_dep_account_id` and `dep_expense_account_id`; method `none` needs neither (they are nulled and `salvage_rate` forced to 0) | create, update (merged with stored values) | 400 `ASSET_CATEGORY_DEPRECIATION_SETUP_REQUIRED` |
| `FA_VAL_003` | Each supplied account exists, is active, is not a `header` / `summary` COA row | create, update (only the ids sent) | 400 `GL_ACCOUNT_NOT_POSTABLE` |
| `FA_VAL_004` | COA `category` must fit the slot: asset cost → `asset`; accumulated depreciation → `asset` (contra-asset); depreciation expense → `expense`. A `null` category (old rows) is accepted | create, update | 400 `ASSET_CATEGORY_ACCOUNT_CATEGORY_MISMATCH` |
| `FA_VAL_005` | `salvage_rate` between 0 and 100 | DB check | DB error |
| `FA_VAL_006` | A category used by any live register cannot be deleted (soft delete otherwise; `is_active = false`) | delete | 409 `ASSET_CATEGORY_IN_USE` |
| `FA_VAL_007` | `doc_version` must match | update | optimistic-lock failure |

### 2.2 Asset Register

| Rule ID | Condition | When enforced | Error / behaviour |
|---|---|---|---|
| `FA_VAL_010` | Category exists and `is_active` | create, update | 404 `ASSET_CATEGORY_NOT_FOUND` / 422 `ASSET_REGISTER_CATEGORY_INACTIVE` |
| `FA_VAL_011` | `name` required; `doc_date`, `depreciation_start_date`, `opening_as_of_date` must be `YYYY-MM-DD` | create, update | 422 `ASSET_REGISTER_INVALID` (reason text) |
| `FA_VAL_012` | `quantity` whole number 1–9,999; `unit_cost` > 0 | create, update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_013` | Method ≠ `none` needs `useful_life_months` whole number > 0 | create, update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_014` | `0 ≤ salvage_value ≤ base_unit_cost` (per unit, base currency) | create, update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_015` | `normal` register: `opening_accum_dep` must be 0 and `opening_as_of_date` empty; `depreciation_start_date` must **not be before `doc_date`** | create, update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_016` | `opening` register: `opening_as_of_date` required; `0 ≤ opening_accum_dep ≤ base_unit_cost − salvage_value` | create, update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_017` | `opening` register with method `none` (land): `opening_accum_dep` must be 0 | create, update (commit `cf11648e2`) | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_018` | `opening` register with `opening_accum_dep > 0` and a `depreciation_start_date`: the start must be **on or before** `opening_as_of_date` (depreciation brought forward implies it had started) | create, update (commit `cf11648e2`) | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_019` | Currency other than the BU base currency: `exchange_rate` sent must be > 0, otherwise the rate is looked up by `doc_date` and currency code. The BU needs `default_currency_id` | create, update | 422 `ASSET_REGISTER_INVALID` / `GL_SETTING_ACCOUNT_MISSING` (key `business_unit.default_currency_id`) / `CURRENCY_NOT_FOUND` |
| `FA_VAL_020` | Department and location ids, when sent, must exist | create, update | `DEPARTMENT_NOT_FOUND` / `COMMON_LOCATION_NOT_FOUND` |
| `FA_VAL_021` | **Auto numbering** (`asset.register-number-format` ≠ `manual`): a `code` in the payload is refused ("code is issued automatically") | create, update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_022` | **Manual numbering:** typed `code` is trimmed, 1–30 chars, must not start with `DRAFT-`; must be unused even by deleted registers | create, update | 422 `ASSET_REGISTER_CODE_INVALID`; 409 `ASSET_REGISTER_DUPLICATE_CODE` |
| `FA_VAL_023` | Manual numbering and the code is still a `DRAFT-` placeholder: cannot submit | submit | 422 `ASSET_REGISTER_CODE_REQUIRED` |
| `FA_VAL_024` | Once a register has been submitted its code cannot change | update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_025` | Only `draft` registers can be edited, and the `doc_version` sent must match the stored one | update | 409 `ASSET_REGISTER_IMMUTABLE` |
| `FA_VAL_026` | Only a draft that **was never submitted** can be deleted; one that was sent back must be voided | delete | 409 `ASSET_REGISTER_IMMUTABLE` / 422 `ASSET_REGISTER_SUBMITTED_VOID_ONLY` |
| `FA_VAL_027` | Void and reject require a reason | void, reject | 422 `ASSET_REGISTER_VOID_REASON_REQUIRED` / `ASSET_REGISTER_REJECT_REASON_REQUIRED` |
| `FA_VAL_028` | Auto numbering format that contains `{DEPARTMENT}` needs a department on the register | submit (code issue) | 422 `ASSET_REGISTER_INVALID` ("needs a department") |

On `update`, changing the category re-defaults life and method to the new category's values (unless sent), a salvage that equalled the old category default is recomputed, a typed salvage is kept, and switching a register back to `normal` clears the opening fields (`mergeUpdate`).

### 2.3 Depreciation Run

| Rule ID | Condition | When enforced | Error / behaviour |
|---|---|---|---|
| `FA_VAL_030` | `gl_period_id` must be a live regular period (1–12), not the year-end period 13 | preview, post | 404 `ASSET_DEPRECIATION_PERIOD_NOT_FOUND` |
| `FA_VAL_031` | GL period **and** Asset module period open | post (period row locked) | 409 `GL_PERIOD_NOT_OPEN` / `ASSET_PERIOD_NOT_OPEN` |
| `FA_VAL_032` | No posted run exists for the period (also enforced by the partial unique index) | post | 409 `ASSET_DEPRECIATION_ALREADY_RUN` |
| `FA_VAL_033` | No posted run exists for a **later** period (`run_date` after this period's end) | post, void | 409 `ASSET_DEPRECIATION_LATER_RUN_EXISTS` |
| `FA_VAL_034` | At least one unit has depreciation due | post | 422 `ASSET_DEPRECIATION_NOTHING_TO_RUN` |
| `FA_VAL_035` | Every category with a due unit has both depreciation accounts | post | 422 `ASSET_DEPRECIATION_CATEGORY_ACCOUNT_MISSING` |
| `FA_VAL_036` | Void needs a reason; run must still be `posted` and its `doc_version` unchanged | void | 422 `ASSET_DEPRECIATION_VOID_REASON_REQUIRED` / 409 `ASSET_DEPRECIATION_IMMUTABLE` |
| `FA_VAL_037` | Void is refused if any line's unit "moved": soft-deleted, `disposed`, `last_depreciated_period_id` no longer this run's period, or `accum_dep` ≠ the line's `accum_dep_after` | void | 409 `ASSET_DEPRECIATION_UNIT_MOVED` |

## 3. Calculation Rules

### 3.1 Register amounts

```
base_unit_cost   = round2(unit_cost * exchange_rate)            // half-up
total_amount     = unit_cost * quantity                          // document currency
base_total_amount= base_unit_cost * quantity                     // NOT round(total * rate)
salvage_value    = sent value, else round2(base_unit_cost * category.salvage_rate / 100)   // per unit
```

`base_total_amount` is built from the rounded unit cost on purpose, so the N units created on post (each at `base_unit_cost`) add up exactly to the JV debit.

Worked example: USD 1,000 unit cost, quantity 2, rate 35.50, category salvage 10%. `base_unit_cost = ฿35,500.00`, `base_total_amount = ฿71,000.00`, `total_amount = USD 2,000.00`, `salvage_value = ฿3,550.00` per unit.

### 3.2 Month index and charge window

```
month(d)        = year(d) * 12 + month(d)                 // UTC calendar month; GL periods are UTC months
start_month     = month(depreciation_start_date ?? acquisition_date)
first_month     = start_month                                         // normal register
                  max(start_month, month(opening_as_of_date) + 1)     // opening register
last_month      = month(period of unit.last_depreciated_period_id) or none
```

Depreciation is charged for a **full month** from the start date's month — there is no daily pro-rata. An opening unit already carries depreciation to the end of its as-of month, so the system starts the next month, but the **useful life still counts from the original start month**.

### 3.3 Charge of one month (`monthAmount`)

```
remaining   = cost - salvage_value - accum
if method = none or life <= 0:        return 0
if remaining <= 0 or month < start_month:  return 0
months_left = life - (month - start_month)
if months_left <= 1:                  return remaining          // last month takes the rest

if method = straight_line:
    amount = round2((cost - salvage_value) / life)
if method = declining_balance:
    declining = round2((cost - accum) * 2 / life)               // = NBV * (2 / years) / 12
    straight  = round2(remaining / months_left)
    amount    = max(declining, straight)                        // switch to straight-line when larger
return min(amount, remaining)                                   // never below salvage
```

Worked examples:

| Case | Inputs | Result |
|---|---|---|
| Straight-line, exact | cost ฿120,000, salvage ฿12,000, life 60 | ฿1,800.00 per month |
| Straight-line, cents | cost ฿100,000, salvage 0, life 36 | ฿2,777.78 × 35, last month **฿2,777.70**; total ฿100,000.00 |
| Declining balance | cost ฿120,000, salvage ฿12,000 (10%), life 60 | month 1 ฿4,000.00; month 2 ฿3,866.67 (the straight alternative is ฿1,762.71); from **month 44** the straight alternative (฿937.10) beats declining (฿931.02) and takes over; total ฿108,000.00 over 60 months |
| Opening | cost ฿60,000, salvage 0, life 60, start 2024-07-01, as-of 2026-06-30, accumulated ฿24,000 | first charge July 2026 = ฿1,000.00; `months_left` is 36 there because life counts from July 2024 |

### 3.4 Charge of a unit in a run (`chargeForRun`)

```
from  = max(first_month, last_month + 1)            // last_month none -> first_month
accum = unit.accum_dep ; months = 0
for m = from .. run_month:
    a = monthAmount(unit, accum, m)
    if a <= 0: break
    accum += a ; months += 1
amount = accum - unit.accum_dep
if amount <= 0: not due
status_after = fully_depreciated if accum >= cost - salvage_value else active
```

If a unit was registered late with an earlier start date, the first run **catches up** every missed month in one line (`months > 1`); declining balance still declines month by month. Example: ฿36,000, life 36, start January, first run in March → one line of ฿3,000.00 covering 3 months. Only `active` units with method ≠ `none` are considered.

### 3.5 Run JV

```
for each category with due units (ordered by category code):
    total = sum of unit amounts of that category
    Dr  category.dep_expense_account   total
    Cr  category.accum_dep_account     total
```

Base currency, exchange rate 1, JV date = **last day of the GL period**, description `Depreciation YYYY-MM` (+ category code per line). Unit amounts are already rounded, so each category balances.

## 4. Authorization Rules

| Action | Endpoint (gateway) | Permission / guard |
|---|---|---|
| List / get category | `GET api/config/:bu_code/asset-categories[/:id]` | App-id allowlist `asset-categories.findAll` / `.findOne`; licence `accounting.config.asset` (route-map key `config:asset-categories`) |
| Create / update / delete category | `POST` / `PUT` / `DELETE …/asset-categories` | `accounting.config.asset` `create` / `update` / `delete` |
| List / get register | `GET api/:bu_code/asset-register[/:id]` | App-id allowlist only; no `@Permission` |
| Create / update / delete draft | `POST` / `PUT` / `DELETE …/asset-register` | App-id allowlist only; no `@Permission` |
| Submit | `POST …/asset-register/:id/submit` | `accounting.asset` `view` (so a caller without module access cannot move a register) |
| Approve / send back / reject | `POST …/:id/approve`, `/review`, `/reject` | No `@Permission`; the **workflow stage engine** decides (`assertCanAct`); `GET …/:id/previous-stages` lists stages for send-back |
| Void | `POST …/:id/void` | `accounting.asset` `void` (reverses a JV and moves `tb_gl_balance`) |
| List / get / preview run | `GET api/:bu_code/asset-depreciation[/:id]`, `GET …/preview?gl_period_id=` | `accounting.asset` `view` |
| Post run | `POST …/asset-depreciation` `{ gl_period_id, note? }` | `accounting.asset` `post` |
| Void run | `POST …/asset-depreciation/:id/void` `{ reason, doc_version? }` | `accounting.asset` `void` |
| Close / reopen Asset period | `POST …/gl-periods/:id/modules/asset/{close,reopen}` | `accounting.config.asset` `close` / `reopen` (see [General Ledger](/en/inventory/general-ledger)) |

| Rule ID | Rule |
|---|---|
| `FA_AUTH_001` | **Creator may not approve** their own register unless BU config `asset.register.allow-creator-approve` is on (default off). The frontend hint names the key. |
| `FA_AUTH_002` | Each new gateway `api_name` (`asset-register.*`, `asset-depreciation.*`, `asset-categories.*`) must be in the environment's application allowlist before the frontend can call it. |
| `FA_AUTH_003` | Frontend: the Asset menu rows need licence `accounting.asset`; Close Period and the category screen need `accounting.config.asset`; "New Run" is disabled without `accounting.asset.post`; the register's submit and void buttons are hidden without `view` / `void`. |
| `FA_AUTH_004` | The depreciation run has **no workflow** — `accounting.asset:post` is the only gate. |

Seeded `tb_permission` rows (backend `seed.permission.data.ts`): `accounting.asset` → `view`, `post`, `void`; `accounting.config.asset` → `view`, `create`, `update`, `delete`, `close`, `reopen`. There are no separate register / depreciation / disposal resources.

## 5. Posting Rules

### 5.1 Register: submit → post

```
submit(draft):
  require period open for doc_date  (GL period + asset module)            // else GL_PERIOD_NOT_OPEN / ASSET_PERIOD_NOT_OPEN
  workflow = oldest active workflow of type asset_register (or none)
  if no workflow, or the submit lands on the final stage:   post(register)   // single transaction
  else:                                                     doc_status = in_review

post(register)  // one transaction, any error aborts everything
  lock header (version + status), issue real code if still DRAFT- (running code ASSET-REGISTER)
  lock and check the period for doc_date
  if register_type = normal:
      require gl_setting.asset_clearing_account_id         // else GL_SETTING_ACCOUNT_MISSING 422
      postFromSource(source=asset, ref_type=asset_register, ref_id=register.id,
                     jv_date=doc_date, description="<code> <name>")
  create N rows in tb_asset: asset_no = "<code> - 0001".."<code> - 000N", cost = base_unit_cost,
        accum_dep = opening_accum_dep, status = fully_depreciated if opening_accum_dep >= cost - salvage
        and method != none, else active
  doc_status = posted, gl_jv_id / gl_jv_no / posted_at / posted_by_id
```

Acquisition JV (two lines, balanced in both document and base columns):

| # | Account | Debit | Credit |
|---|---|---|---|
| 1 | `tb_asset_category.asset_account_id` | `total_amount` (base: `base_total_amount`) | — |
| 2 | `gl_setting.asset_clearing_account_id` | — | `total_amount` (base: `base_total_amount`) |

Example: 3 units × ฿40,000 → `Dr asset account ฿120,000.00 / Cr clearing ฿120,000.00`, and units `<code> - 0001` … `<code> - 0003` at cost ฿40,000.00 each.

An `opening` register posts **no JV** — its cost is assumed to be in the GL opening balance already. If the facade answers `already_posted` while the register is not posted, that is treated as an inconsistency (`GL_JV_IMMUTABLE`), not success.

### 5.2 Register: void

| Register state | What happens |
|---|---|
| `draft` | Marked `void` with reason; code stays reserved. (A never-submitted draft is normally deleted instead.) |
| `in_review` | Cannot be voided; use **reject** (reason required) which voids it |
| `posted` | In one transaction: check the Asset + GL period of **today** (not `doc_date`); lock the units; refuse if any unit is `disposed`, has `last_depreciated_period_id`, or has `accum_dep ≠ opening_accum_dep` (409 `ASSET_REGISTER_UNITS_IN_USE`, names the Asset No.); reverse the JV via `reverseBySource` dated today (skipped for `opening`); **soft-delete the units** (their Asset Nos stay reserved); set `doc_status = void`, `void_gl_jv_id` |

### 5.3 Depreciation run

```
post(gl_period_id):                                  // single transaction
  period = regular period 1-12; lock; require GL + asset module open
  require no posted run for the period, no posted run for a later period
  lock all active units; due = units where chargeForRun(unit, month(period)) > 0
  require due not empty; require both accounts on every category involved
  create run(status=posted, run_date=last day of period, asset_count, total_amount)
  create one line per unit (accum_dep_before/after, status_before/after, last_depreciated_period_id)
  postFromSource(source=asset, ref_type=asset_depreciation, ref_id=run.id, lines per 3.5)
  for each unit: accum_dep = accum_after, last_depreciated_period_id = period, status = status_after
  run.gl_jv_id / gl_jv_no set

void(run, reason):                                    // single transaction
  run must be posted; its period still open (GL + asset); no later posted run
  lock the unit rows; abort if any unit moved (FA_VAL_037)
  reverseBySource(ref_type=asset_depreciation, ref_id=run.id, date=run.run_date)
  restore every unit from its line (accum_dep_before, last_depreciated_period_id, status_before)
  run.status = void, void_gl_jv_id / void_gl_jv_no, reason
```

After a void the period has no posted run, so it can be run again.

Idempotency: the JV is keyed on `(source = asset, source_ref_type, source_ref_id)` (`gljvheader_source_ref_u`); a race is also caught by the partial unique index on the run.

## 6. Cross-Module Rules

| Rule ID | Rule |
|---|---|
| `FA_XMOD_001` | **Period gate.** Submit, post and void need the GL period (regular periods 1–12) **and** the `asset` row of `tb_gl_period_module` open. States map to errors via `periodError`: GL closed → `GL_PERIOD_NOT_OPEN`; module closed → `ASSET_PERIOD_NOT_OPEN`. Register submit/post use `doc_date`; register void uses today; run post uses the period start; run void uses the run's period. |
| `FA_XMOD_002` | **Workflow.** At most one active `asset_register` workflow per BU. The routing document carries `total_amount` = `abs(base_total_amount)` and `department = null`, so only an **Acquisition cost** condition can match; a department-based rule never will. |
| `FA_XMOD_003` | **Running code.** Auto numbering issues the final code at submit through the `ASSET-REGISTER` pattern (`{ASSET-CATEGORY}` filled with the category code, `{DEPARTMENT}` with the department code when present); because the category token precedes the counter, each category counts on its own series. Draft numbers use the `DRAFT-` placeholder from a per-tenant counter. |
| `FA_XMOD_004` | **GL facade.** Both JVs are built by the subledger facade (`source = asset`); prefix is `gl_setting.asset_jv_prefix_id`, then `auto_jv_prefix_id`. On any error result the caller aborts its transaction, so units, header and JV commit or roll back together. |
| `FA_XMOD_005` | **No inventory coupling.** No GRN, adjustment, costing or stock code creates or reads an asset; `source_doc_ref` is text only. |
| `FA_XMOD_006` | **AP capitalisation is not built** (spec decision D2): the clearing account exists so a future AP invoice can debit it. |

## 7. Edge Cases

| # | Case | Behaviour |
|---|---|---|
| 1 | Land (`none`) category with an opening register and non-zero accumulated depreciation | 422 `ASSET_REGISTER_INVALID` |
| 2 | Opening register whose `opening_accum_dep` equals cost − salvage | Units created `fully_depreciated`; never appear in a run |
| 3 | Run for a period after the asset's last month of life | Unit already `fully_depreciated`, skipped |
| 4 | Unit registered after months have passed | First run catches up all missed months in one line |
| 5 | Run posted for March while February has no run | Allowed; every unit not yet charged for February is caught up inside the March run (no check for earlier un-run periods) |
| 6 | Run for February attempted after March is posted | 409 `ASSET_DEPRECIATION_LATER_RUN_EXISTS` |
| 7 | Void a register after its first depreciation run | 409 `ASSET_REGISTER_UNITS_IN_USE` until the run is voided |
| 8 | Void a depreciation run when the unit was later changed (for example disposed — not possible yet) | 409 `ASSET_DEPRECIATION_UNIT_MOVED` |
| 9 | Category changed after registers exist | Existing registers and units keep their copied life / method / salvage; only their category accounts (read live at JV time) change |
| 10 | Category's accounts changed between a register post and its void | Void reverses the original JV lines as posted; run JVs use the accounts as of run time |
| 11 | Category deleted | Blocked while any live register uses it; a deleted category's code can be reused |
| 12 | Deleted draft's code | Stays reserved (`assetregister_code_u` ignores `deleted_at`) |
| 13 | Quantity 10,000 | 422 (limit 9,999) |

## 8. Asset Disposal — what exists

| Piece | Exists? |
|---|---|
| `enum_workflow_type.asset_disposal`, workflow configuration page `/system-admin/workflow/asset-disposal`, routing fields `net_book_value`, `proceeds_amount`, `cost_amount` | Yes (2026-12-03) — see [workflow](/en/inventory/system-config/workflow) |
| Running code `ASSET-DISPOSAL` (seed `FD{yyMM}{4-digit}`) and `generateAssetDisposalNo` helper | Yes, unused |
| BU config `asset.disposal.allow-creator-approve` | Yes, no consumer |
| Table, endpoint, service, JV, `disposed` status writer | **No** |
| Frontend `/asset/disposal` | Menu entry and routes that render the generic accounting-document shell; no disposal API |

Test and document nothing beyond this until a disposal document ships; extend this module then.

## 9. Recommendations

- Treat `accounting.asset:post` as sensitive: it is the only barrier in front of a depreciation JV.
- Set `asset_clearing_account_id` before enabling the `asset_register` workflow, otherwise the final approver gets `GL_SETTING_ACCOUNT_MISSING` at the last step.
- Open the Asset module period for the register date **before** submit; a closed period blocks submit, not only post.
- Run depreciation in period order and keep the Asset period open until the JVs are verified; once the period is closed a run can no longer be voided.

## 10. References

- Backend: `asset-category.logic.ts`, `asset-register.logic.ts`, `asset-register.posting.ts`, `asset-register.service.ts`, `asset-depreciation.logic.ts`, `asset-depreciation.service.ts`, `asset.running-code.ts`, `gl/gl-period/gl-period-module.ts`, `gl/gl-subledger-posting/`; error catalog entries `ASSET_*` in `packages/error-catalog/src/catalog.ts`.
- Frontend: `routes/accounting/asset/asset-register-model.ts` (client mirror of the validation), `asset-depreciation-model.ts` (blockers `periodGlClosed`, `periodModuleClosed`, `alreadyRun`, `laterRun`, `missingAccounts`, `nothingDue`).
- Related: [GL Posting and the Inventory Seam](/en/inventory/general-ledger/gl-posting), [workflow](/en/inventory/system-config/workflow), [running-code](/en/inventory/system-config/running-code).
