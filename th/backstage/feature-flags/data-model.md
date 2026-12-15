---
title: แฟล็กฟีเจอร์ — โมเดลข้อมูล (Data Model)
description: FEATURE_CATALOG ฝั่ง frontend (35 รายการที่ gate ได้), แถว feature_flags ใน tb_backstage_config ที่ใช้ร่วมกัน และคู่ REST เฉพาะทาง (PUT เท่านั้น ไม่มี PATCH) ที่อ่านและเขียนมัน
published: true
date: 2026-12-15T12:00:00.000Z
tags: book/backstage, feature-flags, data-model
editor: markdown
dateCreated: '2026-09-05T18:14:07.000Z'
---

# แฟล็กฟีเจอร์ — โมเดลข้อมูล (Data Model)

> **At a Glance**
> **ที่เก็บข้อมูล:** หนึ่งแถวของตาราง `tb_backstage_config` ที่ใช้ร่วมกัน `key = 'feature_flags'` — ตัว entity เองบันทึกไว้แบบเต็มที่[Backstage Config](/th/backstage/backstage-config/data-model) §2 หน้านี้ครอบคลุมเฉพาะส่วนที่เจาะจงกับคีย์นี้ &nbsp;·&nbsp; **รูปร่าง:** `Record<string, 'active' | 'inactive' | 'hide'>` แบบฟรีฟอร์ม (`FeatureFlagsConfigSchema` เป็น Zod `record` ไม่ใช่ object) — คีย์เดียวใน registry ที่ไม่มีรายชื่อฟิลด์ตายตัว และนั่นคือเหตุผลว่าทำไมมันเป็นคีย์เดียวที่ `PATCH` ไม่ได้เลย (§4) &nbsp;·&nbsp; **แหล่งความจริงว่า *มีอะไรบ้าง*:** `FEATURE_CATALOG` ฝั่ง frontend (`src/constants/featureFlags.ts`) 35 รายการ — backend เก็บแค่สถานะ ไม่เคยตรวจชื่อคีย์กับแค็ตตาล็อกใดเลย &nbsp;·&nbsp; **เข้าถึงได้ผ่านคู่ของตัวเองเท่านั้น:** `GET`/`PUT /api-system/backstage/feature-flags` ไม่ใช่ผ่าน `/api-system/backstage/configs` ทั่วไป (§4)

> **Source of truth:** แค็ตตาล็อกฝั่ง frontend ที่นิยามว่ามีอะไร gate ได้บ้าง และ schema/controller ฝั่ง backend ที่เก็บและให้บริการมัน อ่านสิ่งเหล่านี้ก่อนเสมอเมื่อเขียนหรืออัปเดตหน้านี้:
> - `../carmen-backstage/src/constants/featureFlags.ts`
> - `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/backstage-config/backstage-config.schema.ts`
> - `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/feature_flags/feature_flags.controller.ts`
>
> ยืนยันกับ `carmen-turborepo-backend` HEAD `937cf5ac4` (2026-09-06) และ `carmen-backstage` HEAD `157a65e` (2026-09-04) แค็ตตาล็อก (§3) และค่าเริ่มต้นตอน fallback (§5, §6) ตรวจซ้ำกับ `carmen-backstage` `d0ee59d1` และ `carmen-turborepo-backend` `0439c1646` (2026-12-02)

## 1. ภาพรวม

คีย์นี้มีสองสิ่งรองรับอยู่ เป็นของคนละฝั่งของ stack **รูปร่าง** ของค่าที่ใช้ได้ — แมปจากคีย์สตริงไปยังหนึ่งในสามสถานะ — นิยามไว้ที่เดียว ใน `FeatureFlagsConfigSchema` ฝั่ง backend (§2) และถูกบังคับใช้ในทุกการเขียน **สมาชิก** ของแมปนั้น — คีย์ไหนมีความหมายจริงกับ UI — นิยามไว้ที่เดียว ใน `FEATURE_CATALOG` ฝั่ง frontend (§3) และ backend ไม่เคยตรวจสอบเลย doc-comment ของ schema เองระบุ trade-off นี้ตรง ๆ ว่า "a deliberately free-form map: the feature list lives in the frontend, so adding one is not a backend deploy. The trade-off is that no key-name validation can happen here" (`backstage-config.schema.ts`, คอมเมนต์เหนือ `FeatureFlagsConfigSchema`) คีย์ที่ backend ไม่เคยรู้จักกับคีย์ที่แค็ตตาล็อกฝั่ง frontend เอาออกไปแล้ว หน้าตาเหมือนกันเป๊ะสำหรับ backend — ทั้งคู่เป็นแค่ entry ใน JSON object — ซึ่งเป็นเงื่อนไขเดียวกับที่ UI คีย์กำพร้าในหน้า landing (§5) มีไว้เพื่อแสดงให้คนเห็น

## 2. Entity: แถว `feature_flags` บน `tb_backstage_config`

