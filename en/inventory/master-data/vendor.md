---
title: Vendor
description: Suppliers and their addresses, contacts, and business-type taxonomy — the counterparty on every procurement document.
published: true
date: '2026-12-02T10:30:00.000Z'
tags: master-data, vendor, configuration, carmen-software
editor: markdown
dateCreated: 2026-05-16T08:00:00.000Z
---

# Vendor

> **At a Glance**
> **Owner:** Product Admin &nbsp;·&nbsp; **Tables:** `tb_vendor`, `tb_vendor_address`, `tb_vendor_contact`, `tb_vendor_business_type`, `tb_certificate` + `tb_vendor_certificate` &nbsp;·&nbsp; **Used by:** PR, PO, GRN, pricelist, RFQ &nbsp;·&nbsp; The supplier record — defaults tax profile, credit term, and currency onto procurement documents.

![Vendor screen](/screenshots/master-data/vendor.png)

![Vendor detail screen](/screenshots/master-data/vendor-detail.png)

**Seen as other test accounts** — see [test accounts](/en/inventory/test-accounts) for the logins.

![New vendor as StoreManager](/screenshots/vendor/new--StoreManager.png)
*StoreManager: the new-vendor form opens, but **Payment Type**, **WHT Form** and **WHT Service Type** show an error state and **Create** stays disabled.*

## 1. What & Who

**Vendors** are external counterparties the property buys from. The vendor record is the join point between procurement (PR → PO → GRN), the pricelist workflow (RFQ → pricelist → comparison), and accounting (tax profile, credit terms, payment). Four tables make up the entity: **core** `tb_vendor` (identity + tax linkage), **multiple addresses** in `tb_vendor_address`, **multiple contacts** in `tb_vendor_contact`, and a **taxonomy** of business types in `tb_vendor_business_type`.

The vendor record snapshots the **tax profile** at the vendor level so documents get sensible defaults that lines can still override. **Maintained by** Product Admin; **read by** every procurement and pricelist flow.

## 2. Common Tasks

| Task | Where | Notes |
|---|---|---|
| Add a vendor | Master Data → Vendor → **New** | Required: `code`, `name`; pick `tax_profile_id` and business types |
| Add address | Vendor detail → Addresses tab | At most one of each `address_type` per vendor |
| Add contact | Vendor detail → Contacts tab | One contact per vendor may be `is_primary = true` |
| Maintain business types | Master Data → Vendor Business Type | Separate list screen; references stored as JSON `[{id, name}]` on the vendor |
| Set rating, tax ID, branch no. | Vendor form (`vendor-rating.tsx`, General) | `rating` 1-5 (null = not rated), `tax_no` (max 20 chars in the form), `branch_no` (max 10); list sorting by rating puts NULLs last |
| Set the AP posting account | Vendor form -> AP account picker | `ap_chart_of_accounts_id`; sent only when changed. Must be an active, postable [chart-of-accounts](/en/inventory/master-data/chart-of-accounts) row, else `422 GL_ACCOUNT_NOT_POSTABLE` (shown under the field). Not read by account mapping (AP rows take their own override only) |
| Set default currency / credit term | **API only** - `default_currency_id`, `credit_term_id` on create/update | Server looks up the currency / credit term (`CURRENCY_NOT_FOUND`, `CREDIT_TERM_NOT_FOUND`) and overwrites the snapshot columns `default_currency_code`, `credit_term_name`, `credit_term_days` (client-supplied snapshots are ignored when an id is given; `null` clears them). The form has no field for them |
| Comment / attach files | Vendor detail -> comment sheet (`EntityCommentSheet`, `use-vendor-comments.ts`) | Shown only on an existing vendor |
| Print | **Print** button on the vendor form (`PrintDocumentButton`, template `VENDOR_DETAIL_TEMPLATE_ID`) | Vendor Detail Report for that vendor |
| Deactivate | Toggle `is_active` | Hidden from new pickers; historical docs unchanged |
| Change tax profile | Edit dialog | Snapshots new `tax_rate`; does NOT retro-edit historical documents |

The vendor list search-and-filter shape, same generic pattern as every other master-data list:

```mermaid
flowchart TD
    Start(["User enters search text"]) --> Submit["Press Enter / click search"]
    Submit --> Query["Query vendors with combined search + filter params"]
    Query --> Display["Display results"]
    Display --> UserAction{"User action"}
    UserAction -->|"Select vendor"| OpenProfile["Open vendor detail"]
    UserAction -->|"Change filters"| Query
    UserAction -->|"New search"| Start
```

> Diagram adapted from `carmen/docs/app/vendor-management/vendor-directory/FD-vendor-directory.md` · verified against `carmen-frontend/routes/vendor-management/vendor/vendor-component.tsx:189-191`, `components/search-input.tsx:36-44` (2026-09-28) · Changes: dropped the source's result caching, relevance-score ranking, permission-based row filtering, 100-result cap, and search-term highlighting — none evidenced; replaced the source's "Debounce 300ms" with the real `SearchInput` behaviour (submits only on Enter or a click on the search button, no debounce); the real list uses the same generic `ListToolbar` / `useDataGridState` search + filter pattern as every other master-data list.

## 3. Validation & Errors

| Symptom / Message | Cause | Action |
|---|---|---|
| `409 VENDOR_CODE_ALREADY_EXISTS` - "Vendor code already exists" | Duplicate vendor code on create or update (error-catalog code since 2026-10) | Pick a different code |
| "Address type already exists for this vendor" | Second address of same `address_type` attempted (DB-unique on `(vendor_id, address_type, deleted_at)`) | Edit the existing one instead |
| **Unconfirmed** — no delete guard found | `vendors.service.ts`'s `delete()` is an unconditional soft-delete (wrapped in a transaction whose vendor-contact/address cascade-delete lines are commented out) with no check for PR/PO/GRN/pricelist references | A prior version of this page asserted "cannot delete — referenced by documents" as an enforced error; treat it as **not enforced** until re-verified |
| "Vendor has no active contact" warning | All contacts inactive or deleted | Add or reactivate at least one contact |
| "Cannot have two primary contacts" | Two rows with `is_primary = true` | Toggle off the old primary first |

## 4. Edge Cases

- **Tax-profile change** does not retro-edit existing documents; the snapshot on each line stays as posted.
- **Business-type rename** — `tb_vendor.business_type` JSON stores `{id, name}` array; vendors keep the old name until a maintenance job refreshes them.
- **Primary contact invariant** is app-enforced, not DB.
- **Address types** — `contact_address`, `mailing_address`, `register_address`; at most one of each per vendor.
- **Addresses/contacts soft-delete independently** but each vendor should retain at least one active contact.

---

## 5. Data Model (Dev)

Source: tenant schema.

### 5.1 `tb_vendor`

| Field | Prisma Type | Nullable | Description |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `code` | `String @db.VarChar` | No | Short vendor code. |
| `name` | `String @db.VarChar` | No | Display name. |
| `description` | `String? @db.VarChar` | Yes | Free text. |
| `note` | `String? @db.VarChar` | Yes | Internal note. |
| `business_type` | `Json? @db.JsonB` | Yes | Array of `{id, name}` refs to `tb_vendor_business_type` (default `[]`). |
| `tax_profile_id` | `String? @db.Uuid` | Yes | Default tax profile for documents. |
| `tax_profile_name` | `String? @db.VarChar` | Yes | Denormalised display copy. |
| `tax_rate` | `Decimal? @db.Decimal(15, 5)` | Yes | Snapshotted rate at link time (default `0`). |
| `is_active` | `Boolean?` | Yes | Active flag. |
| `latitude` / `longitude` | `Decimal? @db.Decimal(10,7)` / `Decimal? @db.Decimal(11,7)` | Yes | Vendor site coordinates; no frontend field found that reads or writes them this pass. |
| `tax_no` | `String? @db.VarChar` | Yes | Tax identification number (Thai 13-digit, format not enforced because foreign vendors differ). Indexed (`vendor_tax_no_idx`). Added 2026-09-09 (`20260909203000_add_vendor_tax_branch_rating`). |
| `branch_no` | `String? @db.VarChar` | Yes | Branch number; `"00000"` = head office. Kept as a string because leading zeros are significant. Added 2026-09-09. |
| `rating` | `Int?` | Yes | Manual 1–5 rating, `null` = not rated. DB `CHECK "vendor_rating_chk" (rating BETWEEN 1 AND 5)` plus DTO `z.number().int().min(1).max(5)` (`vendors.dto.ts:55`). Added 2026-09-09. **API-only so far** — `types/vendor.ts` and `routes/vendor-management/vendor/` have no field for any of the three (grep `tax_no|branch_no|rating` → 0 hits). |
| `default_currency_id`, `default_currency_code` | `UUID?`, `VarChar(3)?` | Yes | Default currency and its code snapshot (API only). |
| `credit_term_id`, `credit_term_name`, `credit_term_days` | `UUID?`, `VarChar?`, `Int?` | Yes | Default credit term and its name / days snapshot (API only). |
| `ap_chart_of_accounts_id` | `UUID?` | Yes | AP posting account; no FK, validated postable on write. |
| `info`, `dimension` | `Json?` | Yes | Standard metadata. |
| `doc_version` | `Int` | No | Optimistic-lock version (default `0`). |
| Audit columns | — | Yes | `created_*`, `updated_*`, `deleted_*`. |

