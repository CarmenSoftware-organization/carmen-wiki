# Re-sync 2026-12-02 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bring the Backstage and Inventory books (EN+TH) back in line with source changes since their last syncs, and recapture screenshots. Backstage gets a full set under `/screenshots/backstage/`. Inventory gets only the changed screens.

**Architecture:** Work is diff-based and done one book at a time. For each book: take the source diff since the baseline, map it to the affected wiki pages, fix those pages in EN and TH together, then spot-check about 10 pages. Capture and embed screenshots, log everything in the progress log, push to dev Wiki.js, and open one PR. Backstage goes first. Each book has its own branch, cut from `main`.

**Tech Stack:** Markdown + Wiki.js frontmatter; Python helper scripts in `scripts/`; Playwright capture (`bun run wiki:capture`) in the two e2e repos.

**Spec:** `.specs/2026-12-02-resync-design.md`

## Global Constraints

- Read source from `origin/main`. Never `pull` or switch branches in the owner's working copies.
- Source repos live under `/Users/samutpra/Github/CarmenSoftware-organization/`.
- EN and TH change in the same commit. A TH page mirrors its EN twin's facts, written in Thai.
- On every edited page, bump `date` to the ISO timestamp of the edit. **Never change `dateCreated`.** Keep `description` ≤255 chars.
- No inline cross-locale links. Use numbered `## N.` sections. Use `฿` in examples. Pseudo-code fences have no language tag.
- Every changed claim must trace to source. Cite the source file in the progress log, not on the page, unless the page already uses citations.
- Do not edit `carmen/docs`. Record its drift in `.specs/carmen-docs-drift-2026-12-02.md`.
- Never copy E2E passwords into the wiki or logs.
- Do not file tickets. Code findings go in the progress log.
- **The owner merges.** Claude pushes to dev Wiki.js and opens PRs only.
- Run `trail check` before each PR.

## Baselines

| Book | Repo | Baseline | Target (origin/main 2026-12-02) |
|---|---|---|---|
| Backstage | carmen-backstage | `8405788ff` | `d0ee59d1d` |
| Backstage | carmen-turborepo-backend (`apps/backend-gateway/src/backstage/**` and backstage-facing services) | `c9d788829` | `0439c1646` |
| Backstage | micro-report | `efab7a29a` | `65fb790b3` |
| Backstage | micro-cronjobs | `c5464daf3` | `fa8d97fb2` |
| Backstage | carmen-backstage-e2e | `958488743` | `317083466` |
| Both | carmen-turborepo-backend-bruno | `5c98670` (Backstage) / `3e471ea24` (Inventory) | `b64f43107` |
| Inventory | carmen-frontend | `4a2416bf1` | `25536c175` |
| Inventory | carmen-turborepo-backend | `dea0b6e2c` | `0439c1646` |
| Inventory | carmen-frontend-e2e | `e7b8e9990` | `2a098748a` |

## Review Focus

1. **Missed TH twin.** An EN page changes but its TH twin does not. Expect the same file list in `en/` and `th/` for every commit. Task 3 and Task 8 check this.
2. **`dateCreated` drift.** An agent or edit rewrites `dateCreated`. Expect zero `dateCreated` lines in the diff. Task 3 and Task 8 check this.
3. **404 or denied screenshots embedded.** The capture run saves 404, login, unlicensed and permission-denied screens without failing. Expect every embedded PNG to have been viewed on a contact sheet first. Task 5 and Task 10 check this.
4. **Broken image links after the path move.** A page still points at `/screenshots/platform/`, or at a backstage file that doesn't exist. Expect zero old refs and zero missing files. Task 1 checks this.
5. **Silent push failure.** `push_pages.py` drops pages whose `description` is longer than 255 characters and only shows it in the summary count. Expect failed=0. Task 6 and Task 11 check this.

---

## Backstage book (branch `docs/resync-backstage-2026-12-02`)

### Task 0: Branch and progress log

**Files:**
- Create: `.specs/resync-2026-12-02-progress.md`

