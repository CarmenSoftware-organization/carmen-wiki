---
title: สินทรัพย์ถาวร (Fixed Asset) — Data Model
description: ตาราง ฟิลด์ constraint enum และความสัมพันธ์ของโมดูล Fixed Asset (category, register, ชิ้นสินทรัพย์, depreciation run และ line) พร้อมจุดที่ต่างจาก spec ออกแบบฉบับร่าง
published: true
date: 2026-12-09T12:00:00.000Z
tags: fixed-asset, data-model, inventory, carmen-software
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# สินทรัพย์ถาวร (Fixed Asset) — Data Model

> **At a Glance**
> **ตาราง:** 7 (`tb_asset_category`, `tb_asset_register`, `tb_asset_register_dimension`, `tb_asset`, `tb_asset_dimension`, `tb_asset_depreciation_run`, `tb_asset_depreciation_line`) &nbsp;·&nbsp; **Enum:** ใหม่ 5 ตัว (`enum_asset_depreciation_method`, `enum_asset_register_type`, `enum_asset_register_status`, `enum_asset_status`, `enum_asset_depreciation_run_status` ดู § 4) บวก `enum_accounting_module.asset`, `enum_gl_jv_source.asset`, `enum_workflow_type.asset_register` / `asset_disposal` &nbsp;·&nbsp; **แหล่งข้อมูล:** tenant schema `packages/prisma-shared-schema-tenant/prisma/schema.prisma` ที่ backend `6979c2c4b` (2026-12-09); migration `20261204100000_asset_category`, `20261204120000_asset_register`, `20261205100000_asset_depreciation_run` &nbsp;·&nbsp; **ยังไม่มีโค้ดเขียน:** ตาราง `*_dimension` ทั้งสอง

## 1. ภาพรวม

ยอดเงินทั้งหมดใน `tb_asset` และตารางค่าเสื่อมเป็น **สกุลเงินฐาน** ของ business unit ส่วน `tb_asset_register` เก็บทั้งยอดสกุลเอกสาร (`unit_cost`, `total_amount`) และสกุลฐาน (`base_unit_cost`, `base_total_amount`, `salvage_value`, `opening_accum_dep`) มูลค่าตามบัญชีสุทธิ (NBV) **ไม่ถูกเก็บ** คำนวณสดจาก `cost − accum_dep`

ตารางเอกสารทุกตารางมี `doc_version` (optimistic concurrency ดู [doc-version](/th/inventory/system-config/doc-version)) และคอลัมน์ audit `created_*` / `updated_*` / `deleted_*` ส่วน `info` (JSONB) มีในตารางหลักทุกตัวและใช้เป็นที่เก็บอิสระ

## 2. เอนทิตี

### 2.1 `tb_asset_category`

| ฟิลด์ | ชนิด Prisma | Null ได้ | คำอธิบาย |
|---|---|---|---|
| `id` | `String @db.Uuid` | ไม่ | PK |
| `code` | `VarChar(20)` | ไม่ | trim และแปลงเป็นตัวพิมพ์ใหญ่ตอนสร้าง; **แก้ภายหลังไม่ได้** (DTO แก้ไม่มี `code`) |
| `name`, `name_local` | `VarChar` | name ไม่ / local ได้ | ชื่อที่แสดง |
| `useful_life_months` | `Int` | ได้ | อายุเริ่มต้นของ register ใหม่; `null` เมื่อเป็น `none` |
| `depreciation_method` | `enum_asset_depreciation_method` | ไม่ (default `straight_line`) | `none` = ที่ดิน ไม่คิดค่าเสื่อม |
| `salvage_rate` | `Decimal(5,2)` | ไม่ (default 0) | % ของราคาทุนต่อชิ้น เป็นซากเริ่มต้นของ register; ถูกบังคับเป็น 0 เมื่อวิธีเป็น `none` |
| `asset_account_id` | `Uuid` FK → `tb_chart_of_accounts` | ไม่ | เดบิตตอน post register แบบ normal |
| `accum_dep_account_id` | `Uuid` FK | ได้ | เครดิตโดย depreciation run; จำเป็นเว้นแต่วิธีเป็น `none` |
| `dep_expense_account_id` | `Uuid` FK | ได้ | เดบิตโดย depreciation run; จำเป็นเว้นแต่วิธีเป็น `none` |
| `is_active` | `Boolean` (default true) | ไม่ | หมวดที่ไม่ active เลือกใน register ไม่ได้ |
| `note`, `info` | | ได้ | |

