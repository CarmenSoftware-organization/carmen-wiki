---
title: ผู้ขาย (Vendor)
description: ผู้ขายและที่อยู่ ผู้ติดต่อ และ taxonomy ของประเภทธุรกิจ — counterparty ของทุกเอกสารจัดซื้อ
published: true
date: '2026-12-02T10:30:00.000Z'
tags: master-data, vendor, configuration, carmen-software
editor: markdown
dateCreated: 2026-05-16T08:00:00.000Z
---

# ผู้ขาย (Vendor)

> **At a Glance**
> **เจ้าของ:** Product Admin &nbsp;·&nbsp; **ตาราง:** `tb_vendor`, `tb_vendor_address`, `tb_vendor_contact`, `tb_vendor_business_type`, `tb_certificate` + `tb_vendor_certificate` &nbsp;·&nbsp; **ใช้โดย:** PR, PO, GRN, pricelist, RFQ &nbsp;·&nbsp; ระเบียนผู้ขาย — default tax profile, credit term และ currency ลงบนเอกสารจัดซื้อ

![ผู้ขาย (Vendor) screen](/screenshots/master-data/vendor.png)

![ผู้ขาย (Vendor) detail screen](/screenshots/master-data/vendor-detail.png)

**มุมมองของบัญชีทดสอบอื่น** — ดูอีเมลที่ใช้ login ได้ที่ [บัญชีทดสอบ](/th/inventory/test-accounts)

![New vendor — StoreManager](/screenshots/vendor/new--StoreManager.png)
*StoreManager: เปิดฟอร์มสร้าง vendor ได้ แต่ช่อง **Payment Type**, **WHT Form** และ **WHT Service Type** แสดงสถานะ error และปุ่ม **Create** ถูกปิดใช้งาน*

## 1. คืออะไร / ใครใช้

**ผู้ขาย** คือ counterparty ภายนอกที่ property ซื้อจาก ระเบียนผู้ขายคือจุดเชื่อมระหว่างการจัดซื้อ (PR → PO → GRN), workflow pricelist (RFQ → pricelist → comparison) และบัญชี (tax profile, credit terms, payment) สี่ตารางประกอบเป็นเอนทิตี: **core** `tb_vendor` (identity + tax linkage), **หลายที่อยู่** ใน `tb_vendor_address`, **หลายผู้ติดต่อ** ใน `tb_vendor_contact` และ **taxonomy** ของประเภทธุรกิจใน `tb_vendor_business_type`

ระเบียนผู้ขาย snapshot **tax profile** ที่ระดับผู้ขายเพื่อให้เอกสารได้ default ที่สมเหตุสมผลซึ่งบรรทัดยังคง override ได้ **บริหารจัดการโดย** Product Admin; **อ่านโดย** ทุก flow จัดซื้อและ pricelist

## 2. งานที่พบบ่อย

| งาน | ที่ไหน | หมายเหตุ |
|---|---|---|
| เพิ่มผู้ขาย | Master Data → Vendor → **New** | บังคับ: `code`, `name`; เลือก `tax_profile_id` และประเภทธุรกิจ |
| เพิ่มที่อยู่ | Vendor detail → Addresses tab | มากที่สุดหนึ่งของแต่ละ `address_type` ต่อผู้ขาย |
| เพิ่มผู้ติดต่อ | Vendor detail → Contacts tab | ผู้ติดต่อหนึ่งคนต่อผู้ขายตั้งเป็น `is_primary = true` ได้ |
| บริหารจัดการประเภทธุรกิจ | Master Data → Vendor Business Type | หน้ารายการแยก; การอ้างอิงเก็บเป็น JSON `[{id, name}]` บนผู้ขาย |
| ยกเลิกการใช้งาน | Toggle `is_active` | ซ่อนจาก picker ใหม่; เอกสารย้อนหลังไม่เปลี่ยน |
| เปลี่ยน tax profile | Edit dialog | Snapshot `tax_rate` ใหม่; ไม่ retro-edit เอกสารย้อนหลัง |
| ตั้ง rating, tax ID, branch no. | ฟอร์มผู้ขาย (`vendor-rating.tsx`, General) | `rating` 1-5 (null = ไม่ได้ให้คะแนน), `tax_no` (สูงสุด 20 ตัวอักษรในฟอร์ม), `branch_no` (สูงสุด 10); การ sort list ตาม rating วาง NULL ไว้ท้ายสุด |
| ตั้งบัญชี AP posting | ฟอร์มผู้ขาย -> AP account picker | `ap_chart_of_accounts_id`; ส่งเฉพาะเมื่อมีการเปลี่ยน ต้องเป็นแถว [chart-of-accounts](/th/inventory/master-data/chart-of-accounts) ที่ active และ postable มิฉะนั้น `422 GL_ACCOUNT_NOT_POSTABLE` (แสดงใต้ฟิลด์) account mapping ไม่อ่านมัน (แถว AP ใช้ override ของตัวเองเท่านั้น) |
| ตั้งสกุลเงิน / credit term เริ่มต้น | **API เท่านั้น** - `default_currency_id`, `credit_term_id` ตอน create/update | server ค้นหาสกุลเงิน / credit term (`CURRENCY_NOT_FOUND`, `CREDIT_TERM_NOT_FOUND`) และเขียนทับคอลัมน์ snapshot `default_currency_code`, `credit_term_name`, `credit_term_days` (snapshot ที่ client ส่งมาถูกละเลยเมื่อให้ id; `null` ล้างค่า) ฟอร์มไม่มีฟิลด์สำหรับสิ่งเหล่านี้ |
| คอมเมนต์ / แนบไฟล์ | Vendor detail -> comment sheet (`EntityCommentSheet`, `use-vendor-comments.ts`) | แสดงเฉพาะผู้ขายที่มีอยู่แล้ว |
| พิมพ์ | ปุ่ม **Print** บนฟอร์มผู้ขาย (`PrintDocumentButton`, template `VENDOR_DETAIL_TEMPLATE_ID`) | Vendor Detail Report ของผู้ขายรายนั้น |

