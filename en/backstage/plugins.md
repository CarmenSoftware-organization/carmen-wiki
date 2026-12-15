---
title: Plugins
description: The super-admin Plugins page (/backstage/plugins) — upload a signed plugin .zip, turn a whole plugin on or off, delete it — and the host + plugin split that sits behind it.
published: true
date: 2026-12-15T12:00:00.000Z
tags: book/backstage, plugins
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# Plugins

The **Plugins** module is one screen, `PluginManagement` at `/backstage/plugins`, where a super admin installs, switches and removes the feature packages Backstage is built from. Since 2026-12-04 Backstage is a small **host** (shell, auth, guards, design system, i18n) plus **15 plugins** (13 until 2026-12-09, when Dashboard Templates and Storage Usage were split out), each in its own repo and mounted as a git submodule. In production the plugins are not compiled into the host: they are signed `.zip` files uploaded here and loaded in the browser at boot, in the manner of WordPress plugins.

> **At a Glance**
> **Component:** `PluginManagement` &nbsp;·&nbsp; **Route:** `/backstage/plugins` &nbsp;·&nbsp; **Nav:** group `navGroup.backstage`, label `nav.plugins` ("Plugins"), `superAdminOnly`, order 75 (right after Feature Flags), **no `feature` key and no permission key** &nbsp;·&nbsp; **Gate:** `<PrivateRoute requireSuperAdmin>` in the host `App.tsx`; the API uses `BackstageSuperAdminGuard` &nbsp;·&nbsp; **API:** `/api-system/plugins` &nbsp;·&nbsp; **Table:** `tb_backstage_plugin` &nbsp;·&nbsp; **Core, not a plugin:** it is the only way to turn a plugin back on &nbsp;·&nbsp; **Sub-pages:** 2 &nbsp;·&nbsp; **Source:** carmen-backstage `435378fe` (page), `56a789cf` (loader), carmen-turborepo-backend `90964dfdf` (API)

## 1. Overview

| Aspect | Behaviour |
|---|---|
| What a plugin is | A folder `src/plugins/<folder>/` with a `plugin.ts` manifest (routes, redirects, nav rows, feature flags), its own `pages/`, `components/`, `services/` and `i18n/`. Full anatomy: [Plugin Architecture](/en/backstage/plugins/architecture) |
| Two modes | `bundled` (dev, tests, typecheck): the host compiles the submodules in. `runtime` (production, `REACT_APP_PLUGIN_MODE=runtime`): the host fetches the active list and imports each plugin's `plugin.js` at boot |
| This page | Lists installed plugins, uploads a zip, turns a plugin on or off, deletes an inactive one |
| Takes effect | After a **reload**: the plugin registry is sealed once boot ends, so routes, sidebar rows and translations stay fixed while the app runs. Every change raises a toast with a **Reload now** action |
| Different from Feature Flags | Plugins switches a **whole plugin**. [Feature Flags](/en/backstage/feature-flags) switches **one feature** inside a plugin (`active` / `inactive` / `hide`). Both pages are core and ungated so neither can hide itself |

## 2. The screen

Header: title "Plugins", the subtitle "Install, turn on and remove Backstage features packaged as signed plugins. Changes apply after a reload.", and one **Upload plugin** button (a hidden file input accepting `.zip`). Under it a hint: "A signed .zip made by `bun run plugin:pack`. Uploading a newer version of an installed plugin upgrades it."

| Element | When it shows | Detail |
|---|---|---|
| Info note | Build is in `bundled` mode | "This build compiles its plugins in (bundled mode), so it does not load uploaded plugins. Uploads here take effect on runtime builds." The list and actions still work against the API |
| Failure card | Any plugin failed to load **in this session** | "Plugins that failed to load in this session", one line per failure `id@version — reason`. The rest of Backstage still boots. Sources: version or SDK range not satisfied, a required shared module missing, a duplicate id or route, a failed import, or a failed list fetch (`id: *`) |
| Plugin rows | Always (skeleton while loading; empty state "No plugins installed yet") | Sorted by name. Each row: name, mono `id`, `v<version>` badge, **Active / Inactive** badge, and in runtime mode for an active plugin a load badge: **Loaded** (this session loaded the same version), **Not loaded yet** (active, but this session loaded another version or none: reload) or **Failed to load**. Second line: "Needs host `<range>`", "`N` host modules", and, when present, "Updated `<time>`" and the updater name |
| Row actions | Always | **Turn on** (inactive) or **Turn off** (active, with a confirm), and **Delete** (disabled with the tooltip "Turn the plugin off before deleting it" while active; confirm "Removes the plugin and its files … Data it saved through the API stays.") |
| Debug sheet | `DevDebugSheet` | Tabs: installed (API), loaded (this session), failures, mode |

