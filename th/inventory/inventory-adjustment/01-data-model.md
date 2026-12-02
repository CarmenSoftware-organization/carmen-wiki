---
title: การปรับสต๊อก (Inventory Adjustment) — Data Model
description: เอนทิตี ฟิลด์ ความสัมพันธ์ และ enum ของโมดูล inventory-adjustment
published: true
date: '2026-12-02T13:54:48.000Z'
tags: inventory-adjustment, data-model, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T13:00:00.000Z
---

# การปรับสต๊อก (Inventory Adjustment) — Data Model

> **At a Glance**
> **ตาราง:** `tb_adjustment_type` (ตัวจำแนก reason) &nbsp;·&nbsp; `tb_stock_in` / `tb_stock_in_detail` (ขาเข้า) &nbsp;·&nbsp; `tb_stock_out` / `tb_stock_out_detail` (ขาออก) &nbsp;·&nbsp; ตาราง `_comment` แยกตามระดับ
> **กลุ่มผู้ใช้:** Developer / Auditor (เอกสารอ้างอิงสำหรับ dev)
> **FK สำคัญ:** `stock_in_detail.inventory_transaction_id` / `stock_out_detail.inventory_transaction_id → tb_inventory_transaction` (เติมตอน post); detail `→ tb_product`; header `→ tb_location` / `tb_adjustment_type` ไม่มี FK หรือลิงก์ JSON จากเอกสาร rollup ของ [physical-count](/th/inventory/physical-count) กลับไปยังการนับ (spot-check ไม่เขียนอะไรเลย)
> **รูปแบบ audit:** มาตรฐาน `created_*` / `updated_*` / `deleted_*`; **สองต้นเอกสารคู่ขนาน ไม่มี parent `tb_inventory_adjustment` ร่วม** — ทิศทางถูกกำกับโดย `tb_adjustment_type.type ∈ {stock_in, stock_out}`

> **แหล่งความจริง:** Prisma schema ของ backend อ่านไฟล์เหล่านี้ก่อนเสมอเมื่อเขียนหรืออัปเดตหน้านี้:
> - `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma`
> - `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma`
>
> ไฟล์ `generated/client/schema.prisma` ภายในแต่ละ package เป็นสำเนาที่ generate อัตโนมัติและไม่ใช่แหล่งอ้างอิงที่เชื่อถือได้

## 1. ภาพรวม

โมดูล Inventory Adjustment คือ **เลเยอร์เอกสาร** สำหรับการแก้ไข stock-in / stock-out ด้วยมือ — write-offs, write-ons, ของพบใหม่, การปรับจากการหมดอายุ / เสียหาย / แตกหัก ที่ไม่ไหลผ่านเอกสาร procurement (GRN) หรือบริโภค (Store Requisition) ต่างจากโมดูลเอกสารอื่น ๆ โมดูล adjustment **ไม่ได้เป็นเจ้าของโมเดล `tb_inventory_adjustment` เดี่ยว** ใน Prisma schema canonical: รูปแบบที่ persist คือ **สองต้นเอกสารคู่ขนาน** — `tb_stock_in` (ขาเข้า) และ `tb_stock_out` (ขาออก) — เชื่อมด้วยตารางจำแนกร่วม `tb_adjustment_type` ที่ถือ `code` / `name` (เช่น `FOUND_STOCK`, `BREAKAGE`) และมี key เป็น `enum_adjustment_type` (`stock_in` / `stock_out` / `eop_in` / `eop_out`)

ทั้ง `tb_stock_in` และ `tb_stock_out` ดำเนินตามโครงสร้างหลักของเอกสาร — header (`si_no` / `so_no`, `si_date` / `so_date`, location, adjustment-type, `doc_status`, คอลัมน์ workflow, comments) บวกแถวรายละเอียดลูก (ต่อ product พร้อม `qty`, `cost_per_unit`, `total_cost`, `expired_at` ฝั่ง stock-in และ back-reference `inventory_transaction_id` ไปยัง ledger ของ [inventory](/th/inventory/inventory)) **ตั้งแต่ 2026-07-30 (`281a16399`) `StockInService.create()` / `StockOutService.create()` เขียน `doc_status = draft`** และไม่แตะ ledger เลย; `commit()` (`PATCH /{id}/commit`) คือ posting event — มันเขียนแถว `tb_inventory_transaction` ที่มี `inventory_doc_type = stock_in` / `stock_out` ต่อบรรทัด ประทับ `inventory_transaction_id` บน detail และ flip header เป็น `completed` `voidStockIn` / `voidStockOut` ตั้ง `voided` (บวก `deleted_at`); `in_progress` และ `cancelled` อยู่ใน `enum_doc_status` ที่ใช้ร่วมกัน แต่โมดูลนี้ไม่เคยเขียน **Dimension ต่อบรรทัด (รอบ 2026-11)** แขวนอยู่กับแถว detail ผ่านตาราง junction `tb_stock_in_detail_dimension` / `tb_stock_out_detail_dimension` (คอลัมน์ค่าแบบมี type, `@@unique([stock_in_detail_id|stock_out_detail_id, dimension_id])`); คอลัมน์ JSON `dimension` ตัวเก่าบน header, detail และ `tb_adjustment_type` ถูกถอดไปเมื่อ dimension ระดับบรรทัดย้ายมาเป็นตารางเหล่านี้ (`36b4abf27`, `6eb676345`) และ dedupe key ของ detail ย่อเหลือ `[stock_in_id|stock_out_id, product_id, deleted_at]` ข้อมูล lot อยู่ที่ฝั่ง inventory transaction (`current_lot_no` / `from_lot_no` บน `tb_inventory_transaction_detail`, `lot_no` / `lot_index` บน `tb_inventory_transaction_cost_layer` สร้างโดยระบบในรูปแบบ `{location_code}{YYMM}{seq4}` จาก `buildLotNo`) **ไม่ใช่** บนแถว detail ของ stock-in / stock-out และไม่มี UI เลือก lot ใด ๆ ใน frontend ของโมดูลนี้