- [ ] **Step 1:** `git switch -c docs/resync-backstage-2026-12-02 main`
- [ ] **Step 2:** Create the progress log. Include a header (owner decisions, with a link to the design), the Baselines table copied from this plan, and an empty `## Backstage` section. Inventory gets its own section on its own branch, and both sections are kept on merge.
- [ ] **Step 3:** Commit: `git add .specs/2026-12-02-resync-*.md .specs/resync-2026-12-02-progress.md && git commit -m "docs(specs): re-sync 2026-12-02 design, plan, progress log"`

### Task 1: Move Backstage screenshots to `/screenshots/backstage/`

**Files:**
- Move: `assets/screenshots/platform/` → `assets/screenshots/backstage/`
- Modify: the 88 EN+TH pages that contain `/screenshots/platform/`; `scripts/embed_screenshots.py`; `scripts/upload_assets.py`; `CLAUDE.md`; `AGENTS.md`
- Leave alone: `.specs/` historical docs and `scripts/migrate_books/platform_pages.yaml`

- [ ] **Step 1: Baseline check.** Run `grep -ro '/screenshots/platform/' en th | wc -l`. Expected: 112.
- [ ] **Step 2:** `git mv assets/screenshots/platform assets/screenshots/backstage`
- [ ] **Step 3:** In `en/` and `th/`, replace every `/screenshots/platform/` with `/screenshots/backstage/` (use `sed -i ''` on macOS). Change the path constants in the two scripts the same way. Rewrite the CLAUDE.md/AGENTS.md sentence "screenshot asset URLs keep `/screenshots/platform/`" so it says screenshots moved to `/screenshots/backstage/` on 2026-12-02.
- [ ] **Step 4: Verify.**
  - `grep -rn 'screenshots/platform' en th scripts/*.py CLAUDE.md AGENTS.md` → no output.
  - Every embed resolves: `grep -rhoE '/screenshots/backstage/[^) ]+\.png' en th | sort -u | sed 's#^/#assets/#' | while read f; do [ -f "$f" ] || echo MISSING $f; done` → no output.
  - `python3 scripts/embed_screenshots.py --book backstage --dry-run` → reports 0 changes.
- [ ] **Step 5:** Commit: `docs(backstage): move screenshots to /screenshots/backstage/ (EN+TH)`

### Task 2: Map the Backstage source diff to wiki pages

**Files:**
- Modify: `.specs/resync-2026-12-02-progress.md` (`## Backstage` → `### Change map`)

- [ ] **Step 1:** For each Backstage repo in the Baselines table, run `git -C ../<repo> log --oneline <base>..origin/main` and `git -C ../<repo> diff --stat <base>..origin/main`. For the backend, limit to `apps/backend-gateway/src/backstage` plus any service those controllers call.
- [ ] **Step 2:** Group the changes by Backstage module, matching the `en/backstage/<module>/` folders: routes, permissions, enums, form fields, API shapes, report/cron jobs, and new screens.
- [ ] **Step 3:** Write the change map as a table with columns `module | source change (repo:path) | affected wiki pages | action (edit/new/none)`. Every changed source area gets a row, even if its action is `none — no wiki impact`. List any new module with no wiki folder as `new`.
- [ ] **Step 4: Verify.** Every `en/backstage/<module>` named in the map exists, or is marked `new`.
- [ ] **Step 5:** Commit: `docs(specs): Backstage change map for 2026-12-02 re-sync`

### Task 3: Update Backstage pages (EN+TH)

Work one module at a time, in change-map order. Make one commit per module, or per small group of modules.

**Files:**
- Modify/Create: `en/backstage/<module>/**`, `th/backstage/<module>/**`, plus the `<module>.md` landing pages and `en|th/backstage.md` when a module is added
- Modify: `scripts/nav-overrides.yaml` only if a new module needs a nav entry

