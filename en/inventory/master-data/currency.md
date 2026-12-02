---
title: Currency
description: Per-tenant currency catalogue, ISO reference list, and dated exchange-rate history — drives all FX conversion on POs, GRNs, pricelists, and costing.
published: true
date: '2026-12-02T13:39:58.000Z'
tags: master-data, currency, configuration, carmen-software
editor: markdown
dateCreated: 2026-05-16T08:00:00.000Z
---

# Currency

> **At a Glance**
> **Owner:** Sysadmin (ISO seed) / Product Admin (tenant catalogue) &nbsp;·&nbsp; **Tables:** `tb_currency_iso`, `tb_currency`, `tb_exchange_rate` &nbsp;·&nbsp; **Used by:** every priced document + costing engine &nbsp;·&nbsp; Tenant-enabled currencies + their "current" rate cache.

![Currency screen](/screenshots/master-data/currency.png)

## 1. What & Who

Currency master data spans **three tables across two schemas**: a **backstage-schema ISO reference** (`tb_currency_iso`, formerly the "platform" schema), a **tenant enabled-currencies catalogue** (`tb_currency`) with a "current" rate cache, and the **tenant dated rate history** (`tb_exchange_rate`). Together they let any priced document be expressed in any currency the tenant has enabled and let the costing engine pick the right rate for the document's date.

Each tenant chooses a subset of ISO currencies to enable. The BU's `default_currency_id` (see [master-data/business-unit](/en/inventory/master-data/business-unit)) points to one of these enabled rows. **Maintained by** Sysadmin (ISO seed) and Product Admin (tenant catalogue); **read by** developers on the FX / costing paths and testers on document FX flows.

## 2. Common Tasks

| Task | Where | Notes |
|---|---|---|
| Enable a currency for the tenant | Configuration → Master Data → Currency → **New** | Pick the ISO code; the dialog auto-fills `name` / `symbol` / `description` from a **frontend-local ISO constant** (`components/lookup/lookup-currency-iso`), not from a `tb_currency_iso` API call. `exchange_rate` starts at `0` and stays there unless typed — frontend commit `651e9cd9` (2026-09-03) removed the fake `0.01` fallback that used to be written when the (non-existent) `/api/exchange-rate` fetch failed |
| Override symbol or name | Edit dialog | Tenant copies in `tb_currency.symbol` / `name` override the ISO row |
| Set BU default currency | [master-data/business-unit](/en/inventory/master-data/business-unit) detail | Must reference an active `tb_currency` row |
| Maintain rates | See [master-data/exchange-rate](/en/inventory/master-data/exchange-rate) | Dated history lives there, not on this entity |
| Deactivate a currency | Toggle `is_active` | Refused for the BU's own base currency (`tb_business_unit.default_currency_id`): the toggle goes through update, which returns `CURRENCY_BASE_READ_ONLY` (409) |
| Open the base currency | Click its row or card | Opens **view-only** — every field disabled, no Save, with the note "Base currency of this business unit. It can't be edited or deleted, and its rate is always 1."; the row menu and card have no working Delete (frontend `47dad94f`) |
| Seed a new ISO code | Backstage DB migration | Tenants cannot write `tb_currency_iso` |

The currency list applies a status filter and a text filter before rendering:

```mermaid
flowchart TD
    A["All currencies"] --> B{"Status filter"}
    B -->|"All"| C["Show all results"]
    B -->|"Active"| D["Show is_active = true"]
    B -->|"Inactive"| E["Show is_active = false"]
    C --> F{"Search term entered?"}
    D --> F
    E --> F
    F -->|"Yes"| G["Match code / name"]
    F -->|"No"| H["No text filter"]
    G --> I["Display filtered list"]
    H --> I
```

