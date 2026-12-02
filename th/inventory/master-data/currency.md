---
title: สกุลเงิน (Currency)
description: แคตตาล็อกสกุลเงินต่อ tenant, รายการอ้างอิง ISO และประวัติอัตราแลกเปลี่ยนแบบมีวันที่ — ขับเคลื่อนการแปลง FX ทั้งหมดบน PO, GRN, pricelist และ costing
published: true
date: '2026-12-02T13:39:58.000Z'
tags: master-data, currency, configuration, carmen-software
editor: markdown
dateCreated: 2026-05-16T08:00:00.000Z
---

# สกุลเงิน (Currency)

> **At a Glance**
> **เจ้าของ:** Sysadmin (ISO seed) / Product Admin (tenant catalogue) &nbsp;·&nbsp; **ตาราง:** `tb_currency_iso`, `tb_currency`, `tb_exchange_rate` &nbsp;·&nbsp; **ใช้โดย:** ทุกเอกสารที่มีราคา + costing engine &nbsp;·&nbsp; สกุลเงินที่ tenant เปิดใช้งาน + cache อัตรา "ปัจจุบัน"

![สกุลเงิน (Currency) screen](/screenshots/master-data/currency.png)

## 1. คืออะไร / ใครใช้

ข้อมูลหลักของ Currency ครอบคลุม **สามตารางใน schema สองชุด** ได้แก่ **ISO reference ใน backstage schema** (`tb_currency_iso` เดิมคือ schema "platform"), **tenant enabled-currencies catalogue** (`tb_currency`) พร้อม cache อัตรา "ปัจจุบัน" และ **ประวัติอัตราที่มีวันที่ระดับ tenant** (`tb_exchange_rate`) เมื่อรวมกันแล้วทำให้เอกสารที่มีราคาทุกใบสามารถถูกแสดงเป็นสกุลเงินใดก็ได้ที่ tenant เปิดใช้งาน และทำให้ costing engine สามารถเลือกอัตราที่ถูกต้องสำหรับวันที่ของเอกสารได้

แต่ละ tenant เลือก subset ของสกุลเงิน ISO ที่จะเปิดใช้งาน `default_currency_id` ของ BU (ดู [master-data/business-unit](/th/inventory/master-data/business-unit)) ชี้ไปยังหนึ่งในแถวที่เปิดใช้งานนี้ **บริหารจัดการโดย** Sysadmin (ISO seed) และ Product Admin (tenant catalogue); **อ่านโดย** developer ในเส้นทาง FX / costing และ tester ในการทดสอบเอกสารที่มี FX

## 2. งานที่พบบ่อย

| งาน | ที่ไหน | หมายเหตุ |
|---|---|---|
| เปิดใช้งานสกุลเงินสำหรับ tenant | Configuration → Master Data → Currency → **New** | เลือกรหัส ISO; dialog เติม `name` / `symbol` / `description` อัตโนมัติจาก **ค่าคงที่ ISO ในฝั่ง frontend** (`components/lookup/lookup-currency-iso`) ไม่ใช่จากการเรียก API `tb_currency_iso` ส่วน `exchange_rate` เริ่มที่ `0` และคงอยู่อย่างนั้นเว้นแต่จะพิมพ์ค่า — frontend commit `651e9cd9` (2026-09-03) ตัด fallback ปลอม `0.01` ที่เคยถูกเขียนเมื่อ fetch `/api/exchange-rate` (ซึ่งไม่มีอยู่จริง) ล้มเหลวออกไปแล้ว |
| ทับศัพท์สัญลักษณ์หรือชื่อ | Edit dialog | สำเนา tenant ใน `tb_currency.symbol` / `name` ทับ ISO row |
| ตั้ง default currency ของ BU | รายละเอียดของ [master-data/business-unit](/th/inventory/master-data/business-unit) | ต้องอ้างอิงแถว `tb_currency` ที่ active |
| บริหารจัดการอัตรา | ดู [master-data/exchange-rate](/th/inventory/master-data/exchange-rate) | ประวัติแบบมีวันที่อยู่ที่นั่น ไม่ใช่บนเอนทิตีนี้ |
| ยกเลิกการใช้งานสกุลเงิน | Toggle `is_active` | ถูกปฏิเสธสำหรับสกุลเงินหลักของ BU เอง (`tb_business_unit.default_currency_id`): toggle ทำผ่าน update ซึ่งตอบ `CURRENCY_BASE_READ_ONLY` (409) |
| เปิดดูสกุลเงินหลัก | คลิกแถวหรือการ์ดของมัน | เปิดแบบ**ดูอย่างเดียว** — ทุกช่องปิด ไม่มีปุ่ม Save พร้อมข้อความ "สกุลเงินหลักของ BU แก้ไขหรือลบไม่ได้ อัตราเป็น 1 เสมอ"; เมนูแถวและการ์ดลบไม่ได้ (frontend `47dad94f`) |
| Seed รหัส ISO ใหม่ | Backstage DB migration | tenant ไม่สามารถเขียน `tb_currency_iso` ได้ |