ตัว `tb_backstage_config` เอง — ทุกคอลัมน์, unique index บน `key`+`deleted_at` ที่ไม่บังคับใช้จริง, และการแข่งกันของแถวซ้ำที่ยังไม่ถูกลบซึ่ง index นั้นไม่กัน — บันทึกไว้แบบเต็มที่[Backstage Config — Data Model](/th/backstage/backstage-config/data-model) §2 ด้านล่างนี้ไม่พูดซ้ำ สิ่งที่เจาะจงกับคีย์นี้:

- **`key = 'feature_flags'`** หนึ่งแถวที่ยังไม่ถูกลบ (หรือศูนย์แถว ก่อนการ save ครั้งแรก)
- **`value`** คือตัวแมปเอง — `Record<string, 'active' | 'inactive' | 'hide'>` — ไม่ใช่ object รูปร่างตายตัวแบบที่ registry key อื่นทุกตัวเป็น (`invitation`, `license` ฯลฯ ทุกตัวมีรายชื่อฟิลด์ที่กำหนดไว้ ตัวนี้ไม่มี)
- **default ของ registry คือ `{}`** (`backstage-config.schema.ts`, entry `feature_flags`, `default: {}`) — แมปว่างเปล่า ไม่ใช่แมปที่เติมทุกคีย์ในแค็ตตาล็อกเป็น `active` ไว้ล่วงหน้า deployment ที่ไม่เคย save เลยจึง**ไม่มีแถวเลย** และทุก consumer จะ fallback ไปใช้ default ในโค้ดของตัวเอง (§5) แทนที่จะอ่านอะไรจากตารางนี้เลย
- **สัญญาการตั้งชื่อร่วมกันของสองโปรเซส** คอมเมนต์เหนือ controller เฉพาะทางระบุว่าแถวนี้คือ "the same row `BACKSTAGE_CONFIG_REGISTRY` of micro-cluster calls `feature_flags`. Two processes, one row" (`feature_flags.controller.ts:29-31`) — ค่าคงที่ `FEATURE_FLAGS_KEY = 'feature_flags'` ใน backend-gateway กับคีย์ registry ชื่อเดียวกันใน micro-cluster เป็น string literal อิสระสองตัวในสอง service ที่ต้องคอยรักษาให้ตรงกันด้วยมือ ไม่มีอะไรบังคับให้มันตรงกันนอกจากคอมเมนต์นี้

## 3. `FEATURE_CATALOG` — ทุกคีย์ แบบเต็ม

**ตอนนี้อยู่ที่ไหน (2026-12-09):** หลังแยก plugin (carmen-backstage `3b8128b2`, 2026-12-04) `src/constants/featureFlags.ts` ไม่เก็บอาร์เรย์นี้แล้ว `CORE_FEATURE_CATALOG` ในไฟล์ว่างเปล่า และ `getFeatureCatalog()` คืนแถว `features` ของทุก plugin ที่ติดตั้ง เรียงตามกลุ่ม (`CATALOG_GROUP_ORDER`) แล้วตาม `order` แต่ละ plugin ประกาศ key ของตัวเองใน `plugin.ts` (ตารางจับคู่อยู่ที่ [Plugin Architecture](/th/backstage/plugins/architecture) §2) ชุด key ไม่เปลี่ยนจากการแยก: รวม manifest 13 ตัว ณ carmen-backstage `7b1605d9` ยังได้ 35 key; การเปลี่ยนชื่อมีอย่างเดียวคือ `ai_providers` → `ai_purchase_request_price_finder` (แถว 19) (2026-12-15) ณ carmen-backstage `1da8e493` มี manifest 15 ตัวและยังได้ 35 key เท่าเดิม: `dashboard_templates` (แถว 16) ย้ายไปประกาศใน plugin Dashboard Templates แทน Reporting ส่วน plugin Storage Usage ตัวใหม่ไม่ประกาศ feature ใดเลย ย่อหน้าถัดไปอธิบายการนับ ณ 2026-12-02 ซึ่งเขียนตอนที่อาร์เรย์ยังอยู่ไฟล์เดียว

นิยามไว้ที่เดียว `../carmen-backstage/src/constants/featureFlags.ts` (`FEATURE_CATALOG`) มี 35 รายการ ณ `carmen-backstage` `d0ee59d1` (2026-12-02) นับจากอาร์เรย์จริงและตรวจไขว้กับทุกค่า `feature:` ใน `backstageNav.ts` (29 คีย์ไม่ซ้ำ; `sql_workbench` ใช้สองแถวคือ SQL Workbench และ DB Objects) และ `clusterAdminNav.ts` (4 คีย์) ไม่มีไฟล์ nav ไหนอ้างคีย์ที่แค็ตตาล็อกไม่นิยาม แต่ด้านกลับไม่จริงแล้ว: **`license_ai_credit` และ `license_storage_quota` ไม่ได้คุมแถวเมนูใดเลย** หน้าต่าง ๆ อ่านค่าผ่าน `useFeature()` เพื่อซ่อนการ์ด แท็บ คอลัมน์ และฟิลด์ มีคีย์เพิ่มเจ็ดตัวจากที่นับไว้ 28 ตัวเมื่อ 2026-10-27: `tenant_seeds`, `dashboard_templates` และ `ai_providers` (มีในโค้ดแล้วตอนนั้นแต่หน้านี้ตกไป) บวก `customers`, `license_intakes`, `license_ai_credit` และ `license_storage_quota` คอมเมนต์ของไฟล์ยังระบุว่าทุกคีย์ default เป็น `active` โดยเจตนา ("a deploy must never hide anything on its own") โดยมีข้อยกเว้นที่ระบุชื่อสองตัว: `license_ai_credit` และ `license_storage_quota` default เป็น **`hide`** ตามที่เจ้าของสั่งเมื่อ 2026-11-19 AI credit ซ่อนไว้จนกว่าจะมีฟีเจอร์ OCR ที่ใช้เครดิตจริง ส่วนโควตา DB ซ่อนไว้จนกว่าจะพร้อมขาย ระหว่างที่ `license_storage_quota` ไม่ใช่ `active` gateway ก็ถือว่าโควตา DB ไม่จำกัดด้วย (หน้า landing §4.3)

