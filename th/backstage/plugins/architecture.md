---
title: Plugins — Plugin Architecture (สถาปัตยกรรม plugin)
description: Backstage ถูกแยกเป็น host กับ repo plugin 15 ตัว (git submodule) อย่างไร plugin ไหนถือโมดูลไหนของวิกินี้ manifest, plugin SDK, โหมด bundled และ runtime และซอร์สของแต่ละโมดูลอยู่ที่ไหนตอนนี้
published: true
date: 2026-12-15T12:00:00.000Z
tags: book/backstage, plugins, architecture
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# Plugins — Plugin Architecture (สถาปัตยกรรม plugin)

> **At a Glance**
> **Host:** `carmen-backstage` (shell, auth, route guard, design system, i18n หลัก, Dashboard, Feature Flags, Plugins, Profile, Landing, Changelog, Login) &nbsp;·&nbsp; **Plugin:** 15 ตัว (13 ตัวจนถึง 2026-12-09 ซึ่ง Dashboard Templates และ Storage Usage แยกออกเป็น plugin ของตัวเอง `1837f720`, `e16b1c0a`) แต่ละตัวคือ `CarmenSoftware-organization/carmen-backstage-plugin-<slug>` mount ที่ `src/plugins/<folder>` เป็น git submodule &nbsp;·&nbsp; **เริ่มเมื่อ:** `3b8128b2` (2026-12-04), เปลี่ยนชื่อ repo `4ff2dcb4`, SDK `c0f42da4` / `3c538375`, โหมด runtime `56a789cf` &nbsp;·&nbsp; **สัญญา plugin → host:** ผ่าน `@carmen/backstage-plugin-sdk` เท่านั้น &nbsp;·&nbsp; **หน้าหลัก:** [Plugins](/th/backstage/plugins)

## 1. ทำไมผู้อ่านวิกินี้ต้องรู้

ทุกหน้าโมดูลในวิกินี้เขียนตอนที่โค้ดอยู่ใน repo เดียวใต้ `src/pages/` ตั้งแต่ 2026-12-04 หน้าจอของแต่ละโมดูลอยู่ใน repo ของ plugin แทน สิ่งที่ **ไม่เปลี่ยน**: route, permission key, feature key, ลำดับ sidebar, API path และตาราง สิ่งที่เปลี่ยน: **ต้องเปิดซอร์สที่ไหน** และ plugin ติดตั้ง อัปเกรด หรือปิดได้โดยไม่ต้อง build host ใหม่

```mermaid
graph LR
  Z[plugin zip] -->|upload| API[gateway api-system plugins]
  API --> DB[tb_backstage_plugin]
  API --> F[micro-file storage]
  H[host at boot] -->|GET active| API
  H -->|import plugin.js| P[plugin code]
  P -->|only via| SDK[plugin SDK]
  SDK --> H
```

## 2. plugin ไหนถือโมดูลไหน

pin คือ commit ของ submodule ที่บันทึกใน carmen-backstage `1da8e493` (`git ls-tree origin/main src/plugins/` อ่านใหม่เมื่อ 2026-12-15) version คือฟิลด์ `version` ของ `plugin.ts` แต่ละตัว