List ของสกุลเงินใช้ filter สถานะและ text filter ก่อน render:

```mermaid
flowchart TD
    A["สกุลเงินทั้งหมด"] --> B{"Status filter"}
    B -->|"All"| C["แสดงผลลัพธ์ทั้งหมด"]
    B -->|"Active"| D["แสดง is_active = true"]
    B -->|"Inactive"| E["แสดง is_active = false"]
    C --> F{"มี search term?"}
    D --> F
    E --> F
    F -->|"ใช่"| G["match code / name"]
    F -->|"ไม่"| H["ไม่มี text filter"]
    G --> I["แสดงผลลัพธ์ที่ filter แล้ว"]
    H --> I
```

> Diagram adapted from `carmen/docs/app/finance/currency-management/FD-currency-management.md` · verified against `carmen-frontend/routes/config/currency/currency-filter-fields.ts`, `carmen-turborepo-backend/apps/micro-business/src/master/currency/currency.service.ts:81` (2026-09-28) · Changes: there is no "Show active only?" yes/no toggle; the real Status filter (`currency-filter-fields.ts`) is All / Active / Inactive, matching the delivery-point pattern. Corrected the text-match fields to `code` / `name` only per `defaultSearchFields = ['code', 'name']` (`currency.service.ts:81`) — `description` is not a search field.

## 3. การตรวจสอบและข้อผิดพลาด

| อาการ / ข้อความ | สาเหตุ | การจัดการ |
|---|---|---|
| "Currency already exists" | `code` ซ้ำ (case-insensitive) ในแถว non-deleted | เลือก code อื่นหรือ reactivate แถวที่มี |
| เอกสารแสดง warning "rate not in history" | ไม่มี `tb_exchange_rate` row ที่ / ก่อนวันที่ของเอกสาร | เพิ่ม backdated rate ใน [master-data/exchange-rate](/th/inventory/master-data/exchange-rate) |
| `CURRENCY_BASE_READ_ONLY` (409) — "สกุลเงินหลักของ BU แก้ไขหรือลบไม่ได้" | `update()`, `patch()` หรือ `delete()` บนสกุลเงินที่เป็น `default_currency_id` ของ BU ที่เรียก (อ่านจาก `tb_business_unit` ฝั่ง backstage ผ่าน `get-base-currency-id.ts`; backend `6f57b3856`) — รวมถึงการปิดใช้งาน | ปล่อยสกุลเงินหลักไว้ตามเดิม — หน้าจอ Currency เปิดให้ดูอย่างเดียว |
| **ยังไม่ยืนยัน** — ไม่พบ guard ข้าม-schema, ค่า หรือการอ้างอิง | `CurrencyCreateSchema`/`CurrencyUpdateSchema` (`currency.dto.ts`) เช็คแค่ type ของ `code`/`exchange_rate`; `currency.service.ts`'s `create()`/`update()`/`delete()` ไม่เช็ค `tb_currency_iso` หารหัส ISO ที่ตรงกัน ไม่บังคับ `exchange_rate > 0` และไม่เช็คการอ้างอิงเอกสาร/pricelist ก่อน soft-delete | เดิมหน้านี้ระบุว่า "ISO code not found", "exchange rate must be > 0" และ "cannot delete — referenced by documents/pricelists" เป็น error ที่บังคับใช้จริง — ไม่พบทั้งสามข้อ ให้ถือว่า**ยังไม่ถูกบังคับใช้**จนกว่าจะตรวจสอบซ้ำ ข้อที่สี่ ("cannot inactivate — set as BU default") บังคับใช้แล้ว ดูแถวด้านบน |

