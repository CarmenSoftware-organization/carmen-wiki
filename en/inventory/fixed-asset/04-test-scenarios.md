---
title: Fixed Asset — Test Scenarios
description: Test cases and edge-case matrix for Asset Category, Asset Register and Depreciation Run, organized by persona, with the unit-test and E2E mapping (no E2E tests exist).
published: true
date: 2026-12-09T12:00:00.000Z
tags: fixed-asset, test-scenarios, inventory, carmen-software
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# Fixed Asset — Test Scenarios

> **At a Glance**
> **Scenario IDs:** `FA-TC-nnn` &nbsp;·&nbsp; **Rule references:** `FA_VAL_*`, `FA_CALC` (§ 3 of Business Rules), `FA_AUTH_*`, `FA_XMOD_*` from [02 — Business Rules](/en/inventory/fixed-asset/02-business-rules) &nbsp;·&nbsp; **Executable coverage today:** unit specs only (`asset-category.logic.spec.ts`, `asset-register.logic.spec.ts`, `asset-depreciation.logic.spec.ts`, `asset-register-model.test.ts`, `asset-depreciation-model.test.ts`); **no Playwright spec** &nbsp;·&nbsp; **Out of scope:** Asset Disposal (not built).

## 1. Overview

Test data needed: a BU with an open GL period and an open Asset module period for the dates used; Chart of Accounts rows of the right COA category (an `asset` account for cost, an `asset` account for accumulated depreciation, an `expense` account for depreciation expense, and one clearing account); `gl_setting.asset_clearing_account_id` set; at least one category per method (straight-line, declining balance, land). Thai Baht is the base currency in the examples. Delete test records through the API after each run.

Setup tip: create the three accounts and categories once, then vary the register inputs.

## 2. Personas in Scope

- **Fixed-Asset Accountant**: categories, registers, previews.
- **Approver**: workflow stages of the register.
- **Finance Manager**: posts and voids runs, voids posted registers, closes the Asset period.
- **Sysadmin**: GL settings, numbering, workflow, allowlist.

## 3. Scenarios by Persona

### 3.1 Fixed-Asset Accountant

#### Happy Path

| # | Scenario | Pre-condition | Steps | Expected |
|---|---|---|---|---|
| FA-TC-001 | Create a straight-line category | Accounts exist | Add category `FFE`, Straight-line, 60 months, salvage 10%, three accounts | Saved; code shown upper-case; list row shows "5 yrs" |
| FA-TC-002 | Create a land category | — | Method "No depreciation (land)" | Life, salvage and the two depreciation accounts are hidden and stored as null / 0; saves with only the asset account |
| FA-TC-003 | Register 3 units, no workflow | No active `asset_register` workflow; clearing account set | New acquisition, qty 3, unit cost ฿40,000, Submit | Status `posted`; JV `Dr asset ฿120,000.00 / Cr clearing ฿120,000.00`; units `<code> - 0001..0003` at cost ฿40,000.00, status Active |
| FA-TC-004 | Foreign-currency register | BU base THB; rate for date exists | USD 1,000 × 2, rate 35.50, category salvage 10% | `base_unit_cost 35,500.00`, `base_total_amount 71,000.00`, salvage ฿3,550.00 per unit; JV carries document and base amounts |
| FA-TC-005 | Opening register | Category 60 months | Type *Opening balance*, cost ฿60,000, accumulated ฿24,000, as-of 2026-06-30, start 2024-07-01, Submit | Posted with **no journal**; unit `accum_dep 24,000.00`, NBV ฿36,000.00 |
| FA-TC-006 | Fully depreciated opening unit | Salvage 0 | Opening accumulated = cost | Unit created `fully_depreciated`; absent from every run preview |
| FA-TC-007 | Manual numbering | `asset.register-number-format = manual` | Type code `FA-001`, qty 2, Submit | Units `FA-001 - 0001`, `FA-001 - 0002` |
| FA-TC-008 | Auto numbering with category token | Format `FA{ASSET-CATEGORY}{yyMM}{4}` | Submit two registers of different categories | Each category counts on its own series |

