---
title: Inventory Adjustment — Test Scenarios — Inventory Controller
description: Test cases for reviewing drafts, committing, removing/voiding, and reading completed documents — no approval queue exists.
published: true
date: '2026-12-02T07:45:02.000Z'
tags: inventory-adjustment, test-scenarios, inventory-controller, carmen-software
editor: markdown
dateCreated: 2026-05-15T13:00:00.000Z
---

# Inventory Adjustment — Test Scenarios — Inventory Controller

> **At a Glance**
> **Persona:** Inventory Controller (same permission/screen as Store Keeper) &nbsp;·&nbsp; **Module:** [inventory-adjustment](/en/inventory/inventory-adjustment)
> **Categories:** Happy Path (review, commit, void) &nbsp;·&nbsp; Edge Case
> **Executable coverage:** `tests/731-inventory-adjustment.spec.ts` + `tests/732-inventory-adjustment-stock.spec.ts` cover commit/void/stock-movement behaviour from the API (TC-IADJ-80xxxx / 81xxxx / 82xxxx); manual catalog `../carmen-frontend-e2e/docs/test-cases/730-inventory-adjustment.md` (TC-IADJ-01xxxx list, TC-IADJ-02xxxx detail/read-only, TC-IADJ-06xxxx void/commit) remains unautomated
>
> **Login as:** Admin — `carmensoftware.dev+admin@gmail.com` (no dedicated account — Admin bypasses permission checks) · [all test accounts](/en/inventory/test-accounts)

## 1. Happy Path

| # | Scenario | Pre-condition | Steps | Expected |
| - | -------- | ------------- | ----- | -------- |
| IC-HP-01 | Read the merged list | Drafts and completed Stock-Ins and Stock-Outs exist | 1. Open the list. 2. Filter `adj_type` / status / date / search. | Both types merged by the gateway's `inventory-adjustments` service (fetch-all from both upstreams, sort, paginate in memory); status shown as icon + label (`draft` / `completed`; `voided` rows are soft-deleted and absent). |
| IC-HP-02 | Commit a Store Keeper's draft | A draft Stock-Out; on-hand sufficient | 1. Open the draft. 2. **Commit** → confirm. | `PATCH /stock-outs/{id}/commit` → `completed`; ledger rows written; returns to the list. |
| IC-HP-03 | Void a posted document via API | Completed Stock-In `P-1 qty 10` at `LOC-A`; on-hand ≥ 10 | `DELETE /{bu}/stock-ins/{id}/void` `{ void_reason }` with a valid token | `voidStockIn`: already-voided check, per-product on-hand check (lowest balance from `si_date` on must cover the reversal), reversing `executeAdjustmentOut` per posted line that takes back exactly what the line added (own lot first; average costing: at the value the line added), `doc_status = voided`, `deleted_at` set, `info.void_reason` stored; the document leaves list/detail. |
| IC-HP-04 | Print a posted document | Any `completed` document | Detail → **Print** | `GET /stock-ins/{id}/print-viewer` (FastReport); the button renders in view mode (`canPrint = isView && !!id`). |
| IC-HP-05 | Read stock movements | Any `completed` document | Detail → stock-movements panel | `GET /{id}/stock-movements` returns one line per posted detail with lot, qty, cost and `transaction_type` (`adjustment_in` / `adjustment_out`). |
| IC-HP-06 | Void with insufficient on-hand | Completed Stock-In `qty 10`; on-hand since dropped to 4 | Direct void call | Rejected 422 `STOCK_IN_VOID_INSUFFICIENT_STOCK`: `Cannot void: {product} at {location} has only 4 from {date} on (lowest on {day}) to take back the 10 received`; the document stays `completed` (TC-IADJ-800006). |
| IC-HP-07 | Void an already-voided document | `doc_status = voided` | Direct void call | The catalog keeps 400 `Stock in is already voided` / `Stock out is already voided`, but the first void soft-deletes the row, so the repeat answers 404 `*_NOT_FOUND` (e2e TC-IADJ-820001/820002 accept any 4xx). |

## 2. Edge Cases

| # | Scenario | Condition | Expected |
| - | -------- | --------- | -------- |
| IC-EDGE-01 | Void button on a completed document | Open a completed document | No **Edit** (`isView && !isReadOnly` false) and therefore no **Void** (`canVoid = isEdit && …`); reversal is API-only. |
| IC-EDGE-02 | Remove a completed document | Removal call via API (the detail view hides the button once `isReadOnly`) | 400 `Cannot delete a completed Stock In — inventory has already been adjusted`. |
| IC-EDGE-03 | `In Progress` status filter | Select `In Progress` in the list filter | Returns nothing — no code path ever sets `in_progress` on `tb_stock_in`/`tb_stock_out`. |
| IC-EDGE-04 | Physical-count rows in the list | A physical count was submitted with variances | Its `tb_stock_in`/`tb_stock_out` rows appear as `completed`, typed `eop_in` / `eop_out`, **with** stock movements (posted by `submit()`); the `type` filter value `eop_in` / `eop_out` returns only those rows. |
| IC-EDGE-05 | Wastage write-off rows in the list | `POST /wastage-reporting` was called | One `completed` Stock-Out per location with the caller's reason; stock movements show `adjustment_out` from the named lots. |
| IC-EDGE-06 | Stale `doc_version` | Two sessions edit the same draft | Second save/commit fails on the `doc_version` mismatch; reload and retry. Parallel commits of the same draft with the same `doc_version` succeed exactly once (TC-IADJ-800004 / 810005). |
| IC-EDGE-07 | Voided document visibility | A committed document was voided | Today the void soft-deletes the row, so it drops out of the list (including the `Voided` filter) and `GET /:id` answers 404. The 2026-11-23 user ruling declares that disappearance a suspected bug — voided documents must stay visible — pinned TC-IADJ-820001 / 820002 (`test.fail`). |

## 3. References

- Parent overview: [04-test-scenarios](/en/inventory/inventory-adjustment/04-test-scenarios).
- User flow: [03-user-flow-inventory-controller](/en/inventory/inventory-adjustment/03-user-flow-inventory-controller).
- Business rules: [02-business-rules](/en/inventory/inventory-adjustment/02-business-rules) `ADJ_POST_002`–`ADJ_POST_006`, `ADJ_VAL_010`–`ADJ_VAL_015`.
- Cross-link: [inventory](/en/inventory/inventory) — the ledger effect of both commit and void; [inventory/period-end](/en/inventory/inventory/period-end) — drafts block Start Period Close.
