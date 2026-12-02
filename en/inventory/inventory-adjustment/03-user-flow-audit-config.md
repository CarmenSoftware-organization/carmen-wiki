---
title: Inventory Adjustment — User Flow — Audit & Config
description: Correction notice — no dedicated Auditor or System Administrator surface exists for this module beyond the generic reason-code master.
published: true
date: '2026-12-02T07:45:02.000Z'
tags: inventory-adjustment, user-flow, audit, sysadmin, carmen-software
editor: markdown
dateCreated: 2026-05-15T13:00:00.000Z
---

# Inventory Adjustment — User Flow — Audit & Config

> **Login as:** No dedicated test account — see [test accounts](/en/inventory/test-accounts)

> **Correction notice.** This page previously described a System Administrator configuring reason-code GL mappings, tenant thresholds, and RBAC, plus an Auditor running SoD-compliance checks, lot-recall traces, and void-chain verification specific to this module. None of it exists in the current source, beyond the real (and much smaller) reason-code master-data screen.

## What was checked

- The real configuration surfaces for this module are the reason-code master (`/config/adjustment-type`, [master-data/adjustment-type](/en/inventory/master-data/adjustment-type)) — a plain CRUD screen for `code`, `name`, `type` (`stock_in`/`stock_out`), `description`, `note`, `is_active`, plus the nullable `chart_of_accounts_id` (read by the physical-count submit to default the compensating lines' mandatory dimensions, and by the IA-commit dimension checkpoint through the account mapping; still never used to post GL) — and, since 2026-11, the per-BU switch `dimension.ia.enabled` (in `tb_business_unit.config`, the replacement for the env `LINE_DIMENSIONS_ENABLED`) that turns on per-line dimension chips and the commit-time per-account dimension checkpoint. No document-required flag, no quality-check flag, no threshold configuration of any kind.
- A repo-wide search for `threshold` scoped to this module and its shared services found zero hits.
- A repo-wide search for a segregation-of-duties cross-check (e.g. a `buyer_id`/`created_by_id` comparison between a receipt and a write-off, or a "drafter may not commit" rule) found no matching code in `stock-in.service.ts` / `stock-out.service.ts` (re-run 2026-09-22 — the new `commit()` method checks status, date, lines and on-hand only).
- No lot-recall trace screen, void-chain verification screen, or audit-trail workspace specific to this module was found in the frontend routes.
- The only E2E spec touching this module's config surface is `031-adjustment-type.spec.ts`, which covers ordinary reason-code CRUD (code uniqueness, active/inactive toggle) — nothing threshold- or GL-related; the module's own flows are covered by `tests/731-inventory-adjustment.spec.ts` and `tests/732-inventory-adjustment-stock.spec.ts`.

## Claim status

| Previously claimed | Status | What the source actually shows |
| ------------------- | ------ | -------------------------------- |
| System Administrator sets `info.glAccount`, `requiresDocument`, `requiresQualityCheck`, thresholds | **Fabricated** | `tb_adjustment_type` has no such fields; the real reason-code screen only edits `code`/`name`/`type`/`description`/`note`/`is_active`. |
| Auditor runs SoD-compliance checks, lot-recall traces, void-chain verification for this module | **Fabricated** | No matching route, component, or backend query was found. |
| Configuration changes apply "prospectively" to a threshold ladder | **Fabricated** | There is no threshold ladder to apply changes to. |

## Where to look instead

- [master-data/adjustment-type](/en/inventory/master-data/adjustment-type) — the real reason-code CRUD screen.
- [03 — User Flow](/en/inventory/inventory-adjustment/03-user-flow) — the actual document lifecycle for this module.
- [02 — Business Rules](/en/inventory/inventory-adjustment/02-business-rules) — the module's real rules, with no authorization ladder.
- E2E: `../carmen-frontend-e2e/tests/031-adjustment-type.spec.ts` — the real reason-code CRUD spec.
