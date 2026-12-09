---
title: Fixed Asset — User Flow
description: Document lifecycle and screen-by-screen flows for Asset Category, Asset Register, Depreciation Run and the asset GL settings, organized by persona.
published: true
date: 2026-12-09T12:00:00.000Z
tags: fixed-asset, user-flow, inventory, carmen-software
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# Fixed Asset — User Flow

> **At a Glance**
> **Screens:** Asset Categories `/config/asset-category` &nbsp;·&nbsp; Asset Register `/asset/register` (list) and `/asset/register/:id` (detail; `new` for a new draft) &nbsp;·&nbsp; Depreciation Run `/asset/depreciation` (list) and `/asset/depreciation/:id` (run; `new` to start one) &nbsp;·&nbsp; Fixed assets section of Accounting Settings `/general-ledger/settings` &nbsp;·&nbsp; Close Period `/asset/close-period` &nbsp;·&nbsp; Workflow `/system-admin/workflow/asset-register` &nbsp;·&nbsp; **Not available:** Asset Disposal (the `/asset/disposal` menu entry opens the generic accounting-document shell, no API behind it), a stand-alone list of assets, an Asset dashboard of its own (`/asset` renders the shared accounting dashboard route) &nbsp;·&nbsp; **Personas:** Fixed-Asset Accountant, Approver, Finance Manager, Sysadmin &nbsp;·&nbsp; **Source:** frontend `e91a9ad7`.

## 1. Overview

Asset is a **top-level module** in the app shell (a sibling of General Ledger, Accounts Payable and Accounts Receivable, sharing the accounting tile), not a submenu of Inventory. Its sidebar rows are: Asset Dashboard, Asset Register, Depreciation (menu name `assetDepreciation`; page title "Depreciation Run"), Asset Disposal, Close Period. The category master lives in the **Config** menu as "Asset Categories". All rows are gated by licence feature `accounting.asset` (category and close-period by `accounting.config.asset`).

## 2. Document Lifecycle

### 2.1 Asset Register

| From state | Action | To state | Allowed for | Pre-conditions |
|---|---|---|---|---|
| (new) | Save | `draft` | Accountant | Category active, validation per [Business Rules § 2.2](/en/inventory/fixed-asset/02-business-rules); code is a `DRAFT-` placeholder in auto numbering |
| `draft` | Submit | `in_review` | Accountant (`accounting.asset:view`) | Period of the register date open (GL + Asset); manual numbering needs a typed code; an active `asset_register` workflow whose first stage is not final |
| `draft` | Submit | `posted` | Accountant | Same, and **no active workflow or the workflow is final immediately** — post runs inside the submit |
| `draft` | Delete | removed | Accountant | Never submitted |
| `draft` | Void (reason) | `void` | `accounting.asset:void` | Was submitted and sent back |
| `in_review` | Approve | `in_review` (next stage) | Approver at the current stage | Not the creator unless `asset.register.allow-creator-approve` is on |
| `in_review` | Approve (last stage) | `posted` | Approver | Asset clearing account configured (normal register); period open |
| `in_review` | Send back | `draft` or earlier `in_review` stage | Approver | A previous stage exists |
| `in_review` | Reject (reason) | `void` | Approver | Reason entered; nothing was posted |
| `posted` | Void (reason) | `void` | `accounting.asset:void` | Period of **today** open; no unit depreciated or disposed |

The UI exposes exactly these actions per status (`assetRegisterActions`): draft → Submit + Delete (or Submit + Void once submitted), in review → whichever of Approve / Send back / Reject the server lists in `allowed_actions`, posted → Void, void → none.

### 2.2 Depreciation Run

| From state | Action | To state | Allowed for | Pre-conditions |
|---|---|---|---|---|
| (none) | Preview | — (computed, not saved) | `accounting.asset:view` | Regular period 1–12 chosen |
| (none) | Post | `posted` | `accounting.asset:post` | No blocker (§ 3.3) |
| `posted` | Void (reason) | `void` | `accounting.asset:void` | Newest posted run, its Asset period open, no unit moved |

## 3. Flows by Persona

### 3.1 Fixed-Asset Accountant

**Role in this module:** Keeps the category master and registers assets; previews depreciation.
**Entry points:** Config → Asset Categories; Asset → Asset Register; Asset → Depreciation.

