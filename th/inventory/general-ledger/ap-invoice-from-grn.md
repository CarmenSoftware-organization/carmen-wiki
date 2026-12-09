---
title: AP Invoice จาก GRN (AP Invoice from GRN)
description: AP invoice ที่สร้างจากบรรทัด GRN ที่วางบิลได้: การเรียก post-to-AP แยกต่างหากที่เรียกซ้ำได้ (รันอัตโนมัติหลัง save / commit / approve / update), matched_qty, voucher Dr inventory / Dr input VAT / Cr AP, การล็อกแก้ไข GRN และการ export Dr/Cr ภายนอกแยกต่างหาก
published: true
date: '2026-12-09T12:00:00.000Z'
tags: general-ledger, accounts-payable, grn, inventory, carmen-software
editor: markdown
dateCreated: '2026-10-27T00:00:00.000Z'
---

# AP Invoice จาก GRN

> **At a Glance**
> **ข้อสรุป (backend `6979c2c4b`, 2026-12-07; แทนที่โมเดล "ภายใน transaction ของการ commit" ของ 2026-11-27):** AP เป็น **งานแยกจากการรับของ** แล้ว การ save, commit, approve และ update ของ GRN ไม่สร้าง void หรือ re-issue AP invoice เองอีก ใบรับสินค้าสำเร็จก่อน แล้ว **จึง** — เมื่อ `gl_setting.ap_auto_from_grn` เปิดและ GRN อยู่ในสถานะที่ AP วางบิลได้ — controller ของ micro-business รัน **post-to-AP** (`GoodReceivedNoteApLogic.autoPostToAp`) ใน transaction ของตัวเอง มันไม่ throw และไม่ย้อน GRN: คำขอยังตอบ 200 และแนบผลเป็น `ap_post` (`skipped` / `done` / `failed`) ถ้าล้ม GRN จะถูกตั้งธง (`ap_post_pending` ใน GET detail) และหน้า GRN ให้ **retry** ผ่าน **`POST …/good-received-notes/:id/post-to-ap`** ซึ่งเรียกซ้ำได้ไม่เกิดเอกสารซ้ำ (ครั้งที่สองตอบ `unchanged`) Post-to-AP สร้างและโพสต์ invoice (`doc_source = grn_auto`, `source_grn_id`) สำหรับจำนวนรับที่ยังไม่มี invoice ใดผูก และ void invoice auto ที่ยังไม่จ่ายซึ่งเลขที่ใบแจ้งหนี้ / วันที่ / credit term ไม่ตรงกับหัว GRN แล้ว ข้าม workflow ของ AP และโพสต์ voucher ใบเดียว (`source = ap`, `source_ref_type = ap_invoice`) ผ่าน subledger facade &nbsp;·&nbsp; **สถานะ GRN ที่วางบิลได้** ขึ้นกับวิธีคิดต้นทุนของ BU: `committed` เสมอ; **`saved` ด้วย เมื่อใช้ต้นทุนเฉลี่ย** (`average`, `average_per_location`) ซึ่งลงสต๊อกตอน save &nbsp;·&nbsp; **ทิศทางของ dependency:** บรรทัด GRN เป็น *ต้นทาง*; AP invoice บันทึกว่า match แต่ละบรรทัดไปเท่าไร (`tb_ap_invoice_detail_source.matched_qty`) และ GRN ที่อยู่บน AP invoice ที่ยังใช้งานแก้บรรทัดไม่ได้อีก &nbsp;·&nbsp; **สต๊อกและต้นทุนไม่ถูกแตะ:** ไม่มีอะไรที่นี่เขียน `tb_inventory_transaction*` หรือ cost layer; invoice แค่สร้างเจ้าหนี้ &nbsp;·&nbsp; **UI:** list/detail ของ AP invoice ใช้งานจริง (`/accounts-payable/invoice`, e2e `801`); หน้า GRN แสดง **แถบแจ้ง AP post ไม่สำเร็จพร้อมปุ่ม Retry** (`ap_post_pending`), toast เมื่อ post อัตโนมัติล้ม และในแท็บ Journal Voucher แสดง invoice ที่ผูกและสินค้าที่ไม่มีบัญชี inventory &nbsp;·&nbsp; **สิทธิ์:** `accounting.ap` (licence feature); `void` และ `submit` มี `@Permission` แบบ static บน AP controller; invoice `grn_auto` ถูกล็อกจากฝั่ง AP (`AP_INVOICE_IMMUTABLE`)

## 1. ขอบเขต

หน้านี้บันทึกฟีเจอร์ accounts-payable **เฉพาะส่วนที่ใช้ GRN** และส่วนที่ฝั่ง GRN ตอบสนอง voucher การจ่าย AP, การชำระ withholding tax, AR invoice/receipt, dashboard AP/AR และมุมมอง aged-payables เป็นฟีเจอร์บัญชีที่ไม่มีจุดสัมผัสกับ inventory จึงมีเพียงแถวสรุปในหน้าแรก [General Ledger](/th/inventory/general-ledger) และที่เหลือให้ดูที่ source (`apps/micro-business/src/ap/ap-payment/`, `.../ar/`)

## 2. โฟลว์ที่เกี่ยวกับ inventory

