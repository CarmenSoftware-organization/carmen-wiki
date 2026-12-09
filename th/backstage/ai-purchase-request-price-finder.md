---
title: AI Purchase Request Price Finder (ผู้ให้บริการ AI)
description: แค็ตตาล็อกระดับแพลตฟอร์มของผู้ให้บริการ "Ask AI" (Claude, ChatGPT, Gemini ฯลฯ) พร้อม prompt เริ่มต้นและ link template ที่หน้า Purchase Request ใช้ แก้ไขได้จากหน้ารายการเดียวที่ใช้ dialog
published: true
date: 2026-12-09T12:00:00.000Z
tags: book/backstage, ai-purchase-request-price-finder
editor: markdown
dateCreated: 2026-10-27T00:00:00.000Z
---

# AI Purchase Request Price Finder (ผู้ให้บริการ AI)

> **เปลี่ยนชื่อเมื่อ 2026-12-07** โมดูลนี้เคยชื่อ **AI Providers** (route `/purchase-request-ai-providers` แล้วก่อนหน้านั้น `/ai-providers`) ตอนนี้ plugin ชื่อ **AI Purchase Request Price Finder**: route ใหม่ `/ai-purchase-request-price-finder`, plugin id และ feature key `ai_purchase_request_price_finder`, permission resource `ai_purchase_request_price_finder` (carmen-backstage `92a7cc29`, `f37935cc`; carmen-turborepo-backend `d4b8c1420`) **ข้อความบน UI ไม่เปลี่ยน**: แถวใน sidebar ยังเขียนว่า "Purchase Request" และหัวข้อหน้าเป็น "Purchase Request AI Providers" ส่วน API path `/api-system/ai-providers` และตาราง `tb_ai_provider` ยังใช้ชื่อเดิม ตอนนี้โมดูลนี้เป็น plugin ([Plugins](/th/backstage/plugins/architecture) §3)

โมดูล **AI Purchase Request Price Finder** คือแค็ตตาล็อกที่แพลตฟอร์มเป็นเจ้าของ ซึ่งอยู่เบื้องหลังปุ่ม "Ask AI" บนหน้า Purchase Request แต่ละ row คือผู้ช่วยภายนอกหนึ่งราย (Claude, ChatGPT, Gemini, DeepSeek, Grok, Google Search): ชื่อที่แสดง, ไอคอน, URL ที่ปุ่มเปิด และ **default prompt** ที่ถูกส่งหรือคัดลอกไป แค็ตตาล็อกนี้เคย hard-code อยู่ใน inventory frontend; migration `20261027120000_add_ai_provider` ย้ายมาไว้ใน `tb_ai_provider` และ seed ค่าเริ่มต้นหกรายการ เจ้าหน้าที่แพลตฟอร์มแก้ที่นี่ครั้งเดียวแล้วมีผลกับทุก business unit ขณะที่แต่ละ BU ยังเลือกเปิด/ปิด provider และ override prompt ฝั่งตัวเองได้

> **At a Glance**
> **หน้าจอ:** `AiProviderManagement` (+ `AiProviderEditDialog`) &nbsp;·&nbsp; **Route:** `/ai-purchase-request-price-finder` (`/purchase-request-ai-providers` และ `/ai-providers` เดิม redirect มาที่นี่ ประกาศใน `redirects` ของ manifest `plugin.ts`) &nbsp;·&nbsp; **Nav:** กลุ่ม `navGroup.ai`, `permission: 'ai_purchase_request_price_finder.read'`, `feature: 'ai_purchase_request_price_finder'` (แถว nav ใน `plugin.ts` ของ plugin, order 10) &nbsp;·&nbsp; **Permission key:** `ai_purchase_request_price_finder.read` / `.create` / `.update` / `.delete` &nbsp;·&nbsp; **API:** `/api-system/ai-providers` &nbsp;·&nbsp; **ตาราง:** `tb_ai_provider` &nbsp;·&nbsp; **หน้าย่อย:** 2 &nbsp;·&nbsp; **e2e suite:** มีแค่ smoke แบบอ่านอย่างเดียว (`tests/backstage-pages/backstage-pages-smoke.spec.ts`, §7) ไม่ครอบคลุมการเพิ่ม แก้ไข หรือลบ

## 1. ภาพรวม

