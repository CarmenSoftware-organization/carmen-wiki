---
title: การปรับสต๊อก (Inventory Adjustment) — Test Scenarios — Store Keeper
description: Test cases สำหรับการกรอกเอกสาร Stock-In / Stock-Out — save draft, commit เพื่อ post พร้อม guard วันที่ในงวดและ on-hand
published: true
date: '2026-12-02T07:45:02.000Z'
tags: inventory-adjustment, test-scenarios, store-keeper, carmen-software
editor: markdown
dateCreated: 2026-05-15T13:00:00.000Z
---

# การปรับสต๊อก (Inventory Adjustment) — Test Scenarios — Store Keeper

> **At a Glance**
> **Persona:** Store Keeper &nbsp;·&nbsp; **โมดูล:** [inventory-adjustment](/th/inventory/inventory-adjustment)
> **หมวดหมู่:** Happy Path &nbsp;·&nbsp; Validation &nbsp;·&nbsp; Edge Case
> **Executable coverage:** `tests/731-inventory-adjustment.spec.ts` (TC-IADJ-70xxxx Stock In / 71xxxx Stock Out วงจรเอกสาร) และ `tests/732-inventory-adjustment-stock.spec.ts` (TC-IADJ-80xxxx / 81xxxx ผลสต๊อกและต้นทุน) บน TEST BU ในฐานะ Admin — แคตตาล็อก manual `../carmen-frontend-e2e/docs/test-cases/730-inventory-adjustment.md` (60 เคส; TC-IADJ-03xxxx ฟอร์มใหม่, TC-IADJ-05xxxx items, TC-IADJ-06xxxx commit/void); ดู [04-test-scenarios](/th/inventory/inventory-adjustment/04-test-scenarios) § 5
>
> **เข้าสู่ระบบด้วย:** Admin — `carmensoftware.dev+admin@gmail.com` (ไม่มีบัญชีเฉพาะ — Admin ข้ามการตรวจสิทธิ์) · [บัญชีทดสอบทั้งหมด](/th/inventory/test-accounts)

## 1. Happy Path

| # | Scenario | Pre-condition | ขั้นตอน | Expected |
| - | -------- | -------------- | ------- | -------- |
| SK-HP-01 | Stock-In draft แล้ว commit (BU แบบ Average) | สินค้า `P-1` ที่ `LOC-A` ต้นทุนปัจจุบัน `฿10.00`; `si_date` อยู่ในงวดปัจจุบัน | 1. Add Stock-In 2. Reason (`stock_in`), ตำแหน่ง `LOC-A` 3. เพิ่มบรรทัด `P-1`, `qty = 10`; `cost_per_unit` เติมเริ่มต้นจากค่า `si.cost-from` ของ BU (สมมติว่าได้ `฿10.00` ในที่นี้) เปลี่ยนเป็น `฿12.00` 4. **Save** 5. **Commit** → ยืนยัน | ขั้นที่ 4: `POST /stock-ins` → `draft`, `si_no` ออกเลขจาก `si_date`, ไม่มี ledger rows ขั้นที่ 5: `PATCH /stock-ins/{id}/commit` → `completed`; หนึ่ง `tb_inventory_transaction` (`stock_in`), layer ขาเข้า `in_qty 10 @ ฿12.00`, lot `{LOC-A code}{YYMM}{seq4}`, `average_cost_per_unit` ถูก restamp; on-hand +10 |
| SK-HP-02 | Commit ตรงจากฟอร์มใหม่ | เหมือน SK-HP-01 แต่กด **Commit** โดยไม่ save | Frontend `POST` draft แล้ว commit ด้วย `doc_version` ที่คืนมา; สถานะปลายทางเหมือน SK-HP-01 |
| SK-HP-03 | Stock-Out สำหรับของแตก สินค้า FIFO | BU แบบ FIFO; `P-2` ที่ `LOC-A`: 5 @ `฿10.00` (`lot_seq_no 1`), 3 @ `฿12.00` (`lot_seq_no 2`); `so_date` อยู่ในงวดปัจจุบัน | 1. Add Stock-Out, reason (`stock_out`), `LOC-A` 2. บรรทัด `P-2`, `qty = 6` (ไม่มีคอลัมน์ต้นทุน) 3. Save 4. Commit | `createFifoConsumption` บริโภค 5 จาก lot 1 และ 1 จาก lot 2 — layer ขาออกสองแถวที่ต้นทุนของ lot นั้น ๆ; `tb_stock_out_detail.cost_per_unit`/`total_cost` ถูก stamp ด้วยต้นทุนที่ post แล้ว (฿10.00 × 5 + ฿12.00 × 1 = ฿62.00 รวม); on-hand 8 → 2 |
| SK-HP-04 | เอกสารหลายบรรทัด | สองสินค้าที่ location เดียวกัน | เพิ่มทั้งสองบรรทัด, Save, Commit | หนึ่ง header, สองแถว detail, หนึ่ง `tb_inventory_transaction` ต่อบรรทัดตอน commit |
| SK-HP-05 | ปริมาณเศษส่วน | สินค้าที่มีหน่วยแบบเศษส่วน (กก.) | บรรทัด `qty = 1.5` | ยอมรับ (`qty ≥ 0`, `Decimal(20,5)`) |
| SK-HP-06 | แก้ไข draft | draft จาก SK-HP-01 ก่อนขั้นที่ 5 | เปิด → **Edit** → เปลี่ยน qty → **Save** | `PATCH /stock-ins/{id}/save`; `doc_version` เพิ่มขึ้น; ยังเป็น `draft`; ไม่มี ledger rows |

