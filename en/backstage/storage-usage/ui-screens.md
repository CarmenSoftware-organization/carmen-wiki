---
title: Storage Usage — UI Screens
description: StorageUsageList — fleet total cards, the five-tile summary band, the per-BU table with usage bars, Quota from and Status badges, Measure all with progress polling, and the CSV export.
published: true
date: 2026-12-15T12:00:00.000Z
tags: book/backstage, storage-usage, ui-screens
editor: markdown
dateCreated: 2026-12-02T12:10:57.000Z
---

# Storage Usage — UI Screens

> **At a Glance**
> **Screen:** `StorageUsageList` (`/storage-usage`) &nbsp;·&nbsp; **Data:** one unpaginated call, filtered client-side &nbsp;·&nbsp; **Action:** Measure all (`storage_quota.manage`) &nbsp;·&nbsp; **Persisted UI state:** none

## 1. Overview

One read-only list. Header "Storage Usage" / "Database and attachment usage of every business unit, fullest first (last stored measurement)". All rows come from `GET /api-system/storage-usage` in one call; search, summary filters and sorting run in the browser.

## 2. Fleet totals

Two cards: **Total database storage** and **Total attachment storage**, each "of {{quota}} allocated across {{count}} business units". While `license_storage_quota` is off, the database card shows only the used total.

## 3. Summary band

| Tile | Counts BUs that… |
|---|---|
| Business units | All (clears the filter) |
| Near limit (≥ 80%) | Have a kind at 80% or more of its quota, up to but not including 100% |
| Over quota | Have a kind at or over 100% |
| Blocked | Are currently blocked |
| On a storage licence | Take their quota from an STQ licence rather than the default |

A kind at 100% or more counts under **Over quota**, not Near limit, so a BU whose only flagged kind is over 100% appears under Over quota only. A BU with one kind near the limit and the other over quota appears under both.

## 4. Table

Search: "Search BU code or name…". No match shows "No business unit matches" with **Clear filters**.

| Column | Content |
|---|---|
| Business unit | Code and name; links to `/business-units/:id/edit?tab=licenses` |
| Database | Used / quota with a bar scaled to 120% and marks at 80% and 100%; used size only when the DB flag is off |
| Attachment | Same, for attachments |
| Quota from | STQ licence number, or **Default** |
| Status | **Exempt**, **Blocked**, and flag badges **Shared schema** / **No schema** / **Measure failed** |
| Measured | Last measurement time, or "Never" |

The default sort is fullest first (highest percentage; by used size when the DB flag is off).

## 5. Measure all

Shown only with `storage_quota.manage`. `POST …/storage-usage/measure-all` starts a sequential run over every BU; the button then reads "Measuring {{done}}/{{total}}" and the page polls `GET …/measure-all` every 5 seconds. On completion it toasts "Measured {{total}} BUs" or "Measured {{total}} BUs, {{failed}} failed" and reloads the list. A run already active answers 409 ("A measurement run is already active"). Re-opening the page during a run picks the progress up again.

## 6. CSV export

File `storage-usage` (UTF-8 with BOM): BU code, name, then per kind used bytes, quota bytes and %, then Quota from, Exempt, Blocked, Measured. While the DB flag is off the DB quota and % columns are dropped (used bytes stay).

## 7. Screenshots

Recaptured in the Backstage screenshot pass.

## 8. References

- `../carmen-backstage-plugin-storage-usage/pages/StorageUsageList.tsx` (own plugin since 2026-12-09; earlier `src/pages/licenses/` in carmen-backstage, then the licensing plugin), host `src/shared/tenancy/clusterAdmin/businessUnitForm/StorageMeter.tsx`, host `src/services/storageQuotaService.ts`
- `../carmen-backstage/src/i18n/en.ts` — `pages.storageQuota.*`
- [Storage Usage](/en/backstage/storage-usage), [Data Model](/en/backstage/storage-usage/data-model)
