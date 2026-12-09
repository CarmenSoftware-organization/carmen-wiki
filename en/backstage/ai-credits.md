---
title: AI Credits
description: Per-BU AI credit — a monthly quota carried on subscriptions plus non-expiring top-up licences (AIC), spent by OCR features. Hidden by default behind the license_ai_credit flag; no menu row of its own.
published: true
date: 2026-12-09T13:00:00.000Z
tags: book/backstage, ai-credits
editor: markdown
dateCreated: 2026-12-02T12:12:54.000Z
---

# AI Credits

> **Hidden by default.** Every AI-credit surface in Backstage is wrapped in the feature flag **`license_ai_credit`**, whose default is **`hide`** (owner decision 2026-11-19: hidden until an OCR feature actually consumes credit). With the flag at its default you will not see any of the screens below. Switch it to `active` on [Feature Flags](/en/backstage/feature-flags) in a test environment before testing. The backend endpoints and tables exist regardless of the flag.

**AI credit** is the per-business-unit allowance that paid AI features (OCR) spend, one credit per page. A BU's credit comes from two pools: a **monthly quota** set on its subscriptions, which resets every calendar month and never rolls over, and **top-up licences** (`AIC-YYMM-####`) that never expire.

> **At a Glance**
> **Flag:** `license_ai_credit` (default `hide`) &nbsp;·&nbsp; **Nav:** none — surfaces live inside other modules &nbsp;·&nbsp; **Keys:** reads scope-checked in micro-cluster; issue, void and adjust need backstage-wide `subscription.manage` &nbsp;·&nbsp; **API:** `api-system/business-units/:buId/ai-credit` · `GET api-system/backstage/ai-credit/summary` &nbsp;·&nbsp; **Tables:** `tb_bu_ai_credit_license`, `_balance`, `_reservation`, `_ledger`

## 1. Overview

There is no AI Credits page or menu row. The module shows up as five surfaces, all hidden while the flag is not `active`:

| Surface | Where | What it does |
|---|---|---|
| **AI credit** tab | [Licenses](/en/backstage/licenses) `?tab=ai-credit` (`AiCreditSummaryTable`) | Fleet table: BU, cluster, monthly used / quota, top-up remaining, available, Low badge; CSV |
| **AI credit** card | [Business Units](/en/backstage/business-units) edit → Licenses tab (`BusinessUnitAiCreditCard`) | Balance, AIC licences (issue, void), adjustment dialog, ledger filtered by type, feature and month, CSV |
| **AI credit alerts** card | [Backstage Config](/en/backstage/backstage-config) (`AiCreditConfigCard`) | `ai_credit.low_threshold` (default 100) |
| **AI credits / month** field | Subscription form ([Licenses](/en/backstage/licenses)) | Sets `tb_subscription.ai_credits_per_month` |
| AI credit row | [License Intakes](/en/backstage/license-intakes) detail | `ai_credits_per_month` and `ai_credit_topup` of a sale |

## 2. Business Context

OCR features in Carmen BLUE (`ocr_grn_po_match`, `ocr_ap_invoice`, `ocr_payment_reconcile`) cost money per page. Credits let the sale decide how much each BU may use: a recurring monthly allowance bundled with the subscription, plus one-off top-ups for heavy months. Design spec: `../carmen-backstage/docs/superpowers/specs/2026-11-19-ai-credit-license-design.md`.

## 3. Key Concepts

### 3.1 Balance

```
monthly_quota     = MAX(ai_credits_per_month) over the BU's subscriptions
                    that are not deleted, status active,
                    start_date <= now and end_date > now      (none → 0)
month             = Asia/Bangkok calendar month, "YYYY-MM"
monthly_used      = monthly-pool debits this month + pending reservations' monthly part
monthly_remaining = max(0, monthly_quota - monthly_used)
topup_remaining   = sum of all top-up-pool ledger rows (topup, topup_void, adjust, debits)
                    - pending reservations' top-up part                          (may go negative)
available         = monthly_remaining + max(0, topup_remaining)
low               = BU is entitled (quota > 0 or any top-up ever) and available < low_threshold
```

### 3.2 Spending and refunds

A feature **reserves** credits before work (idempotent per BU on `idempotency_key`), then **commits** the actual pages used or **releases** the reservation. Spending draws monthly credits first, then top-up; refunds go back to top-up first. Pending reservations expire through the `ai_credit_expire` cron job (`*/5 * * * *`). Reserve, commit and release are internal RPCs, not REST. Too little credit answers `402 AI_CREDIT_INSUFFICIENT`.

### 3.3 Top-up licences and adjustments

A top-up licence carries `credits ≥ 1`, never expires, and adds to the top-up pool. Its credits cannot be edited — void it and issue a new one. Voiding takes its credits back out even if they were already spent, which is why `topup_remaining` can go negative. An **adjustment** adds or removes credits from the top-up pool only and needs a reason.

## 4. Permissions

| Operation | Rule |
|---|---|
| Read balance, ledger, licences, fleet summary | No gateway permission key; micro-cluster limits the scope — backstage admins see every BU, cluster admins their own cluster's BUs |
| Issue top-up, void, adjust | `subscription.manage`, backstage-wide (`BackstageWidePermissionGuard`) |
| Low threshold | Backstage Config edit rights |

## 5. Edge Cases

| Case | Behaviour |
|---|---|
| Flag at default `hide` | No AI-credit UI anywhere; intakes and subscriptions still store and issue AI credit |
| **Subscription's last day** (observed) | The quota query uses `end_date > now`, but subscriptions store `end_date` at 00:00Z and treat it as inclusive (still active until `end_date + 1 day`). On the last day the subscription shows active while the BU's monthly AI quota reads 0 |
| Several active subscriptions | The quota is the **maximum** of their `ai_credits_per_month`, not the sum |
| Month boundary | Unused monthly credit is lost at Bangkok midnight on the 1st |
| Void after spending | `topup_remaining` goes negative; `available` floors it at 0 |
| Balance exactly at the threshold | Code flags low only when `available < low_threshold`; the config card text says "falls to or below" |

No e2e spec covers AI credit.

## 6. Related Modules

- [Licenses](/en/backstage/licenses) — AI credit tab, subscription field.
- [Business Units](/en/backstage/business-units) — per-BU AI credit card.
- [Backstage Config](/en/backstage/backstage-config) — `ai_credit.low_threshold`.
- [Feature Flags](/en/backstage/feature-flags) — `license_ai_credit`.
- [License Intakes](/en/backstage/license-intakes) — sales carrying monthly quota and top-up.
- [Cronjobs](/en/backstage/cronjobs) — `ai_credit_expire`.

## 7. References

- `../carmen-backstage/src/pages/licenses/AiCreditSummaryTable.tsx`, `src/pages/businessUnitEdit/BusinessUnitAiCreditCard.tsx`, `src/pages/backstageConfig/AiCreditConfigCard.tsx`
- `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/backstage_ai-credits/backstage_ai-credits.controller.ts`, `src/ai-credit/ai-credit-internal.controller.ts`
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/ai-credit/ai-credit.service.ts`, `packages/prisma-shared-schema-backstage/src/ai-credit.ts`
- Re-checked against `carmen-backstage` `d0ee59d1` and `carmen-turborepo-backend` `0439c1646` (2026-12-02).

## 8. Pages in This Module

- [Data Model](/en/backstage/ai-credits/data-model) — the four tables, enums, endpoints and error code.
