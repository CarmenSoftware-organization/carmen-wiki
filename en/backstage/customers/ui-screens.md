---
title: Customers — UI Screens
description: The Customers list (summary band, search, CSV, row menu) and the Customer edit page (form, Business units link/unlink card, read-only Licenses card), with the localStorage keys the list writes.
published: true
date: 2026-12-02T12:03:41.000Z
tags: book/backstage, customers, ui-screens
editor: markdown
dateCreated: 2026-12-02T12:03:41.000Z
---

# Customers — UI Screens

> **At a Glance**
> **Screens:** `CustomerManagement` (`/customers`) · `CustomerEdit` (`/customers/new`, `/customers/:id/edit`) &nbsp;·&nbsp; **Edit layout:** form card + Business units card + Licenses card &nbsp;·&nbsp; **Dialogs:** Delete customer · Unlink business unit &nbsp;·&nbsp; **Access:** `customer.read` view, `customer.manage` write &nbsp;·&nbsp; **Persisted UI state:** 5 list keys

## 1. Overview

Two screens in the standard Backstage pattern: a server-side list and one edit page that serves both create and view/edit. The edit page opens read-only for an existing customer; **Edit** switches it to edit mode. Unsaved changes are guarded (`useUnsavedChanges`), `Ctrl/⌘+S` saves and `Esc` cancels edit mode. Saving and linking need `customer.manage`; the save shortcut is also refused without it.

## 2. `CustomerManagement` — list (`/customers`)

### 2.1 Layout

Page header "Customers" / "Accounting AR customers and the business units linked to them", then a summary band, then a card with the search box and the table.

### 2.2 Summary band

Three clickable tiles from the response's `summary` object, counted over the whole register (not the current filter): **All**, **Active**, **Inactive**. Clicking a tile filters the list by `status` (sent as `advance.where.status`). If the server could not build the summary, the band is not shown and the table still works.

### 2.3 Header actions

| Action | Gate | Behaviour |
|---|---|---|
| **Export CSV** | none | Exports the **loaded page** of rows: AR number, Company, Tax no., Status, Business units, Note and the four audit columns; file `customers-YYYY-MM-DD.csv` |
| **Add Customer** | `customer.manage` | Opens `/customers/new` |

Search ("Search by AR number, company or tax no...") is debounced 400 ms and resets to page 1. The server's default search fields are `ar_number`, `company_name`, `tax_no`.

### 2.4 Columns and row actions

| Column | Notes |
|---|---|
| AR number | Monospace link to `/customers/:id/edit` |
| Company | Truncated with a full-text tooltip; `-` when empty |
| Tax no. | Monospace; `-` when empty |
| Status | Badge Active (success) / Inactive (secondary) |
| Business units | Live linked BU count (`bu_count`); not sortable |
| Created, Updated | Shared audit columns |
| ⋯ | Edit, Delete — the whole menu is inside `<Can permission="customer.manage">` |

**Delete** opens a confirm dialog: "Delete this customer? A customer that is still linked to business units cannot be deleted — unlink them first." A `409 BACKSTAGE_CUSTOMER_IN_USE` shows "This customer is still linked to N business unit(s); unlink them first." using the row's `bu_count`.

## 3. `CustomerEdit` — create mode (`/customers/new`)

Title "New Customer". Fields:

| Field | Rule |
|---|---|
| AR number | Required, at most 30 characters, saved in upper case ("Saved in upper case. Must be unique."). Pre-filled from `?ar_number=` when opened from the License Intakes **Create customer** link |
| Company name | Optional, at most 255 |
| Tax no. | Optional, at most 30 |
| Status | Toggle, Active by default |
| Billing address | Six optional lines: Address line 1, Address line 2, City, Province, Postal code, Country (stored as one JSON object) |
| Note | Optional |

**Create Customer** posts, then replaces the URL with `/customers/:id/edit`. The Business units card shows "Save the customer first, then link business units." until then.

## 4. `CustomerEdit` — view/edit mode (`/customers/:id/edit`)

### 4.1 Form card

Same fields; read-only until **Edit** (shown only to `customer.manage`). Save sends the changed fields plus `doc_version`. A stale `doc_version` shows the shared version-conflict toast; a duplicate AR shows the inline AR error. A missing or deleted customer renders "Customer not found" with **Back to customers**.

### 4.2 Business units card

"Business units billed to this customer. A business unit belongs to at most one customer." Lists the live linked BUs (code, name, cluster, active state) ordered by code, each with **Unlink** (`customer.manage`). Unlink asks "Unlink "<name>" from this customer? The business unit itself is not changed."

**Link a business unit** is a `BusinessUnitPicker` (server search, lazy load 20 at a time). Options already linked here are disabled with "already linked"; options linked to another customer are disabled with "linked to <AR>". Without `customer.manage` the picker is not rendered, so no BU search is sent.

### 4.3 Licenses card

Read-only: "Seats, subscriptions and interface licences of the linked business units." For each linked BU it loads that BU's existing licence endpoints (no customer-level endpoint): seats as "N active seats from M licence(s)", subscriptions with their number linking to `/licenses/subscriptions/:id/edit`, and interface licences with an "in force" marker. Badges come from the backend's `state` and `in_force`, except seats, which have no server state. The card is not rendered at all without `subscription.read`, because calling those endpoints without it would sign the user out on a 401.

## 5. Dialogs

| Dialog | Trigger | Endpoint |
|---|---|---|
| Delete Customer | List row menu | `DELETE api-system/backstage/customers/:id` |
| Unlink Business Unit | Business units card | `DELETE api-system/backstage/customers/:id/business-units/:buId` |
| (no dialog) Link | Picker + **Link** | `PUT api-system/backstage/customers/:id/business-units/:buId` |

## 6. Persisted UI state

| Key | Stored | Persists |
|---|---|---|
| `search_customers` | string | Search text |
| `status_customers` | `all` / `active` / `inactive` | Summary-band filter |
| `page_customers` | number | Current page |
| `perpage_customer` | number | Rows per page (note: singular `customer`) |
| `sort_customers` | `field:dir` | Sort, default `created_at:desc` on the client |

The edit page persists nothing.

## 7. Screenshots

Recaptured in the Backstage screenshot pass.

## 8. References

- `../carmen-backstage/src/pages/CustomerManagement.tsx`, `src/pages/CustomerEdit.tsx`
- `../carmen-backstage/src/pages/customerEdit/CustomerBusinessUnitsCard.tsx`, `CustomerLicensesCard.tsx`, `customerErrors.ts`
- `../carmen-backstage/src/components/BusinessUnitPicker.tsx`, `src/services/customerService.ts`
- `../carmen-backstage/src/i18n/en.ts` — `pages.customers.*`
- [Customers](/en/backstage/customers) (landing), [Data Model](/en/backstage/customers/data-model)