Rules the page enforces:

- Upload rejects a file whose name does not end in `.zip` ("Choose a .zip file") before any request.
- A new id installs as **inactive** ("`<name> <version>` installed — turn it on to load it"). An existing id is **upgraded** and keeps its status; the toast carries a reload action when the upgraded plugin is active.
- Turn on / off sends `doc_version`; a conflict shows the shared version-conflict toast and the list reloads.
- The list reloads after every action, successful or not.

## 3. Permissions and gating

| Where | Check |
|---|---|
| Route + sidebar | `requireSuperAdmin` (`PrivateRoute`) / `superAdminOnly` nav row. No RBAC permission key exists for this page |
| `GET /api-system/plugins/active` | `AppIdGuard('plugin.findActive')` only. **Public** (no login): `import()` cannot send an `Authorization` header and the host needs the list before sign-in |
| `GET /api-system/plugins/files/:id/:version/*path` | **Fully public**, immutable cache. Serves only signed code, never data |
| `GET`, `POST`, `PATCH :id/status`, `DELETE :id` | `KeycloakGuard` + `AppIdGuard('plugin.<action>')` + `BackstageSuperAdminGuard` |

The `plugin.*` api_names (`findActive`, `findAll`, `install`, `updateStatus`, `delete`) appear in the [Applications](/en/backstage/applications) API catalog. An application that should call them needs them granted explicitly.

## 4. Edge Cases

| Case | Behaviour |
|---|---|
| Upload the same or a lower version of an installed id | 409 "Version X of \"id\" is already installed; bump the version" (same) or "Version X is lower than the installed Y; upload a higher version". Files are cached forever per version, so every release must bump `version` in `plugin.ts` |
| Upload an unsigned zip, wrong signature, unknown `keyId`, hash mismatch, extra or missing file, unsafe path, bad `plugin.json` | 400 with the first problem found (for example `package is not signed`, `signature does not match`, `hash mismatch: <file>`). `BACKSTAGE_PLUGIN_PUBLIC_KEYS` defaults to `{}`, so a server with no key configured refuses every zip |
| Zip larger than 20 MB, more than 1000 entries, an entry over 20 MB, or more than 50 MB unpacked | Rejected (upload limit and zip-bomb caps in the gateway) |
| Delete an active plugin | The button is disabled; the API also answers 409 "Deactivate the plugin before deleting it" |
| Turn off a plugin | Its routes, nav rows and feature flags disappear for everyone after their next reload. Data it saved stays |
| Plugin built for another host or SDK range | Boot refuses it and the row shows in the failure card (incompatible); the host does not crash |
| A core file a plugin used was renamed (legacy plugins only) | The plugin fails to load at boot and is skipped. Plugins on the SDK are protected: only SDK exports are a contract |
| Backend list fetch fails at boot | One failure `*` is recorded and the host boots with **no plugin menus** until the list loads |
| Switching DEV from `bundled` to `runtime` (`DEV_PLUGIN_MODE`) before every plugin is uploaded and turned on | DEV boots with no plugin menus. Upload and activate all 15 first |
| Active plugin row in `bundled` mode | No load badge (the badge is runtime-only) |

## 5. Sub-pages

- [Plugin Architecture](/en/backstage/plugins/architecture) — host vs plugin, which plugin holds which module of this book, the manifest, the SDK, submodule workflow, where each module's source code moved.
- [Plugins Data Model](/en/backstage/plugins/data-model) — `tb_backstage_plugin`, the package format and signature, the REST API, the verification rules.

## 6. References

- Host: `../carmen-backstage/src/pages/PluginManagement.tsx`, `src/services/pluginService.ts`, `src/plugins/{registry,boot,types}.ts`, `src/plugins/runtime/{loader,shared}.ts`, `src/i18n/en.ts` (`pages.plugins.*`).
- Docs: `../carmen-backstage/docs/runtime-plugins.md`, `docs/plugin-sdk.md`, `docs/plugin-signing-setup.md`, `src/plugins/README.md`, `docs/OVERVIEW.md` (Plugins section).
- Backend: `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/backstage_plugins/` (controller, service, `package/verify-plugin-package.ts`, `package/plugin-zip.ts`), `apps/micro-cluster/src/cluster/plugin/`, migration `20261207100000_add_backstage_plugin`.
- Checked against carmen-backstage `7b1605d9` and carmen-turborepo-backend `6979c2c4b` (2026-12-09). Not exercised on a live server: no Backstage screenshot or runtime upload was run for this page.
- Related: [Feature Flags](/en/backstage/feature-flags), [Applications](/en/backstage/applications), [Backstage Roles](/en/backstage/rbac).
