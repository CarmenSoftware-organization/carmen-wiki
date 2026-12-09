---
title: GL Posting and the Inventory Seam
description: How a journal voucher reaches tb_gl_balance (post/void/reverse/year-end), the AP/AR subledger facade, JV lifecycle, the gl_run_due cron, and why no inventory transaction posts to the GL directly.
published: true
date: 2026-12-09T12:00:00.000Z
tags: general-ledger, inventory, costing, carmen-software
editor: markdown
dateCreated: '2026-09-22T18:00:00.000Z'
---

# GL Posting and the Inventory Seam

> **At a Glance**
> **Verdict (backend `dea0b6e2c`, 2026-11-27):** **No inventory code posts to the GL directly** — no stock-in/stock-out, credit note, store requisition, physical count, spot check, cost-layer write or inventory period-end close creates or posts a journal voucher, and `enum_gl_jv_source.inventory` is declared and never written (§ 2). **But the seam is no longer empty:** with `gl_setting.ap_auto_from_grn` on, **a billable GRN raises and posts an AP invoice through post-to-AP** (`doc_source = grn_auto`, posted straight through `ApInvoicePosting`) — run automatically right after GRN save (average costing) / commit / approve / update, in a transaction **of its own** since BE `31812b32e` / `cf18b9ed4` (2026-12-07; before, inside the commit transaction), and retried with `POST …/good-received-notes/:grn_id/post-to-ap` (§ 2.5) — the ledger reach of receiving, documented in [AP Invoice from GRN](/en/inventory/general-ledger/ap-invoice-from-grn). Subledger callers posting through the **facade** with `source = ap` / `ar`: AP invoice, AP payment, AR invoice, AR receipt (§ 2.3) &nbsp;·&nbsp; **What exists:** `GlJvService` (draft CRUD + `gl_jv` workflow, `DRAFT-` numbers, send-back, reject = void), `GlPostingService` (post / void / reverse / close-year / reopen-year / run-due) and `GlSubledgerPostingService`, all writing `tb_gl_balance` under a per-(BU, fiscal year) advisory lock (§ 3-5) &nbsp;·&nbsp; **Cron:** `gl_run_due` in `micro-cronjobs` posts due `scheduled` vouchers and fires due auto-reversals per BU; it does **not** generate JV templates (§ 6) &nbsp;·&nbsp; **Calendars:** `tb_gl_period` (13/yr) and `tb_inventory_period` (12/yr) are unrelated tables with no code path between them (§ 8) &nbsp;·&nbsp; **UI / E2E:** JV form, JV templates, settings, AP invoice/payment and AR invoice/receipt call the real API; dashboards are mock (landing § 4); e2e `810`/`811`/`820` cover the JV lifecycle, templates and settings

## 1. Scope

This page covers the General Ledger only at the seam with inventory, per the owner decision recorded on the [General Ledger landing](/en/inventory/general-ledger) § 1. It answers five questions a developer or tester on the inventory side will ask:

1. Does anything in inventory post to the GL today? (§ 2 — no inventory code does; a committed GRN posts through the AP invoice route in § 2.3 / § 2.5)
2. What does `gl-posting` do to `tb_gl_balance`, so that a future inventory poster knows the contract? (§ 3)
3. What is the JV status lifecycle and the `gl_jv` workflow? (§ 4–5)
4. What does the `gl_run_due` cron trigger, and what are the `generate` / `generate-all-due` requests? (§ 6–7)
5. Is `tb_gl_period` the same thing as the inventory period? (§ 8 — no)

GL master data, budgets, templates as such, and the trial balance are out of scope; see the landing page § 1.1 for where they live.

## 2. No inventory→GL posting code exists; GRN commit posts through the AP invoice

### 2.1 Greps run (backend `dea0b6e2c`, 2026-11-27)

```
# any GL identifier inside the inventory and procurement services
grep -rn -E "gl[-_]posting|gl[-_]jv|tb_gl_|GlPosting|GlJv|journal" \
  apps/micro-business/src/inventory apps/micro-business/src/procurement
→ inventory/accounting-export/ (its "GlJournal*" names match `journal`; it only reads
  documents and builds Dr/Cr data - it never calls gl/, see § 2.4)
  inventory/good-received-note/  (since 2026-11: ap-link helpers carry `gl_jv_id` /
  `void_gl_jv_id` of the GRN's auto AP invoice, and the post-to-AP logic calls
  ApInvoiceService.createAndPostFromGrnInTx - it imports the AP service, never gl/,
  see § 2.5)
  (nothing under procurement/)

# every file outside gl/ that names a GL table or service
grep -rl -E "tb_gl_|GlPosting|gl_jv|GlJv|GlSubledger" apps/micro-business/src apps/backend-gateway/src | grep -v -E "/gl/|/gl-|spec"
→ ap/ap-invoice/**, ap/ap-payment/**, ar/ar-invoice/**, ar/ar-receipt/**  (subledger callers, § 2.3)
  inventory/good-received-note/**  (auto AP invoice at commit, § 2.5)
  master/chart-of-accounts, master/cost-center, master/lookup/lookup-registry.ts
  master/workflows/workflows.service.ts  (gl_jv → tb_gl_jv_header mapping)
  master/workflows/workflow-stage-role.helper.ts (:12-15, :44)
  master/running-code/const/running-code.const.ts  (`JOURNAL-VOUCHER`, ex `GL-JV`)
  common/activity/activity-registry.ts, common/enrichment/enrichment.map.generated.ts
  app.module.ts, authen/tenant_seed/**
  backend-gateway config_gl-jv-prefixes/**, route-config.ts, route-application.ts,
    application/{ap-invoice,ap-payment,ar-invoice,ar-receipt,good-received-notes}/**,
    application/lookup/lookup-catalog.ts

# who sets a voucher's source
grep -rn "enum_gl_jv_source\." apps/micro-business/src --include='*.ts' | grep -v spec
→ gl-jv.service.ts:404               source: enum_gl_jv_source.manual   (createInternal)
  gl-posting.service.ts:812, :991    source: enum_gl_jv_source.reversal
  gl-posting.service.ts:1303, :1511  source: enum_gl_jv_source.closing
  gl-jv-template.service.ts          source: enum_gl_jv_source[template.template_type]   (recurring|allocation|amortize)
  ap/ap-invoice/ap-invoice.posting.ts:293, ap/ap-payment/ap-payment.posting.ts:229   source: enum_gl_jv_source.ap
  ar/ar-invoice/ar-invoice.posting.ts:187, ar/ar-receipt/ar-receipt.posting.ts:278   source: enum_gl_jv_source.ar
  asset/asset-register/asset-register.posting.ts:145, asset/asset-depreciation/asset-depreciation.service.ts:376   source: enum_gl_jv_source.asset   (since 2026-12-04)
  (inventory, interface: never written)

# does the inventory period-end read the GL calendar?
grep -rn -iE "tb_gl_period|gl_period" apps/micro-business/src/inventory
→ 0 hits
```

