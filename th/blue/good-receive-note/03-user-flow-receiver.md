---
title: ใบรับสินค้า (Goods Receive Note) — User Flow — Receiver
description: Flow ของ Receiver ในโมดูล good-receive-note — การรับที่ dock การสร้าง GRN save draft, save (validate + ออกเลข; BU แบบ AVG โพสต์สต๊อก), commit (โพสต์สต๊อกและเลื่อน PO)
published: true
date: 2026-12-15T12:00:00.000Z
dateCreated: 2026-05-15T11:00:00.000Z
tags: good-receive-note, user-flow, receiver, inventory, carmen-software
editor: markdown
---

# ใบรับสินค้า (Goods Receive Note) — User Flow — Receiver

> **At a Glance**
> **Persona:** Receiver (Store Keeper / Receiving Clerk + Store / Inventory Manager) &nbsp;·&nbsp; **โมดูล:** [good-receive-note](/th/blue/good-receive-note) &nbsp;·&nbsp; **ขั้น workflow:** `(none) → draft` (สร้างจาก PO wizard หรือด้วยมือ) &nbsp;·&nbsp; `draft → draft` (save draft ไม่ validate) &nbsp;·&nbsp; `draft → saved` (validate + ออก `grn_no`; **BU แบบ average โพสต์สต๊อกที่นี่**) &nbsp;·&nbsp; `saved → committed` — **เหตุการณ์โพสต์** (สต๊อกถ้ายังไม่ + เลื่อน `received_qty` ของ PO) &nbsp;·&nbsp; `draft / saved → voided` &nbsp;·&nbsp; **สิทธิ์สำคัญ:** `procurement.goods_received_note.create` / `.update` / `.commit` / `.delete` (`constant/permissions.ts:84-89`); gateway guard `goodReceivedNote.create|update|commit|delete|reject|approve`
> **persona นี้ทำอะไร:** บันทึกการรับที่ dock กรอกปริมาณที่รับ / FOC ราคาที่รับ และ expiry ต่อบรรทัด save แล้ว commit — ซึ่งโพสต์สต๊อก (BU แบบ FIFO) และเลื่อน PO
> **ตรวจสอบซ้ำ 2026-11-28:** การโพสต์อยู่ที่ commit ยกเว้น BU แบบ average (`average`, `average_per_location`) ที่โพสต์สต๊อกตอน save — ทั้งสองไม่เปลี่ยนตั้งแต่ 2026-09-22 ใหม่ตั้งแต่ 2026-10-27: GRN สถานะ `saved` แก้ไขได้ (ไม่ใช่ผู้ขาย/วันที่ และไม่ใช่บรรทัดที่ถูก stock-lock), GRN ที่ committed แก้ได้เฉพาะฟิลด์ส่วนหัวของใบกำกับ (AP invoice อัตโนมัติที่ยังไม่จ่ายจะถูกออกใหม่แทนการบล็อก) และบรรทัด FOC ล้วนโพสต์แล้ว บรรทัดรับมี **Inc VAT** (`is_tax_included` — ราคาที่กรอกเป็นราคารวม VAT และภาษีถูกแยกออก; `is_tax_adjustment` ให้ผู้ใช้พิมพ์ภาษีเอง) การ commit GRN `ap` บน BU ที่เปิด `gl_setting.ap_auto_from_grn` ตามด้วยขั้น post-to-AP แยกต่างหากที่ออกและโพสต์ AP invoice ของมัน (`GRN_POST_014`; ตั้งแต่ 2026-12-07 ถ้าล้มจะไม่กระทบ commit และแสดงแถบ Retry) และหน้ารายละเอียดมีแท็บ Journal Voucher ที่แสดง JV ที่ผูกอยู่และสินค้าที่ไม่มีบัญชี inventory UI เตือน (ไม่บล็อก) ก่อน Save / Commit เมื่อ `grn_date` ยังอยู่ในอนาคต ยังไม่มีในโค้ด: `accepted_qty`, batch commit, auto-commit, segregation of duties; handoff Finance/AP มีเฉพาะในรูปโมดูล AP ใน backend (ดูหน้า Finance)
>
> **เข้าสู่ระบบด้วย:** Purchase — `carmensoftware.dev+purchase@gmail.com` · [บัญชีทดสอบทั้งหมด](/th/blue/test-accounts)

