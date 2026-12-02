# Test-account "Login as" Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every Inventory persona page (EN + TH) tells a tester which E2E test account to log in as, backed by one central mapping page.

**Architecture:** Content-only change. A new `test-accounts.md` page per locale holds the accounts, TEST BUs and a module × persona → account map. Each `03-user-flow-<persona>.md` / `04-test-scenarios-<persona>.md` gets a one-line "Login as" at the end of its `> **At a Glance**` blockquote; scenario rows needing another account get an inline note.

**Tech Stack:** Wiki.js Markdown, git storage. Verification with `grep`/`find` and `scripts/sync_nav.py`.

**Spec:** `.specs/2026-12-02-test-account-login-design.md`

## Global Constraints

- No passwords anywhere in `en/` or `th/` (E2E password is `12345678` — grep for it must return nothing).
- Account emails exactly as in `../carmen-frontend-e2e/tests/test-users.ts` (`carmensoftware.dev+<role>@gmail.com`, roles: requestor, hod, purchase, fc, gm, owner, storemanager, budget, admin).
- TEST BUs: `BU-GR2VYNKQ` average (default), `BU-96EAT3GX` fifo, `BU-0706T34Y` average_per_location.
- EN label `**Login as:**`, TH label `**เข้าสู่ระบบด้วย:**`; link `/en/inventory/test-accounts` / `/th/inventory/test-accounts`. No cross-locale links.
- Edited page: bump `date` to the edit timestamp, never touch `dateCreated`. New page: both equal.
- Numbered `## 1.` sections; central page ends with Edge Cases + Recommendations.
- Mapping basis must cite an E2E spec/fixture or a permission source; unsupported personas are labelled "No dedicated test account", not guessed.
- Branch: `docs/test-account-login`, created from `docs/resync-inventory-2026-11-28`.

## Review Focus

1. Pages with no `> **Persona:**` line (34 EN pages, e.g. `costing/*`, `physical-count/*`, `*-audit-config`, `*-finance`) — the Login-as line still lands at the end of their `At a Glance` blockquote, not in body text.
2. "Correction" pages whose scenarios were removed (e.g. `costing/04-test-scenarios-finance.md`, "No Finance role… exists") — must read "No dedicated test account", never a guessed account.
3. Legacy emails with no E2E alias (`bann@`, `pa@`, `sk@blueledgers.com`) — leave the text, add `(legacy — no current test account)`; do not invent a mapping.
4. Blockquote rendering — Login-as line preceded by a bare `>` line so it is its own paragraph.
5. EN/TH drift — the TH line for each page must name the same account as the EN line.

Each is checked in Task 4's verification script.

---

## File map

| File | Change |
|------|--------|
| `en/inventory/test-accounts.md`, `th/inventory/test-accounts.md` | Create — central page |
| `en/inventory.md`, `th/inventory.md` | Modify — link to central page |
| `scripts/nav-overrides.yaml` | Modify — add `test-accounts` page to Inventory "Overview" group |
| `{en,th}/inventory/<module>/0[34]-{user-flow,test-scenarios}-<persona>.md` (98 + 98) | Modify — Login-as line, scenario-row exceptions, legacy emails |
| `scripts/check_login_as.sh` | Create — verification script used by every task |

Modules and personas (49 module × persona rows):

| Module | Personas |
|--------|----------|
| costing | auditor, finance, inventory-controller |
| good-receive-note | audit-config, finance, purchaser, receiver |
| inventory | audit-config, finance, inventory-controller, store-keeper |
| inventory-adjustment | audit-config, finance, inventory-controller, store-keeper |
| physical-count | audit-config, count-lead, counter |
| product | product-admin, purchaser, store-keeper |
| purchase-order | audit-config, finance, procurement-manager, purchaser, receiver, vendor |
| purchase-request | approver, audit-config, procurement-manager, purchaser, requestor |
| recipe | audit-config, chef, cost-controller, outlet-manager, procurement-fb-ops |
| spot-check | audit-config, counter, inventory-controller |
| store-requisition | approver, audit-config, fulfiller, receiver, requester |
| vendor-pricelist | audit-config, finance, purchaser, vendor |

---

### Task 1: Verification script + EN central page with mapping

**Files:**
- Create: `scripts/check_login_as.sh`
- Create: `en/inventory/test-accounts.md`

**Interfaces:**
- Produces: `scripts/check_login_as.sh <locale> [module…]` — exits 0 when every persona page in the given modules has exactly one Login-as line linking to the central page, preceded by a bare `>` line, inside the At-a-Glance blockquote; no `12345678` in `en/` `th/`; no aliased legacy email (`{purchase,admin,requestor,hod,fc,gm,owner,storemanager,budget}@blueledgers.com`) remains; central page exists with 49 map rows. Prints each failing file.
- Produces: the module × persona → account table (§3 of the central page) — Tasks 2–3 read the account for each page from it.