### 2.2 What that means

| Inventory event | Writes a voucher? | Evidence |
|---|---|---|
| GRN commit (incl. FOC-to-stock, extra cost → landed cost) | **Yes, when `gl_setting.ap_auto_from_grn` is on** and the GRN is `post_type = ap`: the commit transaction ends with the posted `grn_auto` AP invoice voucher (§ 2.5). Off → no voucher at commit, invoice only when raised later (§ 2.3) | `good-received-note.logic.ts:234,405` calls `raiseAutoApInvoiceInTx` inside the commit/approve `runAtomic` |
| Credit note (return-to-stock / cost revaluation) | No | same grep; the "AP posting" on [purchase-order/credit-note](/en/inventory/purchase-order/credit-note) remains unconfirmed |
| Stock-in / stock-out `PATCH commit` | No | 0 hits in `inventory/stock-in`, `inventory/stock-out` |
| Store requisition issue / transfer | No | 0 hits in `inventory/store-requisition` |
| Physical count / spot check variance | No | 0 hits in `inventory/physical-count*`, `inventory/spot-check*` |
| Cost-layer write (`tb_inventory_transaction_cost_layer`) | No | 0 hits in `inventory/inventory-transaction`, `inventory/costing` |
| Inventory period-end close (`POST /api/:bu_code/period-ends`) | No | `period-end.close-transaction.helper.ts` reads/writes `tb_inventory_period` only; never `tb_gl_period` or `tb_gl_jv_header` |

`enum_gl_jv_source` (schema `:4863`) reserves `ap`, `ar`, `inventory`, `asset` and `interface`, and `tb_gl_jv_header.source_ref_type` / `source_ref_id` (schema `:4880`) point back at a source document. Since the 2026-09 AP/AR work `ap` and `ar` **are** written (§ 2.3), and since 2026-12-04 so is `asset` (Asset Register post and Depreciation Run post, prefix from `gl_setting.asset_jv_prefix_id` — see [Fixed Asset](/en/inventory/fixed-asset)); `inventory` and `interface` remain forward-looking placeholders that nothing populates. The 2026-09-22 version of this page said "AP/AR can post without going through the JV DTO" was an unimplemented intent - it is now implemented as `GlSubledgerPostingService`.

**carmen/docs drift.** `../carmen/docs/app/inventory-management/inventory-transactions/BR-inventory-transactions.md:21,31,143,162,214` ("automatic integration with general ledger for all inventory movements", "variance posted to designated GL variance accounts", "return posts to GL (debit AP, credit Inventory)"), `../carmen/docs/inventory-management/period-end-process.md:135-136` ("GL posting verification", "period end journal entries") and `../carmen/docs/store-requisitions/SR-API-JournalEntry-Endpoints.md` describe behaviour that HEAD does not implement. The e2e persona doc `../carmen-frontend-e2e/docs/persona-doc/System Process/tx-09-end-period-close.md:65,200` repeats the same claim ("Finalized = variance adjustments posted to the General Ledger"); the implemented period-end gate is the physical-count status, not a GL posting ([inventory/period-end](/en/inventory/inventory/period-end)).

### 2.3 What does reach the ledger: subledger posting (new since 2026-09-22)

`GlSubledgerPostingService` (`gl/gl-subledger-posting/gl-subledger-posting.service.ts`) is "the one door subledgers use to reach the ledger". Callers today: AP invoice (`ap-invoice.posting.ts:291`), AP payment voucher (`ap-payment.posting.ts:227`), AR invoice (`ar-invoice.posting.ts:185`) and AR receipt (`ar-receipt.posting.ts:276`, new 2026-11-24). Contract:

| Rule | Detail |
|---|---|
| Idempotent per (`source`, `source_ref_type`, `source_ref_id`) | `postFromSource` returns `already_posted: true` only when the existing voucher is `posted`; a `draft` / `in_review` / `scheduled` one yields `GL_JV_IMMUTABLE`. Unique index `gljvheader_source_ref_u`; losing a race rethrows the raw Prisma `P2002` because the Postgres transaction is already aborted |
| Same transaction as the document | The facade runs inside the caller's `runAtomic`; the document status and the voucher commit or roll back together. Every error `Result` must be passed to `abortWith(result)` (`tx-abort.ts`) because a draft voucher may already be written |
| Prefix | `input.prefix_id`, else `gl_setting.ap_jv_prefix_id` (AP) / `ar_jv_prefix_id` (AR), else `auto_jv_prefix_id`; none → `GL_SETTING_ACCOUNT_MISSING` |
| Post path | `GlJvService.createInternal` then `GlPostingService.postInTx` (the same validation, dimension rules and `tb_gl_balance` planner as § 3) |
| Reversal | `reverseBySource` / `reverseInTx` for the source document's own void; GL's screen refuses (§ 3.4) |

`gl_setting` (JSON in `tb_application_config`) now carries 16 account/prefix keys besides `fiscal_year_start_month` and `allow_post_to_closed_period`: `retained_earnings_account_id`, `reversal_prefix_id`, `auto_jv_prefix_id`, `ap_control_account_id`, `input_vat_account_id`, `wht_payable_account_id`, `advance_deposit_account_id`, `realized_fx_gain_account_id`, `realized_fx_loss_account_id`, `ap_jv_prefix_id`, `ar_control_account_id`, `output_vat_account_id`, `ar_jv_prefix_id`, the AR-receipt keys `wht_receivable_account_id`, `bank_charge_account_id`, `customer_advance_account_id` (2026-11-24), plus the switch `ap_auto_from_grn` (`GlSetting`, `gl-posting.service.ts:93-112`; the settings form in `routes/accounting/settings/gl-setting-value.ts`).

