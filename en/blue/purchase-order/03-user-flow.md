---
title: Purchase Order — User Flow
description: Document lifecycle and persona-specific flow files for purchase-order.
published: true
date: 2026-12-15T12:00:00.000Z
tags: purchase-order, user-flow, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T10:00:00.000Z
---

# Purchase Order — User Flow

> **At a Glance**
> **Module:** [purchase-order](/en/blue/purchase-order) &nbsp;·&nbsp; **Personas:** Purchaser &nbsp;·&nbsp; Procurement Manager &nbsp;·&nbsp; Vendor &nbsp;·&nbsp; Receiver &nbsp;·&nbsp; Finance &nbsp;·&nbsp; Audit / Config
> **Workflow lifecycle:** `draft` → `in_progress` → `approved` → `sent_or_print` → `partial` → `completed` / `closed` (with `voided` branch from `in_progress`) — re-synced 2026-09-22 to the `approved` / `sent_or_print` split
> **Drill into per-persona views below for action-level detail**

## 1. Overview

This page is the **overview entry point** for the user-flow set of the `purchase-order` module. A Purchase Order (PO) is the procurement-commitment document — a PO header (`tb_purchase_order`) together with one or more detail lines (`tb_purchase_order_detail`) — created manually, from one or more approved Purchase Requests, or directly from a vendor price list, that binds the buyer to the vendor at a fixed price, quantity, and delivery date. The lifecycle in Section 2 spans from initial draft creation through internal approval (`approved`), transmission to the vendor (`sent_or_print` — now an explicit **Send to vendor** / `mark-sent` step, no longer bundled into the final approval), partial or full receipt against the PO, and finally closure (normal completion or early closure). The personas involved are the **Purchaser** (creates and submits POs, manages amendments), the **Procurement Manager** (acts as an approver on a configured workflow stage; delete-in-draft authority — the assigned workflow's `routing_rules` can confirmed-ly skip/jump stages by `total_amount`, see [02-business-rules.md](./02-business-rules.md) `PO_AUTH_004`; vendor-ranking configuration remains unconfirmed), the **Vendor** (external party with no system login — receives and fulfils; no confirmed in-system acknowledgement or invoice feature), the **Receiver** (physically accepts goods and raises GRN against the PO), a **Finance** role named in legacy design docs but unconfirmed in current source, and the **Audit / Config** roles (Auditor for read-only review, System Administrator for workflow configuration and numbering). The role catalogue itself is defined in [the module landing](/en/blue/purchase-order) Section 4.

Section 2 below is the **global state machine** — the canonical list of transitions across `enum_purchase_order_doc_status` values, independent of who acts. Each per-persona file (linked from Section 3) describes that persona's *path through* the state machine — their entry point, the actions available to them, the decision branches they face, and the handoff that ends their involvement. Section 4 then summarises the cross-persona handoffs that stitch the individual paths together. Read this overview first to anchor the lifecycle, then drill into the persona file that matches your role.

## 2. Document Lifecycle

The PO document status is stored on `tb_purchase_order.po_status` and constrained to the values declared in `enum_purchase_order_doc_status`: `draft`, `in_progress`, `voided`, `approved`, `sent_or_print`, `partial`, `closed`, `completed` (`approved` added and `sent` renamed `sent_or_print` on 2026-09-14). The transitions below cover the legal moves between them; everything else is rejected by the service guards. Note that receipt-driven transitions (`{approved, sent_or_print} → partial → completed`) are triggered by GRN postings in the downstream [good-receive-note](/en/blue/good-receive-note) module, not by direct user action on the PO — and a GRN may post against an `approved` PO before anyone has emailed it.

```mermaid
stateDiagram-v2
    [*] --> draft: create (Purchaser)
    draft --> draft: save / edit
    draft --> in_progress: submit for approval
    draft --> [*]: soft-delete (PO_AUTH_005)
    in_progress --> in_progress: approve intermediate stage / send-back (stage resets, status unchanged)
    in_progress --> approved: approve final (nothing transmitted)
    in_progress --> voided: reject (direct, terminal)
    approved --> sent_or_print: send-email succeeds / mark-sent
    draft --> closed: cancel
    in_progress --> closed: cancel / close
    approved --> closed: cancel / close
    sent_or_print --> closed: cancel / close
    approved --> partial: GRN posts partial receipt (receivable from approved)
    approved --> completed: GRN posts full receipt
    sent_or_print --> partial: GRN posts partial receipt
    sent_or_print --> completed: GRN posts full receipt
    partial --> partial: subsequent partial GRN
    partial --> completed: GRN clears outstanding balance
    partial --> closed: close (PO_AUTH_008)
    completed --> [*]
    closed --> [*]
    voided --> [*]
```

> ⚠️ **Corrected 2026-09-22:** the previous diagram merged approval and transmission into one `in_progress → sent` edge. Source HEAD splits them: final approval lands on `approved` (`purchase-order.logic.ts` `performApprove`), and `sent_or_print` is reached only when `POST .../purchase-orders/:id/send-email` succeeds or `POST .../purchase-orders/:id/mark-sent` is called (`markPoAsSent`, `updateMany where po_status = approved`). GRN receipt is unlocked at `approved` (`findOnePoForGrn`). Earlier corrections still stand: send-back (`/review`) keeps `po_status = in_progress` and only resets `workflow_current_stage`; the only path to `voided` is a direct, terminal `in_progress → voided` via `/reject`; ending a PO from `draft`, `approved`, `sent_or_print`, or `partial` goes through **Cancel** or **Close** (both land on `closed`, writing the remainder to `cancelled_qty`), not `voided`.

| From state | Action | To state | Allowed for | Pre-conditions |
| ---------- | ------ | -------- | ----------- | -------------- |
| `(none)` | create | `draft` | Purchaser | Header fields validated (`vendor_id`, `currency_id`, `order_date`, `delivery_date`, `workflow_id`); at least one line required before submission. PR linkage written to the bridge table when sourced from PR; no linkage needed for `manual` or `pricelist` origin. |
| `draft` | save (edit) | `draft` | Purchaser (owner) | PO still editable; no workflow stage advanced. Header totals (`total_qty`, `total_price`, `total_tax`, `total_amount`) recalculated on save. |
| `draft` | submit for approval | `in_progress` | Purchaser (owner) | At least one non-deleted line; header complete; selected `workflow_id` is active for scope `purchase-order`. `last_action` set to `submitted`; stage cursor advances to first approval stage. |
| `draft` | delete | `(none)` | Document owner (`created_by_id`) or Backstage super-admin | Soft-delete only (`deleted_at` set); allowed solely while the PO is in `draft` (`remove()`: "Only draft purchase orders can be deleted" + `isDocumentOwner` / `isSuperAdmin`). |
| `draft` / `in_progress` / `approved` / `sent_or_print` | cancel | `closed` | Whoever holds the action (no role gate beyond authentication) | Withdraws the commitment; every line's `cancelled_qty = order_qty − received_qty` (`cancel()`). Not available from `partial`. |
| `in_progress` | approve (this stage, not final) | `in_progress` | Current-stage approver | Approver is in `user_action.execute[]` for `workflow_current_stage`; `last_action` becomes `approved`; stage cursor advances. Authorization to act is purely `user_action.execute[]` membership — no amount threshold gates *who* may approve. Which stage comes next, however, can itself be amount-driven: the workflow's `routing_rules` may skip or jump stages based on `total_amount` (`PO_AUTH_004`). |
| `in_progress` | approve (final stage) | `approved` | Whoever holds the workflow's final stage | `isFinalApproval` from `buildApproveWorkflow`; `approval_date` set; `workflow_history` gains a `completed` entry. **Nothing is transmitted** — the PO is now receivable and emailable, but the vendor has not seen it. |
| `approved` | send email to vendor | `sent_or_print` | Whoever opens the **Send to vendor** dialog (`po-send-email-dialog.tsx`) — since 2026-12-14 only holders of `procurement.purchase_order.send` (button hidden otherwise, `403` from the API) | `POST .../:id/send-email` `{ profile_id, to[], cc[], subject, body, attach_pdf }` through a BU email profile; optional PDF rendered by micro-report; `tb_activity` `email_sent` logged for every attempt; status moves only when the SMTP hand-off reports `sent: true`. Allowed again from `sent_or_print` / `partial` / `closed` / `completed` (re-send), where it just logs. |
| `approved` | mark sent (print / fax / phone) | `sent_or_print` | Holder of `procurement.purchase_order.send` via the header's **Mark as sent** button (2026-12-14) or `POST .../:id/mark-sent` | "Only approved orders can be marked as sent."; `tb_activity` "Marked as sent to vendor". |
| `in_progress` | send-back / review | `in_progress` (unchanged) | Any approver on the chain | Resets `workflow_current_stage` to an earlier stage (e.g. back to the creator); `po_status` does not change. Optional reason recorded as a comment. |
| `in_progress` | reject | `voided` | Any approver on the chain | Direct, terminal transition — no intermediate state. |
| `{in_progress, approved, sent_or_print, partial}` | close | `closed` | Any authenticated user (the React header shows **Close** on `approved` / `sent_or_print` when `canClose`, `po-header.tsx` L188-199); no role gate in `closePO()` | Vendor cannot supply the outstanding quantity; remaining open qty (`> 0`) is written to `cancelled_qty`; buyer notified. |
| `approved` / `sent_or_print` | receive (partial) | `partial` | Receiver via GRN posting (location `can_use` required — recorded and not deleted; the caller's location grants are not applied since BE `747e3448c`) | At least one PO line has `received_qty > 0` but `received_qty < order_qty − cancelled_qty` across the PO. State change is computed from line-level GRN postings (`updatePoStatuses`). |
| `approved` / `sent_or_print` | receive (full) | `completed` | Receiver via GRN posting | Every line satisfies `received_qty + cancelled_qty ≥ order_qty`; all lines closed via GRN in a single transaction. |
| `partial` | receive (additional) | `partial` | Receiver via GRN posting | Subsequent GRN posts more quantity but the PO still has at least one open line; state remains `partial`. |
| `partial` | receive (final balance) | `completed` | Receiver via GRN posting | Final GRN clears the outstanding balance on every line; PO transitions to normal completion. |
| `completed` | (no further action) | `completed` | — | Terminal state for the receipt path. No PO-level three-way-match / invoice feature exists to track beyond this (the AP module works from GRN items). |

## 3. Persona Index

Each persona below has a dedicated drill-down file describing their entry point, primary flow, decision branches, and exit point. Slugs match the persona role; clicking the link opens the per-persona view.

- [Purchaser](./03-user-flow-purchaser.md) — Creates POs manually, by converting approved PRs (grouped by vendor + delivery date + currency), or from a vendor price list; validates pricelist pricing; submits; once `approved`, emails the PO to the vendor (the step that reaches `sent_or_print`) and manages follow-up.
- [Procurement Manager](./03-user-flow-procurement-manager.md) — Acts as an approver on a configured workflow stage (same generic mechanism as any other approver; the assigned workflow's `routing_rules` can confirmed-ly skip/jump stages by `total_amount`, `PO_AUTH_004`); holds delete-in-draft authority.
- [Vendor](./03-user-flow-vendor.md) — External party with no system login; receives the PO by email (with optional PDF) or an out-of-band print recorded via `mark-sent`, and fulfils delivery against agreed terms. No confirmed in-system acknowledgement or invoice feature.
- [Receiver](./03-user-flow-receiver.md) — Receiver / Store Keeper + Inventory Manager. Physically accepts goods, raises the GRN against an `approved` / `sent_or_print` / `partial` PO line by line, and triggers the `→ partial → completed` receipt-state transitions.
- [Finance](./03-user-flow-finance.md) — Named in legacy design docs as a pre-transmission reviewer and post-receipt AP owner; **unconfirmed** as a PO persona (no distinct stage role, no PO-level invoice match; an AP module exists but starts from GRN items).
- [Audit / Config](./03-user-flow-audit-config.md) — Auditor (read-only review of POs, amendments, and activity log) and System Administrator (workflow stage configuration, RBAC, numbering).

### 3.1 Actor / Use-Case Overview

```mermaid
graph TB
    subgraph Actors["Actors"]
        PS["Purchaser"]
        AP["Approver<br/>(workflow stage)"]
        RS["Receiver"]
        V["Vendor"]
    end

    subgraph UC["Purchase Order Use Cases"]
        UC1["Create PO<br/>(manual / from PR / from price list)"]
        UC2["Submit for Approval"]
        UC3["Approve / Reject / Send Back"]
        UC4["Send to Vendor<br/>(send-email / mark-sent)"]
        UC5["Cancel / Close PO"]
        UC6["View / Track PO"]
    end

    PS --> UC1
    PS --> UC2
    PS --> UC4
    PS --> UC5
    PS --> UC6
    AP --> UC3
    RS --> UC6
    UC4 -.->|"sends PO"| V
```

> Diagram adapted from `carmen/docs/app/procurement/purchase-orders/UC-purchase-orders.md` · verified against `carmen-turborepo-backend/apps/micro-business/src/procurement/purchase-order/purchase-order.service.ts`, `purchase-order.logic.ts` (`performApprove`), `carmen-frontend/routes/procurement/purchase-order/` (2026-09-28) · Changes: dropped the source's fabricated "Download QR Code" use case (no QR feature found in the frontend) and the "Purchasing Manager" actor (approval is workflow-stage-based, not a fixed role); added the Approver actor and the Approve/Reject/Send-Back use case the source omitted entirely; renamed actors to match this wiki's persona terminology (Receiver, not "Receiving Staff").

## 4. Cross-Persona Handoffs

The table below captures the moments where the PO moves from one persona's responsibility to another's. Each handoff is anchored to the document state at the point of transfer.

| From persona | Trigger | To persona | Document state at handoff |
| ------------ | ------- | ---------- | ------------------------- |
| Purchaser | Submit for approval | First-stage approver | `in_progress` (stage cursor on first approval stage) |
| Approver (stage N, not final) | Approve at this stage | Approver (stage N+1) | `in_progress` (stage cursor advances) |
| Approver (final stage) | Approve at final stage | Purchaser (to send) and Receiver (may already receive) | `approved` (workflow finished; nothing transmitted yet) |
| Purchaser (or anyone with the PO open) | Send to vendor / `mark-sent` | Vendor | `sent_or_print` (PO transmitted; awaiting first GRN) |
| Approver (any stage) | Send-back / review with reason | Purchaser (or creator-only stage) | `in_progress` unchanged (only `workflow_current_stage` resets — does not reach `draft`) |
| Vendor | Physical delivery of goods | Receiver | `approved` or `sent_or_print` (system state unchanged until GRN is posted) |
| Receiver | Post GRN — partial fulfilment | Purchaser, Inventory Manager | `partial` (one or more lines still open) |
| Receiver | Post GRN — final balance | — | `completed` (every line fully received; no PO-level invoice/AP handoff; AP reads GRN items) |
| Procurement Manager / Inventory Manager | Close PO with remaining qty as cancelled | — (close-out review target unconfirmed) | `closed` (remaining qty written as `cancelled_qty`) |
| Any approver at the current stage | Reject (direct, terminal) | Auditor (post-hoc review only) | `voided` (only reachable from `in_progress`) |

## 5. References

- `../carmen/docs/purchase-order-management/purchase-order-module.md` — primary carmen/docs source for the business analysis, state diagram, and PO creation flows. Treat status-machine and role claims there as historical design intent, not verified current behavior — see [02-business-rules.md](./02-business-rules.md) § 5.1 for the corrected mapping.
- Sibling: [01-data-model.md](./01-data-model.md) — canonical `enum_purchase_order_doc_status` values used in Section 2 above and the bridge table that carries PR→PO traceability.
- Sibling: [02-business-rules.md](./02-business-rules.md) — validation, authorization, posting, and transition rules referenced by each row of Section 2.
- Related modules: [purchase-request](/en/blue/purchase-request) (upstream source via the PR→PO bridge), [good-receive-note](/en/blue/good-receive-note) (downstream fulfilment that drives the `partial` / `completed` transitions), [vendor-pricelist](/en/blue/vendor-pricelist) (price snapshot at PR-to-PO conversion time).
