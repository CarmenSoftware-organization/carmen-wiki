---
title: มิติ (Dimension)
description: มิติทางบัญชี (tb_dimension, tb_dimension_value) ที่ดูแลที่ /config/dimension และติดบนบรรทัด PR, PO, GRN, SR และ stock-in/out ระบบ custom field แบบ schema อย่างเดียวของเดิมถูกลบไปแล้วเมื่อ 2026-11
published: true
date: '2026-12-02T13:43:21.000Z'
tags: system-config, dimension, configuration, carmen-software
editor: markdown
dateCreated: 2026-05-16T08:00:00.000Z
---

# มิติ (Dimension)

> **At a Glance**
> **เจ้าของ:** Finance / Sysadmin &nbsp;·&nbsp; **หน้าจอ:** `/config/dimension` (เมนู Config "มิติ" (Dimensions), licence `configuration.dimension`) &nbsp;·&nbsp; **ตาราง:** `tb_dimension`, `tb_dimension_value`, กฎต่อบัญชี `tb_gl_account_dimension_rule` (+ `_value`) และตาราง `*_detail_dimension` หนึ่งตารางต่อชนิดบรรทัดเอกสาร &nbsp;·&nbsp; **Endpoint:** `api/config/:bu_code/dimensions`, `…/dimension-values`, `…/account-dimension-rules`, `…/line-dimension-rules` &nbsp;·&nbsp; **ใช้โดย:** บรรทัด PR, PO, GRN, SR, stock-in/stock-out (inventory adjustment) และบรรทัด JV, AP, AR

## สถานะ (ตรวจซ้ำ 2026-12-02 เทียบกับ backend `0439c1646`, frontend `25536c17`)

หน้านี้ฉบับก่อน (2026-07 ถึง 2026-09) อธิบาย **ระบบ custom field ที่มีแค่ใน schema**: `tb_dimension` ที่ใช้ `key`/`type`, matrix ตำแหน่งแสดงผล `tb_dimension_display_in`, คอลัมน์ JSONB `dimension` บนราว 65 ตาราง และฟีเจอร์ `dimension-comment` ระบบนั้น **ถูกลบไปแล้ว**:

| การเปลี่ยนแปลง | Migration (tenant) | วันที่ |
|---|---|---|
| ลบ `tb_dimension`, `tb_dimension_display_in`, `tb_dimension_comment` ตัวเก่า และ `enum_dimension_display_in` | `20261116100000_drop_legacy_dimension` | 2026-11-16 |
| คอลัมน์ JSON `dimension` เดิมถูก reset เป็น `[]` แล้วลบออกจาก 81 ตาราง tenant (สร้าง unique index 7 ตัวใหม่โดยไม่มีคอลัมน์นี้) | `20261116110000_reset_dimension_json`, `20261117150000_drop_dimension_json` | 2026-11-16 / 17 |
| เพิ่มตาราง dimension ระดับบรรทัดของเอกสาร procurement และ inventory | `20261117090000_procurement_line_dimension`, `20261117120000_inventory_line_dimension` | 2026-11-17 |
| เปลี่ยนชื่อตาราง GL dimension `tb_gl_dimension` → `tb_dimension`, `tb_gl_dimension_value` → `tb_dimension_value` | `20261117160000_rename_gl_dimension` | 2026-11-17 |
| ค่าบนบรรทัดแบบมีชนิด (`value_text`, `value_number`, `value_date`, `value_boolean` ต้องมีค่าเพียงหนึ่งช่อง) | `20261117170000_dimension_typed_values` | 2026-11-17 |
| `tb_dimension_value.description` แบบไม่บังคับ | `20261201130000_dimension_value_description` | 2026-12-01 |

ดังนั้นชื่อ `tb_dimension` ตอนนี้หมายถึง master ของ **มิติทางบัญชี** ฝั่ง GL (กฎบนบรรทัด JV, AP, AR) สรุปไว้ใน [general-ledger](/th/inventory/general-ledger) § 1.1 หน้านี้ครอบคลุมหน้าจอ master และส่วนที่แตะเอกสาร inventory

## 1. คืออะไรและใครใช้

มิติคือ tag สำหรับวิเคราะห์ (เช่น โครงการ outlet หรือรหัสงาน) ที่บรรทัดเอกสารพกไปได้นอกเหนือจากบัญชีและ cost center มิติแต่ละตัวมี **ชนิดข้อมูล**: `string` ("Text" ไม่เกิน 20 ตัวอักษร), `number` (ไม่เกิน 20 หลัก), `date`, `boolean` หรือ `lookup` ("List" — เลือกค่าจากแถว `tb_dimension_value`) ชนิดเก็บไว้ที่ `tb_dimension.info.data_type` ค่าเริ่มต้นคือ `lookup`

