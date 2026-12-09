---
title: Plugins — Data Model
description: tb_backstage_plugin, the signed plugin zip format and plugin.json, signature verification rules, and the /api-system/plugins REST endpoints behind the Plugins page.
published: true
date: 2026-12-09T12:00:00.000Z
tags: book/backstage, plugins, data-model
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# Plugins — Data Model

> **At a Glance**
> **Table:** `tb_backstage_plugin` (backstage schema, migration `20261207100000_add_backstage_plugin`) &nbsp;·&nbsp; **Files:** stored in micro-file (folder `plugins`), the row keeps a path → token map &nbsp;·&nbsp; **Env:** `BACKSTAGE_PLUGIN_PUBLIC_KEYS` (JSON `keyId` → PEM; default `{}` = nothing installs) &nbsp;·&nbsp; **Signature:** Ed25519, key id `carmen-2026` &nbsp;·&nbsp; **API base:** `/api-system/plugins` &nbsp;·&nbsp; **Landing page:** [Plugins](/en/backstage/plugins)

## 1. Overview

A runtime plugin is a zip. The gateway verifies it, writes each file to micro-file, and micro-cluster stores one row per plugin id in `tb_backstage_plugin`. The host reads the list of **active** rows at boot and imports each entry file from the gateway.

## 2. `tb_backstage_plugin`

| Column | Type | Notes |
|---|---|---|
| `id` | UUID PK | Row id (not the plugin id) |
| `plugin_id` | `VARCHAR(100)` | The string id from `plugin.json` / `plugin.ts` (snake_case), for example `ai_purchase_request_price_finder`. Used in every API path |
| `name` | `VARCHAR(200)` | Display name |
| `slug` | `VARCHAR(100)` | For example `ai-purchase-request-price-finder`; matches the repo suffix |
| `version` | `VARCHAR(32)` | Strict `x.y.z`, compared numerically |
| `status` | enum `active` / `inactive` | **Default `inactive`**: a first install never goes live by itself |
| `manifest` | JSONB | The verified `plugin.json` |
| `files` | JSONB | Map `path` → `{ file_token, sha256, size, content_type }` |
| `size_bytes` | int | Total size |
| `doc_version` | int, default 0 | Optimistic lock; incremented on upgrade |
| Audit | `created_*`, `updated_*`, `deleted_*` | Soft delete |

Indexes: unique `(plugin_id, deleted_at)`, partial unique `plugin_id WHERE deleted_at IS NULL` (the composite index alone does not stop duplicate NULLs), and `status`.

Write rules (micro-cluster `plugin.service.ts`):

