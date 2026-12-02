---
title: Customers
description: Accounting AR customers (tb_customer) and the business units billed to each — AR-number register, BU link/unlink, read-only licence roll-up, and the target that license intakes resolve their AR number against.
published: true
date: 2026-12-02T12:03:41.000Z
tags: book/backstage, customers
editor: markdown
dateCreated: 2026-12-02T12:03:41.000Z
---

# Customers

A **customer** is a reference copy of the accounting team's AR (accounts receivable) profile: the company that pays for one or more business units. Backstage does not keep balances or post anything to accounting; Carmen accounting stays the source of truth. The register exists so that a business unit knows who pays for it, and so that a sale pushed by the license master (identified by its AR number) can be matched to the right business units on the [License Intakes](/en/backstage/license-intakes) queue.

> **At a Glance**
> **Screens:** `CustomerManagement` (`/customers`) · `CustomerEdit` (`/customers/new`, `/customers/:id/edit`) &nbsp;·&nbsp; **Nav:** Organization group, `permission: 'customer.read'`, `feature: 'customers'` &nbsp;·&nbsp; **Keys:** `customer.read` (list, view), `customer.manage` (create, edit, delete, link/unlink) &nbsp;·&nbsp; **API:** `api-system/backstage/customers` &nbsp;·&nbsp; **Table:** `tb_customer` + `tb_business_unit.customer_id`

## 1. Overview

The module has two screens:

- **`/customers` → `CustomerManagement`** — a server-side paginated list with a summary band (All / Active / Inactive, each a click filter), search by AR number, company or tax number, CSV export, and a row menu (Edit, Delete) shown only to `customer.manage` holders.
- **`/customers/new` and `/customers/:id/edit` → `CustomerEdit`** — the customer form (AR number, company name, tax number, status, billing address, note), then two cards: **Business units** (link and unlink) and **Licenses** (read-only roll-up of the linked BUs' seats, subscriptions and interface licences).

A business unit belongs to **at most one** customer; a customer may have many business units (for example one AR covering an owner database and a transaction database). The link lives on the business unit (`tb_business_unit.customer_id`), and it can be set from either side: from this module's Business units card, or from the customer card on the BU Edit page (see [Business Units](/en/backstage/business-units)).

Details: [UI Screens](/en/backstage/customers/ui-screens) and [Data Model](/en/backstage/customers/data-model).

## 2. Business Context

Licence and invoice handling is moving out of Zoho CRM into a separate **license master** system. That system speaks in AR numbers, not BU codes. Backstage is the enforcement end: it must turn a sale into licences on the right business unit. The customer register is the bridge. When a sale arrives, its AR number is looked up here; the intake queue then suggests the business units linked to that customer. If the AR is unknown, the queue shows "AR not found" with a **Create customer** shortcut that opens `/customers/new?ar_number=<AR>` pre-filled.

The customer status (`active` / `inactive`) records whether the customer has cancelled, per accounting. Backstage does not act on it: an inactive customer still has its links and licences.

## 3. Key Concepts

### 3.1 AR number

`ar_number` is trimmed and upper-cased on every write, at most 30 characters, and unique **among live (not deleted) rows** only. The uniqueness is a partial unique index in SQL (`customer_ar_number_live_u`), so a deleted customer's AR number can be reused. The service checks first so the caller gets a readable `409 BACKSTAGE_CUSTOMER_AR_NUMBER_EXISTS`.

### 3.2 Linking rules

| Rule | Result |
|---|---|
| Link a BU already linked to this customer | No-op, success |
| Link a BU linked to another **live** customer | `409 BACKSTAGE_CUSTOMER_BU_LINKED_ELSEWHERE`; unlink it there first |
| Link a BU whose previous customer was deleted | Allowed; the deleted holder counts as no link |
| Link or unlink a BU in a cluster the caller cannot manage | Refused (`CLUSTER_USER_NOT_CLUSTER_ADMIN`); the check is `cluster.update` through the caller's Backstage role for that BU's cluster |
| Delete a customer that still has live BUs | `409 BACKSTAGE_CUSTOMER_IN_USE`; the list toast names the BU count |
| Unlink | Sets `customer_id` to `NULL` on the BU; the BU itself is not otherwise changed |

### 3.3 Optimistic locking

Update sends `doc_version`; the write's `WHERE` includes it, so a stale version gets a `409` the SPA shows as a version conflict. Link and unlink bump the **business unit's** `doc_version`, not the customer's.

## 4. Permissions

| Layer | Rule |
|---|---|
| Route `/customers`, `/customers/:id/edit` | `customer.read` + feature `customers` |
| Route `/customers/new` | `customer.manage` + feature `customers` |
| Gateway, every route | `KeycloakGuard`, `AppIdGuard('backstage-customer.*')`, `BackstagePermissionGuard` and `BackstageWidePermissionGuard`: a **cluster-scoped** grant does not count |
| Licenses card | Rendered only with `subscription.read`; without it the card is absent, not empty |
| Seeded roles | Backstage Admin `customer.*`; Support Manager `customer.read` + `customer.manage`; Support Staff `customer.read`; Security Officer none |

**Observed behaviour for QA:** the `/customers` route and nav row do not carry `widePermission`, but every API call does. A session whose only `customer.read` grant is cluster-scoped sees the menu row and opens the page, and every request then answers 403.

## 5. Edge Cases

| Case | Behaviour |
|---|---|
| Summary aggregation fails on the server | The list still loads; the summary band is hidden (`summary` absent from the response) |
| Sort by **Business units** column | Not offered: `bu_count` is computed per page with a `groupBy`, not a column |
| Sort key outside `ar_number`, `company_name`, `tax_no`, `status`, `created_at`, `updated_at` | Dropped server-side; default order is `updated_at desc` |
| Delete a customer linked to BUs | Toast "still linked to N business unit(s); unlink them first", list refreshes |
| Edit `ar_number` to one another live customer holds | `409 BACKSTAGE_CUSTOMER_AR_NUMBER_EXISTS`, inline "A customer with this AR number already exists" |

E2E cover: `../carmen-backstage-e2e/tests/backstage-pages/backstage-pages-smoke.spec.ts`, cases `TC-CUS-010001`–`TC-CUS-010003` (page renders, sidebar link, "All" count and first AR number match `GET /api-system/backstage/customers`). Read-only; no write is exercised.

## 6. Related Modules

- [License Intakes](/en/backstage/license-intakes) — resolves each sale's AR number against this register and links the chosen BU to the customer on confirm.
- [Business Units](/en/backstage/business-units) — owns `tb_business_unit.customer_id` and the BU-side customer card.
- [Licenses](/en/backstage/licenses) — owns the seat, subscription and interface ledgers that the Licenses card reads.
- [Backstage Roles](/en/backstage/rbac) — the `customer.*` keys and their seeded grants.

## 7. References

- `../carmen-backstage/src/pages/CustomerManagement.tsx`, `CustomerEdit.tsx`, `src/pages/customerEdit/{CustomerBusinessUnitsCard,CustomerLicensesCard,customerErrors}.tsx`, `src/services/customerService.ts`, `src/components/CustomerPicker.tsx`
- `../carmen-backstage/src/App.tsx` (three `/customers*` routes), `src/components/nav/backstageNav.ts` (Customers row)
- `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/backstage_customers/backstage_customers.controller.ts` — guards and keys per route
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/customer/customer.service.ts` — validation, linking, delete rule
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/migrations/20261029120000_add_customer`
- `../carmen-backstage/docs/superpowers/specs/2026-10-29-license-intake-customer-design.md` — the design both this module and License Intakes come from
- `../carmen-turborepo-backend-bruno/collections/carmen-inventory/backstage/customers/` — request examples
- Re-checked against `carmen-backstage` `d0ee59d1` and `carmen-turborepo-backend` `0439c1646` (2026-12-02).

## 8. Pages in This Module

- [UI Screens](/en/backstage/customers/ui-screens) — list, summary band, form fields, Business units and Licenses cards, persisted list state.
- [Data Model](/en/backstage/customers/data-model) — `tb_customer`, the BU foreign key, enum, API shapes and error codes.
