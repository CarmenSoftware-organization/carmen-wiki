---
title: Business Unit — แบบจำลองข้อมูล (Data Model)
description: Entity ของ BU, บล็อก formatting/locale, database pool + ตัวชี้ schema, array config, branding token, ตาราง join การเปิดใช้โมดูล และ ledger licence รายต่อ BU ที่มาแทนคอลัมน์ max_license_users เดิม
published: true
date: 2026-12-02T12:48:32.000Z
tags: book/backstage, business-units, data-model
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# Business Unit — Data Model

> **At a Glance**
> **ตาราง:** `tb_business_unit` (หลัก) &nbsp;·&nbsp; `tb_business_unit_note` (บันทึกภายในของเจ้าหน้าที่ + ไฟล์แนบ, ใหม่ 2026-10-26) &nbsp;·&nbsp; `tb_business_unit_license` (ledger การซื้อที่นั่งรายต่อ BU, มาแทนคอลัมน์ `max_license_users` เดิม) &nbsp;·&nbsp; `tb_business_unit_interface_license` (ledger licence ของ interface รายต่อ BU, ตั้งแต่ 2026-09-10 — บันทึกไว้ที่ [Licenses — Data Model](/th/backstage/licenses/data-model) §2.4; `tb_business_unit_interface` ซึ่งเป็นตาราง entitlement แบบแบนที่มันมาแทน ถูก drop เมื่อ 2026-09-08) &nbsp;·&nbsp; `tb_database_pool` (อ้างอิง — เซิร์ฟเวอร์ DB ที่ใช้ร่วมกันซึ่ง tenant schema ของ BU อาศัยอยู่) &nbsp;·&nbsp; `tb_user_tb_business_unit` (ตาราง join M:N ของ user, เอกสารเต็มอยู่ที่ [users](/th/backstage/users)) &nbsp;·&nbsp; **Enum:** `enum_user_business_unit_role` (admin/user) &nbsp;·&nbsp; `enum_calculation_method` (average/fifo/average_per_location) &nbsp;·&nbsp; **ฟีเจอร์ของ schema:** บล็อก formatting/locale (date/time/currency/decimal/timezone) &nbsp;·&nbsp; คอลัมน์ JSON `config` (คู่ key/value ที่จัดการผ่าน SPA) &nbsp;·&nbsp; คอลัมน์ JSON `info` (metadata แบบอิสระ ไม่มีเส้นทางใน SPA) &nbsp;·&nbsp; คอลัมน์ที่อยู่โรงแรม/บริษัทแบบมีโครงสร้าง (อย่างละ 10 field) &nbsp;·&nbsp; **Branding:** `logo_file_token` / `avatar_file_token` ซึ่ง resolve เป็น object `logo`/`avatar` แบบ presigned ที่ฝังมา &nbsp;·&nbsp; **ถูกถอดตั้งแต่ sync ครั้งก่อน:** `max_license_users` (drop คอลัมน์จริง) และ `db_connection` (JSON blob ถูก drop จริง แทนที่ด้วย `database_pool_id` + `db_schema`) &nbsp;·&nbsp; **`code` ตอนนี้ unique ทั้งแพลตฟอร์ม** ไม่ใช่ระดับ cluster และถูกสร้างโดย server — ดู §2.1 &nbsp;·&nbsp; **Concurrency:** `doc_version Int @default(0)` (เพิ่ม 2026-07-16) บังคับใช้เป็น optimistic lock ตอน `PUT`

> **แหล่งข้อมูลหลัก (source of truth):** Prisma schema ของแพลตฟอร์มฝั่ง backend ให้อ่านไฟล์นี้ก่อนเสมอเมื่อเขียนหรืออัปเดตหน้านี้:
> - `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` (อ่านที่ HEAD `c9d788829`, 2026-10-27)
>
> ไฟล์ `generated/client/schema.prisma` เป็นสำเนาที่ generate อัตโนมัติและไม่ใช่แหล่งอ้างอิงหลัก

## 1. Overview

`tb_business_unit` คือหน่วย tenant ในการปฏิบัติงานของ Carmen Blue — ระดับที่การดำเนินงานสินค้าคงคลัง การมอบหมาย user และการเปิดใช้โมดูลเกิดขึ้น ทุก BU สังกัด cluster เดียวพอดี (ผ่าน `cluster_id` ซึ่งเป็น FK แบบ non-nullable ไป `tb_cluster.id`) Cluster คือกลุ่มที่ขอใบอนุญาตได้และเป็นหน่วยเรียกเก็บเงิน; BU คือหน่วยงานที่ผู้ใช้สินค้าคงคลัง login เข้าไปและสะสมธุรกรรมสต็อก ใบขอซื้อ และใบเบิกคลัง ความสัมพันธ์กับ [clusters](/th/backstage/clusters) จึงเป็น M:1 — BU จำนวนมากภายใต้ cluster เดียว

มีการเปลี่ยนแปลงเชิงโครงสร้างสองอย่างตั้งแต่ sync ครั้งก่อน ทั้งสองยืนยันโดยตรงกับ Prisma schema ปัจจุบันและ source ของ SPA ที่ใช้งาน:

1. **`max_license_users` ไม่มีแล้ว** คอลัมน์ถูก drop จากฐานข้อมูลโดย migration `20260821000000_drop_bu_max_license_users` (Task 6.1) — ไม่ใช่แค่ถอดจาก type ของ SPA คอมเมนต์ใน schema เองที่บรรทัดเหนือ `enum_calculation_method` ระบุว่า "no migration-level rollback left — restore from a backup." จำนวนที่นั่งตอนนี้อยู่ใน ledger ใหม่ `tb_business_unit_license` (§2.3) และ pool ที่บังคับใช้อ่านจาก view `v_business_unit_seat` โดย `sumActiveLicenses()` (`src/utils/buLicense.ts`) รวมฝั่ง client เป็นสิ่งที่แท็บ General ของหน้า edit ติดป้ายว่า "Max users" — ตอนนี้เป็นตัวเลขที่คำนวณและอ่านอย่างเดียว ไม่ใช่ field ที่พิมพ์ได้ ดู [UI Screens](/th/backstage/business-units/ui-screens) §4 (แท็บ General) และ §4 (แท็บ Licenses)
2. **`db_connection` ไม่มีแล้ว** JSON blob ที่เคยเก็บ `{ host, port, database, schema, user, password, ssl }` — และก่อนหน้านั้นคือฟอร์มแบบมีโครงสร้างที่แก้ไขได้ซึ่งบันทึกไว้ใน sync ครั้งก่อน — ถูก drop จาก `tb_business_unit` จริงแล้ว BU ไม่ถือ credential ของฐานข้อมูลเองเลยอีกต่อไป แต่มี `database_pool_id` (`String? @db.Uuid`, FK ไปตารางใหม่ `tb_database_pool`, §2.4) บวก `db_schema` (`String? @db.VarChar` ชื่อ schema ของ BU เองภายใน pool ที่ใช้ร่วมกันนั้น) record ของ pool — ไม่ใช่ BU — เป็นผู้เก็บ `host`/`port`/`database`/`username`/`password` ดู §2.4 และ [UI Screens](/th/backstage/business-units/ui-screens) §4 (แท็บ Technical)

schema ยังคงอุดมกว่า `tb_cluster` อย่างเห็นได้ชัด field ทางเลือกสามกลุ่มขยายออกจาก identity หลัก:

1. **บล็อก Formatting/locale** — เก้าคอลัมน์ (`date_format`, `date_time_format`, `time_format`, `short_time_format`, `long_time_format`, `timezone`, `amount_format`, `quantity_format`, `recipe_format`; คอลัมน์ที่สิบ `perpage_format` ถูก drop โดย migration `20260928100000_drop_business_unit_perpage_format`) ที่กำหนดวิธีแสดงวันที่ เวลา และตัวเลขใน UI สินค้าคงคลังสำหรับ BU นี้ ทุกตัวมีค่าเริ่มต้นระดับ application ที่ SPA เติมไว้ล่วงหน้า (`BusinessUnitEdit.tsx`, `initialFormData`) รูปแบบ amount/quantity/recipe เก็บเป็น JSON object (`{"locales":"th-TH","minimumIntegerDigits":2}`); รูปแบบวันที่/เวลาเป็นสตริงธรรมดา (`"yyyy-MM-dd"`)

