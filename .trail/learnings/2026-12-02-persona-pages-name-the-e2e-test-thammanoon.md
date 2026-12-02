---
title: "Persona pages name the E2E test account to log in with; the account comes from what the E2E specs actually use, not the persona's name"
author: Thammanoon
date: 2026-12-02
branch: docs/test-account-login
cost: { minutes: 31, tokens: 211851 }
id: l-9be26288
scope: repo
status: active
src: agent
touches:
  - en/inventory/product/04-test-scenarios-product-admin.md
  - en/inventory/purchase-request/04-test-scenarios-approver.md
  - en/inventory/test-accounts.md
  - scripts/check_login_as.sh
  - th/inventory/product/04-test-scenarios-product-admin.md
  - th/inventory/purchase-request/04-test-scenarios-approver.md
  - th/inventory/test-accounts.md
  - en/inventory/recipe/03-user-flow-audit-config.md
  - en/inventory/recipe/03-user-flow-chef.md
  - en/inventory/recipe/03-user-flow-cost-controller.md
---

## Decided
- Testers couldn't tell which account to use, so every Inventory persona page (EN+TH) carries a Login-as line, backed by one central map (module × persona → account, 49 rows). Owner picked "page line + central page + per-row exceptions" over renaming pages to the 9 accounts (would break URLs) or a column on every row (too much churn).
- Mapping follows the E2E specs' fixtures, not persona names: e.g. SR requester and period-end operator → Purchase, PO approver → FC. Personas whose function exists but have no account (count-lead, counter, chef, store-keeper in adjustments) → Admin, flagged "no dedicated account" because Admin bypasses permission checks and can't test permission rows. Correction/status pages and external parties → "No dedicated test account".
- Assumed (owner said go ahead): manual testers use the same 3 TEST BUs as E2E and all 9 accounts reach all 3.

## Tried and ruled out
- Describing a PR chain HOD → FC → GM: wrong. The TEST BUs' PR workflow is Create → HOD Approval → Purchase; FC/GM/Budget only appear in permission/scope checks in the PR specs.

## Watch out
- Passwords live in plain text in the E2E repo — never copy them into the wiki. Grepping for the password digits also hits barcodes (8851234567890); match with non-digit boundaries.
- Legacy *@blueledgers.com aliases map via the E2E auth.paths file; bann@/pa@/sk@/bc@ have no alias — mark legacy, don't invent. Never put the legacy marker inside a code span (it corrupts expected values).
- StoreManager holds only stock_out.view, so E2E uses Admin for adjustments. The movement/period-close suites use a separate @carmen.com account set on CARMEN-AVG/FIFO.
- Nav dry-run needs live WIKI_API_URL/TOKEN.

In the code:
- en|th/inventory/test-accounts.md, scripts/check_login_as.sh (`bash scripts/check_login_as.sh en|th|parity`)
- ../carmen-frontend-e2e/tests/test-users.ts, tests/fixtures/auth.paths.ts, tests/movement-users.ts
- spec/plan: .specs/2026-12-02-test-account-login-{design,plan}.md
