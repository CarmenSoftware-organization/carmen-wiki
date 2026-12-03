---
title: DB Objects — UI Screens
description: DbObjectFleet — summary tiles, the object list with kind filter and search, the detail pane (definition, approval, per-BU status, dry-run, apply, remove, rollout history), the migration-file and import panels, and the activity log.
published: true
date: 2026-12-02T12:16:04.000Z
tags: book/backstage, db-objects, ui-screens
editor: markdown
dateCreated: 2026-12-02T12:16:04.000Z
---

# DB Objects — UI Screens

> **At a Glance**
> **Screen:** `DbObjectFleet` (`/db-objects`) &nbsp;·&nbsp; **Layout:** object list (left) + detail pane (right) &nbsp;·&nbsp; **Panels:** Add from a migration file · Import from a BU · Activity log &nbsp;·&nbsp; **Scan:** every active BU with a schema, 3 at a time, retried on 429

## 1. Overview

Header "DB objects" / "The central definitions of tenant views, functions and procedures — and which BUs match them", with **Rescan all BUs**, **Add from a migration file** (`db_object.manage`) and **Activity log**. While BUs are read: "Read {{done}} / {{total}} BUs ({{ok}} readable)"; unreadable BUs are listed in a warning and left out.

## 2. Summary tiles

| Tile | Counts |
|---|---|
| Central definitions | All registry rows |
| Matches in every BU | Definitions every readable BU matches |
| Need applying to a BU | Definitions at least one BU lacks or differs from |
| To import from a BU | Objects found in BUs with no central definition, plus stale definitions |

A tile filters the list. Below the tiles, a stale banner appears when definitions were saved before structured specs, with **Import again from a BU**.

## 3. Object list

Kind filter **All / View / Function / Procedure** and "Search object name…". Each row shows the name, kind and either "All match", "{{count}} BU(s) to apply" or "Awaiting approval".

## 4. Detail pane

| Part | Content |
|---|---|
| Header | Name, "Matches the central definition in {{match}} of {{total}} BUs", Approved / Awaiting approval badge |
| Body editor | Editable only with `db_object.manage` and a structured spec; read-only SQL otherwise. Below it, "DDL the system composes from the saved definition" |
| Actions | **Save** (`db_object.manage`), **Approve** (`db_object.approve`), **Remove from central store** (`db_object.manage`) |
| Business units | One row per BU: checkbox, status, **Compare**, result. Quick picks: BUs that need it / All / Failed only / None |
| Run buttons (`sql_workbench.manage`) | **Try on {{count}} BU(s) — no changes kept**, then **Apply to {{count}} BU(s)** and **Remove from {{count}} BU(s)**, each with a confirm dialog |
| Rollout history | Real apply/drop rows from the deploy log |
| Activity | This definition's activity entries, with **Show code** before/after diff |

Hints shown in the pane: "Apply unlocks after a dry-run passes on every selected BU. Changing the BU list requires a new dry-run." and, when unapproved, "This version is not approved yet. It can be tried, but applying or removing it for real needs an approval."

## 5. Add from a migration file

Pick an `.up.sql` (≤ 1 MB) and a BU under **Try it in**, then **Read the file**. The file runs in that BU and is rolled back; the objects it created are listed as **New**, **Already there, same**, or **Already there, differs** ("Not replaced — edit it on its own page"). Other statements are listed as "run in the trial but not kept". **Add {{count}} object(s)** stores the new ones awaiting approval.

## 6. Import from a BU

Lists objects that exist in BUs without a central definition, and stale definitions. Pick the source BU under **Import from** and **Import {{count}} object(s)**; they are copied exactly as that BU holds them and arrive approved.

## 7. Activity log

Page-wide, newest first: who, when, from which IP, action (Created, Read a file, Added from a file, Edited, Approved, Removed from the central store, Imported from a BU, Applied, Dropped from a BU, Tried apply, Tried drop), result and version. Includes removed definitions. **Load more** pages through it.

## 8. Screenshots

Recaptured in the Backstage screenshot pass.

## 9. References

- `../carmen-backstage/src/pages/dbObjectFleet/*`
- `../carmen-backstage/src/i18n/en.ts` — `pages.dbObjectFleet.*`
- [DB Objects](/en/backstage/db-objects), [Permissions](/en/backstage/db-objects/permissions), [Data Model](/en/backstage/db-objects/data-model)
