---
title: "Fixed Asset gets its own full module in the Inventory book, despite being accounting rather than stock"
author: Thammanoon
date: 2026-12-09
branch: docs/resync-inventory-2026-12-09
cost: { minutes: 4, tokens: 116890 }
id: l-84c01cfc
scope: repo
status: active
src: agent
touches:
  - CLAUDE.md
  - scripts/nav-overrides.yaml
  - ".specs/process-coverage-checklist.md"
  - assets/screenshots/inventory/purchase-request/my-approval.png
---

## Decided
- 2026-12-09: the owner chose a full new module for the Fixed Asset feature (Asset Category, Asset Register, Depreciation Run): a landing page plus data-model / business-rules / user-flow / test-scenarios sub-pages, EN+TH, wired into nav and the coverage checklist.
- Same day: the owner's uncommitted inventory screenshot recapture (~270 PNGs, captured 2026-12-07) went into the Inventory re-sync PR rather than being left aside.

## Tried and ruled out
- A single short sub-page under general-ledger: offered as the lighter option and declined. The owner wants asset docs at full module depth.
- Skipping it as out of scope: CLAUDE.md scopes the book to inventory, but the owner treats GL-posting accounting modules as in scope.

## Watch out
- Asset Disposal exists only as a workflow type; there is no document yet. Extend the module when disposal documents ship.
- Before committing a recapture that someone else left in the tree, spot-check it: files that share a hash are usually one route reused by several curated pages, not 404 captures.

In the code:
- en|th/inventory/fixed-asset.md + fixed-asset/, scripts/nav-overrides.yaml, .specs/process-coverage-checklist.md
- Source: carmen-frontend routes/accounting/asset/*, routes/config/asset-category/*; backend commits 0c8feb338..cd9ded2f3