## 2. Validation / Error

| # | Scenario | Trigger | Error ที่คาดหวัง |
| - | -------- | ------- | ------------------ |
| SK-VAL-01 | ไม่มีตำแหน่ง | Save โดย `location_id` ว่าง | Zod ฝั่ง client block; API โดยตรง → 400 `Location is required for stock in` / `…stock out` |
| SK-VAL-02 | ปริมาณติดลบ | บรรทัด `qty = -1` | Client ปฏิเสธ (`min 0`) API โดยตรงรับได้ในปัจจุบัน — create + commit ตอบ 2xx และ movement post เป็น stock out ที่ไม่มีใครตรวจ (`qty_in 0, qty_out 1` บน stock-movements); ปักหมุด TC-IADJ-800007 (ผู้ใช้ตัดสิน 2026-11-23: การรับ = บั๊ก) |
| SK-VAL-03 | ไม่มีบรรทัดสินค้า | Save โดยไม่มีบรรทัดเลย | Client (`atLeastOneItem`); API โดยตรง → 400 `Stock in detail items are required` |
| SK-VAL-04 | Product id ที่ไม่รู้จัก | API โดยตรงด้วย `product_id` ที่ไม่รู้จัก | Enrichment ปฏิเสธบรรทัด / `PRODUCT_NOT_FOUND` บน endpoint ของ detail |
| SK-VAL-05 | ต้นทุนติดลบบน Stock-In | `cost_per_unit = -1` | Client ปฏิเสธ (`minZero`) API โดยตรงรับได้ในปัจจุบัน — commit เป็น `completed` พร้อมบรรทัดที่ post ที่ต้นทุนติดลบแต่ไม่มีผลต่อสต๊อก; ปักหมุด TC-IADJ-800008 (ผู้ใช้ตัดสิน 2026-11-23: การรับ = บั๊ก) |
| SK-VAL-06 | สต๊อกไม่พอบน Stock-Out | qty ที่ขอ > on-hand ที่ location (วิธีคิดต้นทุนใดก็ตาม) | **Commit** (และ **Save** draft ด้วย) → 400 `Insufficient stock for {product} at {location} on {date}: {x} available, requested {y} (lowest balance from {date} on falls on {day})` (`STOCK_OUT_INSUFFICIENT_STOCK`); ไม่มีอะไร post |
| SK-VAL-07 | Stock-in ลงวันที่ในงวดที่ปิดแล้ว | `si_date` ก่อนงวดเปิดที่เร็วสุด | Client `dateOutsidePeriod`; API โดยตรง → 422 `The stock-in date does not fall inside any open period` ตอน create **และ** ตอน commit |
| SK-VAL-08 | Stock-out ลงวันที่นอกงวดปัจจุบัน | `so_date` ในงวดก่อนหน้า (แม้ยังเปิดอยู่) | 422 `Stock-outs can only be dated inside the current period ({period}: {start} to {end})` ตอน create และ commit; 422 `No inventory period is open…` เมื่อไม่มีงวดเปิดเลย |
| SK-VAL-09 | คำอธิบายว่าง | Save โดย `description` ว่าง | ยอมรับ — optional |
| SK-VAL-10 | Commit สองครั้ง | Commit เอกสารที่ completed แล้ว (API) | 400 `Only a draft Stock In can be committed` |
| SK-VAL-11 | เปลี่ยนสถานะผ่าน save | `PATCH /save` ด้วย `doc_status: "completed"` | 400 `doc_status cannot be changed on save — use the commit or void endpoint` |

