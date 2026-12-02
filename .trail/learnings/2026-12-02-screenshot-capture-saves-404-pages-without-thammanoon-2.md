---
title: Screenshot capture saves 404 pages without complaint — check the contact sheet for them before committing
author: Thammanoon
date: 2026-12-02
branch: docs/fix-404-screenshots
cost: { minutes: 3, tokens: 40381 }
id: l-e7dafa07
scope: repo
status: active
replaces: l-c2b34e65
src: agent
touches:
  - en/inventory/system-config/dashboard-dataset.md
  - en/inventory/reporting-audit/widget.md
  - assets/screenshots/inventory/dashboard/widget-workspace.png
---

## Decided
- 2026-12-02: the 6 captures that were 404 pages were deleted and the pages fixed. Dashboard Dataset's admin screen was removed from the frontend on 2026-11-13; the wiki page now says so, and its catalog is browsed only through Dashboard → Add widget. The Widget page now shows the dashboard widget workspace screenshot instead.
- Config Email (replaced by Email Profile + Email Template, 2026-08-11), Query Dataset (SQL Workbench moved to Platform, 2026-07-09) and Wastage Reporting /new (no create route; the module is a read-only report) have no screen to capture.

## Watch out
- The capture run doesn't fail on a missing route; it saves the 404 screen. On a contact sheet it looks like a near-empty page with a centered icon and blue button — zoom in to read the route.
- The e2e repo's wiki-screenshots role matrix still lists those 4 dead routes, so the next capture run recreates the 404 images until it is updated there.
- Pages embed images as /screenshots/<module>/<file>.png (maps to assets/screenshots/inventory/<module>/<file>.png).

In the code:
- en/inventory/system-config/dashboard-dataset.md, en/inventory/reporting-audit/widget.md (and th/ twins)
- assets/screenshots/inventory/dashboard/widget-workspace.png
- ../carmen-frontend-e2e/tests/wiki-screenshots/role-matrix.json