หน้ารายการหนึ่งหน้า กับ dialog สร้าง/แก้ไขหนึ่งอัน ไม่มี route สำหรับหน้ารายละเอียดและไม่มีหน้าแก้ไขแยก รายการแสดง provider ทุกตัว**รวมถึงตัวที่ inactive** (gateway เรียก micro-cluster ด้วย `include_inactive: true` เสมอ, `backstage_ai-providers.service.ts` `findAll`) เรียงตาม `sort_order` หน้าจอตั้งใจให้เล็กเพราะแค็ตตาล็อกเล็ก: seed ไว้หกแถว แก้นาน ๆ ครั้ง

มีสองเรื่องที่ทำให้โมดูลนี้ควรถูก document เกินกว่ารูปแบบ CRUD:

- **placeholder `{query}` เป็นตัวกำหนดว่าปุ่มทำงานอย่างไรสำหรับผู้ใช้ปลายทาง** `url_template` ที่มี `{query}` จะเปิด provider พร้อมใส่ prompt ให้เสร็จ; template ที่ไม่มีจะเปิด provider เฉย ๆ แล้วผู้ใช้วาง prompt ที่ถูกคัดลอกไว้ในคลิปบอร์ด คอลัมน์ "Opens" ของรายการบอกว่าเป็นแบบไหน (§3.2)
- **การเปลี่ยนแปลงมีผลทั่วทั้งระบบ** subtitle ของหน้าเขียนว่า "Changes apply to every business unit." การลบ provider จะซ่อนมันทุกที่; ค่าตั้งราย BU ยังเก็บไว้แต่ถูกเพิกเฉย (ข้อความใน dialog ลบ)

## 2. บริบททางธุรกิจ: ใครใช้ตารางนี้

| ผู้ใช้ | Route | ทำอะไร |
|---|---|---|
| เมนู "Ask AI" ของ Purchase Request | `GET /api/:bu_code/ask-ai/providers` (`application/ask-ai/ask-ai.controller.ts:20,35`) | คืน provider ที่ BU นั้นใช้ได้: active และ `bu override enabled ?? default_enabled_for_bu`; prompt = override ของ BU หรือ `default_prompt` (`resolveBuProviders`, `config_ask-ai/ask-ai-resolve.ts`) ไม่มี `@Permission` โดยตั้งใจ เพื่อให้ role ที่มีแค่ `view_department` ยังเห็นเมนู |
| การตั้งค่า Ask AI ของ BU | `GET/PUT /api/config/:bu_code/ask-ai` (`config_ask-ai.controller.ts:42`) | แสดงเฉพาะ provider ที่ **active** พร้อม override ของ BU (`bu_enabled`, `bu_prompt`); การบันทึกเก็บ `{ providers: { <code>: { enabled?, prompt? } } }` ไว้ใต้ key `ask_ai` ของ `tb_application_config` gate ด้วย `system_admin.business_unit` `view`/`update` override ของ provider ที่ inactive จะถูกเก็บไว้ตอนบันทึก ดังนั้นการ re-activate provider จะคืนค่าที่ BU เลือกไว้ |

ข้อความ prompt รองรับ token `{items}` ซึ่งเป็นตำแหน่งที่ตารางรายการสินค้าจะถูกแทรก; ถ้าไม่มี ตารางจะถูกต่อท้ายหลังบรรทัดว่าง (hint ใน dialog `fieldPromptHint`)

## 3. แนวคิดสำคัญ

### 3.1 ฟิลด์ของ provider

ตารางเต็มอยู่ใน [Data Model](/th/backstage/ai-purchase-request-price-finder/data-model) โดยสรุป: `code` (key ที่เปลี่ยนไม่ได้), `label`, ไอคอนแบบเลือกได้ (`icon_key` จากรายการปิด **หรือ** `icon_url` โดย URL ชนะ), `url_template`, `default_prompt`, `is_active`, `default_enabled_for_bu`, `sort_order`

### 3.2 Validation (ฝั่ง server)

บังคับใช้ใน micro-cluster (`ai-provider.validation.ts`) และ dialog สะท้อนเพียงบางส่วน (pattern ของ code, ความยาว prompt, ฟิลด์ที่จำเป็น, sort order เป็นจำนวนเต็ม):

