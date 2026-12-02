---
title: ใบขอซื้อ (Purchase Request)
description: เอกสารคำขอภายในเพื่อจัดซื้อสินค้า — สัญญาณความต้องการต้นน้ำที่จะถูกแปลงเป็นใบสั่งซื้อหลังได้รับอนุมัติ
published: true
date: '2026-12-02T13:22:10.000Z'
tags: purchase-request, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T07:48:00.000Z
---

# ใบขอซื้อ (Purchase Request)

> **At a Glance**
> **วัตถุประสงค์ของโมดูล:** workflow ความต้องการภายในแบบหลายขั้นตอน (`Draft` → `In Progress` (สายอนุมัติหลายขั้นตอน; Send-Back คงอยู่ที่ `In Progress`) → `Approved` → `Completed`, หรือ `Voided` ผ่านการ Reject ของผู้อนุมัติ; draft ถูก soft-delete) ส่งความต้องการที่จัดสรรผู้ขายแล้วต่อให้ฝ่ายจัดซื้อ &nbsp;·&nbsp; **กลุ่มผู้ใช้:** Requestor, ผู้อนุมัติแต่ละ stage (HOD / FC / GM — ตามที่ workflow กำหนด), Purchaser, Procurement Manager, Auditor &nbsp;·&nbsp; **เอนทิตี/ตารางหลัก:** `tb_purchase_request`, `tb_purchase_request_detail`, approval history, pricelist allocation, [purchase-request/my-approval](/th/inventory/purchase-request/my-approval) &nbsp;·&nbsp; **หน้าย่อย:** 15

![Purchase Request module screen](/screenshots/purchase-request/index.png)

![Purchase Request module detail screen](/screenshots/purchase-request/detail.png)

## 1. ภาพรวม

**ใบขอซื้อ (Purchase Request — PR)** คือเอกสารคำขอภายในที่หน่วยงานปฏิบัติการสร้างขึ้นเพื่อขออนุมัติการจัดซื้อสินค้าหรือบริการ ก่อนที่จะมีการผูกพันใด ๆ กับผู้ขายภายนอก แต่ละ PR ประกอบด้วยส่วนหัว — `pr_no` ที่ server สร้างให้ (เป็น placeholder `DRAFT-########` — `DRAFT-` ตามด้วยตัวนับต่อผู้เช่าเติมศูนย์ให้ครบ 8 หลัก, `draft-running-no.helper.ts`, 2026-11-24 — จนกว่าจะ submit ครั้งแรก จากนั้นเป็นเลขจริงจาก running-code engine), `pr_date`, `workflow_id` ที่จะใช้ route, ผู้ขอและแผนก (snapshot เป็น `*_name`), คำอธิบายและ note — และรายการสินค้าหนึ่งรายการขึ้นไปที่บรรจุสินค้า คลังจัดเก็บ จุดส่งของและวันส่งของ ชุดปริมาณ requested / approved / FOC ที่แต่ละชุดมีหน่วยของตัวเอง snapshot ของผู้ขายและ pricelist ราคาต่อหน่วย ส่วนลด tax profile ยอดรวมต่อบรรทัดที่คำนวณแล้วทั้งในสกุลเงินธุรกรรมและสกุลเงินฐาน และ (เมื่อขอบเขต line-dimension ของ BU รวม PR) ชุด dimension เชิงวิเคราะห์รายบรรทัด (ดู §3 *Dimension ระดับบรรทัด*) ส่วนหัวรวบยอดจากรายการเป็น `base_net_amount` / `base_total_amount` (`tb_purchase_request`, Prisma schema model `tb_purchase_request`) **ไม่มีคอลัมน์ PR-type, job/cost-code หรือวันส่งของระดับ header** — สิ่งเหล่านั้นปรากฏเฉพาะใน concept docs ดู [01-data-model](/th/inventory/purchase-request/01-data-model) §5

สถานะเอกสารของ PR (`tb_purchase_request.pr_status`, `enum_purchase_request_doc_status`) ขับเคลื่อนด้วย workflow: `draft` (ผู้ขอแก้ไขได้) → `in_progress` เมื่อ submit (PR คงอยู่ที่ `in_progress` ตลอดที่ถูกส่งผ่านทุก stage ของสายอนุมัติ **รวมถึงหลัง Send-Back** — การ review ย้าย `workflow_current_stage` ถอยหลังแต่ไม่เคยเขียนทับ `pr_status`, `purchase-request.service.ts:2053`) → `approved` เมื่อ stage สุดท้ายผ่าน → `completed` เมื่อทุกบรรทัดถูกแปลงเป็นใบสั่งซื้อครบแล้ว การ **Reject** ระดับเอกสารจากผู้อนุมัติคนใดก็ตามย้าย PR ไปที่ `voided` — code path เดียวที่เขียนค่านั้น (`purchase-request.service.ts:2222`); **ไม่มี endpoint "void" โดยผู้ดูแลระบบแยกต่างหาก** ใน `purchase-requests.controller.ts` (เคยระบุในเอกสารรุ่นก่อน — ยังไม่ยืนยัน) `draft` ไม่ถูก void แต่ถูก **soft-delete** (`DELETE /:bu_code/purchase-requests/:id` เฉพาะ draft โดยเจ้าของหรือ Backstage super-admin — `purchase-request.service.ts:1676-1750`) Stage คือสิ่งที่ workflow ที่กำหนดนิยามไว้ (`enum_stage_role = create | approve | purchase | issue | view_only`); ชื่อเช่น "Department Head", "Budget Controller" หรือ "Finance" ในหน้าของโมดูลนี้เป็นชื่อ stage ประกอบการอธิบาย ไม่ใช่ role ที่ code รู้จัก การ route ระหว่าง stage ตามเกณฑ์มูลค่ามีจริง (`tb_workflow.data.routing_rules` ดู `PR_AUTH_005`); กลไก delegation-of-authority ไม่มี (`PR_AUTH_006` ยังไม่ยืนยัน)