รูปแบบ search-and-filter ของ list ผู้ขาย เหมือน pattern ทั่วไปของ list ข้อมูลหลักอื่น ๆ:

```mermaid
flowchart TD
    Start(["ผู้ใช้พิมพ์ search text"]) --> Submit["กด Enter / คลิกปุ่มค้นหา"]
    Submit --> Query["Query ผู้ขายด้วย search + filter param รวม"]
    Query --> Display["แสดงผลลัพธ์"]
    Display --> UserAction{"การกระทำของผู้ใช้"}
    UserAction -->|"เลือกผู้ขาย"| OpenProfile["เปิดรายละเอียดผู้ขาย"]
    UserAction -->|"เปลี่ยน filter"| Query
    UserAction -->|"ค้นหาใหม่"| Start
```

> Diagram adapted from `carmen/docs/app/vendor-management/vendor-directory/FD-vendor-directory.md` · verified against `carmen-frontend/routes/vendor-management/vendor/vendor-component.tsx:189-191`, `components/search-input.tsx:36-44` (2026-09-28) · Changes: dropped the source's result caching, relevance-score ranking, permission-based row filtering, 100-result cap, and search-term highlighting — none evidenced; replaced the source's "Debounce 300ms" with the real `SearchInput` behaviour (submits only on Enter or a click on the search button, no debounce); the real list uses the same generic `ListToolbar` / `useDataGridState` search + filter pattern as every other master-data list.

## 3. การตรวจสอบและข้อผิดพลาด

| อาการ / ข้อความ | สาเหตุ | การจัดการ |
|---|---|---|
| `409 VENDOR_CODE_ALREADY_EXISTS` - "Vendor code already exists" | รหัสผู้ขายซ้ำตอน create หรือ update (เป็น error-catalog code ตั้งแต่ 2026-10) | เลือก code อื่น |
| "Address type already exists for this vendor" | พยายามเพิ่มที่อยู่ที่สองของ `address_type` เดียวกัน (DB-unique บน `(vendor_id, address_type, deleted_at)`) | แก้ที่อยู่ที่มีอยู่แทน |
| **ยังไม่ยืนยัน** — ไม่พบ delete guard | `vendors.service.ts`'s `delete()` เป็น soft-delete แบบไม่มีเงื่อนไข (ใน transaction ที่บรรทัดการ cascade-delete ไปยัง vendor-contact/address ถูก comment ไว้) ไม่มีการเช็ค PR/PO/GRN/pricelist ที่อ้างอิง | เดิมหน้านี้ระบุว่า "cannot delete — referenced by documents" เป็น error ที่บังคับใช้จริง; ให้ถือว่า**ยังไม่ถูกบังคับใช้**จนกว่าจะตรวจสอบซ้ำ |
| Warning "Vendor has no active contact" | ผู้ติดต่อทั้งหมด inactive หรือ deleted | เพิ่มหรือ reactivate อย่างน้อยหนึ่งผู้ติดต่อ |
| "Cannot have two primary contacts" | สองแถว `is_primary = true` | Toggle off primary เก่าก่อน |

## 4. Edge Cases