| # | คีย์ | ป้ายชื่อเมนู | Console | `groupKey` | ค่าเริ่มต้น |
| - | --- | --- | --- | --- | --- |
| 1 | `clusters` | Clusters | Backstage | `navGroup.organization` | `active` |
| 2 | `business_units` | Business Units | Backstage | `navGroup.organization` | `active` |
| 3 | `tenant_migrations` | Tenant Migrations | Backstage | `navGroup.organization` | `active` |
| 4 | `tenant_seeds` | Tenant Seed Data | Backstage | `navGroup.organization` | `active` |
| 5 | `tenant_imports` | Data Import | Backstage | `navGroup.organization` | `active` |
| 6 | `users` | Users | Backstage | `navGroup.organization` | `active` |
| 7 | `customers` | Customers | Backstage | `navGroup.organization` | `active` |
| 8 | `licenses` | Licenses | Backstage | `navGroup.licenseManagement` | `active` |
| 9 | `license_feature_groups` | License Modules | Backstage | `navGroup.licenseManagement` | `active` |
| 10 | `license_features` | License Features | Backstage | `navGroup.licenseManagement` | `active` |
| 11 | `license_intakes` | License Intakes | Backstage | `navGroup.licenseManagement` | `active` |
| 12 | `license_ai_credit` | License AI Credit (ไม่มีแถวเมนู) | Backstage | `navGroup.licenseManagement` | **`hide`** |
| 13 | `license_storage_quota` | License DB Quota (ไม่มีแถวเมนู) | Backstage | `navGroup.licenseManagement` | **`hide`** |
| 14 | `report_templates` | Report Templates | Backstage | `navGroup.content` | `active` |
| 15 | `report_form_groups` | Form Groups | Backstage | `navGroup.content` | `active` |
| 16 | `dashboard_templates` | Dashboard Templates | Backstage | `navGroup.content` | `active` |
| 17 | `news` | News | Backstage | `navGroup.content` | `active` |
| 18 | `broadcasts` | Broadcasts | Backstage | `navGroup.content` | `active` |
| 19 | `ai_purchase_request_price_finder` (เดิม `ai_providers` จนถึง 2026-12-07) | Purchase Request AI Providers | Backstage | `navGroup.ai` | `active` |
| 20 | `usage_analytics` | Usage Analytics | Backstage | `navGroup.analytics` | `active` |
| 21 | `activity_events` | Activity Events | Backstage | `navGroup.analytics` | `active` |
| 22 | `cronjobs` | Scheduled Jobs | Backstage | `navGroup.scheduling` | `active` |
| 23 | `applications` | Applications | Backstage | `navGroup.backstage` | `active` |
| 24 | `email_settings` | Email Settings | Backstage | `navGroup.backstage` | `active` |
| 25 | `backstage_config` | Backstage Config | Backstage | `navGroup.backstage` | `active` |
| 26 | `backstage_roles` | Backstage Roles | Backstage | `navGroup.backstage` | `active` |
| 27 | `super_admins` | Super Admins | Backstage | `navGroup.backstage` | `active` |
| 28 | `user_backstage` | Backstage Users | Backstage | `navGroup.backstage` | `active` |
| 29 | `backstage_migrations` | Backstage Migrations | Backstage | `navGroup.database` | `active` |
| 30 | `sql_workbench` | SQL Workbench | Backstage | `navGroup.database` | `active` |
| 31 | `database_pools` | Database Pools | Backstage | `navGroup.database` | `active` |
| 32 | `cluster_admin_cluster` | Cluster | Cluster admin | `navGroup.clusterAdmin` | `active` |
| 33 | `cluster_admin_business_units` | Business Units | Cluster admin | `navGroup.clusterAdmin` | `active` |
| 34 | `cluster_admin_licenses` | Licenses | Cluster admin | `navGroup.clusterAdmin` | `active` |
| 35 | `cluster_admin_users` | Users | Cluster admin | `navGroup.clusterAdmin` | `active` |

