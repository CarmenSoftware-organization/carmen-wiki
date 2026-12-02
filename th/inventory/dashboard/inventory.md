---
title: แดชบอร์ดคลังสินค้า (Inventory Dashboard)
description: "ถูกลบแล้วเมื่อ 2026-06-27 เก็บไว้เป็นข้อมูลอ้างอิงเชิงประวัติศาสตร์เท่านั้น: ห้องนักบินของฝ่ายปฏิบัติการคลังสินค้า — pipeline สถานะ, ตารางสต๊อกเคลื่อนไหวช้า / เติมสต๊อก / PST กรองตาม location, มูลค่าตาม material group, การแจ้งเตือนของหมดอายุ และกราฟการบริโภคตาม location และหมวด"
published: true
date: '2026-12-02T13:45:50.000Z'
tags: dashboard, inventory, kpi, carmen-software
editor: markdown
dateCreated: 2026-05-16T15:00:00.000Z
---

# แดชบอร์ดคลังสินค้า (Inventory Dashboard)

> **At a Glance**
> **Route:** ไม่มี — `/dashboard/inventory` ไม่เคยมีอยู่จริงในฐานะ route &nbsp;·&nbsp; **สถานะ:** **ถูกลบแล้วเมื่อ 2026-06-27** — เก็บไว้เป็นข้อมูลอ้างอิงเชิงประวัติศาสตร์เท่านั้น component นี้ถูกลบทิ้งในฐานะ dead code และไม่เคยอยู่หลัง router entry ใดๆ

## สถานะการ implement (ตรวจสอบเมื่อ 2026-07-16)

หน้านี้ document `dashboard-inventory.tsx` (เดิมคือ `routes/dashboard/_components/dashboard-inventory.tsx`) และ fixture `mock/inventory.ts` ของมัน `/dashboard/inventory` ไม่เคยมีอยู่ใน `routes/router.tsx` — sidebar entry ของ Dashboard resolve ไปยัง component เดียวเท่านั้นเสมอมา คือหน้า [dashboard/widget-workspace](/th/inventory/dashboard/widget-workspace) ในปัจจุบัน ไฟล์ demo นี้ถูกลบพร้อมไฟล์พี่น้องอีก 7 ไฟล์ใน commit `03891e3d` ("refactor(dashboard): convert to idiomatic structure, drop dead demo code", `carmen-frontend`, 2026-06-27) ซึ่ง commit message ระบุว่ามันและ mock fixture ของมัน "no importers anywhere" เนื้อหาด้านล่างทั้งหมดอธิบายหน้าจอ demo ที่ถูกลบและไม่เคยมี route จริงนี้ — เก็บไว้เป็นข้อมูลอ้างอิงเชิงประวัติศาสตร์เท่านั้น ถือว่าทุกข้อความ "ยังเป็น mock data ในปัจจุบัน", "เมื่อ live" และการอ้าง route ในส่วนที่เหลือของหน้านี้เป็นโมฆะ — จะไม่มีวัน live ภายใต้หน้านี้

> **ตัวที่ใช้งานจริง (2026-12-01)** การ์ด Status Pipeline ของ demo ตอนนี้มีเป็น dataset ที่ผู้ใช้ปักบน [dashboard/widget-workspace](/th/inventory/dashboard/widget-workspace) ได้ (§ 1.8): Stock-Take Not Complete → `inventory.physical-count-incomplete-locations`, Stock-Take Complete → `inventory.physical-count-completed-locations`, Uncommitted Docs → `inventory.uncommitted-docs` (+ `-by-type`), Inventory Value → `inventory.value-total` (+ `inventory.value-by-category` สำหรับกราฟตามกลุ่มวัตถุดิบ), Consumption by Category → `inventory.consumption-by-category`, callout SR → ใกล้ที่สุดคือ `document.sr-awaiting-issue` (SR ที่รอจ่ายของ ไม่ใช่รอรับ) ตัวนับการตรวจนับทั้งสองใช้กฎเดียวกัน — คลังที่ active ไม่ใช่ `direct` และ `physical_count_type = yes` โดยดูที่งวดสินค้าคงคลังปัจจุบัน — ดังนั้น **นับเสร็จ + ยังไม่เสร็จ = จำนวนคลังในการตรวจนับ**

![แดชบอร์ดคลังสินค้า (Inventory Dashboard) screen](/screenshots/dashboard/inventory.png)

## 1. คืออะไรและสำหรับใคร

บอร์ดประจำวันของ Inventory Controller ตอบคำถาม *"สต๊อกล็อคที่ไหน, อะไรไม่เคลื่อนไหว, อะไรต้องสั่งเติม, และการบริโภคไหลที่ไหน?"*

**Layout:** pipeline สถานะ 5 ขั้น (ด้านบน) → คอลัมน์ซ้ายซ้อน 3 ตารางที่กรองตาม location (Slow-Moving / Replenishment / PST) → กริดขวาสำหรับ analytics (มูลค่าตาม Material Group / สินค้าหมดอายุ / การบริโภคตาม Location / การบริโภคตามหมวด)