- [ ] **Step 1:** For each `edit` row, read the cited source at the target SHA (`git show origin/main:<path>`), then correct the page claims in EN, then mirror them into TH. New pages follow `.specs/platform-sub-page-template.md` and the frontmatter rules, with `date` = `dateCreated` = now.
- [ ] **Step 2:** In the change map, mark each row as `done` with the commit SHA.
- [ ] **Step 3: Verify each commit.**
  - `git diff --cached --name-only | sed 's#^th/#en/#' | sort | uniq -u` → no output (EN/TH parity).
  - `git diff --cached | grep '^[-+]dateCreated'` → no output, except new files (`+` only).
  - `python3 .specs/verify_frontmatter.py en/backstage` and `python3 .specs/verify_frontmatter.py th/backstage` → exit 0.
  - `awk` check that no `description:` is longer than 255 chars on changed files.
- [ ] **Step 4:** Commit: `docs(backstage): <module> — re-sync to carmen-backstage d0ee59d1 (EN+TH)`

### Task 4: Spot-check ~10 Backstage pages the diff didn't touch

- [ ] **Step 1:** Pick about 10 pages that no Task 3 commit changed, spread across modules. Bias toward permission tables, enums/status lists and API request/response shapes.
- [ ] **Step 2:** Check each claim against the source at the target SHA. API shapes are checked against Bruno.
- [ ] **Step 3:** Fix anything wrong, using the Task 3 verify steps. Log each page as `ok` or `fixed: <what>` in the progress log under `### Spot-check`.
- [ ] **Step 4:** Commit: `docs(backstage): spot-check fixes (EN+TH)`, or just the progress-log update if nothing needed fixing.

### Task 5: Recapture all Backstage screenshots

**Files:**
- Modify/Create: `assets/screenshots/backstage/**`, and pages where embeds change

- [ ] **Step 1: Preflight.** `../carmen-backstage-e2e/.env` exists. Read `tests/wiki-screenshots/manifest.ts` and drop or note any route that no longer exists in `carmen-backstage` at `d0ee59d1d`. Note only; don't edit the e2e repo.
- [ ] **Step 2: Capture.** In `../carmen-backstage-e2e`, run `WIKI_ASSETS_DIR=../carmen-wiki/assets/screenshots/backstage E2E_NO_WEBSERVER=1 E2E_BASE_URL=<backstage dev URL from .env, else https://carmen-inventory-platform.vercel.app> bun run wiki:capture`. If the dev site is down, stop this task, tell the owner, and carry on to Task 6 without screenshots.
- [ ] **Step 3: Review.** Build PIL contact sheets of every changed PNG in the scratchpad, then view each one. Reject login, permission-denied, unlicensed, 404 and empty-error screens. For each rejected image, restore it with `git show HEAD:<path> > <path>`. Log the rejected images in the progress log under `### Screenshots`.
- [ ] **Step 4: Embed.** Run `python3 scripts/embed_screenshots.py --book backstage --dry-run`, review the result, then run it for real. Mirror any new embed into TH.
- [ ] **Step 5: Verify.** Re-run the Task 1 missing-file check → no output. `git status` shows only PNG and page changes.
- [ ] **Step 6:** Commit: `docs(backstage): recapture screenshots against carmen-backstage d0ee59d1 (EN+TH)`

### Task 6: Checklist, push to dev, PR

