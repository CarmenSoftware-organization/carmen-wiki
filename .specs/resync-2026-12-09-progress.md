# Re-sync 2026-12-09 — progress log

Incremental follow-up to the 2026-12-04 re-sync (`.specs/resync-2026-12-04-progress.md`). Same rules: EN+TH together, `date` bumped to `2026-12-09T12:00:00.000Z`, `dateCreated` untouched, `carmen/docs` not edited, every claim checked against code (git `log` / `show` / `diff` only, no checkout), owner merges. Numbered sections, comparison tables, tagless pseudo-code fences, baht in examples, absolute-URL markdown links (no pipe wikilinks), Mermaid 8.8.2 constraints. No screenshot recapture this round. Fixed Asset pages and the `ai_provider` permission rename are handled separately; they are listed here only.

## Baselines

| Book | Repo | Baseline (2026-12-04 target) | Target (2026-12-09) | Commits |
|---|---|---|---|---|
| Inventory | carmen-frontend | `693e3b94` | `e91a9ad7` | 40 |
| Inventory | carmen-turborepo-backend | `142e9a387` | `6979c2c4b` | see change map |
| Inventory | micro-data | — | `9561da8` | 1 (`procurement.spend-vs-budget`) |
| Inventory | micro-report | `b20f012` | `08765cb` | `2dda42e` Excel export |
| Inventory | carmen-frontend-e2e | — | `4721a20`, `6968445` | 2 |
| Backstage | carmen-backstage | `2b362c3f` | `7b1605d9` | handled in the Backstage log |

## Inventory

### Change map

| Module | Source change | Wiki pages | Action |
|---|---|---|---|
| purchase-request | Budgets tab (BE `f4e6a291d`…`43bdd85b0`, FE `e756c5ad`, `af4fe3dc`, `d2af5aff`, `8426a835`, `92f02cd9`): rows per location x GL account, soft / hard commitments, PR-date GL period vs active GL budget, in-tab Add / Edit / Remove Budget (PATCH `gl-budgets`); Workflow tab; **replaces the "no budget code path" claim** | `purchase-request.md`, `purchase-request/02-business-rules.md` (`PR_VAL_015` rewritten, `PR_VAL_021` new), `03-user-flow-requestor.md`, `03-user-flow-approver.md`, `04-test-scenarios.md`, `04-test-scenarios-procurement-manager.md` | edit — done |
| purchase-request | Create-from-template stepper + Next hint, template picker workflow filter and creatable-only list, submit "no HOD" validation error | same pages | edit — done |
| templates/purchase-request | List: workflow filter, Created default, item-count column, Updated default, sort by last edit | `templates/purchase-request.md`, `templates.md` | edit — done |
| good-receive-note / general-ledger | GRN to AP is now a separate idempotent `POST …/post-to-ap` (+ automatic run after save (average costing) / commit / approve / update, outcome `ap_post`), average-costing `saved` GRNs billable, `void_gl_jv_id` dropped from the post-to-AP response, FE retry banner and unmapped-products notice on the Journal Voucher tab, `GRN_AP_LINKED_HEADER_ONLY` / `GRN_AP_LINKED_NOT_VOIDABLE` / `GRN_AP_AUTO_POST_FAILED` (BE `31812b32e`, `cf18b9ed4`, `e01c6e0d5`, `6979c2c4b`) | `general-ledger/ap-invoice-from-grn.md` (rewritten flow, routes, § 4, edge cases 2/4/10/11/13-16), `general-ledger.md`, `general-ledger/gl-posting.md` § 2.5 + test row 1 + recommendation 1, `good-receive-note.md` (new 2026-12-09 callout, §2 GL status, commit step, Finance persona), `good-receive-note/01-data-model.md`, `02-business-rules.md` (`GRN_VAL_024`, `GRN_AUTH_013`, `GRN_POST_014`, `GRN_XMOD_007`), `03-user-flow.md`, `03-user-flow-finance.md`, `03-user-flow-receiver.md`, `04-test-scenarios-finance.md` (FIN-AP-07..10) | edit — done |
| dashboard | `procurement.spend-vs-budget` (micro-data `9561da8`; FE `794fb460`, `82029850`): GL-year receipts / year budget, budget bar | `dashboard/widget-workspace.md` § 1.8, `system-config/dashboard-dataset.md` | edit — done |
| reporting-audit | Excel export for Carmen Report Designer list reports (micro-report `2dda42e`, BE `d7fcd7893`, FE `dab1d404`): `has_excel`, `POST …/reports/export-excel` | `reporting-audit/report.md` § 1.4a, `reporting-audit.md` | edit — done |
| e2e | `4721a20` seeded doc numbers follow the month; GRN from-PO wizard Next step | GRN wiki already documents the three-step wizard | none — no wiki impact |
| e2e | `6968445` previously skipped cases now run (152 have empty bodies; 16 real ones fail on dev) | `purchase-order/credit-note.md`, `purchase-order/04-test-scenarios.md` ("61 skipped" was stale) | edit — done |
| asset | Fixed Asset commits (depreciation run, register void / opening, FE depreciation pages) | `fixed-asset*` | handled separately |
| access-control | `ai_provider` permission renamed `ai_purchase_request_price_finder` (BE `d4b8c1420`) | — | handled separately |
| backstage plugins backend | Runtime plugins backend (BE `90964dfdf`, `e51ebaf8b`) | Backstage book | none for Inventory |
| accounting-settings, GL-budget hook rename, learning docs | Radix select fix; hook moved to `hooks/use-gl-budget.ts`; trail notes | — | none — no wiki impact |

### Code findings
- **post-to-AP alias behaviour.** The deprecated `POST …/ap-invoice` now runs the same call, so a second call answers `unchanged` instead of the 422 `AP_GRN_OVER_MATCHED` its Swagger text promised (the Swagger text was removed with the alias rewrite; the older wiki text is corrected).
- **`GRN_AP_AUTO_POST_FAILED` is catalogued as HTTP 500** but is only ever delivered inside a 200 response (`ap_post.message`).
- **`ap_post_pending` has no way to dismiss** for a GRN AP can never bill (permanently missing inventory account mapping): the banner stays until the mapping is fixed or `post_type` changes.
- **E2E `805-ap-from-grn.spec.ts` header comment** still says "inside the commit's own transaction"; the observable result (invoice present when commit returns) is unchanged.
- **Budgets tab is informational**: no submit / approve / verify path reads it (`findBudgetForUser` is called only from the `findBudget` handler).
- **Excel export is gated by `RunAllowed`, not `allow_export`**; `has_excel` requires a designer list template.
- **Unverified in the wiki:** the exact Budgets tab permission for in-tab edits ("visible only to people who can edit GL Budget") was recorded from the FE commit message and dialog code, not exercised on a running stack.