- **การเปลี่ยน tax-profile** ไม่ retro-edit เอกสารที่มีอยู่; snapshot บนแต่ละบรรทัดยังคงตามที่ posted
- **การเปลี่ยนชื่อ business-type** — `tb_vendor.business_type` JSON เก็บ array `{id, name}`; ผู้ขายยังคงเก็บชื่อเก่าจนกว่า maintenance job จะ refresh
- **Primary contact invariant** บังคับใช้ระดับ app ไม่ใช่ DB
- **Address types** — `contact_address`, `mailing_address`, `register_address`; มากที่สุดหนึ่งของแต่ละ type ต่อผู้ขาย
- **Address/contact soft-delete อิสระ** แต่ผู้ขายแต่ละรายควรเหลือผู้ติดต่อ active อย่างน้อยหนึ่งคน

---

## 5. โมเดลข้อมูล (Dev)

แหล่งที่มา: tenant schema

### 5.1 `tb_vendor`

| Field | Prisma Type | Nullable | คำอธิบาย |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key |
| `code` | `String @db.VarChar` | No | รหัสผู้ขายแบบสั้น |
| `name` | `String @db.VarChar` | No | ชื่อแสดงผล |
| `description` | `String? @db.VarChar` | Yes | Free text |
| `note` | `String? @db.VarChar` | Yes | Internal note |
| `business_type` | `Json? @db.JsonB` | Yes | Array ของ `{id, name}` refs ไปยัง `tb_vendor_business_type` (default `[]`) |
| `tax_profile_id` | `String? @db.Uuid` | Yes | Default tax profile สำหรับเอกสาร |
| `tax_profile_name` | `String? @db.VarChar` | Yes | สำเนาแสดงผลแบบ denormalised |
| `tax_rate` | `Decimal? @db.Decimal(15, 5)` | Yes | อัตรา snapshot ณ เวลา link (default `0`) |
| `is_active` | `Boolean?` | Yes | Active flag |
| `latitude` / `longitude` | `Decimal? @db.Decimal(10,7)` / `Decimal? @db.Decimal(11,7)` | Yes | พิกัดของสถานที่ผู้ขาย; ไม่พบฟิลด์ frontend ใดที่อ่านหรือเขียนค่านี้ในรอบนี้ |
| `tax_no` | `String? @db.VarChar` | Yes | เลขประจำตัวผู้เสียภาษี (ไทย 13 หลัก ไม่บังคับรูปแบบเพราะผู้ขายต่างประเทศแตกต่างกัน) มี index (`vendor_tax_no_idx`) เพิ่ม 2026-09-09 (`20260909203000_add_vendor_tax_branch_rating`) |
| `branch_no` | `String? @db.VarChar` | Yes | เลขที่สาขา; `"00000"` = สำนักงานใหญ่ เก็บเป็น string เพราะเลขศูนย์นำหน้ามีความหมาย เพิ่ม 2026-09-09 |
| `rating` | `Int?` | Yes | คะแนน 1–5 แบบกรอกเอง `null` = ยังไม่ให้คะแนน DB `CHECK "vendor_rating_chk" (rating BETWEEN 1 AND 5)` บวก DTO `z.number().int().min(1).max(5)` (`vendors.dto.ts:55`) เพิ่ม 2026-09-09 **ยังเป็น API เท่านั้น** — `types/vendor.ts` และ `routes/vendor-management/vendor/` ไม่มีฟิลด์สำหรับทั้งสามตัว (grep `tax_no|branch_no|rating` → 0 hit) |
| `default_currency_id`, `default_currency_code` | `UUID?`, `VarChar(3)?` | Yes | สกุลเงินเริ่มต้นและ snapshot ของรหัส (API เท่านั้น) |
| `credit_term_id`, `credit_term_name`, `credit_term_days` | `UUID?`, `VarChar?`, `Int?` | Yes | credit term เริ่มต้นและ snapshot ชื่อ / จำนวนวัน (API เท่านั้น) |
| `ap_chart_of_accounts_id` | `UUID?` | Yes | บัญชี AP posting; ไม่มี FK, validate ว่า postable ตอนเขียน |
| `info`, `dimension` | `Json?` | Yes | Metadata มาตรฐาน |
| `doc_version` | `Int` | No | เวอร์ชัน optimistic-lock (default `0`) |
| Audit columns | — | Yes | `created_*`, `updated_*`, `deleted_*` |

**Constraints:** `@@unique([code, name, deleted_at])` map `vendor_code_name_u` Index บน `code`, `name`, `(code, name)` FK ไปยัง `tb_tax_profile` `onDelete: NoAction`