2. **JSON config** — คอลัมน์ JSON `config` ที่เก็บ array ของ object `BusinessUnitConfig` (shape: `{ id?, key, label, datatype?, value? }`) SPA แสดงเป็นรายการที่แก้ไขได้บนแท็บ Technical ของหน้า edit ให้ operator เพิ่ม ลบ และแก้คู่ key/value config ใด ๆ ของ BU ได้ ไม่ใช่ namespace ของ key ที่ตายตัว — เป็นรายการที่ operator กำหนดเองแบบเปิดกว้าง

3. **Branding token** — คู่ `logo_file_token` / `avatar_file_token` (`String? @db.VarChar`) เก็บการอ้างอิง file-service ของโลโก้สี่เหลี่ยมผืนผ้าและ avatar สี่เหลี่ยมจัตุรัสของ BU คู่ token เดียวกันมีบน `tb_cluster` token ดิบไม่ปรากฏใน response แบบ list/detail — response เหล่านั้น resolve token เป็น object แบบ presigned ที่ฝังมา (`logo: { url, expires_at }`, `avatar: { url, expires_at }`); endpoint อัปโหลดคืน `file_token` ดิบมาพร้อม URL การเขียนผ่าน endpoint multipart เฉพาะ ไม่ใช่ payload `PUT` ปกติ (ดู §6 ข้อ 8)

ตาราง join แบบ M:N หนึ่งตารางขยาย BU: `tb_user_tb_business_unit` บันทึกว่า user คนใดถูกมอบหมายให้ BU (บันทึกเต็มใน [users](/th/backstage/users)) `tb_business_unit_license` (§2.3) เป็น ledger แบบ 1:M ไม่ใช่ตาราง join — หนึ่งแถวต่อการซื้อที่นั่งหนึ่งครั้ง; `tb_business_unit_note` (§2.7) เป็นตาราง 1:M ของบันทึกภายในของเจ้าหน้าที่ **ตาราง join การเปิดใช้โมดูล `tb_business_unit_tb_module` เดิมและ catalog `tb_module` ไม่มีอยู่อีกแล้ว** — ทั้งสองถูก drop โดย migration `20260818000000_license_model` (2026-08-18); หน้านี้ฉบับก่อนบันทึกไว้ผิดพลาด

## 2. Entities

### 2.1 `tb_business_unit`

record หลักของ business unit หนึ่งแถวต่อหนึ่ง BU ที่ปฏิบัติงาน เก็บ field identity ที่ใช้ทั่ว UI ของสินค้าคงคลังและแพลตฟอร์ม, บล็อกข้อมูลโรงแรมและบริษัท, file token ของ branding, บล็อก formatting/locale, คอลัมน์ JSON config และ info, วิธีคำนวณต้นทุน, ตัวชี้ database-pool และ audit/soft-delete trio แบบเต็ม

