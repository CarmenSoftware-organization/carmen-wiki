---
title: AP Invoice จาก GRN (AP Invoice from GRN)
description: AP invoice ที่สร้างจากบรรทัด GRN ที่ commit แล้ว: candidates, matched_qty, voucher Dr inventory / Dr input VAT / Cr AP, การล็อกแก้ไข GRN และการ export Dr/Cr ภายนอกแยกต่างหาก
published: true
date: '2026-12-02T13:22:10.000Z'
tags: general-ledger, accounts-payable, grn, inventory, carmen-software
editor: markdown
dateCreated: '2026-10-27T00:00:00.000Z'
---

# AP Invoice จาก GRN

> **At a Glance**
> **ข้อสรุป (backend `dea0b6e2c`, 2026-11-27):** เมื่อ `gl_setting.ap_auto_from_grn` เปิด GRN **โพสต์ด้วยตัวเองแล้ว** — การ commit GRN `post_type = ap` จะสร้างและโพสต์ AP invoice ของมัน (`doc_source = grn_auto`, `source_grn_id`) **ภายใน transaction ของการ commit**; เมื่อสวิตช์ปิด ledger ถูกเข้าถึงหลังจากนั้นอีกหนึ่งขั้น ด้วย **`POST …/good-received-notes/:grn_id/ap-invoice`** (ปุ่ม "Create AP Invoice" ภายหลัง) ทั้งสองทางข้าม workflow ของ AP และโพสต์ voucher หนึ่งใบ (`source = ap`, `source_ref_type = ap_invoice`) ผ่าน subledger facade; builder แบบ draft เดิม `POST api/:bu_code/ap-invoice/from-grn` หมด route บน gateway แล้ว &nbsp;·&nbsp; **ทิศทางการพึ่งพา:** บรรทัด GRN คือ *ต้นทาง*; AP invoice บันทึกว่าจับคู่แต่ละบรรทัดไปแล้วเท่าใด (`tb_ap_invoice_detail_source.matched_qty`) และ GRN ที่อยู่บน AP invoice ที่ยังใช้งานอยู่จะแก้ไขไม่ได้อีก &nbsp;·&nbsp; **สต๊อกและต้นทุนไม่ถูกแตะ:** ไม่มีสิ่งใดที่นี่เขียน `tb_inventory_transaction*` หรือ cost layer; invoice สร้างเพียงเจ้าหนี้ &nbsp;·&nbsp; **UI:** รายการ/รายละเอียด AP invoice เป็นของจริง (`/accounts-payable/invoice`, e2e `801`); หน้าจอ GRN เองแสดง invoice ที่ผูกไว้และ action "Create AP Invoice" &nbsp;·&nbsp; **Permission:** `accounting.ap` (licence feature); `void` และ `submit` ถือ `@Permission` แบบ static บน AP controller; invoice `grn_auto` ถูกล็อกจากฝั่ง AP (`AP_INVOICE_IMMUTABLE`)

## 1. ขอบเขต

หน้านี้บันทึกฟีเจอร์ accounts-payable **เฉพาะส่วนที่ใช้ GRN** และส่วนที่ฝั่ง GRN ตอบสนอง voucher การจ่าย AP, การชำระ withholding tax, AR invoice/receipt, dashboard AP/AR และมุมมอง aged-payables เป็นฟีเจอร์บัญชีที่ไม่มีจุดสัมผัสกับ inventory จึงมีเพียงแถวสรุปในหน้าแรก [General Ledger](/th/inventory/general-ledger) และที่เหลือให้ดูที่ source (`apps/micro-business/src/ap/ap-payment/`, `.../ar/`)

## 2. โฟลว์ที่เกี่ยวกับ inventory

