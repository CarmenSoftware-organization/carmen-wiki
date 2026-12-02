# Test-account "Login as" for persona pages — Design

**Date:** 2026-12-02
**Book:** Inventory (`en/inventory/`, `th/inventory/`)
**Source of truth:** `../carmen-frontend-e2e/` (`tests/test-users.ts`, `tests/fixtures/auth.paths.ts`, specs under `tests/`)

## 1. Intent

Testers open a persona page (`03-user-flow-<persona>.md` or `04-test-scenarios-<persona>.md`) and cannot tell which account to log in with. The wiki names ~20 abstract personas (audit-config, finance, purchaser, inventory-controller, store-keeper, receiver, counter, chef, vendor, …); the E2E suite logs in with 9 real test accounts. Nothing connects the two.

Success: a tester on any persona page sees, without leaving the page, which test account to log in as — and, for any scenario that needs a different account, sees that on the scenario row.

## 2. Goals / Non-goals / Anti-goals

| | |
|---|---|
| **Goals** | Every persona page states its primary login account. Scenarios that need a different account say so inline. One central page maps persona → account and lists the TEST BUs. |
| **Non-goals** | Renaming persona pages or merging personas into the 9 accounts. Rewriting scenario content. Covering the Backstage book. Updating screenshots (stashed separately). |
| **Anti-goals** | Publishing passwords in the wiki. Inventing a mapping where the E2E suite or role permissions don't support it — an unmapped persona is labelled as such, not guessed. Breaking existing URLs/links. |

## 3. The 9 test accounts (from `tests/test-users.ts`)

| Role | Login email |
|------|-------------|
| Requestor | `carmensoftware.dev+requestor@gmail.com` |
| HOD | `carmensoftware.dev+hod@gmail.com` |
| Purchase | `carmensoftware.dev+purchase@gmail.com` |
| FC | `carmensoftware.dev+fc@gmail.com` |
| GM | `carmensoftware.dev+gm@gmail.com` |
| Owner | `carmensoftware.dev+owner@gmail.com` |
| StoreManager | `carmensoftware.dev+storemanager@gmail.com` |
| Budget | `carmensoftware.dev+budget@gmail.com` |
| Admin | `carmensoftware.dev+admin@gmail.com` |

TEST BUs (one per cost method): `BU-GR2VYNKQ` average (default), `BU-96EAT3GX` fifo, `BU-0706T34Y` average_per_location.

Legacy `*@blueledgers.com` addresses cited in some wiki pages map to these via `tests/fixtures/auth.paths.ts`; they are replaced with the current address.

## 4. Approaches considered

| Approach | Trade-off | Decision |
|----------|-----------|----------|
| **A. Page-level "Login as" line + central mapping page** | No URL churn, small edit per page; can't express per-scenario exceptions | **Chosen** (with C-lite) |
| B. Rename persona pages to the 9 accounts | Matches E2E exactly, but merges personas, breaks EN+TH URLs, large rewrite | Rejected |
| C. "Login as" column on every scenario row | Most precise, but hundreds of rows to edit | Used only for exceptions (C-lite) |

User picked A + C-lite on 2026-12-02.

## 5. Design

### 5.1 Central page — `en/inventory/test-accounts.md` + `th/inventory/test-accounts.md`

Standard Wiki.js frontmatter (both `date` and `dateCreated` = creation timestamp). Numbered sections:

1. **Test accounts** — the table in §3 (role, email). Explicit line: passwords are in the E2E repo (`tests/test-users.ts`), not reproduced here.
2. **Test business units** — the 3 TEST BUs and their cost method; `BU-GR2VYNKQ` is the default. Assumed (user, 2026-12-02): manual testers use the same TEST BUs as E2E and all 9 accounts can open all 3. Include a warning: these BUs are rebuilt by `bun run data:reset` and touched by the period-close suite (partly irreversible), so manual data may be wiped or changed by automated runs. No shared environment URL is named (E2E defaults to localhost).
3. **Persona → account map** — one row per **module + persona** (≈60 rows, grouped by module), because the same slug means different work per module (e.g. `purchaser` in PR vs product; `audit-config` mixes auditor and system-admin work) *(builder's call)*. Columns: module, persona, primary account, basis (which E2E spec/fixture or permission shows it), notes. Personas with no matching account are marked **No dedicated account** with the closest workable account (if any) and why.
4. **Edge Cases** — e.g. a persona needing two accounts (approver chain HOD → FC → GM), permission-denial scenarios using a deliberately under-privileged account.

Linked from `en/inventory.md` (book landing) and from every persona page's Login-as line.

### 5.2 Persona pages — page-level line

On every `03-user-flow-<persona>.md` and `04-test-scenarios-<persona>.md` (EN + TH), directly under the existing `> **Persona:** …` blockquote line (or under the H1 where that line is absent), add one blockquote line, separated from the Persona line by a blank `>` line so it renders as its own paragraph *(builder's call)*:

```
> **Login as:** FC — `carmensoftware.dev+fc@gmail.com` · BU `BU-GR2VYNKQ` (average) · [all test accounts](/en/inventory/test-accounts)
```

TH uses the same line with the label **เข้าสู่ระบบด้วย:** and the `/th/` link. BU is included only when the page's scenarios depend on cost method; otherwise omitted. Unmapped personas get `> **Login as:** No dedicated test account — see [test accounts](…)`.

Generic `03-user-flow.md` / `04-test-scenarios.md` index pages get no line (they cover many personas) but link to the central page.

### 5.3 Scenario exceptions (C-lite)

Where a scenario row needs an account other than the page's primary one (permission-denial checks, multi-stage approvals, cross-persona setup), append to that row's Preconditions cell: `**Login as:** Requestor` (name only; email is on the central page). Rows using the primary account are not touched.

Existing inline `requestor@blueledgers.com`-style references are rewritten to the current address.

### 5.4 Mapping method

For each persona: (1) find E2E specs whose journey matches the persona (e.g. `302-pr-creator-journey` → Requestor, `304-pr-purchaser-journey` → Purchase) and read which `user`/role they log in as; (2) where no spec exists, use role permissions (E2E helpers/comments, Preconfig seed, frontend permission gates) to pick the least-privileged account that can perform the persona's actions; (3) if nothing fits, mark unmapped. Record the basis in the §5.1 table.

### 5.5 Frontmatter

Every edited page: update `date` to the edit timestamp; never touch `dateCreated`.

## 6. Constraints

- No passwords in the wiki.
- EN and TH must stay in step (same pages, same mappings).
- No inline cross-locale links (Wiki.js handles locale toggle).
- Work branches off `docs/resync-inventory-2026-11-28` (unmerged, edits the same persona pages) to avoid conflicts; PR targets `main` after that branch merges, or is stacked on it.

## 7. Left to the builder

- Exact persona → account choices, following §5.4, recorded with basis.
- Identifying which scenario rows are exceptions (§5.3).
- Thai wording beyond the label above, matching existing TH page style.
