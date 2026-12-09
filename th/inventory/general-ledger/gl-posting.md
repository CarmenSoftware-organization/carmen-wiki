---
title: GL Posting และรอยต่อกับ Inventory
description: journal voucher ไปถึง tb_gl_balance ได้อย่างไร (post/void/reverse/year-end), AP/AR subledger facade, lifecycle JV, cron gl_run_due และเหตุที่ไม่มีธุรกรรม inventory ใด post เข้า GL โดยตรง
published: true
date: 2026-12-09T12:00:00.000Z
tags: general-ledger, inventory, costing, carmen-software
editor: markdown
dateCreated: '2026-09-22T18:00:00.000Z'
---

# GL Posting และรอยต่อกับ Inventory

> **At a Glance**
> **ข้อสรุป (backend `dea0b6e2c`, 2026-11-27):** **ไม่มีโค้ด inventory post เข้า GL โดยตรง** — ไม่มี stock-in/stock-out, credit note, store requisition, physical count, spot check, การเขียน cost layer หรือการปิดงวด inventory ใดที่สร้างหรือ post journal voucher และ `enum_gl_jv_source.inventory` ถูกประกาศไว้และไม่เคยถูกเขียน (§ 2) **แต่รอยต่อไม่ว่างอีกแล้ว:** เมื่อ `gl_setting.ap_auto_from_grn` เปิด **GRN ที่วางบิลได้จะถูก post เป็น AP invoice ผ่าน post-to-AP** (`doc_source = grn_auto`, post ตรงผ่าน `ApInvoicePosting`) — รันอัตโนมัติทันทีหลัง GRN save (ต้นทุนเฉลี่ย) / commit / approve / update ใน transaction **ของตัวเอง** ตั้งแต่ BE `31812b32e` / `cf18b9ed4` (2026-12-07; ก่อนหน้านั้นอยู่ใน transaction ของการ commit) และ retry ด้วย `POST …/good-received-notes/:grn_id/post-to-ap` (§ 2.5) — การเข้าถึง ledger ของการรับของ บันทึกไว้ที่ [AP Invoice from GRN](/th/inventory/general-ledger/ap-invoice-from-grn) ผู้เรียก subledger ที่ post ผ่าน **facade** ด้วย `source = ap` / `ar`: AP invoice, AP payment, AR invoice, AR receipt (§ 2.3) &nbsp;·&nbsp; **สิ่งที่มี:** `GlJvService` (CRUD ของ draft + workflow `gl_jv`, เลข `DRAFT-`, ส่งกลับ, reject = void), `GlPostingService` (post / void / reverse / close-year / reopen-year / run-due) และ `GlSubledgerPostingService` ทั้งหมดเขียน `tb_gl_balance` ภายใต้ advisory lock ต่อ (BU, ปีการเงิน) (§ 3-5) &nbsp;·&nbsp; **Cron:** `gl_run_due` ใน `micro-cronjobs` post voucher `scheduled` ที่ถึงกำหนดและ fire auto-reversal ที่ถึงกำหนดต่อ BU; มัน **ไม่** สร้าง JV template (§ 6) &nbsp;·&nbsp; **ปฏิทิน:** `tb_gl_period` (13/ปี) และ `tb_inventory_period` (12/ปี) เป็นตารางที่ไม่เกี่ยวข้องกัน ไม่มี code path ระหว่างกัน (§ 8) &nbsp;·&nbsp; **UI / E2E:** ฟอร์ม JV, หน้า JV template, settings, AP invoice/payment และ AR invoice/receipt เรียก API จริง; dashboard เป็น mock (หน้าแรก § 4); e2e `810`/`811`/`820` ครอบคลุม lifecycle JV, template และ settings

## 1. ขอบเขต

หน้านี้ครอบคลุม General Ledger เฉพาะที่รอยต่อกับ inventory ตามการตัดสินใจของเจ้าของที่บันทึกไว้ที่ [หน้าแรก General Ledger](/th/inventory/general-ledger) § 1 มันตอบห้าคำถามที่นักพัฒนาหรือ tester ฝั่ง inventory จะถาม:

1. วันนี้มีอะไรใน inventory post เข้า GL ไหม? (§ 2 — ไม่มีโค้ด inventory ใดทำเอง; GRN ที่ commit post ผ่านเส้นทาง AP invoice ใน § 2.3 / § 2.5)
2. `gl-posting` ทำอะไรกับ `tb_gl_balance` เพื่อให้ผู้ post จาก inventory ในอนาคตรู้ contract? (§ 3)
3. lifecycle สถานะ JV และ workflow `gl_jv` เป็นอย่างไร? (§ 4–5)
4. cron `gl_run_due` trigger อะไร และ request `generate` / `generate-all-due` คืออะไร? (§ 6–7)
5. `tb_gl_period` คือสิ่งเดียวกับงวด inventory ไหม? (§ 8 — ไม่ใช่)

GL master data, budget, template ในตัวมันเอง และ trial balance อยู่นอกขอบเขต; ดูหน้าแรก § 1.1 ว่าอยู่ที่ไหน

## 2. ไม่มีโค้ด inventory→GL post เอง; การ commit GRN post ผ่าน AP invoice

### 2.1 grep ที่รัน (backend `dea0b6e2c`, 2026-11-27)

```
# identifier ของ GL ใด ๆ ภายใน service inventory และ procurement
grep -rn -E "gl[-_]posting|gl[-_]jv|tb_gl_|GlPosting|GlJv|journal" \
  apps/micro-business/src/inventory apps/micro-business/src/procurement
→ inventory/accounting-export/ (ชื่อ "GlJournal*" ของมันตรงกับ `journal`; มันเพียงอ่าน
  เอกสารและสร้างข้อมูล Dr/Cr - ไม่เคยเรียก gl/ ดู § 2.4)
  inventory/good-received-note/  (ตั้งแต่ 2026-11: helper ใน ap-link พก `gl_jv_id` /
  `void_gl_jv_id` ของ AP invoice auto ของ GRN และ logic ของ post-to-AP เรียก
  ApInvoiceService.createAndPostFromGrnInTx - มัน import service ของ AP ไม่ใช่ gl/
  ดู § 2.5)
  (ไม่มีอะไรใต้ procurement/)

# ทุกไฟล์นอก gl/ ที่เอ่ยชื่อตารางหรือ service ของ GL
grep -rl -E "tb_gl_|GlPosting|gl_jv|GlJv|GlSubledger" apps/micro-business/src apps/backend-gateway/src | grep -v -E "/gl/|/gl-|spec"
→ ap/ap-invoice/**, ap/ap-payment/**, ar/ar-invoice/**, ar/ar-receipt/**  (ผู้เรียก subledger, § 2.3)
  inventory/good-received-note/**  (AP invoice auto ตอน commit, § 2.5)
  master/chart-of-accounts, master/cost-center, master/lookup/lookup-registry.ts
  master/workflows/workflows.service.ts  (การ map gl_jv → tb_gl_jv_header)
  master/workflows/workflow-stage-role.helper.ts (:12-15, :44)
  master/running-code/const/running-code.const.ts  (`JOURNAL-VOUCHER`, เดิม `GL-JV`)
  common/activity/activity-registry.ts, common/enrichment/enrichment.map.generated.ts
  app.module.ts, authen/tenant_seed/**
  backend-gateway config_gl-jv-prefixes/**, route-config.ts, route-application.ts,
    application/{ap-invoice,ap-payment,ar-invoice,ar-receipt,good-received-notes}/**,
    application/lookup/lookup-catalog.ts

# ใครตั้งค่า source ของ voucher
grep -rn "enum_gl_jv_source\." apps/micro-business/src --include='*.ts' | grep -v spec
→ gl-jv.service.ts:404               source: enum_gl_jv_source.manual   (createInternal)
  gl-posting.service.ts:812, :991    source: enum_gl_jv_source.reversal
  gl-posting.service.ts:1303, :1511  source: enum_gl_jv_source.closing
  gl-jv-template.service.ts          source: enum_gl_jv_source[template.template_type]   (recurring|allocation|amortize)
  ap/ap-invoice/ap-invoice.posting.ts:293, ap/ap-payment/ap-payment.posting.ts:229   source: enum_gl_jv_source.ap
  ar/ar-invoice/ar-invoice.posting.ts:187, ar/ar-receipt/ar-receipt.posting.ts:278   source: enum_gl_jv_source.ar
  asset/asset-register/asset-register.posting.ts:145, asset/asset-depreciation/asset-depreciation.service.ts:376   source: enum_gl_jv_source.asset   (ตั้งแต่ 2026-12-04)
  (inventory, interface: ไม่เคยถูกเขียน)

# การปิดงวด inventory อ่านปฏิทิน GL ไหม?
grep -rn -iE "tb_gl_period|gl_period" apps/micro-business/src/inventory
→ 0 hit
```