บรรทัดต้องมีมิติหรือไม่ตัดสิน **ตามบัญชี**: `tb_gl_account_dimension_rule` กำหนด `mandatory`, `optional` หรือ `prohibited` ต่อคู่ (บัญชี, มิติ) พร้อมค่าเริ่มต้นและค่าที่อนุญาตสำหรับมิติแบบรายการ กฎนี้แก้ที่ฟอร์ม chart-of-accounts ([chart-of-accounts](/th/inventory/master-data/chart-of-accounts))

**ดูแลโดย** Finance หรือ Sysadmin ที่ `/config/dimension` **อ่านโดย** ฟอร์มบรรทัดของเอกสารด้านล่าง และการตรวจตอน post GL

## 2. งานทั่วไป

| งาน | ที่ไหน | หมายเหตุ |
|---|---|---|
| สร้างมิติ | Config → มิติ → **New** | `code` ไม่เกิน 20 ตัวอักษร ไม่ซ้ำในแถวที่ยังไม่ถูกลบ; เลือกชนิดข้อมูล |
| เพิ่มค่าในรายการ | dialog มิติ → ตารางค่า | `code` ไม่เกิน 30 ตัวอักษร, `name`, `description` แบบไม่บังคับ (2026-12-01), `effective_from` / `effective_to` แบบไม่บังคับ, `is_active` |
| เปลี่ยนชนิดข้อมูลของมิติ | dialog มิติ | ถูกปฏิเสธเมื่อมีบรรทัดเอกสารเก็บค่าของมิตินี้แล้ว (`GL_DIMENSION_TYPE_IN_USE`); เปลี่ยนเป็นชนิดที่ไม่ใช่รายการไม่ได้ขณะที่กฎของบัญชียังกำหนดค่าเริ่มต้นหรือค่าที่อนุญาต (`GL_DIMENSION_CONFIG_NOT_LOOKUP`) |
| ปิดใช้งานมิติ | ปิด `is_active` | ถูกปฏิเสธขณะที่เอกสารยังใช้อยู่ (`GL_DIMENSION_IN_USE`) |
| บังคับหรือห้ามมิติบนบัญชี | ฟอร์ม chart-of-accounts → กฎมิติ | `mandatory` / `optional` / `prohibited`; ดู [chart-of-accounts](/th/inventory/master-data/chart-of-accounts) |
| เปิดใช้มิติระดับบรรทัดบนเอกสาร inventory | config key ของ BU | `dimension.start-from` (`none` \| `pr` \| `po` \| `grn` — เอกสาร procurement ตัวแรกที่บรรทัดมีมิติ), `dimension.sr.enabled`, `dimension.ia.enabled`; ดู [purchase-request](/th/inventory/purchase-request), [purchase-order](/th/inventory/purchase-order), [store-requisition](/th/inventory/store-requisition) |

## 3. การตรวจสอบและ Error

จาก `packages/error-catalog/reference/error-codes.md` รหัสยังขึ้นต้นด้วย `GL_` แม้เปลี่ยนชื่อตารางแล้ว

| รหัส (HTTP) | สาเหตุ |
|---|---|
| `GL_DIMENSION_DUPLICATE_CODE` (409) | `code` ของมิติซ้ำ |
| `GL_DIMENSION_IN_USE` (409) | ปิดใช้งานหรือลบมิติที่เอกสารใช้อยู่ |
| `GL_DIMENSION_TYPE_IN_USE` (422) | เปลี่ยนชนิดข้อมูลหลังจากมีค่าเก็บไว้แล้ว |
| `GL_DIMENSION_VALUE_TYPE_MISMATCH` (422) | ค่าบนบรรทัดไม่ตรงกับชนิดข้อมูลของมิติ |
| `GL_DIMENSION_REQUIRED` / `GL_DIMENSION_PROHIBITED` (422) | บรรทัดผิดกฎ `mandatory` / `prohibited` ของบัญชี |
| `GL_DIMENSION_VALUE_INVALID` (422) | ค่าในรายการไม่ active อยู่นอกช่วงวันที่มีผล หรือเป็นของมิติอื่น |
| `GL_DIMENSION_VALUE_NOT_ALLOWED` (422) | บัญชีอนุญาตเฉพาะบางค่าของมิตินี้ |
| `GL_DIMENSION_VALUE_IN_CONFIG` (409) | ลบค่าที่เป็นค่าเริ่มต้นหรือค่าที่อนุญาตของบัญชีอยู่ |