**A. Maintain Asset Categories** (`/config/asset-category`)
1. The page lists categories (code, name, method, useful life, Asset Cost A/C, Accum Dep A/C, Dep Expense A/C, status), searchable, first 100 rows. Add / edit / delete need `accounting.config.asset` edit rights; otherwise the dialog is read-only.
2. **Add** opens a dialog: Category Code (max 20, locked after creation), Name (max 100), Local Name, Depreciation Method (Straight-line, Declining balance, No depreciation (land)), Useful Life (Months) and Salvage Value (%) — both hidden for land —, Asset Cost Account (balance-sheet asset), Accumulated Dep A/C and Dep Expense A/C (hidden for land), Active switch.
3. Save is disabled until the code, name, life (if depreciable) and the required accounts are filled. Errors from the server (duplicate code, account not postable, wrong COA category) appear as a toast and the dialog stays open.
4. **Delete** asks for confirmation; it is refused while a register uses the category.

**B. Create and submit a register** (`/asset/register` → New Register)
1. Choose **Register Type**: *New acquisition* (`normal`) or *Opening balance* (`opening`).
2. Header: Asset Code (blank in auto numbering — "Assigned on submit"; type it in manual numbering), Register Date, Asset Name, Description, Source Doc., Asset Category (selecting a category fills method, life and salvage default), Department, Location.
3. Cost and depreciation: Quantity (1–9,999), Currency / Exchange Rate (rate looked up by date unless typed), Unit Cost, computed Unit Cost (base) / Total Cost / Acquisition Cost, Depreciation Method, Useful Life (months) with a years-and-months echo, Depreciation Start (blank = register date), Salvage Value per Unit (hint shows the category percentage default).
4. For *Opening balance*: Brought Forward As Of and Accumulated Depreciation per Unit (hint shows the maximum, cost less salvage). The hint "no journal is posted; the cost is already in the GL opening balance" is shown. For *New acquisition* the hint reads "On posting: Dr asset account of the category / Cr asset clearing account."
5. A banner warns when the GL period or the Asset period of the register date is not open — submit and post will be refused.
6. **Save** keeps a draft. **Submit** shows a confirm ("The register gets its asset code and goes for approval. On final approval the units are created and the acquisition journal is posted"; the opening variant says no journal is posted). With no workflow the register posts at once.
7. After posting, the **Units (Asset No.)** section lists every unit with Asset No., Cost, Accumulated Dep., Net Book Value and Status (Active / Fully depreciated / Disposed); the Journal (GL) number is shown. Before posting, the section says units are created on post.

**Decision branches:**
- Validation fails client-side → an inline message from the list in [Business Rules § 2.2](/en/inventory/fixed-asset/02-business-rules) (for example "Depreciation cannot start before the register date").
- No category exists → the dropdown says "No asset category yet. Add one in Config > Asset Categories first."
- A submitted register that was sent back can no longer be deleted; use **Void**.

**C. Preview a depreciation run** (`/asset/depreciation` → New Run) — see § 3.3; posting requires the Finance Manager's permission.

**Exit point:** Register `posted` (units exist), or `void`.

### 3.2 Approver

**Role:** Moves a register that is `in_review`.
**Entry point:** Asset Register list → a register whose status is In review.
**Primary flow:**
1. Open the register; the header shows "Stage: {stage}".
2. **Approve** → confirm "Approve {number} and move it to the next step?". On the last stage the register posts and units appear.
3. **Send back** → pick a previous stage (loaded from `GET …/previous-stages`) and an optional note; the register returns to that stage or to `draft`.
4. **Reject** → reason required; the register is voided ("rejected and voided", cannot be reopened).

**Decision branches:** If the approver created the register, Approve is blocked with the hint "You created this register, so you cannot approve it… turn on asset.register.allow-creator-approve in Default Setting." If the period closed meanwhile, the final approval fails with the period error and nothing is posted.
**Exit point:** `posted` or `void`; a send-back hands the document back to the Accountant.

### 3.3 Finance Manager

**Role:** Owns period-end: depreciation, voids, period close.