## 4. Edge Cases

- **"Current" cache vs. history** `tb_currency.exchange_rate` เป็น *cache* ของ `tb_exchange_rate` ล่าสุด เอกสารใหม่ resolve ผ่านประวัติที่มีวันที่ก่อน; cache เป็น fallback (พร้อม warning)
- **การ inactivate ไม่ลบประวัติ** — เอกสารย้อนหลังยังคง render ตามอัตรา snapshot
- **สกุลเงินหลักถูกล็อก** ตั้งแต่ 2026-11-30 `default_currency_id` ของ BU ที่เรียกจะ update, patch (รวม toggle `is_active`) หรือ delete ไม่ได้ — `CURRENCY_BASE_READ_ONLY` (409)
- **Default sort** `GET /currencies` ที่ไม่มี `?sort=` คืน `code:asc, name:asc, id:asc` (`currency.service.ts`, `withDefaultSort`, 2026-09-13)
- **Override ระดับ tenant** — `tb_currency.name` / `symbol` ทับสำเนา ISO สำหรับการแสดงผล
- **ไม่มีการเช็คข้าม ISO** `tb_currency.code` เป็น string ที่พิมพ์เองได้อย่างอิสระตอนสร้าง — ไม่มีอะไรบังคับให้ตรงกับแถว `tb_currency_iso.iso_code`
- **Decimal places** `tb_currency.decimal_places` ควบคุมการ render เท่านั้น — storage เป็น `Decimal(15, 5)` สำหรับอัตรา และเงินปัดเศษเป็น 2 dp

---

## 5. โมเดลข้อมูล (Dev)

แหล่งที่มาแบบผสม: tenant + backstage schema (เปลี่ยนชื่อจาก "platform" เมื่อ 2026-10)

### 5.1 `tb_currency_iso` (backstage schema)

| Field | Prisma Type | Nullable | คำอธิบาย |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key |
| `iso_code` | `String @db.VarChar` | No | รหัส ISO 4217 (`USD`, `THB`, `EUR`) |
| `name` | `String @db.VarChar(255)` | No | ชื่อเต็ม (default `Unknown`) |
| `symbol` | `String @db.VarChar(10)` | No | สัญลักษณ์ (default `Unknown`) |

**Constraints:** `@@unique([iso_code])` map `currency_iso_iso_code_u` ใช้เป็นข้อมูลอ้างอิงเท่านั้น — ไม่มี audit columns

### 5.2 `tb_currency` (tenant)

| Field | Prisma Type | Nullable | คำอธิบาย |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key |
| `code` | `String @db.VarChar(3)` | No | รหัส ISO ที่ mirror มาจาก `tb_currency_iso` |
| `name` | `String @db.VarChar(100)` | No | ชื่อแสดงผลที่ tenant ทับศัพท์ได้ |
| `symbol` | `String? @db.VarChar(5)` | Yes | สัญลักษณ์ทับศัพท์ |
| `description` | `String?` | Yes | Free text (default `""`) |
| `decimal_places` | `Int?` | Yes | Default `2` |
| `is_active` | `Boolean?` | Yes | Active flag |
| `exchange_rate` | `Decimal? @db.Decimal(15, 5)` | Yes | Cache อัตราปัจจุบันเทียบ BU default (default `1`) |
| `exchange_rate_at` | `DateTime? @db.Timestamptz(6)` | Yes | Cache timestamp |
| `note`, `info`, `dimension` | — | Yes | Metadata มาตรฐาน |
| `doc_version` | `Int` | No | เวอร์ชัน optimistic-lock (default `0`) |
| Audit columns | — | Yes | `created_*`, `updated_*`, `deleted_*` |

