---
title: Screenshot capture saves 404 pages without complaint — check the contact sheet for them before committing
author: Thammanoon
date: 2026-12-02
branch: chore/inventory-screenshots-20261202
cost: { minutes: 1, tokens: 1810 }
id: l-c2b34e65
scope: repo
status: active
src: agent
touches:
  - en/inventory/system-config/dashboard-dataset.md
  - en/inventory/reporting-audit/widget.md
  - assets/screenshots/inventory/system-config/dashboard-dataset.png
  - assets/screenshots/inventory/reporting-audit/widget.png
  - assets/screenshots/inventory/config-email/index.png
  - assets/screenshots/inventory/query-dataset/index.png
  - assets/screenshots/inventory/wastage-reporting/new.png
---

## Decided
- 2026-12-02 screenshot refresh was committed even though 6 captures are the app's "404 · PAGE NOT FOUND" page: they were already 404 in the previous capture. Fixing them is a separate follow-up.

## Watch out
- The capture run doesn't fail on a missing route; it saves the 404 screen. On a contact sheet it looks like an almost empty page with a centered icon and blue button — zoom in to read the route.
- Routes that 404 as of 2026-12-02: /system-admin/dashboard-dataset, /system-admin/config-email, /system-admin/query-dataset, /store-operation/wastage-reporting/new. The System Administration sidebar no longer lists them, so they were likely removed or renamed — check carmen-frontend routes before recapturing.
- Pages embed images as /screenshots/<module>/<file>.png (maps to assets/screenshots/inventory/<module>/<file>.png) — search by module path.

In the code:
- en/inventory/system-config/dashboard-dataset.md and en/inventory/reporting-audit/widget.md (and th/ twins) embed 404 images
- assets/screenshots/inventory/system-config/dashboard-dataset.png
- assets/screenshots/inventory/reporting-audit/widget.png
- assets/screenshots/inventory/config-email/index.png
- assets/screenshots/inventory/query-dataset/index.png
- assets/screenshots/inventory/wastage-reporting/new.png
