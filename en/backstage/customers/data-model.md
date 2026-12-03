---
title: Customers — Data Model
description: tb_customer (AR number unique among live rows, status enum, billing address JSON), the tb_business_unit.customer_id link, list/detail API shapes and the BACKSTAGE_CUSTOMER_* error codes.
published: true
date: 2026-12-02T12:03:41.000Z
tags: book/backstage, customers, data-model
editor: markdown
dateCreated: 2026-12-02T12:03:41.000Z
---

# Customers — Data Model

> **At a Glance**
> **Tables:** `tb_customer` (owned) · `tb_business_unit.customer_id` (FK, owned by Business Units) · `tb_license_intake.customer_id` (FK) &nbsp;·&nbsp; **Enum:** `enum_customer_status` (`active`, `inactive`) &nbsp;·&nbsp; **Delete:** soft (`deleted_at`) &nbsp;·&nbsp; **Concurrency:** `doc_version`

> **Source of truth:** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` and migration `20261029120000_add_customer`.

## 1. Overview

`tb_customer` holds one row per AR profile. It is a reference copy, not a ledger: there are no balances and nothing is posted. Business units point at it through a nullable `customer_id`; license intakes point at it when their AR number resolved to a live customer at push time.

## 2. Entities

### 2.1 `tb_customer`

| Field | Prisma type | Nullable | Description |
|---|---|---|---|
| `id` | `String @db.Uuid` | No | `gen_random_uuid()` |
| `ar_number` | `String @db.VarChar(30)` | No | Trimmed, upper-cased; unique among live rows |
| `company_name` | `String? @db.VarChar(255)` | Yes | |
| `tax_no` | `String? @db.VarChar(30)` | Yes | |
| `billing_address` | `Json?` | Yes | Object with `line1`, `line2`, `city`, `province`, `postal_code`, `country` (the SPA's shape; the service only checks it is an object) |
| `status` | `enum_customer_status` | No | Default `active` |
| `note` | `String?` | Yes | |
| `doc_version` | `Int` | No | Default 0; incremented on update |
| `created_at`, `created_by_id`, `updated_at`, `updated_by_id` | audit | Yes | |
| `deleted_at`, `deleted_by_id` | soft delete | Yes | |

**Constraints:** `@id` on `id`. Partial unique index `customer_ar_number_live_u` on `ar_number` `WHERE deleted_at IS NULL` (SQL only; Prisma cannot express it).
**Indexes:** `customer_status_deleted_at_idx` on `(status, deleted_at)`.

### 2.2 `tb_business_unit.customer_id` (referenced)

Nullable UUID on the business unit, FK to `tb_customer` with `onDelete: SetNull`, index `business_unit_customer_idx`. Full BU model: [Business Units: Data Model](/en/backstage/business-units/data-model).

### 2.3 `tb_license_intake.customer_id` (referenced)

Set at push time when the AR number matches a live customer; `onDelete: SetNull`. On confirm the customer is looked up again by AR, so a customer created after the push still works. See [License Intakes: Data Model](/en/backstage/license-intakes/data-model).

## 3. Relationships

- `tb_customer` 1 : M `tb_business_unit` (a BU has at most one customer)
- `tb_customer` 1 : M `tb_license_intake`

## 4. Enums

| Enum | Values | Meaning |
|---|---|---|
| `enum_customer_status` | `active`, `inactive` | `inactive` = the customer cancelled, per accounting. Informational only |

## 5. API shapes

List `GET api-system/backstage/customers` (standard `page`, `perpage`, `search`, `sort`, `advance`):

```
{
  paginate: { total, page, perpage, pages },
  data: [ { ...tb_customer columns, bu_count } ],
  summary?: { all, active, inactive }      // absent when the aggregate failed
}
```

Detail `GET api-system/backstage/customers/:id` returns the row plus `business_units: [{ id, code, name, cluster_id, cluster_name, is_active }]` (live BUs, ordered by code) and `bu_count`.

Create and update return `{ id, doc_version }`. Writable fields on update: `company_name`, `tax_no`, `billing_address`, `status`, `note`, and `ar_number` (re-checked for duplicates). `id`, `doc_version` and audit columns cannot be written from the payload.

## 6. Error codes

| Code | HTTP | When |
|---|---|---|
| `BACKSTAGE_CUSTOMER_NOT_FOUND` | 404 | Unknown or deleted customer; unlink of a BU not linked to it |
| `BACKSTAGE_CUSTOMER_AR_NUMBER_EXISTS` | 409 | Another live customer has the AR number |
| `BACKSTAGE_CUSTOMER_IN_USE` | 409 | Delete while live BUs are linked |
| `BACKSTAGE_CUSTOMER_BU_LINKED_ELSEWHERE` | 409 | BU linked to another live customer, or a racing link won |
| `BACKSTAGE_CUSTOMER_QUERY_KEY_DENIED` | 400 | A list elsewhere was filtered, sorted or searched by customer fields |
| `COMMON_VALIDATION_FAILED` | 400 | Missing or too-long AR, bad field types, bad `status` |
| `COMMON_DOC_VERSION_REQUIRED` | 400 | Update without `doc_version` |

## 7. Divergences from carmen-backstage SPA shape

No divergences detected against the carmen-backstage `Customer` type as of 2026-12-02. The SPA treats `bu_count` as optional and falls back to 0.

## 8. References

- Prisma: `packages/prisma-shared-schema-backstage/prisma/schema.prisma` (`tb_customer`, `enum_customer_status`, `tb_business_unit.customer_id`)
- Service: `apps/micro-cluster/src/cluster/customer/customer.service.ts`
- Errors: `packages/error-catalog/reference/error-codes.md` (`8140001`–`8140005`)
- SPA: `../carmen-backstage/src/types/index.ts` (`Customer`, `CustomerSummary`), `src/services/customerService.ts`
- [Customers](/en/backstage/customers), [UI Screens](/en/backstage/customers/ui-screens)
