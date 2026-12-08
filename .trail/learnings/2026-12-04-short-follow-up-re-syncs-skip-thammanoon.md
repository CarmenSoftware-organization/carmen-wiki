---
title: "Short follow-up re-syncs skip screenshots and spot-checks, and keep one progress file per book"
author: Thammanoon
date: 2026-12-04
branch: docs/resync-inventory-2026-12-04
cost: { minutes: 13, tokens: 254908 }
id: l-bd178f32
scope: repo
status: active
src: agent
touches:
  - ".specs/resync-2026-12-04-progress.md"
  - en/inventory/access-control/user-location.md
  - en/inventory/general-ledger.md
  - en/inventory/general-ledger/gl-posting.md
  - en/inventory/system-config.md
  - en/inventory/system-config/workflow.md
  - th/inventory/access-control/user-location.md
  - th/inventory/general-ledger.md
  - th/inventory/general-ledger/gl-posting.md
  - th/inventory/system-config.md
---

## Decided
- 2026-12-04 "update all docs" was handled as a diff-only follow-up to the 2026-12-02 re-sync: EN+TH together, one branch and PR per book, no screenshot recapture and no ~10-page spot-check, because it covered only two days of source changes.
- Each book keeps its own progress file, so the two PRs don't hit the add/add merge conflict the 12-02 round had on a shared log.

## Watch out
- The 12-02 sync missed that the frontend gained JV/AP/AR workflow pages on 2026-11-24; the workflow page still said "PR/PO/SR only". When a source diff adds an enum value, grep the wiki for every page that lists that enum, not only the module page.
- In auto mode, pushing pages to dev Wiki.js can be blocked by the classifier. Don't work around it: hand the owner the push command and open the PRs after it reports failed 0.
- The report designer's changed screens are inside the full-screen overlay, which the Backstage capture manifest doesn't cover, so recapturing wouldn't refresh them.

In the code:
- `.specs/resync-2026-12-04-progress.md` (baselines + Inventory), `.specs/resync-2026-12-04-backstage-progress.md`
- push: `git diff --name-only main -- en th | xargs .venv/bin/python scripts/push_pages.py`