โมดูลนี้อยู่ **ระหว่างพื้นที่ปฏิบัติการและ ledger ของ inventory** เมธอด `submit()` ของ [physical-count](/th/inventory/physical-count) สร้างแถว `tb_stock_in` (ส่วนเกิน) / `tb_stock_out` (ขาด) โดยตรงที่ `doc_status = completed` พร้อม `adjustment_type_id` แบบ `eop_in` / `eop_out` ของ BU — และตั้งแต่โค้ดรอบ 2026-10 มัน**post ผ่าน `executeAdjustmentIn/Out`** ใน transaction เดียวกัน (ตรวจซ้ำ 2026-10-27; ผลสรุป "ไม่เคยเรียก ledger" ของ 2026-09-22 ใช้ไม่ได้อีกแล้ว) แถวเหล่านั้นจึงมี `inventory_transaction_id` เหมือนเอกสาร manual ที่ commit แล้ว POS sale import เป็นผู้สร้าง `tb_stock_out` รายที่สาม (type `SALE`, ตั้ง `sales_consumption_id`) write-off ของ [wastage-reporting](/th/inventory/inventory-adjustment/wastage-reporting) สร้าง `tb_stock_out` ต่อ location และ commit ผ่าน `executeAdjustmentOut` ในการเรียกเดียวกัน ทุก commit แบบ manual เรียก `InventoryTransactionService` ตัวเดียวกัน (`executeAdjustmentIn` / `executeAdjustmentOut`) กับที่ GRN, SR และ period-end ใช้ ป้อน [costing](/th/inventory/costing) สำหรับการสร้าง FIFO layer / refresh weighted-average ไม่มีโค้ด GL/journal ในโมดูลนี้ — แกน GL ของเดือน 2026-09 (`tb_gl_jv*`) ไม่มี hook จาก stock-in / stock-out

## 2. เอนทิตี

### 2.1 tb_adjustment_type

**ตัวจำแนก reason-code** สำหรับทั้งเอกสาร `tb_stock_in` และ `tb_stock_out` แถว reason-code มี `code` (เช่น `BREAKAGE`, `FOUND_STOCK`), `name` ที่อ่านได้, ทิศทางที่ถูกจำกัดผ่าน `enum_adjustment_type` (สี่ค่า — ดูหัวข้อ 4) และ `description` แบบข้อความอิสระ Reason code ดูแลบนหน้าจอ master-data แยกต่างหาก (`/config/adjustment-type`, [master-data/adjustment-type](/th/inventory/master-data/adjustment-type)) และตอนสร้างเอกสาร adjustment ใช้ขับการกรองรายการ reason ตามทิศทาง (lookup ของฟอร์มส่ง filter active-only + `type` ไปที่ server) ตารางนี้ตอนนี้มี `chart_of_accounts_id` ที่ nullable (contra GL account, ไม่มี Prisma relation; DTO ของ create/update รับค่านี้): ไม่มีการ post GL จากมันเลย แต่ physical-count ตอน submit อ่านมันเพื่อเติม dimension default ที่บังคับให้บรรทัด stock-in / stock-out ชดเชยที่มันสร้าง และมันเข้ามีส่วนในการบังคับกฎ dimension ตอน commit IA ผ่าน account mapping (ซึ่ง key ด้วย `adjustment_type_id`) ไม่มี flag บังคับแนบเอกสารหรือ flag ตรวจสอบคุณภาพ — `info` มีอยู่ใน schema แต่ไม่มีโค้ดในโมดูลนี้อ่านหรือเขียน key ที่รู้จักบนมัน (คอลัมน์ JSON `dimension` ตัวเก่าถูกถอดไปพร้อม refactor dimension ระดับบรรทัดรอบ 2026-11)

| ฟิลด์ | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | -------- |
| `doc_version` | `Int @db.Integer` | No | ตัวนับ optimistic-concurrency; default `0` |
| `id` | `String @db.Uuid` | No | Primary key; `gen_random_uuid()` |
| `code` | `String @db.VarChar` | No | Reason-code mnemonic เช่น `BREAKAGE`, `FOUND_STOCK` Unique ภายใน `deleted_at` |
| `name` | `String @db.VarChar` | No | ชื่อแสดงสำหรับ UI picker |
| `type` | `enum_adjustment_type` | No | ตัวจำแนกทิศทาง: `stock_in` หรือ `stock_out` สำหรับ adjustment ที่ผู้ใช้สร้าง (lookup ของฟอร์มกรองที่ server ด้วยค่านี้ร่วมกับ is_active — ดู § 3 หมายเหตุข้อ 1); `eop_in`/`eop_out` เป็นค่าสงวนสำหรับ period-end ที่ picker ของโมดูลนี้ไม่แสดง |
| `description` | `String @db.VarChar` | Yes | คำอธิบายแบบข้อความอิสระ |
| `chart_of_accounts_id` | `String @db.Uuid` | Yes | บัญชี GL ฝั่งตรงข้ามของประเภทการปรับปรุงนี้ (ไม่มี Prisma relation) service ของ adjustment-type ตรวจว่าเป็นบัญชี active ที่ไม่ใช่ header/summary ไม่ได้ใช้ post GL; physical-count อ่านเพื่อ default dimension บังคับของบรรทัดชดเชย และถูก resolve เป็น key ของ account mapping ตอนบังคับ dimension ของ commit IA |
| `is_active` | `Boolean` | Yes | Default `true` Reason ที่ inactive ถูกซ่อนจาก picker ของเอกสารใหม่ แต่ยังอ่านได้บนเอกสารประวัติ |
| `note` | `String @db.VarChar` | Yes | บันทึกแบบข้อความอิสระ |
| `info` | `Json @db.JsonB` | Yes | Extension bag; default `{}` ไม่พบ key ที่รู้จักถูกอ่านหรือเขียนที่ไหนในโมดูลนี้เลย ทั้ง frontend และ backend |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp การสร้าง; default `now()` |
| `created_by_id` | `String @db.Uuid` | Yes | ID ของผู้สร้าง |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp การอัปเดตล่าสุด |
| `updated_by_id` | `String @db.Uuid` | Yes | ID ของผู้อัปเดต |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp soft-delete; non-null ซ่อนแถวจาก picker ของเอกสารใหม่ |
| `deleted_by_id` | `String @db.Uuid` | Yes | ID ของผู้ทำ soft-delete |

**Constraints:** `@id` บน `id` Back-relations: many `tb_stock_in`, many `tb_stock_out`, many `tb_account_mapping`
**Indexes:** `@@unique([code, deleted_at])` เป็น `AT1_code_u`; `@@index([code])` เป็น `AT1_code_idx`

### 2.2 tb_stock_in

**Header เอกสาร adjustment ขาเข้า** หนึ่งแถวต่อหนึ่งเหตุการณ์ stock-in ถือเลขที่เอกสาร (`si_no`), วันที่เอกสาร (`si_date`), location (ปลายทางของขาเข้า), `adjustment_type` ที่เลือก, คอลัมน์ `doc_status` และคอลัมน์ workflow ชุดหนึ่ง บวกคอลัมน์ audit-trail มาตรฐาน Comments แขวนอยู่กับ `tb_stock_in_comment`; แถว detail ต่อ product แขวนอยู่กับ `tb_stock_in_detail` **คอลัมน์ `workflow_*` และ `user_action` มีอยู่บนตารางนี้ แต่ `stock-in.service.ts` ไม่เคยตั้งค่าหรืออ่านมันเลย** — โมดูลนี้ไม่มีการเรียก workflow orchestrator ที่ไหนใน code การสร้าง/อัปเดต/void จึงเป็นโครงที่ตายแล้ว ไม่ใช่ feature ที่ทำงานจริง