### 2.2 ความหมาย

| event ของ inventory | เขียน voucher ไหม? | หลักฐาน |
|---|---|---|
| การ commit GRN (รวม FOC-to-stock, extra cost → landed cost) | **ใช่ เมื่อ `gl_setting.ap_auto_from_grn` เปิด** และ GRN เป็น `post_type = ap`: transaction ของการ commit จบด้วย voucher ของ AP invoice `grn_auto` ที่ post แล้ว (§ 2.5) เมื่อปิด → ไม่มี voucher ตอน commit จะออก invoice ภายหลังเท่านั้น (§ 2.3) | `good-received-note.logic.ts:234,405` เรียก `raiseAutoApInvoiceInTx` ภายใน `runAtomic` ของ commit/approve |
| Credit note (คืนเข้าสต๊อก / ตีราคาต้นทุนใหม่) | ไม่ | grep เดียวกัน; "การ post AP" บน [purchase-order/credit-note](/th/inventory/purchase-order/credit-note) ยังไม่ยืนยัน |
| Stock-in / stock-out `PATCH commit` | ไม่ | 0 hit ใน `inventory/stock-in`, `inventory/stock-out` |
| การจ่าย / โอนของ store requisition | ไม่ | 0 hit ใน `inventory/store-requisition` |
| variance ของ physical count / spot check | ไม่ | 0 hit ใน `inventory/physical-count*`, `inventory/spot-check*` |
| การเขียน cost layer (`tb_inventory_transaction_cost_layer`) | ไม่ | 0 hit ใน `inventory/inventory-transaction`, `inventory/costing` |
| การปิดงวด inventory (`POST /api/:bu_code/period-ends`) | ไม่ | `period-end.close-transaction.helper.ts` อ่าน/เขียนเฉพาะ `tb_inventory_period`; ไม่เคยแตะ `tb_gl_period` หรือ `tb_gl_jv_header` |

`enum_gl_jv_source` (schema `:4863`) สงวน `ap`, `ar`, `inventory`, `asset` และ `interface` ไว้ และ `tb_gl_jv_header.source_ref_type` / `source_ref_id` (schema `:4880`) ชี้กลับไปยังเอกสารต้นทาง ตั้งแต่งาน AP/AR ของ 2026-09 `ap` และ `ar` **ถูกเขียนแล้ว** (§ 2.3) และตั้งแต่ 2026-12-04 `asset` ก็ถูกเขียนด้วย (การ post Asset Register และ Depreciation Run โดยใช้ prefix จาก `gl_setting.asset_jv_prefix_id` — ดู [Fixed Asset](/th/inventory/fixed-asset)); ส่วน `inventory` และ `interface` ยังคงเป็น placeholder สำหรับอนาคตที่ไม่มีอะไรเติมค่าให้ หน้านี้ฉบับ 2026-09-22 ระบุว่า "AP/AR can post without going through the JV DTO" เป็นเจตนาที่ยังไม่ implement - ตอนนี้ implement แล้วเป็น `GlSubledgerPostingService`

**drift ของ carmen/docs** `../carmen/docs/app/inventory-management/inventory-transactions/BR-inventory-transactions.md:21,31,143,162,214` ("automatic integration with general ledger for all inventory movements", "variance posted to designated GL variance accounts", "return posts to GL (debit AP, credit Inventory)"), `../carmen/docs/inventory-management/period-end-process.md:135-136` ("GL posting verification", "period end journal entries") และ `../carmen/docs/store-requisitions/SR-API-JournalEntry-Endpoints.md` อธิบายพฤติกรรมที่ HEAD ไม่ได้ implement เอกสาร persona ของ e2e `../carmen-frontend-e2e/docs/persona-doc/System Process/tx-09-end-period-close.md:65,200` กล่าวซ้ำ claim เดียวกัน ("Finalized = variance adjustments posted to the General Ledger"); gate การปิดงวดที่ implement จริงคือสถานะของ physical-count ไม่ใช่การ post GL ([inventory/period-end](/th/inventory/inventory/period-end))

### 2.3 สิ่งที่ไปถึง ledger: subledger posting (ใหม่ตั้งแต่ 2026-09-22)

`GlSubledgerPostingService` (`gl/gl-subledger-posting/gl-subledger-posting.service.ts`) คือ "the one door subledgers use to reach the ledger" ผู้เรียกวันนี้: AP invoice (`ap-invoice.posting.ts:291`), AP payment voucher (`ap-payment.posting.ts:227`), AR invoice (`ar-invoice.posting.ts:185`) และ AR receipt (`ar-receipt.posting.ts:276`, ใหม่ 2026-11-24) Contract:

| กฎ | รายละเอียด |
|---|---|
| Idempotent ต่อ (`source`, `source_ref_type`, `source_ref_id`) | `postFromSource` คืน `already_posted: true` เฉพาะเมื่อ voucher ที่มีอยู่เป็น `posted`; ถ้าเป็น `draft` / `in_review` / `scheduled` จะได้ `GL_JV_IMMUTABLE` unique index `gljvheader_source_ref_u`; เมื่อแพ้ race จะ throw `P2002` ดิบของ Prisma ซ้ำ เพราะ Postgres transaction ถูก abort ไปแล้ว |
| Transaction เดียวกับเอกสาร | facade ทำงานภายใน `runAtomic` ของผู้เรียก; สถานะเอกสารและ voucher commit หรือ rollback ด้วยกัน ทุก error `Result` ต้องส่งให้ `abortWith(result)` (`tx-abort.ts`) เพราะ voucher แบบ draft อาจถูกเขียนไปแล้ว |
| Prefix | `input.prefix_id` หรือ `gl_setting.ap_jv_prefix_id` (AP) / `ar_jv_prefix_id` (AR) หรือ `auto_jv_prefix_id`; ไม่มีเลย → `GL_SETTING_ACCOUNT_MISSING` |
| เส้นทาง post | `GlJvService.createInternal` แล้ว `GlPostingService.postInTx` (validation, กฎ dimension และตัววางแผน `tb_gl_balance` เดียวกับ § 3) |
| Reversal | `reverseBySource` / `reverseInTx` สำหรับการ void ของเอกสารต้นทางเอง; หน้าจอของ GL ปฏิเสธ (§ 3.4) |

`gl_setting` (JSON ใน `tb_application_config`) ตอนนี้มี key บัญชี/prefix 16 ตัวนอกเหนือจาก `fiscal_year_start_month` และ `allow_post_to_closed_period`: `retained_earnings_account_id`, `reversal_prefix_id`, `auto_jv_prefix_id`, `ap_control_account_id`, `input_vat_account_id`, `wht_payable_account_id`, `advance_deposit_account_id`, `realized_fx_gain_account_id`, `realized_fx_loss_account_id`, `ap_jv_prefix_id`, `ar_control_account_id`, `output_vat_account_id`, `ar_jv_prefix_id`, key ของใบรับเงิน AR คือ `wht_receivable_account_id`, `bank_charge_account_id`, `customer_advance_account_id` (2026-11-24) บวกสวิตช์ `ap_auto_from_grn` (`GlSetting`, `gl-posting.service.ts:93-112`; ฟอร์ม settings ใน `routes/accounting/settings/gl-setting-value.ts`)

ผู้เรียกที่เกี่ยวกับ inventory คือ AP invoice: ดู [AP Invoice from GRN](/th/inventory/general-ledger/ap-invoice-from-grn) ว่าบรรทัด GRN ที่ commit แล้วกลายเป็น voucher `Dr inventory / Dr input VAT / Cr AP` ที่ post แล้วได้อย่างไร และการล็อกแก้ไข GRN ที่ตามมา ผู้เรียกอื่น (AP payment, AR invoice, AR receipt) ไม่แตะเอกสาร inventory

