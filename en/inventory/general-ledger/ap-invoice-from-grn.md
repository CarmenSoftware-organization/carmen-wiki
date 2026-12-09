---
title: AP Invoice from GRN
description: AP invoice built from billable GRN lines: the separate idempotent post-to-AP call (run automatically after save / commit / approve / update), matched_qty, the Dr inventory / Dr input VAT / Cr AP voucher, the GRN edit lock, and the separate external Dr/Cr export.
published: true
date: '2026-12-09T12:00:00.000Z'
tags: general-ledger, accounts-payable, grn, inventory, carmen-software
editor: markdown
dateCreated: 2026-10-27T00:00:00.000Z
---

# AP Invoice from GRN

> **At a Glance**
> **Verdict (backend `6979c2c4b`, 2026-12-07; supersedes the 2026-11-27 "inside the commit transaction" model):** AP is now **separate work from receiving**. Save, commit, approve and update of a GRN no longer raise, void or re-issue its AP invoice themselves; they succeed first, and **then** — with `gl_setting.ap_auto_from_grn` on and the GRN in a status AP may bill — the micro-business controller runs **post-to-AP** (`GoodReceivedNoteApLogic.autoPostToAp`) in a transaction of its own. It never throws and never undoes the GRN: the call still answers 200 and carries the outcome as `ap_post` (`skipped` / `done` / `failed`). A failure leaves the GRN flagged (`ap_post_pending` on GET detail) and the GRN page offers a **retry** through **`POST …/good-received-notes/:id/post-to-ap`**, which is idempotent (a second call answers `unchanged`). Post-to-AP raises and posts an invoice (`doc_source = grn_auto`, `source_grn_id`) for whatever received quantity no live invoice matches, and voids unpaid auto invoices whose invoice number / date / credit term no longer match the GRN header; it skips the AP workflow and posts one voucher (`source = ap`, `source_ref_type = ap_invoice`) through the subledger facade &nbsp;·&nbsp; **Which GRN statuses are billable** depends on the BU costing method: `committed` always; **`saved` as well under average costing** (`average`, `average_per_location`), where stock is written at save &nbsp;·&nbsp; **Direction of dependency:** GRN lines are the *source*; the AP invoice records how much of each line it has matched (`tb_ap_invoice_detail_source.matched_qty`) and a GRN that is on a live AP invoice can no longer have its lines edited &nbsp;·&nbsp; **Stock and cost are untouched:** nothing here writes `tb_inventory_transaction*` or a cost layer; the invoice only creates a payable &nbsp;·&nbsp; **UI:** the AP invoice list/detail is real (`/accounts-payable/invoice`, e2e `801`); the GRN screen shows an **AP post failure banner with a Retry button** (`ap_post_pending`), a toast when an automatic post fails, and on the Journal Voucher tab the linked invoices and the products that have no inventory account &nbsp;·&nbsp; **Permission:** `accounting.ap` (licence feature); `void` and `submit` carry static `@Permission` entries on the AP controller; a `grn_auto` invoice is locked from the AP side (`AP_INVOICE_IMMUTABLE`)

## 1. Scope

This page documents the accounts-payable feature **only where it consumes a GRN** and where the GRN side reacts. AP payment vouchers, withholding tax settlement, AR invoices/receipts, the AP/AR dashboards and the aged-payables views are accounting features with no inventory touch-point; they get a summary row on the [General Ledger](/en/inventory/general-ledger) landing and are otherwise left to the source (`apps/micro-business/src/ap/ap-payment/`, `.../ar/`).

## 2. The inventory-facing flow