| กฎ | ค่า |
|---|---|
| `code` | `^[a-z0-9][a-z0-9_-]{1,49}$` (2-50 ตัวอักษร); จำเป็นตอนสร้าง, **ไม่รับตอน update** |
| `label` | 1-100 ตัวอักษร |
| `icon_key` | หนึ่งใน `claude`, `chatgpt`, `gemini`, `deepseek`, `grok`, `google` หรือ `null` |
| `icon_url` | `https` เท่านั้น, ห้ามมี username/password, สูงสุด 500 ตัวอักษร |
| `url_template` | `https` เท่านั้น, ห้ามมี credential, สูงสุด 500 ตัวอักษร; `{query}` ใช้ได้ **เฉพาะหลัง `?` หรือ `#` ตัวแรก** |
| `default_prompt` | จำเป็นตอนสร้าง; สูงสุด 4000 ตัวอักษร |
| `is_active`, `default_enabled_for_bu` | boolean |
| `sort_order` | จำนวนเต็ม (dialog บังคับเพิ่มเติมว่า `>= 0`) |

### 3.3 Optimistic locking

`PATCH` ส่ง `doc_version` ไปด้วย การ update ใน micro-cluster ใส่ `doc_version` ไว้ใน `where` ของการเขียน ดังนั้นค่าที่เก่าจะไม่ match แถวใดเลยและตอบ `ALREADY_EXISTS` ("AI provider was modified", แสดงผลเป็น 409) dialog จัดการโดยแสดง toast version-conflict มาตรฐาน ปิดตัวเอง และโหลดรายการใหม่ ถ้าไม่ส่ง `doc_version` การเขียน**จะไม่ถูกป้องกัน** (เช็ก `docVersion != null`, `ai-provider.service.ts`); SPA ส่งเสมอ

## 4. Permissions

Gate เป็นเรื่อง RBAC มาตรฐานของ backstage ไม่มีเงื่อนไขพิเศษเฉพาะโมดูล:

| ที่ไหน | การตรวจสอบ |
|---|---|
| Route + sidebar | `ai_purchase_request_price_finder.read` บวก feature flag `ai_purchase_request_price_finder` (สถานะเริ่มต้น `active` ประกาศใน `features` ของ plugin) flag เดิมชื่อ `ai_providers` จนถึง 2026-12-07; migration backend `20261207120000_rename_ai_provider_permission_to_ai_purchase_request_price_finder` ย้าย key ที่เก็บไว้ในแมป `feature_flags` เพื่อให้ค่าที่ผู้ดูแลตั้งไว้ตามไปด้วย |
| ปุ่ม "Add provider" | `<Can permission="ai_purchase_request_price_finder.create">` |
| Edit / Delete ของแถว | `<Can permission="ai_purchase_request_price_finder.update">` / `ai_purchase_request_price_finder.delete` |
| API อ่าน | `ai_purchase_request_price_finder.read` ผ่าน `BackstagePermissionGuard` |
| API create / update / delete | write key **บวก** `BackstageWidePermissionGuard` ซึ่งปฏิเสธ grant ที่จำกัดใน cluster: ผ่านได้เฉพาะ super-admin หรือ grant ระดับ backstage ทั้งระบบ (`backstage-wide-permission.guard.ts`) |

การตรวจฝั่ง SPA ทั้งหมดส่ง `BACKSTAGE_SCOPED_RECORD` เพราะ record นี้ไม่ได้อยู่ใน cluster ใด

**Role เริ่มต้น** (`seed.backstage-role-permission.data.ts`): Backstage Admin ถือ `ai_purchase_request_price_finder.*`; Support Manager และ Support Staff ถือแค่ `ai_purchase_request_price_finder.read` (เห็นรายการแต่ไม่เห็นปุ่ม); Security Officer ไม่ถือเลยและเจอ `<Forbidden>` ที่ route

## 5. Edge Cases

