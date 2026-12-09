---
title: Storage Usage — Data Model
description: tb_business_unit_storage_usage (per BU and kind — used, quota, step, exceeded_at, flag), tb_business_unit_storage_quota (exempt and note), tb_storage_reclaim_job, the storage_quota config key and the storage endpoints.
published: true
date: 2026-12-09T13:00:00.000Z
tags: book/backstage, storage-usage, data-model
editor: markdown
dateCreated: 2026-12-02T12:10:57.000Z
---

# Storage Usage — Data Model

> **At a Glance**
> **Tables:** `tb_business_unit_storage_usage` · `tb_business_unit_storage_quota` · `tb_storage_reclaim_job` (owned) · `tb_business_unit_storage_license` (read; owned by Licenses) &nbsp;·&nbsp; **Enum:** `enum_storage_kind` &nbsp;·&nbsp; **Config:** `storage_quota` &nbsp;·&nbsp; **Writer:** gateway storage-quota service

> **Source of truth:** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma`; migrations `20261104090000_add_bu_storage_quota`, `20261104100000_add_storage_reclaim_job`.

## 1. Overview

The usage table holds the **last** measurement per BU and kind — no history. Each measure upserts it, recomputes the step, sets or clears `exceeded_at`, and emails the team. The quota row holds only the per-BU switches staff can set (exempt, note); the quota figures themselves now come from the STQ licence (see [Licenses: Data Model](/en/backstage/licenses/data-model) §2.6).

## 2. Entities

### 2.1 `tb_business_unit_storage_usage`

| Field | Type | Description |
|---|---|---|
| `bu_id` + `kind` | PK | `kind` is `enum_storage_kind`: `database`, `attachment` |
| `used_bytes` | BigInt | Last measured size |
| `quota_bytes` | BigInt | Effective quota at measure time (0 for DB while `license_storage_quota` is off) |
| `measured_at` | Timestamptz | |
| `exceeded_at` | Timestamptz? | Start of the grace clock; set only while full and `enforce` is on |
| `warned_step` | Int? | Lowest step already emailed (20/10/5/3/0) |
| `blocked_notified_at` | Timestamptz? | When the "now blocked" email went out |
| `flag` | String? | `shared_schema`, `null_schema`, `measure_failed` |

### 2.2 `tb_business_unit_storage_quota`

| Field | Type | Description |
|---|---|---|
| `bu_id` | PK | |
| `db_quota_bytes`, `file_quota_bytes` | BigInt? | Legacy overrides; `NULL` = default. Converted to STQ licences by the storage-licence migration |
| `exempt` | Boolean | Never block this BU |
| `note` | String? | Internal note |
| `updated_at`, `updated_by_id` | | |

### 2.3 `tb_storage_reclaim_job`

One `VACUUM FULL` run per row, started from a BU's Storage quota card. `status` `queued` / `running` / `done` / `failed`; at most one active job per database pool; `heartbeat_at` lets a stalled job be detected; `bytes_before` / `bytes_after`; `skipped_tables` lists tables skipped because they were locked or timed out.

## 3. Config `storage_quota`

| Key | Default |
|---|---|
| `default_db_bytes` | 5 GB |
| `default_file_bytes` | 5 GB |
| `team_emails` | `[]` |
| `enforce` | `false` |
| `grace_days` | 7 (0–365) |

Edited on [Backstage Config](/en/backstage/backstage-config).

## 4. Endpoints

| Endpoint | Key (backstage-wide) | Purpose |
|---|---|---|
| `GET /api-system/storage-usage` | `storage_quota.read` | All BUs, unpaginated |
| `POST /api-system/storage-usage/measure-all` | `storage_quota.manage` | Start a fleet run; 409 if one is active |
| `GET /api-system/storage-usage/measure-all` | `storage_quota.read` | Run status (`running`, `done`, `total`, `failed`) |
| `GET /api-system/business-units/:id/storage-quota` | `storage_quota.read` | One BU's usage, quota and source |
| `PUT /api-system/business-units/:id/storage-quota` | `storage_quota.manage` | Set `exempt` / `note` only |
| `POST /api-system/business-units/:id/storage-quota/measure` | `storage_quota.manage` | Measure one BU now |
| `POST`, `GET /api-system/business-units/:id/storage-quota/reclaim` | manage / read | Start / read a reclaim job |
| `GET`, `POST measure` `/api/:bu_code/storage-usage` | BU app | The tenant's own usage (Carmen BLUE) |
| `GET /api/internal/storage/bu-codes`, `POST /api/internal/storage/measure` | `InternalJobGuard` | Called by the `storage_measure` cron job |

## 5. Error codes

| Code | HTTP | When |
|---|---|---|
| `STORAGE_QUOTA_EXCEEDED` | 403 | A blocked BU tried to create a record or upload a file |
| `STORAGE_LICENSE_NOT_IN_FORCE` | 409 | Editing a replaced storage licence |
| `STORAGE_LICENSE_CONFLICT` | 409 | Two storage licences issued for one BU at once |

## 6. References

- `../carmen-turborepo-backend/apps/backend-gateway/src/storage-quota/` — service, step logic, controllers
- `../micro-cronjobs/internal/executor/storage_measure.go`
- [Storage Usage](/en/backstage/storage-usage), [UI Screens](/en/backstage/storage-usage/ui-screens)
