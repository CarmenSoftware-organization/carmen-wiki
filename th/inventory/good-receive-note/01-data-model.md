---
title: ใบรับสินค้า (Goods Receive Note) — Data Model
description: เอนทิตี ฟิลด์ ความสัมพันธ์ และ enum ของโมดูล good-receive-note
published: true
date: 2026-12-09T12:00:00.000Z
tags: good-receive-note, data-model, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T11:00:00.000Z
---

# ใบรับสินค้า (Goods Receive Note) — Data Model

> **At a Glance**
> **ตาราง:** `tb_good_received_note` &nbsp;·&nbsp; `tb_good_received_note_detail` &nbsp;·&nbsp; `tb_good_received_note_detail_item` &nbsp;·&nbsp; `tb_good_received_note_comment` &nbsp;·&nbsp; `tb_good_received_note_detail_comment`
> **ผู้ใช้:** Developer / Auditor (อ้างอิงสำหรับ dev)
> **FK สำคัญ:** detail `→ tb_purchase_order_detail` (บรรทัด PO ต้นทาง); **`tb_inventory_transaction_detail.good_received_note_detail_item_id → detail_item`** (แถว ledger ชี้กลับมายังเหตุการณ์รับ — `@relation` จริง, migration `20260810180000_move_grn_lot_link_to_ledger`); `detail_item.inventory_transaction_id` (UUID เท่านั้น, id ของ **header** การเคลื่อนไหว — ธง "โพสต์แล้ว"); detail `→ tb_location` / `tb_product`; header `→ tb_vendor` / `tb_currency`
> **ตรวจสอบซ้ำ 2026-11-28** กับ `schema.prisma` (`tb_good_received_note` `:947-1027`, `_detail` `:1064-1099`, `_detail_item` `:1136-1211`) ใหม่ตั้งแต่ 2026-09-22: `tb_good_received_note.commit_date` (migration `20261016130000_grn_commit_date`, ประทับเมื่อสถานะกลายเป็น `committed`; backfill จากการเคลื่อนไหว ledger แรก มิฉะนั้นจาก `updated_at`) และฟิลด์ฝั่งสั่งของเหตุการณ์รับตอนนี้ถูกนำมาจาก PO (ดู `order_qty` ด้านล่าง) ใหม่ตั้งแต่ 2026-10-27: เหตุการณ์รับได้ฟิลด์ **`is_tax_included`** (Inc VAT รายบรรทัด, `Boolean @default(false)`, ไม่ nullable) ข้าง `is_tax_adjustment`, placeholder ของ draft กลายเป็น **`DRAFT-` + เลข 8 หลัก**, `invoice_no` จำกัดที่ 50 ตัวอักษร และ dimension ต้นทุนรายบรรทัดย้ายไปอยู่ในตารางใหม่ `tb_good_received_note_detail_dimension` (`schema.prisma:8433`) การเปลี่ยนแปลงก่อนหน้านั้นตั้งแต่ 2026-07-29: ลบ `received_at` และทำให้ `grn_date` เป็น `NOT NULL` (`20260907153500_drop_grn_received_at`); เพิ่ม `order_price`, `received_price`, `expired_at` บนเหตุการณ์รับ (`20260731120000_add_inflow_price_expiry`); ย้าย link ของ lot ไปฝั่ง ledger (`20260810160000` แล้วตามด้วย `20260810180000`)
> **รูปแบบ Audit:** `created_*` / `updated_*` / `deleted_*` มาตรฐานบนทั้งห้าตาราง; ลายเซ็น workflow ต่อบรรทัด + `workflow_history` JSON บน header

> **แหล่งความจริง:** Prisma schema ของ backend อ่านสิ่งเหล่านี้ก่อนเสมอเมื่อเขียนหรืออัปเดตหน้านี้:
> - `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma`
> - `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma`
>
> ไฟล์ `generated/client/schema.prisma` ใต้แต่ละ package เป็น copy ที่สร้างอัตโนมัติ ไม่ใช่ตัวอ้างอิงหลัก

## 1. ภาพรวม

โมดูล good-receive-note เป็นเจ้าของเอนทิตี tenant-schema ห้าตัว: header เอกสาร GRN (`tb_good_received_note`) รายการสินค้า (`tb_good_received_note_detail`) แถวเหตุการณ์รับของต่อบรรทัด (`tb_good_received_note_detail_item`) ที่บันทึกปริมาณรับ/FOC พร้อมภาพถ่ายการคำนวณราคาและภาษีสำหรับแต่ละเหตุการณ์รับของ และตาราง comment สำหรับ workflow / activity log ทั้งระดับ header และระดับบรรทัด (`tb_good_received_note_comment`, `tb_good_received_note_detail_comment`) เช่นเดียวกับ PR และ PO การติดตามขั้นตอน workflow ไม่ใช่ตารางเฉพาะ — JSON columns บน header (`workflow_history`, `workflow_current_stage` ฯลฯ) บวกตาราง comment รวมกันเป็นบันทึกถาวรของ timeline workflow ส่วน `tb_workflow` ที่ใช้ร่วมกันถูกอ้างอิงด้วย `workflow_id` แต่ไม่มี Prisma `@relation` **แก้ไขในรอบนี้:** `tb_good_received_note_detail_item` ไม่มีคอลัมน์ `accepted_qty` (หรือคอลัมน์ acceptance/rejection ต่อบรรทัดใดๆ) — การค้นหาทั่ว schema และโค้ดแอปพลิเคชันไม่พบฟิลด์นี้เลย

GRN อยู่ **ปลายน้ำของ [purchase-order](/th/inventory/purchase-order)** และ **ต้นน้ำของ [inventory](/th/inventory/inventory)** ในห่วงโซ่ procure-to-pay การเชื่อมโยงกับ PO ผ่านสองคอลัมน์บน `tb_good_received_note_detail` — `purchase_order_id` และ `purchase_order_detail_id` — โดย `purchase_order_detail_id` เป็นตัวที่มี Prisma `@relation` ชัดเจนกลับไปยัง `tb_purchase_order_detail` ทั้งสองคอลัมน์เป็น nullable เพื่อให้ตารางบรรทัดเดียวกันสามารถแทน GRN แบบ manual ที่ไม่มี PO ต้นทาง (กำหนดโดย enum `doc_type`) **จังหวะการเปลี่ยนแปลงระบบ (ตรวจสอบซ้ำ 2026-09-22 — กลับข้อสรุปของ 2026-07-15):** ผลปลายทางเกิดขึ้นตอน **`saved → committed`** (`GoodReceivedNoteLogic.commit()` / `approve()` → `postReceipt()`, `good-received-note.logic.ts:240-294`): แถว ledger ใน `tb_inventory_transaction` / `tb_inventory_transaction_detail` / `tb_inventory_transaction_cost_layer` ถูกเขียนที่นั่น และ `received_qty` ของบรรทัด PO ถูกเพิ่มที่นั่น บน business unit ที่ `calculation_method = average` ครึ่งที่เป็น ledger เกิดขึ้นตั้งแต่ `save()` แล้ว (`logic.ts:104-149`, `postsInventoryAtSave()` ใน `good-received-note.ledger.ts:55-57`) และ commit เพียงทำครึ่งที่เป็น PO ให้ครบ; header การเคลื่อนไหวบันทึกว่ากรณีใดใช้อยู่ใน `tb_inventory_transaction.info = { posted_at_save, po_receiving_applied }` (`ledger.ts:24-33`) **หมายเหตุ:** ตัว GRN ไม่มีโค้ดใบกำกับผู้ขาย, three-way match หรือการโพสต์ AP; โมดูล GL ไม่เคยถูกเรียกจากโค้ด GRN — โมดูล AP Invoice ที่แยกต่างหากจับคู่บรรทัด GRN ที่ committed และโพสต์เข้า GL ทีหลัง (ดู [ภาพรวมโมดูล](/th/inventory/good-receive-note) §2 และ [AP Invoice from GRN](/th/inventory/general-ledger/ap-invoice-from-grn)) **เปลี่ยน 2026-11-04:** เมื่อเปิด `gl_setting.ap_auto_from_grn`, `commit()` / `approve()` จะเรียก AP invoice service (`createAndPostFromGrnInTx`) ในขั้น post-to-AP แยกต่างหากหลังการ commit (ตั้งแต่ 2026-12-07; ก่อนหน้านั้นภายใน transaction ของการ commit) เอกสาร AP และ journal GL จึงถูกสร้างโดยโฟลว์ของ GRN แม้โค้ดจะอยู่ในโมดูล AP (`GRN_POST_014`)

