---
title: Good Receive Note (GRN) — User Flow — Receiver
description: Receiver's flow within the good-receive-note module — dock receipt, GRN creation, draft save, save (validate + number; AVG units post stock), commit (posts stock and advances the PO).
published: true
date: 2026-12-15T12:00:00.000Z
dateCreated: 2026-05-15T11:00:00.000Z
tags: good-receive-note, user-flow, receiver, inventory, carmen-software
editor: markdown
---

# Good Receive Note (GRN) — User Flow — Receiver

> **At a Glance**
> **Persona:** Receiver (Store Keeper / Receiving Clerk + Store / Inventory Manager) &nbsp;·&nbsp; **Module:** [good-receive-note](/en/blue/good-receive-note) &nbsp;·&nbsp; **Workflow stages:** `(none) → draft` (create from the PO wizard or manually) &nbsp;·&nbsp; `draft → draft` (save draft, no validation) &nbsp;·&nbsp; `draft → saved` (validate + issue `grn_no`; **average-costed units post stock here**) &nbsp;·&nbsp; `saved → committed` — **the posting event** (stock if not yet + PO `received_qty` advance) &nbsp;·&nbsp; `draft / saved → voided` &nbsp;·&nbsp; **Key permissions:** `procurement.goods_received_note.create` / `.update` / `.commit` / `.delete` (`constant/permissions.ts:84-89`); gateway guards `goodReceivedNote.create|update|commit|delete|reject|approve`
> **What this persona does:** Records dock receipt, enters received / FOC quantity, received price and expiry per line, saves, then commits — which posts stock (FIFO units) and advances the PO.
> **Re-verified 2026-11-28:** posting is at commit, except average-costed units (`average`, `average_per_location`) which post stock at save — both unchanged since 2026-09-22. New since 2026-10-27: a `saved` GRN can be edited (not vendor/date, not stock-locked lines), a committed GRN only its invoice header fields (an unpaid auto AP invoice is re-issued instead of blocking), and FOC-only lines now post. Receipt lines carry **Inc VAT** (`is_tax_included` — the entered price is VAT-inclusive and the tax is extracted; `is_tax_adjustment` lets the user type the tax). Committing an `ap` GRN on a BU with `gl_setting.ap_auto_from_grn` on is followed by a separate post-to-AP step that raises and posts its AP invoice (`GRN_POST_014`; since 2026-12-07 a failure there leaves the commit intact and shows a Retry banner), and the detail page has a Journal Voucher tab that lists the linked JVs and any product lacking an inventory account. The UI warns (non-blocking) before Save / Commit when `grn_date` is still in the future. Still not in code: `accepted_qty`, batch commit, auto-commit, segregation of duties.
>
> **Login as:** Purchase — `carmensoftware.dev+purchase@gmail.com` · [all test accounts](/en/blue/test-accounts)

## 1. Role in This Module

The **Receiver** persona covers the **Store Keeper / Receiving Clerk** at the dock and the **Store Manager / Inventory Manager** who supervises the receipt. The Store Keeper owns the editable draft — they create the GRN against the upstream PO(s) (or manually for ad-hoc receipts), count the physical delivery against the PO and the vendor delivery note, record `received_qty` and `foc_qty` per receipt event, the unit price actually received (`received_price` — mandatory whenever `received_qty > 0`; tick **Inc VAT** when the price is VAT-inclusive and the tax is extracted server-side, or type the tax themselves with `is_tax_adjustment`), and the lot's `expired_at`, attach packing slips, and either **save the draft** (stored as-is, no validation — `use-grn-form-actions.ts:425-440`) or **save** the document (`draft → saved`). Save runs the server checklist — per-product deviation ceilings on quantity and price versus the PO line (Inc-VAT and Ex-VAT prices are normalised to pre-VAT before comparing), and a cap that discount and tax may not exceed the line value — and spends the real running number. **On average-costed business units, save also posts the stock movement** (`GoodReceivedNoteLogic.save()` → `postGrnLedger(…, atSave = true)`, `logic.ts:104-149`) so the product average moves immediately; on FIFO units it does not. The Inventory Manager's **commit** (`saved → committed`, `PATCH …/commit`; `POST …/approve` is an equivalent entry point) is **the posting event**: `postReceipt()` writes the ledger if it is not there yet and advances the PO junction rows, `tb_purchase_order_detail.received_qty`, and `po_status` (`logic.ts`); when `gl_setting.ap_auto_from_grn` is on and the GRN is `post_type = ap`, the same commit transaction also raises and posts the `grn_auto` AP invoice (`GRN_POST_014`) — a missing inventory-account mapping refuses the commit and the GRN stays `saved`. A draft can be committed in one click — the UI chains `PATCH → /save → /commit` (`use-grn-form-actions.ts:550-565`). `voided` is reachable from `draft` or `saved` via **Void** (`DELETE …/void`) or **Reject** (`POST …/reject`); the server now refuses to void a `committed` GRN (`GRN_COMMITTED_NOT_VOIDABLE`) and, on average units, unwinds a movement posted at save unless a received lot was already issued (`GRN_RECEIPT_ALREADY_CONSUMED`).

