# Re-sync 2026-12-09 — Backstage progress log

Baselines: carmen-backstage `2b362c3f..7b1605d9` (65 commits), micro-report `b20f012..08765cb` (11), carmen-turborepo-backend `142e9a387..6979c2c4b` (Backstage-relevant: `90964dfdf`, `e51ebaf8b`, `d4b8c1420`, `d7fcd7893`; the rest are Inventory). The 13 plugin repos `carmen-backstage-plugin-*` were read at origin/main; pins from `git ls-tree origin/main src/plugins/` at `7b1605d9`. No screenshot recapture (no Backstage capture available); the new Plugins page has no screenshot. Inventory book files were not edited.

## Change map

| Module | Source change | Wiki pages | Action |
|---|---|---|---|
| plugins (new) | Plugins page `/backstage/plugins` (`435378fe`), runtime plugins loader (`56a789cf`), signing (`a10bd5dc`), `DEV_PLUGIN_MODE` (`3d84e892`), backend `90964dfdf` (`tb_backstage_plugin`, `/api-system/plugins`) | `plugins.md`, `plugins/data-model.md` (new, EN+TH) | new — done |
| plugins / architecture | Host + 13 plugin submodules (`3b8128b2`, `4ff2dcb4`), SDK (`c0f42da4`, `3c538375`), docs (`ee9c846c`) | `plugins/architecture.md` (new, EN+TH): plugin → module table, manifest, SDK, modes, submodule how-to, source-path move rule | new — done |
| ai-providers → ai-purchase-request-price-finder | Plugin renamed (`92a7cc29`, `f37935cc`): route `/ai-purchase-request-price-finder`, id/feature/permission `ai_purchase_request_price_finder`; backend `d4b8c1420` | module landing + `data-model.md` + `ui-screens.md` moved (`git mv`, EN+TH); `backstage.md`, `rbac/permissions.md`, `feature-flags.md`, `feature-flags/data-model.md`, `changelog.md`, `scripts/nav-overrides.yaml` | **slug moved** — done |
| feature-flags | Catalog now assembled from plugin `features` (`getFeatureCatalog`); `CORE_FEATURE_CATALOG` empty; key renamed | `feature-flags.md`, `feature-flags/data-model.md` | edit — done |
| rbac | New core row `/backstage/plugins` (`requireSuperAdmin`); AI row renamed | `rbac/permissions.md` | edit — done |
| applications | API catalog 1,241 → 1,268 keys / 194 → 198 modules (`90964dfdf`, `e51ebaf8b`; plus Inventory-side keys); screens now in `carmen-backstage-plugin-applications` | `applications.md` | edit — done |
| report-templates / designer | GrowToBottom (`0b17e686`), ShiftMode (`8350e44a`), conditional-format borders (`d99eb3b8`, `4fd072da`), table cell style (`e4311588`, `ba016042`), chart binding (`229021e2`, `fc5ac046`, `971e088d`) | `report-designer.md` new §6.7, §7 rows | edit — done |
| report-templates / engine | Rounding half away from zero (`2b88cc36`), decimal-exact Sum (`40d62eff`) | `report-designer.md` §7 rows | edit — done |
| report-templates / Excel | `report-render --format xlsx` (`d92e805a`), micro-report `2dda42e` (`export-excel`, `has_excel`), gateway `d7fcd7893` | `report-designer.md` §5, §6.6, §8; `report-templates.md`; `data-model.md` | edit — done |
| report-templates / FRX | `e8a37418`, `e05dee86`, `028ce734`, `d982265e`, `4b7c1af8`, `42d199b3`, `4d8ff9a4` (info instead of review notes) | `report-designer.md` §7.2; `ui-screens.md` §5.7 | edit — done |
| report-templates / xml-spec | New `<Extra>` keys, chart fields | `xml-spec.md` §3.4 | edit — done |
| changelog | Rename and plugin split are not in `changelog.json` (`unreleased` is empty) | `changelog.md` §6 | edit — done |
| coverage checklist | Plugins module (+8), Report Templates (+5), AI rename | `.specs/platform-coverage-checklist.md` | edit — done |
| micro-report | `report-render` vendor bumps (`25f6c3c`, `3363c0b`, `8a487fd`, `4e2a372`, `377684d`), docs `34065ce` | covered by designer §6.6–6.7, §7 | none |

TH mirrors every EN change. `date` is `2026-12-09T12:00:00.000Z` on edited pages; new pages set `dateCreated` to the same value.