ประเด็นโครงสร้างที่น่าสังเกต: เอนทิตี `tb_good_received_note_detail_item` ไม่มีเทียบเท่าใน PR หรือ PO ในขณะที่บรรทัด PO เป็น triple ของ qty/unit/price เดียว บรรทัดของ GRN สามารถครอบคลุม **หลายเหตุการณ์รับของ** (การส่งของแบบแยก FOC bundle ที่รับพร้อมสต๊อกที่จ่ายเงิน) แต่ละเหตุการณ์เป็นแถว `detail_item` ที่บรรจุ triple `order_qty` / `received_qty` / `foc_qty` ของตนเอง ราคาต่อหน่วยที่สั่งและที่รับ (`order_price`, `received_price`) `expired_at` แบบไม่บังคับ และภาพถ่ายการเงิน (tax, discount, สกุลเงินฐาน) ที่คำนวณ ณ ขณะรับ link ไปยังฝั่ง inventory ตอนนี้เป็น **one-to-many จาก ledger ย้อนกลับมายังเหตุการณ์**: ทุกแถว `tb_inventory_transaction_detail` ที่สร้างให้เหตุการณ์นั้นบรรจุ `good_received_note_detail_item_id` (ดังนั้นในอนาคตหนึ่งเหตุการณ์อาจกลายเป็นหลายแถว lot ได้) ในขณะที่ `detail_item.inventory_transaction_id` เก็บเพียง id ของ **header** การเคลื่อนไหวและทำหน้าที่เป็นสัญญาณ "โพสต์แล้ว" ด้วย (schema comment `schema.prisma:1142-1143`) หมายเลข lot อยู่บนแถว ledger (`current_lot_no`) และบน cost layer ของมัน; ส่วน expiry ตอนนี้อยู่บนเหตุการณ์ GRN เอง (`expired_at`) ดูส่วน 5 สำหรับตารางความแตกต่าง

**Concurrency:** การแก้ไขเอกสารนี้ใช้ optimistic locking ผ่าน [system-config/doc-version](/th/inventory/system-config/doc-version) — client ต้องส่ง `doc_version` ปัจจุบันตอนบันทึก ไม่งั้นจะได้ `409 Conflict`

## 2. เอนทิตี

### 2.1 tb_good_received_note

Header เอกสาร GRN บรรจุหมายเลขอ้างอิง บริบท vendor/currency/credit-term ข้อมูลใบกำกับและการรับ snapshot workflow ฟิลด์ `post_type` (ap / consignment / cash) ยอดรวม header ในสกุลธุรกรรมและสกุลฐาน และคอลัมน์ audit มาตรฐาน หนึ่ง header มีหลายแถว detail หลาย comment และหลายแถว extra-cost (`tb_extra_cost`)

| Field | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key สร้างผ่าน `gen_random_uuid()` |
| `grn_no` | `String @db.VarChar` | Yes | หมายเลขอ้างอิง GRN ที่มนุษย์อ่านได้ GRN ใหม่ถูกสร้างด้วย placeholder `DRAFT-` + เลข 8 หลักจากตัวนับต่อ tenant ใน `tb_application_config` (`generateDraftGrnNo`, `good-received-note.service.ts:2762`; migration `7b73cad2e` ปี 2026-11 แปลงเลข `draft-` เดิมเป็นรูปแบบใหม่); เลข running จริงถูกออกตอน **save** (`assignRunningGrnNo`) ดังนั้น draft ที่ถูกทิ้งจะไม่ทำให้เลขในชุดขาดช่วง |
| `grn_date` | `DateTime @db.Timestamptz(6)` | **No** | วันที่รับ — เมื่อสินค้าได้รับการรับจริง **แก้ไข 2026-09-22:** ทำให้เป็น `NOT NULL` โดย `20260907153500_drop_grn_received_at` (แถวเดิม backfill จาก `received_at` แล้วตามด้วย `created_at`) เป็นวันที่ ledger ประทับบนการเคลื่อนไหว (`lot_at_date`, การ resolve งวด) และเป็นวันที่ตรวจสอบกับงวดสินค้าคงคลังที่เปิด `PATCH` เปลี่ยนค่านี้ได้ (`7968259a6`) |
| `invoice_no` | `String @db.VarChar` | Yes | หมายเลขใบกำกับจากผู้ขาย จำกัดที่ **50 ตัวอักษร** ทั้งตอนสร้างและแก้ไข (`GRN_INVOICE_NO_MAX`, zod DTO ของ gateway + micro-business `maxLength: 50`, `38ea61679`, 2026-11-22) **แก้ไข 2026-09-22:** **ไม่มี** uniqueness constraint หรือการตรวจสอบในโค้ดบน `(invoice_no, vendor_id)` — unique index เดียวบนตารางนี้คือ `(grn_no, deleted_at)` |
| `invoice_date` | `DateTime @db.Timestamptz(6)` | Yes | วันที่ใบกำกับจากผู้ขาย รับใน `PATCH` ของ GRN สถานะ `draft`, `saved` หรือ `committed` (ที่ไม่มี AP) — เป็นหนึ่งในฟิลด์ส่วนหัวที่ GRN ที่ committed ยังเปลี่ยนได้ |
| `commit_date` | `DateTime @db.Timestamptz(6)` | Yes | **ใหม่ 2026-10-16** เวลาที่ GRN ย้ายไป `committed`; ประทับโดย `updateGrnStatus` สำหรับทั้ง `commit()` และ `approve()` (`service.ts:3441`), เป็น `NULL` ก่อนหน้านั้น มัน *ไม่ใช่* เวลาโพสต์สต๊อกบน BU แบบ average ซึ่งโพสต์ตอน save view รายงาน `v_procurement_receiving_detail` (tenant migration `150_v_procurement_receiving_detail_order_from_grn_line`) อ่านค่านี้ |
| `description` | `String @db.VarChar` | Yes | คำอธิบาย free-text บน header |
| `doc_status` | `enum_good_received_note_status` | No | สถานะเอกสาร default `draft` |
| `doc_type` | `enum_good_received_note_type` | No | โหมดการสร้าง GRN default `purchase_order` (PO-sourced เป็นเส้นทางมาตรฐาน) |
| `vendor_id` | `String @db.Uuid` | Yes | FK ไปยัง `tb_vendor.id` |
| `vendor_name` | `String @db.VarChar` | Yes | snapshot ชื่อผู้ขาย |
| `currency_id` | `String @db.Uuid` | No | FK ไปยัง `tb_currency.id` — สกุลธุรกรรมของ GRN จำเป็น |
| `currency_code` | `String @db.VarChar` | Yes | snapshot รหัสสกุลเงิน |
| `exchange_rate` | `Decimal @db.Decimal(15, 5)` | Yes | อัตราแลกเปลี่ยน transaction-to-base default `1` |
| `exchange_rate_date` | `DateTime @db.Timestamptz(6)` | Yes | วันที่มีผลของอัตราแลกเปลี่ยนที่ใช้ |
| `workflow_id` | `String @db.Uuid` | Yes | FK ไปยังแถว `tb_workflow` (ไม่มี Prisma `@relation` — การเลือกถูก resolve โดย application) |
| `workflow_name` | `String @db.VarChar` | Yes | snapshot ชื่อ workflow |
| `workflow_history` | `Json @db.JsonB` | Yes | timeline การเปลี่ยนขั้น append-only default `{}` ตาม schema comment (schema comment บนคอลัมน์) รายการบรรจุ `action` (`submitted` \| `approved` \| `reviewed` \| `rejected` \| `completed` — `completed` ถูก push โดย `WorkflowOrchestratorService` และไม่อยู่ใน `enum_last_action`), `at`, `user {id, name}`, `current_stage`, `next_stage` |
| `workflow_current_stage` | `String @db.VarChar` | Yes | slug ของขั้นที่ถือ GRN อยู่ |
| `workflow_previous_stage` | `String @db.VarChar` | Yes | slug ของขั้นที่เพิ่งปล่อย GRN |
| `workflow_next_stage` | `String @db.VarChar` | Yes | slug ของขั้นถัดไปในห่วงโซ่ |
| `user_action` | `Json @db.JsonB` | Yes | metadata ของ action ที่ pending อยู่ default `{}` ปกติ `{ "execute": [{ "id": "<user-id>" }, ...] }` |
| `last_action` | `enum_last_action` | Yes | action ล่าสุดบนเอกสาร default `submitted` |
| `last_action_at_date` | `DateTime @db.Timestamptz(6)` | Yes | timestamp ของ `last_action` |
| `last_action_by_id` | `String @db.Uuid` | Yes | user id ที่ทำ `last_action` |
| `last_action_by_name` | `String @db.VarChar` | Yes | snapshot ชื่อผู้ทำ action |
| `post_type` | `enum_good_received_note_post_type` | Yes | โหมดการ post ของการรับ — `ap` (default), `consignment`, หรือ `cash` **แก้ไขในรอบนี้:** boolean คู่ `is_consignment` / `is_cash` ที่เคยเอกสารไว้ที่นี่ไม่มีอยู่บน `tb_good_received_note` แล้ว — ทั้งสองถูกแทนที่ด้วย enum เดียวนี้ ไม่พบ logic แยกเงื่อนไขตาม `post_type` ใน backend ในรอบตรวจสอบนี้ (ไม่มีพฤติกรรม GL หรือ inventory-transaction-type ที่ต่างกัน) — ฟิลด์นี้ถูกเก็บและ serialize แต่ดูเหมือนจะไม่เปลี่ยนพฤติกรรมของระบบ |
| `signature_file_token` | `String @db.VarChar` | Yes | token ไฟล์ลายเซ็นของผู้รับ **แก้ไขในรอบนี้:** ชื่อฟิลด์เดิม `signature_image_url` ไม่ตรงกับคอลัมน์ Prisma ปัจจุบัน |
| `received_by_id` | `String @db.Uuid` | Yes | user id ของผู้รับ server เป็นเจ้าของค่านี้: ค่าที่ client ส่งมาถูกทิ้ง และผู้ใช้ที่กระทำถูกประทับตอน create (`service.ts:777-780,1166`) หรือถ้ายังว่างอยู่ ตอน save (`logic.ts:100-102,136-138`) |
| `received_by_name` | `String @db.VarChar` | Yes | snapshot ชื่อแสดงของผู้รับ (กฎการประทับเดียวกัน) |
| ~~`received_at`~~ | — | — | **ถูกลบ** โดย `20260907153500_drop_grn_received_at` (BE `#520`, FE `feat(grn)!: ตัดวันที่รับของ`) `grn_date` รับหน้าที่วันที่รับแทน client ที่ยังส่ง `received_at` มาจะถูกเพิกเฉย |
| `credit_term_id` | `String @db.Uuid` | Yes | FK reference ไปยัง `tb_credit_term.id` (ไม่ประกาศ Prisma `@relation`) |
| `credit_term_name` | `String @db.VarChar` | Yes | snapshot ชื่อ credit term |
| `credit_term_days` | `Int` | Yes | snapshot จำนวนวันของ credit term |
| `payment_due_date` | `DateTime @db.Timestamptz(6)` | Yes | คำนวณ `invoice_date + credit_term_days` persisted |
| `net_amount` | `Decimal @db.Decimal(15, 5)` | No | roll-up ของ `net_amount` บรรทัด (สกุลธุรกรรม) default `0` |
| `base_net_amount` | `Decimal @db.Decimal(15, 5)` | No | roll-up ของ `base_net_amount` บรรทัด (สกุลฐาน) default `0` |
| `total_amount` | `Decimal @db.Decimal(15, 5)` | No | roll-up ของ `total_price` บรรทัด (net + tax สกุลธุรกรรม) default `0` |
| `base_total_amount` | `Decimal @db.Decimal(15, 5)` | No | roll-up ของ `base_total_price` บรรทัด (สกุลฐาน) default `0` |
| `is_active` | `Boolean` | Yes | GRN ยัง active หรือไม่ default `true` |
| `note` | `String @db.VarChar` | Yes | หมายเหตุ free-text แนบกับ header |
| `info` | `Json @db.JsonB` | Yes | กระเป๋าขยายสำหรับ attribute header เฉพาะ tenant default `{}` |
| `doc_version` | `Int @db.Integer` | No | ตัวนับ version สำหรับ optimistic-concurrency default `0` |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | timestamp การสร้าง default `now()` |
| `created_by_id` | `String @db.Uuid` | Yes | user id ที่สร้างแถว |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | timestamp การอัปเดตล่าสุด default `now()` |
| `updated_by_id` | `String @db.Uuid` | Yes | user id ที่อัปเดตแถวล่าสุด |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | timestamp soft-delete ค่าที่ไม่ใช่ null หมายถึงถูกลบทางตรรกะ |
| `deleted_by_id` | `String @db.Uuid` | Yes | user id ที่ soft-delete แถว |