**Not in code (re-checked 2026-09-22):** a per-line `accepted_qty` or quality-inspection status (a shortfall is recorded by entering a lower `received_qty`); a manual lot-number field (the lot is generated at posting as `<location_code><YYMM><run>`); batch commit or a scheduled auto-commit sweep; a segregation-of-duties check between the PO buyer and the receiver; a tenant-wide over-receipt tolerance (the ceilings are `tb_product.qty_deviation_limit` / `price_deviation_limit`).

### Workflow position (Receiver highlighted)

```mermaid
graph LR
    createPO["Create GRN from PO wizard"]:::current --> draft(("draft")):::current
    createManual["Create GRN manual"]:::current --> draft
    draft -->|"Save draft (no validation)"| draft
    draft -->|"Save: validate + number<br/>(AVG units: post stock)"| saved(("saved")):::current
    draft -->|"Void / Reject / Delete"| voided(("voided"))
    saved -->|"Commit / Approve<br/>(post stock if not yet + advance PO)"| committed(("committed")):::current
    saved -->|"Void / Reject<br/>(AVG movement unwound)"| voided
    classDef current fill:#1a56db,color:#fff,stroke:#1a56db;
```

### Permission Matrix — Status × Action (Receiver)

The Receiver persona covers two functional sub-roles: **Store Keeper / Receiving Clerk** (creates and edits the draft) and **Inventory Manager / Store Manager** (commits). In code there is no role split — each action is gated by one permission key, and `PATCH …/save` and `PATCH …/commit` share the same guard (`goodReceivedNote.commit`, `good-received-notes.controller.ts:1375,1632`), so whoever can save can also commit.

| Action | draft | saved | committed | voided | Permission key |
|---|---|---|---|---|---|
| Create GRN (from PO wizard / manual) | ✅ → creates `draft` | ❌ | ❌ | ❌ | `…create` |
| Edit header / lines / extra cost (`PATCH …/:id`) | ✅ | ✅ except vendor, `grn_date`, and stock-locked lines (`GRN_VAL_021`–`023`); average units re-post changed lines | ⚠️ invoice-header fields only (`GRN_VAL_024`); none once an AP invoice has taken it | ❌ (`GRN_VOIDED_NOT_EDITABLE`) | `…update` |
| Save draft (no validation) | ✅ | ❌ | ❌ | ❌ | `…update` |
| Save (`draft → saved`; AVG units post stock) | ✅ | ❌ (`GRN_ONLY_DRAFT_SAVABLE`) | ❌ | ❌ | `…commit` |
| Commit / Approve (`saved → committed`, posts + advances PO) | ✅ via UI chain `PATCH → /save → /commit` | ✅ | ❌ (`GRN_ONLY_SAVED_COMMITTABLE`) | ❌ | `…commit` (`goodReceivedNote.approve` for `/approve`) |
| Void (`DELETE …/void`) | ✅ | ✅ (AVG movement unwound; 409 if consumed) | ❌ (`GRN_COMMITTED_NOT_VOIDABLE`) | ❌ (`GRN_ALREADY_VOIDED`) | `…delete` |
| Reject (`POST …/reject`, notifies creator) | ✅ | ✅ | ❌ | ❌ | `goodReceivedNote.reject` |
| Delete (soft) | ✅ (edit mode) | ❌ (`GRN_ONLY_DRAFT_DELETABLE`; the button is hidden) | ❌ | ❌ | `…delete` |
| Attach packing slips / comments | ✅ | ✅ | ✅ | ✅ | comment endpoints |
| View, export, print, Stock Movement tab | ✅ | ✅ (Stock Movement tab visible on average-costed BUs only) | ✅ (Stock Movement tab visible) | ✅ | `…view` |

> ℹ️ **Void guard is now server-side.** `voidGrnById()` (`good-received-note.service.ts:2330-2362`) refuses `committed` and `voided` GRNs, and void/reject is also refused while a live credit note references the GRN's lines; the UI additionally hides Void / Commit once committed (`grn-footer-action.tsx:28`). Because the PO is only advanced at commit, voiding a `saved` GRN never leaves a stale PO quantity behind. See `GRN_POST_010`.

