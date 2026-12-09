---
title: Plugins — Data Model (โมเดลข้อมูล)
description: tb_backstage_plugin, รูปแบบ zip ของ plugin ที่เซ็นแล้วและ plugin.json, กฎตรวจลายเซ็น และ REST endpoint /api-system/plugins ที่อยู่เบื้องหลังหน้า Plugins
published: true
date: 2026-12-09T12:00:00.000Z
tags: book/backstage, plugins, data-model
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# Plugins — Data Model (โมเดลข้อมูล)

> **At a Glance**
> **ตาราง:** `tb_backstage_plugin` (backstage schema, migration `20261207100000_add_backstage_plugin`) &nbsp;·&nbsp; **ไฟล์:** เก็บใน micro-file (โฟลเดอร์ `plugins`) แถวเก็บแผนที่ path → token &nbsp;·&nbsp; **Env:** `BACKSTAGE_PLUGIN_PUBLIC_KEYS` (JSON `keyId` → PEM; ค่าเริ่มต้น `{}` = ไม่ติดตั้งอะไรได้เลย) &nbsp;·&nbsp; **ลายเซ็น:** Ed25519, key id `carmen-2026` &nbsp;·&nbsp; **API base:** `/api-system/plugins` &nbsp;·&nbsp; **หน้าหลัก:** [Plugins](/th/backstage/plugins)

## 1. ภาพรวม

runtime plugin คือ zip gateway ตรวจสอบ เขียนแต่ละไฟล์ลง micro-file และ micro-cluster เก็บหนึ่งแถวต่อ plugin id ใน `tb_backstage_plugin` ตอนบูต host อ่านรายการแถวที่ **active** แล้ว import ไฟล์ entry จาก gateway

## 2. `tb_backstage_plugin`

| คอลัมน์ | ชนิด | หมายเหตุ |
|---|---|---|
| `id` | UUID PK | id ของแถว (ไม่ใช่ plugin id) |
| `plugin_id` | `VARCHAR(100)` | id สตริงจาก `plugin.json` / `plugin.ts` (snake_case) เช่น `ai_purchase_request_price_finder` ใช้ในทุก API path |
| `name` | `VARCHAR(200)` | ชื่อที่แสดง |
| `slug` | `VARCHAR(100)` | เช่น `ai-purchase-request-price-finder`; ตรงกับส่วนท้ายชื่อ repo |
| `version` | `VARCHAR(32)` | `x.y.z` เคร่งครัด เทียบเป็นตัวเลข |
| `status` | enum `active` / `inactive` | **ค่าเริ่มต้น `inactive`**: ติดตั้งครั้งแรกจะไม่ขึ้นใช้งานเอง |
| `manifest` | JSONB | `plugin.json` ที่ตรวจแล้ว |
| `files` | JSONB | แมป `path` → `{ file_token, sha256, size, content_type }` |
| `size_bytes` | int | ขนาดรวม |
| `doc_version` | int, ค่าเริ่มต้น 0 | optimistic lock; เพิ่มเมื่ออัปเกรด |
| Audit | `created_*`, `updated_*`, `deleted_*` | soft delete |

Index: unique `(plugin_id, deleted_at)`, partial unique `plugin_id WHERE deleted_at IS NULL` (index ผสมอย่างเดียวกัน NULL ซ้ำไม่ได้) และ `status`

กฎการเขียน (micro-cluster `plugin.service.ts`):

| การทำงาน | กฎ |
|---|---|
| ติดตั้ง, `plugin_id` ใหม่ | insert ด้วย `status = 'inactive'` |
| ติดตั้ง, id เดิม | version ใหม่ต้อง **สูงกว่าอย่างเคร่งครัด**; เท่ากันหรือต่ำกว่าตอบ `ALREADY_EXISTS` (409) คงสถานะเดิม `doc_version` อยู่ใน `where` สองการอัปเกรดพร้อมกันจึงชนะไม่ได้ทั้งคู่ ("Plugin was modified, retry") |
| เปลี่ยนสถานะ | `{ status: 'active' | 'inactive', doc_version? }`; ค่าผิดตอบ 400; `doc_version` ล้าสมัยตอบ 409; id ไม่พบ 404 |
| ลบ | ได้เฉพาะเมื่อ `inactive` (status อยู่ใน `where` ของการลบด้วย การเปิดใช้งานพร้อมกันจึงถูกลบไม่ได้); ไม่เช่นนั้น 409 "Deactivate the plugin before deleting it" |