**ข้อจำกัด:** `@id` บน `id` FKs: `currency_id → tb_currency.id` (`NoAction`); `vendor_id → tb_vendor.id` (`NoAction`) หมายเหตุ: `credit_term_id` และ `workflow_id` ถูกเก็บเป็น UUID แต่ไม่มี Prisma `@relation` บน model นี้ — ถูก resolve โดย application back-relations: หลาย `tb_good_received_note_detail` หลาย `tb_good_received_note_comment` หลาย `tb_extra_cost` หลาย `tb_credit_note`
**Indexes:** `@@unique([grn_no, deleted_at])` เป็น `goodreceivednote_grn_no_u`; `@@index([grn_no])` เป็น `goodreceivednote_grn_no_idx`

ตารางคอมเมนต์ / ไฟล์แนบของโมดูลนี้ถูกแยกไปอีกหน้า — ดู [01a — โมเดลข้อมูล — ตารางคอมเมนต์](/th/inventory/good-receive-note/01a-data-model-comments)

### 2.2 tb_good_received_note_detail

บรรทัดของ GRN ระบุสถานที่รับ สินค้าที่กำลังรับ และบรรทัด PO ต้นทาง (เมื่อมาจาก PO) หมายเหตุ ตารางนี้เก็บ **เฉพาะข้อมูลระบุ/หาตำแหน่ง** — ปริมาณจริง ราคา ภาษี และรายละเอียดต่อเหตุการณ์รับของอยู่บนแถวลูก `tb_good_received_note_detail_item` (ส่วน 2.3) หนึ่ง detail สามารถมีหลายแถว detail-item เพื่อแทนการส่งของแบบแยก lot ผสม หรือเหตุการณ์ paid-plus-FOC ที่ลงในบรรทัดเดียวกัน

| Field | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key |
| `good_received_note_id` | `String @db.Uuid` | No | FK ไปยัง `tb_good_received_note.id` |
| `sequence_no` | `Int` | No | การเรียงบรรทัดใน GRN default `1` |
| `purchase_order_id` | `String @db.Uuid` | Yes | FK reference ไปยัง `tb_purchase_order.id` (ไม่ประกาศ Prisma `@relation` บนคอลัมน์นี้ — มีเพียง `purchase_order_detail_id` ที่บรรจุ relation ชัดเจน) Nullable เพื่ออนุญาตบรรทัด GRN แบบ manual |
| `purchase_order_detail_id` | `String @db.Uuid` | Yes | FK ไปยัง `tb_purchase_order_detail.id` — บรรทัด PO ต้นทางที่กำลังทำให้สำเร็จ Nullable สำหรับการรับแบบ manual |
| `location_id` | `String @db.Uuid` | No | FK ไปยัง `tb_location.id` — store / สถานที่รับ จำเป็น |
| `location_code` | `String @db.VarChar` | Yes | snapshot รหัสสถานที่ |
| `location_name` | `String @db.VarChar` | Yes | snapshot ชื่อสถานที่ |
| `product_id` | `String @db.Uuid` | No | FK ไปยัง `tb_product.id` จำเป็น |
| `product_code` | `String @db.VarChar` | Yes | snapshot รหัสสินค้า |
| `product_name` | `String @db.VarChar` | Yes | snapshot ชื่อสินค้า |
| `product_local_name` | `String @db.VarChar` | Yes | snapshot ชื่อสินค้าภาษาท้องถิ่น |
| `product_sku` | `String @db.VarChar` | Yes | snapshot SKU |

