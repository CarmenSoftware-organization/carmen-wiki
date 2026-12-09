---
title: Purchase Request — Test Scenarios — Procurement Manager
description: Procurement Manager's test cases (escalated / high-value approval) for purchase-request.
published: true
date: '2026-12-09T12:00:00.000Z'
tags: purchase-request, test-scenarios, procurement-manager, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T09:00:00.000Z
---

# Purchase Request — Test Scenarios — Procurement Manager

> **At a Glance**
> **Persona:** Procurement Manager / General Manager (escalated / high-value approve stage — same UI as the base Approver chain) &nbsp;·&nbsp; **Module:** [purchase-request](/en/inventory/purchase-request) &nbsp;·&nbsp; **Scenarios:** ~7
> **Categories:** Happy Path &nbsp;·&nbsp; Permission &nbsp;·&nbsp; Validation
> **E2E coverage:** no dedicated Procurement Manager persona-journey spec exists yet; escalation / high-value paths are exercised via the `gmTest` fixture in `tests/301-pr.spec.ts` in `../carmen-frontend-e2e/`
>
> **Login as:** GM — `carmensoftware.dev+gm@gmail.com` · [all test accounts](/en/inventory/test-accounts)

> **Executable coverage (2026-09-22; 301 spec re-counted 2026-11-28).** Only the `gmTest` blocks of `../carmen-frontend-e2e/tests/301-pr.spec.ts` (106 tests overall) touch this persona; the catalogued gap cases are in `docs/test-cases/gaps/301-pr-core-gap.md` (46 cases) and `gaps/303-pr-approver-journey-gap.md` (37 — same UI). No `3xx-pr-procurement-manager` spec, gap report or story exists.

This page captures the test scenarios that the Procurement Manager persona drives in the `purchase-request` module. As documented in [03-user-flow-procurement-manager.md](./03-user-flow-procurement-manager.md), the current source has no dedicated Procurement Manager screen — the persona is an `approve`-role stage in the **same** workflow as the base Approver chain, reached either through threshold-based escalation (`PR_AUTH_005`, confirmed) or direct workflow routing. Scenarios below are the escalated-stage subset of the base Approver scenarios in [04-test-scenarios-approver.md](./04-test-scenarios-approver.md); that page's line-level and threshold-boundary scenarios apply verbatim here. *(That page's delegation scenarios do not — `PR_AUTH_006` is unconfirmed, see the correction note there.)*

> ⚠️ **Discrepancy note:** an earlier revision of this page described a "configurational surface" (Vendor Allocation Rules scoring weights, per-vendor priority overrides, Stuck PR Oversight bulk actions) with ~20 additional scenarios. No matching screen, route, or endpoint was found in `../carmen-frontend/` or `../carmen-turborepo-backend/` during this pass — see the discrepancy log entry in the resync progress log. Those scenarios have been removed rather than carried forward as fiction.

## 1. Happy Path

| # | Scenario | Pre-condition | Steps | Expected |
| - | -------- | ------------- | ----- | -------- |
| PM-HP-01 | Receive and review a routed PR | PR `pr_status = in_progress`, routed to the Procurement Manager because a `routing_rules` condition on `total_amount` matched (`PR_AUTH_005`), or by direct workflow configuration | Open **My Approval** (`/procurement/my-approval`) or the PR list's **My Pending** tab; open the PR; review header, lines, Workflow History and comments. *(A Budget Impact panel — not implemented; see the read-only Budgets tab, `PR_VAL_015`.)* | PR detail loads with the same read-mostly / Edit Mode UI as the base Approver chain; footer shows Approve / Reject / Send Back, the bulk toolbar shows Approve / Reject / Send for Review / Split. |
| PM-HP-02 | Approve an escalated PR at the final stage | PR at the Procurement Manager's stage, which is the chain's last `approve`-role stage | Enter Edit Mode, select all, bulk **Approve**, confirm. | `PR_POST_005` fires: `pr_status` flips `in_progress → approved`; PR becomes eligible for the separate Convert-to-PO dialog. |
| PM-HP-03 | Reject a very-high-value PR | PR assigned to the Procurement Manager / General Manager for approval (`TC-PR-060005`) | Open the PR; click **Reject**; enter a reason; confirm. | `pr_status` flips to `voided`; requestor notified; Auditor can review the reason post-hoc. |
| PM-HP-04 | Send an escalated PR back for revision | PR at the escalated stage; justification insufficient | Bulk **Send for Review** with a reason. | `workflow_current_stage` moves back one step (or all the way to the Requestor's create stage — `pr_status` stays `in_progress`, never `draft`). |

## 2. Permission / Authorization

| # | Scenario | Expected behaviour (allow/deny + reason) |
| - | -------- | --------------------------------------- |
| PM-PERM-01 | Procurement Manager opens a PR at their assigned escalated stage | **Allow** — identical rights to the base Approver chain (`PR_AUTH_002`, `PR_AUTH_003`, `PR_AUTH_004`). |
| PM-PERM-02 | Procurement Manager opens a PR still at an earlier stage (e.g. Budget Controller) not yet escalated | **Deny action, read-only** (if visible at all) — `user_action.execute[]` for the current stage does not include the Procurement Manager. |
| PM-PERM-03 | Procurement Manager attempts to edit vendor / unit price / discount / tax on a line | **Deny.** Those fields are reserved for the `purchase`-role stage per `PR_AUTH_008`; the escalated approve-role stage only gets `approved_qty` per `PR_VAL_013`. |

## 3. Validation / Error

| # | Scenario | Trigger | Expected error |
| - | -------- | ------- | -------------- |
| PM-VAL-01 | Reject / Send for Review without a reason | Reason field left empty, Confirm clicked | Reject — Confirm stays disabled or the server rejects the call; a reason is mandatory for both actions. |
| PM-VAL-02 | Adjust `approved_qty` beyond `requested_qty` | `approved_qty` set above `requested_qty` on a line, Approve clicked | **Accepted** — no client or server rule compares the two (`PR_VAL_013` upper bound is unconfirmed). Only a negative `approved_qty` is reported, and only by `POST …/verify`. Earlier revisions expected a rejection — no code path. |

## 4. References

- Parent overview: [04-test-scenarios.md](./04-test-scenarios.md) — cross-persona handoff `X-PR-05` (threshold escalation)
- User flow: [03-user-flow-procurement-manager.md](./03-user-flow-procurement-manager.md)
- Business rules: [02-business-rules.md](./02-business-rules.md) Section 4 (`PR_AUTH_005` threshold routing, confirmed; `PR_AUTH_006` delegation, unconfirmed), Section 5 (`PR_POST_003`, `PR_POST_005`, `PR_POST_006`)
- Sibling: [04-test-scenarios-approver.md](./04-test-scenarios-approver.md) — base Approver scenarios this set extends verbatim (line-level validation, threshold-boundary edge cases; that page's delegation scenarios are flagged unconfirmed)
- E2E: **Gap** — no dedicated `30X-pr-procurement-manager-journey.spec.ts` exists. Escalation / high-value scenarios are exercised via the `gmTest` fixture in `../carmen-frontend-e2e/tests/301-pr.spec.ts` (e.g. `TC-PR-060005`).
- Cross-link: [purchase-order](/en/inventory/purchase-order) — downstream module receiving the final-approved PR for conversion