```
GRN save (ต้นทุนเฉลี่ย) / commit / approve / update   -- transaction ของตัวเอง commit ก่อน
        |
        v  (สวิตช์ gl_setting.ap_auto_from_grn เปิด, สถานะ GRN วางบิลได้ตามต้นทุนของ BU)
  autoPostToAp  -> postToAp ใน transaction ใหม่, ล็อกแถว GRN ด้วย FOR UPDATE
     วางแผนจากสภาพ ณ ตอนนี้ (planGrnApSync) ไม่ใช่จาก flag ของคำขอ:
       post_type ไม่ใช่ ap  -> void ทุก invoice auto ที่ยังไม่ void ไม่ออกใหม่
       post_type = ap       -> void invoice auto ที่เลขใบแจ้งหนี้ / วันที่ /
                               จำนวนวัน credit term ไม่ตรงกับหัวใบแล้ว
                               แล้วสร้าง + post สำหรับ received_qty ที่ไม่อยู่บน invoice ใด
     สร้าง = AP invoice (doc_type = invoice, doc_source = grn_auto, source_grn_id)
       หนึ่งบรรทัดต่อรายการ GRN ที่ received - matched > 0
       Dr account = inventory account mapping (product, then item group)
       Cr account = vendor.ap_chart_of_accounts_id, else gl_setting.ap_control_account_id
       ไม่มี workflow ของ AP - post ทันที
        |
        v  voucher Dr inventory + Dr input VAT / Cr AP, tax record, บรรทัด GRN ถูกล็อก
        ผล: ap_post = skipped | done (action, created) | failed (app_code, params, message)
            การทำงานของ GRN เองยังตอบ 200

Retry / ตามให้ทัน (รวมถึง GRN ที่รับก่อนเปิดสวิตช์):
  POST good-received-notes/:id/post-to-ap
     เป็นการเรียกเดียวกับข้างบน; action = created | reissued | voided | unchanged
     ไม่เหลืออะไรให้ทำ -> 200 "unchanged" ไม่สร้างเอกสารซ้ำ
     error ของ AP ใด ๆ rollback ทั้งการเรียก จึงเรียกซ้ำได้เสมอเมื่อทำค้างกลางทาง
     ปฏิเสธ 422 เมื่อสวิตช์ปิด (AP_AUTO_FROM_GRN_SETUP_INCOMPLETE) หรือ GRN ไม่อยู่ในสถานะที่
     วางบิลได้ (GRN_NOT_AP_POSTABLE); 404 GRN_NOT_FOUND
```

ข้ามโดยไม่มีร่องรอย: สวิตช์ปิด หรือสถานะวางบิลไม่ได้ (`draft` หรือ GRN `saved` ใน FIFO) เพราะ AP ไม่รันใน transaction ของการรับของอีกแล้ว inventory account mapping ที่ขาดหรืองวด AP ที่ปิด **จึงไม่ rollback การรับของ** — GRN ยังเป็น committed และความล้มเหลวถูกรายงานเป็น `ap_post.failed` (และ `ap_post_pending`) ความล้มเหลวที่ไม่มี code ใน catalog ของตัวเองคืนเป็น `GRN_AP_AUTO_POST_FAILED` (HTTP 500 ใน catalog แต่ส่งมาในคำตอบ 200); gateway แปล `ap_post.message` ตามภาษาของคำขอ (`localizeGrnApPost`)

### 2.1 Routes (gateway `application/ap-invoice/ap-invoice.controller.ts` และ `application/good-received-note-ap/`)

| Route | Line | ทำอะไร |
|---|---|---|
| `POST api/:bu_code/good-received-notes/:grn_id/post-to-ap` | `good-received-note-ap.controller.ts:63` | **Post (หรือ post ซ้ำ) GRN ไป AP เรียกซ้ำได้** — ทำให้ AP ตรงกับสภาพปัจจุบันของ GRN ใน transaction เดียวภายใต้ row lock; HTTP 200 `{ id, grn_no, action, created, voided[], ap_invoices[] }` (`action` = `created` / `reissued` / `voided` / `unchanged`); guard `goodReceivedNote.postToAp`, ไม่มี `@Permission` แบบ static (ปุ่มบน FE แสดงให้ผู้ถือ `procurement.goods_received_note.commit`) |
| `POST api/:bu_code/good-received-notes/:grn_id/ap-invoice` | `:119` | **alias ที่ deprecated** ของการเรียกข้างบน (คงไว้ให้ client เก่าใช้ได้) HTTP 201, guard `goodReceivedNote.createApInvoice`; frontend ไม่เรียกแล้ว |
| `GET` / `GET :id` / `GET :id/previous-stages` / `GET :id/reference-candidates` | `:89` / `:134` / `:181` / `:228` | list, รายละเอียด, ขั้น workflow สำหรับ dialog ส่งกลับ และเอกสาร CN/DN/deposit ที่ invoice นี้นำไปหักกลบได้ |
| `POST` / `PUT :id` / `DELETE :id` | `:275` / `:314` / `:358` | สร้างด้วยมือ (`doc_type` `invoice`, `debit_note`, `credit_note`, `deposit`); update และ delete ทำได้เฉพาะ draft; การแก้ invoice `grn_auto` ถูกปฏิเสธ (`AP_INVOICE_IMMUTABLE`) |
| `POST :id/submit` | `:401` | `@Permission({ 'accounting.ap': ['view'] })` — ผู้ที่ไม่มีสิทธิ์เข้าโมดูลสั่ง post ฉบับร่างไม่ได้ |
| `POST :id/approve` / `review` / `reject` | `:449` / `:495` / `:543` | action ของ workflow (`enum_workflow_type.ap_invoice`; `review` = ส่งกลับ, `reject` = void); ไม่มี `@Permission` แบบ static |
| `POST :id/void` | `:594` | void draft หรือ reverse invoice ที่โพสต์แล้ว; `@Permission({ 'accounting.ap': ['void'] })` แบบ static |

AP controller มี `KeycloakGuard` + `PermissionGuard`; route ที่ไม่มี `@Permission` ของตัวเองจะผ่าน guard (`ap-invoice.controller.ts:54-66`) — `void` กับ `submit` เป็นข้อยกเว้นที่ถูก gate ด้วย permission วิธี RPC `grnCandidates` / `createFromGrn` ยังอยู่ใน `micro-business` แต่ gateway ไม่เปิด route ให้แล้ว (contract ระบุ `restTodo` ทั้งคู่): picker แบบ draft หลายรายการเดิมถูกแทนด้วย route ต่อ GRN ข้างบน

