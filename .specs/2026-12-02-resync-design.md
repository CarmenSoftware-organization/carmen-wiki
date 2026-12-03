# Re-sync 2026-12-02 — design (short)

## Intent

A routine catch-up. Bring both wiki books back in line with source after the
last syncs: Backstage at 2026-10-27 and Inventory at 2026-11-28. Nothing
specific was reported wrong. The owner wants the wiki to match current code
again.

## Goals / non-goals

- **Goals:** fix every wiki claim that the source changes since the last sync
  made wrong, in both books. Update EN and TH together. Add pages for new
  inventory-touching or Backstage features that have no page yet.
- **Non-goals:** a page-by-page audit of all 676 pages. Edits to
  `carmen/docs`.
- **Anti-goals:** inventing behaviour that is not in source. Mirroring E2E
  cases into the wiki (cross-link the e2e catalog instead). Changing
  `dateCreated`.

## Approaches (owner picked A)

| | Approach | Trade-off |
|---|---|---|
| **A** ✅ | Diff-based, one book at a time: source diff since last sync → affected pages → fix EN+TH → spot-check ~10 pages/book (permissions, enums, API shapes) | Proven playbook, traceable, reviewable PRs. Misses pre-existing errors in untouched code. |
| B | Full page-by-page audit | Most thorough, but far too large for a routine catch-up |
| C | A, with both books in parallel via two worktree agents | Faster, but more tokens and harder to merge cleanly |

## Scope and baselines

Read source from `origin/main` and do not pull the owner's working copies. All
repos live under `/Users/samutpra/Github/CarmenSoftware-organization/`.

| Book | Repos | Baseline |
|---|---|---|
| Backstage | carmen-backstage, carmen-turborepo-backend (backstage controllers), micro-report, micro-cronjobs, bruno, carmen-backstage-e2e | 2026-10-27 targets in `resync-2026-10-27-progress.md` (e.g. backstage `8405788f`) |
| Inventory | carmen-frontend, carmen-turborepo-backend, bruno, carmen-frontend-e2e | last `origin/main` commit before the PR #35 cutoff (2026-11-28) |

`carmen/docs` was last changed 2025-12-09 and is stale. Code and E2E win over
it. Drift goes in `.specs/carmen-docs-drift-*.md`.

## Decided

- **Order:** Backstage first (456 + 100 commits), then Inventory (122 FE + 54 BE).
- **Branches/PRs:** one per book: `docs/resync-backstage-2026-12-02`
  and `docs/resync-inventory-2026-12-02`. Coverage checklists are updated in
  the same PR. The progress log is `.specs/resync-2026-12-02-progress.md`,
  with one section per book (keep both sections on merge).
- **Locales:** EN and TH in the same PR.
- **Frontmatter:** bump `date` on edited pages and never touch `dateCreated`.
  Keep Wiki.js `description` ≤255 chars.
- **Publish:** `scripts/push_pages.py` to dev Wiki.js before merge.
  **The owner merges.**
- Run `trail check` before each PR.

## Screenshots (owner added 2026-12-02)

- **Backstage:** a full recapture. The last capture predates 456 backstage
  commits. **The asset path moves to `/screenshots/backstage/`** (owner
  decision 2026-12-02, reversing the 2026-10-29 "keep `/screenshots/platform/`"
  call):
  - Capture with `WIKI_ASSETS_DIR=../carmen-wiki/assets/screenshots/backstage
    bun run wiki:capture` in `carmen-backstage-e2e`. The env override means no
    e2e repo change is needed.
  - `git mv` the existing `assets/screenshots/platform/` to
    `assets/screenshots/backstage/` before capture, so images that don't get
    recaptured keep working.
  - Rewrite every `/screenshots/platform/` embed: 112 references on 88 EN+TH
    pages.
  - Update `scripts/embed_screenshots.py`, `scripts/upload_assets.py`,
    `CLAUDE.md` and `AGENTS.md` to the new path. Leave historical `.specs/`
    docs unchanged.
  - Upload the assets to a new `screenshots/backstage` folder in Wiki.js. Leave
    the old `screenshots/platform` assets in Wiki.js for now and delete them
    only when the owner asks (Claude's call).
  - Save a trail learning that replaces the 2026-10-29 one.
- **Inventory:** the full set was refreshed today (PR #36), so recapture only
  screens that changed or are new since that run. Use `carmen-frontend-e2e`
  `bun run wiki:capture` with `WIKI_CAPTURE_WIKI_ONLY=1`, signed in as the
  test users in `carmen-frontend-e2e` `tests/test-users.ts` (owner decision
  2026-12-02). The default is Admin, with role variants from the role matrix,
  the same setup as the PR #36 run. Do **not** set `WIKI_CAPTURE_EMAIL`,
  because it overrides the role matrix. Do not use the older ZB01 user. If a
  TEST BU screen comes back unlicensed or permission-denied, record it in the
  progress log and do not swap to another account.
- Before embedding, review every PNG on a contact sheet. Reject login,
  permission-denied, unlicensed and 404 screens: the run saves 404 pages
  without failing. Never capture `query-dataset`, `config-email`,
  `dashboard-dataset` or `wastage-reporting/new`.
- Embed with `scripts/embed_screenshots.py` (`--dry-run` first), upload with
  `scripts/upload_assets.py`, then add the new images to the same book PR.
- If a dead route is still in an e2e manifest, note it in the progress log.
  Fixing the e2e repo is out of scope.

## Left to the builder

- How to map changed source files to wiki pages: grep routes, controllers and
  enums.
- Which ~10 pages per book to spot-check.
- Whether a new feature gets its own page or a section on an existing one.
- Which code findings (bugs seen in source) to list in the progress log. Do
  not file tickets.