แถว 32-35 เป็น **namespace คีย์แยกต่างหากจากฝั่ง platform console** ถึงแม้สามในสี่จะมีป้ายชื่อเมนูตรงกันเป๊ะกับแถวฝั่ง platform (`business_units`/`Business Units`, `licenses`/`Licenses`, `users`/`Users`) — คอมเมนต์ของ `clusterAdminNav.ts` เองระบุตรง ๆ ว่า "คีย์ของฝั่งนี้แยกจากของ platform ที่ชื่อเมนูซ้ำกัน" (บรรทัด 12) การตั้ง `business_units` เป็น `hide` ลบแค่แถว **Business Units** ของ platform console เท่านั้น แถว **Business Units** ของ cluster-admin console ยังคง render อยู่จนกว่า `cluster_admin_business_units` จะถูกตั้งแยกต่างหาก ไม่มีคีย์ไหนคุมทั้งสองพร้อมกัน

**ไม่มีในรายการนี้:** แถวเมนูที่ gate ด้วย permission สองแถวไม่มี feature key จึงไม่มีบรรทัดในตารางนี้ คือ **Feature Flags** (`/backstage/features` โดยเจตนา §2 ของหน้า landing) และตั้งแต่ 2026-11 คือ **Storage Usage** (`/storage-usage`, `storage_quota.read` พร้อม `widePermission`; ไม่มีคอมเมนต์ในซอร์สอธิบายเหตุผล) **Super Admins** ไม่ใช่ข้อยกเว้น — มันมี feature key ของตัวเอง `feature: 'super_admins'` (แถวที่ 27) และ gate ผ่าน `hide`/`inactive` เหมือนทุกแถวอื่นในตารางนี้เป๊ะ สิ่งที่ทำให้แถวนี้พิเศษคือมันมีด่าน**ที่สองแยกต่างหาก**ซ้อนทับอยู่บนนั้น: `superAdminOnly` ซึ่งตรวจที่ระดับ nav และไม่เกี่ยวกับ feature flag เลย สองกลไกนี้ซ้อนกัน ไม่ใช่แทนที่กัน — session ที่ไม่มีสถานะ super-admin จะไม่เห็นแถวนี้เลยไม่ว่า `super_admins` จะถูกตั้งเป็นอะไร และสำหรับ session ที่มีสถานะ super-admin `super_admins` ก็ยังสั่ง `hide` แถวนี้หรือทำให้เป็น `comingSoon` ได้เหมือนคีย์อื่นทุกตัว

## 4. กลไกฝั่งเขียน — ตรวจสองครั้งอิสระต่อกัน และ PUT เท่านั้น

`GET`/`PUT /api-system/backstage/feature-flags` (`feature_flags.controller.ts`) เป็นทางเดียวที่อ่านหรือเขียนแถวนี้ — ไม่เคยผ่าน `/api-system/backstage/configs/:key` ทั่วไป ยืนยันโดยคอมเมนต์ระดับ class ของ controller เองที่ให้เหตุผลสองข้อ: `GET` บนทางทั่วไปต้องมี `backstage_config.read` ซึ่งผู้ใช้ทั่วไปไม่มี และการตรวจสิทธิ์รายคีย์บนทางทั่วไปเป็นการ "บวกเพิ่ม" จาก `backstage_config.manage` ซึ่งจะบังคับให้คนแก้ flag อย่างเดียวต้องถือ `backstage_config.manage` ไปด้วย (`feature_flags.controller.ts:54-60`)

