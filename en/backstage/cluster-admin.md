---
title: Cluster Admin
description: The cluster-administration console — a second navigation and persona scoped to one cluster, gated by cluster membership rather than any RBAC permission key.
published: true
date: 2026-12-02T11:19:57.000Z
tags: book/backstage, cluster-admin
editor: markdown
dateCreated: '2026-09-05T18:14:07.000Z'
---

# Cluster Admin

> **At a Glance**
> **What this is:** A **second console**, not another screen of the platform admin product — its own navigation, its own layout chrome, and its own persona, mounted entirely under `/cluster-admin/:clusterId/*` &nbsp;·&nbsp; **Audience:** Developers and QA working on the Backstage SPA's customer-facing "cluster administrator" surface — a role a customer's own staff can hold without any platform RBAC grant &nbsp;·&nbsp; **Entry route:** `/cluster-admin` → `ClusterAdminEntry`, guarded by the authentication-only `AuthedRoute` &nbsp;·&nbsp; **Per-cluster routes:** `/cluster-admin/:clusterId/{cluster,business-units,business-units/:buId/edit,users,licenses,profile}`, all guarded by `ClusterAdminRoute` &nbsp;·&nbsp; **The gate:** **no RBAC permission key — gated instead by cluster membership via `isClusterAdminOf`**, checked before the feature flag, on every one of the five per-cluster routes &nbsp;·&nbsp; **Nav:** `clusterAdminNav.ts` applies **no permission filtering at all** — clearing the route guard is the whole check — and its four feature keys (`cluster_admin_cluster`, `cluster_admin_business_units`, `cluster_admin_licenses`, `cluster_admin_users`) are a **separate namespace** from the platform nav's keys, despite sharing menu labels &nbsp;·&nbsp; **Key entities/tables:** reads `tb_cluster`, `tb_business_unit`, `tb_cluster_user`, `tb_cluster_license`, `tb_business_unit_license`, and — since PR #291 (2026-09-09) — `tb_subscription` and `tb_business_unit_interface_license` — the same tables the platform-side [Clusters](/en/backstage/clusters), [Business Units](/en/backstage/business-units), [Users](/en/backstage/users) and [Licenses](/en/backstage/licenses) modules own; this module owns no schema of its own &nbsp;·&nbsp; **e2e suite:** `../carmen-backstage-e2e/tests/cluster-admin/` (new 2026-11) — `cluster-admin.spec.ts` (a super admin browsing read-only: cluster picker, overview, Identity edit toggle, versioned PUT for an alias change, BU list and tabs, users page and invite dialog, licences page), `cluster-admin-scope.spec.ts` (a cluster-scoped admin: lands on its own cluster, is sent back from platform pages, is denied another cluster's pages and gets 403 from its API, list endpoints return only its own cluster and BUs) and `cluster-admin-bu-edit.spec.ts` (inline edits on the BU form's Overview, Hotel, Company and header, blank-name refusal, Cancel; every write aborted before DEV). Claims the specs do not cover are sourced from `../carmen-backstage` (and, for the backend mirror of the gate, `../carmen-turborepo-backend`) implementation directly &nbsp;·&nbsp; **Sub-pages:** 2

![Cluster Admin screen](/screenshots/backstage/cluster-admin/index.png)

## 1. Overview

Cluster Admin is the Carmen Blue Backstage's second front door. Every other module in this book — Clusters, Business Units, Users, Licenses, RBAC — is reached through the platform admin's own sidebar and gated by an RBAC permission key from `tb_user_tb_backstage_role`. This module is reached through an entirely different sidebar, built by a different function (`buildClusterAdminNav()`, `../carmen-backstage/src/components/nav/clusterAdminNav.ts`), and gated by a different axis altogether: **cluster membership** — a row in `tb_cluster_user` with `role: 'admin'`, not a permission grant.

The landing point is `/cluster-admin`, wired to `ClusterAdminEntry` inside `AuthedRoute` (`../carmen-backstage/src/App.tsx:625-628`). `AuthedRoute` checks only that the caller is authenticated — no permission, no membership check yet (`../carmen-backstage/src/components/AuthedRoute.tsx:7-29`). Its own doc-comment explains why it has to be this thin: the platform's `PrivateRoute` redirects a membership-only cluster admin *to* `/cluster-admin` whenever it decides they have no platform authority (`../carmen-backstage/src/components/PrivateRoute.tsx:62-85`), so wrapping `/cluster-admin` itself in `PrivateRoute` would redirect the route to itself forever. `ClusterAdminEntry` (`../carmen-backstage/src/pages/clusterAdmin/ClusterAdminEntry.tsx`) resolves the rest itself from `adminScope`: exactly one administered cluster (and not a super admin) auto-redirects straight into it; anything else — zero clusters, several clusters, or a super admin who administers everything — renders a picker grid or, for zero clusters, an `EmptyState` the component's own comment describes as "not a 403 in substance… the user is authenticated and simply administers nothing" (lines 5-7).

Once inside a specific cluster, all five remaining routes carry `:clusterId` in the path and sit behind `ClusterAdminRoute` (`../carmen-backstage/src/components/ClusterAdminRoute.tsx`), which resolves the membership question once per cluster and lets every page beneath it inherit the answer — see §3.2 and [Permissions](/en/backstage/cluster-admin/permissions) for the exact check and its order. Because the cluster id lives in the URL rather than in any client-side selection state, the sidebar built from it (`buildClusterAdminNav`) literally cannot construct a link that leaves the cluster the URL names — every nav item is `${base}/...` where `base = /cluster-admin/${clusterId}` (`clusterAdminNav.ts:15`). Switching clusters is a `ClusterSwitcher` dialog in the header that navigates to a different URL, not a state change (`../carmen-backstage/src/components/ClusterSwitcher.tsx:20-22`).

The chrome itself is `ClusterAdminLayout` (`../carmen-backstage/src/components/ClusterAdminLayout.tsx`) — it reuses the platform's shared `Layout` component wholesale and supplies only three things: the nav items from `buildClusterAdminNav`, a `ClusterSwitcher` in the header slot, and the brand identity, which becomes the administered cluster's own name/code/avatar (falling back to the product brand only when the cluster isn't in the caller's own cached `adminScope.clusters` page — the super-admin case, where looking it up would cost a request just for a label). The brand link goes to `/cluster-admin/:clusterId/cluster`, not `/dashboard`.

## 2. Business Context

Carmen Blue sells a cluster of business units to a hospitality customer, and that customer typically has someone on staff — an IT lead, a regional ops manager — who needs to see and lightly manage their own cluster without becoming a Carmen Blue platform operator. Handing that person an RBAC role (`tb_user_tb_backstage_role`) would be the wrong shape twice over: it would require Carmen Blue support to provision and audit a platform-side grant for every customer admin, and — because platform roles are not inherently cluster-scoped in the way this relationship needs — it would risk that admin reaching clusters that are not theirs.

The product's answer is a membership row instead: `tb_cluster_user.role = 'admin'` marks someone as an administrator of one specific cluster, independent of any RBAC grant. That single row is what both `isClusterAdminOf` (frontend, `AuthContext.tsx`) and `ClusterAdminAuthzService.isClusterAdmin` (backend, §3.2) key off. A person can hold this standing on zero, one, or several clusters, can hold RBAC platform authority at the same time or not at all, and the two systems never consult each other.

What the customer admin gets to do inside their cluster mirrors this module's five screens: review the cluster's own identity and branding (§3.3), see and lightly maintain its business units and their staff, invite and manage the cluster's users, and check — read-only — how much of what was purchased is left. It is a licence-position and light-roster console, not a purchasing or platform-configuration surface: nothing in this module can create a business unit, edit a licence, or touch anything outside the one cluster in the URL.

## 3. Key Concepts

### 3.1 `adminScope` and `isClusterAdminOf` — resolved once, cached client-side

`AuthContext` fetches `GET /api-system/me/admin-clusters` once per session (`fetchAdminScope`, `AuthContext.tsx:119-130`) into `adminScope: { all: boolean; clusters: AdminCluster[] }`, cached in `localStorage` under `adminScope`. `all` short-circuits every subsequent check — it is set only for a platform super admin, per `clusterAdminService.getMyAdminClusters`'s own comment: "a super admin administers everything, so `clusters` is only a searchable page" (`../carmen-backstage/src/services/clusterAdminService.ts:11-14`). `isClusterAdminOf(clusterId)` (`AuthContext.tsx:360-361`) is simply `adminScope.all || adminScope.clusters.some(c => c.id === clusterId)` — a synchronous, cached read, not a fresh request per navigation.

### 3.2 `ClusterAdminRoute` — the gate, in the order it actually runs

`ClusterAdminRoute` (`../carmen-backstage/src/components/ClusterAdminRoute.tsx:21-61`) checks, in this exact order:

1. **Authenticated** — unauthenticated callers redirect to the login page carrying the page they came from (`loginPathFor(pathname + search + hash)`, `utils/resolveNextPath`), so they land back here after signing in; this replaced a bare `/login` redirect in the 2026-10 round.
2. **`adminScope` loaded** — a `null` scope (not yet fetched) shows a loading state rather than deciding early.
3. **`!clusterId || !isClusterAdminOf(clusterId)` → renders `<Forbidden />`, in place.** This is the load-bearing check, and it is a membership test, not a permission string.
4. **Only then, the feature flag**, when one is passed. The component's own comment states the ordering is deliberate and names the reason: "the feature gate comes last, same reasoning as `PrivateRoute`: scope answers before the flag" (lines 44-45) — the identical ordering rule [RBAC — Permissions](/en/backstage/rbac/permissions) documents for the platform-side guard.

The honest description of step 3, used consistently across every page in this module: **no RBAC permission key — gated instead by cluster membership via `isClusterAdminOf`.** This is not an absence of a check. A non-member is stopped cold, before the feature flag is even consulted — see [Permissions](/en/backstage/cluster-admin/permissions) for the full gate matrix and why this matters for testing.

`ClusterAdminRoute`'s own comment is explicit that this is "navigation, not security": the real enforcement is server-side, and it happens independently, on every request, not once at route-entry. `../carmen-turborepo-backend`'s `ClusterAdminAuthzService.isClusterAdmin(userId, clusterId)` (`apps/micro-cluster/src/common/cluster-admin-authz.service.ts:43-60`) mirrors the frontend check field-for-field — an active, non-deleted `tb_cluster_user` row with `role: 'admin'` for that cluster, or platform super-admin status — and every mutating call this module's screens make (cluster updates, business-unit updates, invitation create/resend/revoke) calls it independently before writing. A cached, stale `adminScope` on the client (say, from a membership revoked mid-session) cannot itself force a write through; the backend re-checks every time. The same "self-scope, no permission decorator" design extends to the read side too: the backend's own permission-coverage exception list documents `GET api-system/me/admin-clusters` as deliberately ungated because "the service filters by the caller's own `user_id`, returning only the clusters they themselves administer" (`packages/prisma-shared-schema-backstage/prisma/check.api-system-permission-coverage.ts`, the `admin-clusters` entry) — the same self-scoping reasoning as the frontend gate, applied on the one backend endpoint this module's entry screen depends on.

Wrapping this in one Fragment also fixes a React Router quirk worth knowing for testing: `ClusterAdminRoute` wraps its children in `<React.Fragment key={clusterId}>` (line 60) specifically to force a full remount when `clusterId` changes — without it, a browser's long-press Back/Forward history jump straight from one administered cluster's page to another's could leave state captured from the previous cluster on screen, since React Router reuses a component instance when only a route param differs.

### 3.3 The nav has no permission filtering — reachability is the whole check

`buildClusterAdminNav(clusterId, flagOf)` (`clusterAdminNav.ts:10-27`) filters its four items by feature-flag state only (`hide` removes the row, `inactive` marks it `comingSoon`) — there is no `permission` field on any `NavItem` it returns, and its own comment states the reason plainly: "No permission filtering: reaching this navigation already required clearing `ClusterAdminRoute`" (lines 7-8). The four feature keys — `cluster_admin_cluster`, `cluster_admin_business_units`, `cluster_admin_licenses`, `cluster_admin_users` — share menu labels with platform-side rows (Cluster, Business Units, Licenses, Users) but are a **separate namespace**; flipping a platform feature flag has no effect here, and vice versa. A reader who assumes the platform-side keys (`clusters`, `business_units`, `licenses`, `users`) apply to this console will be testing the wrong flag.

### 3.4 Two finite pools, read-only everywhere in this console

Every screen that shows capacity — `ClusterProfile`, `ClusterAdminLicenses`, and the `BuPropertyPlate` hero on `BusinessUnitForm` — draws the same two numbers: the cluster's **BU quota** (how many business units it may create, from `bu_cap`/`bu_used` on the cluster record, ultimately `v_cluster_bu_cap`) and its **seat pool** (`total_max_license_users`/`users_count`, cluster-wide, not per-BU). Both reuse the platform's own capacity math and colour scale (`utils/capacity`) — and, since the 2026-10 round, both are **finite**: a missing or 0 seat cap is shown as 0 seats (`toSeatPool()`), not as an uncapped pool, so there is no "no seat cap set" wording left on `CapacityStrip` or `SeatMeter`. A "warn" or "over" level therefore means the same thing here as on the platform-side gauges documented in [Licenses — Data Model](/en/backstage/licenses/data-model) §3. Since PR #291 the licences screen and the BU form's new Licenses tab also show the two ledgers that are *not* pools — the cluster's **subscriptions** (read through `GET /api-system/clusters/:id/subscriptions`, a route authorized by cluster-admin membership rather than `subscription.read`) and every BU's **interface licences** (`in_force`/`state` badges straight from the backend) — still read-only. Nothing in this console can purchase, edit, or cancel any of the four — see §4 and [UI Screens](/en/backstage/cluster-admin/ui-screens) §5, §7, and [Licenses](/en/backstage/licenses) §4 for where those rows actually get written.

### 3.5 Membership vs. RBAC — two axes that never intersect

A user account can independently be: a platform admin with RBAC grants (reaches the platform sidebar, subject to [RBAC](/en/backstage/rbac)'s permission keys), a cluster admin via `tb_cluster_user` membership (reaches this console for whichever clusters they administer), both at once, or neither. Nothing in either system checks the other. The most common real-world case for this console is the second one alone — a customer's own staff member with no Carmen Blue platform role at all.

### 3.6 `ClusterAccessLost` — membership revoked mid-session

`ClusterAdminRoute` decides once, at mount. If a cluster admin's membership is revoked while a page under `/cluster-admin/:clusterId/*` is already open, the route guard cannot catch it — the next API call the open page makes simply 403s. `ClusterProfile`, `BusinessUnitList`, `BusinessUnitForm`, and `ClusterUsers` each catch that 403 individually and render `ClusterAccessLost` (`../carmen-backstage/src/pages/clusterAdmin/ClusterAccessLost.tsx`) — an `EmptyState` with a "Back to my clusters" button — in place of the page body, rather than crashing or showing a raw error. `ClusterAdminLicenses` does **not** implement this same catch (see [UI Screens](/en/backstage/cluster-admin/ui-screens) §7 and [Permissions](/en/backstage/cluster-admin/permissions) §4, edge case 9).

## 4. Roles and Personas

| Route | Guard | Membership check | Feature key | Notes |
|---|---|---|---|---|
| `/cluster-admin` | `AuthedRoute` | None yet — resolved inside `ClusterAdminEntry` from `adminScope` | — | Authentication only; see §1 |
| `/cluster-admin/:clusterId/cluster` | `ClusterAdminRoute` | `isClusterAdminOf(clusterId)` | `cluster_admin_cluster` | [UI Screens](/en/backstage/cluster-admin/ui-screens) §3 |
| `/cluster-admin/:clusterId/business-units` | `ClusterAdminRoute` | `isClusterAdminOf(clusterId)` | `cluster_admin_business_units` | [UI Screens](/en/backstage/cluster-admin/ui-screens) §4 |
| `/cluster-admin/:clusterId/business-units/:buId/edit` | `ClusterAdminRoute` | `isClusterAdminOf(clusterId)` | `cluster_admin_business_units` | [UI Screens](/en/backstage/cluster-admin/ui-screens) §5 |
| `/cluster-admin/:clusterId/users` | `ClusterAdminRoute` | `isClusterAdminOf(clusterId)` | `cluster_admin_users` | [UI Screens](/en/backstage/cluster-admin/ui-screens) §6 |
| `/cluster-admin/:clusterId/licenses` | `ClusterAdminRoute` | `isClusterAdminOf(clusterId)` | `cluster_admin_licenses` | [UI Screens](/en/backstage/cluster-admin/ui-screens) §7 |
| `/cluster-admin/:clusterId/profile` | `ClusterAdminRoute` | `isClusterAdminOf(clusterId)` | **None passed** — no feature gate on this one route | Shared component; see §4.1 |

Every membership-gated row in this table is the same fact stated once: **no RBAC permission key — gated instead by cluster membership via `isClusterAdminOf`.**

### 4.1 `/cluster-admin/:clusterId/profile` is the platform `/profile` page, in this shell

`Profile.tsx` is one component mounted at two routes; the [Profile](/en/backstage/profile) page documents both mountings in full (§1.1's chrome-comparison table) and this page agrees with that account rather than restating it: same data, same fields, same validation, same `PATCH /api/user/profile` — only the `Shell` (`Layout` vs. `ClusterAdminLayout`), the brand identity, and the header's `ClusterSwitcher` differ. The one route-guard nuance worth restating here: this is the single per-cluster route that passes `ClusterAdminRoute` no `feature` prop at all (`App.tsx:650-651`), so it has no feature-flag gate whatsoever — membership is the entire check.

### 4.2 A session can be redirected here from the platform shell entirely

[Dashboard](/en/backstage/dashboard) §5 and [Profile](/en/backstage/profile) §4 both document a `PrivateRoute` branch that activates before any permission check: a session with `hasClusterAdminScope` (administers at least one cluster) but no resolved platform authority is redirected to `/cluster-admin` rather than shown a 403 (`PrivateRoute.tsx:62-85`). This is the same reasoning `AuthedRoute`'s own comment gives for why `/cluster-admin` itself cannot use `PrivateRoute` (§1) — the redirect would otherwise loop. In practice this means a membership-only cluster admin who types `/dashboard` or `/profile` directly lands here instead, without ever seeing a Forbidden page.

## 5. Related Modules

- [Clusters](/en/backstage/clusters) — `ClusterProfile` is a narrower, read-scoped mirror of `ClusterEdit`; see [UI Screens](/en/backstage/cluster-admin/ui-screens) §3 for the contrast.
- [Business Units](/en/backstage/business-units) — `BusinessUnitList`/`BusinessUnitForm` are cluster-scoped, edit-only mirrors of `BusinessUnitManagement`/`BusinessUnitEdit`; see [UI Screens](/en/backstage/cluster-admin/ui-screens) §4–5.
- [Users](/en/backstage/users) — an entirely different data model: this module's Users screen manages `tb_cluster_user` membership and cluster invitations, not the `tb_user` platform account records the Users module owns; see [UI Screens](/en/backstage/cluster-admin/ui-screens) §6.
- [Licenses](/en/backstage/licenses) — already documents this module's read-only licence screen from its own side (§4, §5) and states the identical gate description used here; `ClusterAdminLicenses` reuses that module's own hooks (`useLicenseLedger`, `useClusterSeatLicenses`, `useClusterSubscriptions`, `useClusterInterfaceLicenses`) and services.
- [RBAC](/en/backstage/rbac) — owns the permission axis this entire module deliberately sits outside of (§3.5).
- [Profile](/en/backstage/profile) — owns the full account of the shared `Profile` component this module mounts a second time (§4.1).
- [Dashboard](/en/backstage/dashboard) — documents the `PrivateRoute` redirect mechanism that can land a session here without it ever requesting `/cluster-admin` directly (§4.2).

## 6. Reference Sources

All paths `../carmen-backstage` (HEAD `8405788f`, 2026-10-27) unless prefixed `../carmen-turborepo-backend` (HEAD `c9d788829`, 2026-10-27).

- `src/App.tsx:625-652` — the six `/cluster-admin*` routes and their guards/feature props.
- `src/components/AuthedRoute.tsx` — the authentication-only entry guard and why it exists.
- `src/components/ClusterAdminRoute.tsx` — the per-cluster gate (§3.2).
- `src/components/ClusterAdminLayout.tsx`, `src/components/ClusterSwitcher.tsx` — the shell chrome.
- `src/components/nav/clusterAdminNav.ts` — the four-item, permission-free nav (§3.3).
- `src/components/PrivateRoute.tsx:38-110` — the platform-side guard, including the redirect branch described in §4.2.
- `src/context/AuthContext.tsx` — `adminScope`, `fetchAdminScope`, `isClusterAdminOf`, `hasClusterAdminScope`.
- `src/services/clusterAdminService.ts` — `getMyAdminClusters`, invitation CRUD.
- `src/pages/clusterAdmin/ClusterAdminEntry.tsx` — the `/cluster-admin` landing screen.
- `../carmen-backstage-e2e/tests/cluster-admin/{cluster-admin,cluster-admin-scope,cluster-admin-bu-edit}.spec.ts` — the e2e suite (new 2026-11). Re-checked against `carmen-backstage` `d0ee59d1` and `carmen-backstage-e2e` `317083466` (2026-12-02).
- `../carmen-turborepo-backend/apps/micro-cluster/src/common/cluster-admin-authz.service.ts:43-60` — `ClusterAdminAuthzService.isClusterAdmin`, the backend mirror of `isClusterAdminOf`.
- `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/backstage_me-admin-clusters/backstage_me-admin-clusters.controller.ts` and `packages/prisma-shared-schema-backstage/prisma/check.api-system-permission-coverage.ts` — the deliberately ungated `GET api-system/me/admin-clusters` endpoint and its documented exception.

## 7. Pages in This Module

- [UI Screens](/en/backstage/cluster-admin/ui-screens) — all six screens (`ClusterAdminEntry`, `ClusterProfile`, `BusinessUnitList`, `BusinessUnitForm`, `ClusterUsers`, `ClusterAdminLicenses`) plus the shared `Profile` mounting, each contrasted with its platform-side twin.
- [Permissions](/en/backstage/cluster-admin/permissions) — the full gate matrix, the design reasoning for having no RBAC key, and edge cases for testers.
