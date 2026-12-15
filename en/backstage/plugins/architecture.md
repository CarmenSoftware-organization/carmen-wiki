---
title: Plugins — Plugin Architecture
description: How Backstage is split into a host and 15 plugin repos (git submodules), which plugin owns which module of this book, the manifest, the plugin SDK, the bundled and runtime modes, and where each module's source code now lives.
published: true
date: 2026-12-15T12:00:00.000Z
tags: book/backstage, plugins, architecture
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# Plugins — Plugin Architecture

> **At a Glance**
> **Host:** `carmen-backstage` (shell, auth, route guards, design system, i18n core, Dashboard, Feature Flags, Plugins, Profile, Landing, Changelog, Login) &nbsp;·&nbsp; **Plugins:** 15 (13 until 2026-12-09, when Dashboard Templates and Storage Usage became their own plugins, `1837f720`, `e16b1c0a`), each `CarmenSoftware-organization/carmen-backstage-plugin-<slug>`, mounted at `src/plugins/<folder>` as a git submodule &nbsp;·&nbsp; **Introduced:** `3b8128b2` (2026-12-04), repos renamed `4ff2dcb4`, SDK `c0f42da4` / `3c538375`, runtime mode `56a789cf` &nbsp;·&nbsp; **Plugin → host contract:** only `@carmen/backstage-plugin-sdk` &nbsp;·&nbsp; **Landing page:** [Plugins](/en/backstage/plugins)

## 1. Why it matters to a reader of this book

Every module page in this book was written when the code lived in one repo under `src/pages/`. Since 2026-12-04 the screens of each module are in a plugin repo instead. What did **not** change: routes, permission keys, feature keys, sidebar order, API paths and tables. What changed: **where you open the source**, and that a plugin can now be installed, upgraded or switched off without rebuilding the host.

```mermaid
graph LR
  Z[plugin zip] -->|upload| API[gateway api-system plugins]
  API --> DB[tb_backstage_plugin]
  API --> F[micro-file storage]
  H[host at boot] -->|GET active| API
  H -->|import plugin.js| P[plugin code]
  P -->|only via| SDK[plugin SDK]
  SDK --> H
```

## 2. Which plugin holds which module

Pins are the submodule commits recorded in carmen-backstage `1da8e493` (`git ls-tree origin/main src/plugins/`, re-read 2026-12-15). Versions are the `version` field of each `plugin.ts`.