PR เป็นสัญญาณความต้องการต้นน้ำในห่วงโซ่ procure-to-pay มันบันทึก *อะไร* ที่ต้องการ *เพื่อใคร* *เมื่อไหร่* และ *ราคาประมาณเท่าไหร่* แล้วส่งความต้องการที่ผ่านการอนุมัติ มีต้นทุนกำกับ และถูกจัดสรรผู้ขายแล้วต่อให้ฝ่ายจัดซื้อ **Auto Allocate** (`pr-auto-allocate.ts`) เรียก endpoint price-compare ของ pricelist ต่อบรรทัด; backend คืน pricelist row ที่ active ทุกแถวสำหรับ product / unit / currency / date ที่ `price > 0` เรียงตาม **ผู้ขาย preferred ก่อน แล้วราคาต่ำสุด** (`price-list.service.ts:715` `orderBy: [{ is_preferred: 'desc' }, { price: 'asc' }]`) เก็บ MOQ tier ที่ดีที่สุดที่ `qty` ของบรรทัดไปถึง (ใช้ปริมาณที่ **อนุมัติ** เมื่อมี ไม่เช่นนั้นใช้ปริมาณที่ขอ — `resolveApprovedQty`, `pr-auto-allocate.ts`, 2026-10) และส่งผู้ชนะกลับมาเป็น `selected` พร้อม **ราคาซื้อล่าสุด** ของสินค้า (`last_price`, 2026-09-17) "ประวัติการรับของล่าสุด" ในฐานะเกณฑ์จัดอันดับ — เคยระบุในเอกสารรุ่นก่อน — ไม่มี code path PR ที่อนุมัติแล้วจะถูกแปลงเป็นใบสั่งซื้อเพื่อผูกพันภายนอก **การตรวจสอบงบประมาณและ soft commitment** — ที่ระบุไว้ทั่วเอกสารรุ่นก่อนของโมดูลนี้ — **ไม่มี code path**: การ grep `budget` / `soft_commit` ใน `apps/micro-business/src/procurement/purchase-request`, `apps/backend-gateway/src/application/purchase-requests`, `apps/backend-gateway/src/application/my-pending` และ `routes/procurement/purchase-request` พบเพียงฟิลด์ interface `budget_code?: string` แบบ optional และข้อความ reject ตัวอย่าง "Budget exceeded for this period" ถือว่าทุกประโยคเกี่ยวกับงบประมาณในโมดูลนี้เป็น design intent ที่ยังไม่ยืนยัน

## 2. บริบททางธุรกิจ

ธุรกิจ procurement ในอุตสาหกรรมโรงแรมดำเนินบนกำไรขั้นต้นที่บางเฉียบ และมีการซื้อปริมาณมากต่อใบแต่มูลค่าต่อใบไม่สูงกระจายอยู่ใน cost center จำนวนมาก PR จึงเป็นจุดควบคุมที่ป้องกันการใช้จ่ายที่ควบคุมไม่ได้ก่อนที่จะมีการผูกพันภายนอก โดยการบังคับให้ความตั้งใจซื้อทุกครั้งผ่าน workflow ที่มีเอกสารกำกับและผ่านผู้อนุมัติหลายคน — พร้อมข้อมูลบังคับ คือ ผู้ขอ แผนก workflow วันที่ PR อย่างน้อยหนึ่งบรรทัดที่ซื้อ (`requested_qty > 0`) หรือรับของฟรี (`foc_qty > 0`) และหมายเลขอ้างอิงที่ไม่ซ้ำกัน (`purchase-request.validate.ts`) — PR บังคับใช้นโยบายการใช้จ่ายไว้ที่ต้นน้ำของผู้ขาย *(มุมมองงบประมาณล่วงหน้าที่ขับเคลื่อนด้วย soft commitment เคยระบุในเอกสารรุ่นก่อน — ยังไม่ยืนยัน ไม่มี code path ดู §1)*