> Diagram adapted from `carmen/docs/app/finance/currency-management/FD-currency-management.md` · verified against `carmen-frontend/routes/config/currency/currency-filter-fields.ts`, `carmen-turborepo-backend/apps/micro-business/src/master/currency/currency.service.ts:81` (2026-09-28) · Changes: there is no "Show active only?" yes/no toggle; the real Status filter (`currency-filter-fields.ts`) is All / Active / Inactive, matching the delivery-point pattern. Corrected the text-match fields to `code` / `name` only per `defaultSearchFields = ['code', 'name']` (`currency.service.ts:81`) — `description` is not a search field.

## 3. Validation & Errors

| Symptom / Message | Cause | Action |
|---|---|---|
| "Currency already exists" | Duplicate `code` (case-insensitive) among non-deleted rows | Pick a different code or reactivate the existing row |
| Document shows "rate not in history" warning | No `tb_exchange_rate` row at/before document date | Add a backdated rate in [master-data/exchange-rate](/en/inventory/master-data/exchange-rate) |
| `CURRENCY_BASE_READ_ONLY` (409) — "The base currency of the business unit cannot be edited or deleted" | `update()`, `patch()` or `delete()` on the currency that is the calling BU's `default_currency_id` (read from the backstage `tb_business_unit` by `get-base-currency-id.ts`; backend `6f57b3856`) — this includes deactivating it | Leave the base currency as it is — it is view-only on the Currency screen |
| **Unconfirmed** — no cross-schema, value, or reference guard found | `CurrencyCreateSchema`/`CurrencyUpdateSchema` (`currency.dto.ts`) only type-check `code`/`exchange_rate`; `currency.service.ts`'s `create()`/`update()`/`delete()` do not check `tb_currency_iso` for a matching ISO code, do not require `exchange_rate > 0`, and do not check for document/pricelist references before soft-deleting | A prior version of this page asserted "ISO code not found", "exchange rate must be > 0" and "cannot delete — referenced by documents/pricelists" as enforced server errors — none were found; treat those three as **not enforced** until re-verified. The fourth ("cannot inactivate — set as BU default") is now enforced, see the row above |

## 4. Edge Cases

- **"Current" cache vs. history.** `tb_currency.exchange_rate` is a *cache* of the most-recent `tb_exchange_rate`. New documents resolve via dated history first; cache is fallback (with a warning).
- **Inactivation does not delete history** — historical documents continue to render against their snapshotted rate.
- **The base currency is locked.** Since 2026-11-30 the calling BU's `default_currency_id` cannot be updated, patched (including the `is_active` toggle) or deleted — `CURRENCY_BASE_READ_ONLY` (409).
- **Per-tenant override** — `tb_currency.name` / `symbol` override the ISO copies for display.
- **No ISO cross-check.** `tb_currency.code` is a free-typed string on create — nothing requires it to match a `tb_currency_iso.iso_code` row.
- **Decimal places.** `tb_currency.decimal_places` controls rendering only — storage is `Decimal(15, 5)` for rates, money rounds to 2 dp.

---

## 5. Data Model (Dev)

Mixed source: tenant + backstage schema (renamed from "platform" in 2026-10).

### 5.1 `tb_currency_iso` (backstage schema)

| Field | Prisma Type | Nullable | Description |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `iso_code` | `String @db.VarChar` | No | ISO 4217 code (`USD`, `THB`, `EUR`). |
| `name` | `String @db.VarChar(255)` | No | Long name (default `Unknown`). |
| `symbol` | `String @db.VarChar(10)` | No | Symbol (default `Unknown`). |

**Constraints:** `@@unique([iso_code])` map `currency_iso_iso_code_u`. Reference-only — no audit columns.

### 5.2 `tb_currency` (tenant)