### 2.2 กฎที่บังคับเมื่อดึงบรรทัด GRN

| กฎ | Error (`packages/error-catalog`) | อยู่ที่ |
|---|---|---|
| GRN อยู่ใน **สถานะที่วางบิลได้** — `committed` และ `saved` ด้วยเมื่อใช้ต้นทุนเฉลี่ย (`getApBillableGrnStatuses(calculation_method)`: `average`, `average_per_location` → `saved` + `committed`; `fifo` และวิธีที่ไม่รู้จัก → `committed`) — ไม่ถูกลบ, `post_type = ap` (GRN แบบ `cash` และ `consignment` จึงออก invoice ไม่ได้) | `AP_GRN_NOT_COMMITTED` (422, ข้อความระบุแล้วว่า saved นับเมื่อใช้ต้นทุนเฉลี่ย); `GRN_NOT_AP_POSTABLE` บน post-to-AP | `checkGrnItems` (`ap-invoice.service.ts`), ด่านของ post-to-AP, รายการ candidate ของ create-from-GRN, การตรวจ line-source ของ writer และการตรวจ GRN-source ตอน AP post — ทุกจุดอ่านจาก map เดียว |
| ทุกรายการใช้ vendor และสกุลเงินเดียวกัน | `AP_VENDOR_CURRENCY_MISMATCH` (422) | เหมือนกัน |
| `remaining = received_qty - Σ matched_qty` ของบรรทัดที่ยังใช้งานบนเอกสารอื่นที่ไม่ void ต้องมากกว่า 0 | `AP_GRN_OVER_MATCHED` (422) | `grnLines :774`; ตรวจซ้ำตอน submit/post พร้อม row lock (`checkGrnSources`, `ap-invoice.posting.ts:171`) |
| สินค้ามี account mapping แบบ `inventory` (`tb_product_account_code_mapping` ดูที่สินค้าก่อน แล้วค่อย item group) | `AP_INVOICE_LINE_INVALID` ("no inventory account mapping for product ...") | `resolveProductAccount` |
| เลขที่ invoice ของ vendor ไม่ซ้ำต่อ vendor ในบรรดาเอกสารที่ยังใช้งานและไม่ void; invoice auto ใช้เลขจาก GRN (`resolveGrnVendorInvoiceNo`) | `AP_VENDOR_INVOICE_NO_DUPLICATE` (409) | partial index `apinvoice_vendor_invoice_no_u` |
| GL period ของ `doc_date` เปิดอยู่ **และ** (ตั้งแต่ 2026-12-01, BE `ba0e73b75` / `b8183291b` / `3ff9f02a3`) **งวดของโมดูล AP** ของงวดนั้นเปิดอยู่ — แถว `tb_gl_period_module` ที่ `module = ap`, `status = open` มีแถวลูกรายโมดูลเฉพาะงวดปกติ 1–12; การค้นหาไม่ดูงวด 13 | `GL_PERIOD_NOT_OPEN` (ไม่มีงวด GL หรือปิด/ล็อกอยู่); `AP_PERIOD_NOT_OPEN` (409, งวดโมดูล AP ปิดหรือไม่มีแถว) | ตรวจทั้งสองอย่างตอน **submit** (`ap-invoice.service.ts:937`, ไม่ล็อก) และอีกครั้งภายใน transaction ของ **post** โดยล็อกแถวงวด GL `FOR UPDATE` (`resolvePostingPeriodState`, `gl/gl-period/gl-period-module.ts`; `ap-invoice.posting.ts:413`) |
| (เฉพาะ `grn_auto`) ยอดรวม AP เท่ายอดรวมรายการของ GRN | `grnTotalViolation` | ข้ามเมื่อมีรายการที่เคย match แล้ว — ส่วนที่เหลือไม่ตรงกับตัวเลขของ GRN อีกต่อไป (`ap-invoice.service.ts`, `createAndPostFromGrnInTx`) |
| (เฉพาะ `grn_auto`) แก้/void จากฝั่ง AP ไม่ได้ | `AP_INVOICE_IMMUTABLE` | `ap-invoice.service.ts:172` (ด่าน update), `:454` (ด่าน void) |

แต่ละบรรทัดของ invoice เก็บต้นทางไว้ใน `tb_ap_invoice_detail_source` (`good_received_note_id`, `grn_no`, `good_received_note_detail_item_id`, `matched_qty`, `grn_unit_price`, `matched_amount`, `variance_amount`) `variance_amount = line net - round2(matched_qty x grn_unit_price)` คือส่วนต่างราคาระหว่าง invoice กับใบรับของ (`ap-invoice.writer.ts`) ราคาต่อหน่วยบนบรรทัด from-GRN เริ่มต้นเป็น `received_price` ของ GRN และ VAT profile เป็น `tax_profile_id` ของรายการ GRN

## 3. Voucher ที่โพสต์

เมื่ออนุมัติขั้นสุดท้าย ตอน `submit` เมื่อ BU ไม่มี AP workflow — และทันทีใน transaction ของ post-to-AP เองสำหรับ invoice `grn_auto` — `ApInvoicePosting.postInTx` (`ap-invoice.posting.ts:280`) สร้างบรรทัดด้วย `buildInvoiceJvLines` (`ap-invoice.logic.ts:423`) แล้วส่งให้ `GlSubledgerPostingService.postFromSource` ใน **transaction เดียวกัน** กับการเปลี่ยนสถานะ:

| บรรทัด | บัญชี | จำนวนเงิน (สกุลเงินฐาน) |
|---|---|---|
| Dr | `dr_chart_of_accounts_id` ของบรรทัด (บัญชี inventory จาก mapping) | `base_net_amount` |
| Dr | `vat_chart_of_accounts_id` ของบรรทัด หรือ `gl_setting.input_vat_account_id` | `base_vat_amount` |
| Cr | `cr_chart_of_accounts_id` ของบรรทัด (บัญชี AP ของ vendor หรือ `ap_control_account_id`) | `base_total_amount` |

Credit note กลับทุกด้าน; deposit เดบิต `advance_deposit_account_id` แทนและไม่มี VAT บรรทัดที่จำนวนเงินเป็นศูนย์ถูกข้าม voucher เป็น idempotent ต่อ (`source`, `source_ref_type`, `source_ref_id`) - unique index `gljvheader_source_ref_u` - และ prefix เริ่มต้นคือ `gl_setting.ap_jv_prefix_id` แล้วจึง `auto_jv_prefix_id` หาก period ปิดอยู่หรือขาด setting key (`GL_SETTING_ACCOUNT_MISSING`) การอนุมัติทั้งหมดจะ rollback และลองใหม่ได้

ผลข้างเคียงตอนโพสต์: สร้างเรกคอร์ด `tb_ap_invoice_tax` (`tax_status = pending`, `expiry_claim_date = invoice_date + 6 months`; credit note เก็บจำนวนเงินติดลบ; ถ้าไม่มีบรรทัดใดมี VAT เรกคอร์ดจะถูกลบ) และ reference (การหักกลบ credit note / deposit) ถูกนำไปใช้

**สิ่งที่ไม่ทำ:** ไม่โพสต์ *Dr inventory / Cr GR-IR* ตอนรับของ ไม่เปรียบเทียบราคา invoice กับ cost layer และไม่เปลี่ยน `tb_inventory_transaction_cost_layer` - ดังนั้นส่วนต่างราคา (`variance_amount`) ไม่เคยตีมูลค่าสต๊อกใหม่ สินทรัพย์ inventory ถูกเดบิตที่ราคา **invoice** ไม่ใช่ที่ต้นทุน GRN

## 4. ฝั่ง GRN ตอบสนองอย่างไร