#### Permission / Authorization

| # | Scenario | Expected behaviour |
|---|---|---|
| FA-TC-010 | User without `accounting.config.asset` create opens Add on Asset Categories | Dialog read-only / save refused; `POST` returns 403 |
| FA-TC-011 | User without `accounting.asset:view` calls `POST …/submit` | Refused by `PermissionGuard` |
| FA-TC-012 | Gateway `api_name` missing from the allowlist | Frontend calls fail until it is added (`FA_AUTH_002`) |
| FA-TC-013 | User without `accounting.asset:void` | Void button hidden; `POST …/void` refused |

#### Validation / Error

| # | Scenario | Trigger | Expected error |
|---|---|---|---|
| FA-TC-020 | Duplicate category code | Create `ffe` when `FFE` is live | 409 `ASSET_CATEGORY_DUPLICATE_CODE` |
| FA-TC-021 | Depreciable category without accounts | Method straight-line, no accumulated-depreciation account | 400 `ASSET_CATEGORY_DEPRECIATION_SETUP_REQUIRED` |
| FA-TC-022 | Expense account in the cost slot | `asset_account_id` is an `expense` COA row | 400 `ASSET_CATEGORY_ACCOUNT_CATEGORY_MISMATCH` |
| FA-TC-023 | Header account chosen | Account type `header` | 400 `GL_ACCOUNT_NOT_POSTABLE` |
| FA-TC-024 | Delete a category in use | Live register uses it | 409 `ASSET_CATEGORY_IN_USE` |
| FA-TC-025 | Inactive category | Register with `is_active = false` category | 422 `ASSET_REGISTER_CATEGORY_INACTIVE` |
| FA-TC-026 | Quantity 0 / 10,000 / 1.5 | Save | 422 "quantity must be a whole number from 1 to 9999" |
| FA-TC-027 | Unit cost 0 | Save | 422 `ASSET_REGISTER_INVALID` |
| FA-TC-028 | Salvage above unit cost | Salvage > base unit cost | 422 |
| FA-TC-029 | Normal register, depreciation start before register date | Save | 422 "depreciation_start_date must not be before doc_date" |
| FA-TC-030 | Normal register with opening fields | Send `opening_accum_dep` > 0 | 422 |
| FA-TC-031 | Opening register without as-of date | Save | 422 "opening_as_of_date is required" |
| FA-TC-032 | Opening accumulated above cost − salvage | Save | 422 |
| FA-TC-033 | Land with opening accumulated depreciation | Method `none`, accumulated > 0 | 422 "opening_accum_dep must be 0 when depreciation_method is none" |
| FA-TC-034 | Opening, start after as-of | Accumulated > 0, start 2026-08-01, as-of 2026-06-30 | 422 "…must not be after opening_as_of_date…" |
| FA-TC-035 | Code in payload under auto numbering | Send `code` | 422 "code is issued automatically" |
| FA-TC-036 | Manual numbering, `DRAFT-001` or 31 characters | Save | 422 `ASSET_REGISTER_CODE_INVALID` |
| FA-TC-037 | Duplicate manual code, including a deleted draft's | Save | 409 `ASSET_REGISTER_DUPLICATE_CODE` |
| FA-TC-038 | Submit with manual numbering and no code | Submit | 422 `ASSET_REGISTER_CODE_REQUIRED` |
| FA-TC-039 | Period closed | Register date in a closed GL period / closed Asset period | Submit refused: `GL_PERIOD_NOT_OPEN` / `ASSET_PERIOD_NOT_OPEN`; the banner is shown |
| FA-TC-040 | Clearing account not set | Normal register final post | 422 `GL_SETTING_ACCOUNT_MISSING` (`gl_setting.asset_clearing_account_id`); nothing created |
| FA-TC-041 | Edit after submit | PUT on `in_review` or `posted` | 409 `ASSET_REGISTER_IMMUTABLE` |
| FA-TC-042 | Stale `doc_version` | PUT / submit with old version | 409 `ASSET_REGISTER_IMMUTABLE` |
| FA-TC-043 | Delete a sent-back draft | Delete after submit and send-back | 422 `ASSET_REGISTER_SUBMITTED_VOID_ONLY` |
| FA-TC-044 | Void without reason | Empty reason | 422 `ASSET_REGISTER_VOID_REASON_REQUIRED` |

