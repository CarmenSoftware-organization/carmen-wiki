---
title: Location
description: Storage and consumption locations classified as inventory, direct, or consignment — drives stock posting and physical-count behaviour.
published: true
date: '2026-12-02T10:30:00.000Z'
tags: master-data, location, configuration, carmen-software
editor: markdown
dateCreated: 2026-05-16T08:00:00.000Z
---

# Location

> **At a Glance**
> **Owner:** Product Admin &nbsp;·&nbsp; **Table:** `tb_location` &nbsp;·&nbsp; **Used by:** inventory, GRN, SR, physical count, spot check, PR/PO &nbsp;·&nbsp; `location_type` (`inventory` / `direct` / `consignment`) decides posting behaviour.

![Location screen](/screenshots/master-data/location.png)

![Location detail screen](/screenshots/master-data/location-detail.png)

**Seen as other test accounts** — see [test accounts](/en/inventory/test-accounts) for the logins.

![Store Locations as Requestor](/screenshots/location/index--Requestor.png)
*Requestor: the list loads, but **Add Store Location** is disabled.*

![Add Store Location as Requestor](/screenshots/location/new--Requestor.png)
*Requestor: opening the new-location URL directly shows the form, but **Create** stays disabled.*

## 1. What & Who

**Locations** are the physical or logical places where stock lives or is consumed — main warehouse, kitchen pass, bar, housekeeping cart, supplier-owned consignment shelf. The `location_type` field decides posting behaviour (confirmed against `inventory-transaction.service.ts` by the [inventory](/en/inventory/inventory) module's own resync pass — there is no GL/journal-posting code anywhere in the codebase, so "posts to GL"-style language below describes inventory-transaction layers, not ledger entries):

- **`inventory`** — carries a stock balance; receipts and issues write ordinary in/out cost-layer rows.
- **`direct`** — a receipt writes the normal inbound layer *plus* an automatic offsetting outbound layer at the same cost (net zero, excluded from the average) — not "no cost-layer row" as an earlier draft of this page implied.
- **`consignment`** — holds supplier-owned goods; has no distinct code path from `inventory` in the transaction/period-end/count filters that were checked.

The same record configures period-end count behaviour (`physical_count_type` = `yes` / `no`) and the default delivery point that ships into this location. **Maintained by** Product Admin. **Read by** every inventory posting path.

## 2. Common Tasks

| Task | Where | Notes |
|---|---|---|
| Add a location | Configuration → Master Data → Location → **New** | Required: `code`, `name`, `location_type` |
| Tag default delivery point | Location detail | Sets `delivery_point_id` + denormalised `delivery_point_name` |
| Set the default cost center | Location form → **Cost center** (same row as the delivery point) | Sets `cost_center_id` (nullable UUID, accepted on create and update). It is the **default cost center** for this location's rows in [chart-of-account-mapping](/en/inventory/master-data/chart-of-account-mapping); the list has a **Cost center** column showing `code · name` or a warning-coloured "Not assigned". Not validated against `tb_cost_center` beyond the FK |
| Set count behaviour | Toggle `physical_count_type` | `no` skips period-end count; spot check still applies |
| Deactivate | Toggle `is_active` | Hidden from pickers; historical postings preserved |
| Change `location_type` | Edit dialog | **Not actually blocked** — `update()` accepts a new value with no prior-movement check found (unconfirmed guard, see Edge Cases); doing so after postings exist would still corrupt the meaning of historical reporting |
| Assign inventory tree | Location detail screen | Restricts which products are visible at this location |
| Put a product on a shelf at this location | API only — `products.add[] / products.update[]` carry `shelf_id` (`config_locations/swagger/request.ts:112-139`) | Sets `tb_product_location.shelf_id` + denormalised `shelf_code` / `shelf_name`; `null` clears it. The location form's product transfer list (`CreateLocationDto.products: TransferPayload`) does not expose a shelf picker — the picker lives on the product form's **Location Assignment** tab instead ([product/03-user-flow-product-admin](/en/inventory/product/03-user-flow-product-admin)) |

Clicking a column header cycles through the sort states:

```mermaid
flowchart TD
    Start(["User on location list"]) --> DisplayList["Display list, no sort indicator on first load"]
    DisplayList --> UserClick{"User clicks column header"}
    UserClick -->|"Unsorted"| SetAsc["Sort ascending"]
    UserClick -->|"Currently ascending"| SetDesc["Sort descending"]
    UserClick -->|"Currently descending"| ClearSort["Clear sort<br/>(falls back to backend default)"]
    SetAsc --> ReSort["Re-sort"]
    SetDesc --> ReSort
    ClearSort --> ReSort
    ReSort --> MaintainFilters["Filters remain active"]
```

> Diagram adapted from `carmen/docs/app/system-administration/location-management/FD-location-management.md` · verified against `carmen-frontend/components/ui/data-grid/data-grid-column-header.tsx:67-75` (2026-09-28) · Changes: clicking a header cycles unsorted → ascending → descending → cleared (`handleSort`, `:67-75`), never descending → ascending directly; the backend `locations.service.ts` cannot evidence header-click behaviour, so the citation is the real frontend file; dropped "with sort indicator on first load" — `location-component.tsx` passes no `defaultSort`, so no column shows a sort indicator until the user clicks one; dropped the source's "Shelves / Products / Users Count" sortable columns (not confirmed on the list).

Switching between list and grid view preserves the active filters and sort:

```mermaid
flowchart TD
    Start(["User on location list"]) --> DefaultView["Default: list view"]
    DefaultView --> ShowToggle["Show list/grid toggle buttons"]
    ShowToggle --> UserClick{"User clicks"}
    UserClick -->|"List icon"| SwitchToList["Switch to list mode"]
    UserClick -->|"Grid icon"| SwitchToGrid["Switch to grid mode"]
    SwitchToList --> Preserve["Preserve filter + sort state"]
    SwitchToGrid --> Preserve
    Preserve --> ShowSameData["Display same filtered / sorted results in the new layout"]
```

> Diagram adapted from `carmen/docs/app/system-administration/location-management/FD-location-management.md` · verified against `carmen-frontend/components/templates/config-list-template.tsx:407-424` (2026-09-28) · Changes: renamed "table"/"card" to the real `list` / `grid` `displayMode` values, each set by its own button (`:407-424` — not a single toggle); dropped the source's "checkbox selection" claim in list view — the template does add row/select-all checkboxes (`use-config-table.ts:85`), but nothing in the list consumes that selection for a bulk action. Grid mode switches to a separate infinite-scroll query (`:218-229`), so it re-fetches rather than only re-rendering.

Creating a new location follows this validation and submission flow:

```mermaid
sequenceDiagram
    participant U as User
    participant F as LocationForm
    participant V as Zod Validator
    participant API as Locations API

    U->>F: Click "Add"
    F->>U: Display empty form
    U->>F: Fill form fields
    U->>F: Click "Save"
    F->>V: Validate form data
    alt Validation fails
        V->>F: Return errors
        F->>U: Show inline errors
    else Validation passes
        V->>F: Return valid data
        F->>API: POST /locations
        API-->>F: Created location
        F->>U: Navigate to the new location's detail page
    end
```

> Diagram adapted from `carmen/docs/app/system-administration/location-management/TS-location-management.md` · verified against `carmen-frontend/routes/config/location/location-form-schema.ts`, `location-form.tsx:210-218` (2026-09-28) · Changes: replaced the source's "update mock state" step with the real `POST /locations` API call; on success the form navigates to `/config/location/:id` (the new location's own detail page, per `location-form.tsx:214-217`), not back to the list; corrected the entry button label to "Add" (`t("add")`), not "Create Location".

