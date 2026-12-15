# Re-sync 2026-12-15 — progress log (Carmen BLUE)

Incremental follow-up to the 2026-12-09 re-sync (`.specs/resync-2026-12-09-progress.md`). Same rules: EN+TH together, `date` bumped to `2026-12-15T12:00:00.000Z`, `dateCreated` untouched, `carmen/docs` not edited, claims checked against code (git `show` / `log` on `origin/main`, no checkout of the source repos), owner merges. No screenshot recapture and no spot-check this round. Backstage has its own log: `.specs/resync-2026-12-15-backstage-progress.md`.

## Baselines

| Book | Repo | Baseline (2026-12-09 target) | Target (origin/main 2026-12-15) | Commits |
|---|---|---|---|---|
| Carmen BLUE | carmen-frontend | `e91a9ad7` | `34e4faca` | 28 (17 non-chore) |
| Carmen BLUE | carmen-turborepo-backend | `6979c2c4b` | `7e4f3a80f` | 13 (6 non-chore) |
| — | micro-report, micro-data, micro-cronjobs, carmen-frontend-e2e, carmen-turborepo-backend-bruno | 12-09 heads | — | 0 |

## Change map

| Module | Source change | Wiki pages | Action |
|---|---|---|---|
| purchase-order / good-receive-note | Budgets tab on PO and GRN (BE `72063ef58` `GET …/purchase-orders/:id/budget`, `GET …/good-received-notes/:id/budget`; FE `2746651c` shared `DocBudgetTab`) | `purchase-order.md`, `purchase-order/02-business-rules.md` (`PO_XMOD_010`), `04-test-scenarios-purchaser.md` (PUR-HP-10), `good-receive-note.md`, `good-receive-note/02-business-rules.md` (`GRN_XMOD_011`), `04-test-scenarios-receiver.md` (RCV-HP-10), `purchase-request.md` §3, `purchase-request/02-business-rules.md` (`PR_VAL_015` paths) | edit — done |
| purchase-request | Budget Category column shows account code, name, cost center (FE `53504458`) | `purchase-request.md` §3 | edit — done |
| purchase-request | Approver Save keeps line decisions as draft (FE `d6a6ba09`) | `purchase-request/03-user-flow-approver.md`, `04-test-scenarios-approver.md` (APP-EDGE-08) | edit — done |
| purchase-request / purchase-order | Send-back stage list cached per current stage (FE `c6708517`) | `purchase-request/03-user-flow-approver.md` step 7, `purchase-order.md` previous-stages row | edit — done (one sentence each) |
| purchase-order / access-control | Mark as sent (Approved → Sent/Printed) and permission `procurement.purchase_order.send` gating email and mark-sent (BE `32916a639`; FE `29a42214`, `a4967acf`, spec `a7c45e69`, learning `dbad76ef`) | `purchase-order.md` §3 "Sending to the vendor", `02-business-rules.md` (`PO_AUTH_006`, `PO_POST_004b`), `03-user-flow.md`, `03-user-flow-procurement-manager.md`, `03-user-flow-purchaser.md`, `04-test-scenarios-purchaser.md` (PUR-HP-08b, PUR-PERM-09), `04-test-scenarios-vendor.md` (VND-HP-01b), `access-control/permission.md` | edit — done |
| good-receive-note | OCR scan accepts HEIC; gateway converts to JPG, size cap, one at a time, queue limit (BE `c71996564`, `1b5d3c078`, `6a39bbdb2`; FE `bc2ed92a`) | `good-receive-note.md` §1.2, `02-business-rules.md` (`GRN_VAL_027`, `GRN_VAL_030`), `03-user-flow-receiver.md`, `04-test-scenarios-receiver.md` (RCV-VAL-10, RCV-VAL-13, RCV-EDGE-10) | edit — done |
| system-config/workflow / access-control | Successor prompt before a stage is left with 0 approvers (FE `fa5a5430`, authored 2026-09-02, landed 2026-12-15) | `system-config/workflow.md` (§2–§4, `WORKFLOW_STAGE_WOULD_HAVE_NO_ACTOR`), `access-control/user.md` §2 | edit — done |
| vendor-pricelist | View mode shows Preferred column (FE `86db194f`) | `vendor-pricelist/03-user-flow-purchaser.md`, `04-test-scenarios-purchaser.md` (VPL-PUR-HP-07) | edit — done |
| store-requisition | Duplicate keeps source/destination labels (FE `25a328b6`, fix) | `store-requisition/03-user-flow-requester.md`, `04-test-scenarios-requester.md` (REQ-EDGE-07) | edit — done |
| reporting-audit | Activity `other` rows titled by description (FE `ce804725`) | `reporting-audit/activity.md` §1.1 | edit — done |
| reporting-audit | Mobile push device tokens (BE `058e3930e`, `tb_user_device_token`, POST/DELETE `/api/user/device-token`) | `reporting-audit/notification.md` | edit — done |
| fixed-asset | No asset commits since 12-09 | — | none |
| system-config | Changelog | `system-config.md` §6.1 (9 rows) | edit — done |

## Code findings
- **GRN Budgets endpoint has no document-access or price-hiding check.** PR/PO return `is_hidden: true` when the caller's stage hides `total_price`; GRN `findBudget` only checks the GRN exists (verified in `72063ef58`, `good-received-note.service.ts`), so anyone passing `AppIdGuard('goodReceivedNote.findBudget')` sees the figures.
- PO Budgets response keeps the PR field name `summary.total_request` (deliberate per commit).
- HEIC decode timeout (30 s) surfaces as `GRN_OCR_UNSUPPORTED_FILE`, not a busy/timeout code; the HEIC queue counter is per gateway process (per replica).
- The FE HEIC spec promised a preview fallback icon; `bc2ed92a` does not implement it.
- `procurement.purchase_order.send` must be granted per BU before non-admins can email POs; the 403 text quoted is from Swagger only.
- Workflow: FE asks for a successor whenever a non-HOD stage would be empty; BE rejects (`WORKFLOW_STAGE_WOULD_HAVE_NO_ACTOR`, 422) only when documents wait at that stage. Bulk removal with replacement R leaves only R.
- `department-user.md` still says to call the impact endpoint before removing a user from a department; FE wires it only into user delete. Left for a later round.
- Device-token upsert behaviour comes from the API description; the handler lives in `micro-notification`, not checked out.

## Not verified on a running stack
Budgets tab figures on PO/GRN, HEIC conversion and queue limits, button visibility right after granting `procurement.purchase_order.send` (permission caching).