| Plugin id (`plugin.ts`) | Repo `carmen-backstage-plugin-…` | โฟลเดอร์ใน host | Version | โมดูลในวิกินี้ | Routes |
|---|---|---|---|---|---|
| `organization` | `organization` | `organization` | 1.0.1 | [Clusters](/th/backstage/clusters), [Business Units](/th/backstage/business-units), [Customers](/th/backstage/customers) | `/clusters*`, `/business-units*`, `/customers*` |
| `tenant_ops` | `tenant-ops` | `tenantOps` | 1.0.1 | [Tenant Migrations](/th/backstage/tenant-migrations), [Tenant Seed](/th/backstage/tenant-seed), [Tenant Imports](/th/backstage/tenant-imports) | `/tenant-migrations`, `/tenant-seeds`, `/tenant-imports` |
| `users_access` | `users-access` | `usersAccess` | 1.0.1 | [Users](/th/backstage/users), [Backstage Roles](/th/backstage/rbac) (รวม permission catalog), [Super Admins](/th/backstage/super-admins), [Backstage Users](/th/backstage/user-backstage) | `/users*`, `/backstage/roles*`, `/backstage/category-permissions`, `/backstage/super-admins`, `/backstage/user-backstage*` |
| `licensing` | `licensing` | `licensing` | 1.1.0 | [Licenses](/th/backstage/licenses), [License Catalog](/th/backstage/license-catalog), [License Intakes](/th/backstage/license-intakes), [AI Credits](/th/backstage/ai-credits) (การ์ดภายในหน้า license) | `/licenses*`, `/license-modules*`, `/license-features`, `/license-intakes*` |
| `storage_usage` | `storage-usage` | `storageUsage` | 1.0.0 | [Storage Usage](/th/backstage/storage-usage) (แยกจาก licensing 1.1.0 เมื่อ 2026-12-09) | `/storage-usage` |
| `reporting` | `reporting` | `reporting` | 1.2.0 | [Report Templates](/th/backstage/report-templates), [Form Groups](/th/backstage/report-form-groups) | `/report-templates*`, `/report-form-groups` พร้อม Carmen Report Designer (`carmenReportDesigner/` ภายใน plugin: engine, ตัวแปลง FRX, ซอร์สของ CLI `report-render`) |
| `dashboard_templates` | `dashboard-templates` | `dashboardTemplates` | 1.0.0 | [Dashboard Templates](/th/backstage/dashboard-templates) (แยกจาก reporting 1.2.0 เมื่อ 2026-12-09) | `/dashboard-templates` |
| `communications` | `communications` | `communications` | 1.0.1 | [News](/th/backstage/news), [Broadcasts](/th/backstage/broadcasts), [Email Settings](/th/backstage/email-settings) | `/news*`, `/broadcasts*`, `/backstage/email-settings` |
| `analytics` | `analytics` | `analytics` | 1.0.1 | [Usage Analytics](/th/backstage/usage-analytics), [Activity Events](/th/backstage/activity-events) | `/analytics`, `/activity-events` |
| `scheduling` | `scheduling` | `scheduling` | 1.0.1 | [Scheduled Jobs](/th/backstage/cronjobs) | `/cronjobs*` |
| `settings` | `settings` | `settings` | 1.0.1 | [Backstage Config](/th/backstage/backstage-config) | `/backstage/configs` |
| `applications` | `applications` | `applications` | 1.0.1 | [Applications](/th/backstage/applications) | `/applications*` |
| `ai_purchase_request_price_finder` | `ai-purchase-request-price-finder` | `aiPurchaseRequestPriceFinder` | 2.0.1 | [AI Purchase Request Price Finder](/th/backstage/ai-purchase-request-price-finder) (เดิม AI Providers) | `/ai-purchase-request-price-finder` |
| `database` | `database` | `database` | 1.0.1 | [Backstage Migrations](/th/backstage/backstage-migrations), [SQL Workbench](/th/backstage/sql-workbench), [DB Objects](/th/backstage/db-objects), [Database Pools](/th/backstage/database-pools) | `/backstage/migrations`, `/sql-workbench`, `/db-objects`, `/backstage/database-pools*` |
| `cluster_admin` | `cluster-admin` | `clusterAdmin` | 1.0.1 | [Cluster Admin](/th/backstage/cluster-admin) | `/cluster-admin/*` |

**ยังอยู่ใน host** (ไม่ใช่ plugin): [Dashboard](/th/backstage/dashboard), [Feature Flags](/th/backstage/feature-flags), [Plugins](/th/backstage/plugins), [Profile](/th/backstage/profile), [Landing](/th/backstage/landing), [Changelog](/th/backstage/changelog), Login / auth callback, หน้า 403 / 404 / Coming soon โค้ดที่ Organization, Licensing และ Cluster Admin ใช้ร่วมกัน (widget และ hook ของ BU และ licence) อยู่ใน `src/shared/tenancy/` ของ host และเรียกผ่าน subpath `/tenancy` ของ SDK

**แยกเมื่อ 2026-12-09 (2026-12-15):** Dashboard Templates ออกจาก `reporting` (1.2.0) และ Storage Usage ออกจาก `licensing` (1.1.0) plugin ใหม่แต่ละตัวคง route, แถว nav (กลุ่มและ `order`), permission key และสำหรับ Dashboard Templates คือ feature key `dashboard_templates` ไว้เหมือนเดิม ตำแหน่งใน sidebar และสถานะ feature ที่บันทึกไว้จึงไม่เปลี่ยน โค้ดหน้าจอถูกย้ายโดยไม่แก้ไข Storage Usage ไม่มี `i18n` ของตัวเอง: ข้อความ (`pages.storageQuota.*`, `nav.storageUsage`) เป็นข้อความของ core ที่ใช้ร่วมกับการ์ด storage ของ BU