- [ ] **Step 1:** Update `.specs/platform-coverage-checklist.md`. Add a `### 2026-12-02 incremental update` note with the target SHAs, adjust existing rows and add rows for any new module.
- [ ] **Step 2: Credentials.** `scripts/.env` (`WIKI_API_URL`, `WIKI_API_TOKEN`) and `.venv` are **missing on this machine**. Create `.venv` with `python3 -m venv .venv && .venv/bin/pip install -r scripts/requirements.txt`, then ask the owner for the dev Wiki.js URL and token, or for the `.env` file. Don't continue past this step without them.
- [ ] **Step 3: Upload assets.** Run `scripts/upload_assets.sh` for `screenshots/backstage`. Leave the old `screenshots/platform` folder in Wiki.js as it is.
- [ ] **Step 4: Push pages.** `git diff --name-only main -- en th | xargs .venv/bin/python scripts/push_pages.py`. Expected summary: failed 0. Then run `scripts/sync_nav.py` if any nav entry changed.
- [ ] **Step 5:** `trail check`. Resolve any conflict, or explain it in the PR body. A conflict with learning `l-2d4f3360` (keep `/screenshots/platform/`) is expected, because the owner reversed that decision on 2026-12-02.
- [ ] **Step 6:** Save a learning that replaces `l-2d4f3360`: `trail note --replaces l-2d4f3360 --title "Backstage screenshots live under /screenshots/backstage/ since 2026-12-02"`. Commit it with the checklist.
- [ ] **Step 7:** `git push -u origin docs/resync-backstage-2026-12-02`, then run `gh pr create`. In the body, give a summary per module, the screenshot counts (captured, rejected), the code findings, and a test plan. End the body with the Claude Code attribution line. Do not merge.

---

## Inventory book (branch `docs/resync-inventory-2026-12-02`)

Run Tasks 7–11 on a branch cut from `main` (`git switch -c docs/resync-inventory-2026-12-02 main`). Bring the progress log over with `git show docs/resync-backstage-2026-12-02:.specs/resync-2026-12-02-progress.md`, then add an `## Inventory` section. Inventory has no path move.

### Task 7: Map the Inventory source diff to wiki pages
Same steps as Task 2, but use the Inventory repos and baselines and the `en/inventory/<module>/` folders. Commit: `docs(specs): Inventory change map for 2026-12-02 re-sync`

### Task 8: Update Inventory pages (EN+TH)
Same steps and verifies as Task 3, under `en|th/inventory/`. Persona pages keep their existing Login-as lines. If a change moves a persona to a different E2E account, update `en|th/inventory/test-accounts.md` and run `bash scripts/check_login_as.sh parity` → exit 0. Commit per module: `docs(inventory): <module> — re-sync to carmen-frontend 25536c17 (EN+TH)`

### Task 9: Spot-check ~10 Inventory pages
Same steps as Task 4.

### Task 10: Capture changed Inventory screens

- [ ] **Step 1:** From the Task 7 change map, list the routes whose UI changed after the PR #36 capture, plus any new routes. Exclude these four: `/system-admin/dashboard-dataset`, `/system-admin/config-email`, `/system-admin/query-dataset` and `/store-operation/wastage-reporting/new`.
- [ ] **Step 2:** In `../carmen-frontend-e2e`, run `WIKI_CAPTURE_WIKI_ONLY=1 E2E_NO_WEBSERVER=1 E2E_BASE_URL=https://carmen-inventory.vercel.app bun run wiki:capture`, filtered to those routes (use the spec's grep/filter option, or `--grep`). Use the test users from `tests/test-users.ts` with the default Admin and the role matrix. **Do not set `WIKI_CAPTURE_EMAIL`.**
- [ ] **Step 3:** Discard any PNG that is not in the Step 1 list (`git show HEAD:<path> > <path>`, or delete it if it's new). Then review the rest as in Task 5 Step 3. If a TEST BU screen comes back unlicensed or denied, log it and don't swap the account.
- [ ] **Step 4:** Embed with `python3 scripts/embed_screenshots.py --book inventory` (`--dry-run` first), keeping EN and TH in parity. Commit: `docs(inventory): recapture changed screens (EN+TH)`

### Task 11: Checklist, push to dev, PR
Same steps as Task 6, using `.specs/process-coverage-checklist.md` and `screenshots/inventory`, with no learning replacement. In the PR body, note that the progress-log add/add conflict with the Backstage PR is resolved by keeping both sections.

---

## Done when

- Both PRs are open. Every row in each change map is `done` or `none`. Each spot-check logged about 10 pages.
- Both dev pushes report failed 0.
- `grep -r 'screenshots/platform' en th` → no output.
- The owner has the two PR links, the list of code findings, and the rejected-screenshot list.