```
GRN commit (post_type = ap), เปิด gl_setting.ap_auto_from_grn
        |
        v  ภายใน transaction ของการ commit (runAtomic), หลังสต๊อกเดินแล้ว:
  AP invoice ถูกสร้างและ post ทันที (doc_type = invoice, doc_source = grn_auto, source_grn_id)
     หนึ่งบรรทัดต่อรายการ GRN ที่ยังไม่ถูก match (received_qty - ที่ match แล้ว)
     Dr account = inventory account mapping (product, then item group)
     Cr account = vendor.ap_chart_of_accounts_id, else gl_setting.ap_control_account_id
     ไม่มี workflow ของ AP - post ทันที; ยอดรวม AP ต้องเท่ายอดรายการของ GRN
        |
        v  voucher Dr inventory + Dr input VAT / Cr AP, tax record, GRN lines locked

GRN ที่ commit ก่อนเปิดสวิตช์ (หรือสวิตช์ปิด):
        |
        v  POST good-received-notes/:grn_id/ap-invoice  (ปุ่ม "Create AP Invoice")
  invoice + การ post แบบเดียวกันข้างบน เฉพาะส่วนที่ยังไม่มี invoice ใดผูก
  ปฏิเสธ 422 เมื่อไม่เหลืออะไรให้ออก (AP_GRN_OVER_MATCHED), GRN ไม่ใช่แบบ
  AP (GRN_NOT_AP_POSTABLE) หรือสวิตช์ปิด (AP_AUTO_FROM_GRN_SETUP_INCOMPLETE)
```

### 2.1 Routes (gateway `application/ap-invoice/ap-invoice.controller.ts` และ `application/good-received-notes/`)

| Route | Line | ทำอะไร |
|---|---|---|
| `POST api/:bu_code/good-received-notes/:grn_id/ap-invoice` | `good-received-notes.controller.ts:1696` | สร้างและ post AP invoice (พร้อม JV) ของ GRN ภายหลัง — เฉพาะปริมาณที่ยังไม่มี invoice ผูก; permission `goodReceivedNote.createApInvoice` |
| `GET` / `GET :id` / `GET :id/previous-stages` / `GET :id/reference-candidates` | `:89` / `:134` / `:181` / `:228` | list, รายละเอียด, ขั้น workflow สำหรับ dialog ส่งกลับ และเอกสาร CN/DN/deposit ที่ invoice นี้นำไปหักกลบได้ |
| `POST` / `PUT :id` / `DELETE :id` | `:275` / `:314` / `:358` | สร้างด้วยมือ (`doc_type` `invoice`, `debit_note`, `credit_note`, `deposit`); update และ delete ทำได้เฉพาะ draft; การแก้ invoice `grn_auto` ถูกปฏิเสธ (`AP_INVOICE_IMMUTABLE`) |
| `POST :id/submit` | `:401` | `@Permission({ 'accounting.ap': ['view'] })` — ผู้ที่ไม่มีสิทธิ์เข้าโมดูลสั่ง post ฉบับร่างไม่ได้ |
| `POST :id/approve` / `review` / `reject` | `:449` / `:495` / `:543` | action ของ workflow (`enum_workflow_type.ap_invoice`; `review` = ส่งกลับ, `reject` = void); ไม่มี `@Permission` แบบ static |
| `POST :id/void` | `:594` | void draft หรือ reverse invoice ที่โพสต์แล้ว; `@Permission({ 'accounting.ap': ['void'] })` แบบ static |

AP controller มี `KeycloakGuard` + `PermissionGuard`; route ที่ไม่มี `@Permission` ของตัวเองจะผ่าน guard (`ap-invoice.controller.ts:54-66`) — `void` กับ `submit` เป็นข้อยกเว้นที่ถูก gate ด้วย permission วิธี RPC `grnCandidates` / `createFromGrn` ยังอยู่ใน `micro-business` แต่ gateway ไม่เปิด route ให้แล้ว (contract ระบุ `restTodo` ทั้งคู่): picker แบบ draft หลายรายการเดิมถูกแทนด้วย route ต่อ GRN ข้างบน

### 2.2 กฎที่บังคับเมื่อดึงบรรทัด GRN