นอกจากนี้โมดูลนี้ยังเป็นแกนของการเชื่อมต่อกับทุกอย่างที่อยู่ปลายน้ำ ข้อมูล PR ไหลเข้าสู่โมดูลคลังสินค้า (on-hand, on-order และราคาซื้อล่าสุดที่ผู้ขอเห็นได้ต่อบรรทัด — `pr-inventory-row.tsx`, `pr-last-receiving-info.tsx`) โมดูล vendor-pricelist (การเปรียบเทียบราคา, Auto Allocate, MOQ tier) workflow engine (การจัดเส้นทางอนุมัติที่ตั้งค่าได้, `user_action.execute[]`, การแจ้งเตือน) และโมดูลใบสั่งซื้อ (การแปลง PR ไปเป็น PO พร้อม traceability เต็มรูปแบบผ่าน `tb_purchase_order_detail_tb_purchase_request_detail`) Document management (comments, attachments, activity log) ทำให้ PR ทุกใบมี audit trail ครบถ้วน — ใครสร้าง ใครแก้ ใครอนุมัติหรือปฏิเสธ และเมื่อใด

ความถูกต้องทางการเงินถูกบังคับใช้ที่ชั้นการคำนวณ: ยอดระดับบรรทัดและ header ถูกเก็บที่ทศนิยมห้าตำแหน่ง (`Decimal(20, 5)` / `Decimal(15, 5)`) server คำนวณทุกยอดใหม่จาก input ของตัวเองที่ stage `purchase` (`POST …/verify` โดย `stage_role = purchase`) และส่วนลดหรือภาษีต่อบรรทัดที่เกินมูลค่าบรรทัดจะถูกปฏิเสธ (`PR_ERROR.DISCOUNT_EXCEEDS_LINE_AMOUNT` / `TAX_EXCEEDS_LINE_AMOUNT`, `common/verify/amount.check.ts`, 2026-09-17) ดูสูตรใน [02-business-rules](/th/inventory/purchase-request/02-business-rules) §3

## 3. แนวคิดสำคัญ

