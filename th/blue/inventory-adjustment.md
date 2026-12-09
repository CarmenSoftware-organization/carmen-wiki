---
title: การปรับสต๊อก (Inventory Adjustment)
description: การแก้ไข stock-in / stock-out ด้วยมือ นอกเหนือจากการจัดซื้อและการเบิกใช้ — draft, commit เพื่อ post, void เพื่อกลับรายการ; บวก write-off ของ wastage ใกล้หมดอายุ
published: true
date: 2026-12-09T13:00:00.000Z
tags: inventory-adjustment, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T07:48:00.000Z
---

# การปรับสต๊อก (Inventory Adjustment)

> **At a Glance**
> **วัตถุประสงค์ของโมดูล:** การแก้ไขสต๊อกด้วยมือ นอกเหนือจากการจัดซื้อ (GRN) และการเบิกใช้ (Store Requisition) — เอกสารสองสายที่เป็นอิสระต่อกัน คือ Stock-In (`tb_stock_in`) และ Stock-Out (`tb_stock_out`) จัดประเภทโดย master ของ reason code ร่วมกัน (`tb_adjustment_type`) &nbsp;·&nbsp; **กลุ่มผู้ใช้:** ผู้ใช้ใดก็ตามที่มีสิทธิ์ `inventory_management.inventory_adjustment.view` (ไม่มี role อนุมัติแยกต่างหากในโค้ด) &nbsp;·&nbsp; **วงจรชีวิต:** `draft` → **Commit** → `completed` (posted) → **Void** → `voided` &nbsp;·&nbsp; **เอนทิตี/ตารางหลัก:** `tb_stock_in`, `tb_stock_in_detail` (พร้อม `expired_at` และตั้งแต่รอบ 2026-11 มีแถว dimension ต่อบรรทัดใน `tb_stock_in_detail_dimension`), `tb_stock_out`, `tb_stock_out_detail`, `tb_adjustment_type` &nbsp;·&nbsp; **หน้าย่อย:** 14

![การปรับสต๊อก (Inventory Adjustment) screen](/screenshots/inventory-adjustment/index.png)

## 1. ภาพรวม

**Inventory Adjustment** ครอบคลุมเอกสารสองประเภทภายใต้หน้าจอเดียว `/inventory-management/inventory-adjustment` (`?type=stock-in` / `?type=stock-out`, filter ของหน้ารายการ `adj_type`): **Stock-In** (การแก้ไขเพิ่ม — ของพบใหม่ ส่วนเกินจากการนับ) และ **Stock-Out** (การแก้ไขลด — ของเสียหาย หมดอายุ ขาดจากการนับ) ทั้งสองเป็นเอกสารอิสระต่อกัน คือ `tb_stock_in` และ `tb_stock_out` ไม่ใช่ variant ของ entity `tb_inventory_adjustment` ร่วมกันแต่อย่างใด ทั้งคู่มีโครงสร้าง header เหมือนกัน — เลขที่เอกสาร (`si_no` / `so_no`), วันที่, เหตุผล (`adjustment_type_id`, แสดงผลเป็น **Reason**), ตำแหน่ง, คำอธิบาย และบรรทัดสินค้าหนึ่งรายการขึ้นไปพร้อม `qty`, `cost_per_unit`, `total_cost` — และทั้งคู่เชื่อมกับ ledger ของ [inventory](/th/blue/inventory) ผ่าน `inventory_transaction_id` ที่ nullable ซึ่งถูก stamp บนแต่ละบรรทัด**ตอน commit**

**การสร้างไม่ใช่การ post อีกต่อไป** หน้านี้ฉบับ 2026-07-15 บันทึกว่า `create()` เขียน `doc_status = completed` และ post ledger ทันที ทำให้ Edit / Void เข้าไม่ถึง เมื่อ 2026-07-30 backend (`281a16399`, "si and so endpoint create are no longer mean complete must call /commit") เปลี่ยนเรื่องนั้น: ตอนนี้ `POST /stock-ins` / `POST /stock-outs` สร้าง **`draft`**, `PATCH /{id}/save` แก้ไขมัน และ **`PATCH /{id}/commit`** คือ posting event เพียงจุดเดียว — มัน re-validate วันที่เอกสารเทียบกับงวด inventory, ตรวจบรรทัด stock-out กับ on-hand ล่วงหน้า, เรียก `executeAdjustmentIn` / `executeAdjustmentOut` ต่อบรรทัดใน transaction เดียว และ flip header เป็น `completed` ฟอร์มฝั่ง frontend ถูกออกแบบใหม่ในวันเดียวกัน (`198d83c1`) และตอนนี้มี **Save**, **Commit** (พร้อม confirm dialog), **Void**, **Delete** และ **Print**; Save คงอยู่ที่เอกสาร Commit กลับไปหน้ารายการ (`128380f9`)