- **`GET`** (บรรทัด 83-108): guard ด้วย `KeycloakGuard` (ระดับ class) และ `AppIdGuard('feature-flags.get')` เท่านั้น — **ไม่มี** `BackstagePermissionGuard` **ไม่มี** `@RequireBackstagePermission` เลย ยืนยันโดยอ่าน method เต็ม: มันเรียก `platformConfigsService.findOne(FEATURE_FLAGS_KEY, ...)` ตรง ๆ แล้วคืนแมปเปล่า ๆ ไม่มีการตรวจสิทธิ์คั่นกลางเลย เปิดให้ทุกคนที่ยืนยันตัวตนแล้วโดยเจตนา (§4.2 ของหน้า landing มีนัยยะด้านความปลอดภัย)
- **`PUT`** (บรรทัด 118-174): `AppIdGuard('feature-flags.update')` **และ** `BackstagePermissionGuard` **และ** `@RequireBackstagePermission('feature_flag.manage')` (บรรทัด 118-120) — ด่านเขียนเดียวที่มี
- **แทนที่แมปทั้งใบ — ไม่มี `PATCH` สำหรับคีย์นี้ และโดยโครงสร้างแล้วมีไม่ได้ด้วย** ตัวสร้าง `PLATFORM_CONFIG_ENTRIES` ที่ `BackstageConfigService` ใช้ร่วมกันคำนวณรายชื่อ `fields` ที่รู้จักของแต่ละคีย์ไว้สำหรับให้ `PATCH` ปฏิเสธฟิลด์ที่ไม่รู้จัก และสำหรับ schema ที่ไม่ใช่ `z.ZodObject` — ซึ่ง `z.record(...)` ของ `feature_flags` เป็นแบบนั้น — รายการนั้นถูกปล่อยว่างไว้โดยเจตนา (`backstage-config.schema.ts:506-510`, คอมเมนต์: "there is no fixed field list, so PATCH is refused outright — such keys are replaced wholesale by PUT") `rejectBadPatchShape()` ปฏิเสธ payload ที่ไม่ว่างเปล่าทุกตัวที่ได้รับเมื่อ `fields` ว่างเปล่า ดังนั้นการเรียก `PATCH` กับ `feature_flags` จะล้มเหลวทุก payload ไม่ใช่แค่ตัวที่ผิดรูปแบบ — นี่เป็นผลลัพธ์เชิงโครงสร้างจาก schema ที่เป็น `record` ไม่ใช่ `object` ไม่ใช่ช่องโหว่ที่ใครลืมปิด
- **ตรวจสอบสองครั้งบน `PUT` เพื่อข้อความ error ที่ดีกว่า** controller ฝั่ง gateway วนดูทุกคีย์ของ body ที่เข้ามาและตรวจค่ากับ `['active', 'inactive', 'hide']` ด้วยตัวเอง (`feature_flags.controller.ts:151-162`) **ก่อน** ส่งต่อไปยัง micro-cluster ซึ่งจะตรวจ body เดิมซ้ำอีกครั้งด้วย `FeatureFlagsConfigSchema` จริง (regex ของคีย์ `^[a-z][a-z0-9_]*$` บวก enum) ภายใน `BackstageConfigService.upsert()` คอมเมนต์อธิบายว่าทำไม gateway ถึงตรวจซ้ำสิ่งที่ backend จะตรวจอีกที: ตรวจตรงนี้ด้วยเพื่อให้ 422 ระบุคีย์ที่ผิดได้ — 422 ที่บอกแค่ "schema ไม่ผ่าน" ทำให้ผู้ดูแลหาไม่เจอว่าแถวไหนพัง (บรรทัด 148-150) การวนตรวจของ gateway เองไม่ได้ตรวจ regex ของชื่อคีย์เลย ตรวจแค่ค่าสถานะ — ชื่อคีย์ที่ผิด (เช่นมีตัวพิมพ์ใหญ่) จะถูกจับได้แค่ในรอบที่สอง ภายใน micro-cluster เท่านั้น
- **คีย์ที่ไม่ได้ส่งไปใน body ของ `PUT` ถือว่าถูกลบ ไม่ใช่ถูกปล่อยไว้เฉย ๆ** ทั้ง service ฝั่ง frontend (`featureFlagService.ts:24`, "แทนที่แมปทั้งใบ — คีย์ที่ไม่ได้ส่งไปถือว่าถูกลบ") และคำอธิบาย Swagger ของ controller เอง ("a key left out is removed") ระบุตรงกัน: แมปที่เก็บไว้ทั้งใบถูกแทนที่ด้วย object ที่ผู้เรียกส่งมา คีย์ต่อคีย์ นี่คือกลไกเบื้องหลังการแข่งกันเขียนทับแมปทั้งใบใน §6
- **ห้ามส่ง `doc_version` เด็ดขาด** `tb_backstage_config` มีคอลัมน์นี้อยู่ แต่ไม่มี write path ของคีย์ไหนในตารางนี้อ่านหรือเพิ่มค่ามันเลย (ยืนยันไว้ที่[Backstage Config — Data Model](/th/backstage/backstage-config/data-model) §5) — `feature_flags` ไม่ใช่กรณีพิเศษตรงนี้ มันแค่สืบทอดพฤติกรรมของตารางที่ใช้ร่วมกัน คอมเมนต์ของ service ฝั่ง frontend เองระบุเป็นคำสั่ง ไม่ใช่การค้นพบ: "ห้ามส่ง doc_version: ตาราง tb_backstage_config มีคอลัมน์นั้นแต่ backend ยังไม่บังคับ" (`featureFlagService.ts:25`)

## 5. Consumer — ใครอ่านสถานะบ้าง และแต่ละตัวทำอะไร

ไม่มี consumer ตัวไหน cache ข้อมูลนี้เกินอายุที่ระบุด้านล่าง ทุกการตรวจสถานะคือการค้นในแมปที่ดึงมาไว้ในหน่วยความจำแล้ว ไม่ใช่การเรียก network ใหม่ต่อการตรวจแต่ละครั้ง