| พฤติกรรม | Source |
|---|---|
| `GET good-received-note/:id` คืน `ap_invoices` (ยังใช้งาน ไม่ void ไม่ถูกลบ — แต่ละใบ `{ id, doc_no, doc_status, doc_source, gl_jv_id, gl_jv_no, void_gl_jv_id, has_live_payment }`), `ap_invoices_voided` (invoice `grn_auto` ที่ void แล้วของ GRN สำหรับแท็บ Journal Voucher), สถานะสวิตช์ `ap_auto_from_grn` และฟิลด์ที่คำนวณอีกสองตัว (ด้านล่าง) ส่วน **คำตอบของ post-to-AP** แสดง `ap_invoices` **โดยไม่มี** `void_gl_jv_id` (เป็น null เสมอสำหรับใบที่ยังไม่ void, BE `e01c6e0d5`) | `good-received-note.service.ts`; `good-received-note.ap-link.ts`; `good-received-note-ap.logic.ts` `toPostToApInvoice` |
| **`ap_post_pending`** — สวิตช์เปิดและ post-to-AP ยังมีสิ่งที่ต้องเขียน: GRN ที่วางบิลได้มีจำนวนรับที่ไม่อยู่บน invoice ใด หรือ invoice auto ที่เลข / วันที่ / credit term ไม่ตรงกับหัวใบแล้ว คำนวณจากสภาพปัจจุบันทุกครั้งที่อ่าน ไม่เก็บอะไรไว้ จึงไม่ค้าง (post อัตโนมัติที่ล้ม, GRN ที่ commit ตอนสวิตช์ปิด และหัวใบที่แก้หลังออก invoice แสดงผลเหมือนกัน) ขับแถบเตือน + ปุ่ม Retry บน FE | `good-received-note-ap.pending.ts` (`isGrnApPostPending`) |
| **`ap_post_unmapped_products`** — สินค้าใน GRN ที่ไม่มีบัญชี inventory ให้ AP ลง Dr (mapping ของสินค้าก่อน ไม่มีใช้ของ item group; code ต้องอยู่ใน chart of accounts) พร้อม `item_group_*` ส่งมาสำหรับ GRN แบบ AP ขณะที่ AP ยังต้องวางบิลใบนี้ — **ก่อน** ถึงสถานะที่วางบิลได้ (ผู้ใช้ผูกบัญชีก่อน commit) และขณะ `ap_post_pending` — และว่างเมื่อ AP ทันแล้ว ใช้ resolver เดียวกับตัวสร้างบรรทัดของ AP (`resolveInventoryAccountIds`) รายการนี้จึงตรงกับบรรทัดที่ post-to-AP จะล้มพอดี | `good-received-note-ap.unmapped.ts`; `common/account-code/inventory-account.resolver.ts` |
| **Post อัตโนมัติ**: หลัง **save, commit, approve และ update** สำเร็จ controller ของ micro-business รัน `autoPostToAp` (ไม่ throw) และคำตอบแนบ `ap_post`; ข้ามเมื่อสวิตช์ปิดหรือสถานะวางบิลไม่ได้ | `good-received-note.controller.ts`; `good-received-note-ap.logic.ts:autoPostToAp` |
| การ commit GRN `post_type = ap` **ไม่** สร้าง invoice ใน transaction ของ commit อีกแล้ว; `commit` / `approve` / `update` หัวใบก็ไม่ void หรือ re-issue invoice auto อีก — ทั้งหมดเป็นหน้าที่ของ post-to-AP (BE `31812b32e`, `cf18b9ed4`) | `good-received-note.logic.ts`, `.service.ts` |
| การแก้ข้อเท็จจริงของ vendor invoice (`invoice_no`, `invoice_date`, key credit-term) บน GRN ที่ **committed** ปล่อย invoice auto ที่ล้าสมัยและยังไม่จ่ายไว้ จนกว่า post อัตโนมัติที่ตามหลังการแก้ (หรือ retry ด้วยมือ) จะ **void แล้วสร้างใหม่**; `post_type` ap→อื่น void ทั้งหมดและไม่ออกใหม่; อื่น→ap ออกใหม่สำหรับส่วนที่เหลือ | `planGrnApSync` (`good-received-note-ap.plan.ts`) |
| การอัปเดต GRN ที่ **committed** ซึ่งอยู่บน invoice ที่ *คนสร้าง* และยังใช้งานถูกปฏิเสธด้วย `GRN_AP_LINKED_NOT_EDITABLE` (400); บน invoice auto ที่ **จ่ายแล้ว** (มี payment ที่ไม่ void รวม draft) ด้วย `GRN_AP_PAID_NOT_EDITABLE` — ก่อนกฎ header-only ทำงาน | `findApLinkLock` (`good-received-note.ap-link.ts`) |
| **GRN saved ที่ AP วางบิลแล้ว (ต้นทุนเฉลี่ย, ใหม่ 2026-12)** เมื่อมี AP invoice ที่ยังใช้งานวางบิล GRN `saved` ใบนั้น ใบจะถูกถือแบบเดียวกับ committed: ล็อกจาก AP แบบเดียวกัน และ **แก้ได้เฉพาะ key ของหัวใบ** (`GRN_AP_LINKED_HEADER_ONLY`, 400 — อนุญาต: `post_type`, credit term, เลข / วันที่ใบแจ้งหนี้, วันครบกำหนด, note, description) เพราะ post-to-AP ออกใบใหม่ตามหัวใบ แต่ไม่ตามบรรทัดที่เปลี่ยน; **void และ reject ถูกปฏิเสธ** ขณะที่มี AP invoice ที่ยังใช้งานวางบิลอยู่ (`GRN_AP_LINKED_NOT_VOIDABLE`, 400 — ต้อง void AP invoice ก่อน) ทั้งสองการตรวจรันซ้ำภายใน transaction ที่เขียน หลังเขียนหัวใบ ซึ่งถือ row lock เดียวกับที่ post-to-AP ใช้ | `findApBilledSavedEditViolation`, `assertGrnFreeOfApInvoices` |
| GRN ที่ committed และไม่มี AP invoice ยังเปลี่ยนได้เฉพาะข้อเท็จจริงของ vendor invoice (`invoice_no`, `invoice_date`, `invoice_f`, `payment_due_date`, ฟิลด์ credit-term, `description`, `note`, `post_type`); อย่างอื่นคือ `GRN_COMMITTED_HEADER_ONLY` | `HEADER_EDITABLE_KEYS` |
| หน้าจอ GRN ปิดการแก้ไขเมื่อ GRN เป็น committed และ `ap_invoices` ไม่ว่าง | `carmen-frontend/routes/procurement/goods-receive-note/grn-header.tsx` (`apLocked`) |
| **Frontend (2026-12)**: toast เตือนเมื่อ `ap_post.status = failed` ของคำตอบ (พร้อมเหตุผลที่แปลแล้ว); `GrnApPostBanner` (`ap_post_pending`, ทุกแท็บ) มีปุ่ม **Retry** (`POST …/post-to-ap`; toast สำเร็จตาม `action`: voided / up to date / created); แท็บ Journal Voucher ไม่มีปุ่ม "Create AP Invoice" อีกแล้ว แต่แสดง `GrnApUnmappedNotice` — สินค้าที่ไม่มีบัญชี inventory จัดกลุ่มตาม item group แต่ละกลุ่มลิงก์ไปหน้าหมวด (`/product-management/category?search=<รหัส item group>`) และสินค้าที่ไม่มี item group ลิงก์ไปหน้าสินค้า | `grn-ap-post-banner.tsx`, `use-grn-form-actions.ts`, `grn-journal-tab.tsx`, `grn-ap-unmapped-notice.tsx` |
| การ void AP invoice (draft: ลบ/void ตรง ๆ; posted: reversal voucher) คืนปริมาณที่จับคู่ไว้ - `checkGrnSources` และ lock query ไม่สนเอกสาร `void` | `ap-invoice.posting.ts`, `voidPostedInTx` |
| การ void GRN เอง: GRN ที่ **committed** void ไม่ได้เลย (`GRN_COMMITTED_NOT_VOIDABLE` — การถอยใบที่ลงบัญชีแล้วยังไม่มี); GRN ที่ **saved** void ได้เฉพาะเมื่อไม่มี AP invoice ที่ยังใช้งานวางบิลอยู่ (`GRN_AP_LINKED_NOT_VOIDABLE`) | `good-received-note.service.ts` |

ดู [good-receive-note](/th/inventory/good-receive-note) สำหรับสถานะของ GRN และ `post_type`

## 5. การ Void

Draft ถูก void ในที่เดิม (tax record ถูก void) invoice ที่ **posted** ถูก void ด้วย reversal voucher ผ่าน facade (`reverseBySource`) โดยมีเงื่อนไขตามลำดับ: ไม่มี payment voucher ที่ยังใช้งาน (`AP_INVOICE_HAS_PAYMENT`, 409), ไม่มีเอกสารอื่นนำไปหักกับมัน (`AP_INVOICE_IS_REFERENCED`, 409) และ GL period **และ** งวดโมดูล AP ของวันที่ void เปิดอยู่ (`GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN`; ล็อกแถวงวด, `ap-invoice.posting.ts:908`) invoice **`grn_auto`** void ได้เฉพาะจากฝั่ง GRN (`voidPostedFromGrnInTx`, `ap-invoice.service.ts:341`) — ฝั่ง AP จะตอบ `AP_INVOICE_IMMUTABLE`; post-to-AP จะ void มันเมื่อข้อเท็จจริงของหัวใบ GRN เปลี่ยน (รันอัตโนมัติหลังการแก้ หรือด้วย retry) การ void/reverse ของหน้าจอ GL เองปฏิเสธ voucher เดียวกันนี้ (`isSubledgerVoucher`, `gl-posting.service.ts:79`): ให้ void **AP invoice** ไม่ใช่ journal voucher