| กรณี | พฤติกรรม |
|---|---|
| สร้างด้วย `code` ที่ถูกใช้โดย row ที่ยังไม่ถูกลบ | 409 "AI provider code already exists" ส่วน code ของ row ที่ลบแบบ soft ไปแล้วนำกลับมาใช้ได้ (partial unique index `ai_provider_code_live_u`) |
| แก้ code | ฟิลด์ถูก disable ในโหมดแก้ไข; server เพิกเฉย `code` ตอน update |
| Template มี `{query}` ก่อน `?`/`#` | ถูกปฏิเสธ (400) Dialog แสดงแค่ preview แบบ live ไม่ได้ตรวจกฎนี้ จึงได้ error จาก server |
| Prompt เกิน 4000 ตัวอักษร | ปุ่ม Save ถูก disable (ตัวนับเป็นสีแดง); server ก็ปฏิเสธด้วย |
| ตั้งทั้ง `icon_url` และ `icon_key` | แสดง `icon_url`; `icon_key` ยังเก็บไว้ใน row |
| ตั้ง `is_active` เป็น false | provider หายจากเมนูของทุก BU และจากหน้าตั้งค่า BU; override ของ BU ที่เก็บไว้ยังอยู่ |
| Delete | Soft delete (`deleted_at`, `deleted_by_id`); row ไม่แสดงในรายการอีก |
| Deploy backend ก่อน migration เปลี่ยนชื่อ permission หรือ deploy SPA ก่อน backend | SPA ขอ `ai_purchase_request_price_finder.read` ขณะที่แค็ตตาล็อกยังเป็น `ai_provider.read` (หรือกลับกัน) หน้าจึงได้ 403 migration ต้องรันก่อน permission seeder ไม่เช่นนั้น seeder จะสร้างชุดที่สองและทิ้งแถวเก่าเป็น orphan ที่ role ยังผูกอยู่ role ผูก permission ด้วย UUID จึงไม่มี role ไหนเสียสิทธิ์หลังเปลี่ยนชื่อ |
| บุ๊กมาร์กเก่า | `/purchase-request-ai-providers` และ `/ai-providers` redirect ไป route ใหม่ |

## 6. หน้าย่อย

- [Data Model](/th/backstage/ai-purchase-request-price-finder/data-model) - คอลัมน์ของ `tb_ai_provider`, index, row ที่ seed, รูปร่าง override ของ BU
- [UI Screens](/th/backstage/ai-purchase-request-price-finder/ui-screens) - คอลัมน์ของรายการ, ส่วนต่าง ๆ ของ dialog แก้ไข, การยืนยันการลบ, พฤติกรรม responsive

## 7. แหล่งอ้างอิง

- SPA (repo ของ plugin `../carmen-backstage-plugin-ai-purchase-request-price-finder/` mount ที่ `src/plugins/aiPurchaseRequestPriceFinder/`; ก่อน 2026-12-04 ไฟล์เหล่านี้อยู่ใต้ `../carmen-backstage/src/`): `pages/AiProviderManagement.tsx`, `pages/aiProviders/AiProviderEditDialog.tsx`, `services/aiProviderService.ts`, manifest `plugin.ts` (id, route, redirects, nav, feature) type `AiProvider` ยังอยู่ใน host `../carmen-backstage/src/types/index.ts` และ plugin อ่านผ่าน `@carmen/backstage-plugin-sdk/types`
- Gateway: `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/backstage_ai-providers/backstage_ai-providers.controller.ts` (`@Controller('api-system/ai-providers')`, บรรทัด 39)
- Micro-service: `apps/micro-cluster/src/cluster/ai-provider/{ai-provider.service.ts,ai-provider.validation.ts}`
- Schema: `packages/prisma-shared-schema-backstage/prisma/schema.prisma` (`model tb_ai_provider`) และ migration `20261027120000_add_ai_provider`
- ที่เกี่ยวข้อง: [Business Units](/th/backstage/business-units), [Feature Flags](/th/backstage/feature-flags)
- `../carmen-backstage-e2e/tests/backstage-pages/backstage-pages-smoke.spec.ts` (เพิ่มใน carmen-backstage-e2e `b3d56a4`, HEAD `3170834`) — smoke แบบอ่านอย่างเดียวสามเคส (TC-AIP-010001–TC-AIP-010003): หน้า render หัวข้อ "Purchase Request AI Providers", sidebar มีลิงก์ไปยัง route และ label ของ provider จาก `GET /api-system/ai-providers` (10 ตัวแรก) แสดงอยู่ครบ guard แบบอ่านอย่างเดียวยกเลิกการเขียนทุกครั้ง จึงไม่มีการกดปุ่มที่ทำงานจริง
  **ล้าสมัยตั้งแต่เปลี่ยนชื่อ (ตรวจ 2026-12-09):** spec ยังใช้ route `/purchase-request-ai-providers` และ assertion ของ sidebar `a[href="/purchase-request-ai-providers"]` แต่ลิงก์ใน sidebar ตอนนี้ชี้ไป `/ai-purchase-request-price-finder` เคสหัวข้อและข้อมูลยังผ่านเพราะ redirect ส่วนเคส sidebar จะไม่ผ่าน repo e2e ไม่ได้แก้จาก wiki
