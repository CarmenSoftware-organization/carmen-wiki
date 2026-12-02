---
title: การปรับสต๊อก (Inventory Adjustment) — Test Scenarios
description: Test cases สำหรับวงจรชีวิต draft → commit → void ของการปรับสต๊อก บวก pointer ไปยัง E2E coverage
published: true
date: '2026-11-28T05:17:16.000Z'
tags: inventory-adjustment, test-scenarios, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T13:00:00.000Z
---

# การปรับสต๊อก (Inventory Adjustment) — Test Scenarios

> **At a Glance**
> **โมดูล:** [inventory-adjustment](/th/inventory/inventory-adjustment) &nbsp;·&nbsp; **Persona ที่ครอบคลุม:** Store Keeper, Inventory Controller (หน้าจอเดียวกันที่ไม่แตกต่างกัน); Finance และ Audit/Config ไม่มี surface ที่ตรงกัน — ดูหน้าของแต่ละตัว
> **ข้อเท็จจริงหลักที่กำหนดทุก scenario ด้านล่าง:** การสร้างเขียน `draft`; **Commit** post; **Void** กลับรายการ (UI: เฉพาะ draft; เอกสารที่ post แล้วผ่าน API)
> **Executable coverage (2026-11-28):** spec หลักสองไฟล์บน TEST BU (BU-GR2VYNKQ) ด้วยบัญชี Admin — `tests/731-inventory-adjustment.spec.ts` (TC-IADJ-70xxxx Stock In / 71xxxx Stock Out: เปิดฟอร์ม → draft → view → edit → delete → สร้างใหม่ + Commit พร้อม regression ของ permission-denied และ dimension ต่อบรรทัด) และ `tests/732-inventory-adjustment-stock.spec.ts` (TC-IADJ-80xxxx ผลสต๊อก/ต้นทุนของ Stock-In, 81xxxx ผลสต๊อก/ต้นทุนของ Stock-Out, 82xxxx สิ่งที่การ void ทิ้งไว้) แชร์ helpers `tests/helpers/ia-api.ts` + `tests/helpers/ia-cost.ts`; สต๊อกและเงินถูกยืนยันผ่าน API (on-hand + cost layers จาก inventory-info, stock-movements ของใบ) ด้วยส่วนต่างของค่าที่อ่านสด `tests/92x-period-close-*` ก็สร้างและ commit adjustment เป็น fixture ของสถานการณ์เช่นกัน แคตตาล็อก manual `../carmen-frontend-e2e/docs/test-cases/730-inventory-adjustment.md` (60 เคส, ตรวจซ้ำกับฟอร์มที่ออกแบบใหม่ 2026-09-20 — ครอบคลุม Commit, Void ต้องอยู่ในโหมด Edit, Delete ในโหมด view, filter สถานะ), gap report `docs/test-cases/gaps/730-inventory-adjustment-gap.md` และรายการบั๊ก `docs/superpowers/specs/2026-11-23-e2e-inventory-adjustment-bug-list.md` `tests/031-adjustment-type.spec.ts` ครอบคลุมเฉพาะ master ของ reason code

## 1. ภาพรวม

หน้านี้ฉบับ 2026-07-15 จำกัดขอบเขตอยู่ที่เอกสารที่เป็น completed เสมอพร้อมปุ่ม Edit/Void ที่ตายแล้ว ตั้งแต่ backend แยก create/commit เมื่อ 2026-07-30 และการออกแบบฟอร์มใหม่ในวันเดียวกัน โมดูลมีวงจรชีวิตสามสถานะจริง ดังนั้น scenario ด้านล่างจึงถูก re-base บน `create()` (draft), `update()` (save), `commit()`, `delete()`, `voidStockIn()`/`voidStockOut()`, guard วันที่ในงวด และการตรวจ on-hand ล่วงหน้าของ stock-out Rule ID อ้างอิงถึง [02 — กติกาทางธุรกิจ](/th/inventory/inventory-adjustment/02-business-rules)

## 2. Persona ในขอบเขต

- **Store Keeper**: กรอกเอกสาร Stock-In/Stock-Out, save draft, commit
- **Inventory Controller**: review draft, commit, ลบ/void, อ่านเอกสารที่ completed และ stock movements ของมัน; void เอกสารที่ post แล้วผ่าน API
- **Finance**: ไม่มี surface ที่ตรงกัน — ดู [04 — Test Scenarios — Finance](/th/inventory/inventory-adjustment/04-test-scenarios-finance)
- **Audit / Config**: ไม่มี surface ที่ตรงกัน นอกเหนือจาก master ของ reason code — ดู [04 — Test Scenarios — Audit / Config](/th/inventory/inventory-adjustment/04-test-scenarios-audit-config)