| กฎ | Error (`packages/error-catalog`) | อยู่ที่ |
|---|---|---|
| GRN เป็น `committed`, ไม่ถูกลบ, `post_type = ap` (GRN แบบ `cash` และ `consignment` จึงออก invoice ไม่ได้) | `AP_GRN_NOT_COMMITTED` (422); `GRN_NOT_AP_POSTABLE` บน route ต่อ GRN | `checkGrnItems` (`ap-invoice.service.ts:1893`) |
| ทุกรายการใช้ vendor และสกุลเงินเดียวกัน | `AP_VENDOR_CURRENCY_MISMATCH` (422) | เหมือนกัน |
| `remaining = received_qty - Σ matched_qty` ของบรรทัดที่ยังใช้งานบนเอกสารอื่นที่ไม่ void ต้องมากกว่า 0 | `AP_GRN_OVER_MATCHED` (422) | `grnLines :774`; ตรวจซ้ำตอน submit/post พร้อม row lock (`checkGrnSources`, `ap-invoice.posting.ts:171`) |
| สินค้ามี account mapping แบบ `inventory` (`tb_product_account_code_mapping` ดูที่สินค้าก่อน แล้วค่อย item group) | `AP_INVOICE_LINE_INVALID` ("no inventory account mapping for product ...") | `resolveProductAccount` |
| เลขที่ invoice ของ vendor ไม่ซ้ำต่อ vendor ในบรรดาเอกสารที่ยังใช้งานและไม่ void; invoice auto ใช้เลขจาก GRN (`resolveGrnVendorInvoiceNo`) | `AP_VENDOR_INVOICE_NO_DUPLICATE` (409) | partial index `apinvoice_vendor_invoice_no_u` |
| GL period ของ `doc_date` เปิดอยู่ **และ** (ตั้งแต่ 2026-12-01, BE `ba0e73b75` / `b8183291b` / `3ff9f02a3`) **งวดของโมดูล AP** ของงวดนั้นเปิดอยู่ — แถว `tb_gl_period_module` ที่ `module = ap`, `status = open` มีแถวลูกรายโมดูลเฉพาะงวดปกติ 1–12; การค้นหาไม่ดูงวด 13 | `GL_PERIOD_NOT_OPEN` (ไม่มีงวด GL หรือปิด/ล็อกอยู่); `AP_PERIOD_NOT_OPEN` (409, งวดโมดูล AP ปิดหรือไม่มีแถว) | ตรวจทั้งสองอย่างตอน **submit** (`ap-invoice.service.ts:937`, ไม่ล็อก) และอีกครั้งภายใน transaction ของ **post** โดยล็อกแถวงวด GL `FOR UPDATE` (`resolvePostingPeriodState`, `gl/gl-period/gl-period-module.ts`; `ap-invoice.posting.ts:413`) |
| (เฉพาะ `grn_auto`) ยอดรวม AP เท่ายอดรวมรายการของ GRN | `grnTotalViolation` | ข้ามเมื่อมีรายการที่เคย match แล้ว — ส่วนที่เหลือไม่ตรงกับตัวเลขของ GRN อีกต่อไป (`ap-invoice.service.ts`, `createAndPostFromGrnInTx`) |
| (เฉพาะ `grn_auto`) แก้/void จากฝั่ง AP ไม่ได้ | `AP_INVOICE_IMMUTABLE` | `ap-invoice.service.ts:172` (ด่าน update), `:454` (ด่าน void) |

แต่ละบรรทัดของ invoice เก็บต้นทางไว้ใน `tb_ap_invoice_detail_source` (`good_received_note_id`, `grn_no`, `good_received_note_detail_item_id`, `matched_qty`, `grn_unit_price`, `matched_amount`, `variance_amount`) `variance_amount = line net - round2(matched_qty x grn_unit_price)` คือส่วนต่างราคาระหว่าง invoice กับใบรับของ (`ap-invoice.writer.ts`) ราคาต่อหน่วยบนบรรทัด from-GRN เริ่มต้นเป็น `received_price` ของ GRN และ VAT profile เป็น `tax_profile_id` ของรายการ GRN

## 3. Voucher ที่โพสต์