#### Edge Cases

| # | Scenario | Condition | Expected |
|---|---|---|---|
| FA-TC-050 | Category change on a draft | Change category after entering life | Life and method follow the new category unless sent; default salvage recomputed, typed salvage kept |
| FA-TC-051 | Switch Opening → New acquisition | Update draft | Opening fields cleared |
| FA-TC-052 | Sub-satang unit cost | qty 3, unit cost ฿33.335, base currency | `base_unit_cost = 33.34` (half-up), `base_total_amount = 100.02` (not 100.01); the three units sum to the JV base debit |
| FA-TC-053 | Deleted draft's code | Delete a draft, create a new one with the same manual code | 409 duplicate |
| FA-TC-054 | Category deleted then re-created | Soft-delete `FFE` then create `FFE` | Allowed (partial unique index) |
| FA-TC-055 | Department token missing | Running-code pattern has `{DEPARTMENT}`, register has none | Submit refused: "needs a department" |

### 3.2 Approver

#### Happy Path

| # | Scenario | Pre-condition | Steps | Expected |
|---|---|---|---|---|
| FA-TC-060 | Two-stage approval | Active workflow with create + approve stages | Accountant submits; Approver approves | `in_review` after submit; `posted` after approve; JV and units created at the final approval |
| FA-TC-061 | Send back and resubmit | `in_review` | Approver sends back with a note; Accountant edits and resubmits | `draft` then `in_review`; code unchanged |
| FA-TC-062 | Reject | `in_review` | Reject with reason | `void`; no JV; no units |

#### Permission / Authorization

| # | Scenario | Expected behaviour |
|---|---|---|
| FA-TC-065 | Creator approves own register, switch off | Approve refused; UI shows the hint naming `asset.register.allow-creator-approve` |
| FA-TC-066 | Same, switch on | Approve allowed |
| FA-TC-067 | User not assigned to the current stage | `allowed_actions` empty; Approve / Send back / Reject not offered |

#### Validation / Error

| # | Scenario | Trigger | Expected error |
|---|---|---|---|
| FA-TC-070 | Reject without reason | Empty reason | 422 `ASSET_REGISTER_REJECT_REASON_REQUIRED` |
| FA-TC-071 | Approve a register that is no longer `in_review` | Concurrent action | 409 `ASSET_REGISTER_IMMUTABLE` |
| FA-TC-072 | Send back with no earlier stage | First stage | UI: "There is no earlier stage to send back to" |

#### Edge Cases

| # | Scenario | Condition | Expected |
|---|---|---|---|
| FA-TC-075 | Period closed between submit and final approval | Close the Asset period while `in_review` | Final approve fails with `ASSET_PERIOD_NOT_OPEN`; register stays `in_review` |
| FA-TC-076 | Clearing account removed between submit and approval | | Final approve fails `GL_SETTING_ACCOUNT_MISSING` |
| FA-TC-077 | Routing on department | Rule "department = X" | Never matches — the routing document sends `department = null` (known limitation) |
| FA-TC-078 | Routing on Acquisition cost ≥ ฿100,000 | Register ฿120,000 base total | Matches; ฿99,999.99 does not |

### 3.3 Finance Manager

#### Happy Path