## 3. ไฟล์ Test ตาม Persona

- [Store Keeper scenarios](/th/inventory/inventory-adjustment/04-test-scenarios-store-keeper)
- [Inventory Controller scenarios](/th/inventory/inventory-adjustment/04-test-scenarios-inventory-controller)
- [Finance scenarios](/th/inventory/inventory-adjustment/04-test-scenarios-finance)
- [Audit / Config scenarios](/th/inventory/inventory-adjustment/04-test-scenarios-audit-config)

## 4. Scenario ข้ามขอบเขต

| # | Scenario | Pre-condition | Expected end state |
| - | -------- | -------------- | ------------------- |
| 1 | Save สร้าง draft ไม่ใช่การ post | ฟอร์ม Stock-In/Stock-Out ที่ valid ใด ๆ; กด **Save** | `POST` คืน `doc_status = draft`; ไม่มี `tb_inventory_transaction`; on-hand ไม่เปลี่ยน; หน้าจอคงอยู่ที่ `/{id}?type=…` ในโหมด view โดยมี **Edit** และ **Delete** แสดง |
| 2 | Commit post และ lock | draft; กด **Commit** → ยืนยัน | `PATCH /{id}/commit` → `completed`; หนึ่ง ledger transaction ต่อบรรทัดพร้อม `inventory_transaction_id` ที่ stamp แล้ว; on-hand ขยับ; Edit / Delete / Void ไม่แสดงอีกต่อไป (`isReadOnly`) แต่ **Print** และ **Stock movements** แสดง (`TC-IADJ-060002`, `TC-IADJ-020005`) |
| 3 | Commit จากฟอร์มใหม่ | ฟอร์มที่ยังไม่ save; กด **Commit** | Frontend `POST` draft ก่อน แล้ว `PATCH /{id}/commit` ด้วย `doc_version` ที่คืนมา — เอกสาร completed หนึ่งฉบับ ไม่มี draft กำพร้า |
| 4 | Gate validation ของ Commit | ฟอร์มไม่ valid (ไม่มีตำแหน่ง / reason / บรรทัด); กด **Commit** | แสดง error ของ Zod; confirm dialog ไม่เปิดเลย; ไม่มี request ถูกส่ง (`TC-IADJ-060003`) |
| 5 | Void บน draft (UI) | เปิด draft → **Edit** → **Void** พร้อมเหตุผล | `DELETE /{id}/void` → `voided` + `deleted_at`; ไม่มีอะไรให้กลับรายการ; เอกสารหายจากหน้ารายการ (`TC-IADJ-060001`) |
| 6 | Void บนเอกสารที่ post แล้ว (API) | stock-in ที่ completed; on-hand พอ | `DELETE /{id}/void` → `adjustment_out` กลับรายการต่อบรรทัดที่เอาคืนเท่ากับที่บรรทัดนั้นใส่เข้ามา (ล็อตของตัวเองก่อน; ต้นทุนเฉลี่ย: ที่มูลค่าที่บรรทัดเพิ่มเข้ามา ไม่ใช่ค่าเฉลี่ย); `voided` + soft-delete; หน้ารายการไม่แสดงอีกต่อไป (ผู้ใช้ตัดสิน 2026-11-23: การหายไปนี้เป็นบั๊กที่น่าสงสัย — TC-IADJ-820001/820002) ไม่มี path ใน UI สำหรับกรณีนี้ |
| 7 | กฎการลบ | Draft: action ลบในโหมด view → หายไป Completed: การเรียกเดียวกัน (API เท่านั้น) → 400 `Cannot delete a completed Stock In — inventory has already been adjusted` |
| 8 | ปฏิสัมพันธ์กับ period-end | stock-in ที่เป็น draft ลงวันที่ในงวดปัจจุบัน | **Start Period Close** ถูก block โดย draft ถูก list ใน "Finish these documents first"; การ commit หรือลบมันปลด block |

## 5. การ Map E2E Test