| ฟิลด์ | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | -------- |
| `id` | `String @db.Uuid` | No | Primary key |
| `si_date` | `DateTime @db.Timestamptz(6)` | Yes | วันที่เอกสาร ตรวจสอบฝั่ง client เทียบกับช่วงงวดปัจจุบัน (Zod, `ia-form-schema.ts`) **และ**ฝั่ง server ตอน create และ commit — ต้องอยู่ใน `tb_inventory_period` ที่ `open`/`locked` (`assertDateInOpenPeriod`, `STOCK_IN_DATE_OUTSIDE_OPEN_PERIOD`, 422); commit ปฏิเสธวันที่ null (`STOCK_IN_DATE_REQUIRED`) เมื่อ create ไม่ได้รับวันที่ จะตั้งค่าเริ่มต้นภายในงวดที่ active ภายใต้ FIFO stock-in ลงวันที่ก่อนการรับล่าสุดที่ post แล้วของสินค้าเดียวกันที่ location เดียวกันในงวดไม่ได้ (`STOCK_IN_DATE_BEFORE_LATEST_RECEIPT`, 422, ตรวจตอน create, save และ commit) ขับการออกเลข `si_no` และ `at_period` ของ ledger |
| `si_no` | `String @db.VarChar` | Yes | เลขที่ stock-in ที่อ่านได้; unique ภายใน `deleted_at` จองตอน create จาก `si_date` โดย `reserveStockDocumentNumbers` (type `STOCK-IN`) ภายใน transaction ที่สร้างเอกสาร |
| `description` | `String @db.VarChar` | Yes | คำอธิบายข้อความอิสระระดับ header; optional (สูงสุด 256 ตัวอักษรฝั่ง client) ไม่บังคับ |
| `adjustment_type_id` | `String @db.Uuid` | Yes | FK ไป `tb_adjustment_type.id` (`onDelete: NoAction`) picker กรองเหลือ `type = stock_in` ที่ server (ร่วมกับ is_active); backend ตรวจสอบเพียงว่าแถวที่อ้างอิงมีอยู่จริง ไม่ตรวจ `type` |
| `adjustment_type_code` | `String @db.VarChar` | Yes | Snapshot ของ reason code ที่เลือก |
| `doc_status` | `enum_doc_status` | No | Schema default `draft` — และตอนนี้ `create()` เขียนค่านั้นพอดี `commit()` → `completed`; `voidStockIn()` → `voided` (+ `deleted_at`) `in_progress` และ `cancelled` ไม่เคยถูกกำหนดโดยโมดูลนี้ (ดู [02 — กติกาทางธุรกิจ](/th/inventory/inventory-adjustment/02-business-rules) § 5) `update()` ปฏิเสธ payload ที่ `doc_status ≠ draft` (`STOCK_IN_STATUS_CHANGE_NOT_ALLOWED`) |
| `location_id` | `String @db.Uuid` | Yes | FK ไป `tb_location.id` — location ปลายทางสำหรับขาเข้า |
| `location_code` | `String @db.VarChar` | Yes | Snapshot ของรหัส location |
| `location_name` | `String @db.VarChar` | Yes | Snapshot ของชื่อ location |
| `workflow_id` | `String @db.Uuid` | Yes | ไม่ถูกใช้โดยโมดูลนี้ (ดูหมายเหตุด้านบน) |
| `workflow_name` | `String @db.VarChar` | Yes | ไม่ถูกใช้โดยโมดูลนี้ |
| `workflow_history` | `Json @db.JsonB` | Yes | ไม่ถูกใช้โดยโมดูลนี้; default `{}` |
| `workflow_current_stage` | `String @db.VarChar` | Yes | ไม่ถูกใช้โดยโมดูลนี้ |
| `workflow_previous_stage` | `String @db.VarChar` | Yes | ไม่ถูกใช้โดยโมดูลนี้ |
| `workflow_next_stage` | `String @db.VarChar` | Yes | ไม่ถูกใช้โดยโมดูลนี้ |
| `user_action` | `Json @db.JsonB` | Yes | ไม่ถูกใช้โดยโมดูลนี้; default `{}` |
| `last_action` | `enum_last_action` | Yes | Schema default `submitted`; ไม่พบว่าโมดูลนี้เปลี่ยนสถานะนี้ |
| `last_action_at_date` | `DateTime @db.Timestamptz(6)` | Yes | ไม่พบว่าโมดูลนี้ตั้งค่า |
| `last_action_by_id` | `String @db.Uuid` | Yes | ไม่พบว่าโมดูลนี้ตั้งค่า |
| `last_action_by_name` | `String @db.VarChar` | Yes | ไม่พบว่าโมดูลนี้ตั้งค่า |
| `note` | `String @db.VarChar` | Yes | บันทึกแบบข้อความอิสระ |
| `info` | `Json @db.JsonB` | Yes | Extension bag; default `{}` `create()` ส่งผ่านค่าที่ client ให้มาโดยไม่แก้ไข (`info: item.info || null`); ไม่มี key ที่รู้จักถูก interpret โดย backend ของโมดูลนี้ `voidStockIn()` เก็บเหตุผลการ void ไว้เป็น `info.void_reason` |
| `doc_version` | `Int @db.Integer` | No | ตัวนับ optimistic-concurrency; default `0` ตรวจสอบใน `where` clause ของ update |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp การสร้าง |
| `created_by_id` | `String @db.Uuid` | Yes | ID ของผู้สร้าง |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp การอัปเดตล่าสุด |
| `updated_by_id` | `String @db.Uuid` | Yes | ID ของผู้อัปเดต |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp soft-delete **`voidStockIn()` ตั้งค่านี้พร้อมกับ `doc_status = voided`** ในการ update ครั้งเดียวกัน — เอกสารที่ void แล้วจึงหลุดจากทุก query ที่กรอง `deleted_at: null` รวมทั้ง list และ detail endpoint เอกสารที่ void แล้วไม่ใช่แค่ถูก flag badge แต่เข้าถึงไม่ได้ผ่าน API ปกติอีกต่อไป |
| `deleted_by_id` | `String @db.Uuid` | Yes | ID ของผู้ทำ soft-delete |

**Constraints:** `@id` บน `id` FKs: `adjustment_type_id → tb_adjustment_type.id` (`NoAction`); `location_id → tb_location.id` (`NoAction`) Back-relations: many `tb_stock_in_detail`, many `tb_stock_in_comment`
**Indexes:** `@@unique([si_no, deleted_at])` เป็น `SI1_si_no_u`; `@@index([si_no])` เป็น `SI0_si_no_idx`