**ข้อจำกัด:** `@id` บน `id` FKs: `good_received_note_id → tb_good_received_note.id`; `location_id → tb_location.id` (จำเป็น); `product_id → tb_product.id` (จำเป็น); `purchase_order_detail_id → tb_purchase_order_detail.id` (nullable) หมายเหตุ: `purchase_order_id` ถูกเก็บบนแถวแต่ไม่มี Prisma `@relation` — การ link PO ทำผ่าน relation ของ `purchase_order_detail_id` back-relations: หลาย `tb_good_received_note_detail_item` หลาย `tb_good_received_note_detail_comment`
**Indexes:** `@@unique([good_received_note_id, sequence_no, deleted_at])` เป็น `goodreceivednotedetail_good_received_note_id_sequence_no_u`; `@@index([good_received_note_id, sequence_no])` เป็น `goodreceivednotedetail_good_received_note_id_sequence_no_idx` **แก้ไข 2026-09-22:** unique constraint ตอนนี้ **รวม** `deleted_at` แล้ว (`schema.prisma:1097`) ตรงกับ PR / PO — บรรทัดที่ soft-deleted ไม่ขวางการใช้ `sequence_no` ซ้ำอีกต่อไป แถว detail ยังบรรจุ `doc_version` (optimistic lock ต่อแถว; frontend refresh version ของทุกแถวก่อน PATCH, `use-grn-form-actions.ts` `withFreshDetailVersions`)

### 2.3 tb_good_received_note_detail_item

**แถวเหตุการณ์รับเฉพาะ GRN — ไม่มีเทียบเท่าใน PR หรือ PO** detail ของ GRN เดียว (ส่วน 2.2) สามารถสร้างหลายแถว `detail_item` เพื่อบันทึกการส่งของแบบแยกหรือ paid-plus-FOC bundle ที่ post กับบรรทัดเดียวกัน (ตารางรายการของ frontend แสดง **หนึ่งแถวต่อเหตุการณ์รับ**, `grn-item-table.tsx`; form schema map แต่ละแถว UI ไปยัง `detail.items[0]`, `grn-form-schema.ts:261-270`) แต่ละแถวบรรจุ triple qty/unit/conversion-factor สาม parallel — `order_*`, `received_*` และ `foc_*` — บวกราคาต่อหน่วยที่สั่งและที่รับ expiry แบบไม่บังคับ และ snapshot price-tax-discount-totals เต็ม **ทั้งสกุลธุรกรรมและสกุลฐาน** conversion factor ถูก resolve ใหม่จาก master data ทุกครั้งที่เขียน โดยทิ้งค่าจาก client (`enrichConversionFactors`, `service.ts:866`); ฟิลด์เงินทุกตัวถูกคำนวณใหม่ฝั่ง server จาก `received_price` (`calcGrnItemPrices`, `good-received-note.pricing.ts`) ดังนั้น `sub_total_price` / `net_amount` / `total_price` / `base_*` ที่ client ส่งมาจะไม่ถูกเชื่อถือเลย บนบรรทัด **Inc VAT** (`is_tax_included = true`) ราคาที่กรอกเป็นราคารวม VAT: server คำนวณ `gross = Round2(sub_total − discount)`, แยกภาษีออก (`is_tax_adjustment ? the client's tax_amount : Round2(gross × rate / (100 + rate))`), เขียน `net_amount = gross − tax` (ก่อน VAT — ฐานต้นทุน) และคง `total_price` เป็นยอดรวม VAT `inventory_transaction_id` ของแถวเก็บเพียง id ของ **header** การเคลื่อนไหว; แถว lot ที่เหตุการณ์นั้นกลายเป็นหาได้จากฝั่ง ledger ผ่าน `tb_inventory_transaction_detail.good_received_note_detail_item_id`

