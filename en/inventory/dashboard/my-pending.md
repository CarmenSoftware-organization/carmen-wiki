---
title: My Pending Dashboard Widget
description: "REMOVED, historical reference only — never actually rendered on /dashboard: a proposed personal pending-count widget showing the number of draft or in-progress documents awaiting the signed-in user's action across PR, PO, and SR."
published: true
date: 2026-11-28T04:26:51.000Z
tags: dashboard, my-pending, kpi, carmen-software
editor: markdown
dateCreated: 2026-06-04T00:00:00.000Z
---

# My Pending Dashboard Widget

> **At a Glance**
> **Route:** none — never rendered anywhere &nbsp;·&nbsp; **Status:** **Removed 2026-06-27; was dead code even before that** — this widget was never mounted on the live `/dashboard` page, despite this page's prior claim of "Live"

![My Pending Dashboard Widget screen](/screenshots/dashboard/my-pending.png)

## Implementation status (verified 2026-07-16)

**This page's prior "Live" status claim was wrong.** It documented `dashboard-my-pending.tsx` (formerly `routes/dashboard/_components/dashboard-my-pending.tsx`), which rendered the three count cards described below. Checking `dashboard-component.tsx` (both the current version and the version prior to the 2026-06-27 cleanup) shows the live `/dashboard` page has only ever rendered a greeting header plus the "Saved Widgets" grid — it never imported or mounted `dashboard-my-pending.tsx`. The underlying hooks (`useMyPendingPrCount`, `useMyPendingPoCount`, `useMyPendingSrCount` in `hooks/use-dashboard.ts`) still exist in source today and their endpoints (`GET /api/proxy/api/my-pending/{purchase-requests,purchase-orders,store-requisitions}/count`) are still declared in `constant/api-endpoints.ts`, but a repo-wide search found **zero call sites** for any of the three hooks — not on `/dashboard`, not in the sidebar, not anywhere. The component file itself was deleted, along with 7 siblings, in commit `03891e3d` ("refactor(dashboard): convert to idiomatic structure, drop dead demo code", 2026-06-27), whose message confirms it was dead code with "no importers anywhere."

**Re-verified 2026-09-22:** the hooks named above no longer "still exist" — `hooks/use-dashboard.ts` was deleted with 16 other dead files on 2026-08-31 (`02228125`, "ลบโค้ดตาย 17 ไฟล์ ~1,800 บรรทัด"). Only the `MY_PENDING_PURCHASE_REQUESTS_COUNT` / `MY_PENDING_PURCHASE_ORDERS_COUNT` / `MY_PENDING_STORE_REQUISITIONS_COUNT` constants remain in `constant/api-endpoints.ts`, with zero callers. The live way to see personal pending counts on `/dashboard` today is a status-group card with the "mine" preset (`owner_visibility = @current_user`) — see [dashboard/widget-workspace](/en/inventory/dashboard/widget-workspace) §1.2.

Everything below describes this never-mounted, now-deleted widget — kept only as historical reference. Treat every "Live" / "mounted" / route claim in the rest of this page as void.

## 1. What & Who

The **My Pending** section is a widget rendered inside the `/dashboard` page. It shows a row of three coloured count cards — one per document type (PR / PO / SR) — each displaying the number of documents in a pending state that belong to the current user. Clicking a card navigates to the relevant transactional module filtered to the user's pending documents.

**Layout:** Three cards in a responsive grid (1 col → 2 col → 3 col), each with:
- Coloured left border (module colour from `module-color-map.ts`)
- Document-type icon (FileText / ShoppingCart / ClipboardList)
- Count number + "pending" label
- Arrow-right icon visible on hover

**Audience**

- **Requester** — sees outstanding PR drafts and submitted PRs still in the workflow.
- **Purchaser** — sees POs awaiting action.
- **Store Manager / Store Staff** — sees SR documents awaiting processing.

## 2. Tiles & Drill-downs

| Card | What it shows | Drill-down |
|---|---|---|
| **Purchase Requests** | Count of user's pending PRs (`prCount.pending`) | → [purchase-request](/en/inventory/purchase-request) list (own pending) |
| **Purchase Orders** | Count of user's pending POs (`poCount.pending`) | → [purchase-order](/en/inventory/purchase-order) list (own pending) |
| **Store Requisitions** | Count of user's pending SRs (`srCount.pending`) | → [store-requisition](/en/inventory/store-requisition) list (own pending) |

Pending means the document exists and has not yet reached a terminal state (received / completed / cancelled). Exact stage boundary is defined by the backend query behind each count endpoint.

## 3. Common Questions

