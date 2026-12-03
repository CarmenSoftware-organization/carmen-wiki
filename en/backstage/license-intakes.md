---
title: License Intakes
description: The queue of licence sales pushed by the license master — every sale waits as pending until staff pick the business unit, review overlaps and confirm (licences are issued) or reject it. Machine push API plus staff queue.
published: true
date: 2026-12-02T12:08:02.000Z
tags: book/backstage, license-intakes
editor: markdown
dateCreated: 2026-12-02T12:08:02.000Z
---

# License Intakes

A **license intake** is one sale pushed into Backstage by the external **license master** system. A push creates no licence. Every intake waits in a queue as `pending` until a staff member with `subscription.approve` picks the business unit it belongs to and confirms it; confirming issues the sold seat, subscription, interface, storage and AI-credit licences in one transaction. A rejected intake is kept with its reason and can never be confirmed later.

> **At a Glance**
> **Screens:** `LicenseIntakeManagement` (`/license-intakes`) · `LicenseIntakeDetail` (`/license-intakes/:id`) &nbsp;·&nbsp; **Nav:** License Management group, `permission: 'subscription.read'`, `feature: 'license_intakes'`, pending-count badge &nbsp;·&nbsp; **Keys:** `subscription.read` (view), `subscription.approve` (confirm, reject) &nbsp;·&nbsp; **API:** `POST api-system/license-intakes` (machine) · `api-system/backstage/license-intakes` (staff) &nbsp;·&nbsp; **Table:** `tb_license_intake`

## 1. Overview

Two sides meet at one table:

