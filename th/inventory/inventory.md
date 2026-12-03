---
title: คลังสินค้า (Inventory)
description: ยอดคงเหลือสต๊อก ตำแหน่งจัดเก็บ และกระบวนการปิดงวด — แกนกลางของระบบ ERP ด้านคลังสินค้า
published: true
date: '2026-12-02T13:53:13.000Z'
tags: inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T07:48:00.000Z
---

# คลังสินค้า (Inventory)

> **At a Glance**
> **วัตถุประสงค์ของโมดูล:** ระบบบันทึกหลักของการเคลื่อนไหวสต๊อก (สินค้า × ตำแหน่ง × lot) — ledger ธุรกรรมแบบ append-only ที่ป้อนข้อมูลให้การคำนวณต้นทุน พร้อมกระบวนการปิดงวด &nbsp;·&nbsp; **หน้าจอ:** `/inventory-management/transaction` (ledger แบบอ่านอย่างเดียว), `/inventory-management/period-end` + `/review` (เริ่มนับ + ปิดงวด) &nbsp;·&nbsp; **ตารางสำคัญ:** `tb_inventory_transaction` (+ `_detail`, `_cost_layer`), `tb_inventory_period` (เปลี่ยนชื่อจาก `tb_period`, 2026-09-16), `tb_inventory_period_snapshot` (เฉพาะ tenant วิธี average) &nbsp;·&nbsp; **หน้าย่อย:** 14

![คลังสินค้า (Inventory) screen](/screenshots/inventory/index.png)

## 1. ภาพรวม

โมดูล Inventory คือระบบบันทึกหลักของการเคลื่อนไหวสต๊อกทั่วทั้งทรัพย์สิน **ไม่มีแถวยอดคงเหลือที่ persist ไว้** — on-hand ที่ `(location, product, lot)` เป็นผลรวมที่คำนวณจาก ledger ของ cost layer เสมอ (`Σ in_qty − Σ out_qty`) และตัวเลขยอดคงเหลือทุกจุดในผลิตภัณฑ์ (dialog on-hand ของ PR, system qty ของ spot check และ physical count) อ่านจาก cost layer ชุดเดียวกันนี้ — หน้าจอจำกัดให้อยู่ในงวดที่ **active** (`open`/`locked` ที่เก่าสุด) ซึ่งมียอดยกมาจากการปิดงวดก่อนหน้าอยู่แล้ว ต้นทุนต่อหน่วยเดินทางไปกับแต่ละ layer เพื่อให้ปริมาณและการตีมูลค่าเดินไปด้วยกัน

การเปลี่ยนแปลงปริมาณทั้งหมดไหลผ่าน **inventory transactions** ธุรกรรมถูกจำแนกด้วย `enum_inventory_doc_type` — `good_received_note`, `credit_note`, `store_requisition`, `stock_in`, `stock_out`, `close` หรือ `open` — และชี้ไปยังเอกสารต้นทางที่สร้างมัน ธุรกรรม**ไม่มีสถานะ workflow ของตัวเอง**: มันถูกเขียนในสภาพ posted แล้วเมื่อเอกสารต้นทางไปถึงเหตุการณ์ posting ของมัน (GRN **save** บน tenant วิธี average / **commit** บน tenant แบบ FIFO — `postsInventoryAtSave`, 2026-09-08; SR อนุมัติที่ stage สุดท้าย; stock-in / stock-out **commit** (`PATCH /commit` — ตั้งแต่ 2026-07-30 `create` เขียนเพียง `draft`); credit-note เสร็จสมบูรณ์; การปิดงวด) การรับเข้าตำแหน่งชนิด `direct` จะเขียนการเบิกหักล้างอัตโนมัติเพิ่มอีกหนึ่งรายการที่ต้นทุนเดียวกัน ทำให้ on-hand สุทธิเป็นศูนย์ ("เบิกใช้ทันทีที่มาถึง"); ไม่มีการ post GL/journal สำหรับ movement ใด ๆ — แกน GL (`tb_gl_jv*`, manual journal voucher ใต้ `/api/{bu}/gl-posting`) ถูกเพิ่มในเดือน 2026-09 แต่ไม่มี code path ของ inventory ที่เขียนลงไป (ดู [01 — แบบจำลองข้อมูล](/th/inventory/inventory/01-data-model) § 1)