## 3. REST API (`/api-system/plugins`)

| Method | Path | Guard | วัตถุประสงค์ |
|---|---|---|---|
| `GET` | `/active` | `AppIdGuard('plugin.findActive')`, สาธารณะ | รายการตอนบูต: `id, version, base_url, entry, css[], requires` ของ plugin ที่ active |
| `GET` | `/files/:id/:version/*path` | ไม่มี (สาธารณะ) | stream ไฟล์หนึ่งไฟล์ `Content-Type` ตามนามสกุล `Cache-Control: public, max-age=31536000, immutable` และมี cache ไบต์ในหน่วยความจำ |
| `GET` | `/` | Keycloak + `plugin.findAll` + super admin | plugin ที่ติดตั้งทั้งหมดพร้อมสถานะและ audit |
| `POST` | `/` | Keycloak + `plugin.install` + super admin | multipart ฟิลด์ `file` หนึ่งไฟล์ สูงสุด 20 MB 400 เมื่อตรวจไม่ผ่าน, 409 เมื่อ version เท่ากันหรือต่ำกว่า |
| `PATCH` | `/:id/status` | Keycloak + `plugin.updateStatus` + super admin | เปิด / ปิด |
| `DELETE` | `/:id` | Keycloak + `plugin.delete` + super admin | ลบแถวและไฟล์; 404 / 409 ตามข้างบน |

สอง route สาธารณะมีเพราะ `import()` ของเบราว์เซอร์ส่ง header `Authorization` ไม่ได้ ไฟล์ immutable ต่อ `(id, version)`: build ใหม่ใต้ version เดิมจะไม่มีวันถึงเบราว์เซอร์ จึงต้องเพิ่ม version ทุกครั้ง

## 4. รูปแบบแพ็กเกจ

```
carmen-backstage-plugin-<slug>-<version>.zip
  plugin.json     manifest + SHA-256 of every other file + signature
  plugin.js       entry: exports `plugin` (BackstagePlugin) and `i18n` ({ en, th })
  chunks/*.js     lazy page chunks
  assets/*.css    optional, injected as <link> by the loader
```

ฟิลด์ใน `plugin.json`: `id` (snake_case), `slug`, `name` (สูงสุด 200), `version` (`x.y.z`), `entry`, `css[]`, `requires { host, shared[], sdk? }`, `files { path: "sha256-…" }`, `signature { alg: "Ed25519", keyId, value }`

`requires` คือสัญญาความเข้ากันได้: `host` เป็นช่วง semver เทียบกับเวอร์ชัน host, `sdk` เทียบกับ `SDK_VERSION` และ `shared` ระบุ id ของ module ใน host ที่ plugin ดึงจาก `globalThis.__carmen` (`sdk/<sub>`, `npm/<package>`, `core/<path>` แบบ legacy) loader จะปฏิเสธเมื่อข้อใดข้อหนึ่งไม่ผ่าน และเมื่อ entry ไม่ export `plugin` หรือ export `id` ต่างจากรายการ

## 5. gateway ตรวจอะไรตอนอัปโหลด