### 2.4 การ export ภายนอกไม่ใช่การ post

`apps/micro-business/src/inventory/accounting-export/` สร้าง **ข้อมูล** Dr/Cr สำหรับ GRN, CN, SR, SI และ SO ตามคำขอ (`GET api/ext/v1/ap-invoices`, `GET api/ext/v1/gl-journals`, ยืนยันตัวตนด้วย API key) มันอ่านเอกสาร inventory และตาราง account-mapping แล้วคืน JSON; ไม่เขียนแถว `tb_gl_*` ใด และไม่เรียก `gl/` ถ้อยคำ "journal" ของมันคือเหตุที่ `grep journal` แบบตรง ๆ ใต้ `inventory/` ไม่ได้ 0 - ดู [AP Invoice from GRN](/th/inventory/general-ledger/ap-invoice-from-grn) § 6

### 2.5 GRN ที่วางบิลได้ถูก post ไป AP โดย post-to-AP (ใหม่ 2026-11 แบบใน commit; ปรับ 2026-12-07, สวิตช์ `ap_auto_from_grn`)

การรับของไม่ต้องรอให้ใครสร้าง AP invoice ด้วยมืออีกต่อไป — แต่ตั้งแต่ 2026-12-07 ก็ไม่แบก AP invoice ไว้ใน transaction ของตัวเองด้วย `good-received-note.logic.ts` (commit / approve), `.service.ts` (save / update) และการ update หัวใบ ไม่สร้าง void หรือ re-issue อะไรบน AP อีก หลัง **save, commit, approve, update** ตัวใดตัวหนึ่งสำเร็จ controller ของ micro-business เรียก `GoodReceivedNoteApLogic.autoPostToAp` ซึ่งข้ามเว้นแต่สวิตช์เปิด **และ** สถานะ GRN วางบิลได้ตามต้นทุนของ BU (`getApBillableGrnStatuses`: FIFO → `committed`; `average` / `average_per_location` → `saved` + `committed`) แล้วรัน `postToAp` ใน **transaction ใหม่** (`runAtomic`, ล็อกแถว GRN `FOR UPDATE`) `postToAp` วางแผนจาก **สภาพปัจจุบัน** (`planGrnApSync`): void invoice auto ที่ยังไม่จ่ายซึ่งเลขที่ใบแจ้งหนี้ / วันที่ / จำนวนวัน credit term ไม่ตรงกับหัวใบแล้ว (หรือทุกใบเมื่อ `post_type` ไม่ใช่ `ap`) แล้วสร้างสำหรับจำนวนรับที่ยังไม่มี invoice ใดผูกผ่าน `ApInvoiceService.createAndPostFromGrnInTx(…, { onlyRemaining: true })` ซึ่งเขียน invoice (`doc_source = grn_auto`, `source_grn_id = grn id`), บังคับความซ้ำของเลขที่ invoice ของ vendor, บังคับว่ายอดรวม AP ต้องเท่ายอดรวมรายการของ GRN (ข้ามเมื่อ GRN ถูก match บางส่วนแล้ว) และ post ทันทีผ่าน `ApInvoicePosting.postInTx` — **ข้าม workflow ของ AP** error ใด ๆ ของ AP (`GL_PERIOD_NOT_OPEN`; `AP_PERIOD_NOT_OPEN` (409) เมื่องวด GL เปิดแต่งวดโมดูล AP — `tb_gl_period_module`, `module = ap` — ปิดอยู่; `AP_INVOICE_LINE_INVALID` เมื่อไม่มี inventory account mapping, …) จะ rollback **เฉพาะ transaction ของ post-to-AP**: สต๊อก สถานะ GRN และตัวเลข PO ยังอยู่ คำตอบแนบ `ap_post = failed` และ `GET` detail รายงาน `ap_post_pending`

Retry และตามให้ทัน: `POST api/:bu_code/good-received-notes/:grn_id/post-to-ap` รัน `postToAp` เดียวกัน (ปฏิเสธด้วย `AP_AUTO_FROM_GRN_SETUP_INCOMPLETE` เมื่อสวิตช์ปิด, `GRN_NOT_AP_POSTABLE` เมื่อสถานะวางบิลไม่ได้); เรียกซ้ำเมื่อไม่มีอะไรต้องทำจะตอบ `unchanged` path `…/ap-invoice` ที่ deprecated เป็น alias invoice `grn_auto` ถูกล็อกจากฝั่ง AP (`AP_INVOICE_IMMUTABLE`) — เฉพาะฝั่ง GRN เท่านั้นที่แก้หรือ void มันได้ รายละเอียด รูป voucher และ edge case: [AP Invoice from GRN](/th/inventory/general-ledger/ap-invoice-from-grn)

## 3. `gl-posting` ทำอะไร

`apps/micro-business/src/gl/gl-posting/` คือ **ผู้เขียนเพียงรายเดียวของ `tb_gl_balance`** (`gl-posting.service.ts` class header) gateway module `apps/backend-gateway/src/application/gl-posting/` เปิดมันเป็น `api/:bu_code/gl-posting` (`gl-posting.controller.ts:63`) หลัง `KeycloakGuard` + `PermissionGuard` resource `accounting.gl` (`:52`) RPC contract: `packages/rpc-contract/src/contracts/gl-posting.ts` (`post`, `void`, `reverse`, `close-year`, `reopen-year`, `run-due`)

### 3.1 Route

| Route | Permission | Body | Service |
|---|---|---|---|
| `POST api/:bu_code/gl-posting/:gl_jv_id/post` (`:128`) | `accounting.gl:post` | `{ post_at?: ISO datetime }` | `GlPostingService.post` (`:388`) → `postInTx` (`:423`) |
| `POST .../:gl_jv_id/void` (`:185`) | `accounting.gl:void` | `{ reason }` (บังคับ) | `voidJv` (`:663`) |
| `POST .../:gl_jv_id/reverse` (`:233`) | `accounting.gl:reverse` | `{ jv_date }` | `reverse` (`:791`); gateway คำนวณ `can_post = hasAllPermissions(accounting.gl:post)` เพิ่ม (`:115`) |
| `POST .../recalculate` (`:296`) | `accounting.gl:recalculate` | `{ fiscal_year }` | `GlBalanceService.recalculate` (`gl-balance.service.ts:60`) — สร้างทุกแถว `tb_gl_balance` ของปีใหม่จาก voucher ที่ post แล้ว โดยคง opening ของงวด 1 |
| `POST .../close-year` (`:349`) | `accounting.gl:close_year` | `{ fiscal_year }` | `closeYear` (`:1098`) |
| `POST .../reopen-year` (`:403`) | `accounting.gl:close_year` | `{ fiscal_year }` | `reopenYear` (`:1491`) |

Bruno: `_uncategorized/gl-posting/POST-{post,void-jv,reverse,recalculate,close-year,reopen-year}-gl-posting.bru` สังเกตว่าทุก sample response ใน Bruno ของ folder เหล่านี้เป็น placeholder ทั่วไป `{ "data": { "id": ... }, "status": 201 }`; envelope จริงคือ `{ id, jv_status }` (post/void), `{ id, jv_status, reversal_of_jv_id }` (reverse), `{ fiscal_year, closing_jv_id, carried_rows }` (close-year) และ `{ posted, reversed, skipped, failed[] }` (run-due)

### 3.2 Post

