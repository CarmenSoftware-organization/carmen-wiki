---
title: Plugins (ปลั๊กอิน)
description: หน้า Plugins สำหรับ super admin (/backstage/plugins) — อัปโหลด plugin .zip ที่เซ็นแล้ว เปิดหรือปิดทั้ง plugin และลบ — พร้อมโครงสร้าง host + plugin ที่อยู่เบื้องหลัง
published: true
date: 2026-12-15T12:00:00.000Z
tags: book/backstage, plugins
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# Plugins (ปลั๊กอิน)

โมดูล **Plugins** คือหน้าเดียว `PluginManagement` ที่ `/backstage/plugins` ซึ่ง super admin ใช้ติดตั้ง สลับสถานะ และลบแพ็กเกจฟีเจอร์ที่ประกอบเป็น Backstage ตั้งแต่ 2026-12-04 Backstage ถูกแยกเป็น **host** ขนาดเล็ก (shell, auth, guard, design system, i18n) กับ **plugin 15 ตัว** (13 ตัวจนถึง 2026-12-09 ซึ่งแยก Dashboard Templates และ Storage Usage ออกมา) แต่ละตัวมี repo ของตัวเองและ mount เป็น git submodule ใน production plugin ไม่ได้ถูก compile รวมกับ host แต่เป็นไฟล์ `.zip` ที่เซ็นแล้ว อัปโหลดที่หน้านี้และโหลดในเบราว์เซอร์ตอนบูต คล้ายกับ plugin ของ WordPress

> **At a Glance**
> **Component:** `PluginManagement` &nbsp;·&nbsp; **Route:** `/backstage/plugins` &nbsp;·&nbsp; **Nav:** กลุ่ม `navGroup.backstage`, label `nav.plugins` ("Plugins"), `superAdminOnly`, order 75 (ต่อจาก Feature Flags), **ไม่มี key `feature` และไม่มี permission key** &nbsp;·&nbsp; **Gate:** `<PrivateRoute requireSuperAdmin>` ใน `App.tsx` ของ host; API ใช้ `BackstageSuperAdminGuard` &nbsp;·&nbsp; **API:** `/api-system/plugins` &nbsp;·&nbsp; **ตาราง:** `tb_backstage_plugin` &nbsp;·&nbsp; **เป็นของ core ไม่ใช่ plugin:** เพราะเป็นทางเดียวที่จะเปิด plugin กลับ &nbsp;·&nbsp; **หน้าย่อย:** 2 &nbsp;·&nbsp; **ที่มา:** carmen-backstage `435378fe` (หน้า), `56a789cf` (loader), carmen-turborepo-backend `90964dfdf` (API)

## 1. ภาพรวม

| ด้าน | พฤติกรรม |
|---|---|
| plugin คืออะไร | โฟลเดอร์ `src/plugins/<folder>/` ที่มี manifest `plugin.ts` (routes, redirects, แถว nav, feature flags) พร้อม `pages/`, `components/`, `services/` และ `i18n/` ของตัวเอง รายละเอียดโครงสร้าง: [Plugin Architecture](/th/backstage/plugins/architecture) |
| สองโหมด | `bundled` (dev, test, typecheck): host compile submodule รวมเข้าไป `runtime` (production, `REACT_APP_PLUGIN_MODE=runtime`): host ดึงรายการ active แล้ว import `plugin.js` ของแต่ละตัวตอนบูต |
| หน้านี้ | แสดง plugin ที่ติดตั้ง, อัปโหลด zip, เปิด/ปิด plugin, ลบ plugin ที่ปิดอยู่ |
| มีผลเมื่อใด | หลัง **reload**: registry ถูกปิดรับหลังบูตเสร็จ route, แถว sidebar และคำแปลจึงคงที่ระหว่างใช้งาน ทุกการเปลี่ยนแปลงจะมี toast พร้อมปุ่ม **Reload now** |
| ต่างจาก Feature Flags | Plugins สลับ **ทั้ง plugin** ส่วน [Feature Flags](/th/backstage/feature-flags) สลับ **ทีละฟีเจอร์** ภายใน plugin (`active` / `inactive` / `hide`) ทั้งสองหน้าเป็นของ core และไม่มี gate จึงไม่มีหน้าไหนซ่อนตัวเองได้ |

## 2. หน้าจอ

Header: ชื่อ "Plugins", subtitle "Install, turn on and remove Backstage features packaged as signed plugins. Changes apply after a reload." และปุ่ม **Upload plugin** หนึ่งปุ่ม (file input ที่ซ่อนอยู่ รับ `.zip`) ใต้ลงมามี hint: "A signed .zip made by `bun run plugin:pack`. Uploading a newer version of an installed plugin upgrades it."