| Plugin id (`plugin.ts`) | Repo `carmen-backstage-plugin-…` | Folder in host | Version | Modules in this book | Routes |
|---|---|---|---|---|---|
| `organization` | `organization` | `organization` | 1.0.1 | [Clusters](/en/backstage/clusters), [Business Units](/en/backstage/business-units), [Customers](/en/backstage/customers) | `/clusters*`, `/business-units*`, `/customers*` |
| `tenant_ops` | `tenant-ops` | `tenantOps` | 1.0.1 | [Tenant Migrations](/en/backstage/tenant-migrations), [Tenant Seed](/en/backstage/tenant-seed), [Tenant Imports](/en/backstage/tenant-imports) | `/tenant-migrations`, `/tenant-seeds`, `/tenant-imports` |
| `users_access` | `users-access` | `usersAccess` | 1.0.1 | [Users](/en/backstage/users), [Backstage Roles](/en/backstage/rbac) (incl. the permission catalog), [Super Admins](/en/backstage/super-admins), [Backstage Users](/en/backstage/user-backstage) | `/users*`, `/backstage/roles*`, `/backstage/category-permissions`, `/backstage/super-admins`, `/backstage/user-backstage*` |
| `licensing` | `licensing` | `licensing` | 1.1.0 | [Licenses](/en/backstage/licenses), [License Catalog](/en/backstage/license-catalog), [License Intakes](/en/backstage/license-intakes), [AI Credits](/en/backstage/ai-credits) (cards inside the license pages) | `/licenses*`, `/license-modules*`, `/license-features`, `/license-intakes*` |
| `storage_usage` | `storage-usage` | `storageUsage` | 1.0.0 | [Storage Usage](/en/backstage/storage-usage) (split from licensing 1.1.0 on 2026-12-09) | `/storage-usage` |
| `reporting` | `reporting` | `reporting` | 1.2.0 | [Report Templates](/en/backstage/report-templates), [Form Groups](/en/backstage/report-form-groups) | `/report-templates*`, `/report-form-groups`, plus the Carmen Report Designer (`carmenReportDesigner/` inside the plugin: engine, FRX converter, `report-render` CLI source) |
| `dashboard_templates` | `dashboard-templates` | `dashboardTemplates` | 1.0.0 | [Dashboard Templates](/en/backstage/dashboard-templates) (split from reporting 1.2.0 on 2026-12-09) | `/dashboard-templates` |
| `communications` | `communications` | `communications` | 1.0.1 | [News](/en/backstage/news), [Broadcasts](/en/backstage/broadcasts), [Email Settings](/en/backstage/email-settings) | `/news*`, `/broadcasts*`, `/backstage/email-settings` |
| `analytics` | `analytics` | `analytics` | 1.0.1 | [Usage Analytics](/en/backstage/usage-analytics), [Activity Events](/en/backstage/activity-events) | `/analytics`, `/activity-events` |
| `scheduling` | `scheduling` | `scheduling` | 1.0.1 | [Scheduled Jobs](/en/backstage/cronjobs) | `/cronjobs*` |
| `settings` | `settings` | `settings` | 1.0.1 | [Backstage Config](/en/backstage/backstage-config) | `/backstage/configs` |
| `applications` | `applications` | `applications` | 1.0.1 | [Applications](/en/backstage/applications) | `/applications*` |
| `ai_purchase_request_price_finder` | `ai-purchase-request-price-finder` | `aiPurchaseRequestPriceFinder` | 2.0.1 | [AI Purchase Request Price Finder](/en/backstage/ai-purchase-request-price-finder) (was AI Providers) | `/ai-purchase-request-price-finder` |
| `database` | `database` | `database` | 1.0.1 | [Backstage Migrations](/en/backstage/backstage-migrations), [SQL Workbench](/en/backstage/sql-workbench), [DB Objects](/en/backstage/db-objects), [Database Pools](/en/backstage/database-pools) | `/backstage/migrations`, `/sql-workbench`, `/db-objects`, `/backstage/database-pools*` |
| `cluster_admin` | `cluster-admin` | `clusterAdmin` | 1.0.1 | [Cluster Admin](/en/backstage/cluster-admin) | `/cluster-admin/*` |

**Stays in the host** (no plugin): [Dashboard](/en/backstage/dashboard), [Feature Flags](/en/backstage/feature-flags), [Plugins](/en/backstage/plugins), [Profile](/en/backstage/profile), [Landing](/en/backstage/landing), [Changelog](/en/backstage/changelog), Login / auth callback, the 403 / 404 / Coming soon pages. Code that Organization, Licensing and Cluster Admin all use (BU and licence widgets and hooks) lives in the host `src/shared/tenancy/`, reached through the SDK `/tenancy` subpath.

**Split on 2026-12-09 (2026-12-15):** Dashboard Templates left `reporting` (1.2.0) and Storage Usage left `licensing` (1.1.0). Each new plugin kept the route, nav row (group and `order`), permission key and, for Dashboard Templates, the feature key `dashboard_templates`, so sidebar position and saved feature states do not change. The page code was moved without edits. Storage Usage ships no `i18n`: its strings (`pages.storageQuota.*`, `nav.storageUsage`) are core strings shared with the BU storage card.

**Not obvious:** `/storage-usage` carries no `feature` key in the storage-usage manifest; `/backstage/category-permissions` and `/backstage/super-admins` belong to `users_access`; `/subscriptions/:id/edit` and `/license-feature-groups/*` are legacy-bookmark routes (`guard: 'public'`, rendered through redirect components) kept by licensing, next to its own `/subscriptions` → `/licenses` redirect.

### 2.1 Sidebar placement

The host owns the group order (`NAV_GROUP_ORDER`: Organization, License Management, Content, Analytics, Scheduling, Backstage, AI, Database) and sorts rows by group, then by each row's `order` (gaps of 10). Registration order does not matter. The two core rows (Feature Flags order 70, Plugins order 75) sit in the Backstage group. The Feature Flags page uses its own group order (`CATALOG_GROUP_ORDER`, AI before Analytics, Cluster Admin last).

## 3. The manifest (`plugin.ts`)

```
BackstagePlugin {
  id            snake_case, unique            e.g. 'ai_purchase_request_price_finder'
  name          shown on the Plugins page     e.g. 'AI Purchase Request Price Finder'
  version       x.y.z, bump on every release
  routes[]      { path, component: lazy(...), requiredPermission?, feature?,
                  guard?: 'private' (default) | 'clusterAdmin' | 'authed' | 'public', props? }
  redirects[]   { from, to }                  old bookmarks
  nav[]         { path, labelKey, icon, permission?, superAdminOnly?, feature?,
                  groupKey, order, parentPath?, dividerBefore?, countKey? }
  features[]    { key, labelKey, groupKey, defaultState, order }
}
```