## 3. Edge Cases

| # | Scenario | เงื่อนไข | Expected |
| - | -------- | -------- | -------- |
| SK-EDGE-01 | Reason/ทิศทางไม่ตรงกันผ่าน API | create ของ stock-in อ้างอิง reason ประเภท `stock_out` | ไม่ถูกปฏิเสธฝั่ง server (enrichment ตรวจเพียงว่าแถวมีอยู่) |
| SK-EDGE-02 | Location ประเภท Direct-cost ผ่าน API | `location_type = direct` | ไม่ถูกปฏิเสธฝั่ง server; มีเพียง picker ที่กรอง |
| SK-EDGE-03 | ข้อเสนอต้นทุนสำหรับคู่สินค้า/ตำแหน่งใหม่ | ไม่มีข้อมูลต้นทุนก่อนหน้า | ตัวตีราคา `si.cost-from` fallback (`fell_back`) — งวดที่ยังไม่มีรับเข้าเลยใช้ค่าเฉลี่ยเคลื่อนที่สุทธิแทน และเมื่อไม่มีข้อมูลเลยฟิลด์เริ่มที่ 0 และแก้ไขได้ ค่าเสนอไม่ขึ้นกับ qty และถูกดึงใหม่เฉพาะเมื่อสินค้า ตำแหน่ง หรือวันที่เอกสารเปลี่ยน |
| SK-EDGE-04 | `expired_at` บนบรรทัด stock-in | ส่งผ่าน API เท่านั้น | Persist บน `tb_stock_in_detail.expired_at` และคืนโดย `GET /details`; ฟอร์มไม่มีช่องกรอก |
| SK-EDGE-05 | draft ค้างอยู่ตอนปิดงวด | draft ลงวันที่ในงวด | Block **Start Period Close** จนกว่าจะ commit หรือลบ |
| SK-EDGE-06 | Stock movements หลัง commit | เอกสารที่ completed | `GET /stock-ins/{id}/stock-movements` list แต่ละบรรทัดที่ post แล้วพร้อม lot, qty, ต้นทุน และ `transaction_type`; ก่อน commit endpoint เดียวกันคืน preview ที่ยังไม่ post (`is_posted = false`) |
| SK-EDGE-07 | Dimension บังคับขาดที่บรรทัดตอน commit | BU เปิด `dimension.ia.enabled`; บัญชี GL ของบรรทัดระบุ dimension ใดเป็นบังคับและบรรทัดไม่มีค่า (ไม่มี default) | Commit ถูกปฏิเสธ 422 `LINE_DIMENSION_REQUIRED` พร้อมระบุ `sequence_no` / `dimension_code`; FE แสดงชิปแดงที่บรรทัดนั้นและคงเอกสารอยู่ในโหมดแก้ไข กฎขัดกันเองระหว่างบัญชีปฏิเสธด้วย `LINE_DIMENSION_RULE_CONFLICT`; ค่าที่กฎห้ามปฏิเสธด้วย `LINE_DIMENSION_PROHIBITED` |

## 4. แหล่งอ้างอิง

- ภาพรวมหลัก: [04-test-scenarios](/th/inventory/inventory-adjustment/04-test-scenarios)
- User flow: [03-user-flow-store-keeper](/th/inventory/inventory-adjustment/03-user-flow-store-keeper)
- กติกาทางธุรกิจ: [02-business-rules](/th/inventory/inventory-adjustment/02-business-rules) — `ADJ_VAL_001`–`ADJ_VAL_015`, `ADJ_CALC_001`–`ADJ_CALC_009`, `ADJ_POST_001`–`ADJ_POST_003`
- ที่เกี่ยวข้อง: [inventory](/th/inventory/inventory) — ผลกระทบฝั่ง ledger ของทุก commit; [costing](/th/inventory/costing) — การแก้ไขต้นทุน FIFO/Average