กฎ read-only ตามสถานะ: `isReadOnly = doc_status ∈ {completed, voided}` เอกสาร `draft` แสดง **Edit** (`isView && !isReadOnly`) และ **Delete**; ในโหมด Edit ยังแสดง **Void** ด้วย (`canVoid = isEdit && !isReadOnly`) เอกสาร `completed` ใน UI ดูได้ + พิมพ์ได้ + ดู stock movements ได้เท่านั้น — endpoint กลับรายการจริง `DELETE /{id}/void` ทำงานกับเอกสารที่ post แล้ว แต่หน้าจอที่ ship ไม่เคยเสนอปุ่มนี้ให้เอกสารเช่นนั้น (เสนอ Void เฉพาะบน draft ซึ่งพฤติกรรมเหมือน delete พร้อมเหตุผล) การลบเอกสารที่ completed ตอบ `Cannot delete a completed Stock In — inventory has already been adjusted` (400)

## 2. บริบททางธุรกิจ

การดำเนินงานโรงแรมต้องการช่องทางแก้ไขสต๊อกที่เปลี่ยนแปลงนอกเหนือจากการซื้อหรือการเบิก: ของเสียหายที่พบในคลัง ของหมดอายุที่ถูก write-off ของที่พบคืนระหว่างตรวจชั้นวาง หรือบรรทัดส่วนเกิน/ขาดที่เหลือจาก [physical-count](/th/blue/physical-count) ที่เสร็จสิ้นแล้ว มีผู้ผลิตอีกสองรายเขียนลงตารางเดียวกัน:

- `PhysicalCountService.submit()` สร้างแถว `tb_stock_in` (ส่วนเกิน) / `tb_stock_out` (ขาด) โดยตรงที่ `doc_status = completed` พร้อม adjustment type `eop_in` / `eop_out` ของ BU — และตั้งแต่โค้ดรอบ 2026-10 มัน**post ไป ledger เอง** (`executeAdjustmentIn/Out` ภายใน transaction ของ submit; ตรวจซ้ำ 2026-10-27 ซึ่งกลับผลสรุปเดิมของ 2026-09-22 ที่ว่า "ไม่ post") แถวเหล่านี้ปรากฏในรายการรวมโดยมีป้าย `eop_in` / `eop_out`
- **POS sale import** สร้าง `tb_stock_out` หนึ่งฉบับต่อ location ด้วย adjustment type `SALE` (seed โดย `pos-sale-adjustment-type.seed-set.ts`) เขียนเป็น draft → post บรรทัดผ่าน `executeAdjustmentOut` → `completed` เชื่อมด้วย `sales_consumption_id` stock-out แบบนี้ void จากที่นี่ไม่ได้: `voidStockOut` ตอบ 409 `STOCK_OUT_VOID_VIA_SALES_CONSUMPTION` ("void it from the Sales Consumption instead" — ดู [Sales Consumption](/th/blue/recipe/sales-consumption))
- `POST /wastage-reporting` ([wastage-reporting](/th/blue/inventory-adjustment/wastage-reporting)) สร้าง `tb_stock_out` หนึ่งฉบับต่อ location สำหรับ lot ใกล้หมดอายุที่เลือก และ commit ในการเรียกเดียวกัน — แถวเหล่านี้**ถูก** post (`executeAdjustmentOut` พร้อม `target_lot_nos`)

