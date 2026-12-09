---
title: AI Purchase Request Price Finder
description: Platform-wide catalog of "Ask AI" providers (Claude, ChatGPT, Gemini, ...) with the default prompt and link template that the Purchase Request page uses, editable from one dialog-driven list screen.
published: true
date: 2026-12-09T12:00:00.000Z
tags: book/backstage, ai-purchase-request-price-finder
editor: markdown
dateCreated: 2026-10-27T00:00:00.000Z
---

# AI Purchase Request Price Finder

> **Renamed 2026-12-07.** This module was **AI Providers** (route `/purchase-request-ai-providers`, then `/ai-providers`). The plugin is now **AI Purchase Request Price Finder**: new route `/ai-purchase-request-price-finder`, plugin id and feature key `ai_purchase_request_price_finder`, permission resource `ai_purchase_request_price_finder` (carmen-backstage `92a7cc29`, `f37935cc`; carmen-turborepo-backend `d4b8c1420`). The **UI text did not change**: the sidebar row still reads "Purchase Request" and the page heading "Purchase Request AI Providers". The API path `/api-system/ai-providers` and the table `tb_ai_provider` keep their names. It is now a plugin ([Plugins](/en/backstage/plugins/architecture) §3).

The **AI Purchase Request Price Finder** module is the platform-owned catalog behind the "Ask AI" button on the Purchase Request page. Each row is one external assistant (Claude, ChatGPT, Gemini, DeepSeek, Grok, Google Search): its display name, icon, the URL the button opens, and the **default prompt** that gets sent or copied. The catalog used to be hard-coded in the inventory frontend; migration `20261027120000_add_ai_provider` moved it into `tb_ai_provider` and seeded the six defaults. Platform staff edit it here once and the change applies to every business unit, while each BU can still opt providers in/out and override the prompt on its own side.