### 5.2 `tb_vendor_address`

| Field | Prisma Type | Nullable | คำอธิบาย |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key |
| `vendor_id` | `String? @db.Uuid` | Yes | FK ไปยัง `tb_vendor` |
| `address_type` | `enum_vendor_address_type?` | Yes | `contact_address`, `mailing_address` หรือ `register_address` |
| `address_line1` | `String? @db.VarChar` | Yes | ถนน / บ้านเลขที่ / ซอย |
| `address_line2` | `String? @db.VarChar` | Yes | อาคาร / ชั้น |
| `sub_district` | `String? @db.VarChar` | Yes | ตำบล / แขวง |
| `district` | `String? @db.VarChar` | Yes | อำเภอ / เขต |
| `city` | `String? @db.VarChar` | Yes | สำหรับนอก TH |
| `province` | `String? @db.VarChar` | Yes | จังหวัด / รัฐ |
| `postal_code` | `String? @db.VarChar` | Yes | ZIP / postcode |
| `country` | `String? @db.VarChar` | Yes | ประเทศ |
| `is_active` | `Boolean?` | Yes | Active flag |
| `description`, `note`, `info`, `dimension` | — | Yes | Metadata มาตรฐาน |
| Audit columns | — | Yes | `created_*`, `updated_*`, `deleted_*` |

**Constraints:** `@@unique([vendor_id, address_type, deleted_at])` — มากที่สุดหนึ่งของแต่ละ address type ต่อผู้ขาย Index บน `(vendor_id, address_type)` และ `vendor_id`

`enum_vendor_address_type`: `contact_address`, `mailing_address`, `register_address`

### 5.3 `tb_vendor_contact`

| Field | Prisma Type | Nullable | คำอธิบาย |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key |
| `vendor_id` | `String? @db.Uuid` | Yes | FK ไปยัง `tb_vendor` |
| `name` | `String @db.VarChar` | No | ชื่อผู้ติดต่อ |
| `email` | `String? @db.VarChar` | Yes | Email |
| `phone` | `String? @db.VarChar` | Yes | Phone |
| `is_primary` | `Boolean?` | Yes | ผู้ติดต่อหลัก (default `false`) |
| `is_active` | `Boolean?` | Yes | Active flag |
| `description`, `note`, `info`, `dimension` | — | Yes | Metadata มาตรฐาน |
| Audit columns | — | Yes | `created_*`, `updated_*`, `deleted_*` |

**Constraints:** `@@unique([vendor_id, name, deleted_at])` Index บน `(vendor_id, name)` และ `vendor_id`

### 5.4 `tb_vendor_business_type`

Flat lookup — `id`, `name`, `description`, `note`, `is_active`, metadata มาตรฐาน, audit columns App-enforce unique `name` ในแถว non-deleted

### 5.5 `tb_certificate` / `tb_vendor_certificate` (certification)

ฟีเจอร์ vendor-certification ย้ายเข้ามาใน UI ของโมดูลนี้เมื่อ 2026-09-03: หน้าจอ master ตอนนี้คือ `routes/vendor-management/certification/` (เดิม `routes/config/certification/`, frontend commit `ac1e7c56`) และตาราง master ถูกเปลี่ยนชื่อจาก `tb_vendor_master_certificate` เป็น `tb_certificate` เมื่อ 2026-09-04 (`20260904133000_rename_eco_label_and_certificate`; index `certificate_code_u`, `certificate_name_u`) path ของ API **ไม่ได้** เปลี่ยน: gateway `api/config/:bu_code/vendor-master-certificates` (master) และ `api/config/:bu_code/vendor-certificates` (แถวต่อผู้ขาย), Bruno `config/vendor-master-certificates/*` และ `config/vendor-certificates/*`

| Table | วัตถุประสงค์ | ฟิลด์หลัก |
| --- | --- | --- |
| `tb_certificate` | แคตตาล็อกประเภทใบรับรองระดับ BU (ISO 9001, HACCP, …) | `code`, `name` (แต่ละตัว `@@unique` ร่วมกับ `deleted_at`), `description`, `note`, `is_active`, `attachments` JSON (`[]`), `info`, `dimension`, `doc_version`, audit |
| `tb_vendor_certificate` | ใบรับรองหนึ่งใบที่ผู้ขายหนึ่งรายถือ | `vendor_id`, `master_certificate_id` → `tb_certificate`, `certificate_no`, `issued_date`, `expiry_date`, `attachments` JSON ของ `{originalName, fileToken, contentType}`, `is_active`, `description`, `note`, `info`, `dimension`, `doc_version`, audit |