## 6. การ export ข้อมูลเดียวกันสู่ภายนอก (อ่านอย่างเดียว, pull)

แยกจากการโพสต์ micro-business สร้างข้อมูล Dr/Cr **ตามคำขอ** จากเอกสาร inventory เพื่อระบบบัญชีภายนอก ไม่มีสิ่งใดถูกเขียนลง `tb_gl_jv_*`

| Endpoint (`apps/backend-gateway/src/external-api/`) | เอกสาร | รูปแบบ |
|---|---|---|
| `GET api/ext/v1/ap-invoices` | `GRN`, `CN` (final และ voided) | เรกคอร์ด vendor-invoice หนึ่งบรรทัดต่อรายการที่รับ/คืน ระบุบัญชีตามบทบาท (`debit_*` inventory, `ap_*` เจ้าหนี้) พร้อมจำนวนภาษี; จำนวนเงิน CN เป็นบวก (กลับด้านตาม `doc_type`); บัญชี input-VAT เป็นหน้าที่ของระบบภายนอก |
| `GET api/ext/v1/gl-journals` | `SR`, `SI`, `SO` (final และ voided ที่เคลื่อนไหวสต๊อก) | journal Dr/Cr ที่สมดุลหนึ่งใบต่อเอกสาร; เอกสารที่ไม่เคลื่อนไหวสต๊อกถูกตัดออก |

Query: `date_from`, `date_to` (รวมปลายทาง, ไม่เกิน 366 วัน), `doc_types` ที่ไม่บังคับ, `date_field` (`document` เป็นค่าเริ่มต้น หรือ `updated` สำหรับ incremental sync), `page`, `perpage` (1-200, ค่าเริ่มต้น 50) การยืนยันตัวตนใช้ API key ต่อ BU (`x-client-id` / `x-client-secret`, `BuApiKeyGuard`) ไม่ใช่ Keycloak; BU มาจาก key บัญชีมาจาก `tb_account_mapping` เท่านั้น (migration `20261014100100_account_mapping`: `mapping_type` `AP` สำหรับ `grn`/`cn`, `GL` สำหรับ `adjustment`/`sr_in`/`sr_out`, คีย์ด้วย location x product item group; ดู [chart-of-account-mapping](/th/inventory/master-data/chart-of-account-mapping)) - สังเกตว่านี่เป็นคนละตารางกับ `tb_product_account_code_mapping` ที่ route AP-invoice-from-GRN ใน § 2 ใช้; บรรทัดที่หาบัญชีไม่ได้จะถูกคืนพร้อม `unmapped: true` และรายการ `issues` แทนที่จะล้มเหลว Builders: `micro-business/src/inventory/accounting-export/builders/{grn.ap-builder,cn.ap-builder,sr.builder,stock-adjustment.builder}.ts` เอกสารหนึ่งใบปรากฏใน endpoint เดียวจากสองตัวเท่านั้น GRN builder ตัดรายการที่ location แบบ consignment, ถือ `cash` เป็น AP และตัด GRN แบบ `consignment` ออกทั้งหมด

## 7. Edge Cases

