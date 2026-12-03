---
title: License Intakes — UI Screens
description: The intake queue (status band defaulting to Pending, search, CSV) and the intake detail page (sold card, BU picker with suggestions, overlap panel, Confirm and Reject dialogs, decision record and issued licences).
published: true
date: 2026-12-02T12:08:02.000Z
tags: book/backstage, license-intakes, ui-screens
editor: markdown
dateCreated: 2026-12-02T12:08:02.000Z
---

# License Intakes — UI Screens

> **At a Glance**
> **Screens:** `LicenseIntakeManagement` (`/license-intakes`) · `LicenseIntakeDetail` (`/license-intakes/:id`) &nbsp;·&nbsp; **Default filter:** Pending &nbsp;·&nbsp; **Dialogs:** Confirm · Reject (reason 1–500 chars) &nbsp;·&nbsp; **Access:** `subscription.read` view, `subscription.approve` decide &nbsp;·&nbsp; **Persisted UI state:** 5 list keys

## 1. Overview

A queue list and a detail page. Nothing on the list mutates; every decision happens on the detail page. There is no create or edit screen: intakes only arrive through the machine push.

## 2. `LicenseIntakeManagement` — queue (`/license-intakes`)

### 2.1 Layout

Header "License Intakes" / "Licence sales pushed by the license master, waiting to be bound to a business unit", a summary band, then the search card and table.

### 2.2 Summary band

Four tiles from `GET …/license-intakes/summary` (whole queue, independent of filters): **Pending**, **Confirmed**, **Rejected**, **All**. A tile filters the list by status. The first visit, and any visit with no stored filter, shows **Pending**. A `?filter=<status>` hand-off (from the Dashboard attention band) wins over the stored filter and clears the stored search and page.

### 2.3 Header action and search

**Export CSV** exports the loaded page: Sale ID, AR number, Customer, Status, Seats, Modules, Interfaces, Period (start), Period (end), Received. Search: "Search by sale id or AR number...". The server refuses filter, sort or search keys on customer fields (`BACKSTAGE_CUSTOMER_QUERY_KEY_DENIED`).

### 2.4 Columns

| Column | Notes |
|---|---|
| Status | Pending (warning) / Confirmed (success) / Rejected (secondary) |
| Sale ID | Link to `/license-intakes/:id` |
| AR number | Monospace |
| Customer | Customer name, or an outline badge **AR not found**; not sortable |
| Seats | Number or `-` |
| Modules, Interfaces | Group names; a code whose group no longer exists shows as "missing" |
| Period | Start – end day |
| Received | `created_at` |

## 3. `LicenseIntakeDetail` (`/license-intakes/:id`)

Header shows the sale id with "AR number {{ar}}" and the status badge. An unknown id renders "License intake not found" with **Back to license intakes**.

### 3.1 Sold card — "Sold by the license master"

| Row | Content |
|---|---|
| Sale ID | `source_sale_id` |
| Customer | Name, or **AR not found** plus **Create customer** (`customer.manage`), which opens `/customers/new?ar_number=<AR>` |
| Seats, Modules, Interfaces | As pushed |
| Storage | `DB <size> / File <size>`, "Default (<size>)" for a figure left to the `storage_quota` config default, or "Not included". While `license_storage_quota` is not active only the file figure is shown, so a DB-only sale reads "Not included" |
| AI credit | "N / month", "Top-up N", or "Not included" — row shown only while `license_ai_credit` is `active` |
| Period, Note, Received | |

### 3.2 Decision card (pending only, `subscription.approve`)

"Pick the business unit this sale belongs to, review its existing licences, then confirm or reject."

- **Business unit** — `BusinessUnitPicker` with the intake's `suggested_business_units` (live BUs of the resolved customer) listed first. BU search needs `cluster.read`; without it only suggestions are offered. "No business unit is linked to this customer yet." when there are no suggestions.
- **Overlap panel** — loads `GET …/:id/business-units/:buId/licenses` for the picked BU: sections **Seat licences**, **Subscriptions**, **Interface licences**, each row flagged **Overlaps** when its period overlaps the sale. When anything overlaps: "Some existing licences overlap this sale period. If you confirm, the licences will stack during the overlap." A storage figure in the sale shows "Will replace STQ-… (DB … / File …)".
- **Confirm** is enabled only when a BU is picked, its overview loaded without error, and the intake's `doc_version` is known.
- **Reject** opens the reject dialog.

### 3.3 Confirmed / Rejected cards

Confirmed: business unit, **Confirmed by**, **Confirmed at**, **Overlap warning shown** (Yes / No / `-` for null), and **Licences issued** — links to each produced subscription, seat, interface and storage licence edit page, plus the AIC top-up (linked to the BU's AI credit view only while `license_ai_credit` is active). Rejected: **Reason**, **Rejected by**, **Rejected at**.

## 4. Dialogs

| Dialog | Text | Request |
|---|---|---|
| Confirm this license intake | "This will issue the sold licences to {{name}} ({{code}}). This cannot be undone." plus "Existing licences overlap this period, so they will stack during the overlap." when flagged | `POST …/:id/confirm` `{ business_unit_id, doc_version, overlap_warning_shown }` |
| Reject this license intake | "The sale will be marked as rejected and no licence will be created. This cannot be undone." Reason required, at most 500 characters | `POST …/:id/reject` `{ reason, doc_version }` |

After either action the page re-reads the intake and fires `license-intakes:changed`, which refreshes the nav badge. Errors show the backend catalog message (`NOT_PENDING`, `BU_NOT_FOUND`, `CUSTOMER_MISSING`, `BU_CUSTOMER_MISMATCH`, `GROUP_UNAVAILABLE`, `NO_MAIN_CONTRACT`, `SCOPE_DENIED`); a version conflict shows the shared conflict toast.

## 5. Persisted UI state

| Key | Stored | Persists |
|---|---|---|
| `search_license_intakes` | string | Search |
| `status_license_intakes` | `pending` / `confirmed` / `rejected` / `all` | Band filter (default `pending`) |
| `page_license_intakes` | number | Page |
| `perpage_license_intakes` | number | Rows per page |
| `sort_license_intakes` | `field:dir` | Sort, default `created_at:desc` |

The detail page persists nothing.

## 6. Screenshots

Recaptured in the Backstage screenshot pass.

## 7. References

- `../carmen-backstage/src/pages/LicenseIntakeManagement.tsx`, `LicenseIntakeDetail.tsx`
- `../carmen-backstage/src/pages/licenseIntakes/IntakeSoldCard.tsx`, `IntakeOverlapPanel.tsx`, `RejectIntakeDialog.tsx`, `format.ts`
- `../carmen-backstage/src/hooks/useLicenseIntakePendingCount.ts`, `src/services/licenseIntakeService.ts`
- `../carmen-backstage/src/i18n/en.ts` — `pages.licenseIntakes.*`
- [License Intakes](/en/backstage/license-intakes), [Lifecycle](/en/backstage/license-intakes/lifecycle), [Data Model](/en/backstage/license-intakes/data-model)