## 1. บทบาทในโมดูลนี้

Persona **Receiver** ครอบคลุม **Store Keeper / Receiving Clerk** ที่ dock และ **Store Manager / Inventory Manager** ที่กำกับดูแลการรับ Store Keeper เป็นเจ้าของ draft ที่แก้ไขได้ — สร้าง GRN กับ PO ต้นทาง (หนึ่งใบหรือมากกว่า หรือด้วยมือสำหรับการรับแบบ ad-hoc) นับการส่งของจริงเทียบกับ PO และใบส่งของจาก vendor บันทึก `received_qty` และ `foc_qty` ต่อเหตุการณ์รับ ราคาต่อหน่วยที่รับจริง (`received_price` — บังคับเมื่อใดก็ตามที่ `received_qty > 0`; ติ๊ก **Inc VAT** เมื่อราคาเป็นราคารวม VAT และ server แยกภาษีออกให้ หรือพิมพ์ภาษีเองด้วย `is_tax_adjustment`) และ `expired_at` ของ lot แนบใบส่งสินค้า และเลือกที่จะ **save draft** (เก็บตามที่เป็น ไม่ validate — `use-grn-form-actions.ts:425-440`) หรือ **save** เอกสาร (`draft → saved`) save รัน checklist ของ server — เพดาน deviation ต่อสินค้าบนปริมาณและราคาเทียบบรรทัด PO (ราคา Inc-VAT และ Ex-VAT ถูกแปลงเป็นก่อน VAT ก่อนเปรียบเทียบ) และเพดานที่ส่วนลดและภาษีต้องไม่เกินมูลค่าบรรทัด — และใช้เลข running จริง **บน business unit แบบ average save ยังโพสต์การเคลื่อนไหวสต๊อกด้วย** (`GoodReceivedNoteLogic.save()` → `postGrnLedger(…, atSave = true)`, `logic.ts:104-149`) เพื่อให้ average ของสินค้าขยับทันที; บน BU แบบ FIFO ไม่โพสต์ **commit** ของ Inventory Manager (`saved → committed`, `PATCH …/commit`; `POST …/approve` เป็นจุดเข้าเทียบเท่า) คือ **เหตุการณ์โพสต์**: `postReceipt()` เขียน ledger ถ้ายังไม่มี และเลื่อน junction row ของ PO, `tb_purchase_order_detail.received_qty` และ `po_status` (`logic.ts`); เมื่อเปิด `gl_setting.ap_auto_from_grn` และ GRN เป็น `post_type = ap` ขั้น post-to-AP แยกต่างหากทันทีหลัง commit ยังออกและโพสต์ AP invoice แบบ `grn_auto` (`GRN_POST_014`) — ถ้า inventory-account mapping หาย (หรืองวดปิด) การ commit ยังสำเร็จ GRN เป็น `committed` คำตอบแนบ `ap_post.failed` และแสดงแถบ Retry (ก่อน 2026-12-07 commit ถูกปฏิเสธและ GRN ค้างที่ `saved`) draft สามารถ commit ได้ในคลิกเดียว — UI ไล่เรียก `PATCH → /save → /commit` (`use-grn-form-actions.ts:550-565`) `voided` เข้าได้จาก `draft` หรือ `saved` ผ่าน **Void** (`DELETE …/void`) หรือ **Reject** (`POST …/reject`); ตอนนี้ server ปฏิเสธการ void GRN ที่ `committed` (`GRN_COMMITTED_NOT_VOIDABLE`) และบน BU แบบ average จะถอนการเคลื่อนไหวที่โพสต์ตอน save ออก เว้นแต่ lot ที่รับถูกเบิกไปแล้ว (`GRN_RECEIPT_ALREADY_CONSUMED`)

**ไม่มีในโค้ด (ตรวจซ้ำ 2026-09-22):** `accepted_qty` หรือสถานะการตรวจคุณภาพต่อบรรทัด (การขาดถูกบันทึกด้วยการกรอก `received_qty` ที่ต่ำกว่า); ฟิลด์หมายเลข lot แบบกรอกเอง (lot ถูกสร้างตอนโพสต์เป็น `<location_code><YYMM><run>`); batch commit หรือ scheduled auto-commit sweep; การตรวจ segregation-of-duties ระหว่างผู้ซื้อของ PO กับผู้รับ; over-receipt tolerance ระดับ tenant (เพดานคือ `tb_product.qty_deviation_limit` / `price_deviation_limit`)