การเรียงลำดับ list เริ่มต้นของ master คือ `name:asc` (`vendor-master-certificate.service.ts`); ของแถวต่อผู้ขายคือ `created_at:desc` เป็นภาพสะท้อนของคู่ eco-label ฝั่งสินค้า (`tb_eco_label` / `tb_product_eco_label`, [product/01-data-model](/th/inventory/product/01-data-model) § 2.10)

## 6. กติกาทางธุรกิจ

- **Uniqueness** `(code, name)` unique ในผู้ขาย non-deleted มากที่สุดหนึ่งของแต่ละ `address_type` ต่อผู้ขาย (DB-unique) `name` ของ contact unique ภายในผู้ขาย (DB-unique)
- **Deletion guards — ยังไม่ยืนยัน** `vendors.service.ts`'s `delete()` เป็น soft-delete แบบไม่มีเงื่อนไข (การเรียก cascade-delete ต่อ `tb_vendor_contact`/`tb_vendor_address` ถูก comment ไว้) ไม่พบการเช็ค PR/PO/GRN/pricelist ที่เปิดอยู่
- **Validation** `code` และ `name` บังคับ `tax_rate` snapshot `tb_tax_profile` ณ เวลา link
- **Lifecycle** `is_active = false` ซ่อนจาก picker ใหม่; เอกสารที่มีอยู่ยังทำงานได้ ผู้ขายที่ active โดยไม่มี contact active ควร warn ใน UI
- **Primary contact invariant** มากที่สุดหนึ่ง `is_primary = true` ต่อผู้ขาย (app invariant)
- **การ propagate เปลี่ยน tax-profile** ไม่ retro-edit เอกสาร; snapshot ยังคงตามที่ posted
- **การเปลี่ยนชื่อ business-type** ต้องมี maintenance job มา refresh JSON snapshot บนผู้ขาย
- **Optimistic lock** PATCH header ผู้ขายต้องส่ง `doc_version`; client ต้อง echo `doc_version` ปัจจุบันตอน save มิฉะนั้นจะได้ `409 Conflict` และ version จะเพิ่มขึ้นเมื่อสำเร็จ ขอบเขตคือ header `tb_vendor` เท่านั้น — ตาราง child (`tb_vendor_address`, `tb_vendor_contact`) และ soft-delete ไม่ถูก guard
- **ช่วงของ rating** `rating` เป็นคอลัมน์ผู้ขายเพียงตัวเดียวที่มี value constraint ระดับ DB (`CHECK 1..5`); ค่าที่อยู่นอกช่วงถูก DTO ปฏิเสธก่อนถึงฐานข้อมูล
- **Default sort** `GET /vendors` ที่ไม่มี `?sort=` คืน `code:asc, id:asc` (`vendors.service.ts`, `withDefaultSort`, 2026-09-13)

## 7. การอ้างอิงข้ามโมดูล

- [purchase-request](/th/inventory/purchase-request) — PR detail อาจแนะนำผู้ขายที่ต้องการ
- [purchase-order](/th/inventory/purchase-order) — PO header bind ผู้ขายหนึ่งราย; FX, tax, credit terms default จากที่นี่
- [good-receive-note](/th/inventory/good-receive-note) — GRN inherit ผู้ขายจาก PO
- [vendor-pricelist](/th/inventory/vendor-pricelist) — pricelist และรอบ RFQ scope ต่อผู้ขาย
- [master-data/tax-profile](/th/inventory/master-data/tax-profile) — default tax profile ของผู้ขาย
- [master-data/credit-term](/th/inventory/master-data/credit-term) — default credit term ของผู้ขายไหลเข้า PO header

## 8. แหล่งอ้างอิง

- **Prisma:** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `tb_vendor` (line ~3859), `tb_vendor_address` (~3954), `tb_vendor_contact` (~3993), `tb_certificate` (~4025), `tb_vendor_certificate` (~4053), `tb_vendor_business_type` (~5836)
- **Migrations:** `20260904133000_rename_eco_label_and_certificate`, `20260909203000_add_vendor_tax_branch_rating`
- **Backend:** `../carmen-turborepo-backend/apps/micro-business/src/master/vendors/` (DTO `dto/vendors.dto.ts:53-55`), `master/vendor-master-certificate/`, `master/vendor-certificate/`
- **Frontend:** `../carmen-frontend/routes/vendor-management/vendor/`, `routes/vendor-management/certification/`
- **E2E:** `../carmen-frontend-e2e/tests/043-certification.spec.ts` (19 กรณี) + `docs/test-cases/gaps/043-certification-gap.md` (29 กรณีที่ยังไม่ครอบคลุม)