- The host wraps each route in the guard it names; a plugin never writes its own `PrivateRoute`.
- Duplicate plugin ids, route paths or translation keys throw at registration. In runtime mode the plugin is recorded as failed and skipped; in bundled mode the throw is not caught, so the host fails to boot.
- `plugin.ts` may only `import type` from the SDK root; pages are `lazy()` so a plugin adds nothing to the first bundle.
- Translations: each plugin ships `i18n/en.ts` and `i18n/th.ts` for strings only it uses, merged into the core catalog with their full key path (`pages.users.title`). Shared strings (`nav`, `common`, `entity`) stay in the host.
- Example: the AI plugin's manifest declares one route, two redirects (`/purchase-request-ai-providers`, `/ai-providers`), one nav row (`navGroup.ai`, order 10) and one feature (`defaultState: 'active'`).

## 4. The SDK contract

A plugin imports the host **only** through `@carmen/backstage-plugin-sdk` and its subpaths, npm packages and its own files. ESLint rule `carmen/plugin-sdk-only` and the zip build both fail on a host import by path. All 15 plugins are on the SDK (`scripts/plugins/sdk-legacy.json` is empty).

| Subpath | Holds |
|---|---|
| root | manifest types (`BackstagePlugin`, `NavItem`, `FeatureDefinition`), `SDK_VERSION` |
| `/ui` | design system, `Layout`, `PageHeader`, `Can`, shared widgets |
| `/hooks` | `useI18n`, `useAuth`, `useUnsavedChanges`, contexts |
| `/api` | the HTTP client `api` and shared services |
| `/utils` | `getErrorDetail`, permissions, CSV, `docVersion`, licence helpers |
| `/tenancy` | BU / cluster / licence widgets and hooks shared by three plugins |
| `/types` | domain types (`Cluster`, `BusinessUnit`, `AiProvider`, …) |
| `/i18n` | `Lang`, `TFunction`, `TKey`, `translate` |
| `/pages` | loaders for core pages a plugin can bind to a route |

SDK versioning: removing or renaming an export is a **major** bump (zips needing the old major stop loading and show *incompatible*), adding an export is minor, a non-contract fix is patch.

## 5. Two modes, one source

| Mode | Plugins come from | Used by |
|---|---|---|
| `bundled` | the submodules checked out under `src/plugins/<folder>`, compiled into the host (`bundled.ts`, `bundledCatalogs.ts`) | `bun run dev`, tests, typecheck, plugin development, DEV by default (`DEV_PLUGIN_MODE`, default `bundled`) |
| `runtime` | signed `.zip` files uploaded on [Plugins](/en/backstage/plugins), loaded with `import()` at boot (`REACT_APP_PLUGIN_MODE=runtime`) | production builds |

Boot order: install the shared-module registry (`globalThis.__carmen`), load plugins for the mode, `registerPlugin()` each (routes, redirects, nav, features, translations), **seal** the registry, render `<App />`. In runtime mode the plugin build rewrites every import that leaves the plugin folder into a lookup in the host's own registry, so one React, router and set of contexts is shared.

## 6. Developer how-to

| Task | Steps |
|---|---|
| Clone everything | `git clone --recurse-submodules …/carmen-backstage.git`; after pulling, `git submodule update --init --recursive` |
| Take a plugin's latest main | `git submodule update --remote src/plugins/<folder>` |
| Change a plugin | Edit inside `src/plugins/<folder>`, run `bun run typecheck && bun run lint && bun run test` from the host root, commit and push **in the submodule first**, then commit the new pointer in the host. A host commit whose pointer was never pushed breaks every other clone |
| Add a plugin | Create `carmen-backstage-plugin-<slug>`, `git submodule add <url> src/plugins/<folder>`, register it in `bundled.ts`, its i18n in `bundledCatalogs.ts`, its catalog type in `translations.ts` |
| Release to production | Bump `version` in `plugin.ts`, push the plugin repo, `bun run plugin:pack <folder>` (or `--all`), upload the zip on Plugins, turn on, reload. The same version twice is refused |
| One-time signing | `bun run plugin:keygen <keyId>`; the private key stays in `~/.carmen/` (never git); servers hold only the public key in `BACKSTAGE_PLUGIN_PUBLIC_KEYS` |
| Try runtime mode locally | `plugin:serve --host <build dir> --zips dist/plugins --api <url>` |

