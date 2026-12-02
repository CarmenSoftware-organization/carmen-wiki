---
title: Customers — แบบจำลองข้อมูล (Data Model)
description: tb_customer (เลข AR ไม่ซ้ำเฉพาะแถวที่ยังไม่ถูกลบ, enum สถานะ, ที่อยู่ออกบิลเป็น JSON), การผูก tb_business_unit.customer_id, รูปแบบ API รายการ/รายละเอียด และรหัส error BACKSTAGE_CUSTOMER_*
published: true
date: 2026-12-02T12:03:41.000Z
tags: book/backstage, customers, data-model
editor: markdown
dateCreated: 2026-12-02T12:03:41.000Z
---

# Customers — Data Model

> **At a Glance**
> **ตาราง:** `tb_customer` (เป็นเจ้าของ) · `tb_business_unit.customer_id` (FK, เจ้าของคือ Business Units) · `tb_license_intake.customer_id` (FK) &nbsp;·&nbsp; **Enum:** `enum_customer_status` (`active`, `inactive`) &nbsp;·&nbsp; **การลบ:** soft (`deleted_at`) &nbsp;·&nbsp; **Concurrency:** `doc_version`

> **แหล่งข้อมูลจริง:** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` และ migration `20261029120000_add_customer`

## 1. ภาพรวม

`tb_customer` เก็บหนึ่งแถวต่อโปรไฟล์ AR เป็นสำเนาอ้างอิง ไม่ใช่บัญชีแยกประเภท: ไม่มียอดค้างและไม่มีการลงบัญชี business unit ชี้มาที่ตารางนี้ผ่าน `customer_id` ที่เป็น null ได้ ส่วน license intake ชี้มาที่นี่เมื่อเลข AR จับคู่กับลูกค้าที่ยังไม่ถูกลบได้ ณ เวลาที่ push

## 2. เอนทิตี

### 2.1 `tb_customer`

| ฟิลด์ | Prisma type | Null ได้ | คำอธิบาย |
|---|---|---|---|
| `id` | `String @db.Uuid` | ไม่ | `gen_random_uuid()` |
| `ar_number` | `String @db.VarChar(30)` | ไม่ | ตัดช่องว่าง แปลงเป็นตัวพิมพ์ใหญ่ ไม่ซ้ำในแถวที่ยังไม่ถูกลบ |
| `company_name` | `String? @db.VarChar(255)` | ได้ | |
| `tax_no` | `String? @db.VarChar(30)` | ได้ | |
| `billing_address` | `Json?` | ได้ | object ที่มี `line1`, `line2`, `city`, `province`, `postal_code`, `country` (รูปแบบของ SPA; service ตรวจแค่ว่าเป็น object) |
| `status` | `enum_customer_status` | ไม่ | ค่าเริ่มต้น `active` |
| `note` | `String?` | ได้ | |
| `doc_version` | `Int` | ไม่ | ค่าเริ่มต้น 0 เพิ่มขึ้นทุกครั้งที่แก้ไข |
| `created_at`, `created_by_id`, `updated_at`, `updated_by_id` | audit | ได้ | |
| `deleted_at`, `deleted_by_id` | soft delete | ได้ | |

**Constraint:** `@id` บน `id` partial unique index `customer_ar_number_live_u` บน `ar_number` `WHERE deleted_at IS NULL` (มีเฉพาะใน SQL เพราะ Prisma เขียน partial index ไม่ได้)
**Index:** `customer_status_deleted_at_idx` บน `(status, deleted_at)`

### 2.2 `tb_business_unit.customer_id` (อ้างอิง)

UUID ที่ null ได้บน business unit เป็น FK ไป `tb_customer` ด้วย `onDelete: SetNull` มี index `business_unit_customer_idx` โมเดล BU ฉบับเต็ม: [Business Units: Data Model](/th/backstage/business-units/data-model)

### 2.3 `tb_license_intake.customer_id` (อ้างอิง)

ตั้งค่าตอน push เมื่อเลข AR ตรงกับลูกค้าที่ยังไม่ถูกลบ `onDelete: SetNull` ตอนยืนยัน ระบบค้นลูกค้าด้วย AR อีกครั้ง ลูกค้าที่สร้างหลังการ push จึงใช้ได้ ดู [License Intakes: Data Model](/th/backstage/license-intakes/data-model)

## 3. ความสัมพันธ์

- `tb_customer` 1 : M `tb_business_unit` (BU หนึ่งแห่งมีลูกค้าได้ไม่เกินหนึ่งราย)
- `tb_customer` 1 : M `tb_license_intake`

## 4. Enum

| Enum | ค่า | ความหมาย |
|---|---|---|
| `enum_customer_status` | `active`, `inactive` | `inactive` = ลูกค้ายกเลิกแล้วตามข้อมูลฝ่ายบัญชี ใช้เพื่อแสดงผลเท่านั้น |

## 5. รูปแบบ API

รายการ `GET api-system/backstage/customers` (พารามิเตอร์มาตรฐาน `page`, `perpage`, `search`, `sort`, `advance`):

```
{
  paginate: { total, page, perpage, pages },
  data: [ { ...คอลัมน์ของ tb_customer, bu_count } ],
  summary?: { all, active, inactive }      // ไม่มีเมื่อการรวมค่าล้มเหลว
}
```

รายละเอียด `GET api-system/backstage/customers/:id` คืนแถวพร้อม `business_units: [{ id, code, name, cluster_id, cluster_name, is_active }]` (BU ที่ยังไม่ถูกลบ เรียงตาม code) และ `bu_count`

การสร้างและแก้ไขคืน `{ id, doc_version }` ฟิลด์ที่แก้ได้: `company_name`, `tax_no`, `billing_address`, `status`, `note` และ `ar_number` (ตรวจซ้ำอีกครั้ง) `id`, `doc_version` และคอลัมน์ audit เขียนจาก payload ไม่ได้

## 6. รหัส error

| รหัส | HTTP | เมื่อไร |
|---|---|---|
| `BACKSTAGE_CUSTOMER_NOT_FOUND` | 404 | ไม่พบลูกค้าหรือถูกลบแล้ว; เลิกผูก BU ที่ไม่ได้ผูกกับลูกค้ารายนี้ |
| `BACKSTAGE_CUSTOMER_AR_NUMBER_EXISTS` | 409 | ลูกค้ารายอื่นที่ยังไม่ถูกลบใช้เลข AR นี้อยู่ |
| `BACKSTAGE_CUSTOMER_IN_USE` | 409 | ลบขณะยังมี BU ผูกอยู่ |
| `BACKSTAGE_CUSTOMER_BU_LINKED_ELSEWHERE` | 409 | BU ผูกกับลูกค้ารายอื่นที่ยังไม่ถูกลบ หรือมี request ผูกพร้อมกันที่สำเร็จก่อน |
| `BACKSTAGE_CUSTOMER_QUERY_KEY_DENIED` | 400 | รายการอื่นถูกกรอง เรียง หรือค้นหาด้วยฟิลด์ของลูกค้า |
| `COMMON_VALIDATION_FAILED` | 400 | ไม่มี AR หรือยาวเกิน ชนิดฟิลด์ผิด `status` ผิด |
| `COMMON_DOC_VERSION_REQUIRED` | 400 | แก้ไขโดยไม่ส่ง `doc_version` |

## 7. ความแตกต่างจาก shape ของ carmen-backstage SPA

ไม่พบความแตกต่างกับ type `Customer` ของ carmen-backstage ณ 2026-12-02 SPA ถือว่า `bu_count` อาจไม่มี และใช้ 0 แทน

## 8. แหล่งข้อมูลอ้างอิง

- Prisma: `packages/prisma-shared-schema-backstage/prisma/schema.prisma` (`tb_customer`, `enum_customer_status`, `tb_business_unit.customer_id`)
- Service: `apps/micro-cluster/src/cluster/customer/customer.service.ts`
- Error: `packages/error-catalog/reference/error-codes.md` (`8140001`–`8140005`)
- SPA: `../carmen-backstage/src/types/index.ts` (`Customer`, `CustomerSummary`), `src/services/customerService.ts`
- [Customers](/th/backstage/customers), [UI Screens](/th/backstage/customers/ui-screens)