The inventory-relevant caller is the AP invoice: see [AP Invoice from GRN](/en/inventory/general-ledger/ap-invoice-from-grn) for how committed GRN lines become a posted `Dr inventory / Dr input VAT / Cr AP` voucher, and for the GRN edit lock it causes. The other callers (AP payment, AR invoice, AR receipt) touch no inventory document.

### 2.4 The external export is not posting

`apps/micro-business/src/inventory/accounting-export/` builds Dr/Cr **data** for GRN, CN, SR, SI and SO on request (`GET api/ext/v1/ap-invoices`, `GET api/ext/v1/gl-journals`, API-key authenticated). It reads inventory documents and the account-mapping tables and returns JSON; it writes no `tb_gl_*` row and does not call `gl/`. Its "journal" wording is why a naive `grep journal` over `inventory/` is not 0 - see [AP Invoice from GRN](/en/inventory/general-ledger/ap-invoice-from-grn) § 6.

### 2.5 A billable GRN is posted to AP by post-to-AP (new 2026-11 as in-commit; reworked 2026-12-07, switch `ap_auto_from_grn`)

Receiving no longer has to wait for an AP invoice to be built by hand — but since 2026-12-07 it does not carry the AP invoice in its own transaction either. `good-received-note.logic.ts` (commit / approve), `.service.ts` (save / update) and the header update no longer raise, void or re-issue anything on AP. After one of **save, commit, approve, update** succeeds, the micro-business controller calls `GoodReceivedNoteApLogic.autoPostToAp`, which skips unless the switch is on **and** the GRN status is billable for the BU's costing (`getApBillableGrnStatuses`: FIFO → `committed`; `average` / `average_per_location` → `saved` + `committed`), then runs `postToAp` in a **new transaction** (`runAtomic`, GRN row locked `FOR UPDATE`). `postToAp` plans from the **current state** (`planGrnApSync`): void unpaid auto invoices whose vendor invoice no. / date / credit-term days no longer match the header (or all of them when `post_type` is not `ap`), then raise for whatever received quantity no live invoice matches via `ApInvoiceService.createAndPostFromGrnInTx(…, { onlyRemaining: true })`. That writes the invoice (`doc_source = grn_auto`, `source_grn_id = grn id`), enforces the vendor-invoice-number uniqueness, requires the AP total to equal the GRN items' total (skipped for partially-matched GRNs) and posts immediately through `ApInvoicePosting.postInTx` — **skipping the AP workflow**. Any AP error (`GL_PERIOD_NOT_OPEN`; `AP_PERIOD_NOT_OPEN` (409) when the GL period is open but its AP module period — `tb_gl_period_module`, `module = ap` — is closed; `AP_INVOICE_LINE_INVALID` for a missing inventory account mapping, …) rolls back **only the post-to-AP transaction**: stock, GRN status and PO figures stay, the response carries `ap_post = failed`, and `GET` detail reports `ap_post_pending`.

Retry and catch-up: `POST api/:bu_code/good-received-notes/:grn_id/post-to-ap` runs the same `postToAp` (refused with `AP_AUTO_FROM_GRN_SETUP_INCOMPLETE` when the switch is off, `GRN_NOT_AP_POSTABLE` for a non-billable status); calling it again with nothing to do answers `unchanged`. The deprecated `…/ap-invoice` path is an alias. A `grn_auto` invoice is locked from the AP side (`AP_INVOICE_IMMUTABLE`) — only the GRN side can change or void it. Details, the voucher shape and the edge cases: [AP Invoice from GRN](/en/inventory/general-ledger/ap-invoice-from-grn).

## 3. What `gl-posting` does

`apps/micro-business/src/gl/gl-posting/` is the **single writer of `tb_gl_balance`** (`gl-posting.service.ts` class header). The gateway module `apps/backend-gateway/src/application/gl-posting/` exposes it as `api/:bu_code/gl-posting` (`gl-posting.controller.ts:63`) behind `KeycloakGuard` + `PermissionGuard`, resource `accounting.gl` (`:52`). RPC contract: `packages/rpc-contract/src/contracts/gl-posting.ts` (`post`, `void`, `reverse`, `close-year`, `reopen-year`, `run-due`).

### 3.1 Routes

| Route | Permission | Body | Service |
|---|---|---|---|
| `POST api/:bu_code/gl-posting/:gl_jv_id/post` (`:128`) | `accounting.gl:post` | `{ post_at?: ISO datetime }` | `GlPostingService.post` (`:388`) → `postInTx` (`:423`) |
| `POST .../:gl_jv_id/void` (`:185`) | `accounting.gl:void` | `{ reason }` (required) | `voidJv` (`:663`) |
| `POST .../:gl_jv_id/reverse` (`:233`) | `accounting.gl:reverse` | `{ jv_date }` | `reverse` (`:791`); gateway additionally computes `can_post = hasAllPermissions(accounting.gl:post)` (`:115`) |
| `POST .../recalculate` (`:296`) | `accounting.gl:recalculate` | `{ fiscal_year }` | `GlBalanceService.recalculate` (`gl-balance.service.ts:60`) — rebuilds every `tb_gl_balance` row of the year from posted vouchers, preserving period 1 openings |
| `POST .../close-year` (`:349`) | `accounting.gl:close_year` | `{ fiscal_year }` | `closeYear` (`:1098`) |
| `POST .../reopen-year` (`:403`) | `accounting.gl:close_year` | `{ fiscal_year }` | `reopenYear` (`:1491`) |

Bruno: `_uncategorized/gl-posting/POST-{post,void-jv,reverse,recalculate,close-year,reopen-year}-gl-posting.bru`. Note that every Bruno sample response in these folders is the generic `{ "data": { "id": ... }, "status": 201 }` placeholder; the real envelopes are `{ id, jv_status }` (post/void), `{ id, jv_status, reversal_of_jv_id }` (reverse), `{ fiscal_year, closing_jv_id, carried_rows }` (close-year) and `{ posted, reversed, skipped, failed[] }` (run-due).

### 3.2 Post