2 ตารางเปิด Location tab picker (`Main Store`, `Bar`, `Restaurant` ฯลฯ — ดู `INVENTORY_LOCATIONS`) ให้ widget เดียวกัน retarget โดยไม่ navigate

**กลุ่มผู้ใช้**

- **Inventory Controller** — หลัก เฝ้าดู Slow-Moving / Dead Stock, Replenishment และ PST Status
- **Store Manager** — ใช้ Location tab picker สำหรับ scope ทุกตาราง; ใช้ "CREATE PR" ใน Replenishment
- **Finance Controller** — เฝ้าดู Inventory Value by Material Group เป็น exposure ทางการเงินของ on-hand
- **Compliance / QA** — เฝ้าดู Expired Items Alert

## 2. Tile และการ Drill-down

| Tile | แสดงอะไร | Drill-down (เมื่อ live) |
|---|---|---|
| **Pipeline สถานะ** | 5 การ์ด: Stock-Take Not Complete (จำนวน Loc) / Stock-Take Complete (จำนวน Loc) / Uncommitted Docs เดือนปัจจุบัน (จำนวน Doc) / Expiring Items เดือนปัจจุบัน (จำนวน Item) / มูลค่า Inventory (เดือนปัจจุบัน) | → [physical-count](/th/inventory/physical-count) / [inventory](/th/inventory/inventory) |
| **Slow-Moving / Dead Stock** | Item, SKU, Location, Days No Movement, Est. Value (พร้อม Location tab) | → [inventory](/th/inventory/inventory) item detail |
| **การเติมสต๊อก (ต่ำกว่า Par)** | Item, SKU, Location, On Hand, Par, Max, Order Qty + ปุ่ม "CREATE PR" 2 ปุ่ม (Location tab) | → [purchase-request](/th/inventory/purchase-request) ใหม่ที่ pre-fill items |
| **สถานะ Physical Stock Take** | Location, Dept, Last Count Date, badge สถานะ PST (`Completed` / `Awaiting Approval` / `In Progress`), SVF Name | → [physical-count](/th/inventory/physical-count) |
| **มูลค่า Inventory ตาม Material Group** | Donut + bar + legend: Food / Beverage / Supplies พร้อม % + `$K` | — |
| **การแจ้งเตือนสินค้าหมดอายุ** | Item (XCircle), Expiry Date | → [inventory](/th/inventory/inventory) lot/expiry |
| **การบริโภครวมตาม Location** | bar แนวนอนพร้อมจำนวนเดือนปัจจุบัน vs YTD | — |
| **การบริโภครวมตามหมวด** | bar แนวนอน + callout SR Awaiting Receipt ที่ list SR# พร้อมลิงก์ "Details" | → [store-requisition](/th/inventory/store-requisition) สำหรับแถว SR# |

ตาราง Replenishment แสดง **ปุ่ม "CREATE PR" 2 ปุ่ม** ข้างกันด้วยสไตล์ต่างกัน — น่าจะเป็น placeholder สำหรับ template PR 2 แบบ (เช่น normal vs urgent) **(Inferred — ต้องยืนยันกับ UI จริง)**

## 3. คำถามที่พบบ่อย

| คำถาม | คำตอบ |
|---|---|
| ทำไม Location tab ไม่ filter ทุกตารางพร้อมกัน? | แต่ละตารางถือ Location state ของตัวเอง tab picker retarget เฉพาะ widget นั้น |
| เกณฑ์ของ "Slow-Moving" คืออะไร? | เกณฑ์ที่ปรับได้เทียบกับวันที่เคลื่อนไหวล่าสุด — ปัจจุบันเป็น mock; ยังไม่มี config กลาง |
| "Order Qty" ใน Replenishment คำนวณอย่างไร? | `max_level - on_hand` (หรือตามนโยบาย [store-requisition/stock-replenishment](/th/inventory/store-requisition/stock-replenishment)) |
| "CREATE PR" สร้าง PR จริงหรือไม่? | **Inferred — ต้องยืนยันกับ UI จริง** Mock ไม่มี handler wire จริงควร pre-fill [purchase-request](/th/inventory/purchase-request) ใหม่ด้วย line items |
| มูลค่า Inventory คำนวณอย่างไร? | `on_hand × unit_cost` จัดกลุ่มตาม root ของ [product/category](/th/inventory/product/category); `unit_cost` มาจาก [costing](/th/inventory/costing) |
| อะไรกระตุ้นการแจ้งเตือนสินค้าหมดอายุ? | ตาราง lot ของ [inventory](/th/inventory/inventory) ที่ `expiry_date ≤ CURRENT_DATE + N_days` (N ปรับได้) |

## 4. การแก้ปัญหา