> **At a Glance**
> **Screen:** `AiProviderManagement` (+ `AiProviderEditDialog`) &nbsp;·&nbsp; **Route:** `/ai-purchase-request-price-finder` (the old `/purchase-request-ai-providers` and `/ai-providers` redirect to it, declared in the plugin manifest `plugin.ts` `redirects`) &nbsp;·&nbsp; **Nav:** group `navGroup.ai`, `permission: 'ai_purchase_request_price_finder.read'`, `feature: 'ai_purchase_request_price_finder'` (nav row in the plugin's `plugin.ts`, order 10) &nbsp;·&nbsp; **Permission keys:** `ai_purchase_request_price_finder.read` / `.create` / `.update` / `.delete` &nbsp;·&nbsp; **API:** `/api-system/ai-providers` &nbsp;·&nbsp; **Table:** `tb_ai_provider` &nbsp;·&nbsp; **Sub-pages:** 2 &nbsp;·&nbsp; **e2e suite:** read-only smoke only (`tests/backstage-pages/backstage-pages-smoke.spec.ts`, §7); no add, edit or delete coverage

## 1. Overview

One list screen, one create/edit dialog. There is no detail route and no separate edit page. The list shows every provider **including inactive ones** (the gateway always asks micro-cluster with `include_inactive: true`, `backstage_ai-providers.service.ts` `findAll`), sorted by `sort_order`. The page is deliberately small because the catalog is small: six seeded rows, edited rarely.

Two things make the module worth documenting beyond its CRUD shape:

- **The `{query}` placeholder decides how the button behaves for end users.** A `url_template` containing `{query}` opens the provider with the prompt pre-filled; a template without it just opens the provider and the user pastes a prompt that was copied to the clipboard. The list's "Opens" column shows which of the two applies (§3.2).
- **Changes are global.** The page subtitle reads "Changes apply to every business unit." Deleting a provider hides it everywhere; per-BU settings are kept but ignored (delete dialog text).

## 2. Business Context: who consumes this table

| Consumer | Route | What it does |
|---|---|---|
| Purchase Request "Ask AI" menu | `GET /api/:bu_code/ask-ai/providers` (`application/ask-ai/ask-ai.controller.ts:20,35`) | Returns the providers usable by that BU: active, and `bu override enabled ?? default_enabled_for_bu`; prompt = BU override or `default_prompt` (`resolveBuProviders`, `config_ask-ai/ask-ai-resolve.ts`). No `@Permission` on purpose, so a role with only `view_department` still sees the menu. |
| BU Ask AI settings | `GET/PUT /api/config/:bu_code/ask-ai` (`config_ask-ai.controller.ts:42`) | Lists **active** providers with the BU's override (`bu_enabled`, `bu_prompt`); saving stores `{ providers: { <code>: { enabled?, prompt? } } }` under `tb_application_config` key `ask_ai`. Gated by `system_admin.business_unit` `view`/`update`. Overrides of inactive providers are preserved on save so re-activating a provider restores the BU's choice. |

The prompt text supports an `{items}` token where the item table is injected; without it the table is appended after a blank line (dialog hint `fieldPromptHint`).

## 3. Key Concepts

### 3.1 Provider fields

Full table in [Data Model](/en/backstage/ai-purchase-request-price-finder/data-model). In short: `code` (immutable key), `label`, optional icon (`icon_key` from a closed list **or** an `icon_url`, the URL wins), `url_template`, `default_prompt`, `is_active`, `default_enabled_for_bu`, `sort_order`.

### 3.2 Validation (server side)

Enforced in micro-cluster (`ai-provider.validation.ts`) and only partly mirrored in the dialog (code pattern, prompt length, required fields, integer sort order):

| Rule | Value |
|---|---|
| `code` | `^[a-z0-9][a-z0-9_-]{1,49}$` (2-50 chars); required on create, **not accepted on update** |
| `label` | 1-100 characters |
| `icon_key` | one of `claude`, `chatgpt`, `gemini`, `deepseek`, `grok`, `google`, or `null` |
| `icon_url` | `https` only, no username/password, max 500 chars |
| `url_template` | `https` only, no credentials, max 500 chars; `{query}` allowed **only after the first `?` or `#`** |
| `default_prompt` | required on create; max 4000 characters |
| `is_active`, `default_enabled_for_bu` | boolean |
| `sort_order` | integer (dialog additionally requires `>= 0`) |

### 3.3 Optimistic locking

`PATCH` carries `doc_version`. The micro-cluster update puts `doc_version` inside the write's `where`, so a stale value matches zero rows and answers `ALREADY_EXISTS` ("AI provider was modified", surfaced as 409). The dialog handles that by showing the standard version-conflict toast, closing, and reloading the list. If `doc_version` is omitted the write is **not** guarded (`docVersion != null` check, `ai-provider.service.ts`); the SPA always sends it.

## 4. Permissions

Gate is the standard backstage RBAC story, with no module-specific twist:

| Where | Check |
|---|---|
| Route + sidebar | `ai_purchase_request_price_finder.read` plus feature flag `ai_purchase_request_price_finder` (default state `active`, declared in the plugin's `features`). The flag was `ai_providers` until 2026-12-07; backend migration `20261207120000_rename_ai_provider_permission_to_ai_purchase_request_price_finder` moves the stored key in the `feature_flags` map so an operator's setting follows it |
| "Add provider" button | `<Can permission="ai_purchase_request_price_finder.create">` |
| Row Edit / Delete | `<Can permission="ai_purchase_request_price_finder.update">` / `ai_purchase_request_price_finder.delete` |
| API read | `ai_purchase_request_price_finder.read` via `BackstagePermissionGuard` |
| API create / update / delete | the write key **plus** `BackstageWidePermissionGuard`, which rejects cluster-scoped grants: only super-admins or a backstage-wide grant pass (`backstage-wide-permission.guard.ts`) |

All SPA checks pass `BACKSTAGE_SCOPED_RECORD` because the record belongs to no cluster.

**Default roles** (`seed.backstage-role-permission.data.ts`): Backstage Admin holds `ai_purchase_request_price_finder.*`; Support Manager and Support Staff hold `ai_purchase_request_price_finder.read` only (they see the list but no buttons); Security Officer holds none and gets `<Forbidden>` at the route.

## 5. Edge Cases

| Case | Behaviour |
|---|---|
| Create with a `code` already used by a live row | 409 "AI provider code already exists". A soft-deleted row's code can be reused (partial unique index `ai_provider_code_live_u`). |
| Edit code | Field is disabled in edit mode; server ignores `code` on update. |
| Template has `{query}` before the `?`/`#` | Rejected (400). Dialog shows only a live preview, not this rule, so the error arrives from the server. |
| Prompt over 4000 chars | Save button disabled (counter turns red); server also rejects. |
| `icon_url` set and `icon_key` set | `icon_url` is displayed; `icon_key` kept in the row. |
| Set `is_active` to false | Provider vanishes from every BU's menu and from the BU settings page; stored BU overrides survive. |
| Delete | Soft delete (`deleted_at`, `deleted_by_id`); row no longer listed. |
| Backend deployed before the permission rename migration, or the SPA before the backend | The SPA asks for `ai_purchase_request_price_finder.read` while the catalog still has `ai_provider.read` (or the reverse), so the page 403s. The migration must run before the permission seeder, otherwise the seeder creates a second set and leaves the old rows orphaned with roles still bound to them. Roles are linked by permission UUID, so no role loses its grant after the rename. |
| Old bookmarks | `/purchase-request-ai-providers` and `/ai-providers` redirect to the new route. |

## 6. Sub-pages

- [Data Model](/en/backstage/ai-purchase-request-price-finder/data-model) - `tb_ai_provider` columns, indexes, seed rows, the BU override shape.
- [UI Screens](/en/backstage/ai-purchase-request-price-finder/ui-screens) - list columns, the edit dialog sections, delete confirm, responsive behaviour.

## 7. References

- SPA (plugin repo `../carmen-backstage-plugin-ai-purchase-request-price-finder/`, mounted at `src/plugins/aiPurchaseRequestPriceFinder/`; before 2026-12-04 these files lived under `../carmen-backstage/src/`): `pages/AiProviderManagement.tsx`, `pages/aiProviders/AiProviderEditDialog.tsx`, `services/aiProviderService.ts`, manifest `plugin.ts` (id, route, redirects, nav, feature). The `AiProvider` type is still in the host, `../carmen-backstage/src/types/index.ts`, and the plugin reads it through `@carmen/backstage-plugin-sdk/types`.
- Gateway: `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/backstage_ai-providers/backstage_ai-providers.controller.ts` (`@Controller('api-system/ai-providers')`, line 39).
- Micro-service: `apps/micro-cluster/src/cluster/ai-provider/{ai-provider.service.ts,ai-provider.validation.ts}`.
- Schema: `packages/prisma-shared-schema-backstage/prisma/schema.prisma` (`model tb_ai_provider`) and migration `20261027120000_add_ai_provider`.
- Related: [Business Units](/en/backstage/business-units), [Feature Flags](/en/backstage/feature-flags).
- `../carmen-backstage-e2e/tests/backstage-pages/backstage-pages-smoke.spec.ts` (added in carmen-backstage-e2e `b3d56a4`, HEAD `3170834`) — read-only smoke cover, three cases (TC-AIP-010001–TC-AIP-010003): the page renders its "Purchase Request AI Providers" heading, the sidebar links to the route, and every provider label from `GET /api-system/ai-providers` (first 10) is listed. A read-only guard aborts any write, so no operational button is ever clicked.
  **Stale since the rename (checked 2026-12-09):** the spec still uses the route `/purchase-request-ai-providers` and the sidebar assertion `a[href="/purchase-request-ai-providers"]`, but the sidebar link now points to `/ai-purchase-request-price-finder`. The heading and data cases still pass through the redirect; the sidebar case would not. The e2e repo is not edited from the wiki.
