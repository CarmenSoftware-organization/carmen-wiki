---
title: Dashboard
description: The signed-in home hub (/dashboard) — an attention band (expired/expiring subscriptions, pending intakes, BU quota), a recent-activity stream over 6 domains and a Fleet counts rail; no requiredPermission of its own.
published: true
date: 2026-12-02T11:08:48.000Z
tags: backstage/dashboard, carmen-software
editor: markdown
dateCreated: 2026-07-29T09:46:00.000Z
---

# Dashboard

> **At a Glance**
> **Screen:** `Dashboard` (`/dashboard`) &nbsp;·&nbsp; **Access:** authenticated-only — the route carries no `requiredPermission` **and no `feature` key** (`backstageNav.ts`'s only nav row with neither), same as [Profile](/en/backstage/profile), so it is always visible/reachable regardless of grants or feature-flag state &nbsp;·&nbsp; **Sidebar:** top nav item, ungated, above every `groupKey` group (Organization, License Management, Content, Analytics, Scheduling, Backstage, AI, Database — see §4) &nbsp;·&nbsp; **Content:** an **attention band** (expired and expiring subscriptions, pending license intakes, clusters with BU quota expiring — each shown only to a session that can open the linked page), a merged recent-activity stream over 6 domains, and a sticky **Fleet** active/total counts rail, with an "Updated at" time and a Refresh button in the header &nbsp;·&nbsp; **Reached from:** post-login redirect (from [Landing](/en/backstage/landing) or Login), the sidebar brand mark, or the "Dashboard" nav item itself — though a membership-only cluster admin who lands here is immediately bounced onward to `/cluster-admin` (§5)

![Dashboard screen](/screenshots/backstage/dashboard/index.png)

## 1. Overview

Dashboard is the first screen a signed-in session with platform authority lands on: both [Landing](/en/backstage/landing) and the Login page redirect an already-authenticated session straight to `/dashboard` unconditionally, and — for a session with platform authority — the sidebar's brand mark (logo + "Carmen Blue Backstage" wordmark) links back here from anywhere in the app. A membership-only cluster admin's brand mark instead points at their own cluster's page (`/cluster-admin/:clusterId/cluster`), and `PrivateRoute` bounces that same session straight to `/cluster-admin` if it ever lands on `/dashboard` regardless of how it got there (§5) — the redirect from Landing/Login is unconditional, but arriving here is not the end of the story for every session. Unlike every module screen documented elsewhere in this book, Dashboard reads **across** modules rather than owning one — its whole job is to answer "what needs attention, what changed, and how big is the fleet" without navigating anywhere.

Below the page header (which carries an **Updated `<time>`** freshness cue and a **Refresh** button that reloads all three parts), the page has an **Attention band** across the top (§1.1) and two panels under it: a left **Activity Stream** (a merged, filterable, day-grouped timeline of the most recent create/update/publish events across six domains) and a right **Counts Rail** (a sticky card titled **"Fleet"** — renamed from "Estate" — showing each domain's active/total counts, each row linking straight to that domain's list page). All three load independently and fail independently: a slow or erroring domain does not block the other parts, and a domain that fails is now **marked** in place rather than dropped or allowed to blank the whole panel (§2, §3).

### 1.1 Attention band and freshness (new 2026-11)

`AttentionBand` (`src/pages/dashboard/AttentionBand.tsx`) answers "what needs someone today" above everything else. It has up to four counters. Each is built only when the session holds the permission **and** the feature flag of the page it links to, because a summary request fired without the permission would get a 401 and sign the user out (source comment in `Dashboard.tsx`):

| Counter | Shown when | Source call | Links to |
|---|---|---|---|
| N subscriptions expired | `subscription.read` and `licenses` flag `active` | `subscriptionService.getSummary()` → `expired` | `/licenses?tab=subscription&filter=expired` |
| N subscriptions expiring soon | same | same → `expiring_soon` | `/licenses?tab=subscription&filter=expiring` |
| N license intakes pending | `subscription.read` and `license_intakes` flag `active` | `licenseIntakeService.getSummary()` → `pending` | `/license-intakes?filter=pending` |
| N clusters with BU quota expiring | `cluster.read` and `clusters` flag `active` | `clusterService.getFleetSummary()` → `expiring_soon` | `/clusters?filter=quota-expiring` |

Behaviour a tester can check:

- A session that qualifies for none of the four counters sees no band at all.
- Only non-zero counters are drawn, as linked boxes: expired is red, expiring and quota are amber, intakes is blue. The colour sits on the box, not on the figure.
- When every check returns zero, the band collapses to one line, **"No license issues · checked subscriptions, license intakes, BU quotas"**, naming only the areas this session actually checked.
- A check that fails (or a summary missing its field) is drawn as **"couldn't check"** with a warning icon, and it suppresses the all-clear line, because a failure is not a zero.
- The target list reads the hand-off filter from the URL (`?filter=`). See [Licenses](/en/backstage/licenses/ui-screens), [License Intakes](/en/backstage/license-intakes) and [Clusters](/en/backstage/clusters/ui-screens).

The header's **Updated `<time>`** is set whenever counts or activity come back. **Refresh** reloads the band, the rail and the stream together, and is disabled with a spinner while any of them is loading. Returning to the tab after more than 60 s also reloads everything (`visibilitychange`, `STALE_MS = 60_000`), so an old picture is not shown as current.

## 2. Activity Stream

Six domains feed the stream, in this fixed order: **Clusters, Business Units, Users, Applications, News, Report Templates**. For each, the page fetches its 8 most-recently-updated non-deleted records (`sort: 'updated_at:desc'`, `perpage: 8`) via that domain's own `getAll` service call — the same call each domain's own list page makes, not a dedicated activity endpoint. The six requests run concurrently via `Promise.allSettled`; a domain whose fetch fails is reported in `failedDomains`, and the stream shows a notice above the timeline — **"Couldn't load {domains}. The stream below is missing their changes."** — so a partial stream is never passed off as a complete one (changed 2026-11; previously the domain was silently dropped). See §5 for what this means for low-privilege sessions. Every returned record is normalized (tolerating both flat `updated_at`/`updated_by_name` and nested `audit.updated.{at,name}` API shapes), classified as **created** (its `created_at` and effective "at" timestamp are equal), **updated** (they differ), or **published** (News domain only, when `status === 'published'`, overriding the created/updated inference) — then every domain's items are merged, sorted newest-first, and capped at 15 total.

The rendered timeline groups items by day (sticky day-header rows), and each row shows a coloured dot keyed to its verb (green = created, blue = updated, amber = published), a relative/clock timestamp, the record's name (plus its code, if the domain has one), the domain label, and — when known — who made the change; the whole row links to that record's edit page. A row of filter chips ("All" plus one per domain, each showing that domain's count within the current 15-item window) lets the viewer narrow the timeline to a single domain client-side.

**Bulk runs fold (new 2026-11).** `foldRuns()` collapses three or more consecutive rows with the same domain, verb, actor and clock minute into one expandable row (`aria-expanded`), so a batch job such as a seed or a template re-save does not fill the first screen. Two matching rows stay separate.

Three states besides the populated timeline: a 5-row skeleton while loading; an empty-state message ("Nothing changed here yet" / "When you create or edit anything, it shows up in this stream.") when every domain loaded and the merge is empty; and a `FetchErrorState` with a Retry button. **The error state is now reachable:** `fetchActivity()` rethrows the first error when **all six** domains fail, so a total failure no longer looks like a quiet day. A partial failure keeps the loaded domains and shows the notice above. A retry that succeeds after an error shows a "reloaded" toast.

## 3. Counts Rail

The same six domains (in the same order) each contribute an **active** count and a **total** count, computed as two separate `getAll` calls per domain (`perpage: 1`) with an `advance` filter — one unfiltered-but-not-deleted, one additionally filtered by that domain's own "active" predicate: `is_active: true` for Clusters/Business Units/Users/Applications/Report Templates, `status: 'published'` for News. The rail's title is **"Fleet"** (renamed from "Estate" in 2026-11), and **there is no grand total any more**: the earlier "Estate … records governed" sum was removed, because a sum of clusters, users and news items is not a quantity anyone acts on (`CountsRail.tsx` doc comment). A small legend row ("Domain" / "Active / total") sits above the rows, and the News row adds a "published" hint because its first number counts published items, not active ones. Each row shows `active / total` in monospace and links to that domain's list page.

**Failure is now per row.** A domain whose pair of count calls fails is marked **"unavailable"** with a warning icon on its own row, the domains that loaded keep their numbers, and a footer line reads "Couldn't load {domains}." with a "Try again" link. Only when **all six** domains fail does the whole rail switch to `FetchErrorState` ("Couldn't load fleet counts.") with a Retry button. (Before 2026-11 any single failing domain switched the whole rail to the error state.)

## 4. What's Not on the Dashboard

`ACTIVITY_SOURCES` (the six domains listed in §2) has not grown since the module was last built — every other row in the sidebar's live navigation list, `ALL_BACKSTAGE_NAV_ITEMS` in `backstageNav.ts`, is absent from the stream and the rail. The attention band (§1.1) is the one exception: it shows **counts only** for subscriptions (from Licenses), pending license intakes, and clusters with BU quota expiring — never their activity. That list has grown substantially since this page's own last sync (many of the rows below are modules added after 2026-07-29), so the gap is wider than a first read of the page suggests:

| `groupKey` | Sidebar items not on the Dashboard |
|---|---|
| `navGroup.organization` | Tenant Migrations, Tenant Seed Data, Data Import, Customers (the three other rows in this group — Clusters, Business Units, Users — *are* covered) |
| `navGroup.licenseManagement` | License Modules, License Features, Storage Usage — and Licenses and License Intakes apart from their attention-band counts (§1.1) |
| `navGroup.content` | Form Groups, Dashboard Templates, Broadcasts (Report Templates and News, the group's other two rows, *are* covered) |
| `navGroup.analytics` | Usage Analytics, Activity Events — the whole group |
| `navGroup.scheduling` | Scheduled Jobs — the whole group |
| `navGroup.backstage` | Backstage Config, Email Settings, Backstage Roles, Backstage Users, Super Admins, Feature Flags (Applications, the group's other row, *is* covered) |
| `navGroup.ai` | Purchase Request AI Providers — the whole group |
| `navGroup.database` | Backstage Migrations, SQL Workbench, DB Objects (all BUs), Database Pools — the whole group |

Also outside the Dashboard's reach entirely: the **cluster-admin** persona (`/cluster-admin/...`), which is not part of `ALL_BACKSTAGE_NAV_ITEMS` at all and has no dashboard-equivalent landing page of its own.

Broadcasts is worth a specific correction: this page previously said it "has no list endpoint at all," which was true when Broadcasts was a fire-and-forget compose-only screen, but is no longer true — `broadcastService.getAll()` (`GET /api/notifications/broadcasts`) has existed since the 2026-08-10/11 notification redesign that gave Broadcasts its own admin list/edit surface (see [Broadcasts](/en/backstage/broadcasts)). Dashboard's `ACTIVITY_SOURCES` simply has not been updated to add it as a seventh domain — a real gap now, not an architectural impossibility. Form Groups was always a view over the Report Templates resource, not a domain of its own, so its absence is by design rather than a gap. None of these rows' activity or counts appear in the Activity Stream or the Counts Rail — a change to a role, a super-admin grant, a tenant migration, a cronjob, or a form-group default will not surface in the Activity Stream or the Counts Rail no matter how recent.

## 5. Roles and Personas

The `/dashboard` route is wrapped in a plain `<PrivateRoute>` with no `requiredPermission` and no `feature` prop — the same bare wrapping [Profile](/en/backstage/profile)'s platform-side `/profile` route gets. "Authentication is the only gate" is not the whole story, though: `PrivateRoute` (`src/components/PrivateRoute.tsx`) carries a Backstage-authority/cluster-admin resolution branch that runs for every route it guards, gated or not. Once `effectivePermissions` has resolved, a session that lacks Backstage authority is not rendered here at all — if it holds cluster-admin scope for at least one cluster (`hasClusterAdminScope`) it is redirected to `/cluster-admin` instead (`PrivateRoute.tsx:74-75`); a session with neither platform authority nor cluster-admin scope falls through and still renders the page, a deliberate exception so a fresh install's first (bootstrap) administrator is not locked out of `/dashboard` while their own super-admin-count check is still in flight. In other words: reaching `/dashboard` at all already implies platform authority (or that narrow bootstrap window) — a membership-only cluster admin never sees this page, redirected away by the guard itself rather than by anything the Dashboard component checks. There is no `<Can>` gate anywhere inside the page. Beyond that guard, access to each panel's content is indirect: each of the six underlying `getAll` calls still passes through that domain's own backend permission check, so a session lacking (for example) `report_template.read` will have its Report Templates fetch fail at the API. That domain is then named in the stream's "Couldn't load …" notice and marked "unavailable" in the rail (§2/§3), rather than vanishing as it did before 2026-11. For the six domains the Dashboard does not check `hasPermission` itself; it inherits whatever each list endpoint enforces. The attention band is different: it **does** check `hasPermission` (and the feature flag) before it fires each summary request (§1.1), so a session without `subscription.read` or `cluster.read` simply gets fewer counters, never a failed one.

**Return-to-page after sign-in (since 2026-10-26, `254a5121`).** A signed-out visit to a guarded route no longer just lands on `/login`: `PrivateRoute` sends the browser to `/login?next=<path+query+hash>` (`loginPathFor()` in `src/utils/resolveNextPath.ts`, `PrivateRoute.tsx:59`), and Login sends the user back there after sign-in instead of always to `/dashboard`. `/dashboard` is only the fallback when `next` is absent or fails the open-redirect guard (`resolveNextPath` accepts only a same-origin relative path). The public pages (`/`, `/login`, `/login/callback`, `/changelog`) never get a `next`. A missing permission still renders `<Forbidden />` in place, and a session without Backstage authority still goes to `/cluster-admin`.

## 6. Related Modules

- [Landing](/en/backstage/landing) — the public page that redirects an already-authenticated session straight here; also the page whose own hardcoded "Inside the console" index should list the same modules the sidebar does (see that page's Overview for a confirmed drift between the two).
- [Profile](/en/backstage/profile) — the other route gated by a bare `<PrivateRoute>` with no permission requirement, and the one shared component reachable from both the platform view and the separate cluster-admin persona described below.
- [Clusters](/en/backstage/clusters), [Business Units](/en/backstage/business-units), [Users](/en/backstage/users), [Applications](/en/backstage/applications), [News](/en/backstage/news), [Report Templates](/en/backstage/report-templates) — the six domains the Activity Stream and Counts Rail read from.
- [Cluster Admin](/en/backstage/cluster-admin) — the separate, dashboard-less persona a membership-only cluster admin is redirected into instead of this page (§5); that module's own [Permissions](/en/backstage/cluster-admin/permissions) §4, edge case 9, documents the identical `PrivateRoute` redirect from the other side.

## 7. Reference Sources

- `../carmen-backstage/src/pages/Dashboard.tsx` — the page: parallel count-loading, activity-loading, layout.
- `../carmen-backstage/src/pages/dashboard/activity.ts` — `ACTIVITY_SOURCES` (the six domains, in display order), `fetchActivity`, `toActivityItem`, `deriveVerb`, `mergeAndSort`, `foldRuns`.
- `../carmen-backstage/src/pages/dashboard/ActivityStream.tsx` — filter chips, day grouping, timeline rendering, loading/error/empty states.
- `../carmen-backstage/src/pages/dashboard/CountsRail.tsx` — the "Fleet" rail, per-domain active/total rows and per-row failure.
- `../carmen-backstage/src/pages/dashboard/AttentionBand.tsx` — the attention band, all-clear line and "couldn't check" state (§1.1).
- `../carmen-backstage/src/pages/dashboard/activity.ts` `foldRuns()` and `fetchActivity()`'s `failedDomains` — bulk-run folding and partial-failure reporting (§2).
- Re-checked against `carmen-backstage` `d0ee59d1` (2026-12-02).
- `../carmen-backstage/src/App.tsx:107-114` — the bare `<PrivateRoute>` (no `requiredPermission`, no `feature`) on `/dashboard`.
- `../carmen-backstage/src/components/PrivateRoute.tsx:62-83` — the Backstage-authority/cluster-admin resolution branch described in §5 (`effectivePermissions`, `hasClusterAdminScope`, the redirect to `/cluster-admin`, and the bootstrap-admin fall-through).
- `../carmen-backstage/src/components/nav/backstageNav.ts` — `ALL_BACKSTAGE_NAV_ITEMS`, the live sidebar list §4 is compared against; the ungated, feature-less `/dashboard` row sits outside every `groupKey` group. `Layout.tsx` itself no longer defines nav rows — it only calls `buildBackstageNav()` (`Layout.tsx:105`) and computes the brand-mark's destination (`Layout.tsx:109`, `hasBackstageAuthority ? '/dashboard' : '/cluster-admin'` — so the brand mark's "reached from anywhere" framing in §1 holds only for a session with platform authority).

## 8. Pages in This Module

This module is a single page; see the parent [Backstage book index](/en/backstage).