**Constraints:** `@@unique([code, name, deleted_at])` map `vendor_code_name_u`. Indexes on `code`, `name`, `(code, name)`. FK to `tb_tax_profile` `onDelete: NoAction`.

### 5.2 `tb_vendor_address`

| Field | Prisma Type | Nullable | Description |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `vendor_id` | `String? @db.Uuid` | Yes | FK to `tb_vendor`. |
| `address_type` | `enum_vendor_address_type?` | Yes | `contact_address`, `mailing_address`, or `register_address`. |
| `address_line1` | `String? @db.VarChar` | Yes | Street / house / soi. |
| `address_line2` | `String? @db.VarChar` | Yes | Building / floor. |
| `sub_district` | `String? @db.VarChar` | Yes | Tambon / khwaeng. |
| `district` | `String? @db.VarChar` | Yes | Amphoe / khet. |
| `city` | `String? @db.VarChar` | Yes | For non-TH. |
| `province` | `String? @db.VarChar` | Yes | Province / state. |
| `postal_code` | `String? @db.VarChar` | Yes | ZIP / postcode. |
| `country` | `String? @db.VarChar` | Yes | Country. |
| `is_active` | `Boolean?` | Yes | Active flag. |
| `description`, `note`, `info`, `dimension` | — | Yes | Standard metadata. |
| Audit columns | — | Yes | `created_*`, `updated_*`, `deleted_*`. |

**Constraints:** `@@unique([vendor_id, address_type, deleted_at])` — at most one of each address type per vendor. Indexes on `(vendor_id, address_type)` and `vendor_id`.

`enum_vendor_address_type`: `contact_address`, `mailing_address`, `register_address`.

### 5.3 `tb_vendor_contact`

| Field | Prisma Type | Nullable | Description |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `vendor_id` | `String? @db.Uuid` | Yes | FK to `tb_vendor`. |
| `name` | `String @db.VarChar` | No | Contact person name. |
| `email` | `String? @db.VarChar` | Yes | Email. |
| `phone` | `String? @db.VarChar` | Yes | Phone. |
| `is_primary` | `Boolean?` | Yes | Primary contact (default `false`). |
| `is_active` | `Boolean?` | Yes | Active flag. |
| `description`, `note`, `info`, `dimension` | — | Yes | Standard metadata. |
| Audit columns | — | Yes | `created_*`, `updated_*`, `deleted_*`. |

**Constraints:** `@@unique([vendor_id, name, deleted_at])`. Indexes on `(vendor_id, name)` and `vendor_id`.

### 5.4 `tb_vendor_business_type`

Flat lookup — `id`, `name`, `description`, `note`, `is_active`, standard metadata, audit columns. App-enforced unique `name` among non-deleted rows.

### 5.5 `tb_certificate` / `tb_vendor_certificate` (certification)

The vendor-certification feature moved into this module's UI on 2026-09-03: the master screen is now `routes/vendor-management/certification/` (was `routes/config/certification/`, frontend commit `ac1e7c56`), and the master table was renamed from `tb_vendor_master_certificate` to `tb_certificate` on 2026-09-04 (`20260904133000_rename_eco_label_and_certificate`; indexes `certificate_code_u`, `certificate_name_u`). The API paths did **not** change: gateway `api/config/:bu_code/vendor-master-certificates` (master) and `api/config/:bu_code/vendor-certificates` (per-vendor rows), Bruno `config/vendor-master-certificates/*` and `config/vendor-certificates/*`.

