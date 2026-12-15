---
title: Carmen BLUE Backstage
description: Overview of the Carmen BLUE Backstage admin product — entry point for the book, organized by the ungrouped Dashboard row and the SPA's own eight sidebar `groupKey` groups (nine sections in total), plus the separate cluster-admin persona.
published: true
date: 2026-12-15T12:00:00.000Z
tags: book/backstage, home
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# Carmen BLUE Backstage

Reference manual for developers and QA engineers working on the Carmen BLUE Backstage admin product — tenancy (clusters, business units and customers), licensing and storage quotas, identity and access, content delivery, analytics, scheduling, platform-wide configuration, and shared databases.

**Source layout (since 2026-12-04):** Backstage is a small host plus 15 plugins (13 until 2026-12-09, when Dashboard Templates and Storage Usage became their own plugins), each in its own `carmen-backstage-plugin-*` repo. Module routes, permission keys and API paths are unchanged, but the screens' source now lives in the plugin repos; [Plugin Architecture](/en/backstage/plugins/architecture) §2 maps every module in this book to its plugin.

The module list below reads top to bottom in the same order as the sidebar a reader just came from: the ungrouped Dashboard row, then the eight `groupKey` groups the SPA itself builds its navigation from (`../carmen-backstage/src/components/nav/backstageNav.ts`) — nine sections in total — then a final section for the cluster-admin console: a separate persona with its own nav file, not a tenth menu group.

## 1. Dashboard

The sidebar's own top row — ungrouped, above every `groupKey` group, and reachable by any authenticated session regardless of grants.

| Module | What it covers |
|---|---|
| [Dashboard](/en/backstage/dashboard) | Signed-in home hub — a merged recent-activity stream across six domains plus a sticky per-domain active/total counts rail |

## 2. Organization

| Module | What it covers |
|---|---|
| [Clusters](/en/backstage/clusters) | Top-level tenant grouping that owns business units and licensed users, backed by a dated license ledger |
| [Business Units](/en/backstage/business-units) | Per-property/per-hotel entity — a six-tab form covering identity, formats, database-pool assignment, and BU-scoped users and licenses |
| [Tenant Migrations](/en/backstage/tenant-migrations) | Fleet-wide screen that checks and applies pending tenant-database schema migrations across every business unit |
| [Tenant Seeds](/en/backstage/tenant-seed) | Fleet-wide screen that finds business-unit databases missing baseline seed data and fills the gaps, streaming each BU's run |
| [Tenant Imports](/en/backstage/tenant-imports) | Wizard that loads `Preconfig.xlsx` master data into one business unit's tenant database, step by step |
| [Users](/en/backstage/users) | Platform-level user accounts — identity, avatars, and cluster/BU assignments |
| [Customers](/en/backstage/customers) | The AR-number customer register that business units and license intakes link to |

## 3. License Management

| Module | What it covers |
|---|---|
| [Licenses](/en/backstage/licenses) | License centre — the per-cluster BU-quota ledger, the per-BU seat ledger, and subscriptions with feature-group entitlements |
| [License Catalog](/en/backstage/license-catalog) | The sellable feature catalog (Features) and the curated bundles sold from it (Bundles) — one screen, two tabs |
| [License Intakes](/en/backstage/license-intakes) | Queue of sales pushed by the license master; staff pick the BU, review overlaps, then confirm (licences issued) or reject |
| [Storage Usage](/en/backstage/storage-usage) | Every BU's database and attachment usage against its quota — warning steps, grace, blocking and Measure all |
| [AI Credits](/en/backstage/ai-credits) | Per-BU AI credit (monthly quota plus top-ups). No menu row of its own and **hidden by default** behind the `license_ai_credit` flag; its surfaces live in Licenses, Business Units and Backstage Config |

## 4. Content

| Module | What it covers |
|---|---|
| [Report Templates](/en/backstage/report-templates) | XML report template catalogue — tabbed editor, database source binding, BU allow/deny scoping, per-report-group default forms |
| [Form Groups](/en/backstage/report-form-groups) | One card per fixed `report_group` code, each listing its form templates with a set-as-default action — the surface that replaced the deleted print-template-mapping module |
| [Dashboard Templates](/en/backstage/dashboard-templates) | Platform-managed dashboard widget templates — read-only system widgets and a versioned BU-default set deployed into each BU |
| [News](/en/backstage/news) | Markdown announcements with a draft → published → archived lifecycle, global or per-BU targeting |
| [Broadcasts](/en/backstage/broadcasts) | Push notifications across three target modes, with scheduling, editing, and a full sender-side lifecycle |