### 2.3 tb_stock_in_detail

**บรรทัด detail ต่อ product บนเอกสาร stock-in** หนึ่งแถวต่อบรรทัดสินค้าที่ได้รับผลกระทบ; ถือ `qty` (บวกสำหรับขาเข้า), `cost_per_unit`, `total_cost` และ back-reference `inventory_transaction_id` ที่ลิงก์ไปยังแถว ledger ของ [inventory](/th/inventory/inventory) เนื่องจากการ post เกิดขึ้นตอน commit (§ 1) `inventory_transaction_id` จึงถูกเติมในทุกแถวจริง — ไม่มีช่วง draft ที่ค่านี้เป็น null `cost_per_unit` ให้ผู้ใช้กรอกได้บนหน้าจอนี้ (เติมเริ่มต้นจากค่า setting `si.cost-from` ของ BU เป็นข้อเสนอ) และเป็นค่าที่ ledger ใช้จริงในการสร้าง cost layer Comments และ attachments ต่อบรรทัด detail แขวนอยู่กับ `tb_stock_in_detail_comment`; dimension ต่อบรรทัดแขวนอยู่กับ `tb_stock_in_detail_dimension`

| ฟิลด์ | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | -------- |
| `id` | `String @db.Uuid` | No | Primary key |
| `inventory_transaction_id` | `String @db.Uuid` | Yes | FK ไป `tb_inventory_transaction.id` — เป็น `null` ขณะเอกสารยังเป็น `draft`; ประทับโดย `commit()` ในทรานแซกชันเดียวกับการเขียน ledger |
| `stock_in_id` | `String @db.Uuid` | No | FK ไป `tb_stock_in.id` |
| `sequence_no` | `Int` | Yes | ลำดับบรรทัดภายในเอกสาร; default `1` |
| `description` | `String @db.VarChar` | Yes | คำอธิบายข้อความอิสระสำหรับบรรทัด |
| `comment` | `String @db.VarChar` | Yes | Comment ข้อความอิสระสำหรับบรรทัด |
| `product_id` | `String @db.Uuid` | No | FK ไป `tb_product.id` บังคับ; ต้องมีแถว `tb_product` จริง ไม่งั้น `create()` ปฏิเสธด้วย `"Product not found: <ids>"` |
| `product_code` | `String @db.VarChar` | Yes | Snapshot ของรหัสสินค้า |
| `product_name` | `String @db.VarChar` | Yes | Snapshot ของชื่อสินค้า |
| `product_local_name` | `String @db.VarChar` | Yes | Snapshot แบบ localised |
| `product_sku` | `String @db.VarChar` | Yes | Snapshot ของ SKU |
| `qty` | `Decimal @db.Decimal(20, 5)` | Yes | ปริมาณขาเข้าใน UoM base Zod ฝั่ง client บังคับ `qty >= 0` (ผ่อนจาก `>= 1`; รับปริมาณเศษส่วน); default `0` |
| `cost_per_unit` | `Decimal @db.Decimal(20, 5)` | Yes | ต้นทุนต่อหน่วยใน base currency ผู้ใช้กรอกบนบรรทัด Stock-In (เติมเริ่มต้นจากค่า `si.cost-from` ของ BU เป็นค่าแนะนำ, แก้ไขได้); default `0` ส่งตรงไป `executeAdjustmentIn` เป็นต้นทุนของ layer ใหม่ |
| `total_cost` | `Decimal @db.Decimal(20, 5)` | Yes | `qty × cost_per_unit` คำนวณฝั่ง client; default `0` |
| `expired_at` | `DateTime @db.Timestamptz(6)` | Yes | วันหมดอายุของบรรทัด (migration `20260731120000_add_inflow_price_expiry`; DTO/swagger ตั้งแต่ 2026-08-03) รับตอน create, save และ endpoint ของ detail และคืนโดย `GET /details`; ฟอร์มที่ ship ไม่มีช่องกรอก |
| `note` | `String @db.VarChar` | Yes | บันทึกแบบข้อความอิสระ |
| `info` | `Json @db.JsonB` | Yes | Extension bag; default `{}` ส่งผ่านโดยไม่แก้ไขโดย `create()`; ไม่มี key ที่รู้จัก (ไม่มีฟิลด์ lot/expiry — โมดูลนี้ไม่มี UI สำหรับป้อน lot) |
| `doc_version` | `Int @db.Integer` | No | ตัวนับ optimistic-concurrency; default `0` FE ส่งค่านี้กลับไปกับทุกแถวที่แก้บน `/save` (ไม่ส่งทำให้ `/save` ตอบ `stock_in_detail.update.N.doc_version: Required`) |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp การสร้าง |
| `created_by_id` | `String @db.Uuid` | Yes | ID ของผู้สร้าง |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp การอัปเดตล่าสุด |
| `updated_by_id` | `String @db.Uuid` | Yes | ID ของผู้อัปเดต |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp soft-delete |
| `deleted_by_id` | `String @db.Uuid` | Yes | ID ของผู้ทำ soft-delete |

**Constraints:** `@id` บน `id` FKs: `inventory_transaction_id → tb_inventory_transaction.id` (`NoAction`); `product_id → tb_product.id` (`NoAction`); `stock_in_id → tb_stock_in.id` (`NoAction`) Back-relations: many `tb_stock_in_detail_comment`, many `tb_stock_in_detail_dimension` (cascade delete ตามบรรทัด)
**Indexes:** `@@unique([stock_in_id, product_id, deleted_at])` เป็น `SIT1_stock_in_product_u` (คอลัมน์ `dimension` เก่าหลุดจาก dedupe key เมื่อ dimension ระดับบรรทัดกลายเป็นแถว); `@@index([stock_in_id, product_id])` เป็น `SIT2_stock_in_product_idx`; `@@index([stock_in_id])` เป็น `SIT2_stock_in_idx`

ตารางคอมเมนต์ / ไฟล์แนบของโมดูลนี้ถูกแยกไปอีกหน้า — ดู [01a — โมเดลข้อมูล — ตารางคอมเมนต์](/th/inventory/inventory-adjustment/01a-data-model-comments)

### 2.4 tb_stock_out

**Header เอกสาร adjustment ขาออก** เป็นภาพสะท้อนของ `tb_stock_in` ด้วย `so_no` / `so_date` ฟิลด์ workflow / status / audit เหมือนกัน (และไม่ถูกใช้เหมือนกันด้วย — ดู § 2.2) ลูกตาราง comment / detail / detail-comment ก็เหมือนกัน

