---
title: Test Accounts
description: Which E2E test account to log in as for each Inventory persona page, plus the TEST business units testers work in.
published: true
date: '2026-12-02T11:00:00.000Z'
tags: test-accounts, e2e, qa, inventory, carmen-software
editor: markdown
dateCreated: 2026-12-02T07:45:02.000Z
---

# Test Accounts

> **At a Glance**
> **For:** testers running the scenarios in this book &nbsp;·&nbsp; **Source:** `../carmen-frontend-e2e/tests/test-users.ts`, the specs under `tests/`, and the manual catalogs under `docs/test-cases/`
> **Rule of thumb:** every `03-user-flow-*` / `04-test-scenarios-*` page has a **Login as** line at the top — this page is the reference behind those lines.

## 1. Test accounts

The E2E suite logs in with nine accounts, one per role. Passwords are **not** reproduced in this wiki — get them from `tests/test-users.ts` in the E2E repo.

| Role | Login email | Typical use in the E2E suite |
|---|---|---|
| Requestor | `carmensoftware.dev+requestor@gmail.com` | Creates PRs; the under-privileged account for most permission-denial checks |
| HOD | `carmensoftware.dev+hod@gmail.com` | The only PR approval stage on the TEST BUs (workflow: Create → HOD Approval → Purchase); SR approval; My Approvals |
| Purchase | `carmensoftware.dev+purchase@gmail.com` | Purchasing stage, POs, GRNs, credit notes, SR create/issue, period-end review |
| FC | `carmensoftware.dev+fc@gmail.com` | PO approval stage (`403-po-approver-journey`); GRN / CN approval; PR permission-denial and scope checks only |
| GM | `carmensoftware.dev+gm@gmail.com` | PR high-value reject scope check (`301-pr.spec.ts`) — the TEST BUs have no escalation stage |
| Owner | `carmensoftware.dev+owner@gmail.com` | Not used by any inventory spec today |
| StoreManager | `carmensoftware.dev+storemanager@gmail.com` | Read-only stock views — holds only `stock_out.view`, so the suite does **not** use it for adjustments |
| Budget | `carmensoftware.dev+budget@gmail.com` | PR view-denial checks; AP payment approvals |
| Admin | `carmensoftware.dev+admin@gmail.com` | Master data, inventory adjustment, physical count, spot check, setup — bypasses permission checks |

Older wiki pages and specs cite `<role>@blueledgers.com`; those are aliases of the addresses above (`tests/fixtures/auth.paths.ts`).

## 2. Test business units

| BU code | Cost method | Note |
|---|---|---|
| `BU-GR2VYNKQ` | average | Default — use this unless a page says otherwise |
| `BU-96EAT3GX` | fifo | For FIFO costing scenarios |
| `BU-0706T34Y` | average_per_location | For per-location average costing scenarios |

All nine accounts work in all three TEST BUs.

> ⚠️ **Shared with automation.** These BUs are rebuilt by `bun run data:reset --bu <code|all>` and the period-close suite (`9xx-period-close-*`) changes them in ways that are partly irreversible. Data you create by hand can be wiped or shifted by an automated run — note document numbers before relying on them. The E2E suite targets the frontend at `E2E_BASE_URL` (default `http://localhost:3000`); no shared environment is defined in the E2E repo.

The opt-in `movement` and `period-close` suites use a **separate** account set (`admin@`, `requestor@`, `purchase@`, `hod@`, `fc@carmen.com`) on the CARMEN-AVG / CARMEN-FIFO BUs (`tests/movement-users.ts`). Pages in this book use the nine accounts above unless they say otherwise.

> **`BLAVG` is a stale BU name.** Older E2E test titles, annotations, helper comments and the persona docs in the E2E repo (`docs/persona-doc/`) say "BU = BLAVG". The test accounts are not in a BLAVG business unit: they work in the TEST BUs above, and the suite points `BU_CODE` at `BU-GR2VYNKQ`. Read "BLAVG" as `BU-GR2VYNKQ`. `SEED_BU_CODE=BLAVG` in `.env.example` is ignored by `data:reset`, which always uses a TEST BU and its admin account.