| # | สถานการณ์ | ผลที่คาดหวัง | Source |
|---|---|---|---|
| 1 | AP invoice ใบที่สองดึงรายการ GRN ที่ invoice ใบแรก (แม้เป็น draft) จับคู่ไปแล้ว | `matchedQtyByItem` นับทุกเอกสารที่ไม่ void และไม่ถูกลบ ดังนั้นการออก invoice ได้เฉพาะปริมาณที่เหลือ หรือ `AP_GRN_OVER_MATCHED` เมื่อไม่เหลือ; submit/post ตรวจซ้ำภายใต้ row lock (`FOR NO KEY UPDATE`, เรียงตาม id) การ submit พร้อมกันจึงเรียงลำดับ | `grnLines :774`, `checkGrnSources :171` |
| 2 | รายการ GRN ไม่มี inventory account mapping | post-to-AP ปฏิเสธและ **การรับของไม่ถูกกระทบ**: GRN ยังเป็น committed (หรือ saved), `ap_post.failed` + `ap_post_pending` และแท็บ Journal Voucher แสดงรายการสินค้านั้น (`ap_post_unmapped_products` ซึ่งแสดงตั้งแต่ **ก่อน** commit) ผูกบัญชีแล้วกด Retry; invoice ที่สร้างด้วยมือใส่ `dr_chart_of_accounts_id` ตรง ๆ แทนได้ | `grnLines`, `resolveInventoryAccountIds`, `findGrnApUnmappedProducts` |
| 3 | GRN เป็น `cash` หรือ `consignment` | ไม่ถูกออก invoice auto เลย; route ต่อ GRN ตอบ `GRN_NOT_AP_POSTABLE`; `createFromGrn` ระดับ RPC ตอบ `AP_GRN_NOT_COMMITTED` | `checkGrnItems` |
| 4 | แก้ข้อเท็จจริงของ vendor invoice บน GRN ที่ committed ขณะที่มี invoice `grn_auto` อยู่ | PATCH เองสำเร็จ; post อัตโนมัติที่ตามมา void invoice auto ที่ยังไม่จ่ายแล้วสร้างใหม่ (`action = reissued`) ถ้ามี payment ที่ยังใช้งานจะ void ไม่ได้ (`AP_INVOICE_HAS_PAYMENT`) — การแก้ GRN ยังถูกบันทึก, รายงาน `ap_post.failed` และ `ap_post_pending` ค้างเป็น true จนกว่าจะจัดการ payment | `planGrnApSync`, `voidPostedFromGrnInTx` |
| 5 | แก้บรรทัดของ GRN ที่ committed หลังจาก AP invoice ที่ *คนสร้าง* (แม้เป็น draft) ดึงไปแล้ว | `GRN_AP_LINKED_NOT_EDITABLE`; ต้อง void/ลบ invoice ก่อน | `findActiveApInvoicesForGrn` นับทุก invoice ที่ไม่ void และไม่ถูกลบ |
| 6 | submit หรืออนุมัติตอนที่ GL period หรือเฉพาะงวดโมดูล AP ปิดอยู่ | `GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN` (409); submit ถูกปฏิเสธตั้งแต่ต้น การอนุมัติ rollback และ invoice คงสถานะ `in_review` | `ap-invoice.service.ts:937`, `periodError`, doc comment ของ `approve` |
| 7 | void GL voucher ของ AP invoice จากหน้าจอ journal | `GL_JV_IMMUTABLE`; ให้ void invoice แทน | `isSubledgerVoucher` |
| 8 | void invoice ที่โพสต์แล้วและมี payment | `AP_INVOICE_HAS_PAYMENT` | `voidPostedInTx` |
| 9 | ราคา invoice ต่างจากราคา GRN | เก็บเป็น `variance_amount`; มูลค่าสต๊อกไม่เปลี่ยน ledger ถือราคา invoice | `ap-invoice.writer.ts:567` |
| 10 | commit GRN เมื่อ `ap_auto_from_grn` เปิดแต่ GL period ปิดอยู่ **หรือ GL period เปิดแต่งวดโมดูล AP ปิด** | **commit สำเร็จ** (สต๊อก สถานะ GRN และตัวเลข PO เป็นอันสิ้นสุด); การ post AP ล้มด้วย `GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN` (409) และรายงานเป็น `ap_post.failed` หน้า GRN แสดงแถบ retry เปิดงวดแล้วกด Retry *(ก่อน BE `31812b32e` / 2026-12-07 การ commit ทั้งใบ abort แทน)* | `good-received-note-ap.logic.ts` |
| 11 | เรียก `post-to-ap` สองครั้ง | ครั้งที่สองพบว่าฝั่ง AP ตรงอยู่แล้ว → 200 `action = unchanged` ไม่สร้างเอกสารใหม่ (ก่อน 2026-12-07 การเรียก `…/ap-invoice` ครั้งที่สองถูกปฏิเสธ 422 `AP_GRN_OVER_MATCHED`) | `planGrnApSync`, `createAndPostFromGrnInTx` |
| 12 | แก้หรือ void invoice `grn_auto` จากหน้าจอ AP | `AP_INVOICE_IMMUTABLE` — เปลี่ยนได้ผ่าน GRN เท่านั้น | `ap-invoice.service.ts:172,454` |
| 13 | แก้ `invoice_no` / `invoice_date` / credit term ของ GRN ที่ committed ขณะที่งวดโมดูล AP ของวันที่ใบแจ้งหนี้ (หรือวันที่ void) ปิดอยู่ | การแก้ GRN ถูกบันทึก; การ void / re-issue ล้มด้วย `AP_PERIOD_NOT_OPEN` (หรือ `GL_PERIOD_NOT_OPEN`) ภายใน post-to-AP ซึ่ง rollback เฉพาะ transaction **ของมันเอง** — invoice auto เดิมยัง posted และ `ap_post_pending` ยังเป็น true | `voidPostedFromGrnInTx` → `ap-invoice.posting.ts`, `planGrnApSync` |
| 14 | เรียก post-to-AP สองครั้งพร้อมกัน (post อัตโนมัติหลังแก้ + Retry ด้วยมือ) | แถว GRN ถูกล็อก `FOR UPDATE` (ชื่อตารางระบุ schema, BE `31812b32e` — lock เดิมที่ไม่ระบุ schema หาแถวไม่เจอบน pgBouncer) สองการเรียกจึงเรียงกันทำ ครั้งหลังเห็น invoice ของครั้งแรกและตอบ `unchanged` | `lockBillableGrn` |
| 15 | BU ที่ใช้ต้นทุนเฉลี่ย: save GRN | GRN `saved` วางบิลได้ เมื่อสวิตช์เปิด AP invoice จึงถูกสร้างทันทีหลัง **save**; จากนั้น GRN แก้ได้เฉพาะหัวใบและ void หรือ reject ไม่ได้จนกว่า invoice นั้นจะถูก void | `getApBillableGrnStatuses`, `GRN_AP_LINKED_HEADER_ONLY`, `GRN_AP_LINKED_NOT_VOIDABLE` |
| 16 | BU แบบ FIFO: save GRN | วางบิลไม่ได้ — `autoPostToAp` คืน `skipped`; AP invoice จะปรากฏหลัง commit เท่านั้น | `getApBillableGrnStatuses` |

## 8. ข้อค้นพบในโค้ด (ยังไม่ได้แก้)