- **Approval Stage**: ขั้นตอนในสาย workflow ของ PR ที่ตั้งค่าได้ (`tb_workflow`) พร้อม `stage_role`, ผู้ใช้ที่ถูกมอบหมาย และ routing rule แบบ optional กฎ routing ของ workflow ข้าม stage หรือกระโดดไป stage เมื่อยอด header (หรือแผนก) ข้ามค่าที่ตั้งไว้ (`PR_AUTH_005`) เส้นทางทั้งหมดถูกบันทึกใน `workflow_history` และ activity log *(การ delegate การอนุมัติให้ผู้แทน — ยังไม่ยืนยัน ไม่พบกลไกดังกล่าว ดู `PR_AUTH_006`)*
- **Budget Check / Soft Commitment**: **ยังไม่ยืนยัน — ไม่มี code path** เอกสารรุ่นก่อนอธิบายการตรวจสอบความพร้อมตอน submit และ soft commitment ที่ถอนคืนได้เมื่อ reject ไม่มีอะไรใน backend, frontend หรือ Bruno collection ที่ implement ทั้งสองอย่าง (ดูการ grep ใน §1); artefact ที่เกี่ยวกับงบประมาณมีเพียง string `budget_code` แบบ optional บน interface และข้อความ reject ตัวอย่าง
- **Preferred Vendor / Auto Allocate**: การ lookup price-compare เลือก pricelist row ต่อบรรทัดที่ preferred ก่อนและถูกที่สุดเป็นลำดับสอง ที่ MOQ tier ซึ่งปริมาณที่ขอเข้าเกณฑ์ และเติมผู้ขาย, `pricelist_detail_id`, `pricelist_no`, ราคาต่อหน่วย, tax profile และอัตราแลกเปลี่ยน Purchaser override ได้จาก dialog **Price Comparison**; ถ้า Adjust checkbox ของบรรทัดถูกเลือก ราคาจะไม่ถูกอัปเดตอัตโนมัติเมื่อมีการ re-allocation
- **PR Type**: **ไม่ใช่ฟิลด์** `tb_purchase_request` ไม่มีคอลัมน์ `pr_type` และไม่มี enum; การจำแนก "General Purchase / Market List / Asset" มีอยู่เฉพาะใน `../carmen/docs/` ความแตกต่างของ routing มาจากการเลือก `workflow_id` ที่ต่างกัน
- **Approved Quantity vs. Requested Quantity**: ทุกบรรทัดมีทั้งสองค่า ผู้ขอใส่ `requested_qty`; ผู้อนุมัติที่ stage role `approve` แก้ไข `approved_qty` server ปฏิเสธเฉพาะ `approved_qty` ที่**ติดลบ** และหน่วยอนุมัติที่ไม่ใช่ order unit ของสินค้า (`logic/verify/purchase-request.verify-approve.ts:173-182`); เพดานที่ `requested_qty` — ที่ระบุในเอกสารรุ่นก่อน — ไม่มี code path ค่า approved quantity คือค่าที่จะไหลต่อไปยังใบสั่งซื้อตอนแปลง
- **FOC (Free of Charge)**: ชุดปริมาณระดับบรรทัด (`foc_qty`, `foc_unit_id`, factor) สำหรับสินค้าที่ผู้ขายให้มาในราคา 0 ตั้งแต่ 2026-09 บรรทัดอาจเป็น **FOC-only**: `requested_qty = 0` กับ `foc_qty > 0` submit ได้ ขณะที่บรรทัดที่ทั้งสองค่าเป็นศูนย์ถูกปฏิเสธ ("needs a requested_qty or a foc_qty", `purchase-request.validate.ts:108-131`; gate ฝั่ง FE `findRowsMissingQty` ใน `pr-form-schema.ts`) ปริมาณ FOC ไม่ถูกรวมใน subtotal ของ PR แต่ปรากฏบน PO และ GRN ที่ตามมา
- **Conversion to PO**: ขั้นตอนของฝ่ายจัดซื้อที่นำ PR สถานะ `approved` หนึ่งใบหรือหลายใบมาออกเป็นใบสั่งซื้อ — เลือกทั้ง PR, บรรทัดถูกจัดกลุ่มตาม `(vendor, delivery_date, currency)` และ PR เปลี่ยนเป็น `completed` เมื่อทุกบรรทัดถูก bridge แล้ว (`PR_POST_007`; ดู [purchase-order](/th/inventory/purchase-order))
- **Delete vs. Reject**: PR สถานะ `draft` ถูก **ลบ** (soft delete โดยเจ้าของหรือ super-admin ทีละใบหรือแบบ batch — `DELETE /:bu_code/purchase-requests/batch` รายงาน `not_found` / `not_draft` / `not_owner` ต่อ id) เมื่อ submit แล้ว การยุติทำได้ผ่าน workflow เท่านั้น: ผู้อนุมัติเลือก **Reject** (→ `voided` ต้องระบุเหตุผล) หรือ **Send Back** (cursor ของ stage ถอยหลัง PR คงอยู่ที่ `in_progress`) **Split** ให้ผู้อนุมัติปฏิเสธเฉพาะบรรทัดและอนุมัติส่วนที่เหลือ (`POST …/:id/split`)
- **Price Comparison**: dialog ระดับบรรทัด (`pr-pricelist-dialog.tsx`) ที่แสดง pricelist row ที่ active ทุกแถวของสินค้า — ผู้ขาย, เลขที่ pricelist, หน่วย, ราคา (พร้อมเครื่องหมาย "best"), ช่วงวันที่มีผล — บวกปุ่ม **Assign** ต่อแถว header ของมันแสดงปริมาณที่ขอและที่อนุมัติ และตั้งแต่ 2026-09-22 **ราคาซื้อล่าสุด** ของสินค้า (`last_price.cost_per_unit`) request ส่ง `qty` — ปริมาณที่อนุมัติเมื่อมี ไม่เช่นนั้นปริมาณที่ขอ (`resolveApprovedQty` เปลี่ยนจากใช้ปริมาณที่ขออย่างเดียวเมื่อ 2026-10, commit `260f03d7`) — จึงแสดงผู้ขายแต่ละรายที่ MOQ tier ซึ่งปริมาณนั้นไปถึง
- **ราคา price-list เทียบกับภาษีของ PR (ตรวจ 2026-10)**: ราคาใน price-list ถูกกรอกแบบ **ก่อนภาษี** แล้วและ VAT ถูกบวกเพิ่มเท่านั้น (`priceListTaxParts` ใน frontend `lib/price-list-tax.ts`; `price_without_tax` = `price`) บรรทัด PR snapshot ราคานั้นเป็น `pricelist_price` และใช้ `tax_profile_id` / `tax_rate` ของตัวเองกับ net amount ดังนั้นไม่มีสิ่งใดบนบรรทัด PR ที่แยกภาษีออกจากราคา — ดู `PR_CALC_*` ใน [02-business-rules](/th/inventory/purchase-request/02-business-rules) response ของ price-compare ยังคืน `suggests: { next_lowest_moq[], most_value_moq[] }` (บรรทัดที่ถูกที่สุดที่ MOQ ขั้นถัดไปเหนือปริมาณ และบรรทัดที่ถูกที่สุดโดยไม่สนใจขั้นต่ำ; `price-list.moq-suggestions.ts`) แต่ frontend ของ PR ไม่อ่านค่านี้ — Auto Allocate และ dialog Price Comparison ใช้เฉพาะ `selected` / รายการแถว
- **Pre-flight verification**: `POST /:bu_code/purchase-requests/verify` (2026-08-19) รันชุดกฎเต็มสำหรับ `verify_state = create | submit | approve` โดยไม่เขียนอะไรและคืนทุกปัญหาในครั้งเดียว (`is_valid`, `errors[]` พร้อม `error_code` / `field`); PR ที่ไม่ผ่านยังตอบ 200 ดู `PR_VAL_017`
- **ราคาที่ซ่อนตาม stage (`hidden_fields`, 2026-10)**: workflow stage สามารถซ่อน `price_per_unit` และ/หรือ `total_price` จากผู้ใช้ที่ดำเนินการที่ stage นั้น (`hide_fields` บน stage) backend resolve flag ต่อเอกสารและต่อผู้เรียก — เฉพาะ PR ที่ **ไม่ใช่ draft** และเมื่อผู้เรียกอยู่ใน `user_action.execute` ของ stage ปัจจุบันเท่านั้น (`resolveHiddenPriceFields`, `common/workflow/workflow-orchestrator.service.ts`) — และคืนเป็น `hidden_fields: ('price_per_unit' | 'total_price')[]` บนแถวของ list, detail และแถว My Approval key ที่ถูก mask คืนเป็น `null` (key ยังคงอยู่): `pricelist_price`, `last_price`, `pricelist_no`, `base_price` ภายใต้ `price_per_unit`; ยอดเงินของบรรทัด (`sub_total_price`, `net_amount`, `total_price`, ยอดภาษี / ส่วนลด และคู่ `base_*`) บวก `base_net_amount` / `base_total_amount` ของ header ภายใต้ `total_price` (`pr-price-mask.ts`) ตอนเขียน ผู้เรียกที่ถูกซ่อนเพิ่มบรรทัดหรือเปลี่ยนยอดรวมของ header ไม่ได้ ส่ง key ราคาหรือแหล่งราคา (vendor, pricelist, currency, tax, discount) ไม่ได้ และเซิร์ฟเวอร์ derive เงินของบรรทัดใหม่จากแถวที่เก็บไว้ × ปริมาณที่อนุมัติ (`pr-hidden-price-guard.ts`; `guardHiddenPrices` ทำงานใน path save และ approve ของ `purchase-request.logic.ts`) frontend แสดง badge ซ่อนแทนค่า (`HiddenValue`) ทำให้เซลล์ vendor / pricelist / tax / discount เป็น read-only และไม่ส่ง key เหล่านั้น (`prepareApproveDetails(items, id, hidden)` ใน `pr-form-schema.ts`) การตั้งค่า flag ของ stage อยู่ที่ [system-config/workflow](/th/inventory/system-config/workflow)
- **Stage actions (`stage_actions`, 2026-10)**: stage ที่มี role `approve`, `purchase` หรือ `issue` ปิด **approve**, **reject** และ **send back** ได้ (`available_actions.<action>.is_active = false`; ไม่มี = เปิด) detail คืน `stage_actions: { approve, reject, sendback }`; frontend ซ่อนปุ่มใน footer และปุ่ม bulk ที่ตรงกัน และแสดงข้อความ "not allowed" แทนเมื่อการปิด action จะทำให้ผู้ใช้ไม่มีทางตัดสินใจได้ (เช่น ปิด approve แต่ทุกบรรทัดอนุมัติแล้ว) backend บังคับแยกต่างหากบน `approve`, `reject`, `review` และบนแต่ละ id ของ `swipe-approve` / `swipe-reject` โดยล้มเหลวด้วย catalog error `WORKFLOW_STAGE_ACTION_DISABLED` (`checkStageActionAllowed` / `assertStageActionAllowed`) เมื่อปิด action reject การ reject บรรทัดแบบ bulk ที่จะ reject **ทุก** บรรทัดที่เหลือจะถูกบล็อก (เพราะจะกลายเป็น reject ระดับ header) ส่วนการ reject บางบรรทัดยังทำได้
- **Row visibility**: list (`findAll`) และ detail ใช้ view action ของ `procurement.purchase_request` ของผู้เรียก — `view_all` = ทุก PR, `view_department` = PR ของแผนกผู้เรียก (ถ้าผู้เรียกไม่มีแถวแผนกจะถอยไปใช้ PR ของตัวเอง), `view` = PR ของตัวเอง, ไม่มีอย่างใดเลย = list ว่าง; **admin** ของ BU ไม่ถูกจำกัด (`logic/purchase-request.row-filter.ts`) การอ่าน **detail** กว้างกว่า list (#812, #818): เปิดได้ทุก PR ที่ผู้เรียก *มีส่วนร่วม* ด้วย — ในฐานะผู้ขอ, ผู้ดำเนินการของ stage ปัจจุบัน (`user_action.execute`) หรือผู้ที่เคยดำเนินการแล้ว (`workflow_history`) — ดังนั้นผู้อนุมัติที่ไม่มี view action ก็ยังเปิดสิ่งที่ตนอนุมัติได้ ตั้งแต่ #818 permission entry คือของ BU ใน route (เดิมใช้ BU แรกใน `x-bu-datas`)
- **Ask AI (2026-10)**: บน item grid การเลือกแถวจะแสดงเมนู **Ask AI** (`ai/pr-ask-ai-menu.tsx`) provider และ prompt template ของมันตอนนี้มาจาก backend — `GET /api/:bu_code/ask-ai/providers` (`AppIdGuard('askAi.providers')`, ไม่มี `@Permission` ดังนั้น role ที่มีเพียง `view_department` ก็ยังเห็น) คืน provider ที่ active ของ BU ตาม `sort_order` พร้อม `code`, `label`, icon, `url_template` และ `prompt` ที่มีผลจริง; เมนูถูกซ่อนเมื่อ BU ไม่มี provider client เติม `{items}` ใน prompt (ชื่อ, qty / หน่วยที่ขอ, ราคา, สกุลเงินต่อแถวที่เลือก; **ไม่ใส่ราคาเมื่อ stage ซ่อน `price_per_unit`**) และ `{query}` ใน URL คัดลอก prompt ไปยัง clipboard เมื่อ provider ไม่รองรับ prefill หรือ URL ยาวเกิน 8000 ตัวอักษร และเปิดเฉพาะ URL `https://` หน้าตั้งค่าต่อ BU อยู่ใต้ System Admin (`GET`/`PUT /api/config/:bu_code/ask-ai`, `system_admin.business_unit` view / update) รายชื่อ provider และ prompt ที่ฮาร์ดโค้ดในเอกสารรุ่นก่อนถูกเอาออกแล้ว
- **Dimension ระดับบรรทัด (2026-11)**: การที่บรรทัด PR จะมี dimension เชิงวิเคราะห์หรือไม่เป็น **config ระดับ BU** — `dimension.start-from` ใน `tb_business_unit.config` (`none | pr | po | grn`; PR อยู่ในขอบเขตเมื่อค่าเป็น `pr`) ค่าถูกเก็บในตารางลูก `tb_purchase_request_detail_dimension` (หนึ่งแถวต่อบรรทัด × dimension, ค่าแบบพิมพ์ `value_text` / `value_number` / `value_date` / `value_boolean` บวก `dimension_value_id` อ้าง lookup — คอลัมน์ JSON `dimension` เดิมบน header และบรรทัดถูกถอดเมื่อ 2026-11-17) UI เป็น **แถบ dimension ที่แสดงใต้แถว Comment ของบรรทัด** (`pr-item-dimensions.tsx` → `DocumentLineDimensionRow` ที่ใช้ร่วมกัน): มองเห็นทุก stage ทุกโหมด, แก้ได้เฉพาะขณะ PR อยู่ stage `create`, และซ่อนทั้งหมดเมื่อขอบเขตของ BU ไม่รวม PR ว่าบรรทัดต้องมี dimension ใดบ้างมาจากกฎ dimension ของบัญชีที่บรรทัด resolve ได้จาก account mapping **ฝั่ง AP** (`mapping_type = AP`, `movement = grn` — บรรทัด PR, PO และ GRN อ่านฝั่ง AP ทั้งหมด; SR และ inventory adjustment อ่านฝั่ง GL; `resolve-line-dimension-rules.ts`, BE `ebd2e5cf0` / `e500b6434`) (`enforceLineDimensions` เติมค่า default และตรวจ); บน build dev/local มี chip บอกแหล่งที่บรรทัดแสดง "AP grn …" และลิงก์ไปแท็บ COA mapping ที่ตรงกัน (`line-dimension-source-chip.tsx` แสดงเฉพาะเมื่อ `isDevAppEnv`); จุดตรวจทำงาน **ตอน submit** และถ้าไม่ผ่านจะยกเลิก submit ทั้งใบ ตอนแปลง PR เป็น PO dimension ถูกคัดลอกลงบรรทัด PO และแยกสินค้าเดียวกันออกเป็นคนละบรรทัด — แต่เฉพาะเมื่อขอบเขตของ BU รวม PR (ดู [purchase-order](/th/inventory/purchase-order) §3) ตัว master data ของ dimension เองอยู่ใต้ [system-config/dimension](/th/inventory/system-config/dimension)
- **เครื่องหมาย send-back**: PR ที่ `last_action` เป็น `reviewed` แสดง badge **send back** ต่อท้ายเลขที่ใน list (คอลัมน์ Send Back แยกถูกเอาออกแล้ว) และการ hover จะดึง PR มาแสดงเหตุผลการ send-back จากบรรทัด (`pr-send-back-hint.tsx`, `SendBackHint` ที่ใช้ร่วมกัน)

## 4. บทบาทและ Persona

| Role | ความรับผิดชอบ |
|------|----------------|
| Requestor | พนักงานโรงแรมหรือพนักงานแผนกที่เป็นผู้ตั้ง PR สร้างคำขอ เพิ่มรายการสินค้าพร้อมปริมาณ หน่วย คลัง จุดส่งของและวันส่งของ แนบเอกสารประกอบ และ submit เพื่อขออนุมัติ ติดตามสถานะและตอบสนองเมื่อถูก send back เป็นเจ้าของ (และลบได้) draft ของตนเอง |
| Department Head / ผู้อนุมัติ stage (role `approve`) | ตรวจสอบ PR ที่ stage ซึ่งถูกมอบหมาย ปรับ `approved_qty` ถ้าจำเป็น และอนุมัติ ปฏิเสธ ส่งกลับ หรือ split บรรทัดเฉพาะ "Budget Controller" และ "Finance" ในหน้าของโมดูลนี้คือ stage role `approve` เพิ่มเติมที่ workflow *อาจ* นิยาม — code ไม่มีการตรวจสอบงบประมาณและไม่มีพฤติกรรมเฉพาะ finance |
| Purchaser (role `purchase`) | ที่ stage `purchase` ตั้งหรือตรวจสอบผู้ขาย ราคาต่อหน่วย ส่วนลด และ tax profile ต่อบรรทัด (Auto Allocate / Price Comparison) แล้วตัดสินใจแบบ bulk เหมือน stage อื่น แยกต่างหาก แปลง PR ที่อนุมัติแล้วเป็น PO จากโมดูล Purchase Order |
| Procurement Manager | stage role `approve` ที่ escalate ขึ้นมา ถึงได้ผ่าน threshold routing หรือการตั้งค่า workflow โดยตรง — UI และสิทธิ์เหมือนผู้อนุมัติคนอื่นทุกประการ ไม่มีหน้าจอตั้งค่า vendor-ranking หรือกฎการจัดสรร |
| System Administrator | ตั้งค่าขั้นตอน workflow และเกณฑ์ routing (`/system-admin/workflow` แบบ generic), tax profile, อัตราแลกเปลี่ยน, ผู้ใช้และ role *(action "void" โดยผู้ดูแลระบบและกฎ delegation เคยถูกระบุในเอกสารรุ่นก่อน — ยังไม่ยืนยัน; ไม่มี endpoint void และไม่พบกลไก delegation)* |
| Auditor | สิทธิ์อ่านอย่างเดียวต่อ PR, comment และ `/system-admin/activity-log` แบบ generic ไม่มี audit workspace เฉพาะ |

## 5. โมดูลที่เกี่ยวข้อง

**การไหลข้ามโมดูล:**
- [purchase-order](/th/inventory/purchase-order) — PR ที่อนุมัติแล้วจะกลายเป็น PO
- [product](/th/inventory/product) — บรรทัดของ PR อ้างอิงสินค้าจากแคตตาล็อก
- [vendor-pricelist](/th/inventory/vendor-pricelist) — preferred vendor และราคาอ้างอิงมาจาก pricelist
- [inventory](/th/inventory/inventory) — ระดับสต๊อกปัจจุบันมักเป็นเหตุผลของการตั้ง PR
- [templates/purchase-request](/th/inventory/templates/purchase-request) — โครง PR ที่นำกลับมาใช้ใหม่ได้ผ่าน "Create from Template"

**Master configuration:**
- [master-data/vendor](/th/inventory/master-data/vendor) — ผู้ขายที่ถูกจัดสรรต่อบรรทัด resolve จาก pricelist
- [master-data/currency](/th/inventory/master-data/currency) — สกุลเงินธุรกรรมและอัตราแลกเปลี่ยนสำหรับ PR หลายสกุลเงิน
- [master-data/tax-profile](/th/inventory/master-data/tax-profile) — รหัสภาษีที่ derive ให้บรรทัดของ PR
- [master-data/unit](/th/inventory/master-data/unit) — หน่วยนับของแต่ละบรรทัด PR
- [master-data/department](/th/inventory/master-data/department) — แผนกผู้ขอ / cost center ที่อยู่บนส่วนหัวของ PR
- [system-config/workflow](/th/inventory/system-config/workflow) — นิยาม workflow อนุมัติแบบหลายระดับสำหรับการอนุญาต PR
- [system-config/running-code](/th/inventory/system-config/running-code) — การกำหนดลำดับเลขเอกสาร PR
- [system-config/dimension](/th/inventory/system-config/dimension) — มิติเชิงวิเคราะห์ (รหัสงาน/รหัสต้นทุน, โครงการ) ที่บันทึกบน PR
- [reporting-audit/activity](/th/inventory/reporting-audit/activity) — log การเปลี่ยนสถานะ PR และประวัติการอนุมัติสำหรับการตรวจสอบ
- [reporting-audit/attachment](/th/inventory/reporting-audit/attachment) — เอกสารประกอบ (ใบเสนอราคา, สเปก) ที่แนบกับ PR
- [reporting-audit/notification](/th/inventory/reporting-audit/notification) — การแจ้งเตือนการอนุมัติ / send-back / reject ที่จัดส่งผ่าน workflow

## 6. แหล่งอ้างอิง

- Concepts: `../carmen/docs/purchase-request-management/`
- Frontend: `../carmen-frontend/`
- Backend: `../carmen-turborepo-backend/`
- API contracts: `../carmen-turborepo-backend-bruno/`
- E2E tests: `../carmen-frontend-e2e/`

## 7. หน้าในโมดูลนี้

- [01 — โมเดลข้อมูล](/th/inventory/purchase-request/01-data-model) — เอนทิตี ฟิลด์ ความสัมพันธ์ และ enum (อิงจาก Prisma)
- [01a — โมเดลข้อมูล — ตารางคอมเมนต์](/th/inventory/purchase-request/01a-data-model-comments) — ตารางคอมเมนต์ / ไฟล์แนบระดับเอกสารและระดับบรรทัด พร้อมการแยก user/system ผ่าน `enum_comment_type`
- [02 — กติกาทางธุรกิจ](/th/inventory/purchase-request/02-business-rules) — การตรวจสอบความถูกต้อง การคำนวณ การกำหนดสิทธิ์ และกฎการ posting
- [03 — User Flow](/th/inventory/purchase-request/03-user-flow) — วงจรชีวิตของเอกสารและสารบัญ persona
  - [Requestor](/th/inventory/purchase-request/03-user-flow-requestor)
  - [Approver](/th/inventory/purchase-request/03-user-flow-approver)
  - [Purchaser](/th/inventory/purchase-request/03-user-flow-purchaser)
  - [Procurement Manager](/th/inventory/purchase-request/03-user-flow-procurement-manager)
  - [Audit / Config](/th/inventory/purchase-request/03-user-flow-audit-config)
- [04 — Test Scenarios](/th/inventory/purchase-request/04-test-scenarios) — ขอบเขตของแต่ละ persona, scenario ข้าม persona และ mapping ไปยัง E2E
  - [Requestor](/th/inventory/purchase-request/04-test-scenarios-requestor)
  - [Approver](/th/inventory/purchase-request/04-test-scenarios-approver)
  - [Purchaser](/th/inventory/purchase-request/04-test-scenarios-purchaser)
  - [Procurement Manager](/th/inventory/purchase-request/04-test-scenarios-procurement-manager)
  - [Audit / Config](/th/inventory/purchase-request/04-test-scenarios-audit-config)

## 8. API Surface (ตรวจสอบแล้ว 2026-10-27)

Route ทั้งหมดอยู่ใน `../carmen-turborepo-backend/apps/backend-gateway/src/application/purchase-requests/purchase-requests.controller.ts` (`@Controller('api')`); guard คือ `AppIdGuard('purchaseRequest.<verb>')` บวก `@Permission({ 'procurement.purchase_request': ['view'] })` บน endpoint แบบ list Bruno: `../carmen-turborepo-backend-bruno/collections/carmen-inventory/procurement/purchase-request/`

| Verb + path | วัตถุประสงค์ | หมายเหตุ |
|---|---|---|
| `GET /purchase-requests` | List ข้าม unit (ไม่มี `bu_code` ใน path) | `@Serialize(PurchaseRequestListItemResponseSchema)`; แถวถูกกรองตาม view action ของผู้เรียก (ดู §3 Row visibility); แต่ละแถวมี `hidden_fields` |
| `GET /:bu_code/purchase-requests/for-po` | PR ที่อนุมัติแล้วซึ่งเลือกไปแปลงเป็น PO ได้ | |
| `GET /:bu_code/purchase-requests/workflow-stages` · `/:pr_id/previous-stages` | รายการ stage สำหรับ filter / เป้าหมาย send-back | |
| `GET /:bu_code/purchase-requests/:id` | Detail; การอ้างอิงเอนทิตีเป็น object, `last_price` ต่อบรรทัด พร้อม `hidden_fields` และ `stage_actions` | serializer `common/dto/purchase-request/purchase-request.serializer.ts`; เปิด PR ที่ผู้เรียกมีส่วนร่วมได้แม้ไม่มี view action (#812/#818) |
| `GET /:bu_code/purchase-requests/:id/status/:status` | Detail ที่กรองตามสถานะ stage ของบรรทัด | `AppIdGuard('purchaseRequest.approval')` |
| `POST /:bu_code/purchase-requests` · `PATCH …/:id/save` | สร้าง / บันทึก draft (`stage_role` ใน body; `@ExpandRefs`) | qty `0` อนุญาตตอน save |
| `POST /:bu_code/purchase-requests/verify` | ตรวจกฎแบบ pre-flight, `verify_state = create \| submit \| approve` | 200 พร้อม `is_valid: false` เมื่อไม่ผ่าน |
| `PATCH …/:id/submit` · `/approve` · `/reject` · `/review` | Verb ของ workflow (`doc_version` ถูก echo กลับ) | `review` = send back |
| `POST …/duplicate-pr` · `POST …/:id/split` | คัดลอก PR; split บรรทัดที่เลือกเป็น PR ใหม่ | |
| `POST …/swipe-approve` · `/swipe-reject` | Bulk approve / reject (mobile และปุ่ม bulk ของ list บนเว็บ) | HTTP 200 เสมอ; ผลต่อ id `{ id, success, message, app_code? }` — PR ที่ถูกบล็อกด้วย stage action ที่ปิดอยู่หรือสถานะที่ไม่ใช่ `in_progress` จะเป็น `success: false` (`describeSwipeError`, `purchase-request.logic.ts`) list บนเว็บอ่าน array ก่อนแสดง toast สำเร็จ (`swipe-results.ts`) |
| `DELETE /:bu_code/purchase-requests/:id` · `DELETE …/batch` | Soft-delete draft (เจ้าของหรือ super-admin) | batch คืน `not_found` / `not_draft` / `not_owner` ต่อ id |
| `GET …/:id/export` · `/print` · `/print-viewer` | Export Excel, print PDF | |
| `GET …/detail/:detail_id/dimension` · `/history` · `/calculate` | Dimension ของบรรทัด, ประวัติ stage ต่อบรรทัด, การคำนวณราคา | |
| `POST …/regenerate-totals` · `POST …/:id/regenerate-totals` | คำนวณ roll-up ของ header ใหม่ | |
| `GET /api/my-pending/purchase-requests…` | PR ที่ pending ต่อผู้ใช้ (แท็บ My Pending) | ดู [my-approval](/th/inventory/purchase-request/my-approval); detail ต่อประเภทตอนนี้ได้รับ BU entry ของผู้เรียก จึงใช้กฎ visibility เดียวกัน |
| `GET /api/:bu_code/ask-ai/providers` | Ask AI provider + prompt ที่มีผลจริงของ BU | `AppIdGuard('askAi.providers')`, ไม่มี `@Permission`; `apps/backend-gateway/src/application/ask-ai/ask-ai.controller.ts` |
| MCP tools `get_purchase_requests` · `get_purchase_request` | list PR แบบอ่านอย่างเดียว (search, `page`, `perpage` จำกัดที่ `MCP_MAX_PERPAGE`) และ detail สำหรับ AI client | `apps/backend-gateway/src/mcp/tools/get-purchase-requests.tool.ts`; token scope `read:procurement` + `procurement.purchase_request:view`; row visibility เดียวกับ list บนเว็บ; ยอดเงินเป็นสกุลเงินฐานของ BU |