```
GRN save (average costing) / commit / approve / update   -- its own transaction, committed first
        |
        v  (switch gl_setting.ap_auto_from_grn on, GRN status billable for this BU's costing)
  autoPostToAp  -> postToAp in a NEW transaction, GRN row locked FOR UPDATE
     plan from the CURRENT state (planGrnApSync), not from a request flag:
       post_type is not ap  -> void every live auto invoice, raise none
       post_type = ap       -> void auto invoices whose vendor invoice no. / invoice date /
                               credit-term days no longer match the header,
                               then raise + post for received_qty not on any live invoice
     raise = AP invoice (doc_type = invoice, doc_source = grn_auto, source_grn_id)
       one line per GRN item with received - matched > 0
       Dr account = inventory account mapping (product, then item group)
       Cr account = vendor.ap_chart_of_accounts_id, else gl_setting.ap_control_account_id
       no AP workflow - posted immediately
        |
        v  voucher Dr inventory + Dr input VAT / Cr AP, tax record, GRN lines locked
        result: ap_post = skipped | done (action, created) | failed (app_code, params, message)
                the GRN operation itself still answers 200

Retry / catch-up (also for a GRN received before the switch was on):
  POST good-received-notes/:id/post-to-ap
     same call as above; action = created | reissued | voided | unchanged
     nothing left to do -> 200 "unchanged", no document is created twice
     any AP error rolls the whole call back, so a half-done call can simply be repeated
     refused 422 when the switch is off (AP_AUTO_FROM_GRN_SETUP_INCOMPLETE) or the GRN is not
     in a billable status (GRN_NOT_AP_POSTABLE); 404 GRN_NOT_FOUND
```

Skipped without trace: switch off, or the status is not billable (a `draft`, or a `saved` GRN under FIFO). Because AP no longer runs inside the receipt's transaction, a missing inventory account mapping or a closed AP period **no longer rolls the receipt back** — the GRN stays committed and the failure is reported as `ap_post.failed` (and by `ap_post_pending`). Failures without a catalog code of their own come back as `GRN_AP_AUTO_POST_FAILED` (HTTP 500 in the catalog, but delivered inside a 200 response); the gateway renders `ap_post.message` in the request language (`localizeGrnApPost`).

### 2.1 Routes (gateway `application/ap-invoice/ap-invoice.controller.ts` and `application/good-received-note-ap/`)

| Route | Line | What it does |
|---|---|---|
| `POST api/:bu_code/good-received-notes/:grn_id/post-to-ap` | `good-received-note-ap.controller.ts:63` | **Post (or re-post) the GRN to AP, repeatable** — brings AP in line with the GRN's current state in one transaction under a row lock; HTTP 200 `{ id, grn_no, action, created, voided[], ap_invoices[] }` (`action` = `created` / `reissued` / `voided` / `unchanged`); guard `goodReceivedNote.postToAp`, no static `@Permission` (the FE button is shown to holders of `procurement.goods_received_note.commit`) |
| `POST api/:bu_code/good-received-notes/:grn_id/ap-invoice` | `:119` | **Deprecated alias** of the call above (kept so older clients work), HTTP 201, guard `goodReceivedNote.createApInvoice`; the frontend no longer calls it |
| `GET` / `GET :id` / `GET :id/previous-stages` / `GET :id/reference-candidates` | `:89` / `:134` / `:181` / `:228` | List, detail, workflow stages for the send-back dialog, and the CN/DN/deposit documents this invoice may net against |
| `POST` / `PUT :id` / `DELETE :id` | `:275` / `:314` / `:358` | Manual create (`doc_type` `invoice`, `debit_note`, `credit_note`, `deposit`); update and delete are draft-only; edits to a `grn_auto` invoice are refused (`AP_INVOICE_IMMUTABLE`) |
| `POST :id/submit` | `:401` | `@Permission({ 'accounting.ap': ['view'] })` — a caller with no module access cannot post a draft |
| `POST :id/approve` / `review` / `reject` | `:449` / `:495` / `:543` | Workflow actions (`enum_workflow_type.ap_invoice`; `review` = send back, `reject` = void); no static `@Permission` |
| `POST :id/void` | `:594` | Void a draft or reverse a posted invoice; static `@Permission({ 'accounting.ap': ['void'] })` |

The AP controller carries `KeycloakGuard` + `PermissionGuard`; routes without their own `@Permission` pass the guard (`ap-invoice.controller.ts:54-66`) — `void` and `submit` are the permission-gated exceptions. The RPC methods `grnCandidates` / `createFromGrn` still exist in `micro-business` but the gateway exposes no route for them (the contract marks both `restTodo`): the old multi-item draft picker was replaced by the per-GRN route above.

