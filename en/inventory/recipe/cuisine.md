---
title: Cuisine
description: Cuisine catalogue — regional / style label applied to recipes for menu segmentation (Thai, Italian, French, fusion, etc.).
published: true
date: '2026-12-02T10:30:00.000Z'
tags: recipe, cuisine, taxonomy, carmen-software
editor: markdown
dateCreated: 2026-05-16T15:00:00.000Z
---

# Cuisine

> **At a Glance**
> **Owner:** Chef / Product Admin &nbsp;·&nbsp; **Table:** `tb_recipe_cuisines` &nbsp;·&nbsp; **Shape:** Flat list, anchored to 6-value `region` enum &nbsp;·&nbsp; **Used by:** [recipe](/en/inventory/recipe) header, library filter, menu engineering &nbsp;·&nbsp; **Carries:** curated `popular_dishes` + `key_ingredients`

![Cuisine screen](/screenshots/recipe/cuisine.png)

![Cuisine detail screen](/screenshots/recipe/cuisine-detail.png)

**Seen as other test accounts** — see [test accounts](/en/inventory/test-accounts) for the logins.

![Add Cuisine Type as Requestor](/screenshots/cuisine/new--Requestor.png)
*Requestor: the Add Cuisine Type form opens, but **Create** stays disabled.*

> **Re-verified 2026-09-22.** Schema, enum and service rules below are unchanged. `GET /api/config/{bu}/recipe-cuisines` now defaults to `sort=name:asc` (`928f3b950`, 2026-09-13); the list's Region column is plain text rather than a six-colour badge (`3174e9df`). E2E: `tests/111-cuisine.spec.ts` (17 tests, 2026-09-20).

