---
title: License Intakes — Data Model
description: tb_license_intake (status enum, raw and normalized payload, decision columns, storage and AI-credit figures), the license_intake_id carrier column on five licence tables, and the LICENSE_INTAKE_* error codes.
published: true
date: 2026-12-02T12:08:02.000Z
tags: book/backstage, license-intakes, data-model
editor: markdown
dateCreated: 2026-12-02T12:08:02.000Z
---

# License Intakes — Data Model

> **At a Glance**
> **Tables:** `tb_license_intake` (owned) · `license_intake_id` on `tb_subscription`, `tb_business_unit_license`, `tb_business_unit_interface_license`, `tb_business_unit_storage_license`, `tb_bu_ai_credit_license` &nbsp;·&nbsp; **Enum:** `enum_license_intake_status` &nbsp;·&nbsp; **Delete:** never &nbsp;·&nbsp; **Concurrency:** `doc_version` + guarded status flip

> **Source of truth:** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma`; migrations `20261029140000_add_license_intake` and `20261030090000_license_intake_carrier`.

## 1. Overview

One row per pushed sale. The row keeps both the raw body as received and the normalized fields the queue and confirm use. Rows are never deleted — rejection is a status — so `source_sale_id` is a plain unique column. The link to produced licences is held on the licence rows (`license_intake_id`), queryable both ways.

## 2. Entities

### 2.1 `tb_license_intake`

| Field | Prisma type | Nullable | Description |
|---|---|---|---|
| **Identity** | | | |
| `id` | `String @db.Uuid` | No | |
| `source_sale_id` | `String @db.VarChar(128)` | No | Unique (`license_intake_source_sale_id_u`) |
| `ar_number` | `String @db.VarChar(64)` | No | Normalized |
| `customer_id` | `String? @db.Uuid` | Yes | Resolved at push; FK `tb_customer`, `onDelete: SetNull` |
| `customer_hint` | `Json?` | Yes | `company_name`, `hotel_name`, `account_name` |
| **What was sold** | | | |
| `seats` | `Int?` | Yes | |
| `module_group_codes` | `String[]` | No | Default `[]` |
| `interface_group_codes` | `String[]` | No | Default `[]` |
| `storage_db_bytes`, `storage_file_bytes` | `BigInt?` | Yes | Pushed as whole GB |
| `ai_credits_per_month` | `Int?` | Yes | Monthly quota for the subscription it creates |
| `ai_credit_topup` | `Int?` | Yes | One-off, non-expiring |
| `start_date`, `end_date` | `DateTime @db.Timestamptz(6)` | No | Calendar days at 00:00Z; end inclusive |
| `note` | `String?` | Yes | |
| `raw_payload` | `Json` | No | Body as received |
| `payload_hash` | `String @db.Char(64)` | No | sha256 of the normalized payload |
| **Decision** | | | |
| `status` | `enum_license_intake_status` | No | Default `pending` |
| `business_unit_id` | `String? @db.Uuid` | Yes | Set on confirm |
| `confirmed_by_id`, `confirmed_at` | | Yes | |
| `rejected_by_id`, `rejected_at`, `reject_reason` | | Yes | |
| `overlap_warning_shown` | `Boolean?` | Yes | As sent by the confirming client |
| **Audit** | | | |
| `doc_version` | `Int` | No | Default 0 |
| `created_at`, `created_by_id`, `updated_at`, `updated_by_id` | | Yes | `created_by_id` is the license master's system user |

**Indexes:** `license_intake_status_created_at_idx` `(status, created_at)`, `license_intake_customer_idx` `(customer_id)`.

### 2.2 The carrier column

`license_intake_id String? @db.Uuid` (nullable FK, `onDelete: NoAction`) on five licence tables. `NULL` means the row was created by hand or by a migration.

| Table | Added by |
|---|---|
| `tb_subscription`, `tb_business_unit_license`, `tb_business_unit_interface_license` | `20261030090000_license_intake_carrier` |
| `tb_business_unit_storage_license` | `20261105090000_add_bu_storage_license` (see [Licenses: Data Model](/en/backstage/licenses/data-model)) |
| `tb_bu_ai_credit_license` | `20261119090000_add_ai_credit` (see [AI Credits: Data Model](/en/backstage/ai-credits/data-model)) |

## 3. Relationships

- `tb_customer` 1 : M `tb_license_intake`
- `tb_business_unit` 1 : M `tb_license_intake` (confirmed target)
- `tb_license_intake` 1 : M each of the five licence tables
- Four `tb_user` relations: created, updated, confirmed, rejected by

## 4. Enums

| Enum | Values |
|---|---|
| `enum_license_intake_status` | `pending`, `confirmed`, `rejected` |

## 5. Detail and overview shapes

`GET …/license-intakes/:id` returns the row plus `customer`, `module_groups` / `interface_groups` (resolved names), `suggested_business_units` (`id`, `code`, `name`, `cluster_name`), `produced` (`subscriptions`, `seats`, `interfaces`, `storage`, `ai_credit`, each with id and licence number) and the deciding users.

`GET …/:id/business-units/:buId/licenses` returns the BU's live, not-yet-expired `seats`, `subscriptions` and `interfaces`, each with an `overlaps` flag, the storage licence in force, and `any_overlap`. "Not yet expired" means `end_date + 1 day > now` (end dates are inclusive).

## 6. Error codes

| Code | HTTP | When |
|---|---|---|
| `LICENSE_INTAKE_SALE_ID_CONFLICT` | 409 | Same sale id, different payload |
| `LICENSE_INTAKE_INVALID_GROUP_CODES` | 400 | Unknown, wrong-kind or inactive code at push (`params.field`, `params.codes`, `params.reason`) |
| `LICENSE_INTAKE_NOTHING_SOLD` | 400 | Nothing sold |
| `LICENSE_INTAKE_DATE_RANGE_INVALID` | 400 | `end_date` before `start_date` |
| `LICENSE_INTAKE_CALLER_NOT_ALLOWED` | 401 | App not allowed to push, or no bound system user |
| `LICENSE_INTAKE_NOT_FOUND` | 404 | Unknown intake |
| `LICENSE_INTAKE_NOT_PENDING` | 409 | Already decided, stale `doc_version`, or lost a race |
| `LICENSE_INTAKE_BU_NOT_FOUND` | 404 | Chosen BU missing |
| `LICENSE_INTAKE_CUSTOMER_MISSING` | 400 | No live customer for the AR at confirm |
| `LICENSE_INTAKE_BU_CUSTOMER_MISMATCH` | 409 | BU linked to another customer |
| `LICENSE_INTAKE_GROUP_UNAVAILABLE` | 400 | A code stopped being usable after the push |
| `LICENSE_INTAKE_NO_MAIN_CONTRACT` | 400 | No subscription covers an interface's start date |
| `LICENSE_INTAKE_SCOPE_DENIED` | 403 | The caller's grant is cluster-scoped, not backstage-wide |

## 7. Divergences from carmen-backstage SPA shape

No divergences detected against the carmen-backstage `LicenseIntake` / `IntakeDetail` types as of 2026-12-02. The SPA reads `created_at` and falls back to `audit.created.at`.

## 8. References

- Prisma: `schema.prisma` (`tb_license_intake`, `enum_license_intake_status`)
- `apps/micro-cluster/src/cluster/license-intake/license-intake-queue.service.ts` — list allow-lists, summary, detail, BU overview
- `packages/error-catalog/reference/error-codes.md` (`8150001`–`8150013`)
- [License Intakes](/en/backstage/license-intakes), [Lifecycle](/en/backstage/license-intakes/lifecycle), [UI Screens](/en/backstage/license-intakes/ui-screens)