| Question | Answer |
|---|---|
| What counts as "pending" for a PR? | Any PR owned by the current user that is not in a terminal state. The backend count endpoint defines the boundary — check `GET /api/proxy/api/my-pending/purchase-requests/pending` (the constant's current value; see the §5 correction note). |
| Does the count include documents I submitted that are now with the approver? | Yes — pending means the document has not reached a terminal state, regardless of whose action is next. |
| Why does my count show 0 when I know I have open documents? | Ensure you are signed in with the correct user. Counts are strictly personal (`requestor_id = current_user`). If still 0, the endpoint may be returning stale cache — wait 1 min for `CACHE_DYNAMIC` to expire or refresh the page. |
| Is "My Pending" the same as the Awaiting Approval queue? | No. "My Pending" counts documents where the **current user is the requester/owner**. The Awaiting Approval queue (see [dashboard/my-approval](/en/inventory/dashboard/my-approval)) shows documents where the current user is the **next approver**. |
| Can I see pending documents for other users? | No. This widget is strictly scoped to `current_user`. For team visibility, use the domain-specific dashboards or transactional list pages. |

## 4. Troubleshooting

| Symptom | Cause | Action |
|---|---|---|
| All three counts show 0 incorrectly | Hook is mounted but the API returned an error silently | Open browser DevTools → Network tab, filter by `my-pending` — check for 4xx/5xx |
| Count does not drop after I complete a document | `CACHE_DYNAMIC` staleTime is 1 min | Wait 60 s or navigate away and return to trigger a refetch-on-focus |
| Clicking a count card navigates but the list is not filtered | Drill-down links go to the module root; no filter query param is currently passed | Navigate manually within the module to apply the pending filter |
| SR count card is missing | Component skips the card if the hook throws | Check `useMyPendingSrCount` — verify the endpoint `MY_PENDING_STORE_REQUISITIONS_COUNT` is reachable |

---

## 5. Data Sources (Dev)

- **PR count** — `GET /api/proxy/api/my-pending/purchase-requests/pending`. Hook: `useMyPendingPrCount` (`hooks/use-dashboard.ts`). Query key: `MY_PENDING_PURCHASE_REQUESTS_COUNT`.
- **PO count** — `GET /api/proxy/api/my-pending/purchase-orders/pending`. Hook: `useMyPendingPoCount`. Query key: `MY_PENDING_PURCHASE_ORDERS_COUNT`.
- **SR count** — `GET /api/proxy/api/my-pending/store-requisitions/pending`. Hook: `useMyPendingSrCount`. Query key: `MY_PENDING_STORE_REQUISITIONS_COUNT`.

All three hooks use `CACHE_DYNAMIC` (staleTime 1 min). Endpoint paths are registered in `constant/api-endpoints.ts`.

**Path corrected 2026-11-28:** the constants' values have pointed at the `/pending` paths above ever since the 2026-06-11 Next-app port (`9a18e817`) — the `/count` paths this page quoted before that correction never existed in `carmen-frontend`; the `{ pending: number }` response shape quoted before it was the pre-port contract and has no live consumer left to verify it against. All three constants remain zero-caller declarations.

~~Note: these same endpoint paths are used in the sidebar badge counts — the same hooks are reused across widgets and sidebar without separate fetches.~~ **Struck 2026-07-16 — false, contradicts the Implementation status callout above.** The repo-wide search that found zero call sites for `useMyPendingPrCount`/`useMyPendingPoCount`/`useMyPendingSrCount` covered the sidebar too; no sidebar badge (or anything else) calls these hooks or endpoints. This sentence described a design intent from the original mock-era page, not an observed fact.

## 6. Refresh Cadence

`CACHE_DYNAMIC` — TanStack Query staleTime 1 minute. Refetch on window focus; no background polling. Counts are updated within 1 min of a document state change (or immediately after a forced refresh).

## 7. Related Modules

- [purchase-request](/en/inventory/purchase-request), [purchase-order](/en/inventory/purchase-order), [store-requisition](/en/inventory/store-requisition) — transactional modules the (unmounted) count hooks would have queried
- [dashboard/my-approval](/en/inventory/dashboard/my-approval) — sibling widget with the same fate (never mounted, now deleted)
- [dashboard/widget-workspace](/en/inventory/dashboard/widget-workspace) — the real, live `/dashboard` page; it does **not** host this widget and never did

## 8. Reference Sources

- **Component (deleted 2026-06-27):** `routes/dashboard/_components/dashboard-my-pending.tsx` in `../carmen-frontend`
- **Deletion commit:** `03891e3d` — "refactor(dashboard): convert to idiomatic structure, drop dead demo code"
- **Hooks (deleted 2026-08-31, `02228125`):** `../carmen-frontend/hooks/use-dashboard.ts` — `useMyPendingPrCount`, `useMyPendingPoCount`, `useMyPendingSrCount`
- **API constants (still declared, unused):** `../carmen-frontend/constant/api-endpoints.ts` → `MY_PENDING_PURCHASE_REQUESTS_COUNT`, `MY_PENDING_PURCHASE_ORDERS_COUNT`, `MY_PENDING_STORE_REQUISITIONS_COUNT` — values point at `/api/proxy/api/my-pending/{purchase-requests,purchase-orders,store-requisitions}/pending`
- **Colour mapping:** `../carmen-frontend/constant/module-color-map.ts` → `getModuleColor`
- **Cache config:** `../carmen-frontend/lib/cache-config.ts` → `CACHE_DYNAMIC`
