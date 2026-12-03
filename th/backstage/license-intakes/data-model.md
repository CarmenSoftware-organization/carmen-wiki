---
title: License Intakes — แบบจำลองข้อมูล (Data Model)
description: tb_license_intake (enum สถานะ payload ดิบและแบบรูปมาตรฐาน คอลัมน์การตัดสิน ตัวเลข storage และ AI credit) คอลัมน์ license_intake_id บนตารางไลเซนส์ห้าตาราง และรหัส error LICENSE_INTAKE_*
published: true
date: 2026-12-02T12:08:02.000Z
tags: book/backstage, license-intakes, data-model
editor: markdown
dateCreated: 2026-12-02T12:08:02.000Z
---

# License Intakes — Data Model

> **At a Glance**
> **ตาราง:** `tb_license_intake` (เป็นเจ้าของ) · `license_intake_id` บน `tb_subscription`, `tb_business_unit_license`, `tb_business_unit_interface_license`, `tb_business_unit_storage_license`, `tb_bu_ai_credit_license` &nbsp;·&nbsp; **Enum:** `enum_license_intake_status` &nbsp;·&nbsp; **การลบ:** ไม่มี &nbsp;·&nbsp; **Concurrency:** `doc_version` + การเปลี่ยนสถานะแบบมีเงื่อนไข