**Constraints (migration):** `assetcategory_salvage_rate_chk` (0–100); `assetcategory_depreciable_chk` (วิธีที่คิดค่าเสื่อมต้องมีอายุ > 0 และบัญชีค่าเสื่อมครบสองช่อง); partial unique `assetcategory_code_live_u` บน `code` เฉพาะ `deleted_at IS NULL` (รหัสของหมวดที่ลบแล้วใช้ซ้ำได้); `@@unique([code, deleted_at])`
**Indexes:** `assetcategory_asset_account_idx`, `assetcategory_accum_dep_account_idx`, `assetcategory_dep_expense_account_idx`

### 2.2 `tb_asset_register`

หนึ่งเอกสาร = **หนึ่งรหัส หนึ่งหมวด จำนวน N** ไม่มีตารางบรรทัด

| ฟิลด์ | ชนิด Prisma | Null ได้ | คำอธิบาย |
|---|---|---|---|
| `code` | `VarChar(30)` | ไม่ | เลขเอกสาร **และ** ฐานของ Asset No. ทุกตัว เป็น placeholder `DRAFT-` จนกว่าจะ submit ในโหมด auto; ผู้ใช้พิมพ์เองในโหมด manual **unique รวมแถวที่ soft-delete** (`assetregister_code_u`) ร่างที่ลบแล้วจึงยังถือรหัสไว้ |
| `register_type` | `enum_asset_register_type` | ไม่ (default `normal`) | `normal` / `opening` |
| `doc_status` | `enum_asset_register_status` | ไม่ (default `draft`) | `draft` / `in_review` / `posted` / `void` |
| `doc_date` | `Date` | ไม่ | วันที่ register; กลายเป็น `acquisition_date` ของทุกชิ้น; ใช้เลือกงวด GL / Asset ตอน submit และ post |
| `name`, `description` | `VarChar` | name ไม่ | |
| `source_doc_ref` | `VarChar(50)` | ได้ | ที่มาแบบข้อความ (เช่นเลขใบแจ้งหนี้ AP) ไม่มี foreign key |
| `asset_category_id` | `Uuid` FK | ไม่ | |
| `quantity` | `Int` | ไม่ | 1 – 9,999 (`MAX_REGISTER_QUANTITY`; Asset No. เติมเลขชิ้นเป็น 4 หลัก); DB `assetregister_quantity_chk` ≥ 1 |
| `useful_life_months`, `depreciation_method`, `depreciation_start_date` | `Int?`, enum, `Date?` | life/start ได้ | ค่าเริ่มต้นมาจากหมวด; คัดลอกลงชิ้น เว้นวันเริ่ม = วันที่ register |
| `currency_id`, `currency_code`, `exchange_rate`, `base_currency_id`, `base_currency_code` | | ไม่ | สกุลเอกสาร (default: สกุลฐานของ BU เรท 1) และสกุลฐาน |
| `unit_cost`, `total_amount` | `Decimal(20,5)` | ไม่ | สกุลเอกสาร `total_amount = unit_cost × quantity` |
| `base_unit_cost`, `base_total_amount` | `Decimal(20,5)` | ไม่ | `base_unit_cost = round2(unit_cost × exchange_rate)`; `base_total_amount = base_unit_cost × quantity` |
| `salvage_value` | `Decimal(20,5)` | ไม่ | **ต่อชิ้น สกุลฐาน**; ค่าเริ่มต้น `round2(base_unit_cost × category.salvage_rate / 100)` |
| `opening_accum_dep`, `opening_as_of_date` | `Decimal(20,5)`, `Date?` | as-of ได้ | ต่อชิ้น สกุลฐาน; เฉพาะ register ชนิด `opening` |
| `department_*`, `location_*` | id + code + name (`VarChar`) | ได้ | snapshot ตอนบันทึก ไม่มี FK |
| `gl_jv_id`, `gl_jv_no`, `posted_at`, `posted_by_id` | | ได้ | ตั้งตอน post (`gl_jv_*` เป็น null สำหรับ `opening`) |
| `void_at`, `void_by_id`, `void_reason`, `void_gl_jv_id` | | ได้ | ตั้งตอน void |
| `workflow_*`, `user_action`, `last_action*` | | ได้ | คอลัมน์ workflow ชุดเดียวกับเอกสาร AP / AR |
| `attachments`, `info` | `Json` | ได้ | |