| Spec / แคตตาล็อก | Coverage |
| ---- | -------- |
| `../carmen-frontend-e2e/tests/731-inventory-adjustment.spec.ts` (TC-IADJ-70xxxx / 71xxxx) | วงจรเอกสาร Stock In / Stock Out บน TEST BU ในฐานะ Admin: regression สิทธิ์ route-guard (700001/710001), สร้าง/ดู/แก้/ลบ draft, commit จากฟอร์มพร้อมยืนยันส่วนต่างสต๊อก, การแสดงต้นทุนของ Stock-Out draft |
| `../carmen-frontend-e2e/tests/732-inventory-adjustment-stock.spec.ts` (TC-IADJ-80xxxx / 81xxxx / 82xxxx) | ผลสต๊อกและต้นทุนผ่าน API: commit จากหน้าจอพร้อมยืนยัน on-hand + มูลค่า + stock-movements (800001/810001), guard วันที่ (`STOCK_IN_DATE_OUTSIDE_OPEN_PERIOD` 800002, `STOCK_OUT_DATE_NOT_CURRENT_PERIOD`/`NO_OPEN_PERIOD` 810004), commit ซ้ำ/พร้อมกัน มีและไม่มี `doc_version` (800003/800004/810005), Stock-Out เกิน on-hand และขาดทั้งใบ (`STOCK_OUT_INSUFFICIENT_STOCK` 810002/810003), void คืนจำนวนและมูลค่าทั้งสองทิศทาง (800005/810006), Stock-In void ถูกปฏิเสธเมื่อถูกจ่ายไปบางส่วน (`STOCK_IN_VOID_INSUFFICIENT_STOCK` 800006), เอกสาร completed แก้/ลบไม่ได้ (`*_COMPLETED_NO_UPDATE/NO_DELETE` 810007), การมองเห็นใบที่ void แล้ว (820001/820002), Stock-In แบบ AVG ลงงวดถัดไปที่สร้างล่วงหน้าถูกพักจนยกยอด (800010) |
| `../carmen-frontend-e2e/docs/test-cases/730-inventory-adjustment.md` (แคตตาล็อก, 60) | หน้ารายการ (คอลัมน์, badge `Type`, filter สถานะรวมถึง `In Progress` ที่ไม่เคย match), ฟอร์มใหม่/แก้ไข, การ gate ของ Commit / Void / Delete, เอกสาร completed แบบ read-only ยังไม่ automate; gap report อยู่ที่ `docs/test-cases/gaps/730-inventory-adjustment-gap.md` |
| `../carmen-frontend-e2e/tests/031-adjustment-type.spec.ts` | CRUD master data ของ reason code (`tb_adjustment_type`) เท่านั้น |
| `../carmen-frontend-e2e/tests/900-period-end.spec.ts` + `docs/test-cases/gaps/900-period-end-gap.md` | การ์ดและลิงก์ SI/SO บน review ของ period-end (`TC-PE-320102`), SI/SO ที่เป็น draft เป็นตัว block การเริ่มนับ |

บั๊กที่ปักหมุดด้วย `test.fail()` (รายการบั๊ก: `docs/superpowers/specs/2026-11-23-e2e-inventory-adjustment-bug-list.md`): TC-IADJ-710003 (Stock-Out draft ที่เปิดซ้ำแสดง Cost/Unit 0.00 — Total Cost แสดงค่าประมาณการแล้ว), TC-IADJ-800007 / 800008 / 800009 (รับ qty ติดลบ, ต้นทุนติดลบ และบรรทัด qty 0 ตอน commit Stock-In), TC-IADJ-820001 / 820002 (ใบที่ void แล้วหายไป — void ทำ soft-delete) ข้อสังเกตที่ยังรอการตัดสินจากผู้มีส่วนเกี่ยว: ต้นทุนต่อหน่วยแบบ moving-average ถูกปัดเศษเป็น 2 ตำแหน่งก่อนคูณกับจำนวนที่จ่าย (TC-IADJ-810001, ไม่มี pin — ขึ้นกับสถานะ pool) ยังไม่ automate: เคส UI ของหน้ารายการ (การกรอง เรียงลำดับ แบ่งหน้า), costing แบบ FIFO (TEST BU เป็น average) และ void ในงวดที่ปิดแล้ว FE-4 (TC-IADJ-710004, Total เป็น NaN เมื่อแก้บรรทัด Stock-Out) ไม่ repro อีก — ถอด pin ออกเมื่อ 2026-11-23

## 6. แหล่งอ้างอิง

- ส่วนคู่ขนาน: [03-user-flow](/th/inventory/inventory-adjustment/03-user-flow) — วงจรชีวิตที่ทุก scenario ด้านบนอิงตาม
- ส่วนคู่ขนาน: [02-business-rules](/th/inventory/inventory-adjustment/02-business-rules) — rule ID ที่อ้างอิง
- รายละเอียดตาม persona: [Store Keeper](/th/inventory/inventory-adjustment/04-test-scenarios-store-keeper), [Inventory Controller](/th/inventory/inventory-adjustment/04-test-scenarios-inventory-controller), [Finance](/th/inventory/inventory-adjustment/04-test-scenarios-finance), [Audit / Config](/th/inventory/inventory-adjustment/04-test-scenarios-audit-config)