| Field | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key |
| `good_received_note_detail_id` | `String @db.Uuid` | No | FK ไปยัง `tb_good_received_note_detail.id` |
| `inventory_transaction_id` | `String @db.Uuid` | Yes | UUID ของ **header** `tb_inventory_transaction` ที่เขียนให้ทั้ง GRN (ไม่มี Prisma `@relation`; ค่าเดียวกันบนทุกเหตุการณ์ของ GRN จึงระบุ lot ไม่ได้ — schema comment `schema.prisma:1142-1143`) ถูกตั้งค่าเมื่อการรับถูกโพสต์ (commit หรือ save บน BU แบบ average); ถูกล้างอีกครั้งโดย `voidGrnLedger()` เพื่อให้การโพสต์ซ้ำไม่ถูกข้าม `postReceipt()` ถือว่าค่าที่ไม่ใช่ null หมายถึง "โพสต์สต๊อกแล้ว" (`logic.ts:249-251`) |
| `order_price` | `Decimal @db.Decimal(20, 5)` | Yes | ราคาต่อหน่วยตาม `order_unit` ตามที่สั่งบนบรรทัด PO; **ไม่มี default** โดยตั้งใจ — `NULL` หมายถึง "ไม่มี PO ให้เทียบ" (GRN แบบ manual) และต่างจากราคาที่สั่งเท่ากับ `0` (FOC) backfill จาก `tb_purchase_order_detail.price` โดย `20260731120000_add_inflow_price_expiry` เป็น input ของการตรวจสอบ price deviation |
| `received_price` | `Decimal @db.Decimal(20, 5)` | Yes | ราคาต่อหน่วยตาม `received_unit` ที่รับจริง; default `0` **แหล่งของสายการคำนวณเงินทั้งหมด** — `sub_total_price = received_price × received_qty` จำเป็นเมื่อใดก็ตามที่ `received_qty > 0` (`GRN_RECEIVED_PRICE_REQUIRED`, verify-create `:170-185`; frontend map `unit_price → received_price`, `grn-form-schema.ts:342-343`) |
| `expired_at` | `DateTime @db.Timestamptz(6)` | Yes | วันหมดอายุของ lot ที่กำลังรับ จงใจ **ไม่** ตรวจสอบเทียบกับ `grn_date` เพื่อให้รับสินค้าใกล้หมดอายุ/หมดอายุแล้วได้ (schema comment `:1076`) ถูกอ่านโดยรายการใกล้หมดอายุของ wastage-reporting (`WASTAGE_GRN_ITEM_NOT_FOUND_LIST`) |
| `comment` | `String @db.VarChar` | Yes | comment free-text บนเหตุการณ์รับนี้ |
| `purchase_order_detail_purchase_request_detail_id` | `String @db.Uuid` | Yes | FK reference ไปยัง `tb_purchase_order_detail_tb_purchase_request_detail.id` (ไม่มี Prisma `@relation`) ชี้ไปยังแถวสะพาน PO↔PR เพื่อให้เหตุการณ์รับสามารถสืบย้อนกลับไปยังบรรทัด PR ต้นทาง |
| `order_qty` | `Decimal @db.Decimal(20, 5)` | Yes | qty ที่สั่งสำหรับเหตุการณ์นี้ (ใน order UoM) default `0` **สำหรับบรรทัดที่มาจาก PO server เขียนทับ `order_qty`, `order_unit_*` และ `order_base_qty` จาก PO** (`loadPoOrderQuantities`, `good-received-note.po-order-qty.ts`, ตั้งแต่ `efc464e53` / `1c49acaae`): ปริมาณคือผลรวมของ `pr_detail_qty` บนแถว junction PO↔PR ของบรรทัด PO สำหรับ location ที่รับ เมื่อผลรวมนั้นเป็นบวก มิฉะนั้นใช้ `order_qty` ทั้งบรรทัด PO; หน่วยและ conversion factor มาจากบรรทัด PO GRN แบบ manual คงค่าของ client |
| `order_unit_id` | `String @db.Uuid` | Yes | UoM ที่ใช้ตอนสั่ง |
| `order_unit_name` | `String @db.VarChar` | Yes | snapshot ชื่อ order UoM |
| `order_unit_conversion_factor` | `Decimal @db.Decimal(20, 5)` | Yes | conversion factor จาก order UoM ไปยัง base UoM default `0` |
| `order_base_qty` | `Decimal @db.Decimal(20, 5)` | Yes | `order_qty × order_unit_conversion_factor` default `0` |
| `received_qty` | `Decimal @db.Decimal(20, 5)` | Yes | qty ที่รับสำหรับเหตุการณ์นี้ (ใน receiving UoM) default `0` นี่คือ qty ที่ post ไปยัง inventory |
| `received_unit_id` | `String @db.Uuid` | Yes | UoM ที่ใช้ตอนรับ |
| `received_unit_name` | `String @db.VarChar` | Yes | snapshot ชื่อ receiving UoM |
| `received_unit_conversion_factor` | `Decimal @db.Decimal(20, 5)` | Yes | conversion factor จาก receiving UoM ไปยัง base UoM default `0` |
| `received_base_qty` | `Decimal @db.Decimal(20, 5)` | Yes | `received_qty × received_unit_conversion_factor` default `0` |
| `foc_qty` | `Decimal @db.Decimal(20, 5)` | Yes | qty free-of-charge สำหรับเหตุการณ์นี้ (ใน FOC UoM) default `0` |
| `foc_unit_id` | `String @db.Uuid` | Yes | UoM ที่ใช้สำหรับส่วน FOC |
| `foc_unit_name` | `String @db.VarChar` | Yes | snapshot ชื่อ FOC UoM |
| `foc_unit_conversion_factor` | `Decimal @db.Decimal(20, 5)` | Yes | conversion factor จาก FOC UoM ไปยัง base UoM default `0` |
| `foc_base_qty` | `Decimal @db.Decimal(20, 5)` | Yes | `foc_qty × foc_unit_conversion_factor` default `0` |
| `tax_profile_id` | `String @db.Uuid` | Yes | FK ไปยัง `tb_tax_profile.id` |
| `tax_profile_name` | `String @db.VarChar` | Yes | snapshot |
| `tax_rate` | `Decimal @db.Decimal(15, 5)` | Yes | อัตราภาษีที่มีผล default `0` |
| `tax_amount` | `Decimal @db.Decimal(20, 5)` | Yes | จำนวนภาษีในสกุลธุรกรรม default `0` บนบรรทัด Ex-VAT ใช้ตามที่ client ส่งมา; บนบรรทัด Inc VAT เป็นยอดที่ server แยกออกมา หรือตัวเลขของ client เมื่อ `is_tax_adjustment = true` |
| `base_tax_amount` | `Decimal @db.Decimal(20, 5)` | Yes | จำนวนภาษีในสกุลฐาน default `0` |
| `is_tax_adjustment` | `Boolean` | Yes | `true` เมื่อผู้ใช้พิมพ์ยอดภาษีเองแทนการคำนวณจากอัตรา บนบรรทัด Inc VAT ทำให้ `calcGrnItemPrices` ใช้ `tax_amount` ของ client เป็นภาษีที่แยกออก; บนบรรทัด Ex-VAT ยอดถูกใช้ตามที่ส่งมาอยู่แล้ว ธงนี้จึงเป็นแค่ snapshot Default `false` |
| `is_tax_included` | `Boolean` | No | **ใหม่ 2026-11 (Inc VAT รายบรรทัด, `1ac85b1ae`/`8a649caff`)** `true` เมื่อ `received_price` ของบรรทัดเป็นราคารวม VAT: `calcGrnItemPrices` จะแยกภาษีฝั่ง server, `net_amount` คงเป็นราคาก่อน VAT (ฐานต้นทุน) และ `total_price` คงเป็นยอดรวม VAT สืบทอดจาก `is_tax_included` ของบรรทัด PO เมื่อ client ไม่ส่งมา (`service.ts:1042-1043`); frontend แสดงเป็น checkbox ข้างราคา (`grn-item-cells/price-cell.tsx`) Default `false` |
| `discount_rate` | `Decimal @db.Decimal(15, 5)` | Yes | อัตราส่วนลด % default `0` |
| `discount_amount` | `Decimal @db.Decimal(20, 5)` | Yes | จำนวนส่วนลดในสกุลธุรกรรม default `0` |
| `base_discount_amount` | `Decimal @db.Decimal(20, 5)` | Yes | จำนวนส่วนลดในสกุลฐาน default `0` |
| `is_discount_adjustment` | `Boolean` | Yes | `true` เมื่อผู้ใช้เขียนทับส่วนลดด้วยมือ default `false` |
| `sub_total_price` | `Decimal @db.Decimal(20, 5)` | Yes | `received_price × received_qty` (สกุลธุรกรรม ปัดเป็น 5 ตำแหน่งโดย `calcGrnItemPrices`) default `0` ปริมาณ FOC ไม่มีส่วนร่วมเลย |
| `net_amount` | `Decimal @db.Decimal(20, 5)` | Yes | บรรทัด Ex-VAT: `sub_total_price − discount_amount` บรรทัด Inc VAT: `Round2(sub_total_price − discount_amount) − tax_amount` — ก่อน VAT คือฐานที่สต๊อกถูกตีต้นทุน; default `0` |
| `total_price` | `Decimal @db.Decimal(20, 5)` | Yes | บรรทัด Ex-VAT: `net_amount + tax_amount` บรรทัด Inc VAT: `Round2(sub_total_price − discount_amount)` — รวม VAT; default `0` |
| `base_price` | `Decimal @db.Decimal(20, 5)` | Yes | `received_price × exchange_rate` (ราคาต่อหน่วยสกุลฐาน, `calcBase`) default `0` |
| `base_sub_total_price` | `Decimal @db.Decimal(20, 5)` | Yes | `base_price × received_qty` default `0` |
| `base_net_amount` | `Decimal @db.Decimal(20, 5)` | Yes | `base_sub_total_price − base_discount_amount` default `0` |
| `base_total_price` | `Decimal @db.Decimal(20, 5)` | Yes | `base_net_amount + base_tax_amount` default `0` |
| `note` | `String @db.VarChar` | Yes | หมายเหตุ free-text |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | timestamp การสร้าง |
| `created_by_id` | `String @db.Uuid` | Yes | id ผู้สร้าง |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | timestamp การอัปเดต |
| `updated_by_id` | `String @db.Uuid` | Yes | id ผู้อัปเดต |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | timestamp soft-delete |
| `deleted_by_id` | `String @db.Uuid` | Yes | id ผู้ soft-delete |

**ข้อจำกัด:** `@id` บน `id` FKs: `good_received_note_detail_id → tb_good_received_note_detail.id`; `tax_profile_id → tb_tax_profile.id`; FK `@relation` ที่ตั้งชื่อสามตัวไปยัง `tb_unit` — `tb_good_received_note_detail_item_order_unit_idTotb_unit` สำหรับ `order_unit_id`, `tb_good_received_note_detail_item_received_unit_idTotb_unit` สำหรับ `received_unit_id` และ `tb_good_received_note_detail_item_foc_unit_idTotb_unit` สำหรับ `foc_unit_id` back-relation: หลาย `tb_inventory_transaction_detail` (ผ่าน `good_received_note_detail_item_id` ของตารางนั้น, FK `inventory_transaction_detail_grn_detail_item_fkey`, index `inventorytransactiondetail_grndetailitemid_idx`) หมายเหตุ: `inventory_transaction_id` และ `purchase_order_detail_purchase_request_detail_id` ถูกเก็บเป็น UUID แต่ไม่มี Prisma `@relation` บน model นี้
**Indexes:** ไม่ประกาศนอกเหนือจาก primary key (คอลัมน์ชั่วคราว `inventory_transaction_detail_id` + index ที่เพิ่มโดย `20260810160000` ถูกถอดออกอีกครั้งโดย `20260810180000`)

## 3. ความสัมพันธ์

