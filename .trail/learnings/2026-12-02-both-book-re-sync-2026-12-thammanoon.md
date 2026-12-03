---
title: "Both-book re-sync 2026-12-02: diff-based catch-up, EN+TH together, with screenshot recapture"
author: Thammanoon
date: 2026-12-02
branch: docs/resync-backstage-2026-12-02
cost: { minutes: 10, tokens: 95559 }
id: l-c7ecca7c
scope: repo
status: active
src: agent
touches:
  - AGENTS.md
  - CLAUDE.md
  - en/backstage/activity-events.md
  - en/backstage/applications.md
  - en/backstage/applications/ui-screens.md
  - en/backstage/backstage-config.md
  - en/backstage/backstage-migrations.md
  - en/backstage/broadcasts.md
  - en/backstage/broadcasts/ui-screens.md
  - en/backstage/business-units.md
---

## Decided
- 2026-12-02: the owner asked to "recheck all and update". They picked a routine diff-based catch-up for both books (not a full 676-page audit), with EN and TH in the same PR. This differs from the 2026-09-22 and 2026-10-27 rounds, which were EN only.
- Screenshots are part of this round. Backstage gets a full recapture and its asset path moves to /screenshots/backstage/ (reversing the 2026-10-29 "keep /screenshots/platform/" call). Inventory recaptures only the screens that changed since the PR #36 capture.
- Inventory captures use the carmen-frontend-e2e test users (default Admin plus the role matrix). Do not set WIKI_CAPTURE_EMAIL, because it disables the role matrix. The old ZB01 capture user is dropped.
- Executed subagent-driven, one branch and PR per book, Backstage first. The owner merges, and the owner creates scripts/.env (Wiki.js creds) themselves.

## Watch out
- carmen/docs was last changed 2025-12-09, so treat it as stale. Code and E2E win.
- carmen-backstage, micro-report, micro-cronjobs, bruno and carmen are now cloned beside carmen-wiki. Read source from origin/main and don't pull the owner's working copies.

In the code:
- .specs/2026-12-02-resync-design.md, .specs/2026-12-02-resync-plan.md, .specs/resync-2026-12-02-progress.md (baselines table)
- carmen-backstage-e2e capture: WIKI_ASSETS_DIR=../carmen-wiki/assets/screenshots/backstage bun run wiki:capture
