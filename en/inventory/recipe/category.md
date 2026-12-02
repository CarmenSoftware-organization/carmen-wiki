---
title: Recipe Category
description: Hierarchical category taxonomy for recipes — drives menu engineering, cost-band reporting, and recipe library navigation.
published: true
date: '2026-12-02T10:30:00.000Z'
tags: recipe, category, taxonomy, carmen-software
editor: markdown
dateCreated: 2026-05-16T15:00:00.000Z
---

# Recipe Category

> **At a Glance**
> **Owner:** Chef / Product Admin &nbsp;·&nbsp; **Table:** `tb_recipe_category` &nbsp;·&nbsp; **Shape:** Hierarchical tree (self-FK on `parent_id`) &nbsp;·&nbsp; **Used by:** [recipe](/en/inventory/recipe) header, menu engineering, cost-band reports &nbsp;·&nbsp; **Seeds:** the recipe form's target food-cost % (from `default_cost_settings`); other defaults are shown for comparison only

![Recipe Category screen](/screenshots/recipe/category.png)

![Recipe Category detail screen](/screenshots/recipe/category-detail.png)

**Seen as other test accounts** — see [test accounts](/en/inventory/test-accounts) for the logins.

![Add Category as Requestor](/screenshots/category/new--Requestor.png)
*Requestor: the Add Category form opens, but **Create** stays disabled.*

> **Re-verified 2026-09-22.** Schema and service rules below are unchanged. API contract changes: list/detail responses are serialized through `RecipeCategoryResponseSchema` (`config_recipe-categories/swagger/*`, 2026-09-17) — the parent comes back as `parent: { id, name } | null` and there is **no `parent_id` on the wire** on read (`types/recipe-category.ts`; the grid/form read it from the object since `768af593`); create/update/patch still send `parent_id`. Reads are enriched with an `audit` object instead of raw `created_*`/`updated_*`; `image_url` is included. `GET /api/config/{bu}/recipe-categories` defaults to `sort=code:asc` (`b375b078b`). E2E: `tests/110-op-category.spec.ts` (13 tests, 2026-09-20).

> **Re-verified 2026-10-27.** No backend change to categories. Frontend (`d443837c`, `4e950086`, `8e0d16d8`): the list gains **Food cost** and **Margin** columns and merges the parent into the name column; the edit page replaces the separate cost / margin blocks with one **Pricing** section — food cost %, labor %, overhead %, minimum and target profit margin — plus a stacked bar splitting 100 % of the selling price into food cost │ labor │ overhead │ remaining profit with markers for the minimum / target margin (`recipe-category-price-breakdown.tsx`; it only warns when the three costs overrun the margin markers, never blocks saving). Stored keys: `default_cost_settings.{target_food_cost_percentage, labor_cost_percentage, overhead_percentage}` and `default_margins.{minimum_profit_margin, target_profit_margin}`. **What a recipe inherits:** only `target_food_cost_percentage` is written automatically — copied into the recipe form when the user changes the recipe's category and the target is still empty (`use-recipe-category-defaults.ts`, `6638a022`). Since 2026-11-24 the other cost values reach the recipe on click, not automatically: the category's labor / overhead rates (percentages **of the selling price**) appear after the cost-line names on the recipe's Cost tab with a *use this* button that fills `selling price × rate`, the target field has the same style of apply button, and `default_margins` minimum / target profit are compared against the recipe's gross margin in the header gauge. Nothing is ever pushed into existing recipes.

## 1. What & Who

Recipe Category is the **functional classification** over the recipe master, arranged as a tree (e.g. `Food > Main Course > Pasta`). Each category carries **default cost settings** and **default margins**; when a user picks the category on a recipe whose target food-cost % is still empty, that target is copied in — so a property says "all Main Course recipes target 30% food-cost" once, not per recipe. Labor, overhead and margin defaults are displayed on the recipe's costing sheet but not copied.

Distinct from [recipe/cuisine](/en/inventory/recipe/cuisine) (flat regional label) and `Course Type` (per-recipe enum). **Maintained by Chef** (or **Product Admin** in some tenants) under Operation Plan → Recipe Category.