- **Machine side.** The license master calls `POST /api-system/license-intakes` with `x-app-id` + `x-app-secret` of the `license-master` application. One call is one sale, keyed by `source_sale_id`. Re-sending the same sale is safe (idempotent); re-sending it with different details is refused. See [Lifecycle](/en/backstage/license-intakes/lifecycle) §2.
- **Staff side.** `/license-intakes` lists the queue (default filter **Pending**). The detail page shows what was sold, lets an approver pick the target business unit (the customer's linked BUs are suggested first), shows that BU's existing licences with an overlap warning, and offers **Confirm** and **Reject**. See [UI Screens](/en/backstage/license-intakes/ui-screens).

The sidebar row carries a badge with the number of pending intakes (`countKey: licenseIntakesPending`). It is fetched once on mount and again after a confirm or reject on the detail page; it does not poll.

## 2. Business Context

Sales close in Zoho and flow into the license master, which will also own invoices, reductions and terminations. Backstage only enforces. The design principles behind the queue (from `../carmen-backstage/docs/superpowers/specs/2026-10-29-license-intake-customer-design.md`):

| Principle | How it shows up |
|---|---|
| A sale must never land on the wrong BU unseen | No auto-bind. **Every** intake goes through the queue, even an AR with exactly one BU |
| A retried push must never double seats | `source_sale_id` is unique; identical re-push returns the existing intake; a changed re-push answers 409 |
| Every licence must be traceable | Each produced row carries `license_intake_id`; the intake records who confirmed, when, and whether an overlap warning was shown |

## 3. Key Concepts

### 3.1 Status

`pending` → `confirmed` or `pending` → `rejected`. Both are terminal. Intakes are never deleted. Every decision is a guarded update on `status = 'pending'` and the caller's `doc_version`, so two approvers racing on one intake cannot both win (`409 LICENSE_INTAKE_NOT_PENDING`).

### 3.2 What a sale can carry

Seats, module (standard) feature-group codes, interface feature-group codes, a storage quota (DB and/or file, whole GB), AI credits per month (needs a module in the same sale, because the quota lives on the subscription the modules create) and an AI-credit top-up. At least one of these must be present. Dates are calendar days; `end_date` is inclusive.

### 3.3 AR matching and the customer link

The AR number is normalized (trimmed, upper-cased). An unknown AR is **not** an error at push time: the intake is stored with no customer and the queue shows "AR not found" with a **Create customer** shortcut. On confirm, the customer is looked up again by AR; if there is still none, confirm fails with `LICENSE_INTAKE_CUSTOMER_MISSING`. If the chosen BU has no customer, confirming links it to the intake's customer; if it is linked to a different customer, confirm is refused (`LICENSE_INTAKE_BU_CUSTOMER_MISMATCH`). See [Customers](/en/backstage/customers).

### 3.4 Overlap is a warning, not a block

When a BU is picked, its live, not-yet-expired licences are listed, and every one whose period overlaps the sale is flagged. Confirming anyway makes seats and features **stack** during the overlap (for example a renewal pushed before the old term ends). A storage figure does not stack: it **replaces** the BU's storage licence in force. The confirm request records `overlap_warning_shown`.

## 4. Permissions

| Layer | Rule |
|---|---|
| Route `/license-intakes`, `/license-intakes/:id` | `subscription.read` + feature `license_intakes` |
| Decision card (BU picker, Confirm, Reject) | `<Can permission="subscription.approve">`; without it the detail is read-only |
| Staff API reads (list, summary, detail, BU licences) | Gateway `subscription.read`; micro-cluster also requires the grant to be **backstage-wide** — a cluster-scoped holder gets `403 LICENSE_INTAKE_SCOPE_DENIED` |
| Confirm, reject | Gateway `subscription.approve`; backstage-wide in micro-cluster, same rule |
| BU search in the picker | Needs `cluster.read`; without it only the suggested BUs are offered |
| Create customer shortcut | `customer.manage` |
| Push | Machine guard only: app `license-master` with `require_secret`, `license-intake.push` on its allow-list, and a bound system user. No Keycloak session |
| Seeded roles | `subscription.approve`: Backstage Admin (via `subscription.*`) and Support Manager. `subscription.read`: those two plus Support Staff |

Cluster admins (membership-only) never see the queue.

## 5. Edge Cases

| Case | Behaviour |
|---|---|
| Network timeout on Confirm/Reject | Toast "No response from the server. The action may or may not have gone through; the page has been refreshed." The page re-reads the intake; nothing is retried automatically |
| BU overview failed to load | **Confirm** stays disabled: `overlap_warning_shown` must reflect what was actually displayed |
| Interface sold, no module in the sale, BU has no subscription covering the interface start | `400 LICENSE_INTAKE_NO_MAIN_CONTRACT`; nothing written |
| A group code was deactivated between push and confirm | `400 LICENSE_INTAKE_GROUP_UNAVAILABLE`; nothing written |
| `?filter=pending` from the Dashboard attention band | Opens the list on that status and clears the stored search and page |
| `license_ai_credit` not active | The AI credit row and produced AIC link are hidden on the detail page; the data is still stored and issued |

E2E cover: `../carmen-backstage-e2e/tests/backstage-pages/backstage-pages-smoke.spec.ts`, cases `TC-LIN-010001`–`TC-LIN-010003` (page renders, sidebar link, "All" count equals the API total). Read-only; no confirm or reject is exercised.

## 6. Related Modules

- [Customers](/en/backstage/customers) — the AR register intakes resolve against.
- [Licenses](/en/backstage/licenses) — the ledgers confirm writes into, and where produced licences open.
- [Storage Usage](/en/backstage/storage-usage) — what a storage licence from an intake changes.
- [AI Credits](/en/backstage/ai-credits) — monthly quota and top-up from an intake.
- [Applications](/en/backstage/applications) — the `license-master` application and its secret.
- [Dashboard](/en/backstage/dashboard) — the pending-intakes attention tile.

## 7. References

- `../carmen-backstage/src/pages/LicenseIntakeManagement.tsx`, `LicenseIntakeDetail.tsx`, `src/pages/licenseIntakes/{IntakeSoldCard,IntakeOverlapPanel,RejectIntakeDialog,format}.tsx`, `src/services/licenseIntakeService.ts`, `src/hooks/useLicenseIntakePendingCount.ts`
- `../carmen-turborepo-backend/apps/backend-gateway/src/license-intakes/{license-intakes.controller,license-intakes-staff.controller,license-intake-app.guard,license-intake-staff.dto}.ts`, `src/common/dto/license-intake/license-intake.dto.ts`
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/license-intake/` — push, queue, decision and overlap services
- `../carmen-turborepo-backend/docs/external-api/license-intake.md` — the contract given to the license-master team
- Migrations `20261029140000_add_license_intake`, `20261030090000_license_intake_carrier`
- Re-checked against `carmen-backstage` `d0ee59d1` and `carmen-turborepo-backend` `0439c1646` (2026-12-02).

## 8. Pages in This Module

- [UI Screens](/en/backstage/license-intakes/ui-screens) — queue list, detail, sold card, decision card, overlap panel, dialogs.
- [Lifecycle](/en/backstage/license-intakes/lifecycle) — push contract and idempotency, confirm order and rules, reject.
- [Data Model](/en/backstage/license-intakes/data-model) — `tb_license_intake`, the `license_intake_id` carriers, enum, error codes.
