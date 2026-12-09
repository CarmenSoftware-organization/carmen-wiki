---
title: "Fixed Asset gets its own full module in the Inventory book, despite being accounting rather than stock"
author: Thammanoon
date: 2026-12-09
branch: docs/resync-inventory-2026-12-09
cost: { minutes: 24, tokens: 179493 }
id: l-84c01cfc
scope: repo
status: active
src: agent
touches:
  - CLAUDE.md
  - scripts/nav-overrides.yaml
  - ".specs/process-coverage-checklist.md"
  - assets/screenshots/inventory/purchase-request/my-approval.png
  - en/inventory/fixed-asset.md
  - en/inventory/general-ledger/ap-invoice-from-grn.md
  - th/inventory/fixed-asset.md
  - th/inventory/general-ledger/ap-invoice-from-grn.md
  - ".specs/resync-2026-12-09-progress.md"
  - assets/screenshots/inventory/access-control/application-role.png
---

## Decided
- 2026-12-09: the owner chose a full new module for the Fixed Asset feature (Asset Category, Asset Register, Depreciation Run): a landing page plus data-model / business-rules / user-flow / test-scenarios sub-pages, EN+TH, wired into nav and the coverage checklist.
- Same day: the owner's uncommitted inventory screenshot recapture (~270 PNGs, captured 2026-12-07) went into the Inventory re-sync PR rather than being left aside.
- 2026-12-09: both book branches were pushed to Wiki.js before merge. The nav was built once from a 3-way merge of both branches' nav-overrides.yaml, so neither push dropped the other book's new modules.

## Tried and ruled out
- A single short sub-page under general-ledger: offered as the lighter option and declined. The owner wants asset docs at full module depth.
- Skipping it as out of scope: CLAUDE.md scopes the book to inventory, but the owner treats GL-posting accounting modules as in scope.
- Running push_pages.py from a worktree as-is: it fails, because the script opens scripts/.env relative to its own repo root and that file is gitignored, so worktrees don't have it. A temporary symlink to the main checkout's .env (removed afterwards) worked. Exporting the env vars alone does not.

## Watch out
- Asset Disposal exists only as a workflow type; there is no document yet. Extend the module when disposal documents ship.
- Before committing a recapture that someone else left in the tree, spot-check it: files that share a hash are usually one route reused by several curated pages, not 404 captures.

In the code:
- en|th/inventory/fixed-asset.md + fixed-asset/, scripts/nav-overrides.yaml, .specs/process-coverage-checklist.md
- Source: carmen-frontend routes/accounting/asset/*, routes/config/asset-category/*; backend commits 0c8feb338..cd9ded2f3
- Wiki.js stores the page description as varchar(255). A longer frontmatter `description` fails the create/update with "value too long for type character varying(255)". The limit counts characters, so Thai is fine at ~250 characters. Subagent-written descriptions tend to run long, so check before pushing.
- sync_nav.py --mode build pushes the whole tree from the local nav-overrides.yaml. Running it from one branch alone would remove the other branch's nav entries.

- scripts/push_pages.py (ENV = ROOT/scripts/.env), scripts/sync_nav.py --mode build
- git merge-file merged.yaml base.yaml other.yaml, then copy it in temporarily, run build, and git checkout the yaml