```
tb_workflow
    │  (workflow_id เก็บไว้แต่ไม่มี Prisma @relation บน tb_good_received_note)
    ▼
tb_good_received_note ──1──*──► tb_good_received_note_comment
    │  1                  ──1──*──► tb_extra_cost            (ส่วนประกอบ landed cost
    │                                                          เป็นเจ้าของโดยโมดูล extra-cost / costing)
    │                     ──1──*──► tb_credit_note           (credit note จากผู้ขายที่ออกกับ GRN นี้)
    │
    │ * good_received_note_id
    ▼
tb_good_received_note_detail ──1──*──► tb_good_received_note_detail_comment
    │  1
    │
    │ FK reference (snapshot ที่ denormalised บนแถว)
    ├──► tb_location                  (จำเป็น location_id)
    ├──► tb_product                   (จำเป็น product_id)
    └──► tb_purchase_order_detail     (optional purchase_order_detail_id — link บรรทัด PO)
    └──  (purchase_order_id เก็บบนแถวแต่ไม่มี Prisma @relation —
          header PO ถึงได้ผ่าน relation ของ purchase_order_detail)
    │
    │ * good_received_note_detail_id
    ▼
tb_good_received_note_detail_item    (แถวเหตุการณ์รับ — เฉพาะ GRN ไม่มีเทียบเท่า PR/PO)
    │
    │ FK reference
    ├──► tb_unit ×3                   (order_unit_id, received_unit_id, foc_unit_id — named relation)
    ├──► tb_tax_profile               (tax_profile_id)
    ├──  inventory_transaction_id     (UUID ของ HEADER การเคลื่อนไหว ไม่มี @relation —
    │                                  ค่าเดียวกันบนทุกเหตุการณ์ของ GRN; ธง "posted")
    └──  purchase_order_detail_purchase_request_detail_id
                                      (UUID ไม่มี @relation — junction row PO↔PR ที่
                                       received_qty / FOC-received ถูกเพิ่มตอน commit)
    ▲
    │ * good_received_note_detail_item_id   (@relation จริง ตั้งแต่ 2026-08-10)
tb_inventory_transaction_detail      (หนึ่งแถว ledger ต่อเหตุการณ์ที่เคลื่อนสต๊อก —
    │                                  current_lot_no, qty = received_base + foc_base,
    │                                  cost_per_unit, total_cost)
    └──1──*──► tb_inventory_transaction_cost_layer
                                      (lot_no, lot_seq_no, in_qty, cost_per_unit,
                                       total_cost, extra_cost_amount, average_cost_per_unit,
                                       period_id → tb_inventory_period)

tb_good_received_note (FK ระดับ header)
    ├──► tb_currency                  (currency_id จำเป็น)
    └──► tb_vendor                    (vendor_id optional)

tb_inventory_transaction (header: inventory_doc_type = good_received_note,
    inventory_doc_no = tb_good_received_note.id; info JSON บรรจุ
    { posted_at_save, po_receiving_applied } — good-received-note.ledger.ts:24-33)

tb_purchase_order_detail ──1──*──► tb_good_received_note_detail
    back-reference บรรทัด PO; received_qty ของบรรทัด PO เพิ่มขึ้นตอน COMMIT GRN
    (ไม่เคยตอน save) ทำให้ po_status เลื่อนไป `partial` หรือ `completed`
    (จาก `approved` / `sent_or_print` / `partial`)
```

หมายเหตุ:

- **Header → detail** เป็น 1-to-many บน `good_received_note_id` (non-nullable บน detail)
- **Detail → detail_item** เป็น 1-to-many บน `good_received_note_detail_id` (non-nullable บน item) นี่คือความแตกต่างเชิงโครงสร้างจาก PR / PO: GRN มีระดับ nesting พิเศษเพื่อรองรับการรับแบบแยก / lot ผสมบนบรรทัดที่สั่งเดียว
- **Header → comment** และ **detail → comment** เป็น 1-to-many ทั้งคู่ ตาราง comment คือบันทึกถาวรของกิจกรรม workflow ส่วน JSON columns บน header (`workflow_history`, `user_action`) คือ cursor ในที่
- **PO → GRN** เป็น 1-to-many ผ่าน `tb_good_received_note_detail.purchase_order_detail_id` (คอลัมน์ที่บรรจุ Prisma `@relation`) `purchase_order_id` ก็เก็บบนแถวด้วยแต่ denormalised — link อย่างเป็นทางการคือผ่าน `purchase_order_detail_id` ทั้งสองคอลัมน์เป็น nullable เพื่อรองรับ GRN แบบ manual (กำหนดโดย `doc_type = manual`)
- **GRN → inventory** เป็นสะพานสองทาง: `inventory_transaction_id` ของเหตุการณ์ระบุ header การเคลื่อนไหว (ไม่มี `@relation`) และแต่ละแถว ledger ระบุเหตุการณ์ต้นทางของตนผ่าน `tb_inventory_transaction_detail.good_received_note_detail_item_id` (`@relation` จริง) ให้อ่าน lot จากฝั่ง ledger (`GET …/good-received-notes/:id/stock-movements`, `service.ts:2177`) ไม่ใช่โดยการจับคู่ปริมาณ **หมายเลข lot และข้อมูล cost-layer อยู่บน ledger; วันหมดอายุอยู่บนเหตุการณ์ GRN (`expired_at`)**
- **GRN ↔ PR traceback** เดินผ่าน `tb_good_received_note_detail_item.purchase_order_detail_purchase_request_detail_id` ซึ่งเป็น UUID reference (ไม่มี `@relation`) ไปยังสะพาน PO↔PR — ปิดวงจร procure-to-pay จาก PR ต้นทางไปยัง inventory landing
- การประกาศ FK `@relation` ที่ชัดเจนทั้งหมดใช้ `onDelete: NoAction, onUpdate: NoAction` ดังนั้น referential integrity ถูกรักษาโดย soft-delete (`deleted_at`) ระดับ application แทนที่จะเป็น cascade

## 4. Enum

- **`enum_good_received_note_status`**: enum สถานะเอกสารสำหรับ `tb_good_received_note.doc_status` Default `draft` มีสี่ค่า:
  - `draft` — สถานะเริ่มต้นที่แก้ไขได้ (placeholder `grn_no = DRAFT-NNNNNNNN`); พนักงานรับของยังกรอกข้อมูลอยู่; ไม่กระทบสต๊อก PO หรือ GL endpoint ลบ detail แบบ standalone และการ soft-delete ส่วนหัวทำได้เฉพาะ `draft`; การเพิ่ม/แก้/ลบบรรทัดผ่าน `PATCH …/:id` และทำได้บน `draft` และ (ภายใต้ข้อจำกัด) `saved`
  - `saved` — ผ่าน checklist ของการ save แล้ว ออกเลข `grn_no` จริง ประทับ `received_by_*` แล้ว **BU แบบ FIFO:** ยังไม่กระทบสต๊อก **BU แบบ average:** การเคลื่อนไหวสต๊อกอยู่ใน ledger แล้ว (`posted_at_save = true`) แต่ PO ยังไม่ถูกแตะ **แก้ไขได้** (ตั้งแต่ 2026-10-24) ยกเว้นผู้ขาย `grn_date` และบรรทัดที่เอกสารอื่นพึ่งพา; การ `PATCH` GRN สถานะ `saved` บน BU แบบ average จะ retire และโพสต์ใหม่เฉพาะบรรทัดที่ปริมาณหรือต้นทุนเปลี่ยน
  - `committed` — เหตุการณ์ posting เกิดขึ้นแล้ว (`commit()` หรือ `approve()` → `postReceipt()`): inventory on-hand เพิ่ม (ถ้ายังไม่ได้เพิ่มตอน save) FIFO / average cost layer ถูกเขียน junction PO↔PR และ `tb_purchase_order_detail.received_qty` เลื่อน `po_status` คำนวณใหม่ **ตัว GRN เองไม่เขียน journal** — แต่เมื่อเปิด `gl_setting.ap_auto_from_grn` ขั้น post-to-AP แยกต่างหากที่รันทันทีหลัง commit (transaction ของตัวเอง; เปลี่ยน 2026-12-07) จะออกและโพสต์ AP invoice แบบ `grn_auto` ซึ่งการโพสต์ของมันเขียน journal GL (`GRN_POST_014`) แก้ไขได้เฉพาะส่วนหัว (ใบกำกับ/credit-term/`post_type`/หมายเหตุ) จนกว่า AP invoice จะดึงมันไป; void ไม่ได้ (`GRN_COMMITTED_NOT_VOIDABLE`); การแก้ไขต้องใช้ `tb_credit_note` กับ GRN นี้หรือการปรับชดเชยใน [inventory-adjustment](/th/inventory/inventory-adjustment)
  - `voided` — เข้าถึงจาก `draft` หรือ `saved` ผ่าน `DELETE …/void` หรือ `POST …/reject` หากการเคลื่อนไหวถูกโพสต์ไปแล้วตอน save `voidGrnLedger()` จะ soft-delete มัน ล้าง `inventory_transaction_id` และประทับ average ของสินค้าใหม่ (`ledger.ts:516-580`); จะปฏิเสธด้วย `GRN_RECEIPT_ALREADY_CONSUMED` (409) หาก lot ที่รับเข้ามาถูกเบิกไปแล้ว
- **`enum_good_received_note_type`**: โหมดการสร้าง GRN สำหรับ `tb_good_received_note.doc_type` Default `purchase_order` มีสองค่า:
  - `purchase_order` — มาจาก PO (เส้นทางมาตรฐาน) แถว detail บรรจุ `purchase_order_detail_id` ไม่มีการตรวจยอดคงเหลือของบรรทัด PO — การรับเกินถูกจำกัดเฉพาะโดย `qty_deviation_limit` ต่อสินค้า (ดู [02-business-rules](/th/inventory/good-receive-note/02-business-rules) `GRN_VAL_016`)
  - `manual` — GRN แบบ manual ที่ไม่มี PO ต้นทาง `purchase_order_id` และ `purchase_order_detail_id` ของแถว detail เป็น null และผู้ใช้ป้อน vendor / product / qty / price โดยตรง
