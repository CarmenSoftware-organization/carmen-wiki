---
title: Only role screenshots that show a real difference go on wiki pages; most role variants exist because the probe saw a load error
author: Thammanoon
date: 2026-12-02
branch: docs/embed-role-screenshots
cost: { minutes: 8, tokens: 53290 }
id: l-aed2b04c
scope: repo
status: active
src: agent
touches:
  - en/inventory/master-data/location.md
  - assets/screenshots/inventory/location/index--Requestor.png
---

## Decided
- 2026-12-02: of 21 new Requestor/StoreManager captures, 11 were embedded under a "Seen as other test accounts" block after each page's top screenshots (EN+TH). Each one shows a disabled Add/Create button or fields in an error state. The other 10 (recipe lists, chart of accounts, journal voucher, price-list-template list, request-price-list list, transaction, vendor list) look the same as Admin's apart from greyed sidebar items, so they were left out.

## Watch out
- A `--<Role>.png` variant does not by itself mean the role sees a different screen. In role-matrix.json every one of these roles got only a "Retry" button and no heading when the probe ran (a load error), so the probe rated them different. The capture run later loaded them normally. Compare a variant with the baseline before writing anything about it.
- Variant images are named after the route (`<module>/<slug>--<Role>.png`), not after the wiki page. To find the page, look up the route's `wikiTarget` in the e2e manifest.

In the code:
- en/inventory/master-data/location.md (pattern for the block), th/ twin
- assets/screenshots/inventory/location/index--Requestor.png
- ../carmen-frontend-e2e/tests/wiki-screenshots/manifest.ts (wikiTarget), role-matrix.json (git-ignored)