เมื่ออนุมัติขั้นสุดท้าย ตอน `submit` เมื่อ BU ไม่มี AP workflow — และทันทีใน transaction ของการ commit GRN เองสำหรับ invoice `grn_auto` — `ApInvoicePosting.postInTx` (`ap-invoice.posting.ts:280`) สร้างบรรทัดด้วย `buildInvoiceJvLines` (`ap-invoice.logic.ts:423`) แล้วส่งให้ `GlSubledgerPostingService.postFromSource` ใน **transaction เดียวกัน** กับการเปลี่ยนสถานะ:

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
| `GET good-received-note/:id` คืน `ap_invoices` (ยังใช้งาน ไม่ void ไม่ถูกลบ — แต่ละใบ `{ id, doc_no, doc_status, doc_source, gl_jv_id, gl_jv_no, void_gl_jv_id, has_live_payment }`), `ap_invoices_voided` (invoice `grn_auto` ที่ void แล้วของ GRN นี้ สำหรับแท็บ Journal Voucher) และสถานะสวิตช์ `ap_auto_from_grn` | `good-received-note.service.ts:406-417`; `good-received-note.ap-link.ts:224,365` |
| การ commit GRN `post_type = ap` เมื่อ `ap_auto_from_grn` เปิด สร้าง + post invoice ของมันใน transaction เดียวกัน | `good-received-note.logic.ts:234,405` → `createAndPostFromGrnInTx` |
| การแก้ข้อเท็จจริงของ vendor invoice บน GRN ที่ **committed** (`invoice_no`, `invoice_date`, key credit-term — `AP_REISSUE_HEADER_KEYS`) จะ void invoice `grn_auto` ทุกใบที่ยังไม่ถูกจ่ายแล้วออกใหม่ใน transaction ของการ update; `post_type` ap→อื่น void ทุกใบโดยไม่สร้างใหม่; อื่น→ap สร้างสำหรับส่วนที่เหลือ | `planGrnApReissue` (`good-received-note.ap-link.ts:81`), ใช้ที่ `good-received-note.service.ts:2055,2402` |
| การอัปเดต GRN ที่ **committed** ซึ่งอยู่บน invoice ที่ *คนสร้าง* และยังใช้งานถูกปฏิเสธด้วย `GRN_AP_LINKED_NOT_EDITABLE` (400, "... already on AP invoice {doc_nos} ...") **ก่อน** กฎ header-only ทำงาน | `good-received-note.ap-link.ts:122-153`; เรียกจาก `update` |
| GRN ที่ committed และไม่มี AP invoice ยังเปลี่ยนได้เฉพาะข้อเท็จจริงของ vendor invoice (`invoice_no`, `invoice_date`, `invoice_f`, `payment_due_date`, ฟิลด์ credit-term, `description`, `note`, `post_type`); อย่างอื่นคือ `GRN_COMMITTED_HEADER_ONLY` | `HEADER_EDITABLE_KEYS` (`good-received-note.ap-link.ts:19`) |
| หน้าจอ GRN ปิดการแก้ไขเมื่อ GRN เป็น committed และ `ap_invoices` ไม่ว่าง | `carmen-frontend/routes/procurement/goods-receive-note/grn-header.tsx:72-74` (`apLocked`) |
| การ void AP invoice (draft: ลบ/void ตรง ๆ; posted: reversal voucher) คืนปริมาณที่จับคู่ไว้ - `checkGrnSources` และ lock query ไม่สนเอกสาร `void` | `ap-invoice.posting.ts:171`, `voidPostedInTx :341` |
| การ void GRN เอง: GRN ที่ **committed** void ไม่ได้เลย (`GRN_COMMITTED_NOT_VOIDABLE` — การถอยใบที่ลงบัญชีแล้วยังไม่มี) ข้อกังวลปี 2026-10-27 เรื่องการ void GRN ใต้ invoice ที่ post แล้วจึงหมดไป | `good-received-note.service.ts:2738-2743` |

ดู [good-receive-note](/th/inventory/good-receive-note) สำหรับสถานะของ GRN และ `post_type`

## 5. การ Void