**ที่ไม่ชัดเจน:** `/storage-usage` ไม่มี key `feature` ใน manifest ของ storage-usage; `/backstage/category-permissions` และ `/backstage/super-admins` เป็นของ `users_access`; `/subscriptions/:id/edit` และ `/license-feature-groups/*` เป็น route สำหรับบุ๊กมาร์กเก่า (`guard: 'public'` เรนเดอร์ผ่าน component ที่ redirect) ที่ licensing เก็บไว้ ข้างๆ redirect `/subscriptions` → `/licenses` ของตัวเอง

### 2.1 ตำแหน่งใน sidebar

host เป็นเจ้าของลำดับกลุ่ม (`NAV_GROUP_ORDER`: Organization, License Management, Content, Analytics, Scheduling, Backstage, AI, Database) และเรียงแถวตามกลุ่มแล้วตาม `order` ของแต่ละแถว (เว้นช่วงละ 10) ลำดับการลงทะเบียนไม่มีผล แถวของ core สองแถว (Feature Flags order 70, Plugins order 75) อยู่ในกลุ่ม Backstage หน้า Feature Flags ใช้ลำดับกลุ่มของตัวเอง (`CATALOG_GROUP_ORDER` AI มาก่อน Analytics, Cluster Admin อยู่ท้ายสุด)

## 3. Manifest (`plugin.ts`)

```
BackstagePlugin {
  id            snake_case, unique            e.g. 'ai_purchase_request_price_finder'
  name          shown on the Plugins page     e.g. 'AI Purchase Request Price Finder'
  version       x.y.z, bump on every release
  routes[]      { path, component: lazy(...), requiredPermission?, feature?,
                  guard?: 'private' (default) | 'clusterAdmin' | 'authed' | 'public', props? }
  redirects[]   { from, to }                  old bookmarks
  nav[]         { path, labelKey, icon, permission?, superAdminOnly?, feature?,
                  groupKey, order, parentPath?, dividerBefore?, countKey? }
  features[]    { key, labelKey, groupKey, defaultState, order }
}
```

- host ห่อแต่ละ route ด้วย guard ที่ระบุชื่อไว้ plugin ไม่เขียน `PrivateRoute` เอง
- plugin id, route path หรือ translation key ซ้ำจะ throw ตอนลงทะเบียน โหมด runtime: plugin นั้นถูกบันทึกเป็น failed และข้าม โหมด bundled: throw ไม่ถูกจับ host จึงบูตไม่ขึ้น
- `plugin.ts` ใช้ `import type` จาก root ของ SDK ได้เท่านั้น; หน้าเป็น `lazy()` เพื่อไม่เพิ่มขนาด bundle แรก
- คำแปล: แต่ละ plugin มี `i18n/en.ts` และ `i18n/th.ts` สำหรับข้อความที่มันใช้เองเท่านั้น และถูกรวมเข้า catalog ของ core ด้วย key path เต็ม (`pages.users.title`) ข้อความที่ใช้ร่วมกัน (`nav`, `common`, `entity`) อยู่ใน host
- ตัวอย่าง: manifest ของ AI plugin ประกาศ route หนึ่ง, redirect สอง (`/purchase-request-ai-providers`, `/ai-providers`), แถว nav หนึ่ง (`navGroup.ai`, order 10) และ feature หนึ่ง (`defaultState: 'active'`)

## 4. สัญญา SDK

plugin import host **ผ่าน** `@carmen/backstage-plugin-sdk` และ subpath ของมัน, npm package และไฟล์ของตัวเองเท่านั้น ESLint rule `carmen/plugin-sdk-only` และ build zip จะ fail เมื่อ import ไฟล์ host ด้วย path ทั้ง 15 plugin ใช้ SDK แล้ว (`scripts/plugins/sdk-legacy.json` ว่าง)

| Subpath | มีอะไร |
|---|---|
| root | type ของ manifest (`BackstagePlugin`, `NavItem`, `FeatureDefinition`), `SDK_VERSION` |
| `/ui` | design system, `Layout`, `PageHeader`, `Can`, widget ที่ใช้ร่วมกัน |
| `/hooks` | `useI18n`, `useAuth`, `useUnsavedChanges`, context |
| `/api` | HTTP client `api` และ service ที่ใช้ร่วมกัน |
| `/utils` | `getErrorDetail`, permissions, CSV, `docVersion`, helper ของ licence |
| `/tenancy` | widget / hook ของ BU, cluster และ licence ที่สาม plugin ใช้ร่วมกัน |
| `/types` | type ของโดเมน (`Cluster`, `BusinessUnit`, `AiProvider`, …) |
| `/i18n` | `Lang`, `TFunction`, `TKey`, `translate` |
| `/pages` | loader ของหน้า core ที่ plugin ผูกกับ route ได้ |