| การตรวจ | ข้อความเมื่อล้มเหลว (400) |
|---|---|
| มี `plugin.json`, เป็น JSON ที่ถูกต้อง, เป็น object, มี key ที่จำเป็น | `plugin.json is missing` / `is not valid JSON` / ``\`<key>\` is required`` |
| `id` เป็น snake_case, `slug` ถูกต้อง, `name` ≤ 200, `version` เป็น `x.y.z`, `files` และ `requires` รูปแบบถูก | ``plugin.json: `id` must be snake_case`` และข้อความทำนองเดียวกัน |
| มีลายเซ็น, `keyId` อยู่ใน `BACKSTAGE_PLUGIN_PUBLIC_KEYS`, Ed25519 เหนือ canonical JSON ของ `plugin.json` ที่ไม่รวม `signature` (key เรียงลำดับ) | `package is not signed` / `unknown signing key "<id>"` / `signature does not match` |
| ไม่มีชื่อซ้ำ, ทุก path ปลอดภัย | `duplicate file in zip` / `unsafe path: <name>` |
| รายการไฟล์ใน zip ตรงกับ `files` เป๊ะ, SHA-256 ทุกไฟล์ตรง | ``zip contents do not match plugin.json `files` (…)`` / `hash mismatch: <file>` |
| entry และไฟล์ `css` ทุกไฟล์อยู่ในแพ็กเกจ | `entry file is not in the package` / `css file is not in the package: <file>` |
| ขีดจำกัดของ zip | สูงสุด 1000 entry, 20 MB ต่อ entry, 50 MB รวมเมื่อแตกไฟล์ |

เพราะ `files` เก็บ hash ของทุกไฟล์ที่เหลือและลายเซ็นครอบ `plugin.json` ลายเซ็นจึงครอบทั้งแพ็กเกจ

## 6. คีย์ลายเซ็น

| บทบาท | ต้องมี |
|---|---|
| เครื่องที่ pack (`bun run plugin:pack`) | **private** key จาก `CARMEN_PLUGIN_SIGNING_KEY` (PEM) หรือ `~/.carmen/plugin-signing-key.pem`; ไม่เก็บใน repo |
| server ที่ติดตั้ง | เฉพาะ **public** key ใน `BACKSTAGE_PLUGIN_PUBLIC_KEYS` (`.env` ของ gateway, Secret Manager หรือตัวแปรของ Cloud Run ใน production) |
| การหมุนคีย์ | เพิ่ม `keyId` ใหม่ลงแมปก่อนเลิกใช้ตัวเก่า |

key id ปัจจุบันคือ `carmen-2026` server ใหม่ต้องรัน migration ของ backstage ด้วย: `20261207100000_add_backstage_plugin` (ตารางนี้) และ `20261207120000_rename_ai_provider_permission_to_ai_purchase_request_price_finder` (ดู [AI Purchase Request Price Finder](/th/backstage/ai-purchase-request-price-finder))

## 7. Edge Cases

| กรณี | พฤติกรรม |
|---|---|
| สองแอดมินอัปเกรด plugin เดียวกันพร้อมกัน | คนหนึ่งชนะ อีกคนได้ "Plugin was modified, retry" (409) |
| เก็บไฟล์แล้วแต่เขียนแถวไม่สำเร็จ | gateway ลบไฟล์ที่เพิ่งเก็บ การอัปเกรดลบไฟล์ของเวอร์ชันที่ถูกแทน การลบ plugin ลบทั้งแถวและไฟล์ |
| zip เซ็นด้วย key ที่ server ไม่รู้จัก | `unknown signing key` ทั้งที่ลายเซ็นถูกต้องที่อื่น |
| เบราว์เซอร์ cache เวอร์ชันเก่า | ไม่เกิดกับเวอร์ชันใหม่: ไฟล์เสิร์ฟใต้ `/files/<id>/<version>/…` เวอร์ชันใหม่คือ URL ใหม่ |
| เปลี่ยน plugin id ระหว่าง release (เหมือน AI plugin) | ถือเป็น plugin **ใหม่**: แถวที่สอง ติดตั้งเป็น inactive ให้ปิดตัวเก่าแล้วลบ |

## 8. แหล่งอ้างอิง

- Gateway: `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/backstage_plugins/{backstage_plugins.controller.ts,backstage_plugins.service.ts,plugin-file-cache.ts,plugin-content-type.ts}` และ `package/{verify-plugin-package.ts,plugin-zip.ts,plugin-canonical-json.ts,plugin-manifest.types.ts}`; env schema `apps/backend-gateway/src/libs/config.env.ts`
- Micro-service: `apps/micro-cluster/src/cluster/plugin/{plugin.service.ts,plugin.version.ts,plugin.types.ts}`
- Schema: `packages/prisma-shared-schema-backstage/prisma/migrations/20261207100000_add_backstage_plugin/migration.sql`
- Host: `../carmen-backstage/src/services/pluginService.ts`, `src/plugins/runtime/loader.ts`, `scripts/plugins/{build-plugin,pack-plugin,serve-local}.ts`, `docs/runtime-plugins.md`, `docs/plugin-signing-setup.md`
- ที่เกี่ยวข้อง: [Plugins](/th/backstage/plugins), [Plugin Architecture](/th/backstage/plugins/architecture), [Applications](/th/backstage/applications) (api_name `plugin.*`)