```
post(jvId, postAt?):
  header = tb_gl_jv_header + tb_gl_jv_detail (deleted_at null)
  require jv_status in {draft, in_review, scheduled}            -- else GL_JV_IMMUTABLE
  allowClosed = gl_setting.allow_post_to_closed_period == true
  TRANSACTION:
    lockJvNumbering(jv_id)                                       -- voucher advisory lock ก่อน (ลำดับตายตัว, 2026-11-25)
    if source = reversal and reversal_of_jv_id:
        lock แถวใบต้นทาง; ต้นทางต้อง posted และยังไม่ถูก reverse  -- else GL_JV_IMMUTABLE
    period = resolvePeriod(jv_date, is_adjustment)               -- :247
        -- is_adjustment=false → period_no ≤ 12 whose [start_at,end_at] covers jv_date
        -- is_adjustment=true  → period 13 (shares the last instant of period 12)
    if none → GL_PERIOD_NOT_OPEN
    pg_advisory_xact_lock(hashtext(...<bu>:<fiscal_year>))        -- lockFiscalYear :211, ก่อนการอ่านยอดคงเหลือใด ๆ
    if period.status != open and !allowClosed → GL_PERIOD_NOT_OPEN
    validateJvLines(lines, header.exchange_rate)                 -- validate ซ้ำตอน post (คงยอด base ที่เก็บไว้ตามเดิม)
    validateLineDimensions(lines, jv_date, asStored)             -- ข้ามสำหรับ source ∈ {closing, reversal, recurring, allocation, amortize}
    jv_no = ensureRealJvNo(...)                                  -- ออกเลขจริงหลัง year lock และการตรวจ ก่อนมีใครอ่าน jv_no
    totals = Σ base_debit, Σ base_credit
    if postAt > now:
        header ← { jv_status: scheduled, post_at, total_* }      -- ledger untouched
        return { id, jv_status: scheduled }
    header ← { jv_status: posted, gl_period_id, posted_at, posted_by_id,
               post_at: null, total_*,
               reverse_at: is_auto_reverse && !reverse_at ? firstDayOfNextPeriod : reverse_at }
    applyBalanceDeltas(period, groupDeltas(lines))               -- (ใน writePosting :556)
    return { id, jv_status: posted }
```

`post` โหลด voucher แล้วส่งต่อให้ `postInTx(tx, header, setting, postAt)` ซึ่ง AP/AR เรียกด้วยภายใน transaction ของตัวเอง (§ 2.3); ส่วนท้ายที่เขียน header และ `tb_gl_balance` คือ `writePosting` (`:556`) ลำดับ lock เป็นตายตัว — lock ของใบ, แถวใบต้นทางของใบกลับรายการ, lock ปีบัญชี, แล้วชุดเลข — เพราะ `GlJvService.approve` ถือ lock ของใบมาก่อนแล้วเมื่อเรียกเข้ามา (แก้ deadlock 2026-11-25, `gl-posting.service.ts:430-433`) `validateJvLines` (`gl-jv/gl-jv.validation.ts:39`): ทุกบรรทัดเป็นด้านเดียว (`debit > 0 XOR credit > 0`), ≥ 2 บรรทัด และ `Σ base_debit == Σ base_credit` (`gl-jv.logic.ts`), ทุกบัญชีมีอยู่ active และไม่ใช่ type `header` / `summary`, บัญชี `is_require_cost_center` มี `cost_center_id` และทุก cost center ที่ระบุ active Error: `GL_JV_NOT_BALANCED`, `GL_ACCOUNT_NOT_POSTABLE`, `GL_COST_CENTER_REQUIRED`, `GL_COST_CENTER_NOT_ALLOWED` ตั้งแต่ 2026-09 บรรทัดเดียวกันยังถูกตรวจตาม **กฎ accounting-dimension** (`tb_gl_account_dimension_rule.requirement` = `mandatory` / `optional` / `prohibited`, ค่าใน `tb_dimension_value`) ตอน submit และตอน post โดยตรวจตามที่เก็บไว้ ยกเว้น source `closing`, `reversal`, `recurring`, `allocation`, `amortize` (`DIMENSION_EXEMPT_SOURCES`, `gl-dimension.validator.ts:34`)

### 3.3 กติกาของยอดคงเหลือ (`gl-balance.logic.ts:78 planBalanceWrites`)

สำหรับแต่ละ key (`cost_center_id` หรือ nil-uuid, `chart_of_accounts_id`) ที่ voucher แตะ ภายในปีการเงิน:

```
net = Δdebit − Δcredit
rows = existing tb_gl_balance rows of this key in the fiscal year
1. row for period N exists      → bump: debit += Δdebit, credit += Δcredit
2. row does not exist           → insert: opening = closing(latest existing row BEFORE N)  or 0
                                   where closing(row) = opening + debit − credit   (never stored)
3. every existing row AFTER N   → opening += net
Rows after N that do not exist are NOT pre-created (rule 2 derives them later).
```

กติกาข้อ 3 คือเหตุผลที่ทุกการ mutate ledger ต้องเอา advisory lock ก่อน void และ reverse ใช้ planner ตัวเดิมพร้อม `negateDelta` (`:125`) opening ของงวดหลังจึงถูกเลื่อนกลับด้วย

### 3.4 Void และ reverse

| | Void (`:663`) | Reverse (`:791`) |
|---|---|---|
| เงื่อนไขก่อน | `jv_status == posted` และ `reversed_by_jv_id` เป็น null; `reason` ไม่ว่าง; **ไม่ใช่ subledger voucher** (`isSubledgerVoucher`: ตั้ง `source_ref_type` หรือ `source = ap` → `GL_JV_IMMUTABLE`; ให้ void เอกสารต้นทางแทน) | `jv_status == posted` และ `reversed_by_jv_id` เป็น null; ไม่ใช่ subledger voucher (ปฏิเสธเช่นเดียวกัน); `gl_setting.reversal_prefix_id` ตั้งไว้และ active; งวดเป้าหมายของ `jv_date` เปิด (หรือ `allow_post_to_closed_period`) |
| งวดที่ใช้ | งวดที่มันถูก post เข้าไป (`gl_period_id`) ไม่ใช่ resolve `jv_date` ใหม่ | `jv_date` ที่ผู้เรียกส่งมา |
| ผลต่อ ledger | delta ที่ negate แล้ว apply กับ `tb_gl_balance` | ต้นฉบับคงอยู่; voucher เงา (`source = reversal`, สลับ debit↔credit, `reversal_of_jv_id`) ถูกสร้างผ่าน `createInternal` และ post ผ่าน `post()` เมื่อ `can_post` มิฉะนั้นทิ้งไว้เป็น `draft` |
| ผลที่ header | `jv_status = void`, `void_at/by/reason`; `total_*` ไม่เปลี่ยน | ต้นฉบับได้ `reversed_by_jv_id` หลัง post สำเร็จ; partial unique `gljvheader_reversed_by_u` บล็อกการ reverse ครั้งที่สอง (→ `GL_JV_IMMUTABLE`) |

### 3.5 สิ้นปี (`closeYear :1098`, `assertYearClosable :1142`, `reopenYear :1491`)

เงื่อนไขก่อน: แถว `tb_gl_period` ปกติทั้ง 12 ของปีมีอยู่และเป็น `closed`/`locked`, งวด 13 เป็น `open`, ไม่มี voucher ของปีอยู่ใน `draft`/`in_review`/`scheduled` (`GL_YEAR_CLOSE_PENDING_JV`), งวด 1 ของปี+1 มีอยู่, `gl_setting.retained_earnings_account_id` และ `auto_jv_prefix_id` ตั้งไว้ จากนั้น: สร้าง closing voucher (`source = closing`, ลงวันที่ instant ของงวด 13, บรรทัด retained-earnings หนึ่งบรรทัด **ต่อ cost center**), post ผ่าน `post()`, ยก closing ของ asset/liability/equity ไปงวด 1 ของปี+1, lock ทุกงวด รันเป็นสาม transaction ต่อเนื่อง ไม่ใช่หนึ่ง (`:683-688` เบี่ยงจาก spec โดยตั้งใจ) `reopenYear` ถอน opening ที่ยกไปและถูกปฏิเสธเมื่อปีถัดไปมีกิจกรรมแล้ว

### 3.6 guard ใน DB