## Code findings

- **The report designer moved into the reporting plugin.** `src/carmenReportDesigner/` no longer exists in the host; it is `carmenReportDesigner/` in `carmen-backstage-plugin-reporting` (mounted at `src/plugins/reporting/carmenReportDesigner/`). The same holds for `pages/ReportTemplateEdit.tsx`, `utils/designerReport.ts` and the other report utils. The task brief assumed it stayed in the host; the designer pages and the architecture page now say so. Host scripts (`build-report-render.ts`, `check-report-engine.ts`) stay.
- **The UI labels of the AI plugin did not change.** Sidebar "Purchase Request" (`nav.aiProvidersShort`) and heading "Purchase Request AI Providers" (`nav.aiProviders`) are unchanged; the API path `/api-system/ai-providers` and table `tb_ai_provider` too. Only plugin name, route, plugin id, feature key and permission resource changed. The wiki page is titled with the plugin name and says so.
- **`carmen-backstage-e2e` is stale for the AI page.** `tests/backstage-pages/backstage-pages-smoke.spec.ts` (HEAD `3170834`) still uses `/purchase-request-ai-providers` and asserts a sidebar link `a[href="/purchase-request-ai-providers"]`, which the new nav no longer has. The heading/data cases still pass via the redirect; the sidebar case would fail.
- **Excel export is gated by `allow_run`, not `allow_export`.** micro-report `ExportExcel` requires a designer list template and `RunAllowed()`; `has_excel` mirrors it. No Export XML is needed.
- **Excel and the Inventory book.** The new `has_excel` flag and `POST /api/:bu_code/reports/export-excel` (gateway) serve BU-facing report lists; whether the Inventory frontend or its reporting wiki page uses them was not checked (Inventory book not edited, see the note in the reply).
- **Plugin `plugin.*` api_names are in the Applications catalog** (`plugin.delete`, `.findActive`, `.findAll`, `.install`, `.updateStatus`); the catalog also grew by `asset-categories.*`, `asset-depreciation.*`, `asset-register.*` (Inventory modules), `goodReceivedNote.postToAp` and `purchaseRequest.findBudget`.
- **Id rename means a new plugin row.** A zip with `id: ai_purchase_request_price_finder` installs beside an old `ai_providers` row (the backend keys on `plugin_id`); the old row must be turned off and deleted. The backend repo still carries a test fixture zip named `carmen-backstage-plugin-ai-providers-1.0.0.zip` (committed in `90964dfdf`).
- Gap matrix (`docs/report-designer/fastreport-gap-matrix.md`, `95670030`) was not re-read in full; the multiple-data-band mismatch noted on 2026-12-04 was not re-checked.

## Unverified

- No live run: the Plugins page, upload, and runtime boot were not exercised against a server. Behaviour is from source (`PluginManagement.tsx`, `boot.ts`, `loader.ts`, gateway and micro-cluster services).
- The behaviour of an old `report-render` binary given `--format xlsx` is inferred, not run.
- Path mapping for files other than those named in `plugins/architecture.md` §7 and the AI, Applications and report-designer pages was not re-checked. Other module pages still cite pre-split `src/pages/...` and `backstageNav.ts:<line>` locations; §7 of the architecture page gives the rule.
- `updated_by_name` on the Plugins rows is read by the SPA, but the gateway's `toPluginItem` returns only `updated_by_id`; whether another layer adds the name was not traced. The page describes it as "when present".

## Wiki.js pages to delete after the new pages are pushed

Old slug `ai-providers` no longer exists on disk. Delete on dev Wiki.js (the production wiki):

- `/en/backstage/ai-providers`, `/en/backstage/ai-providers/data-model`, `/en/backstage/ai-providers/ui-screens`
- `/th/backstage/ai-providers`, `/th/backstage/ai-providers/data-model`, `/th/backstage/ai-providers/ui-screens`

No screenshot folder existed for this module, so no asset moves. Nav: `scripts/nav-overrides.yaml` now lists `ai-purchase-request-price-finder` and `plugins` (the nav sync must run after the push).

## Out-of-scope link breakage (Inventory book, not edited)

`en/inventory/system-config/ask-ai.md` and `th/inventory/system-config/ask-ai.md` link to `/en|th/backstage/ai-providers` (line 20). After the old page is deleted those links 404. Repoint them to `/en|th/backstage/ai-purchase-request-price-finder` in the Inventory branch.
