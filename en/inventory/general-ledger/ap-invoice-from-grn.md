---
title: AP Invoice from GRN
description: AP invoice built from committed GRN lines: candidates, matched_qty, the Dr inventory / Dr input VAT / Cr AP voucher, the GRN edit lock, and the separate external Dr/Cr export.
published: true
date: '2026-12-02T13:22:10.000Z'
tags: general-ledger, accounts-payable, grn, inventory, carmen-software
editor: markdown
dateCreated: 2026-10-27T00:00:00.000Z
---

# AP Invoice from GRN

> **At a Glance**
> **Verdict (backend `dea0b6e2c`, 2026-11-27):** with `gl_setting.ap_auto_from_grn` on, a GRN **does post by itself now** — committing a `post_type = ap` GRN raises and posts its AP invoice (`doc_source = grn_auto`, `source_grn_id`) **inside the commit transaction**; with the switch off the ledger is reached one step later, by **`POST …/good-received-notes/:grn_id/ap-invoice`** ("Create AP Invoice" after the fact). Both skip the AP workflow and post one voucher (`source = ap`, `source_ref_type = ap_invoice`) through the subledger facade; the old `POST api/:bu_code/ap-invoice/from-grn` draft builder lost its gateway route &nbsp;·&nbsp; **Direction of dependency:** GRN lines are the *source*; the AP invoice records how much of each line it has matched (`tb_ap_invoice_detail_source.matched_qty`) and a GRN that is on a live AP invoice can no longer be edited &nbsp;·&nbsp; **Stock and cost are untouched:** nothing here writes `tb_inventory_transaction*` or a cost layer; the invoice only creates a payable &nbsp;·&nbsp; **UI:** the AP invoice list/detail is real (`/accounts-payable/invoice`, e2e `801`); the GRN's own screen shows the linked invoices and the "Create AP Invoice" action &nbsp;·&nbsp; **Permission:** `accounting.ap` (licence feature); `void` and `submit` carry static `@Permission` entries on the AP controller; a `grn_auto` invoice is locked from the AP side (`AP_INVOICE_IMMUTABLE`)

## 1. Scope

This page documents the accounts-payable feature **only where it consumes a GRN** and where the GRN side reacts. AP payment vouchers, withholding tax settlement, AR invoices/receipts, the AP/AR dashboards and the aged-payables views are accounting features with no inventory touch-point; they get a summary row on the [General Ledger](/en/inventory/general-ledger) landing and are otherwise left to the source (`apps/micro-business/src/ap/ap-payment/`, `.../ar/`).

## 2. The inventory-facing flow

```
GRN commit (post_type = ap), gl_setting.ap_auto_from_grn on
        |
        v  inside the commit transaction (runAtomic), after stock has moved:
  AP invoice raised + posted at once (doc_type = invoice, doc_source = grn_auto, source_grn_id)
     one line per GRN item not yet matched (received_qty - already matched)
     Dr account = inventory account mapping (product, then item group)
     Cr account = vendor.ap_chart_of_accounts_id, else gl_setting.ap_control_account_id
     no AP workflow - posted immediately; AP total must equal the GRN items' total
        |
        v  voucher Dr inventory + Dr input VAT / Cr AP, tax record, GRN lines locked

GRN committed before the switch (or the switch off):
        |
        v  POST good-received-notes/:grn_id/ap-invoice  ("Create AP Invoice" button)
  same invoice + posting as above, for whatever no live invoice has matched yet
  refused 422 when nothing is left (AP_GRN_OVER_MATCHED), the GRN is not
  AP-postable (GRN_NOT_AP_POSTABLE), or the switch is off (AP_AUTO_FROM_GRN_SETUP_INCOMPLETE)
```

### 2.1 Routes (gateway `application/ap-invoice/ap-invoice.controller.ts` and `application/good-received-notes/`)