Migration `20260914030000_gl_core_jv_ledger:151-231` ติดตั้ง `gl_jv_posted_guard` (`BEFORE UPDATE/DELETE` บน `tb_gl_jv_header` และ `tb_gl_jv_detail`; body สร้างใหม่พร้อม `search_path` ชัดเจนใน `20260915010000_fix_gl_jv_guard_search_path`) เมื่อ header เป็น `posted` หรือ `void` แล้ว: hard delete โยน `GL_JV_IMMUTABLE`; การเปลี่ยนสถานะเดียวที่อนุญาตคือ `posted → void`; `deleted_at` อยู่ในชุดคอลัมน์ที่เปรียบเทียบ ดังนั้น **soft-delete เป็นไปไม่ได้**; เปลี่ยนได้เฉพาะ `reverse_at`, `reversed_by_jv_id`, `void_*`, `updated_*`, `doc_version`, `info`, `note` (header) และ `updated_*`/`doc_version`/`info`/`note`/ชื่อแบบ denormalise (detail) Prisma มองไม่เห็น trigger — tenant schema ที่สร้างจาก `schema.prisma` อย่างเดียวจะไม่มีมัน (comment ใน schema `:4738-4740`)

## 4. lifecycle สถานะ JV

`enum_jv_status` (schema `:136`; `in_review`, `scheduled`, `void` เพิ่มโดย `20260914030000_gl_core_jv_ledger:23-25`) ปรับใหม่เมื่อ 2026-11-25 (BE PR #1116, FE PR #737): ใบร่างถือ **เลข `DRAFT-NNNNNNNN`** และจะได้เลขจริง `<prefix>-<jv_no>` เฉพาะตอนออกจาก draft (submit เข้ารีวิว หรือตอน post); `reject` ตอนนี้ void ทั้งใบแทนการคืนเป็น draft; เพิ่ม action `review` ส่งใบกลับไปขั้นก่อนหน้าของ workflow; และ submit บน workflow ที่ **ไม่มีขั้นอนุมัติจะ post ทันที** แทนการค้าง `in_review` ที่ขั้นจบซึ่งไม่มีใครทำอะไรได้:

```
                 submit (workflow with approval stages; DRAFT- no → real no)   final approve, post_at empty/past
  draft ───────────────────────────────► in_review ─────────────────────────────────► posted
    ▲  ▲     submit (no matching gl_jv workflow, or one without an approval stage) ──► posted
    │  │                                        final approve, post_at future
    │  │                                   in_review ───────────────────────► scheduled
    │  └──── review = ส่งกลับ: ไปขั้น create → draft (คงเลขจริงไว้),
    │        │       ไปขั้นอนุมัติ → ยังเป็น in_review ที่ขั้นนั้น
    │  └──── reject (in_review → void — ทั้งใบ; ต้องมี reason)
    │  └──── void-draft (draft ที่มีเลขจริง → void; `POST :id/void-draft`)
    │  └──── unschedule (scheduled → draft; must be re-reviewed)
    │  └──── run-due: scheduled voucher that no longer validates → draft (+ tb_activity row)
    │                                                        run-due / post: post_at ≤ now
    │                                                    scheduled ───────────────► posted
    │
    └─ delete: draft only เฉพาะตอนที่ยังถือเลข `DRAFT-` เท่านั้น
              (soft-delete header + details, drop tb_gl_jv_template_run row)

  posted ── void (reason) ──► void                      (terminal; ledger backed out)
  posted ── reverse(jv_date) ─► posted + new voucher {source: reversal, reversal_of_jv_id}
  posted ── is_auto_reverse ─► reverse fired by run-due at reverse_at (default: first day of next period)
```

| การเปลี่ยน | โค้ด | Guard |
|---|---|---|
| create → `draft` (เลข `DRAFT-`) | `GlJvService.create` `:396` → `createInternal` `:216` | prefix active; บรรทัด validate แล้ว; counter key `gl_jv_running_no` ออกเลข `DRAFT-` |
| `draft` → `in_review` / `posted` | `submit` `:614` | บรรทัด validate ซ้ำรวมกฎ dimension; `resolveJvWorkflowId` (`workflow/gl-jv-workflow-scope.ts`) เลือก workflow `gl_jv` ที่ active ซึ่ง `jv_scope` (prefix_ids × sources) ครอบคลุม `(prefix_id, source)` ของใบ — **ขอบเขตที่แคบกว่าชนะ** (tier 1 = prefix+source, 4 = ตัวกลาง); **ไม่มีตัวใดตรง → post ทันทีบน session ของผู้เรียก**; workflow มีแต่ไม่มีขั้นอนุมัติ → `postCompletedOnSubmit` post ทันทีโดยเก็บบันทึก workflow ไว้; มิฉะนั้น `ensureRealJvNo` ออกเลขจริงใน transaction เดียวกับที่เข้ารีวิว |
| `in_review` → `in_review` / `posted` / `scheduled` | `approve` `:799` | `WorkflowOrchestratorService.buildApproveWorkflow` ตัดสิน `isFinalApproval`; final → `GlPostingService.post(id, post_at)`; ตรวจสิทธิ์ด้วย helper กลาง และคืน `allowed_actions` ให้ FE |
| `in_review` → ขั้นก่อนหน้า | `review` `:975` | ปลายทางต้องเป็นขั้นก่อนหน้า; ขั้น create → `draft` โดยคงเลขจริง, ขั้นอนุมัติ → ยังเป็น `in_review` ที่ขั้นนั้น |
| `in_review` → `void` | `reject` `:899` | ต้องมี reason (`GL_JV_VOID_REASON_REQUIRED`); void ทั้งใบ — ไม่ใช่กลับไป draft |
| `draft` (เลขจริง) → `void` | `voidDraft` `:1091` | draft ที่ถูกส่งกลับหรือยกเลิกกำหนดการซึ่งได้เลขจริงแล้วต้อง void ไม่ใช่ ลบ; `POST :id/void-draft` |
| `scheduled` → `draft` | `unschedule` `:1235` | กลับไป draft ไม่ใช่ review — การอนุมัติเป็นของการ post ที่ไม่เคยเกิด |
| update / delete ของ `draft` | `update` `:422`, `delete` `:565` | ปฏิเสธสำหรับ `posted`/`void` (update); delete ได้เฉพาะตอนที่ draft ยังถือเลข `DRAFT-` |

## 5. workflow `gl_jv`

- `enum_workflow_type` += `gl_jv` (`20260914030000_gl_core_jv_ledger:26`; schema `:249` ตามด้วย `ap_invoice`, `ap_payment`, `ar_invoice` และ ตั้งแต่ 2026-11-24 `ar_receipt`; ตั้งแต่ 2026-12-03 มี `asset_register`, `asset_disposal` ด้วย) `workflows.service.ts` map มันไป `tb_gl_jv_header` และเพิ่มมันใน lookup เอกสารที่รอ (ด้วย `department = null` เพราะ JV ไม่มีแผนก)
- **ขอบเขตแบบลำดับชั้น (2026-11-25, BE PR #1116):** `data.jv_scope` ของ workflow `gl_jv` ระบุ `prefix_ids` และ `sources` (ว่าง = ทุกค่า) ใบสำคัญถูก route ด้วย key `(prefix_id, source)` — ใบ `reversal` ใช้ prefix ของใบต้นทางที่มันกลับ — และ **ขอบเขตที่แคบกว่าชนะ** (tier 1 = prefix + source, 2 = prefix อย่างเดียว, 3 = source อย่างเดียว, 4 = ตัวกลาง; เสมอ: เก่าสุด) ขอบเขต tier เดียวกันที่ทับกันชนกันตอนบันทึก workflow source จากระบบ (`ap`, `ar`, `inventory`, `asset`, `interface`) ไม่ผ่าน workflow เลย (`JV_WORKFLOW_SOURCES`, `workflow/gl-jv-workflow-scope.ts`) จึงมีเฉพาะใบ manual และใบจาก template เท่านั้นที่ถูก route
- Stage role: `workflow-stage-role.helper.ts:44` — `gl_jv: [create, approve]` seed ไม่มี workflow `gl_jv` ให้ (header ของไฟล์ `:12-15` ยังระบุเช่นนั้น) แต่ tenant ตั้งค่าเองได้ — TEST BU ของ e2e รัน `Create Request -> Accounting Approval -> Completed` ครอบคลุม source แบบ manual (`810-journal-voucher.spec.ts`) workflow ที่ **ไม่มีขั้นอนุมัติ** จะ post ตอน submit (§ 4)
- Routing: `gl-jv/workflow/gl-jv-workflow.mapper.ts` สร้าง `WorkflowDocument` ด้วย `requestor_id = created_by_id`, `department = null`, `navigation_request_data.total_amount = total_debit` (routing ของ stage ตามจำนวนเงินใช้ได้; ตามแผนกไม่ใช้) การอนุมัติใช้ helper กลางเรื่อง maker-checker และ response พก `allowed_actions`; BU ตั้งให้ผู้สร้างอนุมัติ JV ของตัวเองได้ผ่าน switch default-setting (FE PR #737)
- Gateway `api/:bu_code/gl-jv` (`gl-jv.controller.ts`): CRUD ของ draft (`:138` list, `:90` get, `:184` create, `:222` patch, `:266` delete) ไม่มี `@Permission`; route ของ workflow `submit` (`:308`), `approve` (`:352`), `reject` (`:404`), `review` (`:456`), `unschedule` (`:607`) gate โดย workflow engine ต่อ stage และคืน `allowed_actions`; `void-draft` (`:554`) เป็นตัวเดียวที่ถือ `@Permission({ 'accounting.gl': ['void'] })` แบบ static; `previous-stages` (`:506`) ป้อน dialog ส่งกลับ; `run-due` (`:656`) คือปุ่ม "Run due jobs" licence feature `accounting.gl` ต้องเปิดบน BU
- Bruno: `_uncategorized/gl-jv/` — `GET-list`, `GET-by-id`, `POST-create`, `PATCH-update`, `DELETE-remove`, `POST-submit`, `POST-approve`, `POST-reject`, `POST-unschedule`, `POST-run-due-gl-jv-gl-jv` (route ของปุ่ม UI), `POST-run-due-gl-jv-gl` (bridge ภายใน)

## 6. cron `gl_run_due`

| | ค่า | แหล่ง |
|---|---|---|
| Job type | `gl_run_due` | `micro-cronjobs/internal/executor/executor.go:86` |
| Job config | `{ "bu_codes": [...], "user_id": "<uuid v4>" }` — `user_id` คือ actor ที่ประทับบนทุก voucher ที่การรัน post/reverse เพราะระบบไม่มี service user | `internal/model/cronjob.go:141-149` |
| เรียกอะไร | `POST {GATEWAY_URL}/api/internal/gl/run-due`, header `x-internal-token: {INTERNAL_JOB_TOKEN}`, body `{ bu_code, user_id }`, **หนึ่งครั้งต่อ BU ตามลำดับ** | `gl_run_due.go:55-87` |
| Timeout | HTTP client 120 วินาที **ต่อ BU**; scheduler ห่อทั้ง job ด้วย `timeout_seconds` (default 300) → operator ต้องตั้ง `timeout_seconds ≥ len(bu_codes) × 120` | `gl_run_due.go:37-41`, `README.md:254` |
| ความหมายเมื่อล้มเหลว | BU หนึ่งล้มเหลวไม่หยุด BU อื่น; ความล้มเหลวถูกรวมและ job บันทึกว่าล้มเหลว ความล้มเหลวต่อ voucher ภายใน BU ถูก log เป็น warning ไม่ใช่ความล้มเหลวของ job | `gl_run_due.go:77-86`, `:122-128` |
| ฝั่ง gateway | `GlJvInternalController` `api/internal/gl/run-due` (`gl-jv-internal.controller.ts:24-39`) ไม่อยู่ใน Swagger guard ด้วย `InternalJobGuard` (`auth/guards/internal-job.guard.ts:41`): fail-closed เว้นแต่ `INTERNAL_JOB_API_ENABLED` และ `INTERNAL_JOB_TOKEN` ถูกตั้งและ header ตรง (เปรียบเทียบแบบ constant-time) schema ของ body `GlJvRunDueInternalSchema` (`common/dto/gl-jv/gl-jv-run-due-internal.dto.ts:8-23`): `bu_code`, `user_id` (uuid v4), `now` ไม่บังคับ (เฉพาะการรัน acceptance; log ระดับ warn) | |
| งานเดียวกัน ประตูสำหรับคน | `POST api/:bu_code/gl-jv/run-due` (`gl-jv.controller.ts:656`, ปุ่ม "Run due jobs"; ไม่มี permission แบบ static) | |
| Service | ทั้งคู่เรียก `GlJvService.runDue` (gateway `gl-jv.service.ts:275`) → RPC `gl-posting.run-due` → `GlPostingService.runDueJobs(now)` (`:1646`) | |

การรันหนึ่งครั้งทำอะไร (`runDueJobs :1646`):

```
posted   = runDueSchedules(now):      for each tb_gl_jv_header {jv_status: scheduled, post_at ≤ now} order by post_at
                                        post(id) ; on error → releaseToDraft(id, reason)   -- :1748, tb_activity row entity_type 'gl_jv'
reversed = runDueAutoReversals(now):  for each {jv_status: posted, is_auto_reverse, reverse_at ≤ now, reversed_by_jv_id null}
                                        period = resolvePeriod(reverse_at) ; not open → skipped++ (not failed)
                                        reverse(id, reverse_at, can_post = true) ; on error → failed[]
return { posted, reversed, skipped, failed: [{ id, reason }] }
```

**มันไม่สร้าง JV template** `grep -rn -i "generate-all-due\|generateAllDue\|jv-template" micro-cronjobs --include='*.go'` → 0 hit การสร้าง template คือ § 7 และไม่มีผู้เรียกตามเวลาที่ไหนเลย

## 7. การสร้าง JV template (`generate` / `generate-all-due`)

บันทึกไว้ที่นี่เพียงเพราะหน้าแรกเอ่ยชื่อ endpoint และ sample response ใน Bruno เป็น placeholder ที่ทำให้เข้าใจผิด

| Request | Route / permission | Body | response จริง (`gl-jv-template.service.ts`) |
|---|---|---|---|
| `_uncategorized/gl-jv-templates/POST-generate-gl-jv-templates.bru` | `POST api/:bu_code/gl-jv-templates/:gl_jv_template_id/generate` (`gl-jv-templates.controller.ts:377`), `accounting.gl.jv_template:generate` | `{ "gl_period_id": "<uuid>" }` | `{ jv_id, jv_no, gl_period_id, amount_total }` (`:808`) |
| `_uncategorized/gl-jv-templates/POST-generate-all-due-gl-jv-templates.bru` | `POST api/:bu_code/gl-jv-templates/generate-all-due` (`:335`), permission เดียวกัน | `{ "gl_period_id": "<uuid>" }` | `{ generated: [{template_id, jv_id, jv_no}], skipped: [{template_id, reason: already_run \| not_due}], failed: [{template_id, code}] }` (`:855-885`) |

กติกา (`generate :697`, `generateAllDue :823`): `tb_gl_period` เป้าหมายต้องเป็น `open` และ `period_no ≤ 12`; template ต้อง active และช่วง `from`–`to` ต้องครอบคลุมงวด (`GL_JV_TEMPLATE_PERIOD_OUT_OF_RANGE`); template `recurring` ถึงกำหนดเฉพาะเมื่อ `periodIndex(from, target) % frequency_months == 0` (`gl-jv-template.generate.logic.ts:68-86` มิฉะนั้น `GL_JV_TEMPLATE_NOT_DUE`); template `amortize` ต้องการให้ทุกงวดในช่วงมีอยู่ (`GL_JV_TEMPLATE_PERIODS_INCOMPLETE`) voucher ที่สร้างเป็น **`draft`** ที่สร้างผ่าน `GlJvService.createInternal` ด้วย `source = enum_gl_jv_source[template_type]`, `template_id`, `jv_date = period.start_at`; transaction เดียวกัน insert `tb_gl_jv_template_run` ซึ่ง unique (`template_id`, `gl_period_id`) ทำให้การสร้างครั้งที่สองสำหรับงวดนั้นเป็น 409 `GL_JV_TEMPLATE_ALREADY_RUN` การลบ draft จะลบแถว run เพื่อให้สร้างงวดนั้นได้อีก `generateAllDue` รันหนึ่ง transaction ต่อ template และไม่หยุดที่ความล้มเหลวแรก

## 8. `tb_gl_period` เทียบกับ `tb_inventory_period`

เป็นปฏิทินสองชุดที่แยกอิสระ ไม่มีอะไร join กัน

| | `tb_gl_period` (schema `:3266`) | `tb_inventory_period` (schema `:1348`; เปลี่ยนชื่อจาก `tb_period` โดย `20260916141000_rename_tb_period_to_tb_inventory_period`) |
|---|---|---|
| เจ้าของ | `gl/gl-period/` — `GlPeriodService` | `inventory/inventory-period/`, `inventory/period-end/` |
| แถวต่อปี | 13 (`createYear :70` จาก `gl_setting.fiscal_year_start_month`; งวด 13 มี `start_at = end_at = end_at` ของงวด 12) | 12 (`period` `YYMM`, `fiscal_year`, `fiscal_month` 1–12) |
| enum สถานะ | `enum_gl_period_status { open, closed, locked }` | `enum_period_status { open, closed, locked }` |
| กติกาการปิด | `close :110` — งวดก่อนหน้าต้องไม่เป็น `open` (`GL_PERIOD_SEQUENCE`); `reopen :160` — ปฏิเสธถ้างวดใดของปีเป็น `locked` หรืองวดหลังไม่เป็น `open`; `closeYear` สิ้นปี lock ทั้ง 13 | `POST /api/:bu_code/period-ends` — gate เอกสารที่บล็อก + physical-count เขียน inventory transaction `close`/`open` และ (BU แบบ average) `tb_inventory_period_snapshot` ([inventory/period-end](/th/inventory/inventory/period-end)) |
| Relation | `tb_gl_jv_template_run.gl_period_id`; `tb_gl_jv_header.gl_period_id` (ตั้งตอน post); `tb_gl_balance.gl_period_id` | `tb_inventory_period_snapshot`, `tb_inventory_transaction_cost_layer.at_period`, `tb_physical_count_period`, `tb_inventory_period_comment` |
| การอ้างอิงข้ามกัน | ไม่มี — ไม่มี FK ไม่มีการเรียก service ไม่มี config key ที่ใช้ร่วม (`grep -rln "tb_gl_period\|gl_period_id" apps/micro-business/src apps/backend-gateway/src | grep -v "/gl/\|/gl-\|config_gl"` → 0 ไฟล์) | ไม่มี |
| route ของ gateway | `api/config/:bu_code/gl-periods` (`config_gl-periods.controller.ts:49`; Keycloak + `AppIdGuard` ไม่มี `@Permission`) | `api/:bu_code/inventory-periods`, `api/:bu_code/period-ends` (`period-end.controller.ts:72-280`) |

ผลสำหรับ tester: การปิดงวด inventory **ไม่** ปิด lock หรือ validate อะไรใน GL และในทางกลับกัน; voucher post เข้างวด GL ที่เดือน inventory ที่ตรงกันปิดไปแล้วได้ และ inventory ยังเคลื่อนไหวได้ในเดือนที่งวด GL เป็น `locked`

## 9. กรณีพิเศษ

| # | สถานการณ์ | ผลที่คาดวันนี้ | แหล่ง |
|---|---|---|---|
| 1 | Tester หา JV หลัง commit GRN / stock-out / credit note | `ap_auto_from_grn` เปิด + GRN `post_type = ap` → มี voucher `grn_auto` ที่ post แล้ว **ทันทีหลัง commit ตอบกลับ** (สร้างโดยขั้น post-to-AP แยกต่างหาก ไม่ใช่ภายใน commit; และทันทีหลัง **save** เมื่อใช้ต้นทุนเฉลี่ย); ถ้าขั้นนั้นล้มจะไม่มี คำตอบระบุ `ap_post.failed` และ GRN แสดงแถบ Retry; สวิตช์ปิด (หรือ GRN cash/consignment) → ไม่มีจนกว่าจะเรียก post-to-AP stock-out / credit note ยังคงไม่สร้างเลย | § 2, § 2.5, [AP Invoice from GRN](/th/inventory/general-ledger/ap-invoice-from-grn) |
| 2 | ปิดงวด inventory บน BU ที่งวด GL ทั้งหมดเป็น `locked` | การปิดสำเร็จ; GL ไม่ถูกแตะ | § 8 |
| 3 | `POST gl-posting/:id/post` ด้วย `post_at` ในอนาคต | header กลายเป็น `scheduled`, `tb_gl_balance` ไม่ถูกแตะ; run-due post ทีหลัง | `writePosting` (`gl-posting.service.ts:556`) |
| 4 | voucher ที่ scheduled ซึ่งบัญชีถูกปิดใช้งานก่อน `post_at` | run-due คืนมันเป็น `draft` และเขียนแถว `tb_activity` (`entity_type = gl_jv`, `action = other`) | `runDueSchedules :1663`, `releaseToDraft :1748` |
| 5 | auto-reversal ถึงกำหนดแต่งวดถัดไปไม่ `open` | นับใน `skipped` ลองใหม่รอบถัดไป; ไม่ใช่ error | `runDueAutoReversals :1695` |
| 6 | void voucher ที่ถูก reverse ไปแล้ว | `GL_JV_IMMUTABLE` | `voidJv :663` |
| 7 | reverse voucher สองครั้ง (race) | ครั้งที่สองแพ้ที่ `gljvheader_reversed_by_u` → `GL_JV_IMMUTABLE` | comment ที่ header ของ `reverse :791` |
| 8 | post เข้างวด `closed` | `GL_PERIOD_NOT_OPEN` เว้นแต่ `gl_setting.allow_post_to_closed_period = true` | `postInTx :423` |
| 9 | voucher วันที่ปกติ ณ instant สุดท้ายของงวด 12 | resolve เป็นงวด 12; งวด 13 เข้าถึงได้เฉพาะด้วย `is_adjustment = true` | `resolvePeriod :247` |
| 10 | submit draft บน BU ที่ไม่มี workflow `gl_jv` ที่ตรง — หรือมีแต่ไม่มีขั้นอนุมัติ | post ทันทีบน session ของผู้ submit — ไม่มี review ไม่ค้าง `in_review` ที่ขั้นจบ | `submit :614`, `postCompletedOnSubmit :743` |
| 11 | ลบ draft ที่ถูกส่งกลับ/ยกเลิกกำหนดการและมีเลขจริงแล้ว | ถูกปฏิเสธ (`GL_JV_NUMBERED_DRAFT_NOT_DELETABLE`); ให้ void ผ่าน `POST :id/void-draft` แทน | `delete :581`, `voidDraft :1091` |
| 12 | `UPDATE tb_gl_jv_header SET deleted_at = now()` บน voucher ที่ post แล้ว (raw SQL) | trigger โยน `GL_JV_IMMUTABLE` | `20260914030000…:151-231` |
| 13 | tenant schema ใหม่สร้างจาก `schema.prisma` โดยไม่รัน migration | `gl_jv_posted_guard` หายไป; voucher ที่ post แล้วแก้ไขได้ | comment ใน schema เหนือ `tb_gl_jv_header :4880` |
| 14 | job `gl_run_due` ที่มี 3 BU และ `timeout_seconds = 300` แบบ default | BU ที่สามอาจถูกตัดโดย job context (120 วินาที × 3 > 300) | `gl_run_due.go:37-41` |
| 15 | `POST /api/internal/gl/run-due` ด้วย token ถูกต้องแต่ `INTERNAL_JOB_API_ENABLED` ไม่ได้ตั้ง | 403 "Internal job API is disabled" (ข้อความเดียวกันทุกเส้นทางที่ล้มเหลว) | `internal-job.guard.ts:41-57` |
| 16 | `generate-all-due` สำหรับงวด 13 หรืองวด `closed` | ทั้งการเรียกล้มเหลว `GL_PERIOD_NOT_OPEN` (ไม่ใช่ 200 ที่ทุกอย่างอยู่ใน `failed`) | `gl-jv-template.service.ts:839` |
| 17 | post พร้อมกันสองรายการเข้าปีการเงินเดียวกัน | serialise ด้วย `pg_advisory_xact_lock('gl-balance:<bu>:<year>')` ที่เอาก่อนการอ่านใด ๆ | `lockFiscalYear :211`, `gl-balance.logic.ts` |
| 18 | void หรือ reverse voucher ที่สร้างจาก AP จากหน้าจอ GL / route `gl-posting` | `GL_JV_IMMUTABLE`; ให้ void AP invoice (การ void ของมัน reverse voucher ผ่าน facade) | `isSubledgerVoucher :79`, `voidJv :663`, `reverse :791` |
| 19 | อนุมัติ AP invoice ขณะที่ GL period หรือเฉพาะงวดโมดูล AP ปิดอยู่ | `GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN` (409); การอนุมัติเองถูก rollback | [AP Invoice from GRN](/th/inventory/general-ledger/ap-invoice-from-grn) § 3 |
| 20 | subledger voucher ถูกเขียนเป็น `draft` ไปแล้วเมื่อการตรวจครั้งหลังล้มเหลว | ผู้เรียกต้อง `abortWith(result)` ไม่เช่นนั้น draft จะถูก commit เป็น orphan | `tx-abort.ts`, doc comment ของ facade |
| 21 | commit GRN เมื่อ `ap_auto_from_grn` เปิดแต่ GL period ของ `grn_date` หรือเฉพาะงวดโมดูล AP ปิดอยู่ | การ commit GRN ทั้งหมดล้มเหลว (`GL_PERIOD_NOT_OPEN` / `AP_PERIOD_NOT_OPEN` abort ผ่านการออก AP) — สต๊อก สถานะ GRN และ voucher rollback พร้อมกัน | `good-received-note.logic.ts:234`, `createAndPostFromGrnInTx` |
| 22 | submit ใบร่างเดียวกันพร้อมกันสองครั้ง | serialise ด้วย lock การออกเลขของใบ (`lockJvNumbering`); ฝั่งที่แพ้อ่านซ้ำแล้วได้ `GL_JV_IMMUTABLE` | `submit :687`, `ensureRealJvNo` (2026-11-25) |

## 10. ข้อแนะนำ

1. **เขียน test scenario ของ GRN กับสวิตช์ ไม่ใช่กับ "ไม่มีการ post"** grep ใน § 2.1 สว่างแล้วใน 2026-11: บน BU ที่เปิด `ap_auto_from_grn` การ commit GRN ตามด้วยขั้น post-to-AP แยกต่างหากที่ post voucher `grn_auto` (assert `Dr inventory / Dr input VAT / Cr AP`; งวด GL / AP ปิดทำให้ขั้น AP ล้ม **โดยไม่ย้อน** commit — assert `ap_post.failed`, `ap_post_pending` และ retry; การออกใหม่เมื่อแก้หัวใบ — ดู [AP Invoice from GRN](/th/inventory/general-ledger/ap-invoice-from-grn) และ e2e `805-ap-from-grn.spec.ts`) ส่วนอย่างอื่นทั้งหมด (CN, SR, การปรับ, การนับ, การปิดงวด) ยังคงไม่ post เลย; ผู้เรียกที่ใช้ `source = inventory` ยังไม่ปรากฏ
2. **เมื่อสร้างการ post จาก inventory** ควรผ่าน subledger facade (`postFromSource`, § 2.3) ภายใน transaction ของผู้เรียก เพื่อให้เอกสารและ voucher commit พร้อมกัน — ไม่ใช่เขียน `tb_gl_balance` โดยตรง (§ 3 กติกาผู้เขียนรายเดียว) การ resolve `tb_inventory_period` → `tb_gl_period` ที่วางแผนไว้ (12 vs 13 งวด, `start_at` ต่างกันถ้า `fiscal_year_start_month ≠ 1`) จะต้องมี mapping ที่ชัดเจน; ยังไม่มี
3. **Ops:** ตั้ง `timeout_seconds` บนแถว cron `gl_run_due` เป็น `len(bu_codes) × 120` และตั้ง `INTERNAL_JOB_API_ENABLED` / `INTERNAL_JOB_TOKEN` บน gateway มิฉะนั้น job จะ fail closed ด้วย 403 ทุก BU
4. **การ provision tenant:** หลังสร้าง BU schema ใหม่ ตรวจว่า trigger `gl_jv_posted_guard_header` / `_detail` มีอยู่ (`SELECT tgname FROM pg_trigger WHERE tgname LIKE 'gl_jv_posted_guard%'`) — Prisma จะไม่สร้างมัน
5. **สุขอนามัยของเอกสาร:** ถือทุก claim เรื่อง GL ใน `../carmen/docs` (§ 2.2) และในเอกสาร persona ของ e2e `tx-09-end-period-close.md` เป็นความตั้งใจ; drift log ของ coordinator สำหรับ 2026-09-22 มีรายการอยู่

## 11. แหล่งอ้างอิง

- **Backend (micro-business):** `../carmen-turborepo-backend/apps/micro-business/src/gl/gl-posting/` (`gl-posting.service.ts`, `gl-balance.logic.ts`, `gl-posting.controller.ts`), `gl/gl-jv/` (`gl-jv.service.ts`, `gl-jv.validation.ts`, `gl-jv.logic.ts`, `gl-jv.running-code.ts`, `workflow/gl-jv-workflow.mapper.ts`), `gl/gl-jv-template/` (`gl-jv-template.service.ts`, `gl-jv-template.generate.logic.ts`, `gl-jv-template.validation.ts`), `gl/gl-period/gl-period.service.ts`, `gl/gl-balance/gl-balance.service.ts`, `gl/gl-subledger-posting/` (facade, `tx-abort.ts`), `gl/gl-dimension/`; `master/workflows/workflows.service.ts`, `master/workflows/workflow-stage-role.helper.ts`; `inventory/period-end/period-end.close-transaction.helper.ts` (ฝั่ง inventory ที่ไม่เรียก GL)
- **Backend (gateway):** `apps/backend-gateway/src/application/gl-posting/gl-posting.controller.ts`, `application/gl-jv/gl-jv.controller.ts`, `application/gl-jv/gl-jv-internal.controller.ts`, `application/gl-jv-templates/gl-jv-templates.controller.ts`, `auth/guards/internal-job.guard.ts`, `common/dto/gl-jv/gl-jv-run-due-internal.dto.ts`, `libs/config.env.ts:227-228,419-420`; `packages/rpc-contract/src/contracts/gl-posting.ts`
- **Prisma:** `packages/prisma-shared-schema-tenant/prisma/schema.prisma` (`enum_jv_status :136`, `enum_workflow_type :245`, `tb_inventory_period :1328`, `enum_gl_period_status :3009`, `tb_gl_period :3250`, `tb_gl_jv_detail :4638`, `tb_gl_balance :4694`, `tb_gl_jv_template_run :4847`, `enum_gl_jv_source :4863`, `tb_gl_jv_header :4880`); migration `20260914030000_gl_core_jv_ledger`, `20260915010000_fix_gl_jv_guard_search_path`, `20260915043038_gl_core_budget_template`, `20260916141000_rename_tb_period_to_tb_inventory_period`
- **Permission / licence:** `packages/prisma-shared-schema-backstage/prisma/permission.route-map.ts:57-61,389-397`, `seed.permission.data.ts` (บล็อก `accounting.gl*` ตั้งแต่ ~`:1666`), `seed.license-feature.data.ts:60,100,108`
- **Cron:** `../micro-cronjobs/internal/executor/gl_run_due.go`, `internal/executor/executor.go:86`, `internal/model/cronjob.go:141-149`, `README.md:254`
- **API contract:** `../carmen-turborepo-backend-bruno/collections/carmen-inventory/_uncategorized/{gl-posting,gl-jv,gl-jv-templates}/*.bru`
- **Frontend / E2E:** ฟอร์ม JV ที่ `/general-ledger/journal-voucher` (API จริง), หน้า JV template และ settings — ดู [General Ledger](/th/inventory/general-ledger) § 4; `../carmen-frontend-e2e/tests/810-journal-voucher.spec.ts` (lifecycle, reverse, ความ immutable ของ subledger), `811-jv-template.spec.ts`, `820-accounting-settings.spec.ts`
- **หน้า wiki ที่เกี่ยวข้อง:** [inventory/period-end](/th/inventory/inventory/period-end), [system-config/period](/th/inventory/system-config/period), [costing](/th/inventory/costing) § 1 (ข้อค้นพบ "ไม่มีการ post GL" ก่อนหน้าที่หน้านี้ยืนยัน), [system-config/workflow](/th/inventory/system-config/workflow) (`enum_workflow_type`)