เวอร์ชัน SDK: ลบหรือเปลี่ยนชื่อ export = **major** (zip ที่ต้องการ major เดิมจะไม่โหลดและแสดง *incompatible*), เพิ่ม export = minor, แก้บั๊กที่ไม่เปลี่ยนสัญญา = patch

## 5. สองโหมด ซอร์สเดียว

| โหมด | plugin มาจาก | ใช้โดย |
|---|---|---|
| `bundled` | submodule ที่ checkout ใต้ `src/plugins/<folder>` compile รวมใน host (`bundled.ts`, `bundledCatalogs.ts`) | `bun run dev`, test, typecheck, การพัฒนา plugin, DEV โดยค่าเริ่มต้น (`DEV_PLUGIN_MODE` ค่าเริ่มต้น `bundled`) |
| `runtime` | ไฟล์ `.zip` ที่เซ็นแล้วและอัปโหลดที่ [Plugins](/th/backstage/plugins) โหลดด้วย `import()` ตอนบูต (`REACT_APP_PLUGIN_MODE=runtime`) | build สำหรับ production |

ลำดับบูต: ติดตั้ง shared-module registry (`globalThis.__carmen`), โหลด plugin ตามโหมด, `registerPlugin()` ทีละตัว (routes, redirects, nav, features, คำแปล), **ปิดรับ** registry แล้ว render `<App />` ในโหมด runtime build ของ plugin จะเขียน import ที่ออกนอกโฟลเดอร์ plugin ใหม่เป็นการ lookup ใน registry ของ host เอง จึงใช้ React, router และ context ชุดเดียวกัน

## 6. คู่มือนักพัฒนา

| งาน | ขั้นตอน |
|---|---|
| clone ทั้งหมด | `git clone --recurse-submodules …/carmen-backstage.git`; หลัง pull ให้ `git submodule update --init --recursive` |
| เอา main ล่าสุดของ plugin | `git submodule update --remote src/plugins/<folder>` |
| แก้ plugin | แก้ใน `src/plugins/<folder>`, รัน `bun run typecheck && bun run lint && bun run test` จาก root ของ host, commit และ push **ใน submodule ก่อน** แล้วค่อย commit pointer ใหม่ใน host host commit ที่ pointer ยังไม่ถูก push จะทำให้ clone อื่นพัง |
| เพิ่ม plugin | สร้าง `carmen-backstage-plugin-<slug>`, `git submodule add <url> src/plugins/<folder>`, ลงทะเบียนใน `bundled.ts`, i18n ใน `bundledCatalogs.ts`, type ของ catalog ใน `translations.ts` |
| release ขึ้น production | เพิ่ม `version` ใน `plugin.ts`, push repo ของ plugin, `bun run plugin:pack <folder>` (หรือ `--all`), อัปโหลด zip ที่หน้า Plugins, เปิด, reload เวอร์ชันเดิมสองครั้งจะถูกปฏิเสธ |
| ตั้งค่าลายเซ็นครั้งแรก | `bun run plugin:keygen <keyId>`; private key อยู่ใน `~/.carmen/` (ห้ามเข้า git); server เก็บเฉพาะ public key ใน `BACKSTAGE_PLUGIN_PUBLIC_KEYS` |
| ลองโหมด runtime บนเครื่อง | `plugin:serve --host <build dir> --zips dist/plugins --api <url>` |

## 7. ซอร์สของแต่ละโมดูลย้ายไปไหน

หน้าโมดูลที่เขียนก่อน 2026-12-04 อ้าง `../carmen-backstage/src/pages/<File>.tsx`, `src/components/...`, `src/services/...` กฎสำหรับหาไฟล์ตอนนี้:

```
old:  ../carmen-backstage/src/pages/<X>.tsx
new:  ../carmen-backstage-plugin-<slug>/pages/<X>.tsx
      (same path inside the plugin: pages/, components/, services/, hooks/, utils/, i18n/)
exceptions that stayed in the host: src/pages/{Dashboard, FeatureFlagManagement, Profile, Landing,
  Changelog, Login, AuthCallback, PluginManagement, ComingSoon, Forbidden, NotFound}.tsx,
  shared types (src/types/index.ts), services/utils used by several plugins
the Carmen Report Designer: was src/carmenReportDesigner/, now ../carmen-backstage-plugin-reporting/carmenReportDesigner/
  (mounted at src/plugins/reporting/carmenReportDesigner/)
nav rows:   no longer in src/components/nav/backstageNav.ts -> each plugin's plugin.ts `nav`
feature keys: no longer in src/constants/featureFlags.ts -> each plugin's plugin.ts `features`
```

