---
title: License Intakes — Lifecycle
description: How an intake moves — the machine push contract (fields, normalization, idempotency, errors, rate limit), the confirm transaction and its write order, and reject.
published: true
date: 2026-12-02T12:08:02.000Z
tags: book/backstage, license-intakes, lifecycle
editor: markdown
dateCreated: 2026-12-02T12:08:02.000Z
---

# License Intakes — Lifecycle

> **At a Glance**
> **Operations:** push (machine) · confirm · reject &nbsp;·&nbsp; **Not in this product:** edit, delete, re-open, reduce/terminate &nbsp;·&nbsp; **Endpoints:** `POST api-system/license-intakes` · `POST api-system/backstage/license-intakes/:id/{confirm,reject}` &nbsp;·&nbsp; **Cross-entity effects:** creates licence rows, may link a BU to a customer

## 1. Overview

```
push ──► pending ──confirm──► confirmed   (licences issued, BU linked to customer if it had none)
                 └─reject───► rejected    (reason kept, nothing issued)
```

There is no edit, delete or re-open. A correction is a new sale with a new `source_sale_id`. Reductions and terminations stay in the license master and are out of scope.

## 2. Push (machine)

`POST /api-system/license-intakes`, headers `x-app-id` (the `license-master` application) and `x-app-secret`. The body is strict: unknown fields, or an optional field sent as `null`, answer 400.

| Field | Type | Rule |
|---|---|---|
| `source_sale_id` | string | Required, 1–128, `^[A-Za-z0-9._:\-/]+$`; the idempotency key |
| `ar_number` | string | Required, 1–30 after trim |
| `customer_hint` | object | Optional `company_name`, `hotel_name`, `account_name` (≤ 255 each); display only |
| `seats` | int | Optional, 0–100000 |
| `module_group_codes` | string[] | Optional, ≤ 50, live active groups of kind `standard` |
| `interface_group_codes` | string[] | Optional, ≤ 50, live active groups of kind `interface` |
| `start_date`, `end_date` | `YYYY-MM-DD` | Required, real calendar days, `end_date` inclusive and not before `start_date` |
| `note` | string | Optional, ≤ 2000 |
| `storage_db_gb`, `storage_file_gb` | int | Optional, 1–1000000 whole GB; stored as bytes |
| `ai_credits_per_month` | int | Optional, 0–1000000; > 0 needs at least one module code |
| `ai_credit_topup` | int | Optional, 1–1000000 |

Something must be sold: `seats ≥ 1`, a group code, a storage figure, or an AI-credit top-up (`LICENSE_INTAKE_NOTHING_SOLD` otherwise). An unknown AR is stored with `customer_id = null` and the response says `ar_found: false`.

**Normalization** before hashing: trim; AR upper-cased; group codes trimmed, de-duplicated and sorted; empty hint fields and note dropped; dates stored as `00:00:00Z`.

**Idempotency** by `source_sale_id` and `payload_hash` (sha256 of the normalized payload):

| Case | Result |
|---|---|
| New `source_sale_id` | 201, `created: true`, `status: pending` |
| Same id, same normalized payload | 200, the existing intake whatever its status, `created: false` |
| Same id, different payload | 409 `LICENSE_INTAKE_SALE_ID_CONFLICT` |

The body's `status` field reads 200 even on a 201; callers should branch on the HTTP status or `data.created`. Rate limit: 60 requests per minute per source IP. A 4xx stores nothing.

> The external contract `../carmen-turborepo-backend/docs/external-api/license-intake.md` predates the storage and AI-credit fields; the DTO above (`license-intake.dto.ts`) is authoritative.

## 3. Confirm

`POST …/license-intakes/:id/confirm` `{ business_unit_id, doc_version, overlap_warning_shown }`, `subscription.approve` (backstage-wide). One transaction:

1. Load the intake; must be `pending` (`LICENSE_INTAKE_NOT_PENDING`). Load the BU (`LICENSE_INTAKE_BU_NOT_FOUND`).
2. Resolve the live customer by AR (`LICENSE_INTAKE_CUSTOMER_MISSING` if none). Link the BU to it if unlinked; refuse if linked elsewhere (`LICENSE_INTAKE_BU_CUSTOMER_MISMATCH`).
3. Re-check every group code is still live, active and of the right kind (`LICENSE_INTAKE_GROUP_UNAVAILABLE`).
4. Compute the overlap overview **before** writing, so the new rows never flag themselves.
5. Write, in this order:

| Step | Written when | Row |
|---|---|---|
| Subscription | Module codes present | `tb_subscription` for the BU's cluster + BU with those groups; `ai_credits_per_month` set on it when > 0 |
| Seat licence | `seats ≥ 1` | `tb_business_unit_license` |
| Interface licences | Interface codes present | One `tb_business_unit_interface_license` per code. Needs a main contract covering its start: the subscription just created, or a live active subscription of the BU (`LICENSE_INTAKE_NO_MAIN_CONTRACT`) |
| Storage licence | A storage figure present | `tb_business_unit_storage_license`, replacing the BU's licence in force |
| AI-credit top-up | `ai_credit_topup` present | `tb_bu_ai_credit_license` (AIC) plus its `topup` ledger row |

6. Flip the intake to `confirmed` with a guarded update (`status = 'pending'` and matching `doc_version`). Zero rows updated rolls everything back with `LICENSE_INTAKE_NOT_PENDING`.

Every produced row carries `license_intake_id`. A licence-number collision (P2002) re-runs the whole transaction; any other failure is not retried.

## 4. Reject

`POST …/license-intakes/:id/reject` `{ reason (1–500, trimmed), doc_version }`, `subscription.approve` (backstage-wide). Guarded update to `rejected` with `rejected_by_id`, `rejected_at`, `reject_reason`. Nothing else is written.

## 5. Cross-entity side effects

| Effect | Owner module |
|---|---|
| New subscription, seat, interface licences | [Licenses](/en/backstage/licenses) |
| Storage licence replaces the one in force; quota re-derived | [Storage Usage](/en/backstage/storage-usage) |
| AIC top-up and monthly quota | [AI Credits](/en/backstage/ai-credits) |
| `tb_business_unit.customer_id` set when it was null | [Customers](/en/backstage/customers) |

## 6. References

- `../carmen-turborepo-backend/apps/backend-gateway/src/common/dto/license-intake/license-intake.dto.ts` (push), `src/license-intakes/license-intake-staff.dto.ts` (confirm, reject)
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/license-intake/{license-intake.service,license-intake.normalize,license-intake-decision.service,license-intake-overlap}.ts`
- `../carmen-turborepo-backend/docs/external-api/license-intake.md`
- `../carmen-turborepo-backend/packages/error-catalog/reference/error-codes.md` (`8150001`–`8150013`)
- [License Intakes](/en/backstage/license-intakes), [Data Model](/en/backstage/license-intakes/data-model)
