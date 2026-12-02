---
title: DB Objects
description: The central store of tenant views, functions and procedures — compare every BU against each definition, approve it, dry-run then apply or drop it across BUs, import from a BU, and add new objects from a migration file.
published: true
date: 2026-12-02T12:16:04.000Z
tags: book/backstage, db-objects
editor: markdown
dateCreated: 2026-12-02T12:16:04.000Z
---

# DB Objects

**DB Objects** keeps one **central definition** of every tenant view, function and procedure that should exist in each BU's schema, and shows, BU by BU, whether the BU matches it. From one screen staff can approve a definition, try it on chosen BUs (dry-run, rolled back), apply it for real, remove it from BUs, import objects a BU already has, and add new objects from a migration file. It sits beside [SQL Workbench](/en/backstage/sql-workbench), which works on one BU at a time.

> **At a Glance**
> **Screen:** `DbObjectFleet` (`/db-objects`) &nbsp;·&nbsp; **Nav:** Database group, "DB Objects (all BUs)", `permission: 'sql_workbench.read'`, `feature: 'sql_workbench'` &nbsp;·&nbsp; **Keys:** `db_object.read` / `.manage` / `.approve` (central store), `sql_workbench.read` / `.manage` (per-BU scan, apply) &nbsp;·&nbsp; **API:** `api-system/db-objects` · `api/config/:bu_code/sql-query/db-objects/*` &nbsp;·&nbsp; **Tables:** `tb_db_object`, `tb_db_object_deploy_log`

## 1. Overview

```
central definition (tb_db_object)
      │  approve (hash → approved_hash)
      ▼
dry-run on selected BUs ── passes on every one ──► apply / drop for real
      │                                               │
      └── nothing kept                                └── one transaction per BU, logged in tb_db_object_deploy_log
```

The page loads the central list, then reads every active BU that has a tenant schema (three at a time) and fingerprints each object there. Every object row shows how many BUs match; picking one shows each BU's status against the central definition.

## 2. Business Context

Reports and integrations rely on views and routines inside each tenant schema. Before this module they were created BU by BU by hand in SQL Workbench and drifted. The central store makes one definition the reference, requires a second person's approval before any real change, and leaves an audit trail of who changed, approved, applied or dropped what, and where.

## 3. Key Concepts

### 3.1 Definition, hash and approval

A definition is stored as a structured spec (name, arguments, return type and other fixed choices, plus a hand-written body); the system composes the DDL from it. `hash` is the first 16 hex characters of the sha256 of the definition. **Approved** means `approved_hash = hash`. Any edit changes the hash, so the definition is "Awaiting approval" again. Imported objects arrive approved; objects added from a migration file arrive awaiting approval.

### 3.2 Per-BU status

| Status | Meaning |
|---|---|
| Matches central | The BU's object fingerprint equals the central hash |
| Differs from central | Present but different (**Compare** shows a side-by-side diff) |
| Not installed | Absent from the BU |
| Unreadable | The BU could not be scanned; left out of the comparison |

### 3.3 Dry-run before apply

Apply and Remove unlock only after a dry-run of the **saved** definition has passed on **every** selected BU; changing the selection needs a new dry-run. A dry-run of an unapproved definition is allowed; real apply or drop is refused until it is approved. Each BU commits on its own, with `lock_timeout` 5 s, under a restricted deploy role; a BU that fails is left as it was.

### 3.4 Body rules

Only the body is hand-written. A view body is one `SELECT`. A routine body may only `SELECT` / `INSERT` / `UPDATE` / `DELETE` — no schema changes. Definitions saved before structured specs ("stale") cannot be edited, approved or applied until imported again from a BU.

## 4. Permissions

See [Permissions](/en/backstage/db-objects/permissions) for the full matrix. In short: the route needs `sql_workbench.read`, but the central list needs `db_object.read`. Seeded roles: only **Backstage Admin** holds `sql_workbench.*` and `db_object.*`.

## 5. Edge Cases

| Case | Behaviour |
|---|---|
| Custom role with `sql_workbench.read` but not `db_object.read` | Reaches the page from the nav, then the central list fails ("Could not load the central definitions"). Observed behaviour; see [Permissions](/en/backstage/db-objects/permissions) §3 |
| A BU's report holds a lock on the object | That BU fails with "A report was holding this object. Wait a moment and retry this BU only."; **Failed only** re-selects the failed BUs |
| Remove while something still depends on the object | Dependents are not dropped; the BU refuses and stays as it was |
| Edit not saved | "Save the definition first — only the saved definition is applied." |
| Page closed during a run | Remaining BUs are skipped ("Stopped — the page was closed") |
| A `.down.sql` picked for upload | Refused: "A .down.sql file undoes a migration and creates nothing — pick the .up.sql file" |
| Remove from central store | Removes the definition only; every BU keeps its copy |

No e2e spec covers DB Objects.

## 6. Related Modules

- [SQL Workbench](/en/backstage/sql-workbench) — one-BU query and object editor; shares the `sql_workbench` flag and keys.
- [RBAC](/en/backstage/rbac) — the `db_object.*` and `sql_workbench.*` keys.
- [Backstage Migrations](/en/backstage/backstage-migrations) — schema migrations; DB Objects covers only views, functions and procedures.

## 7. References

- `../carmen-backstage/src/pages/dbObjectFleet/{DbObjectFleet,ObjectList,ObjectDetail,UploadPanel,ImportPanel,ActivityList,ObjectActivity,SqlDiffView,fleetMatrix,fleetRequest}.tsx`, `src/services/dbObjectService.ts`
- `../carmen-turborepo-backend/apps/backend-gateway/src/config/config_sql-query/{db-object-registry,config_sql-query}.controller.ts`
- `../carmen-turborepo-backend/apps/micro-business/src/sql-query/{db-object-registry,db-object-fleet,db-object-spec,ddl-deploy-role}.ts`
- Re-checked against `carmen-backstage` `d0ee59d1` and `carmen-turborepo-backend` `0439c1646` (2026-12-02).

## 8. Pages in This Module

- [UI Screens](/en/backstage/db-objects/ui-screens) — tiles, object list, detail pane, apply flow, upload and import panels, activity.
- [Permissions](/en/backstage/db-objects/permissions) — gate matrix and the route/list mismatch.
- [Data Model](/en/backstage/db-objects/data-model) — `tb_db_object`, `tb_db_object_deploy_log`, endpoints.