| # | Scenario | Pre-condition | Steps | Expected |
|---|---|---|---|---|
| FA-TC-080 | First run, straight-line | One posted unit ฿120,000, salvage ฿12,000, life 60, start Jan 2027 | Preview January 2027 then Post | Line ฿1,800.00; JV `Dr expense ฿1,800.00 / Cr accum dep ฿1,800.00` dated 2027-01-31; unit `accum_dep 1,800.00`, `last_depreciated_period_id` = Jan |
| FA-TC-081 | JV grouped by category | Units in two categories | Post | One `Dr/Cr` pair per category, ordered by category code |
| FA-TC-082 | Catch-up | Unit with start Jan 2027, ฿36,000, life 36, salvage 0; no earlier run | Post March 2027 | Line ฿3,000.00, "3 months" |
| FA-TC-083 | Opening unit | See FA-TC-005 | Post July 2026 | Charge ฿1,000.00 (month after as-of); June 2026 charges nothing |
| FA-TC-084 | Last month remainder | ฿100,000, life 36, salvage 0 | Run month 36 | Month 36 amount ฿2,777.70; total ฿100,000.00; status `fully_depreciated` |
| FA-TC-085 | Declining balance | ฿120,000, salvage ฿12,000, life 60 | Run months 1, 2 | ฿4,000.00 then ฿3,866.67; straight-line takeover from month 44 |
| FA-TC-086 | Void the newest run | Run posted, period open | Void with reason | Reversal JV dated the run date; unit balances, status and `last_depreciated_period_id` restored; period can be re-run |
| FA-TC-087 | Void a posted register | No depreciation yet | Void with reason | Reversal JV dated today; units soft-deleted; status `void` |
| FA-TC-088 | Void an opening register | Posted | Void | No JV to reverse; units retired; `void_gl_jv_id` null |

#### Permission / Authorization

| # | Scenario | Expected behaviour |
|---|---|---|
| FA-TC-090 | User without `accounting.asset:post` | "New Run" disabled; `POST …/asset-depreciation` refused |
| FA-TC-091 | User without `accounting.asset:void` | Cannot void a run or a posted register |
| FA-TC-092 | User with only `accounting.asset:view` | Can list and preview, cannot post |

#### Validation / Error

| # | Scenario | Trigger | Expected error |
|---|---|---|---|
| FA-TC-100 | Period 13 or unknown id | Preview / post | 404 `ASSET_DEPRECIATION_PERIOD_NOT_FOUND` |
| FA-TC-101 | Period closed (GL or Asset) | Post | 409 `GL_PERIOD_NOT_OPEN` / `ASSET_PERIOD_NOT_OPEN`; preview shows `period_state` |
| FA-TC-102 | Second run for the same period | Post | 409 `ASSET_DEPRECIATION_ALREADY_RUN` (also under concurrent clicks, via the unique index) |
| FA-TC-103 | Earlier period after a later one is posted | Post Feb after Mar | 409 `ASSET_DEPRECIATION_LATER_RUN_EXISTS` |
| FA-TC-104 | Nothing due | All units fully depreciated or not yet started | 422 `ASSET_DEPRECIATION_NOTHING_TO_RUN` |
| FA-TC-105 | Category lacks an account | Remove expense account from a category with due units | Preview lists `missing_account_categories`; post 422 `ASSET_DEPRECIATION_CATEGORY_ACCOUNT_MISSING` |
| FA-TC-106 | Void run without reason | Empty reason | 422 `ASSET_DEPRECIATION_VOID_REASON_REQUIRED` |
| FA-TC-107 | Void an older run | A later run is posted | 409 `ASSET_DEPRECIATION_LATER_RUN_EXISTS` |
| FA-TC-108 | Void a run twice | Second void | 409 `ASSET_DEPRECIATION_IMMUTABLE` |
| FA-TC-109 | Void when a unit moved | Edit a unit's balance directly in the database | 409 `ASSET_DEPRECIATION_UNIT_MOVED` |
| FA-TC-110 | Void a register after a run | Run posted | 409 `ASSET_REGISTER_UNITS_IN_USE` naming the Asset No.; succeeds after the run is voided |
| FA-TC-111 | Void a posted register in a closed period | Today's Asset period closed | `ASSET_PERIOD_NOT_OPEN` |

#### Edge Cases