**Constraints (migration):** `assetregister_quantity_chk`, `assetregister_amount_chk`, `assetregister_salvage_chk`, `assetregister_opening_chk`, `assetregister_opening_amount_chk`, `assetregister_life_chk` (ยอด ≥ 0, 0 ≤ salvage ≤ base unit cost, ฟิลด์ opening ใช้ได้เฉพาะ register ชนิด opening, วิธีที่คิดค่าเสื่อมต้องมีอายุ > 0)
**Indexes:** `assetregister_category_idx`, `assetregister_status_date_idx (doc_status, doc_date)`, `assetregister_gl_jv_idx`

### 2.3 `tb_asset` (หนึ่งแถวต่อหนึ่งชิ้น)

สร้างโดยการ post register เท่านั้น หลักการออกแบบคือ "ห้ามแก้ตรง" (การเปลี่ยนแปลงต้องมาจาก register, depreciation run หรือ — ในอนาคต — disposal)

| ฟิลด์ | ชนิด Prisma | Null ได้ | คำอธิบาย |
|---|---|---|---|
| `asset_no` | `VarChar(40)` | ไม่ | `<register code> - 0001` … `<register code> - 000N` (`buildAssetNos`) unique รวมแถว soft-delete |
| `asset_register_id`, `unit_no` | `Uuid` FK, `Int` | ไม่ | `@@unique([asset_register_id, unit_no])`; DB `asset_unit_no_chk` ≥ 1 |
| `asset_category_id`, `name` | | ไม่ | คัดลอกจาก register |
| `acquisition_date` | `Date` | ไม่ | = `doc_date` ของ register |
| `depreciation_start_date`, `useful_life_months`, `depreciation_method` | | start/life ได้ | คัดลอกจาก register |
| `cost` | `Decimal(20,5)` | ไม่ | = `base_unit_cost` ของ register |
| `salvage_value` | `Decimal(20,5)` | ไม่ | ต่อชิ้น |
| `accum_dep` | `Decimal(20,5)` | ไม่ | ยอดยกมา + ที่ระบบคิด DB `asset_amount_chk`: 0 ≤ salvage ≤ cost, 0 ≤ accum_dep ≤ cost − salvage |
| `opening_accum_dep` | `Decimal(20,5)` | ไม่ | ส่วนที่ยกมา เก็บแยกเพื่อให้ void ตัดสินได้ว่าระบบเคยคิดค่าเสื่อมให้ชิ้นนี้หรือไม่ |
| `last_depreciated_period_id` | `Uuid?` FK → `tb_gl_period` | ได้ | งวด GL ของการคิดครั้งล่าสุด; ตั้งโดย run และคืนค่าตอน void |
| `status` | `enum_asset_status` | ไม่ (default `active`) | `active` / `fully_depreciated` / `disposed` |
| `disposed_at` | `Date?` | ได้ | DB `asset_disposed_chk`: `status = 'disposed'` ⇔ `disposed_at IS NOT NULL` **ยังไม่มีอะไรตั้งค่านี้** |
| `department_*`, `location_*` | | ได้ | snapshot ที่คัดลอกจาก register |
| `serial_no`, `warranty_end_date` | `VarChar(50)?`, `Date?` | ได้ | มีคอลัมน์ แต่ **ไม่มีโค้ดเขียน** |

**Indexes:** `asset_category_status_idx`, `asset_status_idx`, `asset_department_idx`

### 2.4 `tb_asset_depreciation_run`

| ฟิลด์ | ชนิด Prisma | Null ได้ | คำอธิบาย |
|---|---|---|---|
| `gl_period_id` | `Uuid` FK → `tb_gl_period` | ไม่ | เฉพาะงวดปกติ 1–12 (`assetdeprun_period_no_chk`) |
| `fiscal_year`, `period_no` | `Int` | ไม่ | สำเนาของงวดไว้แสดง / เรียง |
| `run_date` | `Date` | ไม่ | **วันสุดท้ายของงวด** เป็นวันที่ของ JV |
| `status` | `enum_asset_depreciation_run_status` | ไม่ (default `posted`) | `posted` / `void` |
| `asset_count`, `total_amount` | `Int`, `Decimal(20,5)` | ไม่ | จำนวนชิ้นที่คิดและยอดรวม (สกุลฐาน) |
| `gl_jv_id`, `gl_jv_no`, `posted_at`, `posted_by_id` | | ได้ | |
| `void_at`, `void_by_id`, `void_reason`, `void_gl_jv_id`, `void_gl_jv_no` | | ได้ | `assetdeprun_void_chk`: `status = 'void'` ⇔ `void_at IS NOT NULL` |
| `note` | `VarChar` | ได้ | API รับได้ถึง 500 ตัวอักษร |