ณ สิ้นแต่ละงวดบัญชี โมดูลจะรัน **การปิดงวด (period-end close)** เป็นสองขั้น: **Start Period Close** เปิดรอบการนับ (ถูก block ตราบใดที่ยังมี GRN / SI / SO / SR ที่ลงวันที่ในงวดและยังเคลื่อนไหวสต๊อกอยู่; งวดคืองวด `open` **หรือ `locked`** ที่เก่าสุด) จากนั้นเมื่อทุกตำแหน่งที่บังคับนับมีการนับที่เสร็จแล้วและไม่มี SR / GRN / CN / SI / SO ค้างอยู่กลางทาง **Close Period** จะทำให้ยอดคงเหลือของทุก lot เป็นศูนย์ในงวดที่ปิดและสร้างขึ้นใหม่ในงวดถัดไปที่ต้นทุนเดิม บน tenant วิธี average การปิดยังเขียนแถว `tb_inventory_period_snapshot` ด้วย (opening / bucket การเคลื่อนไหว / closing ต่อสินค้า × ตำแหน่ง); tenant แบบ FIFO ยก lot ไปข้างหน้าโดยไม่มี snapshot ตั้งแต่ 2026-08-31 งวดของ movement ของ GRN / stock-in ถูก resolve จาก**วันที่เอกสาร** (`findOpenPeriodForDate`); movement ขาออกและที่ไม่มีวันที่เอกสารจะ post เข้างวดที่ **active** และ movement จะถูกปฏิเสธเมื่อไม่มีงวดนั้น บน BU ที่คิดต้นทุนแบบ average การรับที่ลงวันที่ในงวดถัดไปที่ generate ล่วงหน้าจะถูก*พัก*และ post โดยการปิดงวดที่ยกงวดนั้นมา — stock-in / stock-out ที่ลงวันที่ในงวดที่ปิดแล้วถูก reject ตอน create และ commit (`STOCK_IN_DATE_OUTSIDE_OPEN_PERIOD`, `STOCK_OUT_DATE_NOT_CURRENT_PERIOD`) ดังนั้นงวดที่ปิดแล้วจะไม่ได้รับแถวใหม่เลย

## 2. บริบททางธุรกิจ

ในการดำเนินงานโรงแรม inventory คือที่ที่ต้นทุนอาหารอาศัยอยู่ ต้นทุนผันแปรส่วนใหญ่ของทรัพย์สิน — วัตถุดิบ F&B, อุปกรณ์แม่บ้าน, สต๊อก minibar — อยู่ในโมดูลนี้ก่อนกลายเป็น COGS การได้ยอดคงเหลือที่ถูกต้องสำคัญด้วยสามเหตุผล:

- **การควบคุมต้นทุนอาหาร** Plate cost, yield ของสูตร และความสามารถในการทำกำไรของเมนู ทั้งหมดขึ้นกับการเคลื่อนไหวสต๊อกที่แม่นยำที่ป้อนให้โมดูล costing สต๊อกผีซ่อนการสูญเสีย; การรับของที่ขาดหายไปทำให้ margin บนกระดาษพองเกินจริง
- **ความโปร่งใสในการ audit** กลุ่มธุรกิจโรงแรมทำงานภายใต้รอบ audit ที่เข้มงวด ทุกการเคลื่อนไหวสต๊อกต้องสาวกลับไปยังเอกสารต้นทาง (GRN, requisition, count sheet, อนุมัติ write-off) และการ lock สิ้นงวดต้องสามารถปกป้องได้ต่อ external auditor
- **การรายงานเชิงกฎระเบียบและรายงานกลุ่ม** การตีมูลค่า inventory ป้อน balance sheet; การจำแนกการเคลื่อนไหว (inventory vs. direct expense vs. consignment) กำหนดว่ายอดใช้จ่ายจะลงสินทรัพย์หรือ P&L วิธีผสมเป็นเรื่องปกติในเครือโรงแรม โมดูลต้องรักษาให้แต่ละตำแหน่งใช้วิธีของตนได้

โมดูลนี้ตั้งอยู่ระหว่าง **Procurement** (รับเข้า) และ **Operations** (เบิกออก) และเป็นแหล่งข้อมูลที่โมดูล **Costing** อ่านเพื่อตีมูลค่า

## 3. แนวคิดสำคัญ