master ของ reason code (`tb_adjustment_type`) มี `code`, `name`, `type` (ทิศทาง), `description`, `is_active` และ — ใหม่ใน schema รอบ 2026-10 — `chart_of_accounts_id` ที่ nullable ("contra GL account"; DTO ของ gateway ระบุว่าต้องเป็นบัญชีที่ active และ postable) ไม่มีโค้ด stock-in / stock-out ใด post GL จากมัน และ facade ของ GL subledger รับเฉพาะ source `ap_invoice` / `ap_payment` / `ar_invoice` จึงยังไม่มีการเชื่อมต่อบัญชีในโมดูลนี้: แกน GL ของเดือน 2026-09 (`tb_gl_jv*`, manual journal voucher) ไม่มี hook จากโค้ด stock-in / stock-out ทุก adjustment เป็นการเคลื่อนไหวปริมาณ/มูลค่าสต๊อกล้วน ๆ แต่คอลัมน์นี้ไม่ได้ไร้คนใช้อีกแล้ว: physical-count ตอน submit อ่านมันเพื่อเติม dimension default ที่บังคับให้บรรทัด stock-in / stock-out ชดเชยที่มันสร้าง (7599968f1) และตั้งแต่ backend PR #1102 (`ce1bdd7d0`, 2026-11-20) การ commit IA จะหาบัญชี GL ของแต่ละบรรทัดจาก account mapping ที่ key ด้วย movement `adjustment` + ตำแหน่ง + item group + `adjustment_type_id` เพื่อบังคับกฎ dimension ตามบัญชี (ดู § 3 "Line dimensions")

## 3. แนวคิดสำคัญ

