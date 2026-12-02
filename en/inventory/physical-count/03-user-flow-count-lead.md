---
title: Physical Count — User Flow — List Screen
description: The location-list screen where a count is started or resumed for the current counting period.
published: true
date: '2026-12-02T07:45:02.000Z'
tags: physical-count, user-flow, count-lead, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T14:00:00.000Z
---

# Physical Count — User Flow — List Screen

> **At a Glance**
> **Screen:** `physical-count` (`pc-component.tsx`) &nbsp;·&nbsp; **Module:** [physical-count](/en/inventory/physical-count) &nbsp;·&nbsp; **Role:** any user holding `inventory_management.physical_count` — this is the same single role documented in [03-user-flow-counter.md](/en/inventory/physical-count/03-user-flow-counter), viewed from the list screen rather than the entry/review screens
> **What this screen does:** shows the current (or a previously-selected) counting period's locations grouped by status, and starts or resumes a count for one location.
>
> **Login as:** Admin — `carmensoftware.dev+admin@gmail.com` (no dedicated account — Admin bypasses permission checks) · [all test accounts](/en/inventory/test-accounts)

## 1. Screen Scope

This page — carried over from an earlier draft's "Count Lead" persona name — documents the `physical-count` list screen. There is no code-level distinction between a "Count Lead" and a "Counter": both this screen and the entry/review screens in [03-user-flow-counter.md](/en/inventory/physical-count/03-user-flow-counter) are gated by the identical `inventory_management.physical_count` permission, and the same user typically moves through both in one session.

### Screen layout (`pc-component.tsx`)

```mermaid
graph LR
    list["Location list\n(physical-count)"] -->|"Start\n(not started)"| create["POST /physical-counts\n→ status: in_progress"]
    list -->|"Resume\n(in_progress)"| entry
    create --> entry["Entry screen\n(:id/entry)"]
    list -->|"click completed row"| noop["No action — card renders\nas a plain label, not a button"]
    classDef current fill:#1a56db,color:#fff,stroke:#1a56db;
    class list,create,entry current
```

### What the screen shows

- **Period selector** — the current open fiscal period's physical-count period is loaded via `GET /physical-count-periods/current`; a dropdown (`LookupPhysicalCountPeriod`) lets the user instead pick a previously-closed period (`GET /physical-count-periods/:id`) to review its locations read-only.
- **Status strip** (`StatusStrip`) — All / In Progress / Not Started / Complete counts, each clickable as a filter, plus an items-counted progress metric (`Σ product_counted / Σ product_total` over the listed locations).
- **"Include not-counted locations" checkbox** — toggles `include_not_count` on the period-fetch call; unchecked (default), only locations with `physical_count_type = yes` are listed; checked, locations with `physical_count_type = no` are included too (still restricted to `location_type ∈ {inventory, consignment}` and `is_active = true`).
- **Search bar** — filters the visible location cards by name/code, client-side.
- **Location rows** (`PcLocationRow`, `shared/pc-location-row.tsx`; replaced the earlier `PcLocationCard`) — one per location, showing a progress bar (`product_counted`/`product_total`), a "Not Count" badge shown only for locations whose `physical_count_type` is not `yes` (no badge on counted locations), and an action button whose label/behaviour depends on status (§ 3).

## 2. Entry Point

- **Location list** (`physical-count`) — the only entry point; there is no separate "period scheduler" or calendar screen. A period is auto-provisioned (at `status: draft`) the first time this screen loads for a newly-opened fiscal period.

## 3. Primary Actions

| Action | State precondition | State effect | Notes |
| ------ | ------------------ | ------------ | ----- |
| Start a count for a not-started location | Location has no `tb_physical_count` for this period (`physical_count_id === null`) | `POST /physical-counts` creates a new document directly at `in_progress`; navigates to `/:id/entry` | Per `PHC_VAL_001`–`002`. Requires the period to already be `counting` — while the auto-provisioned round is still `draft`, the list shows the "Counting has not started" dialog (**Go to Period End**) instead of sending the call; press **Start Period Close** on `/inventory-management/period-end` first (see [03-user-flow.md](/en/inventory/physical-count/03-user-flow) § 2). |
| Resume a count for an in-progress location | `physical_count_id` is set and status is `in_progress` | Navigates directly to `/:id/entry` — no new document created | No API call; a pure client-side route change. |
| Click a completed location's card | Status is `completed` | **No action.** `PcLocationRow` renders a plain "Done" label with a check icon (not a button) for `completed` items — there is no `onClick` handler at all in that state. | The list component's own `handleAction` still contains a branch that would show a "Coming Soon" dialog for a completed item, but it is unreachable dead code since the card never calls `onAction` when `actionType === "done"`. There is currently no way to view a completed count's detail from this screen. |
| Switch to a previous period | Pick a period from the `LookupPhysicalCountPeriod` dropdown | Loads that period's locations read-only via `GET /physical-count-periods/:id` | Badge switches from "Current Period" to "Previous Period"; the same card grid renders, but completed/in-progress locations from a closed period are still only viewable in the same limited way as above. |

## 4. Decision Points

- **Include not-counted locations or not.** Unchecked (default) shows only locations flagged `physical_count_type = yes` — the same set that gates period-end close (`period-end.validate.ts`). Checking it also surfaces locations flagged `no`, which do not block period close but can still be counted manually.
- **Start vs. resume vs. do nothing.** Driven entirely by the location's derived `physical_count_status` (`not_started` / `in_progress` / `completed`) — there is no separate scheduling, scope-configuration, or mode-selection decision to make; the only real choice a user makes on this screen is *which location to count next*.

## 5. Exit / Handoff

| Trigger | Handoff to | Artefact |
| ------- | ---------- | -------- |
| Start / Resume a count | [Entry screen](/en/inventory/physical-count/03-user-flow-counter) — same user, same session | `tb_physical_count` in `in_progress`. |
| All required locations reach `completed` | [system-config/period](/en/inventory/system-config/period) — period-end close gate | `period-end.validate.ts`'s `validatePhysicalCount` stops blocking period close. |

## 6. References

- **Frontend:** `../carmen-frontend/routes/inventory-management/physical-count/pc-component.tsx`, `routes/inventory-management/shared/pc-location-row.tsx`.
- **Backend:** `../carmen-turborepo-backend/apps/micro-business/src/inventory/physical-count/physical-count.service.ts` (`create`), `.../physical-count-period/physical-count-period.service.ts` (`findCurrent`).
- **E2E:** `../carmen-frontend-e2e/tests/` — no dedicated `750-physical-count` spec exists, but counting is exercised through the real screens by the opt-in period-close specs `921-period-close-count.spec.ts` and `922-period-close-verify.spec.ts` (TC-PE-51xxxx / 52xxxx: count every location, EOP-IN / EOP-OUT compensation documents dated on the period's last day, their cost vs the BU's `si.cost-from`, system quantity = balance at the end of the counted period); run with `bun run test:period-close` (see [inventory/period-end](/en/inventory/inventory/period-end) § 8); manual catalog `docs/test-cases/750-physical-count.md` (TC-PC-01xxxx list, `TC-PC-900002`–`900004` "Counting has not started" dialog).
- Related: [physical-count/03-user-flow](/en/inventory/physical-count/03-user-flow) (overview), [physical-count/02-business-rules](/en/inventory/physical-count/02-business-rules) (`PHC_VAL_001`–`003`, `PHC_AUTH_001`), [physical-count/03-user-flow-counter](/en/inventory/physical-count/03-user-flow-counter) (the same role's entry/review journey).