```
post(jvId, postAt?):
  header = tb_gl_jv_header + tb_gl_jv_detail (deleted_at null)
  require jv_status in {draft, in_review, scheduled}            -- else GL_JV_IMMUTABLE
  allowClosed = gl_setting.allow_post_to_closed_period == true
  TRANSACTION:
    lockJvNumbering(jv_id)                                       -- voucher advisory lock first (fixed order, 2026-11-25)
    if source = reversal and reversal_of_jv_id:
        lock original row; original must be posted and unreversed -- else GL_JV_IMMUTABLE
    period = resolvePeriod(jv_date, is_adjustment)               -- :247
        -- is_adjustment=false → period_no ≤ 12 whose [start_at,end_at] covers jv_date
        -- is_adjustment=true  → period 13 (shares the last instant of period 12)
    if none → GL_PERIOD_NOT_OPEN
    pg_advisory_xact_lock(hashtext(...<bu>:<fiscal_year>))        -- lockFiscalYear :211, before any balance read
    if period.status != open and !allowClosed → GL_PERIOD_NOT_OPEN
    validateJvLines(lines, header.exchange_rate)                 -- re-validated at post (stored base amounts kept as written)
    validateLineDimensions(lines, jv_date, asStored)             -- skipped for source in {closing, reversal, recurring, allocation, amortize}
    jv_no = ensureRealJvNo(...)                                  -- real number issued after the year lock and validations, before any read of jv_no
    totals = Σ base_debit, Σ base_credit
    if postAt > now:
        header ← { jv_status: scheduled, post_at, total_* }      -- ledger untouched
        return { id, jv_status: scheduled }
    header ← { jv_status: posted, gl_period_id, posted_at, posted_by_id,
               post_at: null, total_*,
               reverse_at: is_auto_reverse && !reverse_at ? firstDayOfNextPeriod : reverse_at }
    applyBalanceDeltas(period, groupDeltas(lines))               -- (in writePosting :556)
    return { id, jv_status: posted }
```

`post` loads the voucher and delegates to `postInTx(tx, header, setting, postAt)`, which AP/AR also call inside their own transaction (§ 2.3); the tail that writes the header and `tb_gl_balance` is `writePosting` (`:556`). The lock order is fixed — voucher lock, then a reversal's original row, then the fiscal-year lock, then the number series — because `GlJvService.approve` already holds the voucher lock when it calls in (2026-11-25 deadlock fix, `gl-posting.service.ts:430-433`). `validateJvLines` (`gl-jv/gl-jv.validation.ts:39`): every line is single-sided (`debit > 0 XOR credit > 0`), ≥ 2 lines and `Σ base_debit == Σ base_credit` (`gl-jv.logic.ts`), every account exists, is active and is not `header` / `summary` type, `is_require_cost_center` accounts carry a `cost_center_id`, and every cost center named is active. Errors: `GL_JV_NOT_BALANCED`, `GL_ACCOUNT_NOT_POSTABLE`, `GL_COST_CENTER_REQUIRED`, `GL_COST_CENTER_NOT_ALLOWED`. Since 2026-09 the same lines are also held to the **accounting-dimension rules** (`tb_gl_account_dimension_rule.requirement` = `mandatory` / `optional` / `prohibited`, values in `tb_dimension_value`) at submit and at post, checked as stored, except for sources `closing`, `reversal`, `recurring`, `allocation`, `amortize` (`DIMENSION_EXEMPT_SOURCES`, `gl-dimension.validator.ts:34`).

### 3.3 Balance rules (`gl-balance.logic.ts:78 planBalanceWrites`)

For each (`cost_center_id` or nil-uuid, `chart_of_accounts_id`) key touched by the voucher, within the fiscal year:

```
net = Δdebit − Δcredit
rows = existing tb_gl_balance rows of this key in the fiscal year
1. row for period N exists      → bump: debit += Δdebit, credit += Δcredit
2. row does not exist           → insert: opening = closing(latest existing row BEFORE N)  or 0
                                   where closing(row) = opening + debit − credit   (never stored)
3. every existing row AFTER N   → opening += net
Rows after N that do not exist are NOT pre-created (rule 2 derives them later).
```

Rule 3 is why every ledger mutation takes the advisory lock first. Void and reverse re-use the planner with `negateDelta` (`:125`) so later periods' openings are shifted back too.

### 3.4 Void and reverse

| | Void (`:663`) | Reverse (`:791`) |
|---|---|---|
| Precondition | `jv_status == posted` and `reversed_by_jv_id` null; `reason` non-empty; **not a subledger voucher** (`isSubledgerVoucher`: `source_ref_type` set or `source = ap` → `GL_JV_IMMUTABLE`; void the source document instead) | `jv_status == posted` and `reversed_by_jv_id` null; not a subledger voucher (same refusal); `gl_setting.reversal_prefix_id` set and active; target period of `jv_date` open (or `allow_post_to_closed_period`) |
| Period used | the one it was posted into (`gl_period_id`), not `jv_date` re-resolved | `jv_date` supplied by the caller |
| Ledger effect | negated deltas applied to `tb_gl_balance` | original stays; a mirror voucher (`source = reversal`, debit↔credit swapped, `reversal_of_jv_id`) is created via `createInternal` and posted through `post()` when `can_post`, else left as `draft` |
| Header result | `jv_status = void`, `void_at/by/reason`; `total_*` unchanged | original gets `reversed_by_jv_id` after the post succeeds; partial unique `gljvheader_reversed_by_u` blocks a second reversal (→ `GL_JV_IMMUTABLE`) |

### 3.5 Year-end (`closeYear :1098`, `assertYearClosable :1142`, `reopenYear :1491`)