## 7. Where each module's source code moved

Module pages written before 2026-12-04 cite `../carmen-backstage/src/pages/<File>.tsx`, `src/components/...`, `src/services/...`. The rule for finding the file now:

```
old:  ../carmen-backstage/src/pages/<X>.tsx
new:  ../carmen-backstage-plugin-<slug>/pages/<X>.tsx
      (same path inside the plugin: pages/, components/, services/, hooks/, utils/, i18n/)
exceptions that stayed in the host: src/pages/{Dashboard, FeatureFlagManagement, Profile, Landing,
  Changelog, Login, AuthCallback, PluginManagement, ComingSoon, Forbidden, NotFound}.tsx,
  shared types (src/types/index.ts), services/utils used by several plugins
the Carmen Report Designer: was src/carmenReportDesigner/, now ../carmen-backstage-plugin-reporting/carmenReportDesigner/
  (mounted at src/plugins/reporting/carmenReportDesigner/)
nav rows:   no longer in src/components/nav/backstageNav.ts -> each plugin's plugin.ts `nav`
feature keys: no longer in src/constants/featureFlags.ts -> each plugin's plugin.ts `features`
```

Line numbers cited in older pages (for example `backstageNav.ts:57`, `App.tsx:400`) point at the pre-split files and are stale. Pages updated in this round already use the new locations; the others are corrected as they are touched.

## 8. Edge Cases

| Case | Behaviour |
|---|---|
| Clone without `--recurse-submodules` | `src/plugins/<folder>` is empty; the host fails to import `bundled.ts` |
| Pointer committed before the submodule is pushed | Other clones cannot check the submodule out |
| Two plugins declare the same route or id | Runtime mode: the second is recorded as failed at boot and the first keeps working. Bundled mode: the registration throws and the host does not boot |
| Same translation key defined in core and a plugin | Throws at import |
| A plugin needs a host module the SDK does not export | Add it to `src/sdk/<sub>.ts` and bump the SDK minor; a path import is blocked by lint and the zip build |
| Feature in `features[]` but no nav row | Allowed (for example `license_ai_credit`, `license_storage_quota` gate cards, not menus) |
| Plugin turned off while a user is signed in | Their menu changes only after their next reload |
| Production still runs Reporting older than 1.2.0 or Licensing older than 1.1.0, and the new Dashboard Templates or Storage Usage zip is uploaded first | Both plugins claim `/dashboard-templates` or `/storage-usage`, so the new one is refused as a duplicate route. Upload Reporting 1.2.0 / Licensing 1.1.0 **first**, then the new plugin (plugin READMEs) |
| Reporting 1.2.0 or Licensing 1.1.0 installed without the new plugin | The page is gone from the sidebar and its URL falls to the host catch-all `NotFound` page until Dashboard Templates 1.0.0 / Storage Usage 1.0.0 is uploaded and turned on |

## 9. References

- `../carmen-backstage/src/plugins/README.md` (installed table, rules, lifecycle), `docs/OVERVIEW.md` (Plugins section, source tree), `docs/runtime-plugins.md`, `docs/plugin-sdk.md`, `docs/plugin-signing-setup.md`, `.gitmodules`.
- `../carmen-backstage/src/plugins/{registry,boot,bundled,orderRows,types,translations}.ts`, `src/components/nav/backstageNav.ts` (core rows and `NAV_GROUP_ORDER`), `src/constants/featureFlags.ts` (`getFeatureCatalog`, `CATALOG_GROUP_ORDER`), `src/sdk/`.
- Each plugin's `plugin.ts` in `../carmen-backstage-plugin-*/` at origin/main (read 2026-12-09; reporting `52aaa4a`, licensing `7a9da65`, dashboard-templates `08ff901` and storage-usage `d86beec` re-read 2026-12-15); pins from `git ls-tree origin/main src/plugins/` at carmen-backstage `1da8e493`. Split commits: carmen-backstage `1837f720` (Dashboard Templates), `e16b1c0a` (Storage Usage); reporting `482832c`, licensing PR #2.
- Related: [Plugins](/en/backstage/plugins), [Plugins Data Model](/en/backstage/plugins/data-model), [Feature Flags](/en/backstage/feature-flags), [Report Designer](/en/backstage/report-templates/report-designer).
