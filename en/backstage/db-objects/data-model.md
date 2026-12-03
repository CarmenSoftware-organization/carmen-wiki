---
title: DB Objects — Data Model
description: tb_db_object (structured spec, hash, approval, soft delete, live-unique type+name+args) and the append-only tb_db_object_deploy_log, their enums, migrations and endpoints.
published: true
date: 2026-12-02T12:16:04.000Z
tags: book/backstage, db-objects, data-model
editor: markdown
dateCreated: 2026-12-02T12:16:04.000Z
---

# DB Objects — Data Model

> **At a Glance**
> **Tables:** `tb_db_object` · `tb_db_object_deploy_log` (owned) &nbsp;·&nbsp; **Enums:** `enum_db_object_type`, `enum_db_object_deploy_action` &nbsp;·&nbsp; **Delete:** soft (registry); deploy log append-only &nbsp;·&nbsp; **Concurrency:** `doc_version`

> **Source of truth:** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma`; migrations `20261119090000_add_db_object_registry`, `20261119100000_add_ddl_deploy_role`, `20261119110000_db_object_spec_approval`.

## 1. Overview

The registry lives in the shared backstage schema, one row per object. The per-BU objects live in each tenant schema and are never copied back except by import. The deploy log records every real apply or drop per BU.

## 2. Entities

### 2.1 `tb_db_object`

| Field | Description |
|---|---|
| `id` | |
| `type` | `enum_db_object_type`: `view`, `function`, `procedure` |
| `name`, `identity_args` | Identity; `identity_args` default `''` (views) |
| `definition` | Composed DDL text |
| `spec` | JsonB structured definition; `NULL` = stale (saved before structured specs) |
| `hash` | VarChar(16), first 16 hex of sha256 |
| `note` | |
| `approved_hash`, `approved_at`, `approved_by_id` | Approved when `approved_hash = hash` |
| `doc_version`, audit, `deleted_at` / `deleted_by_id` | |

**Indexes:** partial unique `db_object_type_name_args_live_u` (`type`, `name`, `identity_args` where not deleted); `db_object_type_name_args_idx`; `db_object_deleted_at_idx`.

### 2.2 `tb_db_object_deploy_log` — append-only

| Field | Description |
|---|---|
| `db_object_id`, `object_key`, `doc_version`, `hash` | What was deployed |
| `bu_code`, `db_schema` | Where |
| `action` | `enum_db_object_deploy_action`: `apply`, `drop` |
| `ddl` | Text run |
| `success`, `error`, `duration_ms` | Outcome |
| `actor_id`, `created_at` | Who, when |

Dry-runs are not in the deploy log; they appear in the activity log as "Tried apply" / "Tried drop".

## 3. Deploy role

Migration `20261119100000_add_ddl_deploy_role` creates a restricted role. Each apply runs in one BU transaction: `search_path` set to the BU schema, `lock_timeout` 5 s, grants the role only what is missing, then `SET LOCAL ROLE` to it for the statements and an owner check.

## 4. Endpoints

| Endpoint | Key |
|---|---|
| `GET /api-system/db-objects`, `GET :id`, `GET :id/deploy-log`, `GET :id/activity`, `GET activity`, `GET activity/:activity_id` | `db_object.read` |
| `POST /api-system/db-objects`, `PUT :id`, `POST import`, `POST upload`, `DELETE :id` | `db_object.manage` |
| `POST /api-system/db-objects/:id/approve` | `db_object.approve` |
| `GET /api/config/:bu_code/sql-query/db-objects/fingerprints` | `sql_workbench.read` |
| `POST /api/config/:bu_code/sql-query/db-objects/:id/apply` | `sql_workbench.manage` |

## 5. References

- `apps/micro-business/src/sql-query/{db-object-registry.service,db-object-fleet.service,db-object-spec,ddl-deploy-role,db-object-activity.service}.ts`
- [DB Objects](/en/backstage/db-objects), [Permissions](/en/backstage/db-objects/permissions)