| Consumer | โปรเซส | ทำอะไรกับ `hide` / `inactive` / `active` |
| --- | --- | --- |
| `FeatureFlagProvider` (`FeatureFlagContext.tsx`) | Frontend ทั้งแอป | ดึงแมปทั้งใบแค่ **สองครั้ง** ต่อ session ของ browser — ครั้งแรกตอน mount ถ้ามี token อยู่ใน `localStorage` แล้ว (บรรทัด 49-62) และอีกครั้งตอน `login()` — ไม่เคย poll ไม่เคยถูก consumer ตัวไหนด้านล่างดึงซ้ำเอง ทุกตัวอ่านจาก object `states` เดียวกันในหน่วยความจำ การดึงที่ล้มเหลวจะถูกจับแล้วแทนที่ด้วย `DEFAULT_FEATURE_STATES` (ทุกคีย์ในแค็ตตาล็อกเป็น `defaultState` ของตัวเอง: `active` ยกเว้น `license_ai_credit` และ `license_storage_quota` ที่เป็น `hide`) แบบเงียบ ๆ ไม่มี toast ตั้งใจ: "an ordinary user can do nothing about it... and the app still works" (บรรทัด 23-27) `flagOf(key)` กับคีย์ที่ไม่รู้จักคืน `'active'` (บรรทัด 65) — คีย์ที่พิมพ์ผิดจะไม่มีทางซ่อนแถวเมนูได้ |
| `buildBackstageNav()` (`backstageNav.ts:85-103`) | Frontend, sidebar ฝั่ง platform | กรอง `ALL_BACKSTAGE_NAV_ITEMS`: แถวที่ `feature` resolve เป็น `hide` จะถูกตัดออกจากอาร์เรย์ทั้งหมด (บรรทัด 98); แถวที่ resolve เป็น `inactive` ยังอยู่ตำแหน่งเดิมในอาร์เรย์ แต่ได้ `comingSoon: true` เพิ่มมา (บรรทัด 100-102) แถวที่ไม่มี `feature` key เลย — เช่นแถวของ Feature Flags เอง — ผ่านทั้งสองเงื่อนไขเสมอโดยไม่มีเงื่อนไข |
| `buildClusterAdminNav()` (`clusterAdminNav.ts:22-26`) | Frontend, sidebar ฝั่ง cluster-admin | ตรรกะ hide-แล้ว-map-เป็น-comingSoon **เหมือนกันเป๊ะ** แต่ implement แยกต่างหาก ไม่ได้ใช้ helper ร่วมกับ `buildBackstageNav()` — ยืนยันโดยอ่านทั้งสองฟังก์ชันเต็ม เป็นบล็อกโค้ด 4-6 บรรทัดสองบล็อกที่แยกกัน ไม่ใช่ utility ตัวเดียวที่ใช้ร่วมกัน การเปลี่ยนพฤติกรรมของ filter หนึ่งในอนาคต (เช่นเพิ่มสถานะที่สี่) ต้องไปแก้ทั้งสองด้วยมือ |
| `navGroups` ของ `Sidebar.tsx` (บรรทัด 105-114) | Frontend, ทั้งสอง sidebar | จัดกลุ่มอาร์เรย์ **ที่ผ่านการกรองแล้ว** (หลังตัด `hide` ออก) เป็นหัวข้อตามแถวที่ `groupKey` ซ้ำกันติด ๆ ด้วยลูปแบบ "คีย์เดียวกับ item ก่อนหน้า → กลุ่มเดียวกัน ไม่งั้นเริ่มกลุ่มใหม่" เหมือนกันเป๊ะกับที่ `groups` useMemo ของ `FeatureFlagManagement.tsx` เอง (consumer ของ `featureFlags.ts`, บรรทัด 58-66) ทำสำหรับ layout การ์ดของหน้าตั้งค่าเอง — เป็นการ implement อัลกอริทึมเดียวกันสองครั้งอิสระต่อกัน ยืนยันโดยอ่านทั้งสองไฟล์ แถวที่เป็น `comingSoon` จะ render เป็น `<div>` ที่ไม่ใช่ `<Link>` และมี `aria-disabled="true"` — คอมเมนต์ของ component เองระบุว่านี่ตั้งใจ: `<Link>` ที่ปิด `pointer-events` ยังโฟกัสด้วยแป้นพิมพ์และกด Enter ได้อยู่ ซึ่งการ disable ด้วย CSS เฉย ๆ จะกันไม่ได้ (`Sidebar.tsx`, คอมเมนต์เหนือ branch `comingSoon`) |
| `PrivateRoute` (`PrivateRoute.tsx:86-104`) | Frontend, route guard | ถูกตรวจ **ท้ายสุด** หลังจาก `requiredPermission` และ `requireSuperAdmin` — คอมเมนต์ของ component เองระบุว่าลำดับนี้ตั้งใจ: "permission answers 'can you access this?', the flag answers 'is this ready yet?' — someone without access should still see 403, not a flag-driven 404" (บรรทัด 90-91) `hide` render `<NotFound />` ที่ตำแหน่งเดิม (ไม่ redirect); `inactive` render `<ComingSoon />` ทั้งสองเป็นการแทนที่ระดับ UI เท่านั้น **ไม่มีรหัสสถานะ HTTP เกี่ยวข้องเลย** — คอมเมนต์ของ `ComingSoon.tsx` เองระบุชัดว่าหน้านี้ไม่มีรหัสสถานะ "because the server refused nothing — the UI did" (`ComingSoon.tsx:14-16`) request ไปยัง API เดิมจาก client อื่นใดไม่ได้รับผลกระทบเลย |

## 6. กรณีพิเศษ