- **เอกสารสองสายคู่ขนาน จัดประเภทร่วมกันหนึ่งตัว** `tb_stock_in` (ขาเข้า) และ `tb_stock_out` (ขาออก) เป็น Prisma model อิสระต่อกันที่มีโครงสร้าง header/detail เหมือนกัน `tb_adjustment_type.type` (`enum_adjustment_type`: `stock_in` | `stock_out` | `eop_in` | `eop_out`) กำหนดว่า reason ตัวไหนใช้กับสายเอกสารไหน — `eop_in`/`eop_out` สงวนไว้สำหรับ engine ปิดงวด และไม่ปรากฏใน reason picker ตัว picker กรองที่ server ให้เหลือเฉพาะแถว active ของทิศทางเอกสาร (`LookupAdjustmentType` ส่ง `serverFilter: "is_active…,type|string:{kind}"`) และค่าที่ใบเก่าบันทึกไว้ยังถูกดึงตาม id แม้ reason นั้นจะถูกปิดใช้งานไปแล้ว; backend ยัง enrich header จากแถว `tb_adjustment_type` ที่อ้างอิงโดยไม่ตรวจซ้ำว่า `type` ตรงกับทิศทางของเอกสาร
- **Dimension ต่อบรรทัด (BU เลือกเปิด, ตั้งแต่รอบ 2026-11)** เมื่อ BU เปิดใช้ — config key `dimension.ia.enabled` บน `tb_business_unit.config` (ตัวแทนของ env `LINE_DIMENSIONS_ENABLED` ตัวเก่าตั้งแต่รอบ 2026-11; ฟอร์มต้องการ licence feature `configuration.dimension` และ dimension ที่ active อย่างน้อยหนึ่งตัวด้วย) — บรรทัด stock-in / stock-out ทุกบรรทัดจะมีแถบชิป dimension ของตัวเองใต้บรรทัด (`DocumentLineDimensionRow`; ท้ายการ์ดเมื่อกล่องแคบ) FE ส่ง `dimensions` ของบรรทัดเฉพาะเมื่อผู้ใช้แก้มันเอง (`dimensions_dirty`) กฎจะ resolve ใหม่เมื่อตำแหน่งหรือเหตุผลของหัวใบเปลี่ยน และฟอร์มตรวจก่อนเปิด confirm dialog ของ Commit ตอน **commit** backend บังคับกฎที่รวมจากบัญชี GL ของแต่ละบรรทัดภายใน transaction ที่ post สต๊อก และการละเมิด (ค่าบังคับขาด ค่าที่ห้ามใช้ หรือกฎขัดกันเองระหว่างบัญชี) จะ rollback การ commit ทั้งใบด้วย 422 ที่ระบุบรรทัดและ dimension ที่ผิด
- **Reason ("Adjustment Type")** ฟิลด์ **Reason** ใน UI คือ foreign key `adjustment_type_id` ที่บันทึกใน [01 — โมเดลข้อมูล](/th/blue/inventory-adjustment/01-data-model) แถว reason ถูกดูแลบน `/config/adjustment-type` ซึ่งอยู่นอกขอบเขตของโมดูลนี้
- **การกรอกต้นทุนต่างกันตามทิศทาง** สำหรับ **Stock-In** ฟิลด์ `cost_per_unit` ให้ผู้ใช้แก้ไขได้ในแต่ละบรรทัด โดยเติมราคาเริ่มต้นตามค่า *Default price for added items* ของ BU (`si.cost-from`, ค่าเริ่มต้น `last_cost`; `GET /api/{bu}/cost/products/{product}/location/{location}/stock-in?at_date=` → `StockInService.getDefaultCost` → `resolveStockInDefaultCost`; `average` คือค่าเฉลี่ยการรับของในงวดบน BU แบบ `average` หรือค่าเฉลี่ยเคลื่อนที่สุทธิของ location บนแบบ `average_per_location`) ฟอร์มเขียนราคาใหม่ก็ต่อเมื่อสินค้า location หรือวันที่เอกสารเปลี่ยน ราคาที่พิมพ์เองจึงอยู่รอดเมื่อแก้ qty; ค่าที่ commit จะกลายเป็นต้นทุนของ cost layer ใหม่ สำหรับ **Stock-Out** ฟอร์มแสดงต้นทุน*ประมาณการ* (read-only, ประมาณจากสต๊อก ณ วันที่เอกสาร; backend ไม่สนใจต้นทุนใด ๆ ที่ client ส่งมา และ `cost_per_unit` ที่ร่างเก็บจริงคงเป็น `0`); ตอน **commit** ledger เลือกต้นทุนจริง (FIFO: layer เก่าสุดก่อน; Average: ค่าเฉลี่ยปัจจุบัน) และ `getPostedCost` เขียน `cost_per_unit` / `total_cost` ที่ post แล้วกลับลงแต่ละบรรทัดของ `tb_stock_out_detail` เอกสาร การพิมพ์ และรายงาน stock-out จึงตรงกับ ledger (ก่อนหน้านี้ทั้งสองคอลัมน์คงเป็น `0`) บนใบร่างที่เปิดกลับมาต้นทุนประมาณการจะแสดงในคอลัมน์ **Total Cost** ของแถว (และ Grand Total ท้ายใบ) ขณะที่ช่อง **Cost/Unit** ยังอ่านได้ `0.00` — บั๊กที่ทราบ FE-5 ถูกตรึงไว้ในชุด e2e (TC-IADJ-710003)
- **วันหมดอายุบนบรรทัด stock-in (API เท่านั้น)** `tb_stock_in_detail.expired_at` (migration `20260731120000_add_inflow_price_expiry`) ถูกรับและ persist โดย `POST /stock-ins`, `PATCH /save` และ endpoint ของ detail (DTO ของ stock-in + swagger ตั้งแต่ 2026-08-03) แต่ฟอร์มที่ ship **ไม่มีช่องกรอกวันหมดอายุ** (`grep expired routes/inventory-management/inventory-adjustment/` → ไม่พบ) และไม่มีอะไรในโมดูลนี้อ่านมัน; `expired_at` ของบรรทัด GRN คือสิ่งที่ป้อน [wastage-reporting](/th/blue/inventory-adjustment/wastage-reporting)
- **ไม่มี UI สำหรับเลือก lot** ทั้งสองหน้าจอไม่มีฟิลด์เลขที่ lot หรือตัวเลือก lot ใด ๆ identity ของ lot ถูกสร้างโดย ledger (`buildLotNo` → `{location_code}{YYMM}{seq4}`) รูปแบบเดียวกับที่ใช้ในทุกโมดูลที่เขียน inventory-transaction
- **ขอบเขตตำแหน่ง** ตัวเลือกตำแหน่ง (`LookupUserLocation`) กรองฝั่ง client ให้เหลือเฉพาะประเภทตำแหน่ง Inventory / Consignment; backend ต้องการเพียง `location_id` (`STOCK_IN_LOCATION_REQUIRED`) และไม่ตรวจซ้ำประเภท
- **วันที่ต้องอยู่ในงวด — ตอนนี้บังคับฝั่ง server แล้ว** ฟอร์มตรวจสอบวันที่เทียบกับช่วงงวดปัจจุบัน (Zod, `ia-form-schema.ts`) และตั้งแต่ 2026-08-31 backend ตรวจซ้ำตอน create **และ** commit: `si_date` ของ stock-in ต้องอยู่ในงวด open/locked (`STOCK_IN_DATE_OUTSIDE_OPEN_PERIOD`, 422), `so_date` ของ stock-out ต้องอยู่ในงวด**ปัจจุบัน** (`STOCK_OUT_DATE_NOT_CURRENT_PERIOD`, 422; `STOCK_OUT_NO_OPEN_PERIOD` ถ้าไม่มีงวดเปิดเลย) `si_no` / `so_no` ออกเลขจากวันที่เอกสาร ไม่ใช่วันที่คลิก โดย `reserveStockDocumentNumbers` ภายใน transaction ที่สร้างเอกสาร ถ้าผู้เรียกไม่ส่งวันที่ create จะตั้งค่าเริ่มต้น**ภายในงวดที่ active** (`defaultDateInPeriod`: วันนี้ถ้าอยู่ในงวด ไม่เช่นนั้นปลายงวดที่ใกล้ที่สุด) และเก็บลง header; commit ปฏิเสธเอกสารที่ไม่มีวันที่ (`STOCK_IN_DATE_REQUIRED` / `STOCK_OUT_DATE_REQUIRED`, 422) นอกจากนี้ฟอร์มบล็อกวันที่หลังวันนี้ (`dateAfterToday`, ฝั่ง front-end เท่านั้น) และวันล่าสุดที่เลือกได้คือวันที่เร็วกว่าระหว่างวันนี้กับสิ้นงวด (`latestIssuableDate`)
- **สต๊อกไม่พอถูกตรวจเทียบกับวันที่ของเอกสาร ทั้งตอน save และ commit** `StockOutService.findStockShortage` รวมจำนวนที่ขอต่อสินค้าและเทียบกับ `InventoryTransactionService.getDrawableQtyAsOf(product, location, so_date, method)` — สต๊อกยกมาของงวดที่ active บวกสิ่งที่เคลื่อนไหวถึงวันนั้น โดยไม่ยอมให้วันใดหลังจากนั้นติดลบ (ของที่รับวันที่ 31 ไม่ครอบคลุมการเบิกลงวันที่ 28 อีกต่อไป; FIFO ถูกจำกัดเฉพาะ lot ที่มีอยู่ ณ วันนั้นด้วย) ถ้าขาดจะคืน `Insufficient stock for {product} at {location} on {date}: {on_hand} available, requested {requested} (lowest balance from {date} on falls on {short_on})` (`STOCK_OUT_INSUFFICIENT_STOCK`, 400) และไม่มีอะไรถูกเขียน การตรวจเดียวกันนี้ทำงานกับทุกการเขียน draft (`assertDraftCovered` หลัง create, save และ detail add/update โดย rollback การ save) draft ที่ save ได้จึงเป็น draft ที่จะ commit ได้ — จนกว่าเอกสารอื่นจะขยับสต๊อก บนฟอร์ม Qty แสดงไอคอน (i) ทันทีที่เกินจำนวนที่ดึงได้ ณ วันที่เอกสาร
- **Optimistic concurrency** `doc_version` เป็นค่าบังคับตอน save และ commit (ตระกูล `COMMON_DOC_VERSION_REQUIRED`); frontend อ่านค่าที่เพิ่มขึ้นใหม่หลัง save เพื่อให้ commit ที่ตามมาไม่ race