## 5. Analytics

| Module | What it covers |
|---|---|
| [Usage Analytics](/en/backstage/usage-analytics) | UI-telemetry dashboard — StatCards, a daily chart, and Top Lists over recorded activity events |
| [Activity Events](/en/backstage/activity-events) | The raw, per-event UI-telemetry explorer — every filter and column behind the events Usage Analytics summarizes |

## 6. Scheduling

| Module | What it covers |
|---|---|
| [Scheduled Jobs](/en/backstage/cronjobs) | The platform's scheduling console over the shared Cronjob table — job types, who runs them, and where a failed run surfaces |

## 7. Backstage

| Module | What it covers |
|---|---|
| [Backstage Config](/en/backstage/backstage-config) | One screen, nine cards — invitations, sign-up, password reset, license enforcement, expiry-warning thresholds, and more |
| [Email Settings](/en/backstage/email-settings) | Named SMTP sender profiles and the routing map deciding which of five outbound mail flows uses which profile |
| [Applications](/en/backstage/applications) | Registered API clients — their `x-app-id` identity and allow-all vs. explicit `api_name` access grants |
| [Backstage Roles](/en/backstage/rbac) | Permission catalog, roles, scoped user assignments, and the super-admin bypass |
| [Backstage Users](/en/backstage/user-backstage) | Assigns RBAC platform roles — platform-wide or per-cluster — to existing user accounts |
| [Super Admins](/en/backstage/super-admins) | The platform's god-mode allowlist — an add/remove roster of users who bypass every permission check |
| [Feature Flags](/en/backstage/feature-flags) | The single screen that sets every feature's visibility (active/inactive/hide) across both the Platform and Cluster-admin consoles |
| [Plugins](/en/backstage/plugins) | Super-admin screen to upload signed plugin zips and turn whole plugins on or off, plus the [host + 15 plugins architecture](/en/backstage/plugins/architecture) and a plugin → module map |

## 8. AI

| Module | What it covers |
|---|---|
| [AI Purchase Request Price Finder](/en/backstage/ai-purchase-request-price-finder) | Catalog of "Ask AI" providers (the plugin formerly named AI Providers) with the default prompt and link template the Purchase Request page uses |

## 9. Database

| Module | What it covers |
|---|---|
| [Backstage Migrations](/en/backstage/backstage-migrations) | Super-admin console for Prisma migrations against the shared platform database, plus its seed and drift-check operations |
| [SQL Workbench](/en/backstage/sql-workbench) | Runs arbitrary SQL and browses/creates/drops views, procedures, and functions against a chosen tenant's database |
| [DB Objects](/en/backstage/db-objects) | Central store of tenant views, functions and procedures — compare every BU, approve, dry-run, then apply or drop across BUs |
| [Database Pools](/en/backstage/database-pools) | CRUD registry of shared, platform-managed Postgres connection targets — the single source of tenant database credentials |

## 10. Cluster Admin Console

Reached at `/cluster-admin/:clusterId/*` and built from its own navigation file, `clusterAdminNav.ts` — not one of the eight `groupKey` groups above. This is a second persona rather than an extra menu group: a membership-only cluster admin (no platform-wide permission at all) is routed here instead of into the groups above, and every route it exposes carries the current cluster's id so its own sidebar cannot navigate out of that cluster.

| Module | What it covers |
|---|---|
| [Cluster Admin](/en/backstage/cluster-admin) | A second navigation and persona scoped to one cluster at a time — no RBAC permission key anywhere in it, gated instead by cluster membership |

## 11. Account & Product Chrome

Pages that exist outside the sidebar entirely — reached from the login flow, the avatar menu, or a version badge, not from either nav above.

| Module | What it covers |
|---|---|
| [Profile](/en/backstage/profile) | Self-service page where a signed-in user views and edits their own identity fields and changes their password |
| [Landing](/en/backstage/landing) | The public marketing page at `/` — redirects an already-authenticated session straight to Dashboard |
| [Changelog](/en/backstage/changelog) | The platform's versioned, public changelog, reached via a version badge |

## 12. How to use this book

- Start with the module's own landing page for an overview
- Drill into its sub-pages for data models, UI flows, and edge cases
- See the [global wiki landing](/en/home) for the Carmen BLUE book
