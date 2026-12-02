---
title: Backstage Users — UI Screens
description: UserBackstageManagement's filter-consistent registry and UserBackstageEdit's per-holder dossier — plus where the e2e suite no longer matches this UI.
published: true
date: 2026-12-02T12:10:00.000Z
tags: book/backstage, user-backstage, ui
editor: markdown
dateCreated: '2026-09-05T18:14:07.000Z'
---

# Backstage Users — UI Screens

> **At a Glance**
> **Screens:** `UserBackstageManagement` (`/backstage/user-backstage`) &nbsp;·&nbsp; `UserBackstageEdit` (`/backstage/user-backstage/:userId`, no `/edit` suffix — see [Landing](/en/backstage/user-backstage) §1) &nbsp;·&nbsp; **Shared shell:** `Layout`, `PageHeader`, a dev-only `DevDebugSheet` on both screens, `useGlobalShortcuts` &nbsp;·&nbsp; **e2e suite:** `user-platform` (2 specs, `../carmen-backstage-e2e`, HEAD `a8e3b31`, 2026-08-25) — **both specs predate the 2026-09-02 rewrite and no longer match current markup**; see §4

![Backstage Users — UI Screens screen](/screenshots/backstage/user-backstage/ui-screens.png)

## 1. Overview

Both screens follow this book's usual Management/Edit shape but neither is a form: `UserBackstageManagement` is a registry list with no create-a-record action (Grant Access assigns roles to an existing user; it does not create one), and `UserBackstageEdit` has no edit-mode toggle — every action on it (add a role, remove a role) writes immediately, there is nothing to "Save." Both share a `TableSkeleton`/`Skeleton` loading treatment rather than a spinner, a dev-only `DevDebugSheet` exposing the raw API response, and `useGlobalShortcuts` for search-focus (list) or save/cancel (the Add Role sheet).

Both screens reuse the same small vocabulary for "how far does this privilege reach": `ScopeRail` (a thin coloured bar, filled for platform-wide, outlined for cluster-scoped) and the "Platform-wide"/cluster-name label pairing, defined once in `userBackstageManagement/roleChips.tsx` and imported by both `userBackstageEdit/AccessReachBand.tsx` and `userBackstageEdit/RoleGrantList.tsx`. A reviewer moving from the list to one holder's page reads the same visual language on both, not two independently designed ones.

## 2. `UserBackstageManagement` — registry (`/backstage/user-backstage`)