- **`enum_comment_type`** (ใช้ร่วมกับ PR และ PO): `user` (comment ที่มนุษย์เขียน) `system` (รายการ activity-log อัตโนมัติที่เขียนโดย workflow engine) ใช้โดยทั้ง `tb_good_received_note_comment.type` และ `tb_good_received_note_detail_comment.type`
- **`enum_last_action`** (ใช้ร่วมกับ PR และ PO): `submitted`, `approved`, `reviewed`, `rejected` — ใช้โดย `tb_good_received_note.last_action` เพื่อจับ workflow action ล่าสุด
- **`enum_good_received_note_post_type`**: enum โหมดการ post สำหรับ `tb_good_received_note.post_type` Default `ap` มีสามค่า: `ap` (การรับที่ผูกกับ accounts-payable แบบมาตรฐาน), `consignment`, `cash` แทนที่ boolean คู่ `is_consignment` / `is_cash` เดิมที่ไม่มีอยู่บน model แล้ว ไม่มี logic เงื่อนไขที่อิงฟิลด์นี้ในเส้นทางการโพสต์สต๊อก (`inventory-transaction.service.ts`); มันถูกอ่านนอกโมดูล GRN โดย AP invoicing (จับคู่ได้เฉพาะ GRN แบบ `ap`, `ap-invoice.posting.ts:1118-1122`) โดย external accounting export (ข้าม `consignment`, `export-core.service.ts:228`) และตั้งแต่ 2026-11-04 โดยโฟลว์ commit เอง — เฉพาะ GRN แบบ `ap` เท่านั้นที่ออก AP invoice อัตโนมัติ (`raisesAutoApInvoice`, `good-received-note.logic.ts`; สวิตช์ `gl_setting.ap_auto_from_grn`)

## 5. ความแตกต่างจาก carmen/docs

`GRN-Technical-Specification.md` อธิบาย TypeScript interface model (ด้วย `GoodsReceivedNote`, `GRNItem`, `GRNExtraCost`, `GRNExtraCostAllocation` ฯลฯ) และ enum สถานะ (`DRAFT, PENDING_APPROVAL, APPROVED, REJECTED, CANCELLED`); `grn-master-prd.md` อธิบายวงจรชีวิต 3 สถานะ (`Received` / `Draft` → `Committed` → `Voided`) และอ้างอิงถึง Department, Delivery Point และฟิลด์ระดับ lot บนบรรทัด หลายอย่างต่างจาก Prisma schema อย่างเป็นทางการ:

| # | รายการ | carmen/docs ว่า | Prisma มี | Action |
|---|------|------------------|------------|--------|
| 1 | ค่าสถานะ GRN | Technical Spec: `enum GRNStatus { DRAFT, PENDING_APPROVAL, APPROVED, REJECTED, CANCELLED }` PRD §5.1: model 3 สถานะ `Received` / `Draft` → `Committed` → `Voided` | `enum_good_received_note_status { draft, saved, committed, voided }` — เพิ่มสถานะกลาง `saved` (review-ready) ระหว่าง `draft` และ `committed`; ไม่มี `pending_approval`, `approved`, `rejected` หรือ `cancelled` | ถือ Prisma เป็นทางการ enum ของ Technical Spec มาจากรอบ modelling เก่าและควร deprecate; model 3 สถานะของ PRD แมพใกล้เคียงแต่ขาด `saved` อัปเดตทั้งสอง |
| 2 | ฟิลด์ header ที่ไม่อยู่ใน Prisma | Technical Spec `GoodsReceivedNote` รวม `departmentId`, `locationId`, `referenceNumber`, `subtotal`, `discountAmount`, `taxAmount`, `extraCostsTotal`, `total`, `approvedBy`, `approvedAt` บน header | `tb_good_received_note` **ไม่มี** `department_id` หรือ `location_id` ใน header (location อยู่ต่อบรรทัดบน detail) **ไม่มี** `reference_number` (มีเพียง `grn_no` และ `invoice_no`) และโครงสร้างยอดรวมต่างไป (`net_amount`, `base_net_amount`, `total_amount`, `base_total_amount` — ไม่มี `subtotal`, `discount_amount`, `tax_amount` หรือ `extra_costs_total` ระดับ header — เหล่านี้ roll up จากตาราง line / extra-cost ตอนอ่าน) ไม่มี `approved_by` / `approved_at` — ข้อมูลอนุมัติอยู่ใน workflow JSON และ `last_action_*` | จัดแนว carmen/docs `GoodsReceivedNote` interface ให้ตรงกับชื่อคอลัมน์ Prisma เอกสารว่า location ของ header *ไม่* ถูก model (location ต่อบรรทัด) และ approval อยู่ใน snapshot workflow |
| 3 | ตำแหน่ง lot / expiry / serial | PRD §3.5 และ Technical Spec `GRNItem` อ้างว่า `lotNumber`, `expiryDate`, `manufacturingDate` เป็นฟิลด์ **บนบรรทัด GRN** | **อัปเดต 2026-09-22:** ตอนนี้มี `tb_good_received_note_detail_item.expired_at` แล้ว (`20260731120000`) ดังนั้น expiry **ถูก** เก็บบนเหตุการณ์รับ ส่วน `lot_no`, `manufacturing_date` และ `serial_no` ยังไม่มีบนตาราง GRN ใดเลย — lot ถูกสร้างตอนโพสต์ (`<location_code><YYMM><run>`) บน `tb_inventory_transaction_detail.current_lot_no` / `tb_inventory_transaction_cost_layer.lot_no` และแถว ledger ชี้กลับมายังเหตุการณ์ผ่าน `good_received_note_detail_item_id` | อัปเดต carmen/docs: expiry อยู่บน GRN item, lot อยู่บน ledger, ไม่มีฟิลด์ manufacturing/serial และทิศทาง link คือ ledger → GRN event |
| 4 | สถานะระดับ item บนบรรทัด | Technical Spec `GRNItem` รวม `status: GRNItemStatus { RECEIVED, REJECTED, PARTIALLY_REJECTED }` และ `rejectedQuantity`, `rejectionReason` | `tb_good_received_note_detail` และ `tb_good_received_note_detail_item` ไม่มี enum สถานะต่อบรรทัด ไม่มี `rejected_qty` และไม่มีคอลัมน์ `rejection_reason` การยอมรับ/ปฏิเสธ model โดยเขียนเหตุการณ์ qty ปฏิเสธเป็นแถว `detail_item` เพิ่มเติมหรือเป็นรายการ `_comment` ระดับบรรทัด ไม่มี enum first-class | ทิ้ง enum `GRNItemStatus` จาก carmen/docs หรือเอกสารว่ามันเป็นฟิลด์ derived ระดับ application ไม่ใช่คอลัมน์ schema |
| 5 | การ model extra-cost allocation | Technical Spec กำหนด `GRNExtraCost` และ `GRNExtraCostAllocation` เป็นเอนทิตีที่ GRN เป็นเจ้าของ พร้อม `allocationMethod: AllocationMethod { MANUAL, BY_VALUE, BY_QUANTITY, BY_WEIGHT, BY_VOLUME }` | Prisma มี model `tb_extra_cost` แยกต่างหากพร้อม `allocate_extra_cost_type: enum_allocate_extra_cost_type { manual, by_value, by_qty }` — และมีเพียง 3 โหมด allocation (`manual`, `by_value`, `by_qty`); ไม่มี `by_weight` หรือ `by_volume` **ไม่มี** ตารางสะพาน `tb_extra_cost_allocation` — allocation ถูกคำนวณและเขียนลงใน snapshot การเงินต่อ item ไม่ persist เป็นแถวแยก model ใช้ร่วมกัน (ไม่ใช่ GRN เป็นเจ้าของ); GRN back-reference ผ่าน `tb_extra_cost.good_received_note_id` | อัปเดต carmen/docs ให้ (a) ทิ้ง `BY_WEIGHT` / `BY_VOLUME` จาก enum allocation, (b) บรรยาย `tb_extra_cost` เป็น model ใช้ร่วมกันที่ GRN แนบ ไม่ใช่ลูก GRN, และ (c) ทิ้งการอ้าง entity `GRNExtraCostAllocation` แยกต่างหาก |
| 6 | ชื่อคอลัมน์ reference number | Technical Spec: `grnNumber` PRD: "GRN Reference Number" | `tb_good_received_note.grn_no` (nullable ไม่มี length cap) | เปลี่ยนชื่อใน data dictionary ของ carmen/docs; flag ว่าคอลัมน์เป็น nullable บน draft GRN และ uniqueness บังคับใช้ร่วมกับ `deleted_at` (`@@unique([grn_no, deleted_at])`) |
| 7 | FOC บนบรรทัด | PRD §3.4.4 / §3.4.5 list `FOC quantities` และ `FOC Unit` ต่อบรรทัด | FOC model **ที่ระดับเหตุการณ์รับ** (`tb_good_received_note_detail_item.foc_qty` / `foc_unit_id` / `foc_unit_conversion_factor` / `foc_base_qty`) ไม่ใช่ระดับบรรทัด GRN ซึ่งหมายความว่าบรรทัดเดียวสามารถบันทึก paid stock และ FOC stock เป็นแถว detail_item **แยก** ภายใต้ `good_received_note_detail_id` เดียวกัน | อัปเดต carmen/docs ให้บรรยาย FOC ที่ระดับเหตุการณ์รับ; ชี้แจงว่า paid และ FOC สำหรับสินค้า/สถานที่เดียวกันปกติถูกบันทึกเป็นแถว detail_item parallel ไม่ใช่เป็นสองคอลัมน์บนบรรทัดเดียว |
| 8 | Delivery point บน header | PRD §3.4.1 list "Delivery Point" ใน header GRN | `tb_good_received_note` **ไม่มี** คอลัมน์ `delivery_point_id` บริบทการส่งถูกจับโดยปริยายผ่าน `location_id` ต่อบรรทัดและผ่าน snapshot delivery-point ของ PO ต้นทางถึงผ่าน `tb_purchase_order_detail_tb_purchase_request_detail.delivery_point_*` | ทิ้ง "Delivery Point" จาก data dictionary ของ header GRN; เอกสารว่าบริบทการส่งเป็นต่อบรรทัดผ่าน `location_id` (และสืบย้อนได้ผ่าน PR-bridge snapshot) |
| 9 | Department บน header | Technical Spec `GoodsReceivedNote.departmentId` (จำเป็น) | ไม่มีคอลัมน์ `department_id` บน `tb_good_received_note` คอลัมน์ JSON `dimension` ของ header ถูกลบใน migration `20261117150000_drop_dimension_json` tag วิเคราะห์ต้นทุนเป็นมิติทางบัญชีต่อบรรทัดใน `tb_good_received_note_detail_dimension` | ทิ้ง `departmentId` จาก data dictionary ของ header carmen/docs; เอกสารมิติระดับบรรทัด (`tb_dimension*` ดู [system-config/dimension](/th/inventory/system-config/dimension)) แทน |
| 10 | flag `is_consignment` / `is_cash` → enum `post_type` | PRD §3.4.1 list "Consignment checkbox" และ "Cash checkbox" บน header แต่ไม่รวมใน `GoodsReceivedNote` Technical Spec interface เวอร์ชันก่อนหน้าของหน้านี้ (จนถึง 2026-06-09) ก็เอกสาร boolean สองตัวของ Prisma คือ `is_consignment` / `is_cash` | **แก้ไขในรอบนี้ (2026-07-15):** boolean ทั้งสองไม่มีอยู่บน model `tb_good_received_note` ปัจจุบัน header มีเพียงฟิลด์ `post_type enum_good_received_note_post_type? @default(ap)` เดียวที่มีสามค่า (`ap`, `consignment`, `cash`) ไม่พบ logic แยกเงื่อนไขตาม `post_type` ที่ใดใน backend — ดูเหมือนจะไม่กดผลกระทบต่อภาระ AP หรือสต๊อกที่กิจการเป็นเจ้าของใน implementation ปัจจุบัน | อัปเดต carmen/docs `GoodsReceivedNote` interface ให้เป็นฟิลด์ `post_type` เดียวพร้อมสามค่า enum; ตัดความหมาย "กดผลกระทบ AP/สต๊อก" ออกจนกว่าจะพบ code path ที่ตรงกัน |
| 11 | timestamp การรับ | Technical Spec `GoodsReceivedNote.receivedDate` + `receivedAt`; เวอร์ชันก่อนหน้าของหน้านี้เอกสารทั้ง `grn_date` (nullable) และ `received_at` | **`received_at` ถูกลบแล้ว** (`20260907153500_drop_grn_received_at`); `grn_date` เป็นวันที่รับเพียงตัวเดียวและเป็น `NOT NULL` | ตัด `receivedAt` ออกจาก carmen/docs; เอกสาร `grn_date` เป็นฟิลด์บังคับและเป็นวันที่ใช้ resolve งวด |
| 12 | ราคาที่สั่งเทียบราคาที่รับบนเหตุการณ์ | Technical Spec `GRNItem.unitPrice` (ราคาเดียว) | สองราคา: `order_price` (จากบรรทัด PO, `NULL` เมื่อไม่มี PO) และ `received_price` (ที่รับจริง; แหล่งของ `sub_total_price`) การตรวจสอบ price deviation เทียบทั้งสองต่อหน่วยฐานกับ `tb_product.price_deviation_limit` (`good-received-note.deviation.ts:98-116`) | เอกสารทั้งสองคอลัมน์และกฎ deviation ใน carmen/docs |
| 13 | การเก็บผลการจัดสรร extra cost | Technical Spec แถว `GRNExtraCostAllocation` ต่อบรรทัด | ยังไม่มีตารางการจัดสรรต่อบรรทัด แต่การจัดสรรตอนนี้ **คำนวณตอนโพสต์** (`allocateExtraCost`, `good-received-note.extra-cost.ts`) และเก็บถาวร **บน cost layer** เป็น `tb_inventory_transaction_cost_layer.extra_cost_amount` (`20260910130000_add_cost_layer_extra_cost`) — เขียนครั้งเดียว ไม่แก้ไข | แทนที่ข้ออ้างเรื่องตารางการจัดสรรด้วยคอลัมน์บน cost layer |

## 6. แหล่งอ้างอิง

- **Primary (source of truth):** Prisma schema ที่ list ใน header callout — เฉพาะ `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` (model GRN ทั้งห้า, ทั้งสอง enum, model `tb_extra_cost` / `tb_inventory_transaction*` ที่เกี่ยวข้อง) และ `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` (ยืนยันว่าไม่มี model GRN)
- **Secondary (concept cross-check):**
  - `../carmen/docs/good-recive-note-managment/GRN-Technical-Specification.md` — TypeScript interface model และกฎการคำนวณ; ความแตกต่างในส่วน 5 (รายการ 1, 2, 4, 5, 9)
  - `../carmen/docs/good-recive-note-managment/grn-master-prd.md` — PRD พร้อม list ฟิลด์ header, พฤติกรรม FOC และ prose วงจรชีวิต 3 สถานะ; ความแตกต่างในส่วน 5 (รายการ 1, 3, 6, 7, 8, 10)
- **Sibling reference:** [01-data-model.md](../purchase-order/01-data-model.md) (purchase-order) — บรรยายฝั่ง PO ของ linkage PO→GRN; อย่าทำซ้ำเนื้อหานี้ที่นี่
- โมดูลที่เกี่ยวข้อง: [purchase-order](/th/inventory/purchase-order) (ต้นทางผ่าน `purchase_order_detail_id`), [purchase-request](/th/inventory/purchase-request) (จุดเริ่ม ถึงผ่าน PO↔PR bridge id เก็บบน detail_item), [inventory](/th/inventory/inventory) (ปลายทาง — inventory transaction คือที่ที่ข้อมูล lot และ cost-layer อยู่), [costing](/th/inventory/costing) (การสร้าง FIFO / average-cost layer ตอน commit หรือตอน save บน BU แบบ average; `extra_cost_amount` บน layer), [inventory-adjustment](/th/inventory/inventory-adjustment) (การแก้ไขหลัง commit), [product](/th/inventory/product) (reference สินค้าต่อบรรทัด; `price_deviation_limit` / `qty_deviation_limit` ป้อนการตรวจสอบ deviation ตอน save — ไม่มีการตรวจสอบอิง pricelist)