| สถานการณ์ | สิ่งที่เกิดขึ้นจริง |
| --- | --- |
| admin สองคนเปิดหน้า Feature Flags พร้อมกัน แต่ละคนแก้คนละคีย์ แล้วทั้งคู่กด Save | `PUT` ที่มาถึงทีหลังชนะเด็ดขาด — มันส่งร่างของตัวเองทั้งใบ (ตั้งต้นจากแมปตอนที่หน้าของ admin คนนั้นโหลด) เขียนทับการเปลี่ยนแปลงที่ admin คนแรก save ไปแล้วอย่างเงียบ ๆ สำหรับคีย์ที่คนที่สองไม่ได้แตะเลย ไม่มีการ merge ไม่มีการตรวจ conflict และไม่มีการตรวจ version (§4) — นี่คือพฤติกรรม last-write-wins-on-the-whole-map ปกติที่ทุกคีย์ของ `tb_backstage_config` มี (บันทึกไว้แบบทั่วไปที่[Backstage Config — Data Model](/th/backstage/backstage-config/data-model) §6) เห็นผลชัดกว่าที่นี่เพราะ *ทั้งแมป* คือค่าของคีย์เดียว ไม่ใช่หนึ่งใน namespace หลายตัว |
| คีย์หนึ่งถูกเอาออกจาก `FEATURE_CATALOG` ใน frontend release รุ่นถัดไป แต่สถานะของมันเคยถูก save ไว้ก่อนหน้า | `isFeatureKey()` คืน `false` ให้มัน การคำนวณ `orphans` ของหน้า Feature Flags เอง (`FeatureFlagManagement.tsx:44-47`) จะแสดงมันในการ์ด "Unknown keys" แยกต่างหาก พร้อมปุ่ม Remove การลบแค่แก้ `draft` ในหน่วยความจำ (`setDraft`, บรรทัด 163-168) — แถวจริงยังไม่ถูกลบจาก backend จนกว่าจะ Save ครั้งถัดไป เพราะ `PUT` แทนที่แมปทั้งใบเสมอ (§4) ก่อนหน้านั้น การ refresh หน้าโดยไม่ save จะทำให้คีย์กำพร้ากลับมาทันที |
| request `GET /api-system/backstage/feature-flags` ล้มเหลว (network error, backend ล่ม) | ทุก consumer ใน §5 fallback ไปที่ `DEFAULT_FEATURE_STATES` — ทุกคีย์เป็นค่าเริ่มต้นของตัวเอง คือ `active` ยกเว้นคีย์ licence สองตัวที่เป็น `hide` — แบบเงียบ ๆ โดย `isReady` ยังคงเปลี่ยนเป็น `true` เพื่อไม่ให้หน้าไหนค้างที่ loader รอ request ที่ล้มเหลวไปแล้ว (`FeatureFlagContext.tsx:41-46`) ผลจริงคือความล้มเหลวในการเข้าถึง endpoint นี้ทำให้ทุกแถวเมนูดูเหมือนเปิดใช้งาน ไม่ใช่ซ่อนบางส่วน ส่วน UI ของ AI credit และโควตา DB ยังซ่อนอยู่เพราะค่าเริ่มต้นเป็น `hide` เมื่อดึงสำเร็จ ค่าจาก backend จะทับค่าเริ่มต้นทีละคีย์ (`{ ...DEFAULT_FEATURE_STATES, ...remote }`) ดังนั้นแมปที่บันทึกไว้แต่ยังไม่มีสองคีย์ใหม่ก็ยังซ่อนสองส่วนนั้นอยู่ |
| `PUT` สองตัวแข่งกันบนคีย์ที่ยังไม่เคยบันทึก (ยังไม่มีแถวสำหรับ `feature_flags`) | รูปแบบ `findFirst`-แล้ว-`create`/`update` ของ `BackstageConfigService.upsert()` (บันทึกไว้สำหรับตารางที่ใช้ร่วมกันที่[Backstage Config — Data Model](/th/backstage/backstage-config/data-model) §2) ใช้เหมือนกันที่นี่: ทั้งคู่อาจเห็นว่ายังไม่มีแถวแล้วทั้งคู่ `create()` เหลือแถวที่ยังไม่ถูกลบสองแถวสำหรับ `key = 'feature_flags'` ตัวอ่านทุกตัว (`findOne` และ handler `GET` ของคีย์นี้เอง) จะเอาแถวที่อัปเดตล่าสุด อาการที่เห็นจริงคือแถวที่เก่ากว่าจากสองแถวหายไปเงียบ ๆ ไม่ใช่ error — ไม่ใช่สิ่งที่โค้ดของคีย์นี้เองป้องกันเป็นพิเศษ |
| ค่าที่ไม่ใช่ `'active'`/`'inactive'`/`'hide'` ไปถึงการเรียก `flagOf()` (เช่นแถวที่แก้ในฐานข้อมูลตรง ๆ) | การตรวจของ `PUT` ฝั่ง gateway (§4) กันไม่ให้สิ่งนี้ถูก *save* ผ่าน UI ของผลิตภัณฑ์เองได้ แต่ไม่ได้ย้อนแก้แถวที่ถูกแก้ในฐานข้อมูลตรง ๆ `flagOf()` ไม่มีการตรวจสอบตอน runtime เลยนอกจาก type ของ TypeScript สตริงที่ไม่คาดคิดจะไม่ถูกมองว่าเป็น `'hide'` หรือ `'inactive'` โดยทุกการเปรียบเทียบ `!== 'hide'` / `=== 'inactive'` ใน §5 ซึ่งหมายความว่ามันจะทำงานเหมือน `'active'` ทุกที่โดยไม่เคยถูกตรวจว่าเป็นเช่นนั้นจริง — ไม่ได้ยืนยันกับฐานข้อมูลจริง เป็นการให้เหตุผลจาก operator เปรียบเทียบเท่านั้น |