| Field | Prisma Type | Nullable | Description |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `code` | `String @db.VarChar(3)` | No | ISO code mirrored from `tb_currency_iso`. |
| `name` | `String @db.VarChar(100)` | No | Tenant-overridable display name. |
| `symbol` | `String? @db.VarChar(5)` | Yes | Override symbol. |
| `description` | `String?` | Yes | Free text (default `""`). |
| `decimal_places` | `Int?` | Yes | Default `2`. |
| `is_active` | `Boolean?` | Yes | Active flag. |
| `exchange_rate` | `Decimal? @db.Decimal(15, 5)` | Yes | Current rate cache vs. BU default (default `1`). |
| `exchange_rate_at` | `DateTime? @db.Timestamptz(6)` | Yes | Cache timestamp. |
| `note`, `info`, `dimension` | — | Yes | Standard metadata. |
| `doc_version` | `Int` | No | Optimistic-lock version (default `0`). |
| Audit columns | — | Yes | `created_*`, `updated_*`, `deleted_*`. |

**Constraints:** primary key on `id`; uniqueness on `code` enforced at application layer. Reverse relations to GRN, JV, PO, PR, pricelist, credit note, and exchange-rate history.

### 5.3 `tb_exchange_rate` (tenant)

See [master-data/exchange-rate](/en/inventory/master-data/exchange-rate) for the full schema and resolution rules. `@@unique([at_date, currency_id, deleted_at])`; FK to `tb_currency` `onDelete: NoAction`.

## 6. Business Rules

- **Uniqueness.** `tb_currency.code` unique (case-insensitive) among non-deleted rows, app-checked in `create()`/`update()`; `tb_currency_iso.iso_code` DB-unique. One `tb_exchange_rate` per `(at_date, currency_id)`.
- **Deletion guards.** `delete()` refuses the BU's base currency (`CURRENCY_BASE_READ_ONLY`, 409). Any other currency is soft-deleted without a reference check, even with document/pricelist references (still unconfirmed as a design choice).
- **Validation — unconfirmed.** No positive-value check on `exchange_rate` and no cross-check against `tb_currency_iso` were found in `currency.service.ts` or its Zod DTOs.
- **Lifecycle.** Inactive currencies hidden from new-document pickers; historical documents render off the snapshot.
- **Rate resolution.** Engine selects largest `at_date <= document_date` for `currency_id`; falls back to `tb_currency.exchange_rate` cache and flags the document.
- **BU default invariant — enforced for the base currency.** `update()`, `patch()` and `delete()` return `CURRENCY_BASE_READ_ONLY` (409) for the calling BU's `default_currency_id` (`currency.service.ts`, `get-base-currency-id.ts`, backend `6f57b3856`); the frontend opens that row view-only and disables Delete (`currency-dialog.tsx`, `use-currency-table.tsx`, `currency-card.tsx`).
- **Default sort.** `GET /currencies` with no `?sort=` returns `code:asc, name:asc, id:asc` (`currency.service.ts`, `withDefaultSort`, 2026-09-13).

## 7. Cross-References

- [master-data/exchange-rate](/en/inventory/master-data/exchange-rate) — dated rate history; resolution rules.
- [master-data/business-unit](/en/inventory/master-data/business-unit) — `default_currency_id` points here.
- [purchase-order](/en/inventory/purchase-order), [good-receive-note](/en/inventory/good-receive-note), [purchase-request](/en/inventory/purchase-request) — documents carry currency + snapshot rate.
- [vendor-pricelist](/en/inventory/vendor-pricelist) — comparison normalises to BU default via the dated rate.
- [costing](/en/inventory/costing) — costing resolves receipt-date rate to BU currency.

## 8. References

- **Prisma (tenant):** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `tb_currency` (line ~561), `tb_exchange_rate` (~769).
- **Prisma (backstage):** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` — `tb_currency_iso` (line ~428).
- **Bruno:** `config/currencies/*`; `master-data/currencies/GET-find-all-iso-master-data-currencies.bru` (ISO list). Note: `master-data/currencies/GET-get-fleet-summary-master-data-currencies.bru` is a misfiled platform request (`/api-system/clusters/summary`) and has nothing to do with currency.
- **E2E:** `../carmen-frontend-e2e/tests/040-currency.spec.ts` + `docs/test-cases/gaps/040-currency-gap.md`.
- **Frontend:** `../carmen-frontend/routes/config/currency/`.