## 3. Validation & Errors

| Symptom / Message | Cause | Action |
|---|---|---|
| `409 LOCATION_ALREADY_EXISTS` — "Location already exists" | Duplicate `code` among active rows (create and update; now an error-catalog code, shown under the **Name** field by the form (`serverFieldErrors: { LOCATION_ALREADY_EXISTS: "name" }`)) | Pick a different code |
| **Unconfirmed** — no delete or location_type-change guard found | `locations.service.ts`'s `delete()` is an unconditional soft-delete with no non-zero-balance or open-SR/GRN-reference check; `update()` accepts a new `location_type` with no check for prior movement | A prior version of this page asserted "cannot delete — non-zero balance", "cannot delete — referenced by open SR/GRN", and "cannot change location_type after first movement" as enforced server errors — none were found this pass; treat all three as **not enforced** until re-verified |
| Delivery-point name in reports | `delivery_point_name` snapshot may differ if not kept in sync | Query `delivery_point.name` via join for authoritative value |
| `404 SHELF_NOT_FOUND` on location update | A `products.add[]` / `products.update[]` entry names a `shelf_id` that does not exist or is soft-deleted (`locations.service.ts` → `resolveShelfAssignments`, `~1290`) | Pick a live shelf from `GET /api/config/:bu_code/shelves`, or send `shelf_id: null` |