| ฟิลด์ | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | -------- |
| `id` | `String @db.Uuid` | No | Primary key |
| `so_date` | `DateTime @db.Timestamptz(6)` | Yes | วันที่เอกสาร |
| `so_no` | `String @db.VarChar` | Yes | เลขที่ stock-out ที่อ่านได้; unique ภายใน `deleted_at` จองตอน create จาก `so_date` โดย `reserveStockDocumentNumbers` (type `STOCK-OUT`) ภายใน transaction ที่สร้างเอกสาร |
| `description` | `String @db.VarChar` | Yes | คำอธิบายระดับ header; optional |
| `adjustment_type_id` | `String @db.Uuid` | Yes | FK ไป `tb_adjustment_type.id` (`onDelete: NoAction`) Picker กรองเหลือ `type = stock_out` ที่ server (ร่วมกับ is_active) |
| `adjustment_type_code` | `String @db.VarChar` | Yes | Snapshot |
| `doc_status` | `enum_doc_status` | No | Schema default `draft` — เขียนโดย `StockOutService.create()`; `commit()` → `completed` (หลังการตรวจ on-hand ล่วงหน้าและการเขียน ledger); `voidStockOut()` → `voided` (+ `deleted_at`) วงจรชีวิตเดียวกับ `tb_stock_in` (§ 2.2) |
| `location_id` | `String @db.Uuid` | Yes | FK ไป `tb_location.id` — location ต้นทางสำหรับขาออก |
| `location_code` | `String @db.VarChar` | Yes | Snapshot |
| `location_name` | `String @db.VarChar` | Yes | Snapshot |
| `workflow_id` | `String @db.Uuid` | Yes | ไม่ถูกใช้โดยโมดูลนี้ |
| `workflow_name` | `String @db.VarChar` | Yes | ไม่ถูกใช้โดยโมดูลนี้ |
| `workflow_history` | `Json @db.JsonB` | Yes | ไม่ถูกใช้โดยโมดูลนี้; default `{}` |
| `workflow_current_stage` | `String @db.VarChar` | Yes | ไม่ถูกใช้โดยโมดูลนี้ |
| `workflow_previous_stage` | `String @db.VarChar` | Yes | ไม่ถูกใช้โดยโมดูลนี้ |
| `workflow_next_stage` | `String @db.VarChar` | Yes | ไม่ถูกใช้โดยโมดูลนี้ |
| `user_action` | `Json @db.JsonB` | Yes | ไม่ถูกใช้โดยโมดูลนี้; default `{}` |
| `last_action` | `enum_last_action` | Yes | Schema default `submitted`; ไม่พบว่าโมดูลนี้เปลี่ยนสถานะนี้ |
| `last_action_at_date` | `DateTime @db.Timestamptz(6)` | Yes | ไม่พบว่าโมดูลนี้ตั้งค่า |
| `last_action_by_id` | `String @db.Uuid` | Yes | ไม่พบว่าโมดูลนี้ตั้งค่า |
| `last_action_by_name` | `String @db.VarChar` | Yes | ไม่พบว่าโมดูลนี้ตั้งค่า |
| `note` | `String @db.VarChar` | Yes | ข้อความอิสระ |
| `info` | `Json @db.JsonB` | Yes | Extension bag; ส่งผ่านโดยไม่แก้ไข ไม่มี key ที่รู้จัก `voidStockOut()` เก็บเหตุผลการ void ไว้เป็น `info.void_reason` |
| `doc_version` | `Int @db.Integer` | No | Default `0` |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp การสร้าง |
| `created_by_id` | `String @db.Uuid` | Yes | ID ของผู้สร้าง |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp การอัปเดตล่าสุด |
| `updated_by_id` | `String @db.Uuid` | Yes | ID ของผู้อัปเดต |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp soft-delete |
| `deleted_by_id` | `String @db.Uuid` | Yes | ID ของผู้ทำ soft-delete |

**Constraints:** `@id` บน `id` FKs: `adjustment_type_id → tb_adjustment_type.id` (`NoAction`); `location_id → tb_location.id` (`NoAction`); `sales_consumption_id → tb_sales_consumption.id` (stock-out ที่ Sales Consumption สร้างขึ้น) Back-relations: many `tb_stock_out_detail`, many `tb_stock_out_comment`
**Indexes:** `@@unique([so_no, deleted_at])` เป็น `SO1_so_no_u`; `@@index([so_no])` เป็น `SO0_so_no_idx`

### 2.5 tb_stock_out_detail

**บรรทัด detail ต่อ product บนเอกสาร stock-out** รูปทรงคล้าย `tb_stock_in_detail` แต่ `cost_per_unit`/`total_cost` **ไม่ถูกตั้งค่าโดย `create()`** (คงเป็น `0` ขณะเอกสารเป็น `draft`) Grid ซ่อนคอลัมน์ `cost_per_unit` สำหรับ Stock-Out ตอนแก้ไข ตอน **commit** ledger แก้ต้นทุนจริง — FIFO บริโภคจาก layer เก่าสุดก่อน, Average ใช้ค่าเฉลี่ยปัจจุบัน (ต่อ location บน `average_per_location`) — และ `getPostedCost` คัดลอก `cost_per_unit` / `total_cost` ที่ post แล้วกลับลงแถว detail พร้อม `inventory_transaction_id` (เช่นเดียวกับ wastage write-off, stock-out จาก POS sale และบรรทัดขาดของการนับ) dimension ต่อบรรทัดแขวนอยู่กับ `tb_stock_out_detail_dimension`