| Field | Prisma Type | Nullable | Default | คำอธิบาย |
| ----- | ----------- | -------- | ------- | -------- |
| **— Identity —** | | | | |
| `id` | `String @db.Uuid` | No | `gen_random_uuid()` | Primary key, UUID v4 |
| `cluster_id` | `String @db.Uuid` | No | — | FK ไป `tb_cluster.id`; กำหนดว่า cluster ใดเป็นเจ้าของ BU นี้ |
| `code` | `String @db.VarChar(30)` | No | — | ตัวระบุสั้นของ BU **ถูกสร้างโดย server ไม่ใช่ผู้ใช้กรอก** (SPA PR #279): ฟอร์ม create ไม่เคยส่ง `code` — `business-unit.service.ts` ของ `micro-cluster` เรียก `generateBusinessUnitCode()` (`business-unit-code.helper.ts`) เมื่อผู้เรียกไม่ส่งมา ได้สตริง Crockford-base32 ยาว 8 ตัวอักษร (ชุดตัวอักษรไม่รวม `I`/`L`/`O`/`U` เช่น `7K3M9Q2X`) และลองใหม่ได้สูงสุด `MAX_CODE_ATTEMPTS` (5) ครั้งเมื่อชน unique-constraint ของคอลัมน์ `code` ก่อนยอมแพ้ หากผู้เรียก *ส่ง* `code` มาเองและชน request จะล้มเหลวทันทีด้วย `BUSINESS_UNIT_ALREADY_EXISTS` แทนที่จะลองใหม่ — เส้นทางโค้ดสมมติว่ามีเพียงค่าที่สร้างอัตโนมัติเท่านั้นที่สร้างใหม่ได้อย่างปลอดภัย **Unique ทั้งแพลตฟอร์ม ไม่ใช่ต่อ cluster** (ดู Constraints ด้านล่าง) — ย้อนกลับสิ่งที่ sync ครั้งก่อนบันทึกไว้ |
| `name` | `String` | No | — | ชื่อเต็มสำหรับแสดงผลของ BU unique ภายใน cluster ของมันในกลุ่มแถวที่ยังใช้งาน — บังคับโดย `business_unit_cluster_name_u` (Constraints ด้านล่าง) ซึ่งเป็น field ที่ guard กันการส่งซ้ำตอน create/update ใช้เป็น key ด้วย (`code` ที่สร้างขึ้นต่างกันทุกครั้งที่ submit guard ที่ใช้ code เป็น key จึงไม่มีวันจับการส่งซ้ำได้) |
| `alias_name` | `String? @db.VarChar(10)` | Yes | — | alias สั้นแบบ optional ใช้เป็น token ของ avatar ของ BU **คอลัมน์ยังเป็น `VarChar(10)` แต่กฎระดับ application ตั้งแต่ 2026-11 คือ 1–3 ตัวอักษร** (`BU_ALIAS_MAX = 3` ใน `businessUnitEdit/types.ts`) **unique ภายใน cluster ในกลุ่มแถวที่ยังใช้งาน เปรียบเทียบแบบไม่สนตัวพิมพ์เล็กใหญ่** (backend error `BUSINESS_UNIT_ALIAS_TAKEN`) Migration `20261106090000_bu_alias_trim_to_3` (เฉพาะข้อมูล) ตัด alias ที่ว่างเป็น `NULL` และตัด alias ที่ยังใช้งานซึ่งยาวเกิน 3 ตัวอักษรให้เหลือ 3 ในกรณีที่ค่าที่ตัดแล้วไม่ซ้ำใน cluster; แถวที่จะชนกันคงค่าเดิมไว้และถูกแสดงรายการโดย `GET /api-system/business-units/alias-conflicts` เพื่อแก้ด้วยมือ การลดคอลัมน์เป็น `VarChar(3)` วางแผนไว้เป็น migration แยกต่างหาก |
| `customer_id` | `String? @db.Uuid` | Yes | — | **ใหม่ 2026-11** FK → `tb_customer.id`, `onDelete: SetNull` (การลบ customer ทำให้ BU ของมันหลุดการเชื่อมโยง ไม่ได้ลบ BU); index `business_unit_customer_idx` เชื่อมโยงจากการ์ด **Customer** ของหน้า Edit BU หรือจาก [Customers](/th/backstage/customers) response รายละเอียดของ BU รวม `customer` ที่เชื่อมโยงเฉพาะสำหรับผู้เรียกระดับ backstage ทั้งระบบ |
| `description` | `String?` | Yes | — | คำอธิบายแบบข้อความอิสระ (optional) |
| `info` | `Json?` | Yes | — | metadata blob แบบอิสระ; มีเฉพาะใน Prisma — ไม่อยู่บน TS interface `BusinessUnit` อีกแล้ว และ `BusinessUnitEdit.tsx` ไม่เขียนหรืออ่าน สงวนไว้สำหรับการขยาย — ดู §5 |
| **— Status —** | | | | |
| `is_hq` | `Boolean?` | Yes | `true` | ทำเครื่องหมาย BU นี้เป็นหน่วยสำนักงานใหญ่ภายใน cluster ของมัน Uniqueness บังคับที่ชั้น application เท่านั้น — Prisma ไม่ประกาศ `@@unique` บน `(cluster_id, is_hq)` ดังนั้น schema อนุญาตให้มีหลายแฟลก HQ ต่อ cluster ค่าเริ่มต้นของ Prisma คือ `true`; `initialFormData` ของ SPA `BusinessUnitEdit` ตั้งค่าเริ่มต้นเป็น `false` |
| `is_active` | `Boolean?` | Yes | `true` | เมื่อเป็น `false` BU ถือว่า inactive |
| **— Database pool —** | | | | |
| `database_pool_id` | `String? @db.Uuid` | Yes | — | **ใหม่ตั้งแต่ sync ครั้งก่อน** มาแทน `db_connection` (ถูกถอด) FK ไป `tb_database_pool.id` (§2.4) — เซิร์ฟเวอร์ฐานข้อมูลที่ใช้ร่วมกันซึ่ง tenant schema ของ BU นี้อาศัยอยู่ `NULL` หมายถึงยังไม่ได้ตั้งค่า |
| `db_schema` | `String? @db.VarChar` | Yes | — | **ใหม่ตั้งแต่ sync ครั้งก่อน** มาแทน `db_connection` ชื่อ schema ของ BU เองภายในเซิร์ฟเวอร์ของ `database_pool_id` เป็นข้อความอิสระ ตรวจฝั่ง client เทียบกับ pattern ของ Postgres identifier (`^[A-Za-z_][A-Za-z0-9_]{0,62}$`) เมื่อไม่ว่าง — ดู [UI Screens](/th/backstage/business-units/ui-screens) §4 (แท็บ Technical) สำหรับตัวสุ่ม "Generate schema" |
| **— Modules-config —** | | | | |
| `config` | `Json?` | Yes | — | Array ของ object `BusinessUnitConfig` (`{ id?, key, label, datatype?, value? }`); คู่ key/value ที่แก้ไขได้ซึ่งดูแลผ่าน panel config ของ SPA — ดู §5 |
| **— License —** | | | | |
| `default_currency_id` | `String? @db.Uuid` | Yes | — | FK (เชิงตรรกะ ไม่มี Prisma `@relation`) ไปยังสกุลเงินเริ่มต้นของ BU นี้; แสดงผ่านตัวเลือกสกุลเงินใน `BusinessUnitEdit.tsx` |
| `calculation_method` | `enum_calculation_method` | No | `average` | วิธีคิดต้นทุนที่ใช้ตีมูลค่าสินค้าคงคลัง: `average`, `fifo` หรือ `average_per_location` (เพิ่มโดย migration `20260928090000_add_average_per_location_calculation_method`) |
| ~~`max_license_users`~~ | — | — | — | **ถูกถอดแล้ว** ถูก drop จริงโดย migration `20260821000000_drop_bu_max_license_users` ที่นั่งตอนนี้เป็นแถวการซื้อที่มีวันที่ใน `tb_business_unit_license` (§2.3) รวมผ่าน view `v_business_unit_seat` |
| **— Company —** | | | | |
| `branch_no` | `String?` | Yes | — | เลขสาขาภาษีของไทย (สาขา) ของนิติบุคคลของ BU |
| `company_name` | `String?` | Yes | — | ชื่อบริษัทตามกฎหมายของ BU |
| `company_address_line1` | `String?` | Yes | — | ที่อยู่บริษัทบรรทัด 1 |
| `company_address_line2` | `String?` | Yes | — | ที่อยู่บริษัทบรรทัด 2 |
| `company_sub_district` | `String?` | Yes | — | ตำบล/แขวงของบริษัท |
| `company_district` | `String?` | Yes | — | อำเภอ/เขตของบริษัท |
| `company_city` | `String?` | Yes | — | เมืองของบริษัท |
| `company_province` | `String?` | Yes | — | จังหวัดของบริษัท |
| `company_postal_code` | `String?` | Yes | — | รหัสไปรษณีย์ของบริษัท |
| `company_country` | `String?` | Yes | — | ประเทศของบริษัท |
| `company_latitude` | `String?` | Yes | — | ละติจูดของที่อยู่บริษัท (เก็บเป็นข้อความ ไม่ใช่ชนิด numeric/geo) |
| `company_longitude` | `String?` | Yes | — | ลองจิจูดของที่อยู่บริษัท (เก็บเป็นข้อความ ไม่ใช่ชนิด numeric/geo) |
| `company_email` | `String?` | Yes | — | อีเมลของบริษัท |
| `company_tel` | `String?` | Yes | — | หมายเลขโทรศัพท์ของบริษัท |
| `tax_no` | `String?` | Yes | — | เลขประจำตัวผู้เสียภาษีของไทย (เลขภาษี) |
| **— Hotel —** | | | | |
| `hotel_name` | `String?` | Yes | — | ชื่อสถานประกอบการ/โรงแรม (อาจต่างจากชื่อบริษัท) |
| `hotel_address_line1` | `String?` | Yes | — | ที่อยู่โรงแรม/สถานประกอบการบรรทัด 1 |
| `hotel_address_line2` | `String?` | Yes | — | ที่อยู่โรงแรม/สถานประกอบการบรรทัด 2 |
| `hotel_sub_district` | `String?` | Yes | — | ตำบล/แขวงของโรงแรม/สถานประกอบการ |
| `hotel_district` | `String?` | Yes | — | อำเภอ/เขตของโรงแรม/สถานประกอบการ |
| `hotel_city` | `String?` | Yes | — | เมืองของโรงแรม/สถานประกอบการ |
| `hotel_province` | `String?` | Yes | — | จังหวัดของโรงแรม/สถานประกอบการ |
| `hotel_postal_code` | `String?` | Yes | — | รหัสไปรษณีย์ของโรงแรม/สถานประกอบการ |
| `hotel_country` | `String?` | Yes | — | ประเทศของโรงแรม/สถานประกอบการ |
| `hotel_latitude` | `String?` | Yes | — | ละติจูดของที่อยู่โรงแรม/สถานประกอบการ (เก็บเป็นข้อความ ไม่ใช่ชนิด numeric/geo) |
| `hotel_longitude` | `String?` | Yes | — | ลองจิจูดของที่อยู่โรงแรม/สถานประกอบการ (เก็บเป็นข้อความ ไม่ใช่ชนิด numeric/geo) |
| `hotel_email` | `String?` | Yes | — | อีเมลของโรงแรม/สถานประกอบการ |
| `hotel_tel` | `String?` | Yes | — | หมายเลขโทรศัพท์ของโรงแรม/สถานประกอบการ |
| **— Concurrency —** | | | | |
| `doc_version` | `Int` | No | `0` | token สำหรับ optimistic concurrency เพิ่มทั้งแพลตฟอร์ม (35 ตาราง) เมื่อ 2026-07-16 หน้า edit ส่งค่านี้กลับพร้อมทุก `PUT`; การเขียนที่ค่าเก่าจะถูกปฏิเสธด้วย `409` และ SPA โหลด record ใหม่พร้อม toast แจ้งความขัดแย้งแทนที่จะเขียนทับเงียบ ๆ |
| **— Branding —** | | | | |
| `logo_file_token` | `String? @db.VarChar` | Yes | — | file-storage token ของโลโก้สี่เหลี่ยมผืนผ้าของ BU ไม่เคยส่งดิบไปให้ SPA — API resolve เป็น object `logo` แบบ presigned ที่ฝังมา `{ url, expires_at }` (ดู §6 ข้อ 8) `tb_cluster` มีคู่ token เหมือนกันทุกประการ |
| `avatar_file_token` | `String? @db.VarChar` | Yes | — | file-storage token ของ avatar สี่เหลี่ยมจัตุรัสของ BU เส้นทาง resolve เดียวกับโลโก้ (object `avatar` แบบ presigned ที่ฝังมา) |
| **— Formatting & Locale —** | | | | |
| `date_format` | `String?` | Yes | `"yyyy-MM-dd"` | สตริงรูปแบบการแสดงวันที่ที่ใช้ใน UI สินค้าคงคลัง |
| `date_time_format` | `String?` | Yes | `"yyyy-MM-dd HH:mm:ss"` | สตริงรูปแบบการแสดงวันที่-เวลา |
| `time_format` | `String?` | Yes | `"HH:mm:ss"` | สตริงรูปแบบการแสดงเวลาแบบเต็ม |
| `short_time_format` | `String?` | Yes | `"HH:mm"` | สตริงรูปแบบการแสดงเวลาแบบสั้น |
| `long_time_format` | `String?` | Yes | `"HH:mm:ss"` | สตริงรูปแบบการแสดงเวลาแบบยาว (ค่าเริ่มต้นเดียวกับ `time_format`; แยก field ไว้เผื่อต่างกันในอนาคต) |
| `timezone` | `String?` | Yes | `"Asia/Bangkok"` | ตัวระบุ timezone แบบ IANA ของ locale ของ BU |
| `amount_format` | `Json?` | Yes | — | JSON object สำหรับการจัดรูปแบบจำนวนเงิน (เช่น `{"locales":"th-TH","minimumIntegerDigits":2}`) |
| `quantity_format` | `Json?` | Yes | — | JSON object สำหรับการจัดรูปแบบตัวเลขปริมาณ |
| `recipe_format` | `Json?` | Yes | — | JSON object สำหรับการจัดรูปแบบปริมาณในสูตร |
| **— Audit —** | | | | |
| `created_at` | `DateTime? @db.Timestamptz(6)` | Yes | `now()` | Audit: เวลาที่สร้างแถว |
| `created_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้สร้าง |
| `updated_at` | `DateTime? @db.Timestamptz(6)` | Yes | `now()` | Audit: เวลาที่อัปเดตล่าสุด |
| `updated_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้อัปเดตล่าสุด |
| **— Soft-delete —** | | | | |
| `deleted_at` | `DateTime? @db.Timestamptz(6)` | Yes | — | timestamp ของ soft-delete; `NULL` = แถวที่ยังใช้งานอยู่ |
| `deleted_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้ลบ (เก็บตามธรรมเนียม; ไม่มี Prisma `@relation`) |

**Constraints — อ่านก่อนเชื่อบรรทัด Prisma `@@unique` ด้านล่าง:**
- `@id` บน `id`
- `@@unique([cluster_id, code, deleted_at], map: "business_unit_cluster_code_deleted_at_u")` — **ประกาศไว้แต่ไม่มีผลจริงกับแถวที่ยังใช้งาน** คอมเมนต์ใน schema เอง (เหนือ model นี้โดยตรง) เตือนว่าอย่าอ่านเป็น "code ไม่ซ้ำต่อ cluster ในกลุ่มแถวที่ active": unique index ของ Postgres ถือว่า `NULL <> NULL`, index นี้ไม่ได้ประกาศ `NULLS NOT DISTINCT` และ `deleted_at` ของทุกแถวที่ active เป็น `NULL` — ดังนั้นไม่มีสองแถว active ที่ใช้ `(cluster_id, code)` ร่วมกันจะชนกับ index *นี้* constraint ที่แท้จริงคือ partial-unique index สองตัวด้านล่าง ซึ่งมีอยู่ใน SQL ของ migration เท่านั้น เพราะ Prisma เขียนคำสั่ง `WHERE` ภายใน `@@unique` ไม่ได้ และ `prisma db pull` มองไม่เห็น:
  - **`business_unit_code_global_u`** — `(code) WHERE deleted_at IS NULL` เพิ่มโดย migration `20260904000000_business_unit_code_global_unique` **`code` unique ทั้งแพลตฟอร์ม ไม่ใช่เฉพาะภายใน cluster** — ย้อนกลับพฤติกรรมที่ sync ครั้งก่อนบันทึกไว้
  - **`business_unit_cluster_name_u`** — `(cluster_id, name) WHERE deleted_at IS NULL` เพิ่มโดย migration `20260904010000_business_unit_cluster_name_unique` `name` ของ BU ต้อง unique ภายใน cluster ของตัวเองในกลุ่มแถวที่ยังใช้งาน; การละเมิดคืน `BUSINESS_UNIT_ALREADY_EXISTS` (409) ทั้งตอน create และ update
- FK: `cluster_id` → `tb_cluster.id` (NoAction / NoAction) — Prisma relation `tb_cluster`
- FK: `database_pool_id` → `tb_database_pool.id` (NoAction / NoAction) — Prisma relation `tb_database_pool`, nullable
- FK: `created_by_id` → `tb_user.id` (NoAction / NoAction) — Prisma named relation `"tb_business_unit_created_by_idTotb_user"`
- FK: `updated_by_id` → `tb_user.id` (NoAction / NoAction) — Prisma named relation `"tb_business_unit_updated_by_idTotb_user"`

**Indexes:**
- `@@index([cluster_id, deleted_at])` — map `"business_unit_cluster_deleted_at_idx"` — รองรับการแสดงรายการ BU ในขอบเขต cluster
- `@@index([code, deleted_at])` — map `"business_unit_code_deleted_at_idx"` — รองรับการค้นหาด้วย code
- `@@index([cluster_id, code, deleted_at])` — map `"business_unit_cluster_code_deleted_at_idx"` — แบบ composite; ซ้อนทับกับ unique constraint (ที่ไม่มีผล) แต่คงไว้เป็น index แบบ explicit เพื่อประโยชน์ของ query planner
- `@@index([database_pool_id])` — map `"business_unit_database_pool_idx"` — ใหม่ รองรับการค้นหาทิศทาง pool→BU

### 2.2 (ถูกถอด) `tb_business_unit_tb_module`

ตาราง join การเปิดใช้โมดูลนี้และ catalog `tb_module` ถูก drop โดย migration `20260818000000_license_model`; ตอนนี้ entitlement ของโมดูล/feature ถูกถือโดย licence ledger (§2.3 และ [Licenses](/th/backstage/licenses)) คงเลขหัวข้อไว้เพื่อให้ cross-reference `§2.3`/`§2.4` ที่มีอยู่ยังใช้ได้

### 2.3 `tb_business_unit_license` — ใหม่ ledger ที่นั่งรายต่อ BU

มาแทนจำนวนเต็มเดียว `max_license_users` ด้วยแถวที่นั่งที่มีวันที่และซื้อแยกรายครั้ง — หนึ่งแถวต่อการซื้อที่นั่งหนึ่งครั้ง ไม่ใช่หนึ่งแถวต่อ BU นี่คือตารางเบื้องหลังแท็บ **Licenses** ของหน้า edit (แท็บของตัวเองตั้งแต่ PR #276 แยกออกจากแท็บ Users — ดู [UI Screens](/th/backstage/business-units/ui-screens) §4) และเบื้องหลัง `sumActiveLicenses()`/`licenseStatus()` (`src/utils/buLicense.ts`) ซึ่งทั้งตัวเลข "Max users" แบบอ่านอย่างเดียวของแท็บ General และแท็บ Licenses เรียกใช้

| Field | Prisma Type | Nullable | Default | คำอธิบาย |
| ----- | ----------- | -------- | ------- | -------- |
| `id` | `String @db.Uuid` | No | `gen_random_uuid()` | Primary key |
| `license_number` | `String @db.VarChar` | No | — | ระบบออกให้ รูปแบบ `SEAT-YYMM-####`; แก้ไขไม่ได้หลังสร้าง Uniqueness บังคับด้วย partial unique index ใน SQL ของ migration เท่านั้น (`(license_number) WHERE deleted_at IS NULL`) — กับดัก NULL-vs-NULL เดียวกับ `code` ข้างต้น; เขียนเป็น Prisma `@@unique` ไม่ได้ |
| `business_unit_id` | `String @db.Uuid` | No | — | FK ไป `tb_business_unit.id` — BU ที่การซื้อที่นั่งนี้เป็นของ |
| `licensed_users` | `Int @db.Integer` | No | — | จำนวนที่นั่งที่แถวการซื้อหนึ่งแถวนี้ให้ |
| `start_date` | `DateTime @db.Timestamptz(6)` | No | — | วันเริ่มครอบคลุม |
| `end_date` | `DateTime @db.Timestamptz(6)` | No | — | วันสิ้นสุดการครอบคลุม แถว "active" เมื่อ `now()` อยู่ใน `[start_date, end_date]` รวมทั้งสองปลาย (`licenseStatus()` ใน `buLicense.ts` ตรงกับ `now() >= start_date AND now() <= end_date` ของ view `v_business_unit_seat`) |
| `reference_no` | `String?` | Yes | — | การอ้างอิงภายนอกแบบข้อความอิสระ (เลข PO, id สัญญา) |
| `note` | `String?` | Yes | — | ข้อความอิสระ สคริปต์ backfill ใส่คำนำหน้า `migrated` ให้แถวที่ migrate มา — `isMigratedPlaceholder()` ของ SPA ตรวจคำนำหน้านั้นเพื่อติดธงแถวที่ยังไม่ได้ตั้งวันที่จริง |
| `doc_version` | `Int @default(0)` | No | `0` | ตัวนับ optimistic-lock; การเรียก `update`/`cancel` ต้องส่งค่านี้กลับ |
| (คอลัมน์ audit + soft-delete) | — | Yes | — | trio มาตรฐาน `created_*`/`updated_*`/`deleted_*` |

**ที่นั่ง vs. โควตา — อย่าสับสนระหว่างสอง licence ledger ที่แตะโมดูลนี้:** `tb_business_unit_license` (ตารางนี้) นับ **ที่นั่งผู้ใช้ของ BU หนึ่ง** รวมทุกแถวที่ active ในปัจจุบัน ไม่เกี่ยวกับ `tb_cluster_license` (บันทึกจากฝั่ง cluster ใน [clusters data-model](/th/backstage/clusters/data-model) §2) ซึ่งนับ **จำนวน BU ที่ cluster ถือได้** — มิติที่ต่างกันโดยสิ้นเชิง หนึ่งแถวต่อการซื้อโควตาที่ชนะของ cluster อ่านผ่าน `v_cluster_bu_cap`/`v_cluster_bu_quota` หน้า edit ของ BU แสดงทั้งสองตัวเลขในที่ต่างกัน: โควตา BU ของ cluster (`bu_cap`/`bu_used` ตรวจเป็น pre-flight ตอน create — หมายเหตุ uniqueness ของ `code` ใน §2.1 ไม่เกี่ยวข้องกับเรื่องนี้) และจำนวนที่นั่งของ BU นี้เอง

**Relationships:**
- FK: `business_unit_id` → `tb_business_unit.id` (NoAction / NoAction) — Prisma relation `tb_business_unit`

**Indexes:**
- `@@index([business_unit_id, deleted_at])` — map `"bu_license_bu_deleted_at_idx"`
- `@@index([end_date])` — map `"bu_license_end_date_idx"` — รองรับการสแกนตาม threshold การหมดอายุ

**พื้นผิวอ่าน/เขียนของ SPA:** `businessUnitLicenseService.ts` — `getAll(buId)` (ซ้อนอยู่ใต้ BU), `create`/`update`/`delete` การสร้างและแก้ไขแถว licence ทำบนฟอร์มเต็มหน้าที่ `/licenses/subscriptions/new` และ `/licenses/seats/...` (โมดูล [licenses](/th/backstage/licenses)) — แท็บ Licenses ของหน้า edit BU เป็น **สรุปแบบอ่านอย่างเดียว + ลิงก์** ไม่ใช่ตัวแก้ไขในหน้า; ดู [UI Screens](/th/backstage/business-units/ui-screens) §4

### 2.4 `tb_database_pool` (อ้างอิง) — ใหม่ มาแทน `db_connection`

BU ไม่เป็นเจ้าของ credential ของฐานข้อมูลอีกต่อไป แต่ชี้ไปยัง record เซิร์ฟเวอร์ฐานข้อมูลที่ใช้ร่วมกันซึ่งแพลตฟอร์มดูแลผ่าน `database_pool_id` และระบุเพียงชื่อ `db_schema` ของตัวเองภายในเซิร์ฟเวอร์นั้น ตารางนี้เป็นของโมดูล `database-pools` (`/backstage/database-pools`, permission `database_pool.read`/`database_pool.manage`) — บันทึกที่นี่เพียงเท่าความลึกที่ผู้อ่าน Business Units ต้องการ; โมดูลเต็มอยู่นอกขอบเขตของหน้านี้

| Field | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | -------- |
| `id` | `String @db.Uuid` | No | Primary key |
| `name` | `String @db.VarChar` | No | ชื่อที่ operator ตั้ง — แต่ **ตั้งจากหน้านี้ไม่ได้**: แท็บ Technical ของ BU เสนอเพียง `<select>` ของ pool ที่มีอยู่แล้ว (`PoolPicker` ใน `DatabaseConnectionSection.tsx` โหลดผ่าน `databasePoolService.getAll()`); pool ตั้งชื่อได้เฉพาะบนฟอร์ม create ของตัวเองในโมดูล [Database Pools](/th/backstage/database-pools) ตามธรรมเนียมปัจจุบันไม่ได้มาจาก DSN — pool ที่สร้างอัตโนมัติจากการ import `db_connection` แบบเก่าถูกตั้งชื่อตาม DSN ของตัวเอง ซึ่ง helper `isDerivedName()` ของ SPA ตรวจพบเพื่อไม่ให้พิมพ์สตริงเดียวกันซ้ำสองครั้ง |
| `description` | `String?` | Yes | คำอธิบายแบบ optional |
| `host` | `String @db.VarChar` | No | hostname ของเซิร์ฟเวอร์ DB — **ไม่เคย render บนหน้า edit ของ Business Units**; มองเห็นได้เฉพาะ session ที่ถือ `database_pool.read` บนหน้าจอ Database Pools เอง |
| `port` | `Int @default(5432)` | No | พอร์ตของเซิร์ฟเวอร์ DB |
| `database` | `String @db.VarChar` | No | ชื่อฐานข้อมูลบนเซิร์ฟเวอร์นั้น |
| `username` | `String @db.VarChar` | No | username ของการเชื่อมต่อ |
| `password` | `String @db.VarChar` | No | ciphertext จาก `encryptSecret()` ของ backend — ไม่เคยออกจาก service ผ่าน API ในรูปแบบใด ๆ |
| `is_active` | `Boolean @default(true)` | No | pool ที่ inactive ยังเลือกได้บน BU ที่ชี้ไปที่มันอยู่แล้ว (เพื่อไม่ให้ตัวเลือกทิ้งค่าที่ผูกไว้เงียบ ๆ) แต่ถูกตัดออกจากรายการตัวเลือก "assign a new BU" |
| `doc_version` / audit / soft-delete | — | — | รูปร่างเดียวกับทุกตารางของแพลตฟอร์ม |

**ความสัมพันธ์:** `tb_business_unit.database_pool_id` → `tb_database_pool.id` หนึ่ง pool รองรับหลาย BU (แต่ละ BU มี `db_schema` ของตัวเอง) **Indexes:** `@@index([deleted_at])`

**สิ่งที่หน้า edit ของ Business Units แสดงจริง:** view แบบอ่านอย่างเดียว (`DatabaseConnectionSection.tsx`) และ picker แสดงเพียง **ชื่อ** ของ pool และ **schema** ของ BU นี้ — host/port/username/password ตั้งใจไม่ถูก fetch เข้า state ของหน้านี้เลย แม้ในโหมด edit session ที่ไม่มี `database_pool.read` เห็นชื่อ+schema เหมือนกัน (response ของ BU ฝัง `database_pool: { id, name }` ไว้โดยตรง) แต่เปิด pool picker เพื่อเปลี่ยนไม่ได้ — ดู [UI Screens](/th/backstage/business-units/ui-screens) §4

### 2.5 `tb_user_tb_business_unit` (มุมมองฝั่ง BU)

ตารางฟิลด์เต็มของ `tb_user_tb_business_unit` บันทึกไว้ที่ [users data-model](/th/backstage/users/data-model) §2.3 จากมุมมองของ business unit ประเด็นสำคัญคือ:

- **FK `business_unit_id`** — `String? @db.Uuid` (nullable), FK ไป `tb_business_unit.id` พร้อม `onDelete: NoAction, onUpdate: NoAction` การลบ BU ไม่ลบแถว join อัตโนมัติ — ต้อง cleanup ที่ชั้น application
- **`role`** — `enum_user_business_unit_role` (non-nullable, default `user`) บันทึก role ต่อ BU ของการมอบหมาย user-BU นี้: `admin` หรือ `user` role นี้เป็นอิสระจาก RBAC assignment ระดับแพลตฟอร์มบนบัญชี user ([rbac](/th/backstage/rbac)) และจาก `enum_cluster_user_role` บน `tb_cluster_user` ดู §4 สำหรับนิยาม enum เต็ม
- **`is_default`** — `Boolean?` (default `false`) ทำเครื่องหมาย BU เป็นค่าเริ่มต้นของ user; แอปสินค้าคงคลังพา user ไปที่ BU เริ่มต้นตอน login ควรมีเพียงหนึ่ง BU ต่อ user ที่ `is_default = true` ในเวลาเดียวกัน; unique constraint ไม่บังคับเรื่องนี้ — เป็นธรรมเนียมระดับ application
- **`is_active`** — `Boolean?` (default `true`) flag สถานะการใช้งานของการมอบหมาย
- **กฎ Cluster-scoping** — dialog Add BU ในหน้าจอ edit ของ user (`UserEdit.tsx`) กรองรายการ BU ที่เลือกได้ให้เหลือเฉพาะ BU ที่ `cluster_id` ตรงกับ cluster ที่ user สังกัดอยู่แล้ว (ผ่าน `tb_cluster_user`) การจำกัด scope นี้บังคับที่ชั้น application ไม่ใช่เป็น FK constraint — `tb_user_tb_business_unit` ไม่มีคอลัมน์ `cluster_id` ใน Prisma
- **`frees_seat` (เฉพาะ SPA, field ที่ backend ส่งหรือไม่ก็ได้)** — ไม่ใช่คอลัมน์ Prisma; boolean แบบ optional ที่ backend แนบมากับแถว user เมื่อมี อ่านโดย `BUUser.frees_seat` ใน SPA เมื่อ user active แต่ `frees_seat === false` dialog edit/remove บนแท็บ Users จะเตือนว่าการลบเขาที่นี่จะไม่คืนที่นั่งของ cluster (badge "Shared" รายแถวถูกถอดในการปรับ UI รอบ 2026-10) — user มีสมาชิกภาพมากกว่าหนึ่ง BU ภายใน cluster เดียวกัน ดังนั้นการ deactivate เขาที่นี่อย่างเดียวจะไม่คืนที่นั่งเข้า pool ที่ใช้ร่วมกันของ cluster การเป็น `optional` (ไม่ใช่ `false`) สำคัญ: `undefined` หมายถึง backend ในสภาพแวดล้อมนี้ยังไม่ปล่อย field นี้ และ SPA ชัดเจนว่าไม่เดาในกรณีนั้น
- **`seat_released_at`** — `DateTime? @db.Timestamptz(6)` ใหม่ 2026-10-27 (migration `20261027090000_add_user_bu_seat_released_at`) ถูกประทับโดย action **Release seat** ของ cluster ซึ่งตั้ง `is_active = false` ด้วย; **Restore seat** re-activate เฉพาะ link ที่มีตราประทับ ดู [Clusters — UI Screens](/th/backstage/clusters/ui-screens) §4.4
- **Unique constraint** — `@@unique([user_id, business_unit_id, deleted_at])` — map `"user_businessunit_user_business_unit_deleted_at_u"` — อนุญาตให้มอบหมาย user กลับเข้า BU ได้หลังจากการมอบหมายเดิมถูก soft-delete

### 2.6 `tb_business_unit_note` — บันทึกภายในของเจ้าหน้าที่ (ใหม่ 2026-10-26)

เพิ่มโดย migration `20261026160000_add_business_unit_note` (บรรทัด 311 ของ schema) บันทึกอิสระและไฟล์แนบที่เจ้าหน้าที่ Backstage ทิ้งไว้บน BU; **tenant ไม่เห็นเลย** ตารางคู่ฝั่ง cluster คือ `tb_cluster_note` ([Clusters — Data Model](/th/backstage/clusters/data-model) §2.6) และทั้งสองใช้รูปร่างเดียวกัน

| Field | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | -------- |
| `id` | `String @db.Uuid` | No | Primary key |
| `business_unit_id` | `String @db.Uuid` | No | FK ไป `tb_business_unit.id` (`NoAction`/`NoAction`) |
| `message` | `String?` | Yes | ข้อความของบันทึก (บันทึกอาจมีแต่ไฟล์แนบ) |
| `attachments` | `Json @default("[]") @db.JsonB` | No | array ของ `{ fileName, fileToken, contentType, size?, uploaded_at, uploaded_by_id, removed_at?, removed_by_id? }`; การลบไฟล์เดียวจะตั้ง `removed_at` แทนการลบ element |
| `doc_version` | `Int @default(0)` | No | Optimistic lock; `PATCH` ต้องส่งค่านี้ |
| audit trio + soft delete | — | Yes | `created_*`, `updated_*`, `deleted_*` |

**Index:** `(business_unit_id, deleted_at, created_at DESC)` Permission `bu_note.view` / `bu_note.manage` — ดู [UI Screens](/th/backstage/business-units/ui-screens) §4.8

## 3. Relationships

```
tb_business_unit  M ─── 1  tb_cluster                         (via tb_business_unit.cluster_id)
tb_business_unit  M ─── 1  tb_database_pool                   (via tb_business_unit.database_pool_id, nullable)
tb_business_unit  1 ─── M  tb_business_unit_note              (internal staff notes, §2.6)
tb_business_unit  1 ─── M  tb_business_unit_license            (per-BU seat purchases)
tb_business_unit  1 ─── M  tb_business_unit_interface_license  (per-BU interface licences, one kind='interface' group each)
tb_business_unit  1 ─── M  tb_user_tb_business_unit    M ─── 1  tb_user
tb_business_unit  1 ─── M  tb_subscription_bu                  (billing, out of scope)
tb_business_unit  1 ─── M  tb_application_role                 (application roles, out of scope)
tb_business_unit  self-FK  created_by_id, updated_by_id  → tb_user.id  (audit relations)
```

ทิศทางของ FK (ทั้งหมดเป็น `onDelete: NoAction, onUpdate: NoAction` เว้นแต่ระบุไว้):

- `tb_business_unit.cluster_id` → `tb_cluster.id`
- `tb_business_unit.database_pool_id` → `tb_database_pool.id` (nullable — BU อาจยังไม่ได้กำหนด pool)
- `tb_business_unit.created_by_id` → `tb_user.id` — Prisma named relation `"tb_business_unit_created_by_idTotb_user"`
- `tb_business_unit.updated_by_id` → `tb_user.id` — Prisma named relation `"tb_business_unit_updated_by_idTotb_user"`
- `tb_business_unit_note.business_unit_id` → `tb_business_unit.id`
- `tb_business_unit_license.business_unit_id` → `tb_business_unit.id`
- `tb_business_unit_interface_license.business_unit_id` → `tb_business_unit.id`; FK อีกตัวของมัน `license_feature_group_id` → `tb_license_feature_group.id` เป็นเส้นทางเดียวจาก BU ไปยัง catalog ของ licence ที่ไม่ผ่าน `tb_subscription_bu`
- `tb_user_tb_business_unit.business_unit_id` → `tb_business_unit.id`

หมายเหตุ: `deleted_by_id` บน `tb_business_unit` เก็บเป็น `String? @db.Uuid` ตามธรรมเนียมแต่ **ไม่ได้** ประกาศเป็น `@relation` ของ Prisma — FK ไม่ถูกบังคับที่ระดับฐานข้อมูลสำหรับเส้นทางการลบ สอดคล้องกับรูปแบบที่ใช้ทั่ว platform schema

หมายเหตุ: `default_currency_id` บน `tb_business_unit` เป็นการอ้างอิงเชิงตรรกะไปยัง catalog สกุลเงินแต่ไม่มี directive `@relation` ของ Prisma — บังคับที่ชั้น application เท่านั้น

## 4. Enums

### `enum_user_business_unit_role` — 2 ค่า

อยู่บน `tb_user_tb_business_unit.role` ควบคุมสิ่งที่ user ทำได้ภายใน business unit หนึ่ง ๆ orthogonal กับทั้ง RBAC assignment ระดับแพลตฟอร์มบนบัญชี user ([rbac](/th/backstage/rbac) — ซึ่งมาแทน enum `backstage_role` ที่ถูกถอด) และ `enum_cluster_user_role` บน `tb_cluster_user` — แกน role ถูกประเมินแยกจากกัน enum นี้ยังบันทึกไว้ที่ [users data-model](/th/backstage/users/data-model) §4 — นำมาสรุปซ้ำที่นี่สำหรับผู้อ่านที่มาจากโมดูล business-units

| ค่า | ความหมาย |
| --- | -------- |
| `admin` | ผู้ดูแลระดับ BU; จัดการการตั้งค่าและการดำเนินงานสินค้าคงคลังของ BU ได้ |
| `user` | สมาชิก BU ทั่วไป; เข้าถึงเชิงปฏิบัติการใน workflow สินค้าคงคลังของ BU |

### `enum_calculation_method` — 3 ค่า

อยู่บน `tb_business_unit.calculation_method` กำหนดวิธีคิดต้นทุนที่ระบบสินค้าคงคลังใช้คำนวณต้นทุนสินค้าของ BU นี้

| ค่า | ความหมาย |
| --- | -------- |
| `average` | วิธีต้นทุนถัวเฉลี่ยถ่วงน้ำหนัก (ค่าเริ่มต้น) การรับสินค้าแต่ละครั้งปรับต้นทุนเฉลี่ยสะสมของรายการสินค้าคงคลัง |
| `fifo` | วิธีเข้าก่อนออกก่อน การเบิกจ่ายคิดต้นทุนตามราคาของ layer สต็อกที่เก่าที่สุด |
| `average_per_location` | ต้นทุนถัวเฉลี่ยเคลื่อนที่ที่เก็บรายต่อสถานที่จัดเก็บ (เพิ่ม 2026-09-28) `<select>` Calculation Method ของ SPA มีตัวเลือกนี้ (label จาก `common.option.averagePerLocation`) |

ค่าเริ่มต้นคือ `average` สองค่าแรกตรงกับวิธีคิดต้นทุนที่บันทึกไว้ใน Carmen Blue ERP ([calculation-methods](/th/inventory/costing/calculation-methods))

## 5. คอลัมน์ JSON `config` และ `info`

สองคอลัมน์ JSON นี้ต่างกันทั้งโครงสร้างและความสามารถในการแก้ไข: `config` เก็บ array ที่มีชนิดและ SPA แก้ไขได้ของคู่ key/value ที่ operator กำหนด; `info` เป็นคอลัมน์ `Json?` ที่ไม่มีโครงสร้างและไม่มีเส้นทางแก้ไขใน SPA สะท้อนรูปแบบที่ไม่ได้ใช้งานเดียวกับ `tb_cluster.info`

### `config` — คู่ key/value ที่ operator กำหนด

`config` เก็บเป็น `Json?` ใน Prisma และมีชนิดเป็น `BusinessUnitConfig[] | null` ใน SPA (`src/types/index.ts`) interface `BusinessUnitConfig` มี shape ดังนี้:

```
BusinessUnitConfig {
  id?:       string      -- optional; row identifier if persisted
  key:       string      -- config key name (operator-defined)
  label:     string      -- display label shown in the SPA config panel
  datatype?: string      -- optional type hint (not enforced) — string/number/boolean/date/enum/json
  value?:    unknown     -- the config value
}
```

SPA แสดงเป็นรายการที่แก้ไขได้บนแท็บ Technical ของหน้า edit: operator เพิ่มแถวได้ (object `{ key, label, datatype, value }` ที่ว่างจะถูกต่อท้าย), แก้ field รายตัว และลบแถว namespace ของ key เปิดกว้างโดยสิ้นเชิง — ไม่มีชุด key ที่รู้จักตายตัวประกาศไว้ทั้งใน Prisma schema หรือนิยามชนิดของ SPA ตอน save `buildPayload()` เก็บเฉพาะแถวที่ทั้ง `key` และ `label` ไม่ว่าง

เพราะ key เป็นสิ่งที่ operator กำหนด หน้านี้จึงไล่รายการออกมาไม่ได้ หากทีมของคุณใช้ key `config` เฉพาะ (เช่น สำหรับการตั้งค่าปีงบประมาณ, flag ราคารวมภาษี หรือ credential ของ integration) ให้บันทึกไว้ใน runbook การดำเนินงานของ BU

### `info` — metadata blob แบบอิสระ

`info` เก็บเป็น `Json?` ใน Prisma แต่ **ไม่มีการแสดงใน SPA เลย**: field ถูกถอดจาก TS interface `BusinessUnit` (เดิมปรากฏเป็น `info?: unknown`) และไม่มีเส้นทางแก้ไขใน `BusinessUnitEdit.tsx` หรือ section ที่แยกออกมา — SPA ไม่อ่านหรือเขียน key ใดใต้ `info` ของ BU คอลัมน์ดูเหมือนสงวนไว้สำหรับการขยายในอนาคต คล้ายกับคอลัมน์ `info Json? @db.Json` บน `tb_cluster` ซึ่งบันทึกไว้เป็น metadata blob แบบอิสระที่ยังไม่มีโครงสร้าง key ที่บันทึกไว้เช่นกัน

## 6. Divergences จาก shape ของ carmen-backstage SPA

interface `BusinessUnit` ใน `../carmen-backstage/src/types/index.ts` และ interface `BusinessUnitFormData` ใน `../carmen-backstage/src/pages/businessUnitEdit/types.ts` ถูกเปรียบเทียบกับ Prisma model `tb_business_unit` ปัจจุบัน

| # | รายการ | Prisma มี | SPA คาดหวัง | หมายเหตุ |
| - | ------ | --------- | ----------- | -------- |
| 1 | `cluster_name` | ไม่มีบน `tb_business_unit` | `cluster_name?: string` บน interface `BusinessUnit` | ชื่อสำหรับแสดงผลของ cluster ที่ API resolve ให้; Prisma model มีเพียง `cluster_id` ไม่อยู่ใน `BusinessUnitFormData` — เป็น field แสดงผลแบบอ่านอย่างเดียว |
| 2 | Audit columns | `created_at`/`created_by_id`, `updated_at`/`updated_by_id`, `deleted_at`/`deleted_by_id` (คอลัมน์แบบ flat, ID ดิบ) | object `audit` แบบ nested — `audit.created`, `audit.updated`, `audit.deleted` แต่ละตัวเป็น `AuditEntry` `{ at, id, name, avatar }` | API resolve FK `_id` เป็นชื่อ actor และจัดกลุ่มทั้งหมดไว้ใต้ `audit` ทั้งหน้า list และหน้า edit อ่านทุกค่า audit ผ่าน helper `normalizeAudit()` ที่ใช้ร่วมกันแล้ว ซึ่งลอง shape แบบ nested ก่อนและ fallback ไปแบบ flat เก่าเฉพาะเมื่อค่า nested ไม่มีหรือว่าง — ไม่เคยกลับกัน |
| 3 | `max_license_users` | **คอลัมน์ถูก drop** — ไม่มีอยู่ | ไม่มีบน `BusinessUnit`; ไม่มีใน `BusinessUnitFormData` | ถูกถอดทั้งสองฝั่งตั้งแต่ sync ครั้งก่อน (รายการนี้เดิมเป็น divergence ระหว่าง form-string กับ Prisma Int; ตัว divergence เองไม่มีอีกเพราะ field หายไปแล้ว) ดู §1 และ §2.3 |
| 4 | `amount_format` / `quantity_format` / `recipe_format` | `Json?` (JSON object) | มีชนิดเป็น `string?` บน interface `BusinessUnit`; `string` ใน `BusinessUnitFormData` | SPA serialise JSON object เหล่านี้เป็นสตริงสำหรับ input ข้อความธรรมดา (helper `toJsonString()`) และ parse กลับก่อนเรียก API interface อ่าน `BusinessUnit` ระบุชนิดเป็น `string?` แทน `Json` ซึ่งสะท้อน shape บน wire ที่ serialise แล้ว ไม่ใช่ shape การเก็บของ Prisma |
| 5 | `db_connection` | **คอลัมน์ถูก drop** — ไม่มีอยู่ | ไม่มี; แทนที่ด้วย `database_pool_id: string` / `db_schema: string` บน `BusinessUnitFormData` และ `database_pool_name: string` (แสดงผลอย่างเดียว ไม่ส่งกลับ) | **การเปลี่ยนแปลงเชิงโครงสร้าง ไม่ใช่ divergence ของรูปแบบค่า** BU ไม่ถือ field credential ของฐานข้อมูลเลยอีกต่อไป — ดู §1 และ §2.4 `objectToDbFields`/`dbFieldsToObject`/`SAFE_DB_CONNECTION_KEYS` และ endpoint เปิดเผยรหัสผ่านแบบมี guard ที่บันทึกไว้ใน sync ครั้งก่อนไม่มีอยู่ที่ใดใน SPA อีกแล้ว |
| 6 | `config` | `Json?` | `config?: BusinessUnitConfig[] | null` บน `BusinessUnit`; `config: BusinessUnitConfig[]` ใน `BusinessUnitFormData` | คอลัมน์ JSON เดียวที่มีชนิด TS แบบมีโครงสร้าง; การอ่านและเขียนเชิงโปรแกรมควรใช้ `BusinessUnitConfig[]` จาก `src/types/index.ts` แทน `Json` ดิบหรือ `unknown` ตัวเลือก Data Type เสนอ `enum` ควบคู่กับ `string`/`number`/`boolean`/`date`/`json` — ไม่ใช่ constraint ระดับ Prisma แยกต่างหาก เป็นเพียง hint ของ UI ที่เก็บใน `datatype` |
| 7 | `info` | `Json?` | ไม่มี | ถูกถอดจาก interface อ่าน `BusinessUnit` (เดิม `info?: unknown`); ไม่เคยอยู่ใน `BusinessUnitFormData` คอลัมน์ที่มีเฉพาะใน Prisma และไม่มีเส้นทางใน SPA — ดู §5 |
| 8 | Branding | `logo_file_token`, `avatar_file_token` (storage token แบบ `String? @db.VarChar`) | `logo?: PresignedImage \| null`, `avatar?: PresignedImage \| null` — object ที่ฝังมา `{ url, expires_at }` บน response แบบ list และ detail | response แบบอ่านไม่เคยมี token ดิบ รูปภาพถูกเขียนผ่าน endpoint multipart เฉพาะ (`POST /api-system/business-units/:id/logo` ด้วย form field `logo`, `POST /api-system/business-units/:id/avatar` ด้วย form field `avatar`) ซึ่งแต่ละตัวคืน `{ file_token, url, expires_at }`; payload `PUT` ปกติไม่มี field ของ branding |
| 9 | `doc_version` | `Int @default(0)` | `doc_version?: number` บน `BusinessUnit` | ตรงกัน ไม่ใช่ divergence — ทั้งสองฝั่งมีตัวนับ optimistic-lock (เพิ่ม 2026-07-16) |
| 10 | `code` | `String @db.VarChar(30)` ไม่มี `@default` — ผู้เรียก (หรือ generator) ต้องส่งมา | `code: string` บน `BusinessUnit`; **ไม่มีใน payload ของ create, ถูกตัดออกจาก payload ของ update** | `buildPayload()` ของ `BusinessUnitEdit.tsx` ลบ `code` โดยไม่มีเงื่อนไขก่อนทุกการ submit — แพลตฟอร์มกำหนดให้ตอน create และเพิกเฉยค่าใด ๆ ที่ส่งมาตอน update ฟอร์มยังแสดงมัน (แบบอ่านอย่างเดียว) เมื่อมี BU อยู่แล้ว ดู §2.1 |
| 11 | `perpage_format` | **คอลัมน์ถูก drop** (migration `20260928100000_drop_business_unit_perpage_format`) | ถูกถอดจาก `BusinessUnit`/`BusinessUnitFormData`; section Number Formats ไม่แสดง field Per Page อีกและ `buildPayload()` วนเฉพาะ `amount_format`/`quantity_format`/`recipe_format` | ตรงกัน API client เก่าที่ยังส่ง `perpage_format` เป็นเรื่องของ backend ไม่ใช่ SPA |
| 12 | แถว `attachment.*` ใน `config` | รายการธรรมดาใน array JSON `config` | `readAttachmentPolicy()` / `setAttachmentPolicy()` ปฏิบัติต่อ key `attachment.allowed_types` (JSON array) และ `attachment.max_size_mb` (number) เป็นพิเศษ; รายการ Configuration ทั่วไปซ่อนมัน | gateway ปฏิเสธ key ใด ๆ ที่ขึ้นต้นด้วย `attachment.` ที่เขียนจากฝั่ง tenant (`PUT/PATCH api/business-units`) — เฉพาะ SPA นี้เท่านั้นที่ตั้งได้ ดู [UI Screens](/th/backstage/business-units/ui-screens) §4.4 |

field identity หลัก, ข้อมูลโรงแรม, ข้อมูลบริษัท, format, locale และ soft-delete ทั้งหมดตรงกันระหว่าง Prisma และ shape ของ SPA เช่นเดียวกับตัวนับ `doc_version` (ข้อ 9) การถอดเชิงโครงสร้างสองรายการ (ข้อ 3 และ 5) เป็นการเปลี่ยนแปลงที่สำคัญที่สุดตั้งแต่ sync ครั้งก่อน — สิ่งใดที่เขียนไว้กับ shape เก่าของ `max_license_users`/`db_connection` ต้องสืบหาใหม่จาก §2.3/§2.4 แทน

## 7. References

- ตรวจซ้ำกับ `carmen-turborepo-backend` `0439c1646` (2026-12-02): `tb_business_unit.customer_id`, migration `20261106090000_bu_alias_trim_to_3`

**หลัก (source of truth):**
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` (HEAD `c9d788829`, 2026-10-27) — `model tb_business_unit` (213), `model tb_business_unit_note` (311), `model tb_business_unit_license` (1395), `model tb_database_pool` (1713), `model tb_user_tb_business_unit` (826), `enum enum_user_business_unit_role`, `enum enum_calculation_method` เลขบรรทัดในไฟล์นี้เปลี่ยนบ่อย (model ของ licensing เพิ่มขึ้นเรื่อย ๆ) — ให้ค้นด้วยชื่อ model แทนการเชื่อเลขบรรทัดที่จำไว้
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/migrations/20260821000000_drop_bu_max_license_users/` — drop `max_license_users`
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/migrations/20260904000000_business_unit_code_global_unique/` และ `.../20260904010000_business_unit_cluster_name_unique/` — partial-unique index สองตัวที่บังคับ uniqueness ของ code/name จริง (§2.1 Constraints)
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/business-unit/business-unit.service.ts` — `createBusinessUnit()`: การตรวจ pre-flight โควตา BU, guard กันการส่งซ้ำที่ใช้ name เป็น key และ loop ลองใหม่ของการสร้าง `code`
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/business-unit/business-unit-code.helper.ts` — `generateBusinessUnitCode()` (Crockford base32, 8 ตัวอักษร, ใช้ `randomBytes`)

**รอง (shape ฝั่ง consumer):**
- `../carmen-backstage/src/pages/BusinessUnitEdit.tsx` — ตัวประสานงาน: state ของแท็บ, `buildPayload` (ตัด `code`, diff `database_pool_id`/`db_schema` กับ snapshot ที่บันทึกล่าสุดก่อนรวมเข้าไป), การเดินสาย `doc_version`, handler อัปโหลดโลโก้/avatar, gate ยืนยันการชี้ pool ใหม่
- `../carmen-backstage/src/pages/businessUnitEdit/types.ts` — interface `BusinessUnitFormData` และค่าเริ่มต้น `initialFormData`
- `../carmen-backstage/src/pages/businessUnitEdit/BusinessUnitLicensesCard.tsx`, `useLicenseLedger` (`src/pages/licenses/useLicenseLedger.ts`), `src/utils/buLicense.ts` (`licenseStatus`, `sumActiveLicenses`, `isExpiringSoon`) — read model ของแท็บ Licenses
- `../carmen-backstage/src/pages/businessUnitEdit/sections/DatabaseConnectionSection.tsx`, `src/utils/databasePool.ts` (`generateSchemaName`) — pool picker และตัวสุ่มชื่อ schema
- `../carmen-backstage/src/services/businessUnitService.ts`, `businessUnitLicenseService.ts`, `databasePoolService.ts` — REST client
- `../carmen-backstage/src/types/index.ts` — `BusinessUnit`, `BusinessUnitConfig`, `BusinessUnitLicense`, `DatabasePool`, `PresignedImage`, `Audit`/`AuditEntry`

**Cross-links:**
- [business-units](/th/backstage/business-units) — หน้า landing ของโมดูล
- [clusters data-model](/th/backstage/clusters/data-model) — entity แม่ (`tb_cluster`) และ licence ledger *อีกตัว* (`tb_cluster_license`, โควตา BU) ที่หมายเหตุ §2.3 ของหน้านี้แยกความต่างไว้
- [users](/th/backstage/users) — ตารางฟิลด์เต็มของ `tb_user_tb_business_unit` และเอกสารหลักของ `enum_user_business_unit_role`
- [UI Screens](/th/backstage/business-units/ui-screens) — หน้าจอ SPA สำหรับจัดการ BU