### ตำแหน่ง Workflow (Receiver highlighted)

```mermaid
graph LR
    createPO["สร้าง GRN จาก PO wizard"]:::current --> draft(("draft")):::current
    createManual["สร้าง GRN manual"]:::current --> draft
    draft -->|"Save draft (ไม่ validate)"| draft
    draft -->|"Save: validate + ออกเลข<br/>(BU แบบ AVG: โพสต์สต๊อก)"| saved(("saved")):::current
    draft -->|"Void / Reject / Delete"| voided(("voided"))
    saved -->|"Commit / Approve<br/>(โพสต์สต๊อกถ้ายังไม่ + เลื่อน PO)"| committed(("committed")):::current
    saved -->|"Void / Reject<br/>(ถอนการเคลื่อนไหว AVG)"| voided
    classDef current fill:#1a56db,color:#fff,stroke:#1a56db;
```

### ตารางสิทธิ์ — Status × Action (Receiver)

Persona Receiver ครอบคลุมสอง sub-role เชิงหน้าที่: **Store Keeper / Receiving Clerk** (สร้างและแก้ draft) และ **Inventory Manager / Store Manager** (commit) ในโค้ดไม่มีการแยก role — แต่ละ action ถูก gate ด้วย permission key เดียว และ `PATCH …/save` กับ `PATCH …/commit` ใช้ guard เดียวกัน (`goodReceivedNote.commit`, `good-received-notes.controller.ts:1375,1632`) ดังนั้นใครที่ save ได้ก็ commit ได้ด้วย

| Action | draft | saved | committed | voided | Permission key |
|---|---|---|---|---|---|
| สร้าง GRN (จาก PO wizard / manual) | ✅ → สร้าง `draft` | ❌ | ❌ | ❌ | `…create` |
| แก้ header / บรรทัด / extra cost (`PATCH …/:id`) | ✅ | ✅ ยกเว้นผู้ขาย `grn_date` และบรรทัดที่ถูก stock-lock (`GRN_VAL_021`–`023`); BU แบบ average โพสต์ใหม่เฉพาะบรรทัดที่เปลี่ยน | ⚠️ เฉพาะฟิลด์ส่วนหัวของใบกำกับ (`GRN_VAL_024`); ไม่มีเลยเมื่อ AP invoice ดึงไปแล้ว | ❌ (`GRN_VOIDED_NOT_EDITABLE`) | `…update` |
| Save draft (ไม่ validate) | ✅ | ❌ | ❌ | ❌ | `…update` |
| Save (`draft → saved`; BU แบบ AVG โพสต์สต๊อก) | ✅ | ❌ (`GRN_ONLY_DRAFT_SAVABLE`) | ❌ | ❌ | `…commit` |
| Commit / Approve (`saved → committed` โพสต์ + เลื่อน PO) | ✅ ผ่านลูกโซ่ UI `PATCH → /save → /commit` | ✅ | ❌ (`GRN_ONLY_SAVED_COMMITTABLE`) | ❌ | `…commit` (`goodReceivedNote.approve` สำหรับ `/approve`) |
| Void (`DELETE …/void`) | ✅ | ✅ (ถอนการเคลื่อนไหว AVG; 409 ถ้าถูกใช้แล้ว) | ❌ (`GRN_COMMITTED_NOT_VOIDABLE`) | ❌ (`GRN_ALREADY_VOIDED`) | `…delete` |
| Reject (`POST …/reject` แจ้งเตือนผู้สร้าง) | ✅ | ✅ | ❌ | ❌ | `goodReceivedNote.reject` |
| Delete (soft) | ✅ (โหมดแก้ไข) | ❌ (`GRN_ONLY_DRAFT_DELETABLE`; ปุ่มถูกซ่อน) | ❌ | ❌ | `…delete` |
| แนบใบส่งสินค้า / comment | ✅ | ✅ | ✅ | ✅ | endpoint comment |
| View, export, print, แท็บ Stock Movement | ✅ | ✅ (แท็บ Stock Movement แสดงเฉพาะ BU แบบ average) | ✅ (แท็บ Stock Movement แสดง) | ✅ | `…view` |