### 2.2 Rules enforced when pulling GRN lines

| Rule | Error (`packages/error-catalog`) | Where |
|---|---|---|
| GRN is in a **billable status** — `committed`, plus `saved` under average costing (`getApBillableGrnStatuses(calculation_method)`: `average`, `average_per_location` → `saved` + `committed`; `fifo` and an unknown method → `committed`) — not deleted, `post_type = ap` (so `cash` and `consignment` GRNs cannot be invoiced) | `AP_GRN_NOT_COMMITTED` (422, message now says saved counts under average costing); `GRN_NOT_AP_POSTABLE` on post-to-AP | `checkGrnItems` (`ap-invoice.service.ts`), post-to-AP gate, the create-from-GRN candidate list, the writer's line-source check and the GRN-source check at AP post — all read the one map |
| All items share one vendor and one currency | `AP_VENDOR_CURRENCY_MISMATCH` (422) | same |
| `remaining = received_qty - Σ matched_qty` of live lines on other non-void documents must be > 0 | `AP_GRN_OVER_MATCHED` (422) | `grnLines :774`; re-checked at submit/post with row locks (`checkGrnSources`, `ap-invoice.posting.ts:171`) |
| Product has an `inventory` account mapping (`tb_product_account_code_mapping`, product first, then item group) | `AP_INVOICE_LINE_INVALID` ("no inventory account mapping for product ...") | `resolveProductAccount` |
| Vendor invoice number unique per vendor among live, non-void documents; on auto invoices the number is taken from the GRN (`resolveGrnVendorInvoiceNo`) | `AP_VENDOR_INVOICE_NO_DUPLICATE` (409) | partial index `apinvoice_vendor_invoice_no_u` |
| GL period of `doc_date` is open **and** (since 2026-12-01, BE `ba0e73b75` / `b8183291b` / `3ff9f02a3`) that period's **AP module period** is open — a `tb_gl_period_module` row with `module = ap`, `status = open`. Only regular periods 1–12 have module rows; the lookup ignores period 13 | `GL_PERIOD_NOT_OPEN` (GL period missing, closed or locked); `AP_PERIOD_NOT_OPEN` (409, AP module period closed or missing) | both are checked at **submit** (`ap-invoice.service.ts:937`, no lock) and again inside the **post** transaction with the GL period row locked `FOR UPDATE` (`resolvePostingPeriodState`, `gl/gl-period/gl-period-module.ts`; `ap-invoice.posting.ts:413`) |
| (`grn_auto` only) AP total equals the GRN items' total | `grnTotalViolation` | skipped when an item was already matched — the remainder no longer lines up with the GRN's own figures (`ap-invoice.service.ts`, `createAndPostFromGrnInTx`) |
| (`grn_auto` only) not editable / voidable from the AP side | `AP_INVOICE_IMMUTABLE` | `ap-invoice.service.ts:172` (update guard), `:454` (void guard) |

Each invoice line stores its sources in `tb_ap_invoice_detail_source` (`good_received_note_id`, `grn_no`, `good_received_note_detail_item_id`, `matched_qty`, `grn_unit_price`, `matched_amount`, `variance_amount`). `variance_amount = line net - round2(matched_qty x grn_unit_price)`, i.e. the invoice-versus-receipt price difference (`ap-invoice.writer.ts`). The unit price on a from-GRN line starts as the GRN `received_price`, and the VAT profile as the GRN item's `tax_profile_id`.

## 3. The voucher it posts

On the final approval, on `submit` when the BU has no AP workflow — and immediately, inside post-to-AP's own transaction, for a `grn_auto` invoice — `ApInvoicePosting.postInTx` (`ap-invoice.posting.ts:280`) builds the lines with `buildInvoiceJvLines` (`ap-invoice.logic.ts:423`) and hands them to `GlSubledgerPostingService.postFromSource` in the **same transaction** as the status change:

| Line | Account | Amount (base currency) |
|---|---|---|
| Dr | line `dr_chart_of_accounts_id` (the inventory account from the mapping) | `base_net_amount` |
| Dr | line `vat_chart_of_accounts_id`, else `gl_setting.input_vat_account_id` | `base_vat_amount` |
| Cr | line `cr_chart_of_accounts_id` (vendor AP account or `ap_control_account_id`) | `base_total_amount` |

A credit note flips every side; a deposit debits `advance_deposit_account_id` instead and carries no VAT. A zero amount line is skipped. The voucher is idempotent per (`source`, `source_ref_type`, `source_ref_id`) - a unique index `gljvheader_source_ref_u` - and its default prefix is `gl_setting.ap_jv_prefix_id`, then `auto_jv_prefix_id`. If the period is closed or a setting key is missing (`GL_SETTING_ACCOUNT_MISSING`), the whole approval rolls back and can be retried.

Side effects at post: a `tb_ap_invoice_tax` record is created (`tax_status = pending`, `expiry_claim_date = invoice_date + 6 months`; a credit note stores negative amounts; no VAT on any line deletes the record), and references (credit note / deposit netting) are applied.

**What it does not do:** it does not post a *Dr inventory / Cr GR-IR* at receiving time, does not compare the invoice price with the cost layer, and does not change `tb_inventory_transaction_cost_layer` - so a price variance (`variance_amount`) never revalues stock. The inventory asset is debited at **invoice** price, not at the GRN cost.

## 4. What the GRN side does in response