## 4. บทบาทและ Persona

โค้ดไม่ได้แยก Store Keeper ออกจาก Inventory Controller สำหรับโมดูลนี้: nav entry gate ด้วยสิทธิ์ระดับ resource `inventory_management.inventory_adjustment.view` (`constant/module-list.ts` — ย้ายออกจาก key ระดับโมดูลใน 75f6ddba ซึ่งแก้ regression FE-6 ที่ route guard เช็ค key ระดับโมดูลแล้วล็อกผู้ใช้ที่ถือ key ย่อยจริง `inventory_management.inventory_adjustment.*` / `stock_in.*` / `stock_out.*`; e2e TC-IADJ-700001 / 710001 ตรึงการแก้นี้ไว้) และไม่มี workflow stage, approval queue หรือการกำหนด `enum_stage_role` ใน `stock-in.service.ts` / `stock-out.service.ts` (gateway มี guard key ละเอียดกว่า — `stockIn.create / update / commit / delete / print / getStockMovements` — แต่ key `inventory_management.stock_in.*` / `.stock_out.*` ใน catalog ของ frontend gate nav entry สองรายการของ Store Operations ไม่ใช่หน้าจอนี้) wiki ยังคงหน้า persona สองหน้าไว้เพื่อความอ่านง่าย:

| Role | ขอบเขตตามจริง |
|------|----------------|
| Store Keeper / ผู้กรอกเอกสาร | เปิด **Add Stock-In** / **Add Stock-Out** เลือก reason + ตำแหน่ง กรอกบรรทัด **Save** เป็น draft แล้ว **Commit** เมื่อพร้อม |
| Inventory Controller | หน้าจอเดียวกัน: review draft (Edit / Delete / Void), commit มัน, อ่านเอกสารที่ completed, **stock movements** ของมัน และผลพิมพ์; void เอกสารที่ post แล้วผ่าน API ถ้าต้องกลับรายการ |

Persona Finance แบบเจาะจง, workbench การตั้งค่าของ System Administrator และ scope อ่านของ Auditor เคยถูกบันทึกไว้สำหรับโมดูลนี้ — ไม่พบ route, component, permission key หรือ backend endpoint ที่ตรงกันเลยสำหรับทั้งสามบทบาท ดู [03 — User Flow — Finance](/th/blue/inventory-adjustment/03-user-flow-finance) และ [03 — User Flow — Audit / Config](/th/blue/inventory-adjustment/03-user-flow-audit-config)

## 5. โมดูลที่เกี่ยวข้อง

**กระแสข้ามโมดูล:**
- [inventory](/th/blue/inventory) — ทุก commit เรียก `InventoryTransactionService` ตัวเดียวกัน (`executeAdjustmentIn` / `executeAdjustmentOut`) กับที่ GRN, SR, write-off ของ wastage และ period-end ใช้
- [inventory/period-end](/th/blue/inventory/period-end) — stock-in / stock-out ที่เป็น `draft` และลงวันที่ในงวด block **Start Period Close**; การ์ด review SI/SO บน `/period-end/review` ลิงก์กลับมาที่นี่
- [physical-count](/th/blue/physical-count) — เมื่อการนับเสร็จสิ้น สร้างแถว `tb_stock_in` / `tb_stock_out` โดยตรงที่สถานะ `completed` พร้อม type `eop_in` / `eop_out` ของ BU **และ post ไป ledger**
- [inventory-adjustment/wastage-reporting](/th/blue/inventory-adjustment/wastage-reporting) — lot ใกล้หมดอายุ; endpoint write-off สร้างและ commit Stock Out หนึ่งฉบับต่อ location
- [costing](/th/blue/costing) — การสร้าง FIFO layer บน Stock-In, การบริโภค FIFO / คำนวณค่าเฉลี่ยถ่วงน้ำหนักใหม่บน Stock-Out

**การกำหนดค่า master:**
- [master-data/adjustment-type](/th/blue/master-data/adjustment-type) — master ของ reason code (`code`, `name`, ทิศทาง, `is_active`) ที่ `adjustment_type_id` อ้างอิง
- [master-data/location](/th/blue/master-data/location) — ตำแหน่งที่ adjustment ขยับยอด

## 6. แหล่งอ้างอิง