> ℹ️ **guard ของ Void ตอนนี้อยู่ฝั่ง server แล้ว** `voidGrnById()` (`good-received-note.service.ts:2330-2362`) ปฏิเสธ GRN ที่ `committed` และ `voided` และปฏิเสธการ void/reject ขณะที่ credit note ที่ยังใช้งานอ้างถึงบรรทัดของ GRN; UI ยังซ่อน Void / Commit เพิ่มเติมเมื่อ committed แล้ว (`grn-footer-action.tsx:28`) เนื่องจาก PO ถูกเลื่อนเฉพาะตอน commit การ void GRN ที่ `saved` จึงไม่มีวันทิ้งปริมาณ PO ค้างไว้ ดู `GRN_POST_010`

## 2. Entry Point และ Flow หลัก

**Entry point:** สองเส้นทางที่เทียบเท่าสู่การสร้าง draft:

- **list GRN → New → From Purchase Order** — เปิด wizard **3 ขั้น** ที่ `/procurement/goods-receive-note/from-po` (`from-po-content.tsx`; เปลี่ยน 2026-12, FE #792): **(1) เลือกผู้จำหน่าย** — ผู้ขายหนึ่งรายที่มี PO ที่รับได้ (`GET …/purchase-orders/grn/vendors`); ปุ่ม **ข้าม กรอกเอง** ตรงนี้เปิดฟอร์มเปล่าที่ใส่แค่ผู้ขาย (ไม่มีบรรทัด สกุลเงินไม่ถูกล็อก) **(2) เลือกใบสั่งซื้อ** — ติ๊กทั้งใบ PO ที่ `approved` / `sent_or_print` / `partial` ค้นด้วยเลขที่ PO ได้; รายการมี PO ของผู้ขาย **ครบทุกใบ** ดึงทีละ 100 ใบต่อหน้า (FE `b97d51e6`) PO สีจาง ("ใบสั่งซื้อนี้ยังรับสินค้าไม่ได้") คือ `can_use: false`: ตั้งแต่ BE `747e3448c` หมายถึงไม่มีบรรทัดใดของ PO ที่มี location บันทึกไว้และยังไม่ถูกลบ — สิทธิ์ location ของผู้ใช้เองไม่ทำให้อะไรจางอีกแล้ว (`grn-po-usable.ts`) **(3) รายการรับ** — บรรทัดจัดกลุ่มตามสินค้าและหน่วยสั่งซื้อ; กรอก **รับ** และ **FOC** ต่อคลังที่ใช้ได้ (กรอก 0 และทศนิยมได้ ค่าตั้งต้นคือ `remain_qty` ของคลัง); **เพิ่ม PO** ดึงบรรทัดของ PO อื่นที่ยังค้างรับ ที่เป็นสินค้า หน่วย และสกุลเงินเดียวกันเข้ามา; จะ **สแกนด้วย AI** ใบส่งของก็ได้ (ข้อถัดไป) การออกจากขั้น 2 ด้วย PO ต่างสกุลเงินถูกปฏิเสธ **ยืนยัน** เก็บแถวที่มีจำนวนลง `sessionStorage` (`grn-wizard-data`) แล้ว navigate ไป `/procurement/goods-receive-note/new?doc_type=purchase_order` ที่บรรทัดถูกเติมล่วงหน้าด้วย `order_qty`, `order_price` และ `received_qty` / `foc_qty` ที่ยืนยันแล้ว รายละเอียด: [ภาพรวมโมดูล](/th/blue/good-receive-note) §1.1
- **สแกนใบส่งของด้วย AI (ขั้น 3, ไม่บังคับ; licence `ai.grn_ocr`)** — **สแกนด้วย AI** เปิด *สแกนใบส่งของ*: ลากหรือเลือกไฟล์ JPG / PNG / HEIC / PDF (≤ 10 MB, PDF ≤ 10 หน้า; รูป HEIC / HEIF จาก iPhone ถูก gateway แปลงเป็น JPG ตั้งแต่ 2026-12-15, `GRN_VAL_030`) แล้วกด **สแกน** จำนวนที่ AI อ่านได้ถูกเทลงบรรทัด PO ที่เลือกตามลำดับวันที่ส่ง; แต่ละบรรทัดแสดง ตรง / ไม่ตรง / ไม่พบในใบ และบรรทัดในเอกสารที่จับคู่กับบรรทัด PO ไม่ได้จะแสดงไว้แต่ไม่นำเข้า ในฟอร์ม จำนวนที่ AI เติมมีป้าย **AI** และเลขที่ / วันที่ใบแจ้งหนี้ที่ว่างอยู่ถูกเติมจากเอกสาร (วันครบกำหนดชำระคำนวณใหม่) เมื่อสร้าง GRN ไฟล์ที่สแกนถูกแนบเป็น comment แบบ system ปุ่มถูกซ่อนบน BU ที่ไม่มี licence รายละเอียด: [ภาพรวมโมดูล](/th/blue/good-receive-note) §1.2
- **list GRN** — เลขใบกำกับและวันที่ใบกำกับใช้คอลัมน์เดียวกัน (คอลัมน์ `invoice_date` แยกมีอยู่แต่ซ่อนโดยค่าเริ่มต้น, `use-grn-table.tsx:79-110`) และแถบตัวกรองมี multi-select **เลขใบกำกับ** ที่โหลดค่า `invoice_no` ที่ไม่ซ้ำทีละหน้า (`grn-invoice-filter.tsx`, clause `invoice_no|string:…`) พร้อมช่วงวันที่ใบกำกับ list คงตัวกรอง/การเรียง/หน้าไว้เมื่อกลับจากหน้ารายละเอียด
- **list GRN → New → Manual** — `/procurement/goods-receive-note/new`; `doc_type = manual`; vendor, currency, exchange rate และ `grn_date` กรอกโดยตรง; ไม่มี `purchase_order_detail_id` และไม่มี `order_price` จึงไม่มีการตรวจ price-deviation

**Flow หลัก (happy path, 8 ขั้นตอน):**

1. **เปิด PO** (หรือเริ่มการรับ manual) ที่ dock พร้อมการส่งของจริง แต่ละบรรทัดที่เติมล่วงหน้าแสดง `order_qty`, `order_price` และปริมาณ pending
2. **ยืนยันการส่งจริงเทียบกับ PO และใบส่งของจาก vendor** — นับกล่อง ระบุการส่งขาด ส่งเกิน หรือสินค้าผิด **ก่อน** save
3. **สร้าง GRN** ระบบเขียน `tb_good_received_note` ที่ `doc_status = draft` พร้อมเลข placeholder `DRAFT-` + เลข 8 หลัก ประทับ `received_by_*` จากผู้เรียก และส่งการแจ้งเตือน "GRN created"; ไม่กระทบสต๊อกหรือ PO เอกสารที่ยังไม่ครบสามารถพักไว้ด้วย **Save draft** (ไม่ validate ฟอร์ม)
4. **กรอก `received_qty`, `foc_qty` และ `received_price` ต่อเหตุการณ์รับ** — สิ่งที่มาถึงจริงในหน่วยที่รับ (หน่วยต้องเป็นหนึ่งใน order unit ของสินค้า; conversion factor ถูก resolve ฝั่ง server) การขาดถูกบันทึกเป็น `received_qty` ที่ต่ำกว่า; frontend บังคับกรอกราคาต่อหน่วยเมื่อใดก็ตามที่มีปริมาณรับ
5. **บันทึกวันหมดอายุ** (`expired_at`) สำหรับบรรทัดที่เน่าเสียง่าย — ไม่บังคับและจงใจไม่ตรวจสอบเทียบกับ `grn_date` **ไม่มี** ฟิลด์หมายเลข lot: lot ถูกสร้างเมื่อการรับถูกโพสต์ (`<location_code><YYMM><run>`) และมองเห็นภายหลังบนแท็บ Stock Movement
6. **กรอก extra cost** (freight, duty…) บน panel extra-cost พร้อมโหมดการจัดสรร (`by_qty` = ส่วนเท่ากันต่อบรรทัด, `by_value` = ถ่วงตามปริมาณสต๊อก; `manual` ไม่จัดสรรอะไร) และแนบใบส่งสินค้า / รูปถ่าย (comment ระดับ header หรือระดับบรรทัด)
7. **Save** (`draft → saved`) server รัน checklist ของการ save — เพดาน deviation ปริมาณ / ราคาต่อสินค้า ส่วนลด / ภาษีไม่เกินมูลค่าบรรทัด — และออก `grn_no` จริง **BU แบบ average:** การเคลื่อนไหวสต๊อกถูกโพสต์ตอนนี้ (`grn_date` ต้องอยู่ในงวดเปิด) เพื่อให้ average ของสินค้าขยับทันที **BU แบบ FIFO:** ยังไม่มีอะไรโพสต์ PO ไม่ถูกแตะ เอกสารยังคงแก้ไขได้: ผู้ขายและวันที่กลายเป็น read-only, บรรทัดที่เอกสารอื่นดึงหรือออก credit note ไปแล้วถูกทำเครื่องหมายว่าล็อก และ Save ส่ง `PATCH` ธรรมดา (ไม่มี `/save` ครั้งที่สอง)
8. **Commit** (`saved → committed`; **เหตุการณ์โพสต์**) server ตรวจงวดเปิดซ้ำ เขียน ledger ถ้ายังไม่มี (BU แบบ FIFO) เลื่อน junction row ของ PO และ `tb_purchase_order_detail.received_qty` (ปริมาณจ่ายเงินและ FOC) คำนวณ `po_status` ใหม่ (`partial` / `completed`) และประทับ `commit_date`; บรรทัดเป็นที่สิ้นสุดแล้วและเหลือเฉพาะฟิลด์ส่วนหัวของใบกำกับที่แก้ได้ จาก `draft` UI รันขั้น 7 และ 8 ต่อเนื่องกัน; หาก `grn_date` อยู่นอกงวดเปิดปัจจุบัน dialog commit จะถามว่าจะคงวันที่หรือย้ายไปวันแรกของงวด (`PeriodDateChoice`)

## 3. Decision Branch

- **ส่งของขาด** (`received_qty < order_qty`): ไม่มีวันถูกบล็อก (`percentOverage` ให้คะแนนการขาดเป็น 0) ตอน commit PO ต้นทางกลายเป็น (หรือคงอยู่ที่) `partial`; ยอดคงเหลือยังเปิดสำหรับ GRN ใบถัดไปกับ PO เดียวกัน
- **ส่งของเกิน / ราคาเกิน**: ควบคุมตอน **save** โดย product master — `qty_deviation_limit` (เปอร์เซ็นต์ที่เกิน `order_base_qty`) และ `price_deviation_limit` (เปอร์เซ็นต์ที่เกิน `order_price` ต่อหน่วยฐาน); `0` / `NULL` หมายถึงไม่มีเพดาน การเกินอย่างใดอย่างหนึ่งปฏิเสธ **ทั้งเอกสาร** ด้วย `GRN_DEVIATION_LIMIT_EXCEEDED` โดยแสดงทุกบรรทัดที่ผิด ไม่มี tolerance ระดับ tenant และไม่มีการ cap ที่ยอดคงเหลือของ PO `POST …/verify` ด้วย `verify_state = save` รายงานผลเดียวกันโดยไม่มีผลข้างเคียง
- **ส่วนลดหรือภาษีมากกว่าบรรทัด**: ถูกปฏิเสธตอน save (`GRN_DISCOUNT_EXCEEDS_LINE_AMOUNT` / `GRN_TAX_EXCEEDS_LINE_AMOUNT`)
- **วันที่รับอยู่นอกงวดสินค้าคงคลังที่เปิด**: การเคลื่อนไหวโพสต์ไม่ได้ — `GRN_DATE_OUTSIDE_OPEN_PERIOD` (422) ตอน save (BU แบบ average), commit หรือ approve; UI เสนอให้ย้าย `grn_date` เข้างวดปัจจุบันก่อน commit
- **วันที่รับอยู่ในอนาคต** (ใหม่ 2026-11): backend รับได้ (ใบรับของ BU แบบ average ในงวดเปิดที่ใหม่กว่าจะถูกถือไว้จนกว่าจะยกยอด) แต่ UI ขอยืนยันก่อน Save และ Commit เมื่อ `grn_date` เป็นวันหลังวันนี้ (`grn-future-date-dialog.tsx`) — ตอบ "Yes" แล้วดำเนินต่อตามปกติ
- **ราคาที่เสนอรวม VAT** (Inc VAT, ใหม่ 2026-11): ติ๊ก `is_tax_included` บนบรรทัด — ราคาที่กรอกเป็นราคารวม VAT และ server แยกภาษีจาก `gross = sub_total − discount` (หรือใช้ยอดที่พิมพ์เมื่อผู้ใช้เขียนทับภาษี); `net_amount` คงเป็นก่อน VAT, `total_price` คงเป็นรวม VAT บรรทัดที่มาจาก PO สืบทอดธง Inc-VAT ของบรรทัด PO การตรวจ deviation เปรียบเทียบราคา Inc-VAT และ Ex-VAT บนฐานก่อน VAT เดียวกัน
- **รับของย้อนหลังบน BU แบบ FIFO**: `grn_date` ที่เร็วกว่าใบรับล่าสุดของสินค้าเดียวกันที่ location เดียวกันในงวดนั้นถูกปฏิเสธ (`GRN_DATE_BEFORE_LATEST_RECEIPT`, 422) ตอน create, save, commit และ approve; ให้ลงวันที่ใหม่เป็นวันที่ของใบรับล่าสุดหรือหลังจากนั้น
- **บรรทัด FOC ล้วน** (`received_qty = 0`, `foc_qty > 0`): โพสต์เข้าสต๊อกที่ต้นทุนสินค้าศูนย์และเพิ่มตัวนับ FOC ที่รับของ PO (แก้เมื่อ 2026-10-24; ก่อนหน้านั้น *เอกสาร* ที่เป็น FOC ล้วน commit โดยไม่มีการเคลื่อนไหว)
- **แก้ไขหลัง save**: แก้ปริมาณ ราคา หรือ extra cost ได้ขณะที่ GRN เป็น `saved` หากถูกปฏิเสธด้วย `GRN_LINE_STOCK_LOCKED` (409) หมายความว่า lot ถูก issue ไปแล้วหรือมี credit note อ้างถึงบรรทัด — ให้แก้ด้วย credit note หรือการปรับยอดแทน
- **สแกนใบส่งของแล้วแต่บางบรรทัดอ่านผิด**: แก้จำนวนรับในขั้น 3 หรือในฟอร์ม — ค่าที่ AI อ่านเป็นแค่จุดตั้งต้น การสแกนใหม่ทับจำนวนรับที่พิมพ์ไว้ (FOC คงไว้) และการเปลี่ยน PO ที่เลือกล้างผลสแกน error ของการสแกน (`GRN_OCR_*` ดู `GRN_VAL_027`–`GRN_VAL_028`) ไม่เคยกันการรับของ: ปิด dialog แล้วกรอกจำนวนเอง
- **สินค้าผิด** (การส่งไม่ตรงกับสินค้าใน PO): อย่ารับบรรทัดสำหรับสินค้าที่ผิด; สำหรับการส่งแบบผสม ให้รับเฉพาะบรรทัดที่ถูกต้อง
- **GRN บางส่วนตอนนี้ ส่วนที่เหลือทีหลัง**: commit GRN ของวันนี้สำหรับสิ่งที่มาถึง; PO กลายเป็น `partial` เมื่อของรอบถัดไปมาถึง ทำ flow ซ้ำกับ PO เดียวกัน; อาจมี GRN ที่ `committed` หลายใบกับ PO เดียว
- **ปฏิเสธการส่งของก่อนโพสต์**: ถ้าการส่งของทั้งหมดถูกปฏิเสธที่ dock อย่าสร้าง GRN `draft` ที่ไม่ต้องการลบได้; GRN ที่ `draft` หรือ `saved` void หรือ reject ได้พร้อมเหตุผล บน BU แบบ average การเคลื่อนไหวที่โพสต์ตอน save ถูกถอนออกอัตโนมัติ — เว้นแต่สต๊อกจากมันถูกเบิกไปแล้ว ในกรณีนั้น void ถูกปฏิเสธ (409) และ credit note / adjustment คือเส้นทางแก้ไข

## 4. Exit Point / Handoff

ความเกี่ยวข้องของ Receiver บน GRN ที่กำหนดจบที่หนึ่งในสองขอบเขต:

- **Save สำเร็จ (`draft → saved`)** — เอกสารมีเลขแล้วและยังแก้ไขได้ (ผู้ขายและวันที่ตายตัว); บน BU แบบ average สต๊อกอยู่ในคลังแล้ว รอ commit ไม่มี handoff Finance ภายใน GRN — ดู [03-user-flow-finance.md](./03-user-flow-finance.md)
- **Commit สำเร็จ (`saved → committed`)** — สต๊อกถูกโพสต์ PO ถูกเลื่อน แท็บ Stock Movement แสดง lot และเอกสารสิ้นสุดแล้วยกเว้นฟิลด์ส่วนหัวของใบกำกับ การแก้ไขใด ๆ ตามมาผ่าน `tb_credit_note` กับ GRN (หนึ่ง credit ต่อสินค้าต่อ GRN — ดู [purchase-order/credit-note](/th/blue/purchase-order/credit-note)) หรือการปรับชดเชยใน [inventory-adjustment](/th/blue/inventory-adjustment)
- **Variance flag บน saved หรือ committed GRN** — Purchaser อาจได้รับแจ้งผ่าน comment สำหรับการตาม vendor (ตาม short-ship, replacement); การประสานนี้เกิดขึ้นนอกเอกสาร (อีเมล, vendor portal) — ไม่พบ screen workflow variance เฉพาะทางในซอร์สปัจจุบัน

## 5. แหล่งอ้างอิง

- ภาพรวม parent: [03-user-flow.md](./03-user-flow.md) — วงจรชีวิตทางการ 4 สถานะ (`draft / saved / committed / voided`) บน `enum_good_received_note_status` ตรวจสอบซ้ำ 2026-10-27 (commit โพสต์; BU แบบ average โพสต์สต๊อกตอน save; GRN สถานะ saved แก้ไขได้)
- `../carmen/docs/good-recive-note-managment/GRN-User-Experience.md` — แหล่ง carmen/docs สำหรับ persona Receiving Clerk และ Inventory Manager (model `DRAFT / PENDING_APPROVAL / APPROVED / REJECTED / CANCELLED` เก่าที่ใช้ที่นั่น **ไม่ใช่** ทางการ; หน้านี้ตาม Prisma enum 4 สถานะ)
- `../carmen/docs/good-recive-note-managment/GRN-Overview.md` — ภาพรวมโมดูล carmen/docs
- Sibling: [03-user-flow-purchaser.md](./03-user-flow-purchaser.md) — persona ปลายทางที่ review variance และประสานฝั่ง vendor
- Sibling: [03-user-flow-finance.md](./03-user-flow-finance.md) — หน้าสถานะ: โมดูล AP Invoice (backend) จับคู่บรรทัด GRN ที่ committed ทีหลัง; ตัว GRN เองไม่มี handoff Finance
- Sibling: [01-data-model.md](./01-data-model.md) — `enum_good_received_note_status` ทางการ, `expired_at` / `received_price` / `order_price` บนเหตุการณ์รับ และ link lot ฝั่ง ledger (`tb_inventory_transaction_detail.good_received_note_detail_item_id`) ที่ใช้ในขั้น 5
- Sibling: [02-business-rules.md](./02-business-rules.md) — กฎ validation (`GRN_VAL_002`, `006`–`008`) และตาราง posting-rule ส่วน 5 (commit โพสต์สต๊อกและ PO; BU แบบ average โพสต์สต๊อกตอน save)
- Related: [purchase-order](/th/blue/purchase-order) — โมดูลต้นทาง; ตอน commit GRN เลื่อน `tb_purchase_order_detail.received_qty` และเปลี่ยน `po_status` เป็น `partial` / `completed`
- Related: [inventory](/th/blue/inventory) — โมดูลปลายทาง; ledger บรรจุข้อมูล lot และ cost-layer และ on-hand เพิ่มด้วย `received_base_qty + foc_base_qty`
- Related: [costing](/th/blue/costing) — การสร้าง FIFO / average cost-layer ตอน commit (หรือตอน save บน BU แบบ average) โดย landed cost รวม extra cost ที่จัดสรร
- Frontend: `../carmen-frontend/routes/procurement/goods-receive-note/` — `use-grn-form-actions.ts`, `grn-header.tsx`, `grn-footer-action.tsx`, `grn-stock-table.tsx`, `from-po/` (`from-po-content.tsx`, `step-select-po.tsx`, `step-review-items.tsx`, `review-model.ts`, `scan-delivery-note-dialog.tsx`), `grn-po-usable.ts`, `routes/procurement/shared/use-purchase-order.ts`
