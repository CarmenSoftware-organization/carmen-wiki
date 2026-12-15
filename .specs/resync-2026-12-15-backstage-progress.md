# Re-sync 2026-12-15 — Backstage progress log

Baselines: carmen-backstage `7b1605d9..1da8e493` (20 commits, read via `git show origin/main` / `git log`; the local checkout was not moved). Plugin repos read at origin/main: reporting `a8da0da..52aaa4a` (1.0.1 → 1.2.0, PRs #2–#7), dashboard-templates `08ff901` (1.0.0, new), storage-usage `d86beec` (1.0.0, new), licensing `458f072..7a9da65` (1.0.1 → 1.1.0, PR #2, via `gh api`). The other 11 plugin pins are unchanged from `7b1605d9`. No backend, micro-report or E2E change was in scope. No screenshot recapture. Inventory book files were not edited.

## Change map

| Module | Source change | Wiki pages | Action |
|---|---|---|---|
| plugins / architecture | Dashboard Templates own plugin (`1837f720`, reporting `482832c`), Storage Usage own plugin (`e16b1c0a`, licensing PR #2); `.gitmodules` now 15 submodules; `bundled.ts`, `bundledCatalogs.ts`, `translations.ts`, `src/plugins/README.md`, docs 13 → 15 | `plugins/architecture.md` (description, At a Glance, §2 table: reporting 1.2.0, licensing 1.1.0, two new rows, split note, §4 count, §8 two upgrade-order rows, §9 pins), `plugins.md` (§ intro and edge-case count), `backstage.md` (source-layout line, module table link text) | edit — done |
| feature-flags | Key set unchanged (35); `dashboard_templates` now declared by the new plugin, storage-usage declares none | `feature-flags/data-model.md` §3 dated note | edit — done |
| dashboard-templates | Code moved unchanged (diff of every page/service file vs reporting `482832c^` is empty); route, permission, nav group/order 30, feature key unchanged | `dashboard-templates.md` (At a Glance plugin line, replaces stale `backstageNav.ts:30`; §9 SPA paths), `ui-screens.md` and `lifecycle.md` references | edit — done |
| storage-usage | `StorageUsageList.tsx` moved unchanged (empty diff vs licensing `458f072`); route `storage_quota.read` + `widePermission`, nav License Management order 50, no feature, no i18n | `storage-usage.md` (At a Glance plugin line, §7 paths incl. where `BuStorageQuotaCard` / `StorageMeter` now live), `storage-usage/ui-screens.md` references | edit — done |
| report-templates / designer | reporting 1.1.0 schema-driven property panel (PRs #2–#4), 1.1.1 side-label clip fix, data source edit, chart fixed-data errors; host specs/plans `65b0d9c2`, `28909f0e`, `8989ccd0`, `f4e59574` | `report-templates/report-designer.md`: new §6.8 (6.8.1 user view, 6.8.2 schema location and how to add a property), §6 heading range, §6.7 conditional-format border width, §7 dated note (no engine change), §8 four rows, §9 references, description | edit — done |
| changelog | Splits not in `changelog.json` (`unreleased` still empty at `1da8e493`); previous round recorded the plugin split in §6 | `changelog.md` §6 new bullet | edit — done |

TH mirrors every EN change. `date` is `2026-12-15T12:00:00.000Z` on the 22 edited pages; `dateCreated` untouched; every description ≤ 255 characters (longest: report-designer EN 254).

## Code findings

- **Both splits are pure moves.** Dashboard Templates pages, panels, service and i18n are byte-identical to reporting `482832c^`; `StorageUsageList.tsx` is byte-identical to licensing `458f072`. Route, permission, `widePermission`, nav group and `order`, and the `dashboard_templates` feature key are copied unchanged, so sidebar position and saved feature states carry over.
- **Upgrade order matters in production.** Both plugin READMEs: upload Reporting 1.2.0 / Licensing 1.1.0 **before** the new plugin, or the new plugin is refused as a duplicate route. The reverse gap (new Reporting/Licensing without the new plugin) leaves the URL on the host's catch-all `NotFound` (`App.tsx` `path="*"`).
- **Storage Usage has no i18n.** Its strings (`pages.storageQuota.*`, `nav.storageUsage`) stay core strings in host `src/i18n/` because the BU storage card (organization plugin `components/BuStorageQuotaCard.tsx`, host `src/shared/tenancy/.../StorageMeter.tsx`) shares them. It is registered in `bundled.ts` without a catalog and is absent from `bundledCatalogs.ts` / `translations.ts`.
- **Property panel is panel-only.** `git diff a8da0da 52aaa4a` touches no `engine/`, `convert/` or `cli/` file, so micro-report needs no new `report-render` for 1.1.0–1.2.0. Model keys that existed but had no row (per the host trail learning `2026-12-09-report-designer-property-panel-missing-data`): `lineWidth`, border width, rectangle `borders`, `printOn`, `autoSize`, barcode/QR `dataField`.
- **Compile-time coverage.** `Coverage<T>` (`schema/types.ts`) maps every key of an element type to `PropDef[]` or `{ notInPanel }`; a new model key without an entry fails `bun run typecheck`. No new test file was added (spec: user rule).
- **Spec vs. code: search.** The spec planned schema-based search; the code keeps the DOM filter `propGridFilter.ts` and extends it to the label's `title` (help text). The wiki describes the code.
- **Spec vs. code: subreport.** Spec listed subreport `masterField` / `childField` as schema rows; `706f627` moved them back to the bespoke `SubreportProperties` (`notInPanel` reasons in `schema/subreport.ts`).
- **Undo bug fixed along the way** (trail learning): an old "snapshot taken" flag was never reset, so after the first panel edit Ctrl+Z skipped later panel edits. Now `snapshotForElements` (1 s / selection-change bursts) for elements, `editBand` for bands; discrete picks are their own step; data source edits are not in history (`8e934db`).
- **Data source rename does not rewrite expressions** — only a hint ("Expressions that use the old name must be updated").
- **Collapsed-section state** lives in the designer store (`propSectionOpen`), not in the report or local storage.

## Verification notes

- All UI labels quoted in §6.8 were read from `carmenReportDesigner/i18n/en.ts` / `th.ts` at reporting `52aaa4a`.
- `grep -rnE "\b13\b"` over `en/backstage*` and `th/backstage*` for plugin counts: remaining hits are the historical 2026-12-04 changelog bullet (correct as history) and "13 until 2026-12-09" phrasing.
- Feature-key count re-checked by counting `{ key: '` in the licensing (6 → 6) and reporting (3 → 2) manifests plus 1 in dashboard-templates.

## Unverified

- No live run: the property panel, multi-select, data source edit and the upload order were not exercised in a browser or against a server. Behaviour is from source and the plugin READMEs.
- Whether the duplicate-route refusal happens at upload or at boot was not traced (README says "refused as a duplicate route"; §8 of the architecture page already documents boot-time failure for duplicate routes).
- `../carmen-backstage-e2e` was not re-read; its Dashboard Templates and Storage Usage smoke cases (`TC-DTP-01000x`, `TC-STU-01000x`) should be unaffected because routes and headings are unchanged.
- Other module pages that still cite pre-split `src/pages/...` or `backstageNav.ts:<line>` (for example `rbac/permissions.md` row `/dashboard-templates`) were not touched; architecture §7 gives the path rule.

## Wiki.js

No page was moved or deleted; no nav change needed.