| Route | Line | What it does |
|---|---|---|
| `POST api/:bu_code/good-received-notes/:grn_id/ap-invoice` | `good-received-notes.controller.ts:1696` | Creates and posts the GRN's AP invoice (and its JV) after the fact — only the quantities no live invoice has matched; permission `goodReceivedNote.createApInvoice` |
| `GET` / `GET :id` / `GET :id/previous-stages` / `GET :id/reference-candidates` | `:89` / `:134` / `:181` / `:228` | List, detail, workflow stages for the send-back dialog, and the CN/DN/deposit documents this invoice may net against |
| `POST` / `PUT :id` / `DELETE :id` | `:275` / `:314` / `:358` | Manual create (`doc_type` `invoice`, `debit_note`, `credit_note`, `deposit`); update and delete are draft-only; edits to a `grn_auto` invoice are refused (`AP_INVOICE_IMMUTABLE`) |
| `POST :id/submit` | `:401` | `@Permission({ 'accounting.ap': ['view'] })` — a caller with no module access cannot post a draft |
| `POST :id/approve` / `review` / `reject` | `:449` / `:495` / `:543` | Workflow actions (`enum_workflow_type.ap_invoice`; `review` = send back, `reject` = void); no static `@Permission` |
| `POST :id/void` | `:594` | Void a draft or reverse a posted invoice; static `@Permission({ 'accounting.ap': ['void'] })` |

The AP controller carries `KeycloakGuard` + `PermissionGuard`; routes without their own `@Permission` pass the guard (`ap-invoice.controller.ts:54-66`) — `void` and `submit` are the permission-gated exceptions. The RPC methods `grnCandidates` / `createFromGrn` still exist in `micro-business` but the gateway exposes no route for them (the contract marks both `restTodo`): the old multi-item draft picker was replaced by the per-GRN route above.

### 2.2 Rules enforced when pulling GRN lines

| Rule | Error (`packages/error-catalog`) | Where |
|---|---|---|
| GRN is `committed`, not deleted, `post_type = ap` (so `cash` and `consignment` GRNs cannot be invoiced) | `AP_GRN_NOT_COMMITTED` (422); `GRN_NOT_AP_POSTABLE` on the per-GRN route | `checkGrnItems` (`ap-invoice.service.ts:1893`) |
| All items share one vendor and one currency | `AP_VENDOR_CURRENCY_MISMATCH` (422) | same |
| `remaining = received_qty - Σ matched_qty` of live lines on other non-void documents must be > 0 | `AP_GRN_OVER_MATCHED` (422) | `grnLines :774`; re-checked at submit/post with row locks (`checkGrnSources`, `ap-invoice.posting.ts:171`) |
| Product has an `inventory` account mapping (`tb_product_account_code_mapping`, product first, then item group) | `AP_INVOICE_LINE_INVALID` ("no inventory account mapping for product ...") | `resolveProductAccount` |
| Vendor invoice number unique per vendor among live, non-void documents; on auto invoices the number is taken from the GRN (`resolveGrnVendorInvoiceNo`) | `AP_VENDOR_INVOICE_NO_DUPLICATE` (409) | partial index `apinvoice_vendor_invoice_no_u` |
| GL period of `doc_date` is open **and** (since 2026-12-01, BE `ba0e73b75` / `b8183291b` / `3ff9f02a3`) that period's **AP module period** is open — a `tb_gl_period_module` row with `module = ap`, `status = open`. Only regular periods 1–12 have module rows; the lookup ignores period 13 | `GL_PERIOD_NOT_OPEN` (GL period missing, closed or locked); `AP_PERIOD_NOT_OPEN` (409, AP module period closed or missing) | both are checked at **submit** (`ap-invoice.service.ts:937`, no lock) and again inside the **post** transaction with the GL period row locked `FOR UPDATE` (`resolvePostingPeriodState`, `gl/gl-period/gl-period-module.ts`; `ap-invoice.posting.ts:413`) |
| (`grn_auto` only) AP total equals the GRN items' total | `grnTotalViolation` | skipped when an item was already matched — the remainder no longer lines up with the GRN's own figures (`ap-invoice.service.ts`, `createAndPostFromGrnInTx`) |
| (`grn_auto` only) not editable / voidable from the AP side | `AP_INVOICE_IMMUTABLE` | `ap-invoice.service.ts:172` (update guard), `:454` (void guard) |