## 7. คำแนะนำ

- **อย่าทดสอบการสลับ flag โดยแก้ `tb_backstage_config` ตรง ๆ แล้วคาดหวังความหมายแบบ `PATCH`** — `feature_flags` ปฏิเสธ `PATCH` ทุกครั้งโดยโครงสร้าง ไม่ว่า payload จะถูกต้องหรือไม่ (§4) ทางเขียนเดียวที่รองรับคือ `PUT` แมปทั้งใบผ่าน endpoint เฉพาะทาง
- **แผนทดสอบการแก้พร้อมกันควรคาดหวัง last-write-wins บนแมปทั้งใบ ไม่ใช่รายคีย์** — ดูแถวแรกใน §6 อย่าแจ้ง bug สำหรับการเปลี่ยนแปลงที่ "หายไป" เมื่อ admin อีกคน save ไม่กี่วินาทีต่อมา นี่คือพฤติกรรมปัจจุบันของ write path ที่ใช้ร่วมกันของ `tb_backstage_config` ไม่ใช่เฉพาะคีย์นี้
- **อย่าคิดว่า backend จับชื่อคีย์ที่พิมพ์ผิดได้** — นอกเหนือจาก loop ตรวจค่าของ `PUT` (§4) ไม่มีอะไรฝั่ง backend ตรวจคีย์กับ `FEATURE_CATALOG` เลย คีย์ที่พิมพ์ผิดที่ save ผ่านการเรียก API ตรง ๆ จะอยู่ในแมปแบบมองไม่เห็น ไม่ตรงกับแถวเมนูไหนเลย จนกว่าจะมีใครสังเกตเห็นในหน้า "unknown key" ของหน้านั้นเอง
- **ถือว่า fallback-เป็น-`'active'` ของ `flagOf()` เป็นสมมติฐานเริ่มต้นสำหรับคีย์ไหนก็ตามที่ไม่มีในเอกสารนี้** — รวมถึงคีย์ใหม่ที่ถูกเพิ่มเข้า `FEATURE_CATALOG` หลังจากหน้านี้ถูกเขียน ตรวจกับ `featureFlags.ts` ตรง ๆ แทนที่จะสมมติว่าตารางนี้ (§3) ครบถ้วนตลอดไป

## 8. อ้างอิง

- `../carmen-backstage/src/constants/featureFlags.ts` — `FeatureState`, `FeatureDefinition`, `FEATURE_CATALOG` (§3), `isFeatureKey`, `DEFAULT_FEATURE_STATES`
- `../carmen-backstage/src/context/FeatureFlagContext.tsx` — จังหวะการดึงข้อมูล, การ fallback เมื่อล้มเหลว, `flagOf` (§5)
- `../carmen-backstage/src/components/nav/backstageNav.ts` (บรรทัด 85-103) และ `src/components/nav/clusterAdminNav.ts` (บรรทัด 10-26) — filter `hide`/`inactive` สองตัวที่แยกกัน (§5)
- `../carmen-backstage/src/components/Sidebar.tsx` (บรรทัด 105-114 และ branch render ของ `comingSoon`) — การจัดกลุ่มแบบ consecutive-run และแถวที่ปิดใช้งานแบบไม่ใช่ `<Link>` (§5)
- `../carmen-backstage/src/components/PrivateRoute.tsx` (บรรทัด 84-102) — ลำดับการบังคับใช้ระดับ route และผลลัพธ์ (§5)
- `../carmen-backstage/src/pages/ComingSoon.tsx` — หมายเหตุออกแบบเรื่องไม่มีรหัสสถานะ (§5)
- `../carmen-backstage/src/pages/FeatureFlagManagement.tsx` (บรรทัด 44-47, 58-66, 152-169) — การตรวจจับคีย์กำพร้า, การจัดกลุ่มของหน้าตั้งค่า, การลบแบบ draft-only (§6)
- `../carmen-backstage/src/services/featureFlagService.ts` — REST client รวมถึงคำเตือนเรื่อง `doc_version` (§4)
- `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/feature_flags/feature_flags.controller.ts` — คู่ `GET`/`PUT` เฉพาะทาง, guard, และการตรวจสองครั้ง (§4)
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/backstage-config/backstage-config.schema.ts` (บรรทัด 242-246, 360-369, 452-456) — `FeatureFlagsConfigSchema`, entry ใน registry, และกลไก fields-ว่าง-แปลว่า-PATCH-ถูกปฏิเสธ (§4)
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` (บรรทัด 1462) — `tb_backstage_config` บันทึกไว้แบบเต็มที่[Backstage Config — Data Model](/th/backstage/backstage-config/data-model)
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/seed.backstage-permission.data.ts` (บรรทัด 43) — entry catalog ของ `feature_flag.manage` อ้างถึงในหน้า landing §4

**Cross-links:** [Feature Flags landing](/th/backstage/feature-flags) &nbsp;·&nbsp; [Backstage Config — Data Model](/th/backstage/backstage-config/data-model)