## 2. Entry Point and Primary Flow

**Entry point:** Two equivalent paths into draft creation:

- **GRN list → New → From Purchase Order** — opens the **three-step** wizard at `/procurement/goods-receive-note/from-po` (`from-po-content.tsx`; changed 2026-12, FE #792): **(1) Select Vendor** — one vendor that has receivable POs (`GET …/purchase-orders/grn/vendors`); **Skip, fill in myself** here opens an empty form with only the vendor set (no lines, currency not locked). **(2) Select PO** — tick whole POs at `approved` / `sent_or_print` / `partial`, search by PO number; the list holds **all** of the vendor's POs, fetched 100 per page (FE `b97d51e6`). A greyed PO ("This purchase order cannot be received") has `can_use: false`: since BE `747e3448c` that means none of its lines has a recorded, non-deleted location — your own location grants no longer grey anything out (`grn-po-usable.ts`). **(3) Receive Items** — lines grouped by product and order unit; per usable location enter **Receive** and **FOC** (0 and decimals allowed; the default is the location's `remain_qty`); **Add PO** pulls in a line of another open PO with the same product, unit and currency; optionally **AI scan** the delivery note (below). Leaving step 2 with mixed currencies is refused. **Confirm** stores the rows with a quantity in `sessionStorage` (`grn-wizard-data`) and navigates to `/procurement/goods-receive-note/new?doc_type=purchase_order`, where the lines arrive pre-filled with `order_qty`, `order_price`, and the confirmed `received_qty` / `foc_qty`. Details: [module overview](/en/blue/good-receive-note) §1.1.
- **AI delivery-note scan (step 3, optional; licence `ai.grn_ocr`)** — **AI scan** opens *Scan Delivery Note*: drop or pick a JPG / PNG / HEIC / PDF (≤ 10 MB, PDF ≤ 10 pages; an iPhone HEIC / HEIF photo is converted to JPG by the gateway since 2026-12-15, `GRN_VAL_030`) and click **Scan**. The quantities the AI read are poured onto the selected PO lines in delivery-date order; each line shows Match / Mismatch / Not on document, and document lines that match no PO line are listed but not imported. On the form, AI-filled quantities carry an **AI** marker, and an empty invoice number / date is filled from the document (the payment due date is re-derived). When the GRN is created, the scanned file is attached as a system comment. The button is hidden on a BU without the licence. Details: [module overview](/en/blue/good-receive-note) §1.2.
- **GRN list** — the invoice number and invoice date share one column (the separate `invoice_date` column exists but is hidden by default, `use-grn-table.tsx:79-110`), and the filter bar gained an **invoice number** multi-select that loads distinct `invoice_no` values page by page (`grn-invoice-filter.tsx`, clause `invoice_no|string:…`) plus an invoice-date range. The list keeps its filter/sort/page when you come back from a detail page.
- **GRN list → New → Manual** — `/procurement/goods-receive-note/new`; `doc_type = manual`; vendor, currency, exchange rate, and `grn_date` entered directly; no `purchase_order_detail_id` and no `order_price`, so no price-deviation check applies.

**Primary flow (happy path, 8 steps):**

1. **Open the PO** (or start the manual receipt) at the dock alongside the physical delivery. Each pre-filled line shows `order_qty`, `order_price`, and the pending quantity.
2. **Verify the physical delivery against the PO and vendor delivery note** — count cartons, identify any short delivery, over delivery, or wrong item **before** saving.
3. **Create the GRN.** The system writes `tb_good_received_note` at `doc_status = draft` with a `DRAFT-` + 8-digit placeholder number, stamps `received_by_*` from the caller, and sends a "GRN created" notification; no stock or PO impact. An incomplete document can be parked with **Save draft** (no form validation).
4. **Enter `received_qty`, `foc_qty`, and `received_price` per receipt event** — what physically arrived, in the receiving UoM (the unit must be one of the product's order units; the conversion factor is resolved server-side). A shortfall is recorded as a lower `received_qty`; the frontend requires a unit price whenever quantity is received. Tick **Inc VAT** when the price is VAT-inclusive (the tax is extracted server-side; PO-sourced lines inherit the PO line's Inc-VAT flag), or type the tax yourself (`is_tax_adjustment`). The invoice number accepts at most 50 characters.
5. **Record the expiry date** (`expired_at`) for perishable lines — optional and deliberately not validated against `grn_date`. There is **no** lot-number field: the lot is generated when the receipt posts (`<location_code><YYMM><run>`) and is visible afterwards on the Stock Movement tab.
6. **Enter extra costs** (freight, duty…) on the extra-cost panel with the allocation mode (`by_qty` = equal share per line, `by_value` = weighted by stock quantity; `manual` allocates nothing) and attach packing slips / photos (header- or line-level comments).
7. **Save** (`draft → saved`). The UI first asks for confirmation when `grn_date` is still in the future (non-blocking). The server runs the save checklist — quantity / price deviation ceilings per product, discount / tax not above line value, per-line dimensions when the BU configures them — and issues the real `grn_no`. **Average-costed business units:** the stock movement is posted now (`grn_date` must fall in an open period) so the product average moves immediately. **FIFO units:** nothing posts yet. The PO is untouched. The document stays editable: vendor and date become read-only, lines that another document has drawn from or credited are marked locked, and Save sends a plain `PATCH` (no second `/save`).
8. **Commit** (`saved → committed`; **the posting event**). The UI again warns on a future `grn_date`. The server re-checks the open period, writes the ledger if it is not there yet (FIFO units), advances the PO junction rows and `tb_purchase_order_detail.received_qty` (paid and FOC quantities), recomputes `po_status` (`partial` / `completed`), and stamps `commit_date`; when `gl_setting.ap_auto_from_grn` is on and the GRN is `post_type = ap`, a separate post-to-AP step right after the commit raises and posts the `grn_auto` AP invoice and its GL journal (`GRN_POST_014`); if it fails the GRN stays committed, a toast gives the reason and a Retry banner appears. The lines are now final and only the invoice-header fields stay editable; the **Journal Voucher tab** shows the linked AP invoice's JV, with the Retry banner while `ap_post_pending` is true. From a `draft` the UI runs steps 7 and 8 back-to-back; if `grn_date` is outside the current open period the commit dialog asks whether to keep the date or move it to the period start (`PeriodDateChoice`).

## 3. Decision Branches

- **Short delivery** (`received_qty < order_qty`): never blocked (`percentOverage` scores shortfalls 0). At commit the source PO becomes (or stays) `partial`; the balance remains open for a later GRN against the same PO.
- **Over delivery / over price**: policed at **save** by the product master — `qty_deviation_limit` (percent over `order_base_qty`) and `price_deviation_limit` (percent over `order_price` per base unit); `0` / `NULL` means no ceiling. Exceeding either rejects the **whole document** with `GRN_DEVIATION_LIMIT_EXCEEDED` listing each offending line. There is no tenant-wide tolerance and no cap at the PO's remaining balance. `POST …/verify` with `verify_state = save` reports the same result without side effects.
- **Discount or tax larger than the line**: rejected at save (`GRN_DISCOUNT_EXCEEDS_LINE_AMOUNT` / `GRN_TAX_EXCEEDS_LINE_AMOUNT`).
- **Receipt date outside the open inventory period**: the movement cannot post — `GRN_DATE_OUTSIDE_OPEN_PERIOD` (422) at save (average units), commit, or approve; the UI offers to move `grn_date` into the current period before committing.
- **Receipt date in the future** (new 2026-11): the backend accepts it (an average-unit receipt in a later open period is held until brought forward), but the UI asks for confirmation before Save and Commit when `grn_date` is after today (`grn-future-date-dialog.tsx`) — answering "Yes" continues normally.
- **Price quoted including VAT** (Inc VAT, new 2026-11): tick `is_tax_included` on the line — the entered price is VAT-inclusive and the server extracts the tax from `gross = sub_total − discount` (or uses the typed amount when the user overrides the tax); `net_amount` stays pre-VAT, `total_price` stays VAT-inclusive. PO-sourced lines inherit the PO line's Inc-VAT flag. The deviation check compares Inc-VAT and Ex-VAT prices on a common pre-VAT basis.
- **Back-dated receipt on a FIFO BU**: a `grn_date` earlier than the latest receipt of the same product at the same location in that period is refused (`GRN_DATE_BEFORE_LATEST_RECEIPT`, 422) at create, save, commit, and approve; re-date it to the latest receipt date or later.
- **FOC-only line** (`received_qty = 0`, `foc_qty > 0`): posts to stock at zero goods cost and advances the PO's FOC-received counter (fixed 2026-10-24; before that a FOC-only *document* committed without a movement).
- **Editing after save**: fix a quantity, price, or extra cost while the GRN is `saved`. A refusal with `GRN_LINE_STOCK_LOCKED` (409) means the lot was already issued or a credit note references the line — correct it by credit note or adjustment instead.
- **Delivery note scanned, but some lines read wrong**: correct the Receive quantity on step 3 or in the form — the AI value is only a starting point. A new scan replaces typed Receive quantities (FOC is kept), and changing the PO selection clears the scan. A scan error (`GRN_OCR_*`, see `GRN_VAL_027`–`GRN_VAL_028`) never blocks receiving: close the dialog and enter the quantities by hand.
- **Wrong item** (delivery does not match the PO product): do not receive a line for the wrong item; for mixed deliveries, receive the correct lines only.
- **Partial GRN now, remainder later**: commit today's GRN for what arrived; the PO becomes `partial`. When the next shipment arrives, repeat the flow against the same PO; multiple `committed` GRNs may exist against a single PO.
- **Delivery rejected before posting**: if the entire delivery is refused at the dock, do not create a GRN. An unwanted `draft` can be deleted; a `draft` or `saved` GRN can be voided or rejected with a reason. On average units a movement posted at save is unwound automatically — unless stock from it has already been issued, in which case the void is refused (409) and a credit note / adjustment is the correction path.

## 4. Exit Point / Handoffs

The Receiver's involvement on a given GRN ends at one of two boundaries:

- **Save succeeds (`draft → saved`)** — the document is numbered and still editable (vendor and date fixed); on average units stock is already on hand. It waits for commit. No Finance handoff exists inside the GRN — see [03-user-flow-finance.md](./03-user-flow-finance.md).
- **Commit succeeds (`saved → committed`)** — stock is posted, the PO is advanced, the Stock Movement tab shows the lots, and the document is final apart from its invoice-header fields. Any subsequent correction is via a `tb_credit_note` against the GRN (one credit per product per GRN — see [purchase-order/credit-note](/en/blue/purchase-order/credit-note)) or a compensating adjustment in [inventory-adjustment](/en/blue/inventory-adjustment).
- **Variance flagged on a saved or committed GRN** — the Purchaser may be informed via a comment for vendor follow-up (short-ship chase, replacement); this coordination happens off-document (email, vendor portal) — no dedicated variance-workflow screen was found in current source.

## 5. References

- Parent overview: [03-user-flow.md](./03-user-flow.md) — the canonical four-state lifecycle (`draft / saved / committed / voided`) on `enum_good_received_note_status`, re-verified 2026-10-27 (commit posts; average units post stock at save; saved GRNs editable).
- `../carmen/docs/good-recive-note-managment/GRN-User-Experience.md` — carmen/docs source for the Receiving Clerk and Inventory Manager personas (legacy `DRAFT / PENDING_APPROVAL / APPROVED / REJECTED / CANCELLED` model is **not** canonical; this page follows the four-state Prisma enum).
- `../carmen/docs/good-recive-note-managment/GRN-Overview.md` — carmen/docs module overview.
- Sibling: [03-user-flow-purchaser.md](./03-user-flow-purchaser.md) — downstream persona that reviews variance and coordinates vendor follow-up.
- Sibling: [03-user-flow-finance.md](./03-user-flow-finance.md) — status page: the AP Invoice module (backend) later matches committed GRN lines; the GRN itself has no Finance handoff.
- Sibling: [01-data-model.md](./01-data-model.md) — canonical `enum_good_received_note_status`, `expired_at` / `received_price` / `order_price` on the receipt event, and the ledger-side lot link (`tb_inventory_transaction_detail.good_received_note_detail_item_id`) used in step 5.
- Sibling: [02-business-rules.md](./02-business-rules.md) — validation rules (`GRN_VAL_002`, `006`–`008`) and the Section 5 posting-rule table (commit posts stock and PO; average units post stock at save).
- Related: [purchase-order](/en/blue/purchase-order) — upstream module; at commit the GRN advances `tb_purchase_order_detail.received_qty` and flips `po_status` to `partial` / `completed`.
- Related: [inventory](/en/blue/inventory) — downstream module; the ledger carries the lot and cost-layer data, and on-hand is incremented by `received_base_qty + foc_base_qty`.
- Related: [costing](/en/blue/costing) — FIFO / average cost-layer creation at commit (or at save on average-costed units), with landed cost including the allocated extra cost.
- Frontend: `../carmen-frontend/routes/procurement/goods-receive-note/` — `use-grn-form-actions.ts`, `grn-header.tsx`, `grn-footer-action.tsx`, `grn-stock-table.tsx`, `from-po/` (`from-po-content.tsx`, `step-select-po.tsx`, `step-review-items.tsx`, `review-model.ts`, `scan-delivery-note-dialog.tsx`), `grn-po-usable.ts`, `routes/procurement/shared/use-purchase-order.ts`.