**A. Post monthly depreciation** (`/asset/depreciation` → New Run, needs `accounting.asset:post`)
1. Pick a **Period** (regular periods 1–12 only, listed as "{year} / {no} ({month})"); the page proposes the first period after the latest posted run, else the current one.
2. The **preview** loads: period, Journal Date (last day of the period), number of assets, total depreciation, a **Journal by category** table (Dr expense / Cr accumulated, with "account missing" flags) and an **Assets** table (Asset No., Name, Category, Cost, Accum. Before, This Run, Accum. After, Status After; a "{n} months" tag marks a catch-up).
3. If a **blocker** applies the Post button is disabled with one message: "The GL period is closed" / "The asset period is closed" / "This period was already run" / "A later period is already run" / "Set the depreciation expense and accumulated depreciation accounts on category …" / "No asset has depreciation due in this period."
4. **Post** → confirm ("{count} assets, {total} {currency}. One journal is posted on the last day of the period…"). Success shows "Depreciation posted {journal}" and opens the run.
5. The run page then shows period, journal and reversal-journal numbers, the per-category journal and the lines.

**B. Void a run** (run page, `accounting.asset:void`)
1. **Void** → reason required, confirm text "Only the newest run can be voided, while the asset period is open."
2. The reversal JV is dated the run date; every unit goes back to its previous balance and status; the period can be run again.

**C. Void a posted register** — as § 2.1; refused with `ASSET_REGISTER_UNITS_IN_USE` naming the first depreciated Asset No. (void that run first).

**D. Close or reopen the Asset period** (`/asset/close-period`, `accounting.config.asset:close/reopen`) — the shared close-period panel (the Asset module is labelled "FA"); see the [General Ledger](/en/inventory/general-ledger) page. Close only after depreciation is posted and verified.

**Exit point:** Run `posted` with its JV; period closed.

### 3.4 Sysadmin

**Role:** One-time and occasional configuration.
1. **Accounting Settings** (`/general-ledger/settings`, section "Fixed assets"): set **Asset clearing account** (hint: "Credited when an Asset Register is posted… Required before a register can post") and **Asset JV prefix**. The form saves the whole `gl_setting` block; a cleared field removes the key.
2. **Default Setting** (Company Profile area): *Asset register number format* — Auto (numbers from the `ASSET-REGISTER` running code) or Manual (users type the code); and the **creator may approve** switches for Asset Register (and, unused for now, Asset Disposal).
3. **Running code**: review the `ASSET-REGISTER` pattern; a pattern containing `{DEPARTMENT}` forces a department on every register.
4. **Workflow** (`/system-admin/workflow/asset-register`): define stages (`create` / `approve` roles) and optional routing on **Acquisition cost**; only one active workflow per BU. The `/system-admin/workflow/asset-disposal` page exists but nothing can use it yet.
5. Make sure the gateway `api_name`s (`asset-register.*`, `asset-depreciation.*`, `asset-categories.*`) are in the environment allowlist.

## 4. Cross-Persona Handoffs

| From | Trigger | To | Document state at handoff |
|---|---|---|---|
| Sysadmin | Clearing account, prefix, numbering, workflow configured | Accountant | — |
| Accountant | Submit | Approver (first workflow stage) | Register `in_review`, real code issued |
| Approver | Send back | Accountant | `draft` (or an earlier stage); code retained; can edit, cannot delete |
| Approver | Final approve | — (system) | Register `posted`, JV and units created |
| Accountant | Asks for depreciation | Finance Manager | Units active in the period |
| Finance Manager | Post run | — | Run `posted`, JV posted, units' `accum_dep` moved |
| Finance Manager | Close Asset period | — | Voids dated in that period are now refused |

## 5. References

- Frontend: `routes/accounting/asset/asset-register-list.route.tsx`, `asset-register-detail.route.tsx`, `asset-register-units.tsx`, `asset-register-model.ts`, `asset-depreciation-list.route.tsx`, `asset-depreciation-run.route.tsx`, `asset-depreciation-model.ts`, `use-asset-register.ts`, `use-asset-depreciation.ts`; `routes/config/asset-category/asset-category-page.tsx`; `routes/accounting/settings/accounting-settings-form.tsx`; `constant/module-list.ts`; `messages/en.json` (`accounting.assetRegister`, `accounting.assetDepreciation`, `accounting.settings`).
- Note: the Asset Category page uses hard-coded English labels (no i18n keys), so its labels are the same in the Thai UI.
- Related wiki: [Business Rules](/en/inventory/fixed-asset/02-business-rules), [workflow](/en/inventory/system-config/workflow), [General Ledger](/en/inventory/general-ledger).