- Concepts: `../carmen/docs/inventory-adjustment/` (freeze 2026-04-27; ออกแบบเป็น entity เดียว, GL-posting, อนุมัติตาม threshold — ถูกแทนที่โดยโค้ดแล้ว)
- Frontend: `../carmen-frontend/routes/inventory-management/inventory-adjustment/`
- Backend: `../carmen-turborepo-backend/apps/micro-business/src/inventory/stock-in/`, `.../stock-out/`, `.../inventory-transaction/`; gateway `apps/backend-gateway/src/application/stock-ins/`, `stock-outs/`, `inventory-adjustments/`
- API contracts: `../carmen-turborepo-backend-bruno/collections/carmen-inventory/inventory/stock-in/`, `inventory/stock-out/` (create, update, **commit**, void, remove, by-id, list, print-viewer, `details/`), `inventory/inventory-adjustment/` (รายการรวม, by-id, print)
- E2E tests: spec หลักในชุดหลักสองไฟล์ `tests/731-inventory-adjustment.spec.ts` (TC-IADJ-70xxxx Stock In / 71xxxx Stock Out — เปิดฟอร์ม → draft → view → edit → delete → สร้างใหม่ + Commit บน TEST BU ด้วยบัญชี Admin) และ `tests/732-inventory-adjustment-stock.spec.ts` (TC-IADJ-80xxxx ผลสต๊อก/ต้นทุนของ Stock In, 81xxxx ผลสต๊อก/ต้นทุนของ Stock Out, 82xxxx สิ่งที่การ void ทิ้งไว้) พร้อม helpers ร่วม `tests/helpers/ia-api.ts` + `tests/helpers/ia-cost.ts`; สต๊อกและเงินถูกยืนยันผ่าน API (on-hand และ cost layers จาก inventory-info, stock-movements ของใบ) ด้วยส่วนต่างของค่าที่อ่านสด ไม่ใช่ผ่าน toast บั๊กที่ทราบถูกตรึงด้วย `test.fail()` (รายการบั๊ก: `docs/superpowers/specs/2026-11-23-e2e-inventory-adjustment-bug-list.md`): TC-IADJ-710003 Stock Out draft ที่เปิดซ้ำแสดง Cost/Unit 0.00 (FE-5 — แคบกว่าเดิม: Total Cost แสดงค่าประมาณการแล้ว), TC-IADJ-800007 รับ qty ติดลบของ Stock In, TC-IADJ-800008 รับต้นทุนติดลบ, TC-IADJ-800009 รับบรรทัด qty 0, TC-IADJ-820001/820002 ใบที่ void แล้วหายไป (void ทำ soft-delete; ผู้ใช้ตัดสิน 2026-11-23 ว่าใบที่ void แล้วต้องยังเห็นได้) FE-4 (710004, การแก้ qty ของบรรทัด Stock Out ทำให้ Total เป็น NaN) ไม่ repro อีก — ถอด pin ออกเมื่อ 2026-11-23 แคตตาล็อก manual `../carmen-frontend-e2e/docs/test-cases/730-inventory-adjustment.md` (60 เคส, ตรวจซ้ำกับฟอร์มรอบ 2026-09 — Commit, Void ต้องอยู่ในโหมด Edit, Delete ในโหมด view), gap report `docs/test-cases/gaps/730-inventory-adjustment-gap.md`, user story ที่ generate `docs/user-stories/730-inventory-adjustment.md` (32); `tests/031-adjustment-type.spec.ts` ครอบคลุมเฉพาะ master ของ reason code

## 7. หน้าในโมดูลนี้

- [01 — โมเดลข้อมูล](/th/blue/inventory-adjustment/01-data-model) — เอนทิตี ฟิลด์ ความสัมพันธ์ และ enum (อิงจาก Prisma)
- [01a — โมเดลข้อมูล — ตารางคอมเมนต์](/th/blue/inventory-adjustment/01a-data-model-comments) — ตารางคอมเมนต์ / ไฟล์แนบระดับเอกสารและระดับบรรทัด พร้อมการแยก user/system ผ่าน `enum_comment_type`
- [02 — กติกาทางธุรกิจ](/th/blue/inventory-adjustment/02-business-rules) — การตรวจสอบ การคำนวณ และการ posting
- [03 — User Flow](/th/blue/inventory-adjustment/03-user-flow) — วงจรชีวิตเอกสาร พร้อมสารบัญ persona
  - [Store Keeper](/th/blue/inventory-adjustment/03-user-flow-store-keeper)
  - [Inventory Controller](/th/blue/inventory-adjustment/03-user-flow-inventory-controller)
  - [Finance](/th/blue/inventory-adjustment/03-user-flow-finance)
  - [Audit / Config](/th/blue/inventory-adjustment/03-user-flow-audit-config)
- [04 — Test Scenarios](/th/blue/inventory-adjustment/04-test-scenarios) — ขอบเขต persona, scenario ข้าม persona, การ map E2E
  - [Store Keeper](/th/blue/inventory-adjustment/04-test-scenarios-store-keeper)
  - [Inventory Controller](/th/blue/inventory-adjustment/04-test-scenarios-inventory-controller)
  - [Finance](/th/blue/inventory-adjustment/04-test-scenarios-finance)
  - [Audit / Config](/th/blue/inventory-adjustment/04-test-scenarios-audit-config)
- [Wastage Reporting](/th/blue/inventory-adjustment/wastage-reporting) — รายการ lot ใกล้หมดอายุภายใต้ Store Operations และ API write-off ที่สร้าง Stock Out ที่ commit แล้วหนึ่งฉบับต่อ location