| Table | Purpose | Key fields |
| --- | --- | --- |
| `tb_certificate` | BU-wide catalogue of certificate types (ISO 9001, HACCP, …) | `code`, `name` (each `@@unique` with `deleted_at`), `description`, `note`, `is_active`, `attachments` JSON (`[]`), `info`, `dimension`, `doc_version`, audit |
| `tb_vendor_certificate` | One certificate held by one vendor | `vendor_id`, `master_certificate_id` → `tb_certificate`, `certificate_no`, `issued_date`, `expiry_date`, `attachments` JSON of `{originalName, fileToken, contentType}`, `is_active`, `description`, `note`, `info`, `dimension`, `doc_version`, audit |

Default list sort for the master is `name:asc` (`vendor-master-certificate.service.ts`); for per-vendor rows `created_at:desc`. This mirrors the product-side eco-label pair (`tb_eco_label` / `tb_product_eco_label`, [product/01-data-model](/en/inventory/product/01-data-model) § 2.10).

## 6. Business Rules

- **Uniqueness.** `(code, name)` unique among non-deleted vendors. At most one of each `address_type` per vendor (DB-unique). Contact `name` unique within a vendor (DB-unique).
- **Deletion guards — unconfirmed.** `vendors.service.ts`'s `delete()` is an unconditional soft-delete (its cascade-delete calls against `tb_vendor_contact`/`tb_vendor_address` are commented out, so child rows are simply left behind); no check for open PR/PO/GRN/pricelist references was found.
- **Validation.** `code` and `name` required. `tax_rate` snapshots `tb_tax_profile` at link time.
- **Lifecycle.** `is_active = false` hides from new pickers; existing documents keep working. Active vendor without active contacts should warn in UI.
- **Primary contact invariant.** At most one `is_primary = true` per vendor (app invariant).
- **Tax-profile change propagation.** Does not retro-edit documents; snapshots stay as posted.
- **Business-type rename** requires a maintenance job to refresh JSON snapshots on vendors.
- **Optimistic lock.** Vendor header PATCH carries a `doc_version`; the client must echo the current `doc_version` on save or receive a `409 Conflict`, and the version increments on success. Scope is the `tb_vendor` header only — child tables (`tb_vendor_address`, `tb_vendor_contact`) and soft-delete are not guarded.
- **Rating range.** `rating` is the only vendor column with a DB-level value constraint (`CHECK 1..5`); a value outside it is rejected by the DTO before it reaches the database.
- **Default sort.** `GET /vendors` with no `?sort=` returns `code:asc, id:asc` (`vendors.service.ts`, `withDefaultSort`, 2026-09-13).

## 7. Cross-References

- [purchase-request](/en/inventory/purchase-request) — PR detail may suggest a preferred vendor.
- [purchase-order](/en/inventory/purchase-order) — PO header binds a single vendor; FX, tax, credit terms default from here.
- [good-receive-note](/en/inventory/good-receive-note) — GRN inherits PO vendor.
- [vendor-pricelist](/en/inventory/vendor-pricelist) — pricelists and RFQ rounds scoped per vendor.
- [master-data/tax-profile](/en/inventory/master-data/tax-profile) — vendor default tax profile.
- [master-data/credit-term](/en/inventory/master-data/credit-term) — vendor default credit term flows to PO header.

## 8. References

- **Prisma:** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `tb_vendor` (line ~3859), `tb_vendor_address` (~3954), `tb_vendor_contact` (~3993), `tb_certificate` (~4025), `tb_vendor_certificate` (~4053), `tb_vendor_business_type` (~5836).
- **Migrations:** `20260904133000_rename_eco_label_and_certificate`, `20260909203000_add_vendor_tax_branch_rating`.
- **Backend:** `../carmen-turborepo-backend/apps/micro-business/src/master/vendors/` (DTO `dto/vendors.dto.ts:53-55`), `master/vendor-master-certificate/`, `master/vendor-certificate/`.
- **Frontend:** `../carmen-frontend/routes/vendor-management/vendor/`, `routes/vendor-management/certification/`.
- **E2E:** `../carmen-frontend-e2e/tests/043-certification.spec.ts` (19 cases) + `docs/test-cases/gaps/043-certification-gap.md` (29 uncovered cases).