## 4. กรณีพิเศษ

- **ข้อมูลเก่าไม่ได้ย้ายมา** สิ่งที่เก็บในคอลัมน์ JSON `dimension` ที่ถูกลบถูก reset เป็น `[]` แล้วลบทิ้ง มิติระดับบรรทัดเริ่มจากตาราง `*_detail_dimension` ใหม่เท่านั้น
- **รหัสเป็น snapshot** แถวมิติของบรรทัดเก็บ `dimension_code` และ `value_code` เป็นข้อความไว้ข้าง id ดังนั้นการเปลี่ยนชื่อมิติหรือค่าในภายหลังไม่เปลี่ยนสิ่งที่บรรทัดเก่าแสดง
- **ใช้ permission key เดิมซ้ำ** `configuration.dimension` (`create` / `update` / `delete` บน controller ของ gateway) เดิมคุมเฉพาะ route comment ที่ถูกลบไปแล้ว ตอนนี้คุม master ของมิติ

---

## 5. Data Model (Dev)

Tenant schema ที่ backend `0439c1646` รายละเอียดระดับฟิลด์ของตารางฝั่ง GL อยู่ใน [general-ledger](/th/inventory/general-ledger) § 2

```
tb_dimension        (id, code ≤20, name, name_local?, description?, is_active,
                     info { data_type }, doc_version, audit columns)
                     unique (code, deleted_at)
tb_dimension_value  (id, dimension_id → tb_dimension, code ≤30, name, name_local?,
                     description?, effective_from?, effective_to?, is_active,
                     doc_version, audit columns)
<doc>_detail_dimension  — หนึ่งแถวต่อ (บรรทัดเอกสาร, มิติ):
                     dimension_id, dimension_value_id?  (ชนิดรายการ)
                     value_text? | value_number? | value_date? | value_boolean?
                     ห้าช่องค่านี้ต้องมีค่าเพียงหนึ่งช่อง
                     dimension_code, value_code (snapshot)
  <doc> ∈ purchase_request, purchase_order, good_received_note,
          store_requisition, stock_in, stock_out,
          gl_jv, gl_budget, ap_invoice, ar_invoice
```

## 6. กฎทางธุรกิจ

- **กฎต่อบัญชีเป็นตัวตัดสิน** มิติที่บรรทัดต้องมีมาจากบัญชีที่บรรทัดนั้น post ไป (`master/dimension/line-dimension/`) ไม่ใช่จากชนิดเอกสาร
- **สวิตช์ของ BU ตัดสินว่าบรรทัดเริ่มมีมิติที่เอกสารไหน** (`dimension.start-from`, `dimension.sr.enabled`, `dimension.ia.enabled` ใน `tb_business_unit.config`)
- **ค่าในรายการมีช่วงวันที่มีผล** ค่าที่อยู่นอก `effective_from` / `effective_to` หรือไม่ active จะถูกปฏิเสธบนบรรทัดใหม่

## 7. การอ้างอิงข้าม

- [general-ledger](/th/inventory/general-ledger) § 1.1 — ตารางมิติ route และการบังคับฝั่ง JV
- [master-data](/th/inventory/master-data) — หน้าจอ Config → Dimension ในรายการหน้าจอ master-data
- [chart-of-accounts](/th/inventory/master-data/chart-of-accounts) — กฎมิติต่อบัญชี
- [purchase-request](/th/inventory/purchase-request), [purchase-order](/th/inventory/purchase-order), [store-requisition](/th/inventory/store-requisition) — มิติระดับบรรทัดบนเอกสาร inventory

## 8. แหล่งอ้างอิง

- **Prisma:** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `model tb_dimension`, `model tb_dimension_value`, `enum enum_dimension_type`; migration ตามตารางสถานะ
- **Backend:** `apps/micro-business/src/master/dimension/` (`dimension.service.ts`, `dimension-value.service.ts`, `account-dimension-rule.service.ts`, `line-dimension/`); gateway `apps/backend-gateway/src/config/config_{dimensions,dimension-values,account-dimension-rules,line-dimension-rules}/`
- **Bruno:** `collections/carmen-inventory/config/{dimensions,dimension-values,account-dimension-rules,line-dimension-rules}/`
- **Frontend:** `../carmen-frontend/routes/config/dimension/` (`dimension-page.tsx`, `dimension-dialog.tsx`, `dimension-values-table.tsx`, `dimension-data-types.ts`); เมนูใน `constant/module-list.ts`
- **E2E:** ไม่พบ test ของหน้าจอมิติใต้ `../carmen-frontend-e2e/tests/`