## 4. Edge Cases

- **`location_type` change is not blocked today.** No code in `locations.service.ts` checks for prior movement before accepting a new `location_type` on `update()`. Switching `inventory` → `direct` after postings exist would still corrupt the meaning of historical inventory-transaction reporting — treat the prior "the system rejects it" claim as unconfirmed/design-intent, not a live guard.
- **Count exemption** — `physical_count_type = no` excludes from period count but **not** from spot checks.
- **Consignment has no distinct code path (confirmed by the inventory module's own resync pass).** It is grouped with `inventory` in every filter checked (transaction, period-end validate/review, physical-count-period, spot-check, SR from-location) — treat the prior "recognised on consumption rather than receipt" claim as unconfirmed design intent, not live behavior.
- **Delivery-point coupling** — The form reads `delivery_point.name` from the nested API object, so an inactive delivery point assigned to a location still shows its name in both view and edit mode (the edit form passes it as `defaultLabel` to the lookup widget, which only lists active delivery points). The `delivery_point_name` snapshot field remains on the record for legacy references.
- **Code uniqueness is app-enforced** (no DB unique constraint).
- **Deletion is unconfirmed to be guarded.** `delete()` sets `is_active: false` + `deleted_at` unconditionally — no check for non-zero on-hand balance or open SR/GRN references was found.

---

## 5. Data Model (Dev)

Source: tenant schema.

### 5.1 `tb_location`

| Field | Prisma Type | Nullable | Description |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `code` | `String @db.VarChar` | No | Short code, e.g. `INV1`, `KIT`. |
| `name` | `String @db.VarChar` | No | Display name. |
| `location_type` | `enum_location_type` | No | `inventory` (default), `direct`, or `consignment`. |
| `description` | `String?` | Yes | Free text. |
| `delivery_point_id` | `String? @db.Uuid` | Yes | Optional FK to `tb_delivery_point`. |
| `delivery_point_name` | `String? @db.VarChar` | Yes | Denormalised display copy. |
| `physical_count_type` | `enum_physical_count_type` | No | `no` (default) — skip; `yes` — include. |
| `department_account_code` | `String? @db.VarChar` | Yes | Free-text accounting code echoed on update (`locations.service.ts` `locationData`); the 2026-10 migration deliberately did **not** backfill `cost_center_id` from it ("free string, not an FK"). No consumer found. |
| `cost_center_id` | `String? @db.Uuid` | Yes | FK → `tb_cost_center` (`onDelete: NoAction`, index `location_cost_center_id_idx`), added by `20261014100100_account_mapping`. Default cost center for account mapping. |
| `is_active` | `Boolean?` | Yes | Active flag. |
| `note`, `info`, `dimension` | — | Yes | Standard metadata. |
| `doc_version` | `Int` | No | Optimistic-lock version (default `0`). |
| Audit columns | — | Yes | `created_*`, `updated_*`, `deleted_*`. |

**Constraints:** primary key on `id`. FK on `delivery_point_id` → `tb_delivery_point` and on `cost_center_id` → `tb_cost_center`, both `onDelete: NoAction`. Uniqueness on `code` enforced at app layer.

`enum_location_type` values: `inventory`, `direct`, `consignment`.
`enum_physical_count_type` values: `no`, `yes`.

### 5.2 `tb_location_user` (renamed 2026-09-04)

The user-to-location junction was renamed from `tb_user_location` to `tb_location_user` by migration `20260904131500_rename_shelf_and_user_location` (indexes `location_user_user_id_location_id_u` / `_idx`; columns unchanged: `user_id`, `location_id`, `note`, `info`, `doc_version`, audit). The older `api/config/:bu_code/user-locations` controller was **removed** in the 2026-10 window (`config_user-locations/` is gone); only `api/config/:bu_code/locations-users` remains. The location detail response still embeds the junction as `user_location[]` (`common/dto/location/location.serializer.ts:72`), and now omits soft-deleted user grants and product assignments (`where: { deleted_at: null }`) so the edit form's transfer lists cannot show a deleted row as still assigned.

### 5.3 Shelf columns on `tb_product_location`

Migration `20260814150000_add_location_shelf` added `shelf_id` (FK → `tb_location_shelf`, `onDelete: NoAction`, index `product_location_shelf_id_idx`), `shelf_code`, and `shelf_name` to the product-location junction. Shelves are a BU-wide master (not scoped to a location) — see [master-data/shelf](/en/inventory/master-data/shelf).

## 6. Business Rules

- **Uniqueness.** `code` unique among active rows (app-enforced).
- **Deletion guards — unconfirmed.** No reference check was found in `delete()`; soft-delete succeeds unconditionally regardless of on-hand balance or open SR/GRN references.
- **Validation — unconfirmed.** No code was found that blocks changing `location_type` after first movement; `update()` accepts it freely.
- **Lifecycle.** `is_active = false` hides from pickers; preserves historical postings. An already-assigned delivery point that is later deactivated continues to display its name in the location view and edit form (the form reads `delivery_point.name` from the nested object, not the snapshot field).
- **Count exemption.** `physical_count_type = no` excludes period count, not spot check.
- **Delivery-point coupling.** The location form shows the live name from `delivery_point.name` (nested object), so the displayed label is always current. The `delivery_point_name` column is a legacy snapshot field that the UI no longer depends on for display.
- **Optimistic lock.** Location PATCH carries a `doc_version`; the client must echo the current `doc_version` on save or receive a `409 Conflict`, and the version increments on success. Scope is the `tb_location` header only — junction sub-tables (`tb_location_user`, `tb_product_location`) are not guarded.
- **Shelf assignment is validated, not free-typed.** Every `shelf_id` in `products.add[]` / `products.update[]` must resolve to a live `tb_location_shelf` row or the whole update fails with `SHELF_NOT_FOUND` (`resolveShelfAssignments`, `master/shelf/shelf.helper.ts:109`); the resolved `code`/`name` are copied onto the junction row by `shelfColumns()`.
- **Cost center default.** `update()` keeps the stored `cost_center_id` when the field is omitted and clears it when `null` is sent.
- **Default sort.** `GET /locations` with no `?sort=` returns `code:asc, name:asc, id:asc` (`locations.service.ts`, `withDefaultSort`, 2026-09-13).

## 7. Cross-References

- [inventory](/en/inventory/inventory) — every stock balance keyed by location; type decides whether balance is tracked.
- [good-receive-note](/en/inventory/good-receive-note) — GRN detail lines target a destination location; `location_type` decides the inventory-transaction posting behavior (no GL/journal-posting code exists anywhere in the codebase — confirmed by the [inventory](/en/inventory/inventory) module's own resync pass).
- [store-requisition](/en/inventory/store-requisition) — `from_location` / `to_location` on every issue/transfer.
- [physical-count](/en/inventory/physical-count) — counts scoped to locations with `physical_count_type = yes`.
- [spot-check](/en/inventory/spot-check) — sessions enumerate locations.
- [master-data/shelf](/en/inventory/master-data/shelf) — shelf walk order per product-location row.
- [master-data/cost-center](/en/inventory/master-data/cost-center) and [chart-of-account-mapping](/en/inventory/master-data/chart-of-account-mapping) — `cost_center_id` default.
- [purchase-request](/en/inventory/purchase-request) and [purchase-order](/en/inventory/purchase-order) — detail lines may carry destination location.

## 8. References

- **Prisma:** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `tb_location` (line ~1354), `tb_location_shelf` (~1441), `tb_location_user` (~5428), `tb_product_location` (~5334), `enum_location_type` (~229), `enum_physical_count_type` (~51).
- **Migrations:** `20260814150000_add_location_shelf`, `20260904131500_rename_shelf_and_user_location`, `20261014100100_account_mapping` (`cost_center_id`).
- **Backend:** `../carmen-turborepo-backend/apps/micro-business/src/master/locations/locations.service.ts`; gateway `apps/backend-gateway/src/config/config_locations/` (+ `config_locations-users/`; `config_user-locations/` removed).
- **E2E:** `../carmen-frontend-e2e/tests/080-location.spec.ts` (17 cases) + `docs/test-cases/gaps/080-location-gap.md` (45 uncovered cases).
- **Frontend:** `../carmen-frontend/routes/config/location/`.
- **carmen/docs:** `../carmen/docs/settings/locations.md` — wireframes.