| Operation | Rule |
|---|---|
| Install, new `plugin_id` | Inserts with `status = 'inactive'` |
| Install, existing id | The new version must be **strictly higher**; equal and lower answer `ALREADY_EXISTS` (409). Status is kept. `doc_version` is part of the `where`, so two concurrent upgrades cannot both win ("Plugin was modified, retry") |
| Set status | `{ status: 'active' | 'inactive', doc_version? }`; a wrong value answers 400; a stale `doc_version` answers 409; unknown id 404 |
| Delete | Only when `inactive` (the status is also in the delete's `where`, so a concurrent activation cannot be deleted); otherwise 409 "Deactivate the plugin before deleting it" |

## 3. REST API (`/api-system/plugins`)

| Method | Path | Guard | Purpose |
|---|---|---|---|
| `GET` | `/active` | `AppIdGuard('plugin.findActive')`, public | Boot list: `id, version, base_url, entry, css[], requires` per active plugin |
| `GET` | `/files/:id/:version/*path` | none (public) | Streams one file, `Content-Type` by extension, `Cache-Control: public, max-age=31536000, immutable`, with an in-memory byte cache |
| `GET` | `/` | Keycloak + `plugin.findAll` + super admin | All installed plugins with status and audit |
| `POST` | `/` | Keycloak + `plugin.install` + super admin | Multipart field `file`, one file, max 20 MB. 400 on any verification failure, 409 on same or lower version |
| `PATCH` | `/:id/status` | Keycloak + `plugin.updateStatus` + super admin | Turn on / off |
| `DELETE` | `/:id` | Keycloak + `plugin.delete` + super admin | Remove row and files; 404 / 409 as above |

The two public routes exist because a browser `import()` cannot send an `Authorization` header. Files are immutable per `(id, version)`: a new build under the same version would never reach browsers, which is why the version must always increase.

## 4. Package format

```
carmen-backstage-plugin-<slug>-<version>.zip
  plugin.json     manifest + SHA-256 of every other file + signature
  plugin.js       entry: exports `plugin` (BackstagePlugin) and `i18n` ({ en, th })
  chunks/*.js     lazy page chunks
  assets/*.css    optional, injected as <link> by the loader
```

`plugin.json` fields: `id` (snake_case), `slug`, `name` (max 200), `version` (`x.y.z`), `entry`, `css[]`, `requires { host, shared[], sdk? }`, `files { path: "sha256-…" }`, `signature { alg: "Ed25519", keyId, value }`.

`requires` is the compatibility contract: `host` is a semver range checked against the host version, `sdk` against `SDK_VERSION`, and `shared` lists every host module id the plugin pulls from `globalThis.__carmen` (`sdk/<sub>`, `npm/<package>`, legacy `core/<path>`). The loader refuses a plugin when any of the three fails and also when the entry does not export `plugin`, or exports a different `id` than the list entry.

## 5. What the gateway verifies on upload

| Check | Failure message (400) |
|---|---|
| `plugin.json` present, valid JSON, an object, required keys | `plugin.json is missing` / `is not valid JSON` / ``\`<key>\` is required`` |
| `id` snake_case, `slug` valid, `name` ≤ 200, `version` `x.y.z`, `files` and `requires` well formed | ``plugin.json: `id` must be snake_case`` and similar |
| Signature present, `keyId` in `BACKSTAGE_PLUGIN_PUBLIC_KEYS`, Ed25519 over the canonical JSON of `plugin.json` without `signature` (keys sorted) | `package is not signed` / `unknown signing key "<id>"` / `signature does not match` |
| No duplicate names, every path safe | `duplicate file in zip` / `unsafe path: <name>` |
| Zip file list equals `files` exactly, every SHA-256 matches | ``zip contents do not match plugin.json `files` (…)`` / `hash mismatch: <file>` |
| Entry and every `css` file are in the package | `entry file is not in the package` / `css file is not in the package: <file>` |
| Zip caps | max 1000 entries, 20 MB per entry, 50 MB total unpacked |

Because `files` holds the hash of every other file and the signature covers `plugin.json`, the signature covers the whole package.

## 6. Signing keys

| Role | Needs |
|---|---|
| Machine that packs (`bun run plugin:pack`) | the **private** key from `CARMEN_PLUGIN_SIGNING_KEY` (PEM) or `~/.carmen/plugin-signing-key.pem`; never in the repo |
| Server that installs | only the **public** key(s), in `BACKSTAGE_PLUGIN_PUBLIC_KEYS` (gateway `.env`, Secret Manager or Cloud Run variables in production) |
| Rotation | add a new `keyId` to the map before retiring the old one |

The current key id is `carmen-2026`. A new server also needs the backstage migrations run: `20261207100000_add_backstage_plugin` (this table) and `20261207120000_rename_ai_provider_permission_to_ai_purchase_request_price_finder` (see [AI Purchase Request Price Finder](/en/backstage/ai-purchase-request-price-finder)).

## 7. Edge Cases

| Case | Behaviour |
|---|---|
| Two admins upgrade the same plugin at once | One wins; the other gets "Plugin was modified, retry" (409) |
| Files stored but the row write fails | The gateway deletes the files it just stored. An upgrade deletes the replaced version's files; a delete removes the row and its files |
| Zip signed with a key the server does not know | `unknown signing key` even though the signature is valid elsewhere |
| Browser has an old version cached | Cannot happen for a new version: files are served under `/files/<id>/<version>/…`, a new version is a new URL |
| Plugin id renamed between releases (as the AI plugin was) | Treated as a **new** plugin: a second row, installed inactive. Delete the old one after turning it off |

## 8. References

- Gateway: `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/backstage_plugins/{backstage_plugins.controller.ts,backstage_plugins.service.ts,plugin-file-cache.ts,plugin-content-type.ts}` and `package/{verify-plugin-package.ts,plugin-zip.ts,plugin-canonical-json.ts,plugin-manifest.types.ts}`; env schema `apps/backend-gateway/src/libs/config.env.ts`.
- Micro-service: `apps/micro-cluster/src/cluster/plugin/{plugin.service.ts,plugin.version.ts,plugin.types.ts}`.
- Schema: `packages/prisma-shared-schema-backstage/prisma/migrations/20261207100000_add_backstage_plugin/migration.sql`.
- Host: `../carmen-backstage/src/services/pluginService.ts`, `src/plugins/runtime/loader.ts`, `scripts/plugins/{build-plugin,pack-plugin,serve-local}.ts`, `docs/runtime-plugins.md`, `docs/plugin-signing-setup.md`.
- Related: [Plugins](/en/backstage/plugins), [Plugin Architecture](/en/backstage/plugins/architecture), [Applications](/en/backstage/applications) (`plugin.*` api_names).