| องค์ประกอบ | แสดงเมื่อ | รายละเอียด |
|---|---|---|
| กล่องข้อความ info | build เป็นโหมด `bundled` | "This build compiles its plugins in (bundled mode), so it does not load uploaded plugins. Uploads here take effect on runtime builds." รายการและปุ่มยังทำงานกับ API ได้ |
| การ์ด failure | มี plugin ที่โหลดไม่สำเร็จ **ใน session นี้** | "Plugins that failed to load in this session" หนึ่งบรรทัดต่อหนึ่งความล้มเหลว `id@version — reason` ส่วนที่เหลือของ Backstage ยังบูตได้ สาเหตุ: ช่วงเวอร์ชัน host หรือ SDK ไม่ตรง, ขาด shared module, id หรือ route ซ้ำ, import ไม่สำเร็จ หรือดึงรายการไม่สำเร็จ (`id: *`) |
| แถว plugin | เสมอ (skeleton ระหว่างโหลด; ว่าง = "No plugins installed yet") | เรียงตามชื่อ แต่ละแถว: ชื่อ, `id` แบบ mono, badge `v<version>`, badge **Active / Inactive** และในโหมด runtime ถ้า plugin active จะมี badge การโหลด: **Loaded** (session นี้โหลดเวอร์ชันเดียวกัน), **Not loaded yet** (active แต่ session นี้โหลดเวอร์ชันอื่นหรือยังไม่โหลด: ให้ reload) หรือ **Failed to load** บรรทัดที่สอง: "Needs host `<range>`", "`N` host modules" และถ้ามี "Updated `<time>`" กับชื่อผู้แก้ |
| ปุ่มต่อแถว | เสมอ | **Turn on** (inactive) หรือ **Turn off** (active, มี confirm) และ **Delete** (disable พร้อม tooltip "Turn the plugin off before deleting it" ขณะ active; confirm "Removes the plugin and its files … Data it saved through the API stays.") |
| Debug sheet | `DevDebugSheet` | แท็บ: installed (API), loaded (this session), failures, mode |

กฎที่หน้านี้บังคับ:

- อัปโหลดไฟล์ที่ชื่อไม่ลงท้าย `.zip` จะถูกปฏิเสธ ("Choose a .zip file") ก่อนส่ง request
- id ใหม่ติดตั้งเป็น **inactive** ("`<name> <version>` installed — turn it on to load it") id เดิมจะ **อัปเกรด** และคงสถานะไว้ ถ้า plugin ที่อัปเกรดเป็น active toast จะมี action reload
- เปิด/ปิดส่ง `doc_version`; ถ้าชนจะเห็น toast version-conflict ที่ใช้ร่วมกันและรายการโหลดใหม่
- รายการโหลดใหม่ทุกครั้งหลังกดปุ่ม ไม่ว่าสำเร็จหรือไม่

## 3. Permissions และการ gate

| ที่ไหน | การตรวจ |
|---|---|
| Route + sidebar | `requireSuperAdmin` (`PrivateRoute`) / แถว nav `superAdminOnly` หน้านี้ไม่มี RBAC permission key |
| `GET /api-system/plugins/active` | `AppIdGuard('plugin.findActive')` อย่างเดียว **เปิดสาธารณะ** (ไม่ต้อง login): `import()` ส่ง header `Authorization` ไม่ได้ และ host ต้องใช้รายการก่อน sign-in |
| `GET /api-system/plugins/files/:id/:version/*path` | **เปิดสาธารณะเต็มที่** cache แบบ immutable เสิร์ฟเฉพาะโค้ดที่เซ็นแล้ว ไม่มีข้อมูล |
| `GET`, `POST`, `PATCH :id/status`, `DELETE :id` | `KeycloakGuard` + `AppIdGuard('plugin.<action>')` + `BackstageSuperAdminGuard` |

api_name `plugin.*` (`findActive`, `findAll`, `install`, `updateStatus`, `delete`) ปรากฏในแค็ตตาล็อก API ของ [Applications](/th/backstage/applications) application ที่ต้องเรียกต้องได้รับสิทธิ์เหล่านี้อย่างชัดเจน

## 4. Edge Cases

