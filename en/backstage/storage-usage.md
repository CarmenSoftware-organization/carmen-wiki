---
title: Storage Usage
description: The fleet view of every business unit's database and attachment usage against its quota — warning steps, grace and growth blocking, Measure all, and where the quota comes from (storage licence or config default).
published: true
date: 2026-12-15T12:00:00.000Z
tags: book/backstage, storage-usage
editor: markdown
dateCreated: 2026-12-02T12:10:57.000Z
---

# Storage Usage

**Storage Usage** lists every business unit's last measured database size and attachment size against its quota, fullest first. It is the fleet-wide companion to the per-BU **Storage quota** card on the business-unit Licenses tab. Measurements are stored, not live: a nightly cron job measures every BU, and staff with `storage_quota.manage` can re-measure the whole fleet on demand.

> **At a Glance**
> **Screen:** `StorageUsageList` (`/storage-usage`) &nbsp;·&nbsp; **Plugin:** `storage_usage` 1.0.0, repo `carmen-backstage-plugin-storage-usage`, mounted at `src/plugins/storageUsage/` (split from Licensing 1.1.0 on 2026-12-09, carmen-backstage `e16b1c0a`; route, nav row and keys unchanged) &nbsp;·&nbsp; **Nav:** License Management group, `permission: 'storage_quota.read'`, `widePermission`, **no feature flag** &nbsp;·&nbsp; **Keys:** `storage_quota.read` (view), `storage_quota.manage` (Measure all) — both backstage-wide &nbsp;·&nbsp; **API:** `GET /api-system/storage-usage` · `POST|GET /api-system/storage-usage/measure-all` &nbsp;·&nbsp; **Tables:** `tb_business_unit_storage_usage`, `tb_business_unit_storage_quota`

## 1. Overview

Each BU has two kinds of storage, measured separately:

| Kind | Measured as | Quota from |
|---|---|---|
| `database` | Size of the BU's tenant schema | In-force STQ storage licence's `db_quota_bytes`, else `storage_quota.default_db_bytes` (5 GB) |
| `attachment` | Bytes of the BU's files in the file store (excluding `business_unit_note`, `cluster_note`, `news`) | Licence `file_quota_bytes`, else `storage_quota.default_file_bytes` (5 GB) |

The **Quota from** column shows the licence number or **Default**. Storage licences are issued and replaced on the [Licenses](/en/backstage/licenses) page (By storage license tab) or by a [License Intake](/en/backstage/license-intakes) confirm.

## 2. Business Context

Tenants grow without bound unless something stops them, and a full shared database pool hurts every BU on it. The quota gives the Carmen team early warning by email, then — only if enforcement is switched on — blocks a full BU from creating new records and uploading files after a grace period. Viewing and editing existing data is never blocked.

## 3. Key Concepts

### 3.1 Warning steps

After each measurement the step is computed from the percentage remaining:

```
quota <= 0            → none (never full)
used >= quota         → step 0 (full)
remaining <= 3%       → step 3
remaining <= 5%       → step 5
remaining <= 10%      → step 10
remaining <= 20%      → step 20
otherwise             → none
```

The team (`storage_quota.team_emails`) is emailed when a BU reaches a lower step than it was last warned at (`warned_step`), and once more when blocking starts.

### 3.2 Grace and blocking

| Setting (`storage_quota` config) | Default | Effect |
|---|---|---|
| `enforce` | `false` | Off: measure and warn only; no grace clock starts |
| `grace_days` | 7 | With `enforce` on, `exceeded_at` is set when a kind becomes full; growth is blocked once `exceeded_at + grace_days ≤ now` while it is still full |

A blocked BU's create and upload calls answer `403 STORAGE_QUOTA_EXCEEDED`. Never blocked: BUs marked **Exempt** on their Storage quota card, and BUs whose measurement is flagged (`shared_schema`, `null_schema`, `measure_failed`).

### 3.3 The database quota flag

The database quota takes effect only when the feature flag `license_storage_quota` is exactly `active`. Otherwise the DB quota is treated as 0 (never full, never blocked) but the DB size is still measured and shown without a percentage. The attachment quota always applies. See [Feature Flags](/en/backstage/feature-flags).

## 4. Permissions

| Layer | Rule |
|---|---|
| Route `/storage-usage` and nav row | `storage_quota.read`, `widePermission` (a cluster-scoped grant does not count) |
| **Measure all** button | `<Can permission="storage_quota.manage">` |
| BU name link | Opens `/business-units/:id/edit?tab=licenses`; the target needs `cluster.update` |
| Gateway | `BackstageWidePermissionGuard` on every storage-quota endpoint: read for `GET`, manage for measure, reclaim, and the exempt/note `PUT` |

## 5. Edge Cases

| Case | Behaviour |
|---|---|
| **Measure all** while a run is active (any user) | `409`; toast "A measurement run is already active" |
| Two gateway instances | Run state is in memory per instance, so a second instance does not see the first one's run |
| A BU fails to measure | Previous figures are kept and the row is flagged `measure_failed`; the done toast reads "Measured N BUs, M failed" |
| `license_storage_quota` off | DB % and quota disappear from rows, filters, sort and CSV; DB size is still shown |
| BU on a shared or missing schema | Flagged "Shared schema" / "No schema"; never blocked |

E2E cover: `../carmen-backstage-e2e/tests/backstage-pages/backstage-pages-smoke.spec.ts`, cases `TC-STU-010001`–`TC-STU-010003` (page renders, sidebar link, row count). Read-only; Measure all is not exercised.

## 6. Related Modules

- [Business Units](/en/backstage/business-units) — the per-BU Storage quota card (Measure now, Exempt, note, Reclaim space).
- [Licenses](/en/backstage/licenses) — STQ storage licences that set the quota.
- [Backstage Config](/en/backstage/backstage-config) — the `storage_quota` policy (defaults, team emails, grace, enforcement).
- [Cronjobs](/en/backstage/cronjobs) — the `storage_measure` job (`0 2 * * *`).
- [License Intakes](/en/backstage/license-intakes) — sales that carry a storage figure.

## 7. References

- `../carmen-backstage-plugin-storage-usage/pages/StorageUsageList.tsx` (since 2026-12-09, unchanged code; head `d86beec`. 2026-12-04 → 2026-12-09 `pages/licenses/StorageUsageList.tsx` in the licensing plugin, before that `src/pages/licenses/` in carmen-backstage). The BU card is `components/BuStorageQuotaCard.tsx` in `../carmen-backstage-plugin-organization/`; `StorageMeter.tsx` is in the host `src/shared/tenancy/clusterAdmin/businessUnitForm/`; `src/services/storageQuotaService.ts` and `src/utils/storageQuota.ts` stay in the host (re-checked 2026-12-15 at `1da8e493`)
- `../carmen-turborepo-backend/apps/backend-gateway/src/storage-quota/{storage-quota.service,storage-step,storage-quota-system.controller}.ts`
- `../carmen-backstage/docs/superpowers/specs/2026-11-03-storage-quota-license-design.md`
- Re-checked against `carmen-backstage` `d0ee59d1` and `carmen-turborepo-backend` `0439c1646` (2026-12-02).

## 8. Pages in This Module

- [UI Screens](/en/backstage/storage-usage/ui-screens) — fleet totals, summary band, table, Measure all, CSV.
- [Data Model](/en/backstage/storage-usage/data-model) — usage, quota override and reclaim-job tables; endpoints.