**Constraints:** partial unique `assetdeprun_period_posted_u` บน `gl_period_id` **เฉพาะ `status = 'posted'`** (run ที่ void แล้วคืนงวดให้รันใหม่ได้); `assetdeprun_amount_chk`

### 2.5 `tb_asset_depreciation_line`

| ฟิลด์ | ชนิด Prisma | คำอธิบาย |
|---|---|---|
| `asset_depreciation_run_id` | FK, cascade | |
| `asset_id`, `asset_category_id` | FK | `@@unique([asset_depreciation_run_id, asset_id])` |
| `amount` | `Decimal(20,5)` | ค่าเสื่อมที่คิด (อาจครอบหลายเดือนเมื่อคิดย้อน); `assetdepline_amount_chk`: `amount > 0` และ `accum_dep_after = accum_dep_before + amount` |
| `accum_dep_before`, `accum_dep_after` | `Decimal(20,5)` | |
| `status_before`, `status_after` | `enum_asset_status` | ให้ void คืนชิ้นได้ตรงเดิม |
| `last_depreciated_period_id` | `Uuid?` | ค่าของชิ้นก่อน run นี้ (null = ไม่เคยคิด) |

### 2.6 `tb_asset_register_dimension` และ `tb_asset_dimension`

รูปแบบเดียวกับตาราง dimension อื่น (`dimension_id`, ค่าแบบมีชนิด `value_text` / `value_number` / `value_date` / `value_boolean`, `dimension_value_id`, `dimension_code`, `value_code`; unique ต่อ parent + dimension) **ไม่มีโค้ดของแอปอ่านหรือเขียนตารางใดเลย** (`git grep` ใน `apps/` ไม่พบ) register จึงไม่มี dimension และ JV ค่าเสื่อมจัดกลุ่มตามหมวดเท่านั้น

### 2.7 การตั้งค่าที่เก็บที่อื่น

| ที่เก็บ | คีย์ | ความหมาย |
|---|---|---|
| `tb_application_config` `gl_setting` | `asset_clearing_account_id` (uuid) | ฝั่งเครดิตของ JV register แบบ normal; ไม่มี → `GL_SETTING_ACCOUNT_MISSING` (422) ตอน post |
| `tb_application_config` `gl_setting` | `asset_jv_prefix_id` (uuid) | prefix ของ voucher `source = asset` ถ้าไม่มีใช้ `auto_jv_prefix_id` |
| BU config (Default Setting) | `asset.register-number-format` | `auto` (default) หรือ `manual` |
| BU config (Default Setting) | `asset.register.allow-creator-approve`, `asset.disposal.allow-creator-approve` | boolean default false; คีย์ของ disposal ยังไม่มีผู้ใช้ |
| `tb_config_running_code` | `ASSET-REGISTER` (seed `FA{ASSET-CATEGORY}{yyMM}{running 4 หลัก}`), `ASSET-DISPOSAL` (seed `FD{yyMM}{4 หลัก}` ยังไม่ใช้) | ชุดเลข register; ตัวนับ draft คีย์ `asset_register_running_no` |

## 3. ความสัมพันธ์

```
tb_chart_of_accounts ◄── tb_asset_category (บัญชี asset / accum_dep / dep_expense)      1 : หลาย
tb_asset_category    ◄── tb_asset_register                                              1 : หลาย
tb_asset_register    ◄── tb_asset                (หนึ่งแถวต่อชิ้น สร้างตอน post)        1 : N (quantity)
tb_asset_register    ◄── tb_asset_register_dimension                                    1 : หลาย (ไม่ได้ใช้)
tb_asset             ◄── tb_asset_dimension                                             1 : หลาย (ไม่ได้ใช้)
tb_gl_period         ◄── tb_asset_depreciation_run     (posted ได้หนึ่ง run ต่องวด)     1 : 0..1 posted
tb_asset_depreciation_run ◄── tb_asset_depreciation_line ──► tb_asset                   1 : หลาย, หลาย : 1
tb_gl_period         ◄── tb_asset.last_depreciated_period_id
tb_gl_period_module (module = asset) — สถานะปิดงวดรายโมดูลของงวด 1–12
tb_gl_jv_header ◄── gl_jv_id บน register และ run  (source = asset; source_ref_type asset_register | asset_depreciation)
```