## 3. Persona → account map

"No dedicated test account" means the persona has no matching role in current source (correction / status pages) or is an external party with no login. Where the function exists but no persona-specific account does, the map names **Admin** — it can perform the actions, but because it bypasses permission checks it **cannot** be used to test permission rows.

| Module | Persona | Login as | Basis | Notes |
|---|---|---|---|---|
| costing | auditor | No dedicated test account | Correction page (2026-07-22) — targeted surfaces have no source backing | — |
| costing | finance | No dedicated test account | Correction page (2026-07-22) — no Finance role or permission key exists | — |
| costing | inventory-controller | No dedicated test account | Correction page (2026-07-22) | Costing behaviour is exercised through the adjustment and GRN flows (Admin / Purchase) |
| good-receive-note | audit-config | No dedicated test account | Correction page — no GRN config console or RBAC panel | — |
| good-receive-note | finance | No dedicated test account | Status page — no Finance persona or screen in GRN | AP Invoice from GRN is tested as Admin (`805-ap-from-grn.spec.ts`) |
| good-receive-note | purchaser | Purchase | `501-grn.spec.ts` (`purchaseTest`) | Approval steps use FC |
| good-receive-note | receiver | Purchase | `501-grn.spec.ts` — receive / commit run as Purchase | No store-keeper account is used for GRN |
| inventory | audit-config | No dedicated test account | Correction page (2026-07-15) | — |
| inventory | finance | No dedicated test account | Correction page (2026-07-15) | — |
| inventory | inventory-controller | Purchase | `900-period-end.spec.ts` — list / review as Purchase | Permission-denial rows use Requestor; activity log uses Admin |
| inventory | store-keeper | Purchase | `501-grn`, `601-cn`, `701-sr` specs — stock-moving documents run as Purchase | — |
| inventory-adjustment | audit-config | No dedicated test account | Correction notice | Reason-code master is tested as Admin (`031-adjustment-type.spec.ts`) |
| inventory-adjustment | finance | No dedicated test account | Correction notice — no Finance approval queue | — |
| inventory-adjustment | inventory-controller | Admin | `731` / `732-inventory-adjustment*.spec.ts` — Admin, because StoreManager has only `stock_out.view` | No dedicated account; Admin can't test permission rows |
| inventory-adjustment | store-keeper | Admin | Same as inventory-controller (same permission and screen) | No dedicated account |
| physical-count | audit-config | No dedicated test account | Confirmed-absent persona group | — |
| physical-count | count-lead | Admin | Manual catalog `docs/test-cases/750-physical-count.md` (Admin) — no Playwright spec | No dedicated account |
| physical-count | counter | Admin | Same catalog as count-lead | No dedicated account |
| product | product-admin | Admin | `101-product-category.spec.ts`, `044-eco.spec.ts` (Admin) | — |
| product | purchaser | Purchase | `101-product-category.spec.ts`, `301-pr.spec.ts` — read-only catalogue use | — |
| product | store-keeper | Purchase | `501-grn`, `701-sr` specs — product lookups during receiving / issue | Read-only |
| purchase-order | audit-config | No dedicated test account | No PO config workbench in current source | — |
| purchase-order | finance | FC | `601-cn.spec.ts`, `403-po-approver-journey.spec.ts` (`fcTest`) | Page marks Finance as unconfirmed as a distinct persona |
| purchase-order | procurement-manager | FC | `403-po-approver-journey.spec.ts` (`fcTest`) | Workflow-stage approver |
| purchase-order | purchaser | Purchase | `401-po`, `402-po-purchaser-journey` specs | — |
| purchase-order | receiver | Purchase | `401-po.spec.ts` | — |
| purchase-order | vendor | No dedicated test account | External party — no Carmen Blue login | — |
| purchase-request | approver | HOD | `303-pr-approver-journey.spec.ts` (`hodTest`) | TEST BU PR workflow has one approval stage (HOD); FC / GM / Budget appear only in permission and scope checks |
| purchase-request | audit-config | No dedicated test account | No PR config workbench in current source | — |
| purchase-request | procurement-manager | GM | `301-pr.spec.ts` (`gmTest`) | High-value reject scope only (`301-pr.spec.ts`); no escalation stage on the TEST BUs |
| purchase-request | purchaser | Purchase | `304-pr-purchaser-journey.spec.ts` (`purchaseTest`) | — |
| purchase-request | requestor | Requestor | `302-pr-creator-journey`, `311-pr-returned-flow` specs (`requestorTest`) | — |
| recipe | audit-config | Admin | `110`, `111`, `121`, `131` master-data specs (Admin) | — |
| recipe | chef | Admin | Manual catalog `docs/test-cases/120-recipe.md` (Admin) — no recipe spec | No dedicated account |
| recipe | cost-controller | Admin | Same catalog | No dedicated account |
| recipe | outlet-manager | Admin | Same catalog | No dedicated account; read-only persona |
| recipe | procurement-fb-ops | Admin | Same catalog | No dedicated account |
| spot-check | audit-config | No dedicated test account | Confirmed-absent persona group | — |
| spot-check | counter | Admin | Manual catalog `docs/test-cases/760-spot-check.md` (Admin) — no Playwright spec | No dedicated account |
| spot-check | inventory-controller | Admin | Same catalog | No dedicated account |
| store-requisition | approver | HOD | `701-sr.spec.ts` (`hodTest`) | Higher stages per the SR workflow |
| store-requisition | audit-config | No dedicated test account | Largely unconfirmed persona group | — |
| store-requisition | fulfiller | Purchase | `720-stock-issue.spec.ts` — issue stage as Purchase | — |
| store-requisition | receiver | No dedicated test account | Unconfirmed as a distinct persona | — |
| store-requisition | requester | Purchase | `701-sr.spec.ts` — create / save / submit run as Purchase | Requestor is used for permission-denial rows |
| vendor-pricelist | audit-config | No dedicated test account | Correction page | — |
| vendor-pricelist | finance | No dedicated test account | Correction page | — |
| vendor-pricelist | purchaser | Purchase | `150-vendor`, `159-pl` specs (Purchase) | Templates (`160-pl-template`) use Admin |
| vendor-pricelist | vendor | No dedicated test account | External — token-authenticated portal only | — |