> **Re-verified 2026-10-27.** Backend: `GET .../recipe-cuisines` (list only) returns **`recipe_count`** — non-deleted recipes using the cuisine. Frontend (`a86eb398`, `a96f2cfe`): Region is again shown with a **colour dot + label** (`cuisine-region-label.tsx`; unknown region values render raw with a neutral dot), popular dishes / key ingredients render as chips in an Info table, and the detail page has a **Recipes** section listing up to 8 recipes that use this cuisine (`filter=cuisine_id|string:<id>`, sorted by name; the remainder shown as a count; each links to the recipe's cook view `/operation-plan/recipe/:id`) — useful before deactivating or deleting (the in-use delete block, `RECIPE_CUISINE_IN_USE`, is unchanged). The 2026-09-22 note that Region is plain text is superseded.

## 1. What & Who

Cuisine is the **flat catalogue** labelling each recipe with its regional / cultural origin (`Thai`, `Italian`, `Japanese`, `French`, etc.). Drives the menu-engineering filter — a Thai-themed outlet pulls only `Thai` and selected fusion entries from the central library.

Distinct from [recipe/category](/en/inventory/recipe/category) which is *functional* and *hierarchical*; cuisine is *geographical* and *flat*. Each row is anchored to a high-level **region** (`ASIA`, `EUROPE`, `AMERICAS`, `AFRICA`, `MIDDLE_EAST`, `OCEANIA`) for region-level rollups. **Maintained by Chef** (or **Product Admin**) under Operation Plan → Cuisine.

## 2. Common Tasks

| Task | Where | Notes |
|---|---|---|
| Add a new cuisine | Operation Plan → Cuisine → **+ Add** (full-page form at `/operation-plan/cuisine/new`) | Name + region (dropdown of 6) required |
| Curate popular dishes / key ingredients | Edit page → tag editors | Free-form strings; no FK validation to product/recipe |
| Rename a cuisine | Edit page (`/operation-plan/cuisine/:id`) → `name` | Recipes store the ID, so display refreshes automatically |
| Retire a cuisine | Edit page → `is_active = false` | Historical recipes keep rendering; hidden from picker |
| Move a cuisine to a different region | Edit page → `region` | Region lives on the cuisine row only — no cascade |

The cuisine's active/inactive lifecycle:

```mermaid
stateDiagram-v2
    [*] --> Active: Create cuisine
    Active --> Inactive: Deactivate
    Inactive --> Active: Reactivate
    Active --> [*]: Delete (if no recipes reference it)
    Inactive --> [*]: Delete (if no recipes reference it)
```

> Diagram adapted from `carmen/docs/app/operational-planning/recipe-management/cuisine-types/FD-cuisine-types.md` · verified against `carmen-turborepo-backend/apps/micro-business/src/master/recipe-cuisine/recipe-cuisine.service.ts:150-171,280-300` (2026-09-28) · Changes: dropped the source's `Draft` state — its own note says cuisines start `Active` in the current implementation; `update()` (deactivate) has no recipe-reference check at all (unguarded), and `delete()`'s `RECIPE_CUISINE_IN_USE` counts any non-deleted recipe, not specifically "active" ones, and applies whether the cuisine is `Active` or `Inactive`, so `Active --> [*]` was added.

## 3. Validation & Errors

| Symptom / Message | Cause | Action |
|---|---|---|
| "Recipe cuisine already exists" (`RECIPE_CUISINE_ALREADY_EXISTS`) | App-level duplicate-name check plus `@@unique([name, deleted_at])` | Pick a different name (or restore the deleted row) |
| "Region is required" | `region` left blank — no NULL fallback | Choose one of the 6 enum values |
| "Region value not allowed" | Tried to set an unknown region | New regions require a schema migration |
| "Recipe cuisine is in use by recipes" (`RECIPE_CUISINE_IN_USE`) | App-level count of non-deleted `tb_recipe.cuisine_id` references blocks delete (`recipe-cuisine.service.ts`); the `Restrict` FK is the backstop | Reassign recipes, then soft-delete |
| Recipe library shows blank cuisine on old recipe | Cuisine soft-deleted but row preserved | Reads still work — restore or reassign as needed |

## 4. Edge Cases

- **No `OTHER` region.** Every cuisine must map to one of the six enum values — adding a new region needs a Prisma migration.
- **Soft-delete preserves history.** Recipes referencing a retired cuisine still render correctly; only new pickers hide it.
- **`popular_dishes` / `key_ingredients`** are free-form arrays — not joined to `tb_product` or `tb_recipe`, so renames don't propagate.
- **Recipe region** is derived through the cuisine FK; there is no direct recipe-to-region link.

---

## 5. Data Model (Dev)

Source: tenant schema.

### 5.1 `tb_recipe_cuisines`

| Field | Prisma Type | Nullable | Description |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `name` | `String @db.VarChar` | No | Display name (e.g. `Thai`, `Northern Italian`). |
| `description`, `note` | `String? @db.VarChar` | Yes | Free text / internal note. |
| `is_active` | `Boolean?` | Yes | Active flag, defaults `true`. |
| `region` | `enum_cuisine_region` | No | `ASIA` / `EUROPE` / `AMERICAS` / `AFRICA` / `MIDDLE_EAST` / `OCEANIA`. |
| `popular_dishes` | `Json @db.JsonB` | No | Curated canonical dishes (defaults `[]`). |
| `key_ingredients` | `Json @db.JsonB` | No | Curated characteristic ingredients (defaults `[]`). |
| `image_file_token` | `String? @db.VarChar` | Yes | Cuisine image, set via the `recipe-cuisines.set-image` multipart flow. |
| `info`, `dimension` | `Json?` | Yes | Standard metadata. |
| `doc_version` | `Int` | No | Optimistic-lock version. |
| Audit columns | — | Yes | `created_*`, `updated_*`, `deleted_*`. |

**Constraints:** `@@unique([name, deleted_at])` map `recipe_cuisines_name_u`. Indexes on `region` and `name`. Reverse relation to `tb_recipe.cuisine_id` with `onDelete: Restrict`.

### 5.2 Enum `enum_cuisine_region`

Values: `ASIA`, `EUROPE`, `AMERICAS`, `AFRICA`, `MIDDLE_EAST`, `OCEANIA`.

## 6. Business Rules

- **Uniqueness.** `name` unique among non-deleted rows (DB-enforced).
- **Region required.** No `NULL` / `OTHER` fallback; new regions need a schema migration.
- **Deletion guards.** The delete endpoint checks the count of non-deleted referencing recipes first and returns `RECIPE_CUISINE_IN_USE` (`recipe-cuisine.service.ts`); the `onDelete: Restrict` FK on `tb_recipe.cuisine_id` is the DB-level backstop against hard deletes. Soft-delete + inactive is the supported retirement.
- **Validation.** `name` and `region` required; `popular_dishes` / `key_ingredients` are free-form string arrays (no FK validation).
- **Rename propagation.** Recipes store the ID, so renames refresh automatically on display.

## 7. Cross-References

- [recipe](/en/inventory/recipe) — every recipe carries `cuisine_id` (required); shown on header and drives library filter.
- [recipe/category](/en/inventory/recipe/category) — sibling taxonomy on a different (functional) axis.
- [recipe/01-data-model](/en/inventory/recipe/01-data-model) — recipe header fields including the cuisine FK.
- [recipe/03-user-flow-chef](/en/inventory/recipe/03-user-flow-chef), [recipe/03-user-flow-procurement-fb-ops](/en/inventory/recipe/03-user-flow-procurement-fb-ops) — Chef picks; F&B Ops uses cuisine + region rollups.

## 8. References

- **Prisma:** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `tb_recipe_cuisines` (lines ~5192-5224), enum `enum_cuisine_region` (lines ~5157-5164).
- **Frontend route:** `../carmen-frontend/routes/operation-plan/cuisine/`.
- **Concept docs:** `../carmen/docs/recipe/setup-pages-spec.md`.