| กรณี | พฤติกรรม |
|---|---|
| อัปโหลด version เท่ากันหรือต่ำกว่าที่ติดตั้งแล้ว | 409 "Version X of \"id\" is already installed; bump the version" (เท่ากัน) หรือ "Version X is lower than the installed Y; upload a higher version" ไฟล์ถูก cache ตลอดไปต่อเวอร์ชัน ทุก release จึงต้องเพิ่ม `version` ใน `plugin.ts` |
| อัปโหลด zip ที่ไม่ได้เซ็น, ลายเซ็นผิด, `keyId` ไม่รู้จัก, hash ไม่ตรง, ไฟล์เกินหรือขาด, path ไม่ปลอดภัย, `plugin.json` ผิด | 400 พร้อมปัญหาแรกที่พบ (เช่น `package is not signed`, `signature does not match`, `hash mismatch: <file>`) `BACKSTAGE_PLUGIN_PUBLIC_KEYS` ค่าเริ่มต้นคือ `{}` server ที่ไม่ตั้ง key จึงปฏิเสธทุก zip |
| zip เกิน 20 MB, เกิน 1000 entry, entry เดียวเกิน 20 MB หรือแตกแล้วเกิน 50 MB | ถูกปฏิเสธ (ขีดจำกัดอัปโหลดและกัน zip-bomb ใน gateway) |
| ลบ plugin ที่ active | ปุ่มถูก disable; API ตอบ 409 "Deactivate the plugin before deleting it" ด้วย |
| ปิด plugin | route, แถว nav และ feature flag ของมันหายไปสำหรับทุกคนหลัง reload ครั้งถัดไป ข้อมูลที่มันบันทึกไว้ยังอยู่ |
| plugin build สำหรับ host หรือ SDK คนละช่วง | boot ปฏิเสธและแถวแสดงในการ์ด failure (incompatible); host ไม่ crash |
| ไฟล์ core ที่ plugin เคยใช้ถูกเปลี่ยนชื่อ (เฉพาะ plugin แบบ legacy) | plugin โหลดไม่ขึ้นตอนบูตและถูกข้าม plugin ที่ใช้ SDK ปลอดภัย: มีเพียง export ของ SDK ที่เป็นสัญญา |
| ดึงรายการจาก backend ไม่ได้ตอนบูต | บันทึก failure `*` หนึ่งรายการ และ host บูตโดย **ไม่มีเมนูของ plugin** จนกว่ารายการจะโหลดได้ |
| สลับ DEV จาก `bundled` เป็น `runtime` (`DEV_PLUGIN_MODE`) ก่อนอัปโหลดและเปิดครบทุก plugin | DEV บูตโดยไม่มีเมนู plugin ต้องอัปโหลดและเปิดครบ 15 ตัวก่อน |
| แถว plugin ที่ active ในโหมด `bundled` | ไม่มี badge การโหลด (badge นี้มีเฉพาะ runtime) |

## 5. หน้าย่อย

- [Plugin Architecture](/th/backstage/plugins/architecture) — host กับ plugin, plugin ไหนถือโมดูลไหนของวิกินี้, manifest, SDK, ขั้นตอน submodule, ซอร์สของแต่ละโมดูลย้ายไปไหน
- [Plugins Data Model](/th/backstage/plugins/data-model) — `tb_backstage_plugin`, รูปแบบแพ็กเกจและลายเซ็น, REST API, กฎการตรวจสอบ

## 6. แหล่งอ้างอิง

- Host: `../carmen-backstage/src/pages/PluginManagement.tsx`, `src/services/pluginService.ts`, `src/plugins/{registry,boot,types}.ts`, `src/plugins/runtime/{loader,shared}.ts`, `src/i18n/en.ts` (`pages.plugins.*`)
- เอกสาร: `../carmen-backstage/docs/runtime-plugins.md`, `docs/plugin-sdk.md`, `docs/plugin-signing-setup.md`, `src/plugins/README.md`, `docs/OVERVIEW.md` (หัวข้อ Plugins)
- Backend: `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/backstage_plugins/` (controller, service, `package/verify-plugin-package.ts`, `package/plugin-zip.ts`), `apps/micro-cluster/src/cluster/plugin/`, migration `20261207100000_add_backstage_plugin`
- ตรวจกับ carmen-backstage `7b1605d9` และ carmen-turborepo-backend `6979c2c4b` (2026-12-09) ยังไม่ได้ทดลองบน server จริง: ไม่ได้ถ่าย screenshot Backstage หรืออัปโหลด runtime plugin สำหรับหน้านี้
- ที่เกี่ยวข้อง: [Feature Flags](/th/backstage/feature-flags), [Applications](/th/backstage/applications), [Backstage Roles](/th/backstage/rbac)