Draft ถูก void ในที่เดิม (tax record ถูก void) invoice ที่ **posted** ถูก void ด้วย reversal voucher ผ่าน facade (`reverseBySource`) โดยมีเงื่อนไขตามลำดับ: ไม่มี payment voucher ที่ยังใช้งาน (`AP_INVOICE_HAS_PAYMENT`, 409), ไม่มีเอกสารอื่นนำไปหักกับมัน (`AP_INVOICE_IS_REFERENCED`, 409) และ GL period **และ** งวดโมดูล AP ของวันที่ void เปิดอยู่ (`GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN`; ล็อกแถวงวด, `ap-invoice.posting.ts:908`) invoice **`grn_auto`** void ได้เฉพาะจากฝั่ง GRN (`voidPostedFromGrnInTx`, `ap-invoice.service.ts:341`) — ฝั่ง AP จะตอบ `AP_INVOICE_IMMUTABLE`; GRN จะ void มันให้เองเมื่อข้อเท็จจริงของหัวใบเปลี่ยน การ void/reverse ของหน้าจอ GL เองปฏิเสธ voucher เดียวกันนี้ (`isSubledgerVoucher`, `gl-posting.service.ts:79`): ให้ void **AP invoice** ไม่ใช่ journal voucher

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
| 2 | รายการ GRN ไม่มี inventory account mapping | การออก invoice ต่อ GRN ปฏิเสธ (commit ล้มไปด้วยเมื่อเป็น `grn_auto`); invoice ที่สร้างด้วยมือระบุ `dr_chart_of_accounts_id` เองได้แทน | `grnLines`, `resolveProductAccount` |
| 3 | GRN เป็น `cash` หรือ `consignment` | ไม่ถูกออก invoice auto เลย; route ต่อ GRN ตอบ `GRN_NOT_AP_POSTABLE`; `createFromGrn` ระดับ RPC ตอบ `AP_GRN_NOT_COMMITTED` | `checkGrnItems` |
| 4 | แก้ข้อเท็จจริงของ vendor invoice บน GRN ที่ committed ขณะที่มี invoice `grn_auto` อยู่ | invoice auto ที่ยังไม่ถูกจ่ายถูก void และออกใหม่ใน transaction เดียวกับการ update; payment ที่ยังใช้งานบล็อกการ void (`AP_INVOICE_HAS_PAYMENT`) และการ update ล้ม | `planGrnApReissue`, `voidPostedFromGrnInTx` |
| 5 | แก้บรรทัดของ GRN ที่ committed หลังจาก AP invoice ที่ *คนสร้าง* (แม้เป็น draft) ดึงไปแล้ว | `GRN_AP_LINKED_NOT_EDITABLE`; ต้อง void/ลบ invoice ก่อน | `findActiveApInvoicesForGrn` นับทุก invoice ที่ไม่ void และไม่ถูกลบ |
| 6 | submit หรืออนุมัติตอนที่ GL period หรือเฉพาะงวดโมดูล AP ปิดอยู่ | `GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN` (409); submit ถูกปฏิเสธตั้งแต่ต้น การอนุมัติ rollback และ invoice คงสถานะ `in_review` | `ap-invoice.service.ts:937`, `periodError`, doc comment ของ `approve` |
| 7 | void GL voucher ของ AP invoice จากหน้าจอ journal | `GL_JV_IMMUTABLE`; ให้ void invoice แทน | `isSubledgerVoucher` |
| 8 | void invoice ที่โพสต์แล้วและมี payment | `AP_INVOICE_HAS_PAYMENT` | `voidPostedInTx` |
| 9 | ราคา invoice ต่างจากราคา GRN | เก็บเป็น `variance_amount`; มูลค่าสต๊อกไม่เปลี่ยน ledger ถือราคา invoice | `ap-invoice.writer.ts:567` |
| 10 | commit GRN เมื่อ `ap_auto_from_grn` เปิดแต่ GL period ปิดอยู่ **หรือ GL period เปิดแต่งวดโมดูล AP ปิด** | การ commit GRN ทั้งหมด abort (`GL_PERIOD_NOT_OPEN` หรือ `AP_PERIOD_NOT_OPEN` 409 ยกขึ้นจากการออก AP) — สต๊อก สถานะ GRN invoice และ voucher rollback พร้อมกัน; GRN ค้างที่ `saved` | `good-received-note.logic.ts:234` |
| 11 | เรียก route สร้างต่อ GRN ซ้ำ | ครั้งที่สองไม่เหลืออะไรให้ออก → 422 `AP_GRN_OVER_MATCHED` | description ของ Swagger `good-received-notes.controller.ts:1696` |
| 12 | แก้หรือ void invoice `grn_auto` จากหน้าจอ AP | `AP_INVOICE_IMMUTABLE` — เปลี่ยนได้ผ่าน GRN เท่านั้น | `ap-invoice.service.ts:172,454` |
| 13 | แก้ `invoice_no` / `invoice_date` / credit term ของ GRN ที่ committed ขณะที่งวดโมดูล AP ของวันที่ใบแจ้งหนี้ (หรือวันที่ void) ปิดอยู่ | การ void / ออกใหม่ล้มด้วย `AP_PERIOD_NOT_OPEN` (หรือ `GL_PERIOD_NOT_OPEN`) และ `PATCH` ของ GRN ทั้งหมด rollback; invoice อัตโนมัติเดิมยัง posted อยู่ | `voidPostedFromGrnInTx` → `ap-invoice.posting.ts:908`, `planGrnApReissue` |