- **Stock Balance (derived)**: ปริมาณคงเหลือของสินค้าที่ตำแหน่งหนึ่ง อาจแยกตาม lot **ไม่ใช่ตาราง** — คำนวณเป็น `Σ cost_layer.in_qty − Σ out_qty` สำหรับ key นั้นเสมอ ไม่มีคอลัมน์ `allocated` / `available` / `inTransit` อยู่จริง; อะไรก็ตามที่มีรูปทรงแบบนั้นถูกคำนวณจากสถานะเอกสารที่ยังเปิดอยู่ ณ เวลาอ่าน
- **Location Type**: จำแนกตำแหน่งจัดเก็บเป็น `inventory` (ยอดคงเหลือสะสมตามปกติ), `direct` (การรับจะเบิกตัวเองออกอัตโนมัติที่ต้นทุนเดียวกัน — on-hand สุทธิเป็นศูนย์ "เบิกใช้ทันทีที่มาถึง") หรือ `consignment` (ไม่พบ code path แยกเฉพาะ — พฤติกรรมเหมือน `inventory` ในแง่ cost layer และการนับ) ไม่มีผลทาง GL ที่ยืนยันได้สำหรับทั้งสามค่า
- **Inventory Transaction**: บันทึก posted ที่ไม่สามารถแก้ได้ของการเปลี่ยนปริมาณ จำแนกตามโมดูลต้นทาง (`enum_inventory_doc_type`) บน header และตามผล cost-flow (`enum_transaction_type` — `good_received_note`, `issue`, `transfer_in/out`, `adjustment_in/out`, `credit_note_*`, `eop_*`, `close_period`, `open_period`) บน cost layer อ้างอิงเอกสารต้นทางแบบ polymorphic; movement คือหน่วยอะตอมที่ audit trail ถูกสร้างขึ้นมา
- **Period-End Close**: การปิดงวดบัญชีที่มี gate ตรวจสอบ (`open → closed` บน `tb_inventory_period.status`) โดยมี **Start Period Close** นำหน้า (`tb_physical_count_period.status: draft → counting` ถูก gate ด้วยเอกสารเคลื่อนไหวสต๊อกที่ยังเปิดอยู่) gate ของการปิดได้แก่: SR ที่ยัง in-progress, GRN/CN/SI/SO ในสถานะกลางทาง และการนับสต๊อกที่ยังไม่เสร็จที่ตำแหน่งที่บังคับนับ — PR/PO แสดงบนหน้า review แต่ไม่ block อีกต่อไป การปิดจะทำให้ทุก lot ที่ยังเหลืออยู่เป็นศูนย์และสร้างขึ้นใหม่ในงวดถัดไปที่ถูก provision อัตโนมัติภายใต้ lot ใหม่ `{location_code}{YYMM}{seq4}`; บน tenant วิธี average ยังเขียน bucket ของ `tb_inventory_period_snapshot` ด้วย การ backdate เข้างวดที่ปิดแล้วถูก reject ที่เอกสารต้นทาง (date guard ของ SI/SO) ไม่ใช่ re-date เงียบ ๆ
- **Valuation Method**: สมมติฐาน cost-flow — `fifo`, `average` หรือ `average_per_location` (moving average ต่อ location แทนทั้ง BU) — กำหนด**ต่อ business unit** (`tb_business_unit.calculation_method`, backstage schema; ค่าเริ่มต้น `average`) ไม่ใช่ต่อสินค้า posting engine ใช้อย่างสม่ำเสมอทั่วทั้ง tenant เมื่อ movement บริโภคสต๊อก ดู [costing](/th/inventory/costing) สำหรับกฎการคำนวณ; โมดูลนี้เก็บ input (lot, วันที่, ต้นทุน) ที่ engine ต้องการ

## 4. บทบาทและ Persona

ระบบไม่ได้นิยาม role ของโมดูล inventory ไว้ — การเข้าถึงเป็นแบบ permission key (`constant/permissions.ts`) และ "persona" ที่ใช้ในหน้า user-flow / test-scenario ของโมดูลนี้เป็นการจัดกลุ่มเชิงเอกสารครอบ key เหล่านั้น ไม่ใช่เอนทิตีของระบบ:

| Persona (การจัดกลุ่มเชิงเอกสาร) | พื้นผิวการเข้าถึงจริง |
|------|----------------|
| Store Keeper | อ่าน transaction ledger (`inventory_management.view`); สร้างการปรับยอดในโมดูลพี่น้อง [inventory-adjustment](/th/inventory/inventory-adjustment) (`inventory_management.stock_in.*` / `.stock_out.*`) และการนับใน [physical-count](/th/inventory/physical-count) / [spot-check](/th/inventory/spot-check) |
| Inventory Controller / ผู้ดำเนินการปิดงวด | เริ่มรอบการนับ และรันการ review และการปิดงวด (`inventory_management.period_end.view` / `.execute`; guard key ของ gateway `period_end.findAll / findOne / findReview / startCounting / close`) ไม่มี approval queue, variance dashboard หรือการ route ตาม threshold ในโมดูลนี้ |
| Finance | **ไม่มี role Finance และ inventory ไม่ post ไป GL** — `enum_stage_role` ไม่มีสมาชิก `finance`; แกน GL ของเดือน 2026-09 (`tb_gl_jv*`) เป็นโมดูล manual-JV แยกต่างหากที่ไม่มี hook กับ inventory; ดูหน้าแก้ไขข้อมูล [User Flow — Finance](/th/inventory/inventory/03-user-flow-finance) และ [01 — แบบจำลองข้อมูล](/th/inventory/inventory/01-data-model) § 1 |