- **ข้อควรระวังของ edge case 11 (2026-12-07):** alias `POST …/ap-invoice` ที่ deprecated ตอนนี้รัน post-to-AP แบบเดียวกัน ดังนั้นบน GRN ที่ไม่เหลืออะไรจะตอบ `unchanged` (HTTP 201 จาก alias) ไม่ใช่ `422 AP_GRN_OVER_MATCHED` ตามที่ Swagger เดิมระบุ; `AP_GRN_OVER_MATCHED` ยังคุมเส้นทาง AP invoice ที่สร้างด้วยมือ
- **`GRN_AP_AUTO_POST_FAILED` อยู่ใน catalog เป็น HTTP 500** แต่ถูกส่งมาในคำตอบ 200 เท่านั้น (`ap_post.message`); client ที่แมป `http_status` ของ catalog เป็น status ของคำตอบจะผิด
- **`ap_post_pending` อาจเป็น true ตลอดสำหรับ GRN ที่ AP วางบิลไม่ได้เลย** — เช่น GRN `post_type = ap` ที่วางบิลได้ใน BU ที่ขาด inventory account mapping ถาวร แถบเตือนและรายการสินค้าที่ยังไม่ผูกบัญชีจะค้างจนกว่าจะผูก ไม่มีทางปิดแถบ มีแต่แก้ mapping หรือเปลี่ยน `post_type`

- **`enum_gl_jv_source.inventory` ยังคงไม่มีผู้เขียน** - ฝั่งรับของใน ledger มีอยู่ผ่าน route AP นี้และ export ใน § 6 เท่านั้น
- **ข้อค้นพบเดิมเรื่อง "ไม่มี AP-link guard ตอน void GRN" หมดไปแล้ว:** GRN ที่ committed void ไม่ได้อีกเลย (`GRN_COMMITTED_NOT_VOIDABLE`, `good-received-note.service.ts:2738-2743`) และ GRN ตอนนี้ void/ออก invoice `grn_auto` ของตัวเองเมื่อหัวใบถูกแก้เสียเอง
- **Bruno ตามทันแล้ว (BR `758dca4`, 2026-12-01):** ไฟล์ `GET-grn-candidates` / `POST-from-grn` ของ route ที่ gateway ไม่เปิดแล้วถูกย้ายไป `_archived/2026-12-01/_uncategorized/ap-invoice/` และ route ต่อ GRN มี sample ของตัวเองแล้ว (§ 9)

## 9. อ้างอิง

- **Backend:** `../carmen-turborepo-backend/apps/micro-business/src/ap/ap-invoice/` (`ap-invoice.service.ts`, `ap-invoice.posting.ts`, `ap-invoice.logic.ts`, `ap-invoice.writer.ts`, `ap-invoice.validation.ts`); `.../gl/gl-subledger-posting/gl-subledger-posting.service.ts`; `.../inventory/good-received-note/` (`good-received-note-ap.logic.ts` post-to-AP, `.plan.ts`, `.pending.ts`, `.unmapped.ts`, `good-received-note.ap-link.ts`) + `common/helpers/ap-billable-grn-statuses.ts` + `common/account-code/inventory-account.resolver.ts`; `.../inventory/accounting-export/`
- **Gateway:** `apps/backend-gateway/src/application/ap-invoice/ap-invoice.controller.ts`; `application/good-received-note-ap/good-received-note-ap.controller.ts` (`POST :grn_id/post-to-ap :63`, `POST :grn_id/ap-invoice :119` ที่ deprecated), `application/good-received-notes/` (`localizeGrnApPost` สำหรับ `ap_post.message`); `apps/backend-gateway/src/external-api/{ap-invoice,gl-journal}/`; query schemas `packages/rpc-contract/src/schemas/accounting-export-query.ts`
- **API contracts (Bruno):** `../carmen-turborepo-backend-bruno/collections/carmen-inventory/procurement/good-received-note/POST-create-ap-invoice-procurement-good-received-note.bru` (`POST …/good-received-notes/:good_received_note_id/ap-invoice`, body `{}`; docs ระบุการปฏิเสธ 422 `AP_GRN_OVER_MATCHED`, `GRN_NOT_AP_POSTABLE`, `AP_AUTO_FROM_GRN_SETUP_INCOMPLETE`); หน้าจอ AP อยู่ใต้ `_uncategorized/ap-invoice/`
- **ประตูงวด:** `apps/micro-business/src/gl/gl-period/gl-period-module.ts` (`resolvePostingPeriodState`, `periodError`); migration `20261201120000_gl_period_module` (`tb_gl_period_module`, enum `enum_accounting_module` `ap/ar/asset` และ `enum_gl_period_module_status` `open/closed`; backfill แถวเป็น `closed` เมื่องวด GL ปิดหรือล็อกอยู่)
- **Prisma:** `packages/prisma-shared-schema-tenant/prisma/schema.prisma` - `tb_ap_invoice :7173` (รวม `source_grn_id`), `tb_ap_invoice_detail :7260`, `tb_ap_invoice_detail_source :7352`, `tb_ap_invoice_reference :7372`, `tb_ap_invoice_tax :7392`, `enum_ap_invoice_doc_type :275`, `enum_ap_invoice_status :282`, `enum_ap_invoice_source :292` (`grn_auto`); migration `20260923060040_accounting_foundation_ap`, `20261105090000_ap_invoice_source_grn_auto`
- **E2E:** `../carmen-frontend-e2e/tests/805-ap-from-grn.spec.ts` (invoice auto หลัง commit, mapping, ตรวจ JV — comment หัวไฟล์ยังเขียนว่า "inside the commit's own transaction"; ผลที่สังเกตได้คือมี invoice เมื่อ `commit` ตอบกลับ ไม่เปลี่ยน แต่ตอนนี้ถูกสร้างโดย transaction แยกของ post-to-AP), `801-ap-invoice.spec.ts` (หน้าจอ AP)
- **เกี่ยวข้อง:** [GL Posting และรอยต่อกับ Inventory](/th/inventory/general-ledger/gl-posting), [good-receive-note](/th/inventory/good-receive-note), [credit-note](/th/inventory/purchase-order/credit-note)