```mermaid
graph LR
  COA["tb_chart_of_accounts"] --> CAT["tb_asset_category"]
  CAT --> REG["tb_asset_register"]
  REG --> AST["tb_asset (ชิ้น)"]
  PER["tb_gl_period"] --> RUN["tb_asset_depreciation_run"]
  RUN --> LINE["tb_asset_depreciation_line"]
  AST --> LINE
  RUN --> JV["tb_gl_jv_header"]
  REG --> JV
```

## 4. Enum

- **`enum_asset_depreciation_method`**: `straight_line` / `declining_balance` / `none` — `none` ใช้กับที่ดิน
- **`enum_asset_register_type`**: `normal` (ซื้อใหม่; post JV) / `opening` (ยกมา; สร้างชิ้น **ไม่มี JV**)
- **`enum_asset_register_status`**: `draft` / `in_review` / `posted` / `void` — ชุดเดียวกับ `enum_ap_invoice_status`
- **`enum_asset_status`**: `active` / `fully_depreciated` / `disposed` — `disposed` ประกาศไว้แต่ไปไม่ถึงจนกว่าจะมีเอกสาร disposal
- **`enum_asset_depreciation_run_status`**: `posted` / `void` (spec ร่างเขียน `draft` / `posted` / `voided`; โค้ดมีสองค่าและไม่มี draft ที่บันทึกไว้ — preview คำนวณสด ไม่ได้เก็บ)
- **`enum_accounting_module`**: `ap` / `ar` / `asset` — โมดูลที่ปิดงวดแยก
- **`enum_gl_jv_source`**: มี `asset`; `source_ref_type` ของ JV คือ `asset_register` และ `asset_depreciation`
- **`enum_workflow_type`**: มี `asset_register` และ `asset_disposal` (migration `20261203100000_asset_workflow_types`)

## 5. จุดที่ต่างจาก spec ออกแบบฉบับร่าง

spec (`2026-12-04-asset-register-disposal-design.md` ระบุ "ร่าง รอ review") เป็นเอกสารออกแบบฉบับเดียว ไม่มีโฟลเดอร์ใน `carmen/docs` ที่ครอบคลุม Fixed Asset เมื่อ spec กับโค้ดไม่ตรงกัน wiki บันทึกตามโค้ด:

| # | หัวข้อ | spec ว่า | โค้ดมี | การจัดการ |
|---|---|---|---|---|
| 1 | enum สถานะ run | `draft` / `posted` / `voided` | `posted` / `void` | ตามโค้ด |
| 2 | สิทธิ์ | resource ย่อย `accounting.asset.register` / `.disposal` / `.depreciation` | resource เดียว `accounting.asset` มีแค่ `view`, `post`, `void` | ตามโค้ด ([Business Rules § 4](/th/inventory/fixed-asset/02-business-rules)) |
| 3 | คัดลอก dimension จาก register ไปชิ้น และใช้ใน JV ค่าเสื่อม | มี | มีตาราง แต่ไม่มีอะไรคัดลอกหรืออ่าน | บันทึกว่ายังไม่ทำ |
| 4 | void depreciation run | "เฉพาะ run ล่าสุดของแต่ละชิ้น" | บล็อกเมื่อมี run **ใดก็ตาม** ของงวดหลังที่ post อยู่ และตรวจ "moved" ต่อชิ้น | ตามโค้ด |
| 5 | register แบบ opening ผ่าน workflow ไหม | คำถามค้าง ข้อ 2 | ผ่าน workflow `asset_register` เดียวกับ normal | ตามโค้ด |
| 6 | `tb_asset_disposal`, คีย์ gain / loss ใน `gl_setting` | วางแผนไว้ | ไม่มีใน schema และ zod ของ `gl_setting` | ยังไม่ทำ disposal |
| 7 | JV ของ run "แยกตาม department / dimension" | วางแผนไว้ | จัดกลุ่มตามหมวดเท่านั้น | ตามโค้ด |
| 8 | `salvage_rate` ของหมวด | "optional" | `NOT NULL DEFAULT 0` | ตามโค้ด |

## 6. อ้างอิง

- **หลัก:** tenant `schema.prisma` (model ราวบรรทัด 3304–3620) และ migration สามไฟล์ข้างต้น
- **รอง:** backend `docs/superpowers/specs/2026-12-04-asset-register-disposal-design.md` (ร่าง); `docs/superpowers/specs/2026-11-26-ar-asset-running-codes-design.md` (การออกเลข)
- หน้า wiki ที่เกี่ยวข้อง: [General Ledger](/th/inventory/general-ledger) § 2 (`tb_gl_period_module`), [workflow](/th/inventory/system-config/workflow)