**Constraints:** primary key บน `id`; uniqueness บน `code` บังคับใช้ที่ application layer มี reverse relations ไปยัง GRN, JV, PO, PR, pricelist, credit note และประวัติ exchange rate

### 5.3 `tb_exchange_rate` (tenant)

ดู [master-data/exchange-rate](/th/inventory/master-data/exchange-rate) สำหรับ schema เต็มและกฎการ resolution `@@unique([at_date, currency_id, deleted_at])`; FK ไปยัง `tb_currency` `onDelete: NoAction`

## 6. กติกาทางธุรกิจ

- **Uniqueness** `tb_currency.code` unique (case-insensitive) ในแถว non-deleted, เช็คระดับ app ใน `create()`/`update()`; `tb_currency_iso.iso_code` DB-unique หนึ่ง `tb_exchange_rate` ต่อ `(at_date, currency_id)`
- **Deletion guards** `delete()` ปฏิเสธสกุลเงินหลักของ BU (`CURRENCY_BASE_READ_ONLY`, 409) สกุลเงินอื่น soft-delete ได้โดยไม่เช็คการอ้างอิง แม้มีการอ้างอิงจากเอกสาร/pricelist (ยังไม่ยืนยันว่าเป็นการออกแบบโดยตั้งใจ)
- **Validation — ยังไม่ยืนยัน** ไม่พบการเช็คค่าบวกบน `exchange_rate` และไม่พบการเช็คข้ามกับ `tb_currency_iso` ใน `currency.service.ts` หรือ Zod DTO ของมัน
- **Lifecycle** สกุลเงิน inactive ซ่อนจาก picker ของเอกสารใหม่; เอกสารย้อนหลัง render จาก snapshot
- **Rate resolution** Engine เลือก `at_date <= document_date` ที่ใหญ่ที่สุดสำหรับ `currency_id`; fall back ไปที่ cache `tb_currency.exchange_rate` และ flag เอกสาร
- **BU default invariant — บังคับใช้กับสกุลเงินหลัก** `update()`, `patch()` และ `delete()` ตอบ `CURRENCY_BASE_READ_ONLY` (409) สำหรับ `default_currency_id` ของ BU ที่เรียก (`currency.service.ts`, `get-base-currency-id.ts`, backend `6f57b3856`); frontend เปิดแถวนั้นแบบดูอย่างเดียวและปิดปุ่ม Delete (`currency-dialog.tsx`, `use-currency-table.tsx`, `currency-card.tsx`)

## 7. การอ้างอิงข้ามโมดูล

- [master-data/exchange-rate](/th/inventory/master-data/exchange-rate) — ประวัติอัตราที่มีวันที่; กฎการ resolution
- [master-data/business-unit](/th/inventory/master-data/business-unit) — `default_currency_id` ชี้มาที่นี่
- [purchase-order](/th/inventory/purchase-order), [good-receive-note](/th/inventory/good-receive-note), [purchase-request](/th/inventory/purchase-request) — เอกสารบรรจุ currency + snapshot rate
- [vendor-pricelist](/th/inventory/vendor-pricelist) — การเปรียบเทียบ normalise เป็น BU default ผ่านอัตราที่มีวันที่
- [costing](/th/inventory/costing) — costing resolve อัตรา ณ วันรับของเป็น BU currency

## 8. แหล่งอ้างอิง

- **Prisma (tenant):** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `tb_currency` (line ~561), `tb_exchange_rate` (~769)
- **Prisma (backstage):** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` — `tb_currency_iso` (line ~428)
- **Bruno:** `config/currencies/*`; `master-data/currencies/GET-find-all-iso-master-data-currencies.bru` (รายการ ISO) หมายเหตุ: `master-data/currencies/GET-get-fleet-summary-master-data-currencies.bru` เป็น request ของ platform ที่วางผิดที่ (`/api-system/clusters/summary`) และไม่เกี่ยวกับสกุลเงินเลย
- **E2E:** `../carmen-frontend-e2e/tests/040-currency.spec.ts` + `docs/test-cases/gaps/040-currency-gap.md`
- **Frontend:** `../carmen-frontend/routes/config/currency/`