| ฟิลด์ | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | -------- |
| `id` | `String @db.Uuid` | No | Primary key |
| `inventory_transaction_id` | `String @db.Uuid` | Yes | FK ไป `tb_inventory_transaction.id`; เป็น `null` บน `draft` ประทับโดย `commit()` |
| `stock_out_id` | `String @db.Uuid` | No | FK ไป `tb_stock_out.id` |
| `sequence_no` | `Int` | Yes | ลำดับบรรทัด; default `1` |
| `description` | `String @db.VarChar` | Yes | ข้อความอิสระ |
| `comment` | `String @db.VarChar` | Yes | ข้อความอิสระ |
| `product_id` | `String @db.Uuid` | No | FK ไป `tb_product.id` |
| `product_code` | `String @db.VarChar` | Yes | Snapshot |
| `product_name` | `String @db.VarChar` | Yes | Snapshot |
| `product_local_name` | `String @db.VarChar` | Yes | Snapshot แบบ localised |
| `product_sku` | `String @db.VarChar` | Yes | Snapshot ของ SKU |
| `qty` | `Decimal @db.Decimal(20, 5)` | Yes | ปริมาณขาออก กรอกบวกบนฟอร์ม; default `0` Zod ฝั่ง client บังคับ `qty >= 0` (ผ่อนจาก `>= 1`) ตอน commit service ตรวจ Σ qty ต่อสินค้าเทียบกับ on-hand ล่วงหน้า (`STOCK_OUT_INSUFFICIENT_STOCK`) |
| `cost_per_unit` | `Decimal @db.Decimal(20, 5)` | Yes | `0` บน draft (ฟอร์มแสดงเพียงค่าประมาณการ และค่าประมาณการ**ไม่ถูก** persist — FE-5: ใบร่างที่เปิดซ้ำอ่าน Cost/Unit ได้ `0.00`); ตั้งเป็นต้นทุนต่อหน่วยที่ **post แล้ว** (ค่าสัมบูรณ์) ตอน commit (ดูหมายเหตุด้านบน) |
| `total_cost` | `Decimal @db.Decimal(20, 5)` | Yes | `0` บน draft; ตั้งเป็นต้นทุนรวมที่ **post แล้ว** (ค่าสัมบูรณ์) ตอน commit เช่นเดียวกับ `cost_per_unit` preview ฝั่ง client ของ frontend (`useProductCostByLocationQty`) ไม่เคย persist |
| `note` | `String @db.VarChar` | Yes | ข้อความอิสระ |
| `info` | `Json @db.JsonB` | Yes | Extension bag; default `{}` ส่งผ่านโดยไม่แก้ไข ไม่มี key ที่รู้จัก (ไม่มีฟิลด์ lot-override — โมดูลนี้ไม่มี UI สำหรับ lot) |
| `doc_version` | `Int @db.Integer` | No | Default `0` FE ส่งค่านี้กลับไปกับทุกแถวที่แก้บน `/save` เหมือนฝั่ง stock-in |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp การสร้าง |
| `created_by_id` | `String @db.Uuid` | Yes | ID ของผู้สร้าง |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp การอัปเดตล่าสุด |
| `updated_by_id` | `String @db.Uuid` | Yes | ID ของผู้อัปเดต |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | Timestamp soft-delete |
| `deleted_by_id` | `String @db.Uuid` | Yes | ID ของผู้ทำ soft-delete |

**Constraints:** `@id` บน `id` FKs: `inventory_transaction_id → tb_inventory_transaction.id` (`NoAction`); `product_id → tb_product.id` (`NoAction`); `stock_out_id → tb_stock_out.id` (`NoAction`) Back-relations: many `tb_stock_out_detail_comment`, many `tb_stock_out_detail_dimension` (cascade delete ตามบรรทัด)
**Indexes:** `@@unique([stock_out_id, product_id, deleted_at])` เป็น `SOT1_stock_out_product_u`; `@@index([stock_out_id, product_id])` เป็น `SOT2_stock_out_product_idx`; `@@index([stock_out_id])` เป็น `SOT2_stock_out_idx`

## 3. ความสัมพันธ์

```
tb_adjustment_type  (master ของ reason-code — ทิศทาง stock_in/stock_out; picker กรองที่ server ด้วย type + is_active)
    │  enum_adjustment_type ∈ {stock_in, stock_out, eop_in, eop_out}
    │
    ├─1──*──► tb_stock_in   (เอกสารขาเข้า — draft ตอนสร้าง, completed ตอน commit, voided โดย void)
    │           │
    │           ├─1──*──► tb_stock_in_detail   (บรรทัดต่อ product, cost_per_unit ผู้ใช้กรอก)
    │           │           │
    │           │           ├──► tb_inventory_transaction (inventory_transaction_id, ประทับตอน commit)
    │           │           ├──► tb_product
    │           │           ├─1──*──► tb_stock_in_detail_comment
    │           │           └─1──*──► tb_stock_in_detail_dimension (แถว dimension ต่อบรรทัด, unique ต่อ dimension_id)
    │           │
    │           ├─1──*──► tb_stock_in_comment (comment ระดับ header)
    │           └──► tb_location  (location_id — ปลายทางของขาเข้า)
    │
    └─1──*──► tb_stock_out  (เอกสารขาออก — draft ตอนสร้าง, completed ตอน commit, voided โดย void)
                │
                ├─1──*──► tb_stock_out_detail   (บรรทัดต่อ product, cost_per_unit/total_cost เป็น 0 จน commit ประทับต้นทุนที่ post)
                │           │
                │           ├──► tb_inventory_transaction (inventory_transaction_id, ประทับตอน commit)
                │           ├──► tb_product
                │           ├─1──*──► tb_stock_out_detail_comment
                │           └─1──*──► tb_stock_out_detail_dimension (แถว dimension ต่อบรรทัด, unique ต่อ dimension_id)
                │
                ├─1──*──► tb_stock_out_comment
                ├──► tb_sales_consumption (sales_consumption_id — ตั้งบน stock-out ที่ Sales Consumption สร้าง)
                └──► tb_location  (location_id — ต้นทางของขาออก)


commit() เขียนแถว ledger ในทรานแซกชันเดียว (create คงเป็น draft):
    ▼
tb_inventory_transaction  (header: inventory_doc_type ∈ {stock_in, stock_out},
                                   inventory_doc_no = tb_stock_in.id / tb_stock_out.id)
    │
    └─1──*──► tb_inventory_transaction_detail  (qty มีเครื่องหมายตามทิศทาง,
                                                  cost_per_unit, total_cost,
                                                  from_lot_no / current_lot_no)
                │
                └─1──*──► tb_inventory_transaction_cost_layer
                            (enum_transaction_type ∈ {adjustment_in, adjustment_out},
                             lot_no, lot_seq_no, in_qty / out_qty,
                             cost_per_unit, average_cost_per_unit)
```

หมายเหตุ:

- **สองต้นเอกสารคู่ขนาน หนึ่งตัวจำแนก** `tb_stock_in` และ `tb_stock_out` เป็นโมเดล Prisma อิสระที่มีรูปทรงเหมือนกัน; คอลัมน์ `type` ของแถว `tb_adjustment_type` กรองว่า reason ตัวไหนแสดงบน picker ของเอกสารไหน (เป็น filter `type` + `is_active` ฝั่ง server ตั้งแต่ lookup ย้ายไปค้นที่ server) แต่การตรวจสอบ header ฝั่ง backend ยืนยันเพียงว่าแถว `tb_adjustment_type` ที่อ้างอิงมีอยู่จริง — ไม่ตรวจซ้ำว่า `type` ตรงกับทิศทางของเอกสาร การเรียก API ตรง ๆ ด้วย reason ทิศทางต่างกันจึงยังไม่ถูกปฏิเสธฝั่ง server
- **Dimension ต่อบรรทัดเป็นแถว ไม่ใช่ JSON** `tb_stock_in_detail_dimension` / `tb_stock_out_detail_dimension` เก็บหนึ่งแถวต่อหนึ่ง dimension ของบรรทัด (`dimension_id` unique ต่อบรรทัด, คอลัมน์ค่ามี type `value_text` / `value_number` / `value_date` / `value_boolean` บวก `dimension_value_id`, `dimension_code`, `value_code`); cascade delete ตามบรรทัด FE ส่ง `dimensions` ตอน create / save เฉพาะบรรทัดที่ผู้ใช้แก้ (`dimensions_dirty`) และจุดตรวจตอน commit IA อ่านแถวที่เก็บไว้ (ดู [02 — กติกาทางธุรกิจ](/th/inventory/inventory-adjustment/02-business-rules)) master ของ dimension เองคือ `tb_dimension` (เปลี่ยนชื่อจาก `gl_dimension`, `6eb676345`) — อยู่นอกขอบเขตของโมดูลนี้
- **Back-reference ของ inventory transaction ถูกเติมตอน commit** แต่ละแถว detail ถือ `inventory_transaction_id` เป็น FK ที่ nullable: มันเป็น `null` ตลอดชีวิตของ `draft` และถูกประทับโดย `commit()` ในทรานแซกชันเดียวกับที่เขียน ledger rows (`executeAdjustmentIn` / `executeAdjustmentOut`) เอกสารที่ `completed` โดยปกติจึงมีค่านี้ — แถว rollup ของ physical-count ก็ได้ค่านี้ด้วยแล้ว (path นั้น post) ข้อยกเว้น: stock-in แบบ average-method ที่ลงวันที่ในงวดถัดไปจะ complete ตอน commit **โดยไม่มี** movement (`isHeldUntilBroughtForward`) และคงเป็น `null` จนกว่าการปิดงวดจะ post (`postHeldStockIns`) ลิงก์ย้อนกลับเป็นแค่ id — ไม่มี Prisma `@relation` จาก ledger กลับมายังบรรทัด adjustment
- **ไม่มีข้อมูล lot ที่ไหนใน UI ของโมดูลนี้เลย** Identity ของ lot (`current_lot_no` / `from_lot_no` บน `tb_inventory_transaction_detail`, `lot_no` / `lot_index` บน `tb_inventory_transaction_cost_layer`) ถูกสร้างขึ้นเชิงกลไกโดย ledger (รูปแบบ `{location_code}{YYMM}{seq4}` จาก `buildLotNo`) — ไม่มี lot-picker, ฟิลด์ป้อน lot หรือฟิลด์วันหมดอายุที่ไหนใน `ia-item-fields.tsx` / `ia-item-table.tsx` / `ia-form-schema.ts`
- **`adjustment_type_code` คือ snapshot ไม่ใช่ live join** เอกสารทั้งสอง persist รหัส snapshot บน header เพื่อ performance และ audit; การลบ / เปลี่ยนชื่อ reason code หลัง post ไม่เปลี่ยนเอกสารประวัติย้อนหลัง
- **การประกาศ `@relation` FK ทั้งหมดที่ระบุชัดเจนใช้ `onDelete: NoAction, onUpdate: NoAction`** — ความถูกต้องของการอ้างอิงรักษาโดย soft-delete ระดับ application (`deleted_at`) ไม่ใช่ cascade

## 4. Enums

- **`enum_adjustment_type`**: ตัวจำแนกทิศทางบน `tb_adjustment_type.type` สี่ค่า ไม่มี default ประกาศ:
  - `stock_in` — กรองเข้า reason picker ของ Stock-In
  - `stock_out` — กรองเข้า reason picker ของ Stock-Out
  - `eop_in` / `eop_out` — type สิ้นงวดที่ rollup ของ physical-count ประทับบนเอกสาร (seed เป็น `EOP-IN` / `EOP-OUT`) หน้ารายการ gateway ที่รวม `inventory-adjustments` ตอนนี้ติดป้ายแต่ละแถว stock-in / stock-out ตาม adjustment type (`getAdjustmentTypeKinds` → `labelRow`) แถวเหล่านี้จึงแสดงเป็น `eop_in` / `eop_out` และ filter `type` เก็บเฉพาะแถวที่มีป้ายนั้น; ถ้าการ lookup type ล้มเหลว แถวจะ fallback เป็น `stock_in` / `stock_out` ธรรมดา ไม่ปรากฏใน reason picker ของหน้าจอสร้างทั้งสองแบบ
- **`enum_doc_status`**: คอลัมน์วงจรชีวิตเอกสารบน `tb_stock_in.doc_status` / `tb_stock_out.doc_status` Schema default `draft` มีห้าค่าบน enum ที่ใช้ร่วมกัน; สามค่าถูกกำหนดโดยโค้ดของโมดูลนี้เอง:
  - `draft` — เขียนโดย `create()` (`POST /stock-ins` | `/stock-outs`); สถานะเดียวที่แก้ไข / ลบได้ draft ที่ลงวันที่ในงวด block **Start Period Close**
  - `in_progress` — ไม่เคยถูกกำหนดที่ไหนในโค้ดของโมดูลนี้
  - `completed` — เขียนโดย `commit()` (`PATCH /{id}/commit`) หลัง ledger rows ถูก post; read-only หลังจากนั้น
  - `cancelled` — ไม่เคยถูกกำหนดที่ไหนในโค้ดของโมดูลนี้
  - `voided` — กำหนดโดย void endpoint (`voidStockIn` / `voidStockOut`) ซึ่ง post ขากลับรายการสำหรับเอกสารที่ commit แล้ว และตั้งค่า `deleted_at` ใน update เดียวกัน — เอกสารที่ void แล้วจึงหายจาก query ของ list/detail UI เสนอ **Void** เฉพาะในโหมด Edit (draft); การ void เอกสารที่ post แล้วทำได้ผ่าน API เท่านั้น
- **`enum_last_action`**: คอลัมน์มีอยู่ (`submitted`, `approved`, `reviewed`, `rejected`, default `submitted`) แต่ไม่พบว่า `stock-in.service.ts` / `stock-out.service.ts` อ่านหรือเขียน
- **`enum_comment_type`**: บน `tb_stock_in_comment.type` / `tb_stock_in_detail_comment.type` / `tb_stock_out_comment.type` / `tb_stock_out_detail_comment.type` Default `user` สองค่า: `user`, `system`

## 5. หมายเหตุเกี่ยวกับ carmen/docs

`../carmen/docs/inventory-adjustment/` บรรยายการออกแบบที่ศูนย์กลางอยู่ที่เอนทิตี `InventoryAdjustment` เดี่ยวที่ embed array `items[]`/`lots[]`, การลงบัญชี journal ใน GL และห่วงอนุมัติหลายบทบาทที่ gate ด้วย threshold (Store Keeper → Inventory Controller → Finance) ไม่มีข้อไหนตรงกับการทำงานจริง:

| # | กรอบของ carmen/docs | สิ่งที่โค้ดทำจริง |
|---|------|------|
| 1 | เอนทิตี `InventoryAdjustment` เดี่ยวพร้อม discriminator `type: 'IN' \| 'OUT'` | สองตารางอิสระ `tb_stock_in` และ `tb_stock_out` ไม่มี parent ร่วม — กรอบนี้ถูกต้องและคงไว้ ดู § 3 |
| 2 | Interface `AdjustmentReason` พร้อม `type: 'IN' \| 'OUT' \| 'BOTH'`, `requiresDocument`, `requiresQualityCheck`, `glAccount` | `tb_adjustment_type` มีเพียง `code`, `name`, `type` (`enum_adjustment_type`, ไม่มีค่า `BOTH`), `description`, `is_active`, `note` ไม่มีฟิลด์ `glAccount`/`requiresDocument`/`requiresQualityCheck` และไม่มีโค้ดใดในทั้ง frontend และ backend อ่านหรือเขียน key ชื่อเหล่านี้ใน JSON `info` เลย (คอลัมน์ JSON `dimension` ของตารางถูกลบใน migration `20261117150000_drop_dimension_json`) — นี่ไม่ใช่แค่ความแตกต่างระหว่าง JSON กับคอลัมน์ แต่แนวคิดนี้ไม่มีอยู่จริง |
| 3 | วงจรชีวิตสามสถานะ `Draft → Posted → Void` พร้อมห่วงอนุมัติที่ gate ด้วย threshold ไปยัง Inventory Controller / Finance | ตอนนี้สามสถานะเป็นของจริงแล้ว (`draft` → `completed` ผ่าน commit → `voided` ผ่าน void) แต่ไม่มีการ route อนุมัติเลย: ใครก็ตามที่ถือ permission ของโมดูล commit ได้; การค้นหาทั่ว repo ไม่พบคำว่า `threshold` ในโค้ด backend ของโมดูลนี้เลย ดู § 4 |
| 4 | `journalEntries: JournalEntry[]` ที่ embed | ไม่มีโค้ด GL/journal ที่ไหนในโมดูลนี้ (หรือตามรอบก่อนหน้าของ module map นี้ — ไม่มีที่ไหนใน backend สำหรับ GRN/PO/SR เช่นกัน) Adjustment เป็นการเคลื่อนไหวปริมาณ/มูลค่า ledger ล้วน ๆ |
| 5 | เลขที่อ้างอิงถูกนัยว่าเป็น `id` ของ record | เลขที่อ้างอิงที่อ่านได้คือ `si_no` / `so_no` สร้างผ่าน running-code service; `id` คือ UUID primary key |
| 6 | "ต้องแนบเอกสารประกอบ" สำหรับ reason บางตัว | Comments (`tb_stock_in_comment`/`tb_stock_out_comment`, มี JSON array `attachments`) เป็นของจริงและใช้ได้อย่างอิสระ แต่ไม่มีกฎตรวจสอบใดผูก reason code กับการแนบเอกสารบังคับ — แนวคิด "reason ที่ต้องแนบเอกสาร" ไม่มีอยู่ทั้งใน schema และโค้ด |

## 6. แหล่งอ้างอิง

- **หลัก (แหล่งความจริง):** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` (`tb_adjustment_type`, `tb_stock_in`, `tb_stock_in_detail`, `tb_stock_in_comment`, `tb_stock_in_detail_comment`, `tb_stock_out`, `tb_stock_out_detail`, `tb_stock_out_comment`, `tb_stock_out_detail_comment`; enums `enum_adjustment_type`, `enum_doc_status`, `enum_last_action`, `enum_comment_type`)
- **Backend services:** `apps/micro-business/src/inventory/stock-in/stock-in.service.ts`, `.../stock-out/stock-out.service.ts` (`create` → draft, `update` → `/save`, `commit`, `voidStockIn` / `voidStockOut`, `getStockMovements`), `.../inventory-period.helper.ts` (guard วันที่), `.../inventory-transaction/inventory-transaction.service.ts` (`executeAdjustmentIn`/`executeAdjustmentOut`), `apps/backend-gateway/src/application/stock-ins/`, `stock-outs/` (`GET /`, `GET /:id`, `GET /:id/stock-movements`, `POST /`, `PATCH /:id/save`, `PATCH /:id/commit`, `…/:id/void`, `GET /:id/print-viewer`, CRUD ของ `…/details`), `inventory-adjustments/` (gateway read-only ที่รวม stock-in + stock-out สำหรับหน้ารายการและ print viewer)
- **Frontend:** `../carmen-frontend/routes/inventory-management/inventory-adjustment/` (`ia-form.tsx`, `ia-form-hero.tsx`, `ia-form-schema.ts`, `ia-item-fields.tsx`, `use-ia-item-table.tsx`, `use-inventory-adjustment.ts`, `ia-component.tsx`), `constant/inventory-adjustment.ts` (`IA_STATUS_CONFIG`: icon ของ draft / in_progress / completed / voided)
- **Bruno:** `../carmen-turborepo-backend-bruno/collections/carmen-inventory/inventory/stock-in/`, `inventory/stock-out/`, `inventory/inventory-adjustment/`
- **รอง (การตรวจสอบไขว้แนวคิด แทนที่ด้วยโค้ด — ดู § 5):** `../carmen/docs/inventory-adjustment/INV-ADJ-Overview.md`, `INV-ADJ-PRD.md`, `INV-ADJ-Business-Requirements.md`, `INV-ADJ-Business-Logic.md`, `INV-ADJ-Component-Structure.md`
- E2E: `tests/731-inventory-adjustment.spec.ts` (วงจรเอกสาร, TC-IADJ-70xxxx / 71xxxx) และ `tests/732-inventory-adjustment-stock.spec.ts` (ผลสต๊อก / ต้นทุน / void, TC-IADJ-80xxxx / 81xxxx / 82xxxx), helpers `tests/helpers/ia-api.ts` + `tests/helpers/ia-cost.ts`; แคตตาล็อก manual `../carmen-frontend-e2e/docs/test-cases/730-inventory-adjustment.md` (60 เคส); `tests/031-adjustment-type.spec.ts` ครอบคลุมเฉพาะหน้าจอ master data ของ reason code
- โมดูลที่เกี่ยวข้อง: [inventory](/th/inventory/inventory) (ledger ร่วม — `tb_inventory_transaction` / `tb_inventory_transaction_detail` / `tb_inventory_transaction_cost_layer`), [costing](/th/inventory/costing) (การสร้าง FIFO layer บน Stock-In, การบริโภค FIFO / คำนวณค่าเฉลี่ยถ่วงน้ำหนักใหม่บน Stock-Out), [physical-count](/th/inventory/physical-count) (สร้างแถว `tb_stock_in`/`tb_stock_out` โดยตรงตอน commit ผลต่าง — ดู landing page § 2), [product](/th/inventory/product)