เลขบรรทัดที่อ้างในหน้าเก่า (เช่น `backstageNav.ts:57`, `App.tsx:400`) ชี้ไฟล์ก่อนแยก จึงล้าสมัย หน้าที่อัปเดตรอบนี้ใช้ตำแหน่งใหม่แล้ว หน้าอื่นจะแก้เมื่อถึงคราวต้องแตะ

## 8. Edge Cases

| กรณี | พฤติกรรม |
|---|---|
| clone โดยไม่ใส่ `--recurse-submodules` | `src/plugins/<folder>` ว่าง; host import `bundled.ts` ไม่สำเร็จ |
| commit pointer ก่อน push submodule | clone อื่น checkout submodule ไม่ได้ |
| สอง plugin ประกาศ route หรือ id เดียวกัน | โหมด runtime: ตัวที่สองถูกบันทึกเป็น failed ตอนบูตและตัวแรกยังทำงาน โหมด bundled: การลงทะเบียน throw และ host บูตไม่ขึ้น |
| translation key เดียวกันนิยามทั้งใน core และ plugin | throw ตอน import |
| plugin ต้องใช้ module ของ host ที่ SDK ไม่ export | เพิ่มใน `src/sdk/<sub>.ts` และเพิ่ม minor ของ SDK; การ import ด้วย path ถูก lint และ build zip บล็อก |
| มีใน `features[]` แต่ไม่มีแถว nav | ทำได้ (เช่น `license_ai_credit`, `license_storage_quota` คุมการ์ด ไม่ใช่เมนู) |
| ปิด plugin ขณะผู้ใช้ sign-in อยู่ | เมนูของเขาเปลี่ยนหลัง reload ครั้งถัดไปเท่านั้น |
| production ยังใช้ Reporting ก่อน 1.2.0 หรือ Licensing ก่อน 1.1.0 แล้วอัปโหลด zip ของ Dashboard Templates หรือ Storage Usage ตัวใหม่ก่อน | ทั้งสอง plugin อ้าง `/dashboard-templates` หรือ `/storage-usage` ตัวใหม่จึงถูกปฏิเสธเพราะ route ซ้ำ ต้องอัปโหลด Reporting 1.2.0 / Licensing 1.1.0 **ก่อน** แล้วจึงอัปโหลด plugin ใหม่ (README ของ plugin) |
| ติดตั้ง Reporting 1.2.0 หรือ Licensing 1.1.0 โดยไม่มี plugin ใหม่ | หน้านั้นหายจาก sidebar และ URL ตกไปที่หน้า `NotFound` (catch-all ของ host) จนกว่าจะอัปโหลดและเปิด Dashboard Templates 1.0.0 / Storage Usage 1.0.0 |

## 9. แหล่งอ้างอิง

- `../carmen-backstage/src/plugins/README.md` (ตาราง installed, กฎ, lifecycle), `docs/OVERVIEW.md` (หัวข้อ Plugins, source tree), `docs/runtime-plugins.md`, `docs/plugin-sdk.md`, `docs/plugin-signing-setup.md`, `.gitmodules`
- `../carmen-backstage/src/plugins/{registry,boot,bundled,orderRows,types,translations}.ts`, `src/components/nav/backstageNav.ts` (แถวของ core และ `NAV_GROUP_ORDER`), `src/constants/featureFlags.ts` (`getFeatureCatalog`, `CATALOG_GROUP_ORDER`), `src/sdk/`
- `plugin.ts` ของแต่ละ plugin ใน `../carmen-backstage-plugin-*/` ที่ origin/main (อ่านเมื่อ 2026-12-09; reporting `52aaa4a`, licensing `7a9da65`, dashboard-templates `08ff901` และ storage-usage `d86beec` อ่านใหม่เมื่อ 2026-12-15); pin จาก `git ls-tree origin/main src/plugins/` ที่ carmen-backstage `1da8e493` commit ที่แยก: carmen-backstage `1837f720` (Dashboard Templates), `e16b1c0a` (Storage Usage); reporting `482832c`, licensing PR #2
- ที่เกี่ยวข้อง: [Plugins](/th/backstage/plugins), [Plugins Data Model](/th/backstage/plugins/data-model), [Feature Flags](/th/backstage/feature-flags), [Report Designer](/th/backstage/report-templates/report-designer)