| # | Scenario | Condition | Expected |
|---|---|---|---|
| FA-TC-115 | Land category units | Method `none` | Never in a preview |
| FA-TC-116 | Run when only fully depreciated units remain | | Nothing due |
| FA-TC-117 | Skipped period | Run March with February un-run | Allowed; catch-up includes February |
| FA-TC-118 | Rounding across units | Many units with ฿0.005 fractions | Each line rounded half-up to 2 dp before summing; per-category debit equals credit |
| FA-TC-119 | Idempotent post under retry | Network retry after success | Second call: `ASSET_DEPRECIATION_ALREADY_RUN`, no second JV |
| FA-TC-120 | Run → void → run | Void then post again | New run row; units charged once; two JVs and one reversal exist |
| FA-TC-121 | Daily pro-rata | Asset acquired on the 28th | Charged a **full** month from its start month — no pro-rata |

### 3.4 Sysadmin

#### Happy Path

| # | Scenario | Steps | Expected |
|---|---|---|---|
| FA-TC-130 | Set asset GL settings | Accounting Settings → Fixed assets → choose clearing account and JV prefix → Save | Saved; JV numbers use the prefix |
| FA-TC-131 | Switch to manual numbering | Default Setting → Asset register number format → Manual | New registers accept a typed code |
| FA-TC-132 | One active workflow | Create two active `asset_register` workflows | Second refused `WORKFLOW_SINGLE_ACTIVE_EXISTS` (422) |

#### Validation / Error and Edge

| # | Scenario | Expected |
|---|---|---|
| FA-TC-135 | Save settings with an empty prefix select | Stored prefix is not overwritten by `""` (fix `7722abdc`) |
| FA-TC-136 | Register post before the clearing account is set | `GL_SETTING_ACCOUNT_MISSING` at the last step |
| FA-TC-137 | Open `/asset/disposal` | Generic document shell; no disposal API exists (record as known gap) |

## 4. Cross-Persona / Handoff Scenarios

| # | Flow | Expected |
|---|---|---|
| FA-TC-140 | Sysadmin configures → Accountant registers → Approver approves → Finance Manager runs depreciation | One acquisition JV, then one depreciation JV per period; units show Accum Dep and NBV on the register's Units tab |
| FA-TC-141 | Register → run → void run → void register | Register void succeeds only after the run void |
| FA-TC-142 | Close Asset period then try post / void | All refused with `ASSET_PERIOD_NOT_OPEN`; GL period state unaffected |
| FA-TC-143 | Same document in two browsers | Second action gets `ASSET_REGISTER_IMMUTABLE` (stale `doc_version`) |

## 5. E2E Test Mapping

`carmen-frontend-e2e` has **no asset test**. Its `docs/test-cases/COVERAGE.md` lists `/asset` (1 route), `/asset/disposal` (2), `/asset/register` (2) and `/config/asset-category` (1) as "none", and does not list `/asset/depreciation` at all. Existing executable checks are unit specs:

| Spec | Covers |
|---|---|
| `asset-category.logic.spec.ts` (backend) | `isDepreciationSetupComplete`, `accountCategoryFits` |
| `asset-register.logic.spec.ts` (backend) | amounts, `registerViolation` incl. land / start-date rules, JV lines, `unitStatus`, `firstUnitInUse` |
| `asset-depreciation.logic.spec.ts` (backend) | `monthAmount`, `chargeForRun` (catch-up, opening), `buildDepreciationJvLines` |
| `asset-register-model.test.ts`, `asset-depreciation-model.test.ts` (frontend) | form validation mirror, actions per status, period state, blockers |

The design spec asks for e2e "register → approve → post → void" and depreciation scenarios and "delete records through the API every time"; none are written.

## 6. References

- Backend specs: `apps/micro-business/src/asset/**/*.spec.ts`. Frontend tests: `routes/accounting/asset/*.test.ts`.
- [02 — Business Rules](/en/inventory/fixed-asset/02-business-rules), [03 — User Flow](/en/inventory/fixed-asset/03-user-flow).
- `../carmen-frontend-e2e/docs/test-cases/COVERAGE.md` (asset section).