- [ ] **Step 1:** Write `scripts/check_login_as.sh` with the checks above (bash + grep/awk, macOS-compatible).
- [ ] **Step 2:** Run `bash scripts/check_login_as.sh en` — expected FAIL (central page missing, 98 pages without line).
- [ ] **Step 3:** Research mapping per spec §5.4: for each of the 49 rows read the persona page's "E2E coverage" line, the referenced specs in `../carmen-frontend-e2e/tests/` (fixture names like `requestorTest`, `test.use({ user: … })`, `role: "…"`), and permission notes (`tests/helpers/*-api.ts` comments, e.g. "StoreManager has only stock_out.view"). Record account + basis.
- [ ] **Step 4:** Write `en/inventory/test-accounts.md`: frontmatter (title "Test Accounts", tags `test-accounts, e2e, qa, inventory, carmen-software`), sections `## 1. Test accounts`, `## 2. Test business units` (incl. data:reset / period-close warning, localhost default), `## 3. Persona → account map` (columns: Module, Persona, Login as, Basis, Notes; grouped by module), `## 4. Edge Cases` (table: approver chain HOD → FC → GM, permission-denial rows, correction pages, legacy emails without alias), `## 5. Recommendations`.
- [ ] **Step 5:** Run `bash scripts/check_login_as.sh en` — central-page checks pass (page-line checks still fail; expected).
- [ ] **Step 6:** Commit `scripts/check_login_as.sh en/inventory/test-accounts.md` — `docs(inventory): add test-accounts page mapping personas to E2E logins`.

### Task 2: TH central page, landing links, nav

**Files:**
- Create: `th/inventory/test-accounts.md`
- Modify: `en/inventory.md`, `th/inventory.md` (row in `## 1. Overview` table), `scripts/nav-overrides.yaml` (Overview group, `slug: test-accounts`, `label_en: "Test Accounts"`, `label_th: "บัญชีทดสอบ"`)

**Interfaces:**
- Consumes: Task 1 map (same accounts, same row order).

- [ ] **Step 1:** Translate the central page to Thai, matching existing TH style (technical terms stay English, as in `th/inventory/costing/04-test-scenarios-finance.md`).
- [ ] **Step 2:** Add landing rows and nav entry; bump `date` on both landing pages.
- [ ] **Step 3:** Run `python3 scripts/sync_nav.py --dry-run --verbose` — expected: diff shows only the added `test-accounts` entry for both locales.
- [ ] **Step 4:** Run `diff <(grep -c '^| ' en/inventory/test-accounts.md) <(grep -c '^| ' th/inventory/test-accounts.md)` — expected: no output.
- [ ] **Step 5:** Commit — `docs(inventory): Thai test-accounts page and nav entry`.

### Task 3: Login-as lines on persona pages (EN + TH), by module group

Run three times, one per group, committing after each:
- **3a Procurement:** purchase-request, purchase-order, good-receive-note, vendor-pricelist, product
- **3b Stock operations:** inventory, inventory-adjustment, physical-count, spot-check, costing
- **3c Store & recipe:** store-requisition, recipe

**Files:** `{en,th}/inventory/<module>/0[34]-{user-flow,test-scenarios}-<persona>.md` for the group.

**Interfaces:**
- Consumes: Task 1 map; `scripts/check_login_as.sh`.

- [ ] **Step 1:** Run `bash scripts/check_login_as.sh en <modules>` and `… th <modules>` — expected FAIL listing the group's pages.
- [ ] **Step 2:** On each page, append to the end of the `> **At a Glance**` blockquote:
  ```
  >
  > **Login as:** <Role> — `carmensoftware.dev+<role>@gmail.com` · [all test accounts](/en/inventory/test-accounts)
  ```
  Add ` · BU <code> (<method>)` only when the page's scenarios depend on cost method (costing, inventory, inventory-adjustment valuation rows). Unmapped: `> **Login as:** No dedicated test account — see [test accounts](/en/inventory/test-accounts)`. TH: same with `**เข้าสู่ระบบด้วย:**` and `/th/` link.
- [ ] **Step 3:** In `04-test-scenarios-*` tables, for rows needing a different account (Permission rows, multi-stage approvals, cross-persona setup), append `**Login as:** <Role>` to the Preconditions cell. Replace aliased `*@blueledgers.com` with the current email; mark unaliased ones `(legacy — no current test account)`.
- [ ] **Step 4:** Bump `date` on every edited page.
- [ ] **Step 5:** Run both checks again — expected PASS for the group; also `git diff --stat` touches only the group's files.
- [ ] **Step 6:** Commit — `docs(inventory): Login-as lines for <group> persona pages (EN+TH)`.

### Task 4: Whole-book verification and PR prep

- [ ] **Step 1:** Run `bash scripts/check_login_as.sh en && bash scripts/check_login_as.sh th` — expected exit 0.
- [ ] **Step 2:** EN/TH parity: for each persona page pair, the account email in the Login-as line matches — expected no mismatches (add as a check in the script).
- [ ] **Step 3:** `grep -rn "12345678" en th` — expected no output. `git diff docs/resync-inventory-2026-11-28 -- en th | grep '^[-+]dateCreated'` — expected only the two new pages' `+dateCreated` lines.
- [ ] **Step 4:** `trail check` — fix any conflict or note why in the PR.
- [ ] **Step 5:** Push and open PR (stacked on `docs/resync-inventory-2026-11-28`) only when the user asks.
