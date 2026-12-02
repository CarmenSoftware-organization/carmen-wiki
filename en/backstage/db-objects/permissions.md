---
title: DB Objects — Permissions
description: Which key gates each DB Objects surface and endpoint (sql_workbench.* for the route, scan and apply; db_object.* for the central store), seeded holders, and the route-versus-list gate mismatch QA should expect.
published: true
date: 2026-12-02T12:25:10.000Z
tags: book/backstage, db-objects, permissions
editor: markdown
dateCreated: 2026-12-02T12:16:04.000Z
---

# DB Objects — Permissions

> **At a Glance**
> **Route gate:** `sql_workbench.read` + feature `sql_workbench` &nbsp;·&nbsp; **Central store:** `db_object.read` / `.manage` / `.approve` &nbsp;·&nbsp; **Per-BU scan / apply:** `sql_workbench.read` / `.manage` &nbsp;·&nbsp; **Seeded holder:** Backstage Admin only

## 1. Overview

Two key families meet on one page. `sql_workbench.*` controls touching tenant schemas (scan, try, apply, drop). `db_object.*` controls the central store (read, author, approve). A user needs both to use the page end to end.

## 2. Matrix

| Surface / endpoint | Key |
|---|---|
| Route `/db-objects`, nav row | `sql_workbench.read` + feature `sql_workbench` |
| `GET api-system/db-objects` (list), `GET :id`, `GET :id/deploy-log`, `GET :id/activity`, `GET activity`, `GET activity/:activity_id` | `db_object.read` |
| `POST`, `PUT :id`, `POST import`, `POST upload`, `DELETE :id` — Save, Add from a migration file, Import, Remove from central store | `db_object.manage` (UI: `canAuthor`) |
| `POST :id/approve` — Approve | `db_object.approve` (UI: `canApprove`) |
| `GET api/config/:bu_code/sql-query/db-objects/fingerprints` — BU scan | `sql_workbench.read` |
| `POST api/config/:bu_code/sql-query/db-objects/:id/apply` `{action: apply\|drop, dry_run}` — Try, Apply, Remove | `sql_workbench.manage` (dry-run too; UI: `canApply`) |
| Loading the BU list for the scan | BU list access (`fetchAllBusinessUnits`) |

Real apply or drop is also refused server-side unless the definition is approved ("This definition is not approved — approve it before applying it for real").

## 3. Gate mismatch (observed behaviour)

The route and nav row check `sql_workbench.read`; the central list the page loads first needs `db_object.read`. The two are separate keys, so a custom role can hold one without the other:

| Role holds | What QA sees |
|---|---|
| `sql_workbench.read` only | Nav shows **DB Objects (all BUs)**; the page opens, then shows "Could not load the central definitions" |
| `db_object.read` only | No nav row; `/db-objects` is blocked by the route guard |
| Both | Page works read-only |

Seeded roles never hit this (Backstage Admin holds both families; Support Manager holds neither). Test it with a custom role.

## 4. Seeded grants

| Role | `sql_workbench.*` | `db_object.*` |
|---|---|---|
| Backstage Admin | Yes | Yes |
| Support Manager | No | No |
| Support Staff | No | No |
| Security Officer | No | No |

## 5. References

- `../carmen-backstage/src/App.tsx`, `src/components/nav/backstageNav.ts`, `src/pages/dbObjectFleet/DbObjectFleet.tsx`
- `../carmen-turborepo-backend/apps/backend-gateway/src/config/config_sql-query/db-object-registry.controller.ts`, `config_sql-query.controller.ts`
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/seed.backstage-role-permission.data.ts` — role grants (§4); key definitions in `seed.backstage-permission.data.ts`
- [DB Objects](/en/backstage/db-objects), [RBAC: Permissions](/en/backstage/rbac/permissions)