## 2. Common Tasks

| Task | Where | Notes |
|---|---|---|
| Add a new sub-category | Operation Plan → Recipe Category → **+ Add** → pick **Parent Category** from a dropdown | List/grid is a flat `DataGrid` (`recipe-category-component.tsx`) — there is no tree widget; `level` is computed server-side from the chosen parent's `level + 1` |
| Reparent a category | Edit form → change the **Parent Category** dropdown | Recomputes `level` for the edited row only (`recipe-category.service.ts` `update()`); descendants' `level` is not touched |
| Edit target food-cost % for a category | Edit page (`/operation-plan/category/:id`) → **Default Cost Settings** | Affects *new* recipes only — does NOT update existing (no code path reads category defaults back into an existing `tb_recipe` row) |
| Retire a category | Edit page → set `is_active = false` | Keeps historical recipes readable; hides from picker |
| Hard-delete a category | Not allowed if it has children or recipes | Use soft-delete + inactive instead |

The category's active/inactive lifecycle:

```mermaid
stateDiagram-v2
    [*] --> Active: Create category
    Active --> Inactive: Deactivate
    Inactive --> Active: Reactivate
    Active --> [*]: Delete (if no recipes/subcategories)
    Inactive --> [*]: Delete (if no recipes/subcategories)
```

> Diagram adapted from `carmen/docs/app/operational-planning/recipe-management/categories/FD-categories.md` · verified against `carmen-turborepo-backend/apps/micro-business/src/master/recipe-category/recipe-category.service.ts:387-406` (2026-09-28) · Changes: dropped the source's `Draft` state — the source's own note flags it "Not used in current implementation"; categories are created directly `is_active = true` (see § 5.1).

## 3. Validation & Errors

| Symptom / Message | Cause | Action |
|---|---|---|
| "Recipe category code already exists" (`RECIPE_CATEGORY_CODE_ALREADY_EXISTS`) | `code` collides tenant-wide, case-insensitive, among non-deleted rows (`recipe-category.service.ts`) | Pick a unique code |
| "Cannot delete: category has children" (`RECIPE_CATEGORY_HAS_SUBCATEGORIES`) | Application-level count of non-deleted `parent_id` children before delete | Reparent or soft-delete children first |
| "Cannot delete: recipes still reference this category" (`RECIPE_CATEGORY_IN_USE`) | Application-level count of non-deleted `tb_recipe.category_id` references before delete | Reassign recipes, then retire |
| "Category cannot be its own parent" (`RECIPE_CATEGORY_CANNOT_BE_OWN_PARENT`) | Direct self-reference only (`parent_id === id`) | Choose a different parent — this is the only cycle check; a multi-level cycle (reparenting a category under its own grandchild) is **not** detected |
| "Parent category not found" (`RECIPE_CATEGORY_PARENT_NOT_FOUND`) | `parent_id` does not resolve to a non-soft-deleted row | Pick an existing parent — the check does **not** require the parent to be `is_active = true`, only non-deleted |

## 4. Edge Cases

- **No tree UI.** The list/detail screens are the same flat `DataGrid` + form pattern as every other config screen in this module; hierarchy is expressed only through the `parent_id` dropdown and the derived `level` number, not a visual tree.
- **Cycle detection is shallow.** Only direct self-parenting is rejected (`RECIPE_CATEGORY_CANNOT_BE_OWN_PARENT`). Reparenting a category under one of its own descendants is not checked anywhere in `recipe-category.service.ts` and would silently create a cycle.
- **Defaults propagation.** Updating `default_cost_settings` / `default_margins` does NOT retroactively touch existing recipes — they carry their own snapshot from create time (there is no fan-out job in `recipe-category.service.ts` or `recipe.service.ts`).
- **Reparenting does not cascade `level`.** Moving a category only recomputes that category's own `level`; any subcategories under it keep their old `level` value until each is individually re-saved.
- **Inactive categories** stay readable on historical recipes but are hidden from the recipe-create picker.
- **No DB unique constraint** on `name` or `code` — uniqueness is application-enforced (case-insensitive on `code` only; `name` has no uniqueness check at all, sibling or tenant-wide), so direct SQL inserts can bypass it.