| Behaviour | Source |
|---|---|
| `GET good-received-note/:id` returns `ap_invoices` (live, not void, not deleted — each `{ id, doc_no, doc_status, doc_source, gl_jv_id, gl_jv_no, void_gl_jv_id, has_live_payment }`), `ap_invoices_voided` (the GRN's voided `grn_auto` invoices, for the Journal Voucher tab), the `ap_auto_from_grn` switch state, and two derived fields (below). The **post-to-AP response** lists `ap_invoices` **without** `void_gl_jv_id` (always null on a live invoice, BE `e01c6e0d5`) | `good-received-note.service.ts`; `good-received-note.ap-link.ts`; `good-received-note-ap.logic.ts` `toPostToApInvoice` |
| **`ap_post_pending`** — switch on and post-to-AP would still write something: a billable GRN with received quantity on no live invoice, or an auto invoice whose number / date / credit term no longer matches the header. Computed from the current state on every read, nothing stored, so it cannot go stale (a failed automatic post, a GRN committed while the switch was off, and a header edited after invoicing all look the same). Drives the FE banner + Retry | `good-received-note-ap.pending.ts` (`isGrnApPostPending`) |
| **`ap_post_unmapped_products`** — the GRN's products with no inventory account AP could debit (product mapping first, else its item group; the code must exist in the chart of accounts), with `item_group_*`. Filled for an AP-type GRN while AP still has to bill it — **before** it reaches a billable status (so the user maps the account before commit) and while `ap_post_pending` — and empty once AP is up to date. It uses the same resolver as AP's own line builder (`resolveInventoryAccountIds`), so the list is exactly the lines post-to-AP would fail on | `good-received-note-ap.unmapped.ts`; `common/account-code/inventory-account.resolver.ts` |
| **Automatic post**: after **save, commit, approve and update** succeed, the micro-business controller runs `autoPostToAp` (never throws) and the response carries `ap_post`; skipped when the switch is off or the status is not billable | `good-received-note.controller.ts`; `good-received-note-ap.logic.ts:autoPostToAp` |
| Committing a `post_type = ap` GRN **no longer** raises the invoice inside the commit transaction; `commit` / `approve` / header `update` no longer void or re-issue auto invoices either — all of that is post-to-AP's job (BE `31812b32e`, `cf18b9ed4`) | `good-received-note.logic.ts`, `.service.ts` |
| Updating a **committed** GRN whose vendor-invoice facts change (`invoice_no`, `invoice_date`, credit-term keys) leaves the stale unpaid auto invoice in place until the automatic post that follows the update (or a manual retry) **voids and re-raises** it; `post_type` ap→other voids them and raises none; other→ap raises for the remainder | `planGrnApSync` (`good-received-note-ap.plan.ts`) |
| Updating a **committed** GRN that is on a *person-made* live AP invoice is refused with `GRN_AP_LINKED_NOT_EDITABLE` (400); on a **paid** auto invoice (any non-void payment, draft included) with `GRN_AP_PAID_NOT_EDITABLE` — before the header-only rule runs | `findApLinkLock` (`good-received-note.ap-link.ts`) |
| **Saved GRN billed by AP (average costing, new 2026-12).** Once a live AP invoice bills a `saved` GRN it is held like a committed one: the same AP lock, and **only header keys may change** (`GRN_AP_LINKED_HEADER_ONLY`, 400 — allowed: `post_type`, credit term, invoice no / date, due date, note, description), because post-to-AP re-issues from the header but never from changed lines; **void and reject are refused** while a live AP invoice bills it (`GRN_AP_LINKED_NOT_VOIDABLE`, 400 — void the AP invoice first). Both checks run again inside the write transaction, after the header write, which holds the row lock post-to-AP takes | `findApBilledSavedEditViolation`, `assertGrnFreeOfApInvoices` |
| A committed GRN with no AP invoice can still change only vendor-invoice facts (`invoice_no`, `invoice_date`, `invoice_f`, `payment_due_date`, credit-term fields, `description`, `note`, `post_type`); anything else is `GRN_COMMITTED_HEADER_ONLY` | `HEADER_EDITABLE_KEYS` |
| The GRN screen disables editing when the GRN is committed and `ap_invoices` is non-empty | `carmen-frontend/routes/procurement/goods-receive-note/grn-header.tsx` (`apLocked`) |
| **Frontend (2026-12)**: a toast warns when the response's `ap_post.status = failed` (with the localized reason); `GrnApPostBanner` (`ap_post_pending`, any tab) offers **Retry** (`POST …/post-to-ap`; success toasts by `action`: voided / up to date / created); the Journal Voucher tab no longer has a "Create AP Invoice" button and instead shows `GrnApUnmappedNotice` — products without an inventory account grouped by item group, each group linking to the category page (`/product-management/category?search=<item group code>`) and a product with no item group linking to the product page | `grn-ap-post-banner.tsx`, `use-grn-form-actions.ts`, `grn-journal-tab.tsx`, `grn-ap-unmapped-notice.tsx` |
| Voiding the AP invoice (draft: deleted/void directly; posted: reversal voucher) frees the matched quantity again - `checkGrnSources` and the lock query ignore `void` documents | `ap-invoice.posting.ts`, `voidPostedInTx` |
| Voiding the GRN itself: a **committed** GRN is not voidable at all (`GRN_COMMITTED_NOT_VOIDABLE` — reversing a committed receipt does not exist yet); a **saved** GRN is voidable only while no live AP invoice bills it (`GRN_AP_LINKED_NOT_VOIDABLE`) | `good-received-note.service.ts` |

See [good-receive-note](/en/inventory/good-receive-note) for the GRN states and `post_type`.

## 5. Voiding

A draft is voided in place (tax record voided). A **posted** invoice is voided by a reversal voucher through the facade (`reverseBySource`), subject to, in order: no live payment voucher (`AP_INVOICE_HAS_PAYMENT`, 409), nothing applied against it by another document (`AP_INVOICE_IS_REFERENCED`, 409), and an open GL period **and** open AP module period for the void date (`GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN`; period row locked, `ap-invoice.posting.ts:908`). A **`grn_auto`** invoice can be voided only from the GRN side (`voidPostedFromGrnInTx`, `ap-invoice.service.ts:341`) — the AP side answers `AP_INVOICE_IMMUTABLE`; post-to-AP voids it when the GRN's header facts have changed (run automatically after the edit, or by retry). The GL screen's own void/reverse refuses the same voucher (`isSubledgerVoucher`, `gl-posting.service.ts:79`): void the **AP invoice**, not the journal voucher.

## 6. External export of the same data (read-only, pull)

Separately from posting, micro-business builds Dr/Cr data **on demand** from inventory documents for an external accounting system. Nothing is written to `tb_gl_jv_*`.

| Endpoint (`apps/backend-gateway/src/external-api/`) | Documents | Shape |
|---|---|---|
| `GET api/ext/v1/ap-invoices` | `GRN`, `CN` (final and voided) | vendor-invoice records, one line per received/returned item, accounts named by role (`debit_*` inventory, `ap_*` payable) plus tax amounts; CN amounts positive (reverse by `doc_type`); input-VAT account is the external system's job |
| `GET api/ext/v1/gl-journals` | `SR`, `SI`, `SO` (final and stock-moving voided) | one balanced Dr/Cr journal per document; documents that move no stock are excluded |

Query: `date_from`, `date_to` (inclusive, at most 366 days), optional `doc_types`, `date_field` (`document` default, or `updated` for incremental sync), `page`, `perpage` (1-200, default 50). Auth is a per-BU API key (`x-client-id` / `x-client-secret`, `BuApiKeyGuard`), not Keycloak; the BU comes from the key. Accounts come from `tb_account_mapping` only (migration `20261014100100_account_mapping`: `mapping_type` `AP` for `grn`/`cn`, `GL` for `adjustment`/`sr_in`/`sr_out`, keyed by location x product item group; see [chart-of-account-mapping](/en/inventory/master-data/chart-of-account-mapping)) - note this is a different table from the `tb_product_account_code_mapping` that the AP-invoice-from-GRN route in § 2 uses; a line whose account cannot be resolved is returned with `unmapped: true` and an `issues` entry rather than failing. Builders: `micro-business/src/inventory/accounting-export/builders/{grn.ap-builder,cn.ap-builder,sr.builder,stock-adjustment.builder}.ts`. A document appears in exactly one of the two endpoints. The GRN builder drops items at a consignment location, treats `cash` as AP, and excludes `consignment` GRNs entirely.

## 7. Edge Cases

| # | Scenario | Expected | Source |
|---|---|---|---|
| 1 | A second AP invoice pulls a GRN item a first (even draft) invoice already matched | `matchedQtyByItem` counts every non-void, non-deleted document, so the raise only invoices the remaining quantity, or `AP_GRN_OVER_MATCHED` when none is left; submit/post re-checks under row locks (`FOR NO KEY UPDATE`, ordered by id) so concurrent submits serialise | `grnLines :774`, `checkGrnSources :171` |
| 2 | GRN item has no inventory account mapping | Post-to-AP refuses and the **receipt is not affected**: the GRN stays committed (or saved), `ap_post.failed` + `ap_post_pending`, and the Journal Voucher tab lists the product (`ap_post_unmapped_products`, also **before** commit). Map the account, then Retry. A manually created invoice can carry an explicit `dr_chart_of_accounts_id` instead | `grnLines`, `resolveInventoryAccountIds`, `findGrnApUnmappedProducts` |
| 3 | GRN is `cash` or `consignment` | Never auto-invoiced; the per-GRN route answers `GRN_NOT_AP_POSTABLE`; the RPC-level `createFromGrn` answers `AP_GRN_NOT_COMMITTED` | `checkGrnItems` |
| 4 | Edit a committed GRN's vendor-invoice facts while a `grn_auto` invoice exists | The PATCH itself succeeds; the automatic post that follows voids the unpaid auto invoice and re-raises it (`action = reissued`). A live payment blocks the void (`AP_INVOICE_HAS_PAYMENT`) — the GRN edit stays saved, `ap_post.failed` is reported and `ap_post_pending` stays true until the payment is dealt with | `planGrnApSync`, `voidPostedFromGrnInTx` |
| 5 | Edit a committed GRN's line after a *person-made* AP invoice (even a draft) pulled it | `GRN_AP_LINKED_NOT_EDITABLE`; void/delete the invoice first | `findActiveApInvoicesForGrn` counts any non-void, non-deleted invoice |
| 6 | Submit or approve while the GL period, or only its AP module period, is closed | `GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN` (409); submit is refused up front, approval rolls back and the invoice stays `in_review` | `ap-invoice.service.ts:937`, `periodError`, `approve` doc comment |
| 7 | Void the GL voucher of an AP invoice from the journal screen | `GL_JV_IMMUTABLE`; void the invoice instead | `isSubledgerVoucher` |
| 8 | Void a posted invoice that has a payment | `AP_INVOICE_HAS_PAYMENT` | `voidPostedInTx` |
| 9 | Invoice price differs from GRN price | Stored as `variance_amount`; stock value unchanged, ledger carries the invoice price | `ap-invoice.writer.ts:567` |
| 10 | GRN commit with `ap_auto_from_grn` on while the GL period is closed, **or the GL period is open but its AP module period is closed** | **The commit succeeds** (stock, GRN status and PO figures are final); the AP post fails with `GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN` (409) and is reported as `ap_post.failed`; the GRN shows the retry banner. Reopen the period and press Retry. *(Before BE `31812b32e` / 2026-12-07 the whole commit aborted instead.)* | `good-received-note-ap.logic.ts` |
| 11 | Call `post-to-ap` twice | Second call finds the AP side already matching → 200 `action = unchanged`, no new document. (Before 2026-12-07 the second call to `…/ap-invoice` was refused with 422 `AP_GRN_OVER_MATCHED`.) | `planGrnApSync`, `createAndPostFromGrnInTx` |
| 12 | Edit or void a `grn_auto` invoice from the AP screens | `AP_INVOICE_IMMUTABLE` — it is changed only through the GRN | `ap-invoice.service.ts:172,454` |
| 13 | Edit a committed GRN's `invoice_no` / `invoice_date` / credit term while the AP module period of the invoice date (or of the void date) is closed | The GRN edit is saved; the void / re-issue fails with `AP_PERIOD_NOT_OPEN` (or `GL_PERIOD_NOT_OPEN`) inside post-to-AP, which rolls back **its own** transaction only — the old auto invoice stays posted, `ap_post_pending` stays true | `voidPostedFromGrnInTx` → `ap-invoice.posting.ts`, `planGrnApSync` |
| 14 | Two post-to-AP calls at once (auto post after an edit + a manual Retry) | The GRN row is locked `FOR UPDATE` (schema-qualified table, BE `31812b32e` — the old unqualified lock never found the row on pgBouncer), so the calls run one after the other; the second sees the first's invoice and answers `unchanged` | `lockBillableGrn` |
| 15 | Average-costing BU: save a GRN | A `saved` GRN is billable, so with the switch on the AP invoice is raised right after **save**; from then on the GRN is header-only editable and cannot be voided or rejected until that invoice is voided | `getApBillableGrnStatuses`, `GRN_AP_LINKED_HEADER_ONLY`, `GRN_AP_LINKED_NOT_VOIDABLE` |
| 16 | FIFO BU: save a GRN | Not billable — `autoPostToAp` returns `skipped`; the AP invoice appears only after commit | `getApBillableGrnStatuses` |

## 8. Code findings (not fixed)

- **Edge case 11 caveat (2026-12-07):** the deprecated `POST …/ap-invoice` alias now runs the same post-to-AP call, so on a GRN with nothing left it answers `unchanged` (HTTP 201 from the alias) rather than the `422 AP_GRN_OVER_MATCHED` the earlier Swagger text promised; `AP_GRN_OVER_MATCHED` still guards the manual AP invoice paths.
- **`GRN_AP_AUTO_POST_FAILED` is catalogued as HTTP 500** but is only ever delivered inside a 200 response (`ap_post.message`); a client that maps the catalog `http_status` to the response status would get it wrong.
- **`ap_post_pending` can stay true for a GRN that AP can never bill** — e.g. a billable `post_type = ap` GRN on a BU whose inventory account mapping is permanently missing keeps the banner and the unmapped list until someone maps it; there is no way to dismiss it, only to fix the mapping or change `post_type`.

- **`enum_gl_jv_source.inventory` is still never written** - the receiving side of the ledger exists only through this AP route and the export in § 6.
- **The old "no AP-link guard on GRN void" finding is superseded:** a committed GRN cannot be voided at all any more (`GRN_COMMITTED_NOT_VOIDABLE`, `good-received-note.service.ts:2738-2743`), and the GRN now actively voids/re-raises its own `grn_auto` invoices on header edits.
- **Bruno samples caught up (BR `758dca4`, 2026-12-01):** the `GET-grn-candidates` / `POST-from-grn` files for routes the gateway no longer exposes moved to `_archived/2026-12-01/_uncategorized/ap-invoice/`, and the per-GRN route now has its own sample (§ 9).

## 9. References

- **Backend:** `../carmen-turborepo-backend/apps/micro-business/src/ap/ap-invoice/` (`ap-invoice.service.ts`, `ap-invoice.posting.ts`, `ap-invoice.logic.ts`, `ap-invoice.writer.ts`, `ap-invoice.validation.ts`); `.../gl/gl-subledger-posting/gl-subledger-posting.service.ts`; `.../inventory/good-received-note/` (`good-received-note-ap.logic.ts` post-to-AP, `.plan.ts`, `.pending.ts`, `.unmapped.ts`, `good-received-note.ap-link.ts`) + `common/helpers/ap-billable-grn-statuses.ts` + `common/account-code/inventory-account.resolver.ts`; `.../inventory/accounting-export/`.
- **Gateway:** `apps/backend-gateway/src/application/ap-invoice/ap-invoice.controller.ts`; `application/good-received-note-ap/good-received-note-ap.controller.ts` (`POST :grn_id/post-to-ap :63`, deprecated `POST :grn_id/ap-invoice :119`), `application/good-received-notes/` (`localizeGrnApPost` for `ap_post.message`); `apps/backend-gateway/src/external-api/{ap-invoice,gl-journal}/`; query schemas `packages/rpc-contract/src/schemas/accounting-export-query.ts`.
- **API contracts (Bruno):** `../carmen-turborepo-backend-bruno/collections/carmen-inventory/procurement/good-received-note/POST-create-ap-invoice-procurement-good-received-note.bru` (`POST …/good-received-notes/:good_received_note_id/ap-invoice`, body `{}`; its docs list the 422 refusals `AP_GRN_OVER_MATCHED`, `GRN_NOT_AP_POSTABLE`, `AP_AUTO_FROM_GRN_SETUP_INCOMPLETE`); AP screens under `_uncategorized/ap-invoice/`.
- **Period gate:** `apps/micro-business/src/gl/gl-period/gl-period-module.ts` (`resolvePostingPeriodState`, `periodError`); migration `20261201120000_gl_period_module` (`tb_gl_period_module`, enums `enum_accounting_module` `ap/ar/asset` and `enum_gl_period_module_status` `open/closed`; rows backfilled `closed` where the GL period was closed or locked).
- **Prisma:** `packages/prisma-shared-schema-tenant/prisma/schema.prisma` - `tb_ap_invoice :7173` (incl. `source_grn_id`), `tb_ap_invoice_detail :7260`, `tb_ap_invoice_detail_source :7352`, `tb_ap_invoice_reference :7372`, `tb_ap_invoice_tax :7392`, `enum_ap_invoice_doc_type :275`, `enum_ap_invoice_status :282`, `enum_ap_invoice_source :292` (`grn_auto`); migrations `20260923060040_accounting_foundation_ap`, `20261105090000_ap_invoice_source_grn_auto`.
- **E2E:** `../carmen-frontend-e2e/tests/805-ap-from-grn.spec.ts` (auto invoice after commit, mappings, JV check — its header comment still says "inside the commit's own transaction"; the observable result, an invoice present once `commit` returns, is unchanged, but it is now raised by the separate post-to-AP transaction), `801-ap-invoice.spec.ts` (AP screens).
- **Related:** [GL Posting and the Inventory Seam](/en/inventory/general-ledger/gl-posting), [good-receive-note](/en/inventory/good-receive-note), [credit-note](/en/inventory/purchase-order/credit-note).