Preconditions: all 12 regular `tb_gl_period` rows of the year exist and are `closed`/`locked`, period 13 is `open`, no voucher of the year is in `draft`/`in_review`/`scheduled` (`GL_YEAR_CLOSE_PENDING_JV`), period 1 of year+1 exists, `gl_setting.retained_earnings_account_id` and `auto_jv_prefix_id` set. Then: build a closing voucher (`source = closing`, dated at period 13's instant, one retained-earnings line **per cost center**), post it through `post()`, carry asset/liability/equity closings into period 1 of year+1, lock every period. Runs as three consecutive transactions, not one (`:683-688`, deliberate deviation from the spec). `reopenYear` withdraws the carried openings and is refused once the next year has activity.

### 3.6 The DB guard

Migration `20260914030000_gl_core_jv_ledger:151-231` installs `gl_jv_posted_guard` (`BEFORE UPDATE/DELETE` on `tb_gl_jv_header` and `tb_gl_jv_detail`; body re-created with an explicit `search_path` in `20260915010000_fix_gl_jv_guard_search_path`). Once a header is `posted` or `void`: hard delete raises `GL_JV_IMMUTABLE`; the only status transition allowed is `posted → void`; `deleted_at` is in the compared column set so **soft-delete is impossible**; only `reverse_at`, `reversed_by_jv_id`, `void_*`, `updated_*`, `doc_version`, `info`, `note` (header) and `updated_*`/`doc_version`/`info`/`note`/denormalised names (detail) may change. Prisma cannot see triggers — a tenant schema created from `schema.prisma` alone will lack it (schema comment `:4738-4740`).

## 4. JV status lifecycle

`enum_jv_status` (schema `:136`; `in_review`, `scheduled`, `void` added by `20260914030000_gl_core_jv_ledger:23-25`). Reworked 2026-11-25 (BE PR #1116, FE PR #737): drafts hold a **`DRAFT-NNNNNNNN` number** and only receive their real `<prefix>-<jv_no>` when they leave draft (submit into review, or post); `reject` now voids the whole voucher instead of returning it to draft; a new `review` action sends a voucher back to an earlier workflow stage; and a submit whose workflow has **no approval stage posts immediately** instead of getting stuck `in_review` on a terminal stage nobody can act on:

```
                 submit (workflow with approval stages; DRAFT- no → real no)   final approve, post_at empty/past
  draft ───────────────────────────────► in_review ─────────────────────────────────► posted
    ▲  ▲     submit (no matching gl_jv workflow, or one without an approval stage) ──► posted
    │  │                                        final approve, post_at future
    │  │                                   in_review ───────────────────────► scheduled
    │  └──── review = send back: to the create stage → draft (keeps its real number),
    │        │       to an approval stage → stays in_review there
    │  └──── reject (in_review → void — the whole voucher; reason required)
    │  └──── void-draft (draft holding a real number → void; `POST :id/void-draft`)
    │  └──── unschedule (scheduled → draft; must be re-reviewed)
    │  └──── run-due: scheduled voucher that no longer validates → draft (+ tb_activity row)
    │                                                        run-due / post: post_at ≤ now
    │                                                    scheduled ───────────────► posted
    │
    └─ delete: draft only, and only while it still holds its `DRAFT-` number
              (soft-delete header + details, drop tb_gl_jv_template_run row)

  posted ── void (reason) ──► void                      (terminal; ledger backed out)
  posted ── reverse(jv_date) ─► posted + new voucher {source: reversal, reversal_of_jv_id}
  posted ── is_auto_reverse ─► reverse fired by run-due at reverse_at (default: first day of next period)
```

| Transition | Code | Guard |
|---|---|---|
| create → `draft` (`DRAFT-` number) | `GlJvService.create` `:396` → `createInternal` `:216` | prefix active; lines validated; the counter key `gl_jv_running_no` issues the `DRAFT-` number |
| `draft` → `in_review` / `posted` | `submit` `:614` | lines re-validated incl. dimension rules; `resolveJvWorkflowId` (`workflow/gl-jv-workflow-scope.ts`) picks the active `gl_jv` workflow whose `jv_scope` (prefix_ids × sources) covers the voucher's `(prefix_id, source)` — **narrowest tier wins** (tier 1 = prefix+source, 4 = catch-all); **none matches → posts immediately on the caller's session**; workflow exists but has no approval stage → `postCompletedOnSubmit` posts at once, keeping the workflow record; otherwise `ensureRealJvNo` issues the real number in the same transaction that enters review |
| `in_review` → `in_review` / `posted` / `scheduled` | `approve` `:799` | `WorkflowOrchestratorService.buildApproveWorkflow` decides `isFinalApproval`; final → `GlPostingService.post(id, post_at)`; permission via a shared helper, `allowed_actions` returned to the FE |
| `in_review` → earlier stage | `review` `:975` | destination must be an earlier stage; create stage → `draft` keeping the real number, approval stage → stays `in_review` |
| `in_review` → `void` | `reject` `:899` | reason required (`GL_JV_VOID_REASON_REQUIRED`); voids the whole voucher — not back to draft |
| `draft` (real number) → `void` | `voidDraft` `:1091` | a sent-back or unscheduled draft that already got its real number is voided, not deleted; `POST :id/void-draft` |
| `scheduled` → `draft` | `unschedule` `:1235` | back to draft, not to review — the approval was for a posting that never happened |
| `draft` update / delete | `update` `:422`, `delete` `:565` | refused for `posted`/`void` (update); delete only while the draft still holds its `DRAFT-` number |

## 5. The `gl_jv` workflow

- `enum_workflow_type` += `gl_jv` (`20260914030000_gl_core_jv_ledger:26`; schema `:249`, followed by `ap_invoice`, `ap_payment`, `ar_invoice` and, since 2026-11-24, `ar_receipt`; since 2026-12-03 also `asset_register`, `asset_disposal`). `workflows.service.ts` maps it to `tb_gl_jv_header` and adds it to the pending-document lookups (with `department = null`, since a JV has no department).
- **Scope, hierarchical (2026-11-25, BE PR #1116):** a `gl_jv` workflow's `data.jv_scope` names `prefix_ids` and `sources` (empty = any). A voucher is routed by its `(prefix_id, source)` key — a `reversal` uses the prefix of the voucher it reverses — and the **narrowest scope wins** (tier 1 = prefix + source, 2 = prefix only, 3 = source only, 4 = catch-all; ties: oldest). Two same-tier overlapping scopes conflict at workflow save. System sources (`ap`, `ar`, `inventory`, `asset`, `interface`) never go through a workflow at all (`JV_WORKFLOW_SOURCES`, `workflow/gl-jv-workflow-scope.ts`), so only manual and template-run vouchers are routed.
- Stage roles: `workflow-stage-role.helper.ts:44` — `gl_jv: [create, approve]`. The seeds ship no `gl_jv` workflow (the helper's header `:12-15` still says so), but a tenant can configure one — the e2e TEST BU runs `Create Request -> Accounting Approval -> Completed` covering manual sources (`810-journal-voucher.spec.ts`). A workflow with **no approval stage** posts on submit (§ 4).
- Routing: `gl-jv/workflow/gl-jv-workflow.mapper.ts` builds the `WorkflowDocument` with `requestor_id = created_by_id`, `department = null`, `navigation_request_data.total_amount = total_debit` (amount-based stage routing works; department-based does not apply). Approvals use a shared maker-checker helper and the response carries `allowed_actions`; a BU can let the creator approve their own JV via a default-setting switch (FE PR #737).
- Gateway `api/:bu_code/gl-jv` (`gl-jv.controller.ts`): draft CRUD (`:138` list, `:90` get, `:184` create, `:222` patch, `:266` delete) carries no `@Permission`; the workflow routes `submit` (`:308`), `approve` (`:352`), `reject` (`:404`), `review` (`:456`), `unschedule` (`:607`) are gated by the workflow engine per stage and return `allowed_actions`; `void-draft` (`:554`) alone carries a static `@Permission({ 'accounting.gl': ['void'] })`; `previous-stages` (`:506`) feeds the send-back dialog; `run-due` (`:656`) is the "Run due jobs" button. Licence feature `accounting.gl` must be on the BU.
- Bruno: `_uncategorized/gl-jv/` — `GET-list`, `GET-by-id`, `POST-create`, `PATCH-update`, `DELETE-remove`, `POST-submit`, `POST-approve`, `POST-reject`, `POST-unschedule`, `POST-run-due-gl-jv-gl-jv` (UI button route), `POST-run-due-gl-jv-gl` (internal bridge).

## 6. The `gl_run_due` cron

| | Value | Source |
|---|---|---|
| Job type | `gl_run_due` | `micro-cronjobs/internal/executor/executor.go:86` |
| Job config | `{ "bu_codes": [...], "user_id": "<uuid v4>" }` — `user_id` is the actor stamped on every voucher the run posts/reverses because the system has no service user | `internal/model/cronjob.go:141-149` |
| What it calls | `POST {GATEWAY_URL}/api/internal/gl/run-due`, header `x-internal-token: {INTERNAL_JOB_TOKEN}`, body `{ bu_code, user_id }`, **once per BU, sequentially** | `gl_run_due.go:55-87` |
| Timeout | HTTP client 120 s **per BU**; the scheduler wraps the whole job in `timeout_seconds` (default 300) → operators size `timeout_seconds ≥ len(bu_codes) × 120` | `gl_run_due.go:37-41`, `README.md:254` |
| Failure semantics | one BU failing does not stop the others; failures are joined and the job is recorded failed. Per-voucher failures inside a BU are logged as warnings, not job failures | `gl_run_due.go:77-86`, `:122-128` |
| Gateway side | `GlJvInternalController` `api/internal/gl/run-due` (`gl-jv-internal.controller.ts:24-39`), excluded from Swagger, guarded by `InternalJobGuard` (`auth/guards/internal-job.guard.ts:41`): fail-closed unless `INTERNAL_JOB_API_ENABLED` and `INTERNAL_JOB_TOKEN` are set and the header matches (constant-time compare). Body schema `GlJvRunDueInternalSchema` (`common/dto/gl-jv/gl-jv-run-due-internal.dto.ts:8-23`): `bu_code`, `user_id` (uuid v4), optional `now` (acceptance runs only; logged at warn level) | |
| Same work, human door | `POST api/:bu_code/gl-jv/run-due` (`gl-jv.controller.ts:656`, the "Run due jobs" button; no static permission) | |
| Service | both call `GlJvService.runDue` (gateway `gl-jv.service.ts:275`) → RPC `gl-posting.run-due` → `GlPostingService.runDueJobs(now)` (`:1646`) | |

What one run does (`runDueJobs :1646`):

```
posted   = runDueSchedules(now):      for each tb_gl_jv_header {jv_status: scheduled, post_at ≤ now} order by post_at
                                        post(id) ; on error → releaseToDraft(id, reason)   -- :1748, tb_activity row entity_type 'gl_jv'
reversed = runDueAutoReversals(now):  for each {jv_status: posted, is_auto_reverse, reverse_at ≤ now, reversed_by_jv_id null}
                                        period = resolvePeriod(reverse_at) ; not open → skipped++ (not failed)
                                        reverse(id, reverse_at, can_post = true) ; on error → failed[]
return { posted, reversed, skipped, failed: [{ id, reason }] }
```

**It does not generate JV templates.** `grep -rn -i "generate-all-due\|generateAllDue\|jv-template" micro-cronjobs --include='*.go'` → 0 hits. Template generation is § 7 and has no scheduled caller anywhere.

## 7. JV template generation (`generate` / `generate-all-due`)

Documented here only because the landing page names the endpoints and the Bruno sample responses are misleading placeholders.

| Request | Route / permission | Body | Real response (`gl-jv-template.service.ts`) |
|---|---|---|---|
| `_uncategorized/gl-jv-templates/POST-generate-gl-jv-templates.bru` | `POST api/:bu_code/gl-jv-templates/:gl_jv_template_id/generate` (`gl-jv-templates.controller.ts:377`), `accounting.gl.jv_template:generate` | `{ "gl_period_id": "<uuid>" }` | `{ jv_id, jv_no, gl_period_id, amount_total }` (`:808`) |
| `_uncategorized/gl-jv-templates/POST-generate-all-due-gl-jv-templates.bru` | `POST api/:bu_code/gl-jv-templates/generate-all-due` (`:335`), same permission | `{ "gl_period_id": "<uuid>" }` | `{ generated: [{template_id, jv_id, jv_no}], skipped: [{template_id, reason: already_run \| not_due}], failed: [{template_id, code}] }` (`:855-885`) |

Rules (`generate :697`, `generateAllDue :823`): the target `tb_gl_period` must be `open` and `period_no ≤ 12`; the template must be active and its `from`–`to` range must cover the period (`GL_JV_TEMPLATE_PERIOD_OUT_OF_RANGE`); `recurring` templates are due only when `periodIndex(from, target) % frequency_months == 0` (`gl-jv-template.generate.logic.ts:68-86`, else `GL_JV_TEMPLATE_NOT_DUE`); `amortize` templates require every period of the range to exist (`GL_JV_TEMPLATE_PERIODS_INCOMPLETE`). The generated voucher is a **`draft`** created through `GlJvService.createInternal` with `source = enum_gl_jv_source[template_type]`, `template_id`, `jv_date = period.start_at`; the same transaction inserts `tb_gl_jv_template_run` whose unique (`template_id`, `gl_period_id`) makes a second generation for the period a 409 `GL_JV_TEMPLATE_ALREADY_RUN`. Deleting the draft removes the run row so the period can be generated again. `generateAllDue` runs one transaction per template and never stops at the first failure.

## 8. `tb_gl_period` vs `tb_inventory_period`

They are two independent calendars. Nothing joins them.

| | `tb_gl_period` (schema `:3266`) | `tb_inventory_period` (schema `:1348`; renamed from `tb_period` by `20260916141000_rename_tb_period_to_tb_inventory_period`) |
|---|---|---|
| Owner | `gl/gl-period/` — `GlPeriodService` | `inventory/inventory-period/`, `inventory/period-end/` |
| Rows per year | 13 (`createYear :70` from `gl_setting.fiscal_year_start_month`; period 13 has `start_at = end_at = end_at` of period 12) | 12 (`period` `YYMM`, `fiscal_year`, `fiscal_month` 1–12) |
| Status enum | `enum_gl_period_status { open, closed, locked }` | `enum_period_status { open, closed, locked }` |
| Close rule | `close :110` — previous period must not be `open` (`GL_PERIOD_SEQUENCE`); `reopen :160` — refused if any period of the year is `locked` or a later period is not `open`; year-end `closeYear` locks all 13 | `POST /api/:bu_code/period-ends` — blocking-document + physical-count gates, writes `close`/`open` inventory transactions and (average BUs) `tb_inventory_period_snapshot` ([inventory/period-end](/en/inventory/inventory/period-end)) |
| Relations | `tb_gl_jv_template_run.gl_period_id`; `tb_gl_jv_header.gl_period_id` (set at post); `tb_gl_balance.gl_period_id` | `tb_inventory_period_snapshot`, `tb_inventory_transaction_cost_layer.at_period`, `tb_physical_count_period`, `tb_inventory_period_comment` |
| Cross-reference | none — no FK, no service call, no shared config key (`grep -rln "tb_gl_period\|gl_period_id" apps/micro-business/src apps/backend-gateway/src | grep -v "/gl/\|/gl-\|config_gl"` → 0 files) | none |
| Gateway route | `api/config/:bu_code/gl-periods` (`config_gl-periods.controller.ts:49`; Keycloak + `AppIdGuard`, no `@Permission`) | `api/:bu_code/inventory-periods`, `api/:bu_code/period-ends` (`period-end.controller.ts:72-280`) |

Consequence for testers: closing the inventory period does **not** close, lock or validate anything in the GL, and vice-versa; a voucher can be posted into a GL period whose matching inventory month is already closed, and inventory can keep moving in a month whose GL period is `locked`.

## 9. Edge Cases

| # | Scenario | Expected today | Source |
|---|---|---|---|
| 1 | Tester looks for a JV after committing a GRN / stock-out / credit note | `ap_auto_from_grn` on + `post_type = ap` GRN → a posted `grn_auto` voucher exists **right after the commit returns** (raised by the separate post-to-AP step, not inside the commit; also right after **save** under average costing); if that step failed there is none, the response says `ap_post.failed` and the GRN shows a Retry banner; switch off (or cash/consignment GRN) → none until post-to-AP is called. Stock-out / credit note still never produce one | § 2, § 2.5, [AP Invoice from GRN](/en/inventory/general-ledger/ap-invoice-from-grn) |
| 2 | Inventory period-end close on a BU whose GL periods are all `locked` | Close succeeds; GL untouched | § 8 |
| 3 | `POST gl-posting/:id/post` with `post_at` in the future | Header becomes `scheduled`, `tb_gl_balance` untouched; run-due posts it later | `writePosting` (`gl-posting.service.ts:556`) |
| 4 | Scheduled voucher whose account was deactivated before `post_at` | Run-due returns it to `draft` and writes a `tb_activity` row (`entity_type = gl_jv`, `action = other`) | `runDueSchedules :1663`, `releaseToDraft :1748` |
| 5 | Auto-reversal due but the next period is not `open` | Counted in `skipped`, retried on the next run; not an error | `runDueAutoReversals :1695` |
| 6 | Void a voucher that was already reversed | `GL_JV_IMMUTABLE` | `voidJv :663` |
| 7 | Reverse a voucher twice (race) | Second loses on `gljvheader_reversed_by_u` → `GL_JV_IMMUTABLE` | comment at the header of `reverse :791` |
| 8 | Post into a `closed` period | `GL_PERIOD_NOT_OPEN` unless `gl_setting.allow_post_to_closed_period = true` | `postInTx :423` |
| 9 | Regular-dated voucher on the last instant of period 12 | Resolves to period 12; period 13 is reachable only with `is_adjustment = true` | `resolvePeriod :247` |
| 10 | Submit a draft on a BU with no matching `gl_jv` workflow — or with one that has no approval stage | Posted immediately on the submitter's session — no review, no stuck `in_review` at a terminal stage | `submit :614`, `postCompletedOnSubmit :743` |
| 11 | Delete a draft that was sent back / unscheduled and already holds a real number | Refused (`GL_JV_NUMBERED_DRAFT_NOT_DELETABLE`); void it via `POST :id/void-draft` instead | `delete :581`, `voidDraft :1091` |
| 12 | `UPDATE tb_gl_jv_header SET deleted_at = now()` on a posted voucher (raw SQL) | Trigger raises `GL_JV_IMMUTABLE` | `20260914030000…:151-231` |
| 13 | New tenant schema created from `schema.prisma` without running the migrations | `gl_jv_posted_guard` is missing; posted vouchers are mutable | schema comment above `tb_gl_jv_header :4880` |
| 14 | `gl_run_due` job with 3 BUs and default `timeout_seconds = 300` | Third BU may be cut off by the job context (120 s × 3 > 300) | `gl_run_due.go:37-41` |
| 15 | `POST /api/internal/gl/run-due` with the right token but `INTERNAL_JOB_API_ENABLED` unset | 403 "Internal job API is disabled" (same message for every failure path) | `internal-job.guard.ts:41-57` |
| 16 | `generate-all-due` for period 13 or a `closed` period | Whole call fails `GL_PERIOD_NOT_OPEN` (not a 200 with everything in `failed`) | `gl-jv-template.service.ts:839` |
| 17 | Two concurrent postings into the same fiscal year | Serialised by `pg_advisory_xact_lock('gl-balance:<bu>:<year>')` taken before any read | `lockFiscalYear :211`, `gl-balance.logic.ts` |
| 18 | Void or reverse an AP-generated voucher from the GL screen / `gl-posting` route | `GL_JV_IMMUTABLE`; void the AP invoice (its void reverses the voucher through the facade) | `isSubledgerVoucher :79`, `voidJv :663`, `reverse :791` |
| 19 | Approve an AP invoice while the GL period, or only its AP module period, is closed | `GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN` (409); the approval itself rolls back | [AP Invoice from GRN](/en/inventory/general-ledger/ap-invoice-from-grn) § 3 |
| 20 | Subledger voucher already written as `draft` when a later check fails | The caller must `abortWith(result)` or the draft is committed as an orphan | `tx-abort.ts`, facade doc comment |
| 21 | GRN commit with `ap_auto_from_grn` on while the GL period of `grn_date`, or only its AP module period, is closed | The whole GRN commit fails (`GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN` aborted through the AP raise) — stock, GRN status and voucher roll back together | `good-received-note.logic.ts:234`, `createAndPostFromGrnInTx` |
| 22 | Two concurrent submits of the same draft | Serialised by the voucher numbering lock (`lockJvNumbering`); the loser re-reads and gets `GL_JV_IMMUTABLE` | `submit :687`, `ensureRealJvNo` (2026-11-25) |

## 10. Recommendations

1. **Write GRN test scenarios against the switch, not against "no posting".** The § 2.1 greps lit up in 2026-11: on a BU with `ap_auto_from_grn`, GRN commit is followed by a separate post-to-AP step that posts a `grn_auto` voucher (assert `Dr inventory / Dr input VAT / Cr AP`; a closed GL / AP period makes the AP step fail **without** undoing the commit — assert `ap_post.failed`, `ap_post_pending` and the retry; re-issue after a header edit — see [AP Invoice from GRN](/en/inventory/general-ledger/ap-invoice-from-grn) and e2e `805-ap-from-grn.spec.ts`). Everything else (CN, SR, adjustments, counts, period-end) still never posts; a caller with `source = inventory` has not appeared.
2. **When inventory posting is built**, it should go through the subledger facade (`postFromSource`, § 2.3) inside the caller's transaction so the document and voucher commit together — not write `tb_gl_balance` directly (§ 3, single-writer rule). The planned resolution of `tb_inventory_period` → `tb_gl_period` (12 vs 13 periods, different `start_at` if `fiscal_year_start_month ≠ 1`) will need an explicit mapping; none exists.
3. **Ops:** size `timeout_seconds` on the `gl_run_due` cron row to `len(bu_codes) × 120` and set `INTERNAL_JOB_API_ENABLED` / `INTERNAL_JOB_TOKEN` on the gateway, or the job fails closed with a 403 on every BU.
4. **Tenant provisioning:** after creating a new BU schema, verify `gl_jv_posted_guard_header` / `_detail` triggers exist (`SELECT tgname FROM pg_trigger WHERE tgname LIKE 'gl_jv_posted_guard%'`) — Prisma will not create them.
5. **Docs hygiene:** treat every GL claim in `../carmen/docs` (§ 2.2) and in the e2e persona doc `tx-09-end-period-close.md` as aspirational; the coordinator's drift log for 2026-09-22 carries the list.

## 11. References

- **Backend (micro-business):** `../carmen-turborepo-backend/apps/micro-business/src/gl/gl-posting/` (`gl-posting.service.ts`, `gl-balance.logic.ts`, `gl-posting.controller.ts`), `gl/gl-jv/` (`gl-jv.service.ts`, `gl-jv.validation.ts`, `gl-jv.logic.ts`, `gl-jv.running-code.ts`, `workflow/gl-jv-workflow.mapper.ts`), `gl/gl-jv-template/` (`gl-jv-template.service.ts`, `gl-jv-template.generate.logic.ts`, `gl-jv-template.validation.ts`), `gl/gl-period/gl-period.service.ts`, `gl/gl-balance/gl-balance.service.ts`, `gl/gl-subledger-posting/` (facade, `tx-abort.ts`), `gl/gl-dimension/`; `master/workflows/workflows.service.ts`, `master/workflows/workflow-stage-role.helper.ts`; `inventory/period-end/period-end.close-transaction.helper.ts` (the inventory side that does not call the GL).
- **Backend (gateway):** `apps/backend-gateway/src/application/gl-posting/gl-posting.controller.ts`, `application/gl-jv/gl-jv.controller.ts`, `application/gl-jv/gl-jv-internal.controller.ts`, `application/gl-jv-templates/gl-jv-templates.controller.ts`, `auth/guards/internal-job.guard.ts`, `common/dto/gl-jv/gl-jv-run-due-internal.dto.ts`, `libs/config.env.ts:227-228,419-420`; `packages/rpc-contract/src/contracts/gl-posting.ts`.
- **Prisma:** `packages/prisma-shared-schema-tenant/prisma/schema.prisma` (`enum_jv_status :136`, `enum_workflow_type :245`, `tb_inventory_period :1328`, `enum_gl_period_status :3009`, `tb_gl_period :3250`, `tb_gl_jv_detail :4638`, `tb_gl_balance :4694`, `tb_gl_jv_template_run :4847`, `enum_gl_jv_source :4863`, `tb_gl_jv_header :4880`); migrations `20260914030000_gl_core_jv_ledger`, `20260915010000_fix_gl_jv_guard_search_path`, `20260915043038_gl_core_budget_template`, `20260916141000_rename_tb_period_to_tb_inventory_period`.
- **Permissions / licence:** `packages/prisma-shared-schema-backstage/prisma/permission.route-map.ts:57-61,389-397`, `seed.permission.data.ts` (`accounting.gl*` blocks from ~`:1666`), `seed.license-feature.data.ts:60,100,108`.
- **Cron:** `../micro-cronjobs/internal/executor/gl_run_due.go`, `internal/executor/executor.go:86`, `internal/model/cronjob.go:141-149`, `README.md:254`.
- **API contracts:** `../carmen-turborepo-backend-bruno/collections/carmen-inventory/_uncategorized/{gl-posting,gl-jv,gl-jv-templates}/*.bru`.
- **Frontend / E2E:** JV form at `/general-ledger/journal-voucher` (real API), JV template pages and settings — see [General Ledger](/en/inventory/general-ledger) § 4; `../carmen-frontend-e2e/tests/810-journal-voucher.spec.ts` (lifecycle, reverse, subledger immutability), `811-jv-template.spec.ts`, `820-accounting-settings.spec.ts`.
- **Related wiki pages:** [inventory/period-end](/en/inventory/inventory/period-end), [system-config/period](/en/inventory/system-config/period), [costing](/en/inventory/costing) § 1 (the earlier "no GL posting" finding this page confirms), [system-config/workflow](/en/inventory/system-config/workflow) (`enum_workflow_type`).
