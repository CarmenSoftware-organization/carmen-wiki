---
title: "Take re-sync baselines from the newest progress log on main, not from the last round you remember"
author: Thammanoon
date: 2026-12-15
branch: docs/resync-inventory-2026-12-15
cost: { minutes: 24, tokens: 97995 }
id: l-1a85f9e6
scope: repo
status: active
src: agent
touches:
  - ".specs/resync-2026-12-15-progress.md"
  - en/blue/access-control/permission.md
  - en/blue/access-control/user.md
  - en/blue/good-receive-note.md
  - en/blue/good-receive-note/02-business-rules.md
  - en/blue/good-receive-note/03-user-flow-receiver.md
  - en/blue/good-receive-note/04-test-scenarios-receiver.md
  - en/blue/purchase-order.md
  - en/blue/purchase-order/02-business-rules.md
  - en/blue/purchase-order/03-user-flow-procurement-manager.md
---

## Decided
- 2026-12-15 "update all docs": the baselines were taken from the newest `.specs/resync-*-progress.md` on wiki main (the 12-09 round), after pulling main. That cut the delta from ~220 source commits to ~60.

## Tried and ruled out
- Starting from the previous session's own 12-04 targets: another session had already run a 12-09 re-sync and moved the book to /blue/, so most of the commits counted were already documented (Budgets tab, post-to-AP, Fixed Asset, Excel export).

## Watch out
- Always `git pull` wiki main and `ls .specs | sort` before counting source commits. Re-syncs run from several sessions.
- Source repo checkouts lag far behind (carmen-backstage was 275 commits behind). Read through `origin/main` with git show/log, never the working tree.
- Backstage plugin code lives in `carmen-backstage-plugin-*` repos. Check them with `gh api repos/.../commits?since=` as well as the host repo.
- In auto mode the Wiki.js push (push_pages.py) is blocked again. Hand the owner the commands, and open PRs after they report failed 0.

In the code:
- `.specs/resync-2026-12-15-progress.md`, `.specs/resync-2026-12-15-backstage-progress.md`