| อาการ | สาเหตุ | การดำเนินการ |
|---|---|---|
| สลับ Location tab แสดง row เดิม | Mock fixture ไม่ได้ partition ตาม location | live query กรอง `location_id` |
| คลิก "CREATE PR" ไม่มีอะไรเกิดขึ้น | ยังไม่ wire handler ในบิลด์ปัจจุบัน | (Inferred — ต้องยืนยันกับ UI จริง) |
| badge PST Status หายไปสำหรับ count ที่มีจริง | mock มี row จำกัด; ข้อมูลจริงใช้ count ล่าสุดต่อ location | ตรวจสอบกับ header record ของ [physical-count](/th/inventory/physical-count) |
| รายการ Expired Items ว่างทั้งที่มีของหมดอายุ | Mock fixture seed row น้อย | live query อ่านตาราง lot ของ [inventory](/th/inventory/inventory) พร้อม filter expiry |
| Inventory Value chart แสดง `$K` ไม่ใช่ `฿K` | Mock fixture currency quirk | production localise ไปยังสกุลเงินฐานของ BU |

---

## 5. แหล่งข้อมูล (Dev)

- **Pipeline สถานะ** — จำนวนจาก [physical-count](/th/inventory/physical-count) (location ที่ยังไม่ commit สำหรับงวด), aggregate ของ [inventory](/th/inventory/inventory) (uncommitted docs เดือนนี้), ตาราง lot ของ [inventory](/th/inventory/inventory) (ใกล้หมดอายุภายในเดือน), rollup มูลค่า inventory
- **Slow-Moving / Dead Stock** — ยอด item-location ของ [inventory](/th/inventory/inventory) join กับวันที่เคลื่อนไหวล่าสุด; เกณฑ์ปรับได้
- **Replenishment** — item ที่ `on_hand < par_level`; order qty = `max_level - on_hand` (หรือตาม [store-requisition/stock-replenishment](/th/inventory/store-requisition/stock-replenishment))
- **PST Status** — header record ของ [physical-count](/th/inventory/physical-count), count ล่าสุดต่อ location; workflow stage project ไปยัง 3 ชนิด badge
- **มูลค่า Inventory ตาม Material Group** — sum `on_hand × unit_cost` จัดกลุ่มตาม root ของ [product/category](/th/inventory/product/category)
- **การแจ้งเตือนสินค้าหมดอายุ** — lot ของ [inventory](/th/inventory/inventory) ที่ `expiry_date ≤ CURRENT_DATE + N_days`
- **การบริโภคตาม Location / หมวด** — sum การเคลื่อนไหวออกที่ commit ของ [inventory](/th/inventory/inventory) (SR-issued, wastage, recipe) จัดกลุ่มตาม location / หมวด
- **SR Awaiting Receipt** — [store-requisition](/th/inventory/store-requisition) ที่ `status = "issued"` AND location ปลายทางยังไม่ commit รับ

## 6. จังหวะการ Refresh

mock แบบ static ในปัจจุบัน เมื่อ wire แล้ว: Pipeline สถานะ และ rollup มูลค่า → `CACHE_NORMAL` (5-min) Replenishment และ PST Status → `CACHE_DYNAMIC` (1-min ผู้ปฏิบัติงาน act แบบ real-time) กราฟการบริโภค → `CACHE_NORMAL` (aggregate ข้ามเดือน / YTD)

## 7. โมดูลที่เกี่ยวข้อง

- [inventory](/th/inventory/inventory) — ยอดและการเคลื่อนไหว transactional เบื้องหลังทุก tile
- [inventory-adjustment](/th/inventory/inventory-adjustment) — การ post variance หลัง PST
- [physical-count](/th/inventory/physical-count), [spot-check](/th/inventory/spot-check) — การ count operation ที่ขับ PST Status
- [store-requisition](/th/inventory/store-requisition) — การออกของที่ป้อน Consumption + SR Awaiting Receipt
- [purchase-request](/th/inventory/purchase-request) — เป้าหมายของปุ่ม "CREATE PR" replenishment
- [costing](/th/inventory/costing) — แหล่ง `unit_cost` สำหรับ donut มูลค่า inventory

## 8. แหล่งข้อมูลอ้างอิง

- **Page shell / composition (ถูกลบเมื่อ 2026-06-27):** `routes/dashboard/_components/dashboard-inventory.tsx` ใน `../carmen-frontend`
- **Mock data (ถูกลบเมื่อ 2026-06-27):** `routes/dashboard/mock/inventory.ts` ใน `../carmen-frontend` (รวม `INVENTORY_LOCATIONS`)
- **Commit ที่ลบ:** `03891e3d` — "refactor(dashboard): convert to idiomatic structure, drop dead demo code"
- **i18n key ที่ยังอยู่แต่ไม่ถูกใช้:** `messages/en.json` → `dashboard.inventory.title` = "Inventory Dashboard"