A server-side `DataTable` (`serverSide`, `tableLayout="auto"`) whose four columns are, in order: **User** (avatar-free — a name/username line plus a de-duplicated email line, an `Inactive` badge when applicable), **Roles & scope** (`RoleChips` — assignments grouped by scope, platform-wide group first, each group's scope name written once beside its role badges, not repeated per badge), **Granted** (relative time + absolute-timestamp tooltip for the *most recently created* assignment, plus that grant's issuer — per-assignment attribution lives only on the detail page), and a row-actions column (kebab menu: **Manage roles** — no RBAC permission key on the menu item itself, gated instead by the detail route's own `user_backstage.read` guard, which every viewer of this list already holds; **Revoke all access**, gated `<Can permission="user_backstage.manage">`, only for holders with roles to revoke).

Above the table, **`BackstageAccessSummary`** renders the registry-wide aggregate ([Landing](/en/backstage/user-backstage) §3.1): a large holder count, a proportional platform-wide/cluster-scoped bar (decorative — every number it encodes is also written in the legend beneath it), and a clickable inactive-holder warning that applies the inactive filter. The platform-wide legend entry is also clickable (toggles the `cluster_id: null` filter); the cluster-scoped entry is a plain stat, deliberately not a control — the component's own comment explains why: an "any cluster" filter would need a `{ not: null }` query the backend has never been sent, so a control that might silently filter nothing was rejected in favor of one that plainly reads as a stat.

Standard chrome below that: debounced search (username/email), a Filters sheet (status, role — multi-select buttons sourced from `roleService.getAll()`, best-effort, falls back to raw role ids if that fetch fails — and scope, a `ClusterPicker` with "Any scope" and "Platform-wide" pinned above a server search of clusters, by name, since 2026-11, carmen-backstage `df14694d`; the page no longer loads the whole cluster list, and the scope chip looks up the chosen cluster's name by id), active-filter chips with individual and clear-all removal, and CSV export. Export is **per-assignment, not per-holder** — a user with three roles produces three CSV rows, one per role/scope pair, because "a spreadsheet cell can't filter on several roles at once" (the code's own comment); columns are username, email, status, role, scope, granted-at, granted-by.

**Grant Access** (header button and the empty-state's call-to-action, both `<Can permission="user_backstage.manage">`) opens `GrantAccessDialog`: a `UserPicker` typeahead (searches `GET /api-system/user`, gated `user.read` on the backend — see [Permissions](/en/backstage/user-backstage/permissions) §3), a checkbox list of platform roles, and one shared scope (Platform-wide or a specific cluster, chosen with `ClusterPicker`) applied to every checked role at once via `POST .../roles/bulk`. A 409 from an already-granted role is matched back to its checkbox by a simple substring test against the error message (`roleOptions.filter(r => message.includes(r.name))`) and marked in red — a display nicety, not a validation the backend itself performs role-by-role.

**Revoke all access** has no dedicated bulk-revoke endpoint on the backend: it is a sequential client-side loop over `DELETE .../roles/:assignmentId`, one call per assignment, that reports honestly which ones failed rather than claiming a blanket success (`handleRevokeAll`, `UserBackstageManagement.tsx:244-258`). A partial failure leaves the holder with whatever roles did not fail to remove — the page simply refetches and shows the result, rather than retrying or rolling back the ones that succeeded.

## 3. `UserBackstageEdit` — per-holder dossier (`/backstage/user-backstage/:userId`)

Reached with `backTo="/backstage/user-backstage"` in the header. The page header itself carries the account's own audit line (`normalizeAudit(userRecord)` — created/updated on the `tb_user` row) plus, in its actions slot, an `Inactive` badge when the account is deactivated and an "Email not verified" badge when `email_verified_at` is falsy ([Landing](/en/backstage/user-backstage) §3.3) — both purely informational, neither is a control.

Below the header, in order:

1. **A mid-session error banner**, shown whenever the account/role fetch fails — see [Permissions](/en/backstage/user-backstage/permissions) §3 for exactly when and why, and what the rest of the page looks like when it does.
2. **An inactive-holder warning** (`!isActive && roleAssignments.length > 0`) — the per-holder counterpart to the registry's inactive count, present specifically so a reviewer who opened one person's page directly (not via the registry's warning link) still cannot miss it.
3. **`AccessReachBand`** — the page's headline: "Reaches the entire platform" / "Reaches N cluster(s), listed by name" / "No platform privilege," plus a total assignment count, in the same `ScopeRail` vocabulary as the list.
4. **The "Roles & Scope" card** — `RoleGrantList`, assignments grouped by scope (platform-wide first; a lone platform-wide group's heading is suppressed since the reach band already said it), each row showing the role name, who granted it and when where that is known, a "Self-granted" warning badge when the grantor is the holder themselves, and a per-row **Remove** button (`<Can permission="user_backstage.manage">`). The card header's **Add Role** control (`AddRoleSheet`, same permission) is a side sheet, not an inline panel — a Role `<select>`, a Scope `<select>` (Platform-wide / Specific cluster, the latter revealing a `ClusterPicker` that searches clusters on the server; the detail page names a holder's clusters by looking up only the assigned cluster ids, `useHydratedOptions`), and Add/Cancel buttons, with `Ctrl/⌘+S`/`Escape` wired through `useGlobalShortcuts` and an unsaved-changes guard keyed on "has any field been touched" (no saved baseline to diff against, since nothing is being edited — it's a one-shot create form).
5. **`MembershipCard`** — where the holder sits in the tenant tree (clusters and business units, each with an active/inactive badge), captioned explicitly as "not platform privilege": it exists so a reviewer can sanity-check whether a cluster-scoped grant lines up with where the person actually works, not to duplicate the reach band.

**Grant provenance is best-effort and explicitly labelled when it is missing.** The per-user roles endpoint (`GET .../roles`) returns no actor/timestamp for each assignment; that only comes from the registry list endpoint's audit enrichment. `UserBackstageEdit` re-queries the registry by the holder's own email/username (`loadProvenance`, matched on `user_id`, never on search-result position) purely to backfill this — a failure there is non-fatal and every row falls back to an explicit "Grant history unavailable" line rather than a blank, so an unenriched grant is never visually confused with an attributed one showing nobody.

## 4. The e2e suite: fixed against this UI, one stale expectation left

`../carmen-backstage-e2e/tests/user-platform/` has two specs, `user-platform-list.spec.ts` and `user-platform-config.spec.ts`, driven by the page objects `pages/UserPlatformManagementPage.ts` and `pages/UserPlatformEditPage.ts` (the `user-platform` names are the real file names; nothing in the suite is called `user-backstage-*`). At HEAD `3170834` (last change to these files `b3d56a4`, 2026-11-05) the suite targets the current paths: `/backstage/user-backstage`, page title "Backstage Users".

The two broken helpers an earlier revision of this page described were fixed in e2e commit `6ee8567` (2026-09-18, "follow the user-platform page off its old markup"):

| Helper | Before `6ee8567` | Now |
|---|---|---|
| `openUser` / `openFirstNonLoginUser` | clicked `row.locator('button').first()`, which today opens the row-actions menu | clicks the username link, `a[href*="/backstage/user-backstage/"]` |
| `addPanel` (Add Role) | an inline `div.rounded-md.border.p-3.space-y-3` that no longer exists | `page.getByRole('dialog')`, the `AddRoleSheet`; Role is the first `<select>` in it, Scope the second |

What is still stale:

- **"No Add button by design."** The list spec's annotation and comment, and the page object's header doc-comment, still say the page has no Add button. Current source has a **Grant Access** button (§2) gated `<Can permission="user_backstage.manage">`, and the suite signs in as a super admin, who passes every `<Can>`. The test does not assert that the button is absent, so it does not fail; only the stated expectation is wrong.
- **Header doc-comments.** `UserPlatformManagementPage.ts` still says rows navigate "via a BUTTON", and `UserPlatformEditPage.ts` still describes an inline panel. The code under those comments was updated; the comments were not.
- **Cluster scope is not exercised.** `assignFirstAvailableRole()` leaves Scope on its default (platform-wide), so nothing in the suite touches the `ClusterPicker` that a cluster-scoped grant uses (§3).

With those caveats, the suite is usable evidence for the list's chrome, row navigation, and adding/removing a platform-wide role on the detail page. The claims on this page and [Permissions](/en/backstage/user-backstage/permissions) are still sourced from `../carmen-backstage`/`../carmen-turborepo-backend` implementation.

## 5. Reference Sources

All paths `../carmen-backstage` (HEAD `157a65e`) unless prefixed `../carmen-turborepo-backend` (HEAD `937cf5ac4`) or `../carmen-backstage-e2e` (HEAD `a8e3b31`). §2-§4 re-checked 2026-12-02 against carmen-backstage `d0ee59d1` and carmen-backstage-e2e `3170834`.

- `src/pages/UserBackstageManagement.tsx` (commit `fc690cb`) — list screen, columns, filters, export, revoke-all loop (lines 244-258).
- `src/pages/userBackstageManagement/{BackstageAccessSummary,roleChips,GrantAccessDialog}.tsx` — summary band, `ScopeRail`/`RoleChips`, grant dialog.
- `src/pages/UserBackstageEdit.tsx` (commit `f6e91c9`) — detail screen, header badges, error/warning banners.
- `src/pages/userBackstageEdit/{AccessReachBand,RoleGrantList,MembershipCard,AddRoleSheet}.tsx` — reach band, grant list with provenance, membership card, add-role sheet.
- `src/components/ui/data-table.tsx:181-230,325-395` — row/column structure cited in §4 to establish which elements are actually `<button>`s.
- `src/components/Can.tsx`, `src/context/AuthContext.tsx:354-358`, `src/utils/permissions.ts:56` — `<Can>`'s render-nothing-on-false behavior and the super-admin short-circuit cited in §4.
- `../carmen-turborepo-backend/apps/micro-business/src/authen/user_backstage_role/user_backstage_role.service.ts` — `assign`/`assignBulk`/`remove` backing every write on both screens.
- `../carmen-backstage-e2e/tests/user-platform/{user-platform-list,user-platform-config}.spec.ts`, `pages/UserPlatform{ManagementPage,EditPage}.ts` — the suite discussed in §4 (fixed in `6ee8567`); `src/components/ClusterPicker.tsx`, `src/hooks/{useClusterSearch,useHydratedOptions}.ts` — the cluster pickers (§2, §3).

**Cross-links:** [Backstage Users landing](/en/backstage/user-backstage) &nbsp;·&nbsp; [Permissions](/en/backstage/user-backstage/permissions) &nbsp;·&nbsp; [Users](/en/backstage/users) &nbsp;·&nbsp; [Backstage Roles](/en/backstage/rbac)