Each invoice line stores its sources in `tb_ap_invoice_detail_source` (`good_received_note_id`, `grn_no`, `good_received_note_detail_item_id`, `matched_qty`, `grn_unit_price`, `matched_amount`, `variance_amount`). `variance_amount = line net - round2(matched_qty x grn_unit_price)`, i.e. the invoice-versus-receipt price difference (`ap-invoice.writer.ts`). The unit price on a from-GRN line starts as the GRN `received_price`, and the VAT profile as the GRN item's `tax_profile_id`.

## 3. The voucher it posts

On the final approval, on `submit` when the BU has no AP workflow — and immediately, in the GRN's own commit transaction, for a `grn_auto` invoice — `ApInvoicePosting.postInTx` (`ap-invoice.posting.ts:280`) builds the lines with `buildInvoiceJvLines` (`ap-invoice.logic.ts:423`) and hands them to `GlSubledgerPostingService.postFromSource` in the **same transaction** as the status change:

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
| `GET good-received-note/:id` returns `ap_invoices` (live, not void, not deleted — each `{ id, doc_no, doc_status, doc_source, gl_jv_id, gl_jv_no, void_gl_jv_id, has_live_payment }`), `ap_invoices_voided` (the GRN's voided `grn_auto` invoices, for the Journal Voucher tab), and the `ap_auto_from_grn` switch state | `good-received-note.service.ts:406-417`; `good-received-note.ap-link.ts:224,365` |
| Committing a `post_type = ap` GRN with `ap_auto_from_grn` on raises + posts its invoice in the same transaction | `good-received-note.logic.ts:234,405` → `createAndPostFromGrnInTx` |
| Updating a **committed** GRN whose vendor-invoice facts change (`invoice_no`, `invoice_date`, credit-term keys — `AP_REISSUE_HEADER_KEYS`) voids every unpaid `grn_auto` invoice and re-raises one in the update transaction; `post_type` ap→other voids them and raises none; other→ap raises for the remainder | `planGrnApReissue` (`good-received-note.ap-link.ts:81`), applied at `good-received-note.service.ts:2055,2402` |
| Updating a **committed** GRN that is on a *person-made* live AP invoice is refused with `GRN_AP_LINKED_NOT_EDITABLE` (400, "... already on AP invoice {doc_nos} ...") **before** the header-only rule runs | `good-received-note.ap-link.ts:122-153`; called from `update` |
| A committed GRN with no AP invoice can still change only vendor-invoice facts (`invoice_no`, `invoice_date`, `invoice_f`, `payment_due_date`, credit-term fields, `description`, `note`, `post_type`); anything else is `GRN_COMMITTED_HEADER_ONLY` | `HEADER_EDITABLE_KEYS` (`good-received-note.ap-link.ts:19`) |
| The GRN screen disables editing when the GRN is committed and `ap_invoices` is non-empty | `carmen-frontend/routes/procurement/goods-receive-note/grn-header.tsx:72-74` (`apLocked`) |
| Voiding the AP invoice (draft: deleted/void directly; posted: reversal voucher) frees the matched quantity again - `checkGrnSources` and the lock query ignore `void` documents | `ap-invoice.posting.ts:171`, `voidPostedInTx :341` |
| Voiding the GRN itself: a **committed** GRN is not voidable at all (`GRN_COMMITTED_NOT_VOIDABLE` — reversing a committed receipt does not exist yet), so the 2026-10-27 worry about voiding a GRN under a posted invoice is moot | `good-received-note.service.ts:2738-2743` |

See [good-receive-note](/en/inventory/good-receive-note) for the GRN states and `post_type`.

## 5. Voiding

A draft is voided in place (tax record voided). A **posted** invoice is voided by a reversal voucher through the facade (`reverseBySource`), subject to, in order: no live payment voucher (`AP_INVOICE_HAS_PAYMENT`, 409), nothing applied against it by another document (`AP_INVOICE_IS_REFERENCED`, 409), and an open GL period **and** open AP module period for the void date (`GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN`; period row locked, `ap-invoice.posting.ts:908`). A **`grn_auto`** invoice can be voided only from the GRN side (`voidPostedFromGrnInTx`, `ap-invoice.service.ts:341`) — the AP side answers `AP_INVOICE_IMMUTABLE`; the GRN voids it automatically when its header facts change. The GL screen's own void/reverse refuses the same voucher (`isSubledgerVoucher`, `gl-posting.service.ts:79`): void the **AP invoice**, not the journal voucher.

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
| 2 | GRN item has no inventory account mapping | The per-GRN raise refuses (commit fails with it when `grn_auto`); a manually created invoice can carry an explicit `dr_chart_of_accounts_id` instead | `grnLines`, `resolveProductAccount` |
| 3 | GRN is `cash` or `consignment` | Never auto-invoiced; the per-GRN route answers `GRN_NOT_AP_POSTABLE`; the RPC-level `createFromGrn` answers `AP_GRN_NOT_COMMITTED` | `checkGrnItems` |
| 4 | Edit a committed GRN's vendor-invoice facts while a `grn_auto` invoice exists | Unpaid auto invoices are voided and re-raised in the same update transaction; a live payment blocks the void (`AP_INVOICE_HAS_PAYMENT`) and the update fails | `planGrnApReissue`, `voidPostedFromGrnInTx` |
| 5 | Edit a committed GRN's line after a *person-made* AP invoice (even a draft) pulled it | `GRN_AP_LINKED_NOT_EDITABLE`; void/delete the invoice first | `findActiveApInvoicesForGrn` counts any non-void, non-deleted invoice |
| 6 | Submit or approve while the GL period, or only its AP module period, is closed | `GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN` (409); submit is refused up front, approval rolls back and the invoice stays `in_review` | `ap-invoice.service.ts:937`, `periodError`, `approve` doc comment |
| 7 | Void the GL voucher of an AP invoice from the journal screen | `GL_JV_IMMUTABLE`; void the invoice instead | `isSubledgerVoucher` |
| 8 | Void a posted invoice that has a payment | `AP_INVOICE_HAS_PAYMENT` | `voidPostedInTx` |
| 9 | Invoice price differs from GRN price | Stored as `variance_amount`; stock value unchanged, ledger carries the invoice price | `ap-invoice.writer.ts:567` |
| 10 | GRN commit with `ap_auto_from_grn` on while the GL period is closed, **or the GL period is open but its AP module period is closed** | Whole GRN commit aborts (`GL_PERIOD_NOT_OPEN`, or `AP_PERIOD_NOT_OPEN` 409, raised inside the AP raise) — stock, GRN status, invoice and voucher roll back together; the GRN stays `saved` | `good-received-note.logic.ts:234` |
| 11 | Call the per-GRN create route twice | Second call finds nothing left → 422 `AP_GRN_OVER_MATCHED` | `good-received-notes.controller.ts:1696` Swagger description |
| 12 | Edit or void a `grn_auto` invoice from the AP screens | `AP_INVOICE_IMMUTABLE` — it is changed only through the GRN | `ap-invoice.service.ts:172,454` |
| 13 | Edit a committed GRN's `invoice_no` / `invoice_date` / credit term while the AP module period of the invoice date (or of the void date) is closed | The void / re-issue fails with `AP_PERIOD_NOT_OPEN` (or `GL_PERIOD_NOT_OPEN`) and the whole GRN `PATCH` rolls back; the old auto invoice stays posted | `voidPostedFromGrnInTx` → `ap-invoice.posting.ts:908`, `planGrnApReissue` |

## 8. Code findings (not fixed)

- **`enum_gl_jv_source.inventory` is still never written** - the receiving side of the ledger exists only through this AP route and the export in § 6.
- **The old "no AP-link guard on GRN void" finding is superseded:** a committed GRN cannot be voided at all any more (`GRN_COMMITTED_NOT_VOIDABLE`, `good-received-note.service.ts:2738-2743`), and the GRN now actively voids/re-raises its own `grn_auto` invoices on header edits.
- **Bruno samples caught up (BR `758dca4`, 2026-12-01):** the `GET-grn-candidates` / `POST-from-grn` files for routes the gateway no longer exposes moved to `_archived/2026-12-01/_uncategorized/ap-invoice/`, and the per-GRN route now has its own sample (§ 9).

## 9. References

- **Backend:** `../carmen-turborepo-backend/apps/micro-business/src/ap/ap-invoice/` (`ap-invoice.service.ts`, `ap-invoice.posting.ts`, `ap-invoice.logic.ts`, `ap-invoice.writer.ts`, `ap-invoice.validation.ts`); `.../gl/gl-subledger-posting/gl-subledger-posting.service.ts`; `.../inventory/good-received-note/good-received-note.ap-link.ts` (+ `.logic.ts` commit path); `.../inventory/accounting-export/`.
- **Gateway:** `apps/backend-gateway/src/application/ap-invoice/ap-invoice.controller.ts`; `application/good-received-notes/good-received-notes.controller.ts` (`POST :grn_id/ap-invoice :1696`); `apps/backend-gateway/src/external-api/{ap-invoice,gl-journal}/`; query schemas `packages/rpc-contract/src/schemas/accounting-export-query.ts`.
- **API contracts (Bruno):** `../carmen-turborepo-backend-bruno/collections/carmen-inventory/procurement/good-received-note/POST-create-ap-invoice-procurement-good-received-note.bru` (`POST …/good-received-notes/:good_received_note_id/ap-invoice`, body `{}`; its docs list the 422 refusals `AP_GRN_OVER_MATCHED`, `GRN_NOT_AP_POSTABLE`, `AP_AUTO_FROM_GRN_SETUP_INCOMPLETE`); AP screens under `_uncategorized/ap-invoice/`.
- **Period gate:** `apps/micro-business/src/gl/gl-period/gl-period-module.ts` (`resolvePostingPeriodState`, `periodError`); migration `20261201120000_gl_period_module` (`tb_gl_period_module`, enums `enum_accounting_module` `ap/ar/asset` and `enum_gl_period_module_status` `open/closed`; rows backfilled `closed` where the GL period was closed or locked).
- **Prisma:** `packages/prisma-shared-schema-tenant/prisma/schema.prisma` - `tb_ap_invoice :7173` (incl. `source_grn_id`), `tb_ap_invoice_detail :7260`, `tb_ap_invoice_detail_source :7352`, `tb_ap_invoice_reference :7372`, `tb_ap_invoice_tax :7392`, `enum_ap_invoice_doc_type :275`, `enum_ap_invoice_status :282`, `enum_ap_invoice_source :292` (`grn_auto`); migrations `20260923060040_accounting_foundation_ap`, `20261105090000_ap_invoice_source_grn_auto`.
- **E2E:** `../carmen-frontend-e2e/tests/805-ap-from-grn.spec.ts` (auto invoice at commit, mappings, JV check), `801-ap-invoice.spec.ts` (AP screens).
- **Related:** [GL Posting and the Inventory Seam](/en/inventory/general-ledger/gl-posting), [good-receive-note](/en/inventory/good-receive-note), [credit-note](/en/inventory/purchase-order/credit-note).