---

## 5. Data Model (Dev)

Source: tenant schema.

### 5.1 `tb_recipe_category`

| Field | Prisma Type | Nullable | Description |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key. |
| `code` | `String @db.VarChar` | No | Short code (e.g. `MAIN`, `BEV-HOT`). |
| `name` | `String @db.VarChar` | No | Display name. |
| `description`, `note` | `String? @db.VarChar` | Yes | Free text / internal note. |
| `is_active` | `Boolean?` | Yes | Active flag, defaults `true`. |
| `parent_id` | `String? @db.Uuid` | Yes | Self-FK to parent (null = root). |
| `level` | `Int` | No | Depth from root, defaults `1`. Materialised. |
| `default_cost_settings` | `Json @db.JsonB` | No | Keys used by the UI: `target_food_cost_percentage` (copied to a recipe's target), `labor_cost_percentage`, `overhead_percentage` (display only). |
| `default_margins` | `Json @db.JsonB` | No | Keys used by the UI: `minimum_profit_margin`, `target_profit_margin` (display only). |
| `info`, `dimension` | `Json?` | Yes | Standard metadata. |
| `doc_version` | `Int` | No | Optimistic-lock version. |
| Audit columns | — | Yes | `created_*`, `updated_*`, `deleted_*`. |

**Constraints:** Self-relation `CategoryHierarchy` on `parent_id` with `onDelete: Restrict`. Reverse relation to `tb_recipe.category_id` (also `onDelete: Restrict`). No `@@unique` at schema level — uniqueness application-enforced.

## 6. Business Rules

- **Uniqueness (app).** Unique `code` tenant-wide, case-insensitive, among non-deleted rows. There is **no** `name` uniqueness check — same-named categories (siblings or unrelated) are permitted.
- **Reparenting.** Re-computes `level` for the moved row only (`parent.level + 1`); does not cascade to descendants. Cycle rejection only covers direct self-parenting, not deeper cycles.
- **Deletion guards.** Application-level counts (`RECIPE_CATEGORY_HAS_SUBCATEGORIES`, `RECIPE_CATEGORY_IN_USE`) block delete while children or recipes exist — not a database-level `Restrict` cascade failure.
- **Defaults seed at create only** — never retroactive on update.
- **Validation.** `code`, `name` required; `parent_id` (if set) must reference a non-soft-deleted category — `is_active` is not checked on the parent.

## 7. Cross-References

- [recipe](/en/inventory/recipe) — every recipe carries `category_id` (required); reads category defaults at create time.
- [recipe/cuisine](/en/inventory/recipe/cuisine) — sibling taxonomy on the regional axis.
- [recipe/01-data-model](/en/inventory/recipe/01-data-model) — full data-model context.
- [recipe/03-user-flow-chef](/en/inventory/recipe/03-user-flow-chef), [recipe/03-user-flow-cost-controller](/en/inventory/recipe/03-user-flow-cost-controller) — Chef picks; Cost Controller sets category defaults.

## 8. References

- **Prisma:** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `tb_recipe_category` (lines ~5314-5350).
- **Frontend route:** `../carmen-frontend/routes/operation-plan/category/` (`recipe-category-component.tsx`, `use-recipe-category-table.tsx`, `recipe-category-form-schema.ts`); types `types/recipe-category.ts`.
- **Gateway:** `../carmen-turborepo-backend/apps/backend-gateway/src/config/config_recipe-categories/config_recipe-categories.controller.ts` (`@Serialize(RecipeCategoryResponseSchema)`, `@ExpandRefs` on write), `swagger/`.
- **E2E:** `../carmen-frontend-e2e/tests/110-op-category.spec.ts`.
- **Concept docs:** `../carmen/docs/recipe/setup-pages-spec.md`.