## 5. โมดูลที่เกี่ยวข้อง

**กระแสข้ามโมดูล:**
- [costing](/th/inventory/costing) — คำนวณต้นทุนเทียบกับยอดสต๊อก; ทุก stock movement อัปเดตการตีมูลค่า
- [good-receive-note](/th/inventory/good-receive-note) — GRN เป็นแหล่งต้นน้ำหลักของการรับสต๊อก
- [store-requisition](/th/inventory/store-requisition) — store requisitions เป็นผู้บริโภคปลายน้ำหลัก
- [inventory-adjustment](/th/inventory/inventory-adjustment) — การปรับยอดด้วยมือ
- [physical-count](/th/inventory/physical-count) — การนับเต็มเป็นงวด
- [spot-check](/th/inventory/spot-check) — การนับยืนยันบางส่วน

**การกำหนดค่าหลัก:**
- [master-data/unit](/th/inventory/master-data/unit) — หน่วยฐาน หน่วยสั่ง และหน่วยสูตรของทุกยอดสต๊อก
- [master-data/location](/th/inventory/master-data/location) — คลังและตำแหน่งจัดเก็บที่ผูกกับทุกยอดสต๊อก
- [master-data/business-unit](/th/inventory/master-data/business-unit) — ขอบเขต tenant/property ที่แยกยอดคงเหลือและ movement
- [system-config/period](/th/inventory/system-config/period) — งวดบัญชี (`tb_inventory_period`, `/api/{bu}/inventory-periods`, `system_admin.inventory_period`) ที่ gate การ post และ lock snapshot
- [system-config/dimension](/th/inventory/system-config/dimension) — มิติทางบัญชีบนบรรทัด stock-in/stock-out (`tb_stock_in_detail_dimension`, `tb_stock_out_detail_dimension`) ตาราง ledger ไม่มีมิติ: JSON `dimension` ถูกลบออกจาก `tb_inventory_transaction`, `tb_inventory_transaction_detail` และ `tb_inventory_transaction_cost_layer` ใน migration `20261117150000_drop_dimension_json`
- [access-control/user-location](/th/inventory/access-control/user-location) — จำกัดว่าผู้ใช้สามารถทำธุรกรรมกับตำแหน่งใดได้บ้าง
- [reporting-audit/activity](/th/inventory/reporting-audit/activity) — log กิจกรรม movement และการเปลี่ยนยอดสำหรับ audit

## 6. แหล่งอ้างอิง

- Concepts: `../carmen/docs/inventory-management/`
- Concepts: `../carmen/docs/Inventory/`
- Frontend: `../carmen-frontend/`
- Backend: `../carmen-turborepo-backend/`
- API contracts: `../carmen-turborepo-backend-bruno/`
- E2E tests: `../carmen-frontend-e2e/`

## 7. หน้าในโมดูลนี้

- [01 — แบบจำลองข้อมูล](/th/inventory/inventory/01-data-model) — เอนทิตี ฟิลด์ ความสัมพันธ์ และ enum (อิงจาก Prisma)
- [02 — กฎทางธุรกิจ](/th/inventory/inventory/02-business-rules) — การตรวจสอบ การคำนวณ การกำหนดสิทธิ์ การ posting และกฎข้ามโมดูล
- [Period End](/th/inventory/inventory/period-end) — หน้าจอเริ่มนับ + ปิดงวด, gate, error และกระบวนการยกยอด
- [Inventory Transaction Log](/th/inventory/inventory/transaction) — หน้าจอ ledger แบบอ่านอย่างเดียวและแบบจำลองข้อมูลของมัน
- [03 — User Flow](/th/inventory/inventory/03-user-flow) — วงจรชีวิตของ movement และงวด พร้อมสารบัญ persona
  - [Store Keeper](/th/inventory/inventory/03-user-flow-store-keeper)
  - [Inventory Controller](/th/inventory/inventory/03-user-flow-inventory-controller)
  - [Finance](/th/inventory/inventory/03-user-flow-finance)
  - [Audit / Config](/th/inventory/inventory/03-user-flow-audit-config)
- [04 — Test Scenarios](/th/inventory/inventory/04-test-scenarios) — ขอบเขต persona, scenario ข้าม persona, การ map E2E
  - [Store Keeper](/th/inventory/inventory/04-test-scenarios-store-keeper)
  - [Inventory Controller](/th/inventory/inventory/04-test-scenarios-inventory-controller)
  - [Finance](/th/inventory/inventory/04-test-scenarios-finance)
  - [Audit / Config](/th/inventory/inventory/04-test-scenarios-audit-config)