> **แหล่งข้อมูลจริง:** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma`; migration `20261029140000_add_license_intake` และ `20261030090000_license_intake_carrier`

## 1. ภาพรวม

หนึ่งแถวต่อใบขายที่ push เข้ามา แถวเก็บทั้ง body ดิบตามที่รับมาและฟิลด์รูปมาตรฐานที่คิวและการยืนยันใช้ แถวไม่ถูกลบ (การปฏิเสธเป็นสถานะ) `source_sale_id` จึงเป็นคอลัมน์ unique ธรรมดา การเชื่อมไปยังไลเซนส์ที่ออกเก็บไว้บนแถวไลเซนส์ (`license_intake_id`) ค้นได้ทั้งสองทาง

## 2. เอนทิตี

### 2.1 `tb_license_intake`

| ฟิลด์ | Prisma type | Null ได้ | คำอธิบาย |
|---|---|---|---|
| **ข้อมูลระบุตัว** | | | |
| `id` | `String @db.Uuid` | ไม่ | |
| `source_sale_id` | `String @db.VarChar(128)` | ไม่ | unique (`license_intake_source_sale_id_u`) |
| `ar_number` | `String @db.VarChar(64)` | ไม่ | รูปมาตรฐาน |
| `customer_id` | `String? @db.Uuid` | ได้ | จับคู่ตอน push; FK `tb_customer`, `onDelete: SetNull` |
| `customer_hint` | `Json?` | ได้ | `company_name`, `hotel_name`, `account_name` |
| **สิ่งที่ขาย** | | | |
| `seats` | `Int?` | ได้ | |
| `module_group_codes` | `String[]` | ไม่ | ค่าเริ่มต้น `[]` |
| `interface_group_codes` | `String[]` | ไม่ | ค่าเริ่มต้น `[]` |
| `storage_db_bytes`, `storage_file_bytes` | `BigInt?` | ได้ | push มาเป็น GB เต็ม |
| `ai_credits_per_month` | `Int?` | ได้ | โควตารายเดือนของ subscription ที่ใบขายนี้สร้าง |
| `ai_credit_topup` | `Int?` | ได้ | ครั้งเดียว ไม่หมดอายุ |
| `start_date`, `end_date` | `DateTime @db.Timestamptz(6)` | ไม่ | วันตามปฏิทินที่ 00:00Z วันสิ้นสุดนับรวม |
| `note` | `String?` | ได้ | |
| `raw_payload` | `Json` | ไม่ | body ตามที่รับมา |
| `payload_hash` | `String @db.Char(64)` | ไม่ | sha256 ของ payload รูปมาตรฐาน |
| **การตัดสิน** | | | |
| `status` | `enum_license_intake_status` | ไม่ | ค่าเริ่มต้น `pending` |
| `business_unit_id` | `String? @db.Uuid` | ได้ | ตั้งตอนยืนยัน |
| `confirmed_by_id`, `confirmed_at` | | ได้ | |
| `rejected_by_id`, `rejected_at`, `reject_reason` | | ได้ | |
| `overlap_warning_shown` | `Boolean?` | ได้ | ตามที่ client ผู้ยืนยันส่งมา |
| **Audit** | | | |
| `doc_version` | `Int` | ไม่ | ค่าเริ่มต้น 0 |
| `created_at`, `created_by_id`, `updated_at`, `updated_by_id` | | ได้ | `created_by_id` คือ system user ของ license master |

**Index:** `license_intake_status_created_at_idx` `(status, created_at)`, `license_intake_customer_idx` `(customer_id)`

### 2.2 คอลัมน์ที่พก intake id

`license_intake_id String? @db.Uuid` (FK ที่ null ได้, `onDelete: NoAction`) บนตารางไลเซนส์ห้าตาราง `NULL` หมายถึงแถวถูกสร้างด้วยมือหรือจาก migration

| ตาราง | เพิ่มโดย |
|---|---|
| `tb_subscription`, `tb_business_unit_license`, `tb_business_unit_interface_license` | `20261030090000_license_intake_carrier` |
| `tb_business_unit_storage_license` | `20261105090000_add_bu_storage_license` (ดู [Licenses: Data Model](/th/backstage/licenses/data-model)) |
| `tb_bu_ai_credit_license` | `20261119090000_add_ai_credit` (ดู [AI Credits: Data Model](/th/backstage/ai-credits/data-model)) |

## 3. ความสัมพันธ์

- `tb_customer` 1 : M `tb_license_intake`
- `tb_business_unit` 1 : M `tb_license_intake` (ปลายทางที่ยืนยันแล้ว)
- `tb_license_intake` 1 : M ตารางไลเซนส์แต่ละตารางในห้าตาราง
- ความสัมพันธ์กับ `tb_user` สี่ตัว: ผู้สร้าง ผู้แก้ ผู้ยืนยัน ผู้ปฏิเสธ

## 4. Enum

| Enum | ค่า |
|---|---|
| `enum_license_intake_status` | `pending`, `confirmed`, `rejected` |

## 5. รูปแบบรายละเอียดและภาพรวม

`GET …/license-intakes/:id` คืนแถวพร้อม `customer`, `module_groups` / `interface_groups` (ชื่อที่แปลงแล้ว), `suggested_business_units` (`id`, `code`, `name`, `cluster_name`), `produced` (`subscriptions`, `seats`, `interfaces`, `storage`, `ai_credit` แต่ละตัวมี id และเลขไลเซนส์) และผู้ใช้ที่ตัดสิน

`GET …/:id/business-units/:buId/licenses` คืน `seats`, `subscriptions` และ `interfaces` ของ BU ที่ยังไม่ถูกลบและยังไม่หมดอายุ แต่ละตัวมีธง `overlaps` พร้อมใบ storage ที่มีผลอยู่ และ `any_overlap` "ยังไม่หมดอายุ" หมายถึง `end_date + 1 วัน > now` (วันสิ้นสุดนับรวม)

## 6. รหัส error

| รหัส | HTTP | เมื่อไร |
|---|---|---|
| `LICENSE_INTAKE_SALE_ID_CONFLICT` | 409 | sale id เดิม payload ต่าง |
| `LICENSE_INTAKE_INVALID_GROUP_CODES` | 400 | code ไม่รู้จัก ผิด kind หรือปิดใช้งานตอน push (`params.field`, `params.codes`, `params.reason`) |
| `LICENSE_INTAKE_NOTHING_SOLD` | 400 | ไม่ได้ขายอะไร |
| `LICENSE_INTAKE_DATE_RANGE_INVALID` | 400 | `end_date` ก่อน `start_date` |
| `LICENSE_INTAKE_CALLER_NOT_ALLOWED` | 401 | แอปไม่ได้รับอนุญาตให้ push หรือไม่ได้ผูก system user |
| `LICENSE_INTAKE_NOT_FOUND` | 404 | ไม่พบ intake |
| `LICENSE_INTAKE_NOT_PENDING` | 409 | ตัดสินไปแล้ว `doc_version` เก่า หรือแพ้การกดพร้อมกัน |
| `LICENSE_INTAKE_BU_NOT_FOUND` | 404 | ไม่พบ BU ที่เลือก |
| `LICENSE_INTAKE_CUSTOMER_MISSING` | 400 | ไม่มีลูกค้าที่ยังไม่ถูกลบสำหรับ AR ตอนยืนยัน |
| `LICENSE_INTAKE_BU_CUSTOMER_MISMATCH` | 409 | BU ผูกกับลูกค้ารายอื่น |
| `LICENSE_INTAKE_GROUP_UNAVAILABLE` | 400 | code ใช้ไม่ได้แล้วหลังการ push |
| `LICENSE_INTAKE_NO_MAIN_CONTRACT` | 400 | ไม่มี subscription ครอบวันเริ่มของ interface |
| `LICENSE_INTAKE_SCOPE_DENIED` | 403 | สิทธิ์ของผู้เรียกเป็นระดับ cluster ไม่ใช่ระดับ backstage ทั้งระบบ |

## 7. ความแตกต่างจาก shape ของ carmen-backstage SPA

ไม่พบความแตกต่างกับ type `LicenseIntake` / `IntakeDetail` ของ carmen-backstage ณ 2026-12-02 SPA อ่าน `created_at` และใช้ `audit.created.at` แทนเมื่อไม่มี

## 8. แหล่งข้อมูลอ้างอิง

- Prisma: `schema.prisma` (`tb_license_intake`, `enum_license_intake_status`)
- `apps/micro-cluster/src/cluster/license-intake/license-intake-queue.service.ts` — allow-list ของรายการ สรุป รายละเอียด ภาพรวมของ BU
- `packages/error-catalog/reference/error-codes.md` (`8150001`–`8150013`)
- [License Intakes](/th/backstage/license-intakes), [Lifecycle](/th/backstage/license-intakes/lifecycle), [UI Screens](/th/backstage/license-intakes/ui-screens)
