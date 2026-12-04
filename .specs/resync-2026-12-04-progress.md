# Re-sync 2026-12-04 — progress log

Incremental follow-up to the 2026-12-02 re-sync (`.specs/2026-12-02-resync-plan.md`). Same rules: EN+TH together, `date` bumped, `dateCreated` untouched, `carmen/docs` not edited, owner merges. No screenshot recapture and no ~10-page spot-check this round, because only two days of source changes are covered.

## Baselines

| Book | Repo | Baseline (2026-12-02 target) | Target (origin/main 2026-12-04) | Commits |
|---|---|---|---|---|
| Backstage | carmen-backstage | `d0ee59d1d` | `2b362c3f` | 190 |
| Backstage | micro-report | `65fb790b3` | `b20f012` | 24 |
| Both | carmen-turborepo-backend | `0439c1646` | `142e9a387` | 7 |
| Inventory | carmen-frontend | `25536c175` | `693e3b94` | 12 |
| — | micro-cronjobs, carmen-backstage-e2e, carmen-frontend-e2e, carmen-turborepo-backend-bruno | — | — | 0 |

## Inventory

### Change map

| Module | Source change | Wiki pages | Action |
|---|---|---|---|
| system-config/workflow | Asset Register / Asset Disposal workflow types (BE `cde626c82`, `b09ec73d4`; FE `c603a942`, `d66c580b`); `routingFields` per type; single-active AP/AR/Asset | `system-config/workflow.md`, `system-config.md`, `general-ledger.md`, `general-ledger/gl-posting.md` | edit — done |
| system-config/workflow (stale since 2026-11-24) | FE already had JV / AP / AR pages (`74b6055e`); the page still said the FE had only PR/PO/SR | `system-config/workflow.md`, `system-config.md` | edit — done |
| access-control/user-location | Header checkbox ticks every shown location (FE `c1566eb5`); count reads `useWatch` | `access-control/user-location.md`, `system-config.md` changelog | edit — done |
| purchase-order | Swagger apostrophe fix (BE `568749a32`) | — | none — no wiki impact |
| — | backend docs/trail commits | — | none |

### Code findings
- Asset workflows can be configured but there are no asset document tables. The `TODO(asset-doc)` stubs in `workflows.service.ts` and `DOCUMENT_LIST` must be filled once those documents exist, and every routing field (`net_book_value`, `proceeds_amount`, `cost_amount`) must be sent in `requestData`.