## 8. ข้อค้นพบในโค้ด (ยังไม่ได้แก้)

- **`enum_gl_jv_source.inventory` ยังคงไม่มีผู้เขียน** - ฝั่งรับของใน ledger มีอยู่ผ่าน route AP นี้และ export ใน § 6 เท่านั้น
- **ข้อค้นพบเดิมเรื่อง "ไม่มี AP-link guard ตอน void GRN" หมดไปแล้ว:** GRN ที่ committed void ไม่ได้อีกเลย (`GRN_COMMITTED_NOT_VOIDABLE`, `good-received-note.service.ts:2738-2743`) และ GRN ตอนนี้ void/ออก invoice `grn_auto` ของตัวเองเมื่อหัวใบถูกแก้เสียเอง
- **Bruno ตามทันแล้ว (BR `758dca4`, 2026-12-01):** ไฟล์ `GET-grn-candidates` / `POST-from-grn` ของ route ที่ gateway ไม่เปิดแล้วถูกย้ายไป `_archived/2026-12-01/_uncategorized/ap-invoice/` และ route ต่อ GRN มี sample ของตัวเองแล้ว (§ 9)

## 9. อ้างอิง

- **Backend:** `../carmen-turborepo-backend/apps/micro-business/src/ap/ap-invoice/` (`ap-invoice.service.ts`, `ap-invoice.posting.ts`, `ap-invoice.logic.ts`, `ap-invoice.writer.ts`, `ap-invoice.validation.ts`); `.../gl/gl-subledger-posting/gl-subledger-posting.service.ts`; `.../inventory/good-received-note/good-received-note.ap-link.ts` (+ `.logic.ts` เส้นทาง commit); `.../inventory/accounting-export/`
- **Gateway:** `apps/backend-gateway/src/application/ap-invoice/ap-invoice.controller.ts`; `application/good-received-notes/good-received-notes.controller.ts` (`POST :grn_id/ap-invoice :1696`); `apps/backend-gateway/src/external-api/{ap-invoice,gl-journal}/`; query schemas `packages/rpc-contract/src/schemas/accounting-export-query.ts`
- **API contracts (Bruno):** `../carmen-turborepo-backend-bruno/collections/carmen-inventory/procurement/good-received-note/POST-create-ap-invoice-procurement-good-received-note.bru` (`POST …/good-received-notes/:good_received_note_id/ap-invoice`, body `{}`; docs ระบุการปฏิเสธ 422 `AP_GRN_OVER_MATCHED`, `GRN_NOT_AP_POSTABLE`, `AP_AUTO_FROM_GRN_SETUP_INCOMPLETE`); หน้าจอ AP อยู่ใต้ `_uncategorized/ap-invoice/`
- **ประตูงวด:** `apps/micro-business/src/gl/gl-period/gl-period-module.ts` (`resolvePostingPeriodState`, `periodError`); migration `20261201120000_gl_period_module` (`tb_gl_period_module`, enum `enum_accounting_module` `ap/ar/asset` และ `enum_gl_period_module_status` `open/closed`; backfill แถวเป็น `closed` เมื่องวด GL ปิดหรือล็อกอยู่)
- **Prisma:** `packages/prisma-shared-schema-tenant/prisma/schema.prisma` - `tb_ap_invoice :7173` (รวม `source_grn_id`), `tb_ap_invoice_detail :7260`, `tb_ap_invoice_detail_source :7352`, `tb_ap_invoice_reference :7372`, `tb_ap_invoice_tax :7392`, `enum_ap_invoice_doc_type :275`, `enum_ap_invoice_status :282`, `enum_ap_invoice_source :292` (`grn_auto`); migration `20260923060040_accounting_foundation_ap`, `20261105090000_ap_invoice_source_grn_auto`
- **E2E:** `../carmen-frontend-e2e/tests/805-ap-from-grn.spec.ts` (invoice auto ตอน commit, mapping, ตรวจ JV), `801-ap-invoice.spec.ts` (หน้าจอ AP)
- **เกี่ยวข้อง:** [GL Posting และรอยต่อกับ Inventory](/th/inventory/general-ledger/gl-posting), [good-receive-note](/th/inventory/good-receive-note), [credit-note](/th/inventory/purchase-order/credit-note)