## 4. Edge Cases

| Case | What to do |
|---|---|
| Multi-stage approval | The TEST BUs' PR workflow is Create → HOD Approval → Purchase. Scenarios with more approval stages need a BU whose workflow is configured with them; log in as each stage's user in turn — the scenario row names the account when it differs from the page's |
| Permission-denial scenario | Use the account the row names (usually Requestor). Never use Admin — it bypasses permission checks |
| Persona mapped to Admin | Fine for happy-path and validation rows; permission rows can't be exercised until a dedicated account exists |
| Correction / status page | No account — the page documents what does **not** exist |
| `bann@`, `pa@`, `sk@blueledgers.com` in older rows | No current test account maps to these; use the page's Login-as account |
| Scenario depends on cost method | Switch to the matching TEST BU (§2) |
| An E2E test or persona doc says "BU = BLAVG" | Stale name — use `BU-GR2VYNKQ` (§2). If many cases fail at once, open the failure screenshot before blaming the BU |

## 5. Recommendations

- When a new persona page is added, add its row to §3 and a Login-as line to the page in the same change.
- When the E2E suite gains a dedicated account (e.g. a store-keeper or physical-count role), replace the Admin rows above so permission rows become testable.
- Run `bash scripts/check_login_as.sh en` (and `th`, `parity`) before opening a PR that touches persona pages.
