---
title: AI Credits — Data Model
description: tb_bu_ai_credit_license (AIC top-ups), tb_bu_ai_credit_balance (lock row), tb_bu_ai_credit_reservation and the append-only tb_bu_ai_credit_ledger, plus tb_subscription.ai_credits_per_month, endpoints and AI_CREDIT_INSUFFICIENT.
published: true
date: 2026-12-02T12:12:54.000Z
tags: book/backstage, ai-credits, data-model
editor: markdown
dateCreated: 2026-12-02T12:12:54.000Z
---

# AI Credits — Data Model

> **At a Glance**
> **Tables:** `tb_bu_ai_credit_license` · `tb_bu_ai_credit_balance` · `tb_bu_ai_credit_reservation` · `tb_bu_ai_credit_ledger` (owned) · `tb_subscription.ai_credits_per_month` (column on Licenses) &nbsp;·&nbsp; **Migration:** `20261119090000_add_ai_credit` &nbsp;·&nbsp; **Ledger:** append-only, signed

> **Source of truth:** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` and `packages/prisma-shared-schema-backstage/src/ai-credit.ts` (balance and split helpers).

## 1. Overview

The balance is never stored as a number; it is derived from the ledger and the subscriptions each time. `tb_bu_ai_credit_balance` exists only as a per-BU row to lock (`SELECT … FOR UPDATE`) so concurrent reservations for one BU serialize.

## 2. Entities

### 2.1 `tb_bu_ai_credit_license` — top-up licences

| Field | Description |
|---|---|
| `id`, `license_number` | `AIC-YYMM-####`; partial unique among live rows |
| `business_unit_id` | |
| `credits` | Int, CHECK `credits >= 1` |
| `reference_no`, `note` | Optional |
| `license_intake_id` | Set when issued by a [License Intake](/en/backstage/license-intakes) confirm |
| `doc_version`, audit, `deleted_at` / `deleted_by_id` | Void = soft delete (needs `doc_version`) |

### 2.2 `tb_bu_ai_credit_balance`

One row per BU (`business_unit_id` unique). Lock target only.

### 2.3 `tb_bu_ai_credit_reservation`

| Field | Description |
|---|---|
| `business_unit_id`, `idempotency_key` | Unique together — a retried reserve returns the same reservation |
| `feature`, `ref_type`, `ref_id` | What the credits are for |
| `credits`, `from_monthly`, `from_topup` | Requested amount and its split |
| `month` | `Char(7)`, Bangkok `YYYY-MM` |
| `status` | `pending`, `committed`, `released` |
| `expires_at`, `release_reason`, `credits_actual` | Expiry for abandoned reservations; actual pages on commit |

### 2.4 `tb_bu_ai_credit_ledger` — append-only

| Field | Description |
|---|---|
| `credits` | Signed |
| `entry_type` | `debit`, `topup`, `topup_void`, `adjust` |
| `pool` | `monthly`, `topup` |
| `month`, `feature`, `ref_type`, `ref_id` | |
| `reservation_id`, `license_id` | Links back |
| `reason` | Required for `adjust` |

### 2.5 `tb_subscription.ai_credits_per_month`

`Int?` on the subscription. The BU's monthly quota is the maximum over its live, active, in-period subscriptions (see [AI Credits](/en/backstage/ai-credits) §3.1).

## 3. Endpoints

| Endpoint | Guard |
|---|---|
| `GET /api-system/business-units/:buId/ai-credit` | Keycloak; scope checked in micro-cluster |
| `GET …/ai-credit/ledger` (filters `entry_type`, `feature`, `month`) | Same |
| `GET …/ai-credit/licenses` | Same |
| `POST …/ai-credit/licenses` | `subscription.manage`, backstage-wide |
| `DELETE …/ai-credit/licenses/:id?doc_version=` | `subscription.manage`, backstage-wide |
| `POST …/ai-credit/adjustments` | `subscription.manage`, backstage-wide |
| `GET /api-system/backstage/ai-credit/summary` | Keycloak; scope checked in micro-cluster |
| `POST /api/internal/ai-credit/expire-reservations` | `InternalJobGuard` (cron `ai_credit_expire`) |

## 4. Error codes

| Code | HTTP | When |
|---|---|---|
| `AI_CREDIT_INSUFFICIENT` | 402 | A reserve asks for more than `available` (`params.requested`, `params.available`) |

## 5. References

- Prisma: `tb_bu_ai_credit_*` models; migration `20261119090000_add_ai_credit`
- `apps/micro-cluster/src/cluster/ai-credit/ai-credit.service.ts`
- [AI Credits](/en/backstage/ai-credits)
