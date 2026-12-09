---
title: ใบขอซื้อ (Purchase Request) — Test Scenarios
description: Test case แยกตาม persona, scenario ข้าม persona และ mapping ไป Playwright สำหรับโมดูล purchase-request
published: true
date: '2026-12-09T12:00:00.000Z'
tags: purchase-request, test-scenarios, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T09:00:00.000Z
---

# ใบขอซื้อ (Purchase Request) — Test Scenarios

> **At a Glance**
> **โมดูล:** [purchase-request](/th/inventory/purchase-request) &nbsp;·&nbsp; **scenario รวม:** ~10 ข้าม persona + drill-down ต่อ persona ทุก persona &nbsp;·&nbsp; **Persona ที่ครอบคลุม:** Requestor, Approver, Purchaser, Procurement Manager, Audit / Config
> **ลำดับการรัน:** Audit / Config setup → happy path ของ persona หลัก → scenario ข้าม persona
> **drill-down ของแต่ละ persona อยู่ที่ `04-test-scenarios-<role>.md`**

> **Executable coverage (นับซ้ำ 2026-11-28)** Playwright suite ใน `../carmen-frontend-e2e/` คือ executable spec ของโมดูลนี้; หน้านี้ไม่ได้ mirror case ของมัน ไม่มีหน้า catalogue `docs/test-cases/3xx-*.md` สำหรับ PR — case ที่ catalogue ไว้อยู่ใน gap report และ user story ที่ generate: `docs/test-cases/gaps/301-pr-core-gap.md` (46 case), `gaps/301-pr-from-template-gap.md` (25), `gaps/302-pr-creator-journey-gap.md` (34), `gaps/303-pr-approver-journey-gap.md` (37), `gaps/304-pr-purchaser-journey-gap.md` (36), `gaps/311-pr-returned-flow-gap.md` (30), `gaps/201-my-approvals-gap.md` (34), `gaps/310-pr-template-gap.md` (49); story `docs/user-stories/{201-my-approvals,301-pr,302-pr-creator-journey,303-pr-approver-journey,304-pr-purchaser-journey,310-pr-template,311-pr-returned-flow}.md`; spec `tests/312-pr-lifecycle.spec.ts` (5 test, `TC-PR-7000xx` — Requestor สร้าง / อ่าน / แก้ไข / ลบ draft เทียบกับ backend และตรวจ description, บรรทัดที่เก็บไว้ และหลัง Submit ว่า PR ได้เลขจริงและย้ายไป stage อนุมัติแรก; doc-flow suite บน TEST BU (AVG) ด้วยบัญชี gmail; เปลี่ยนชื่อจาก `312-pr-doc-flow.spec.ts`, story `docs/user-stories/312-pr-lifecycle.md`), `tests/301-pr.spec.ts` (106 test), `302-pr-creator-journey.spec.ts` (42), `303-pr-approver-journey.spec.ts` (28), `304-pr-purchaser-journey.spec.ts` (31), `311-pr-returned-flow.spec.ts` (12), `201-my-approvals.spec.ts` (20), `310-pr-template.spec.ts` (32) Route coverage ติดตามใน `docs/test-cases/COVERAGE.md` (`/procurement/purchase-request`, `/procurement/purchase-request-template`, `/procurement/my-approval` (`/procurement/approval` เดิมถูกระบุเป็น redirect); `/procurement/purchase-request/from-template` เข้าถึงด้วยการคลิก ไม่ใช่ `goto()` จึงอ่านเป็นยังไม่ครอบคลุมที่นั่น)

## 1. ภาพรวม

หน้านี้เป็น **จุดเริ่มต้นภาพรวม** สำหรับชุด test-scenario ของโมดูล `purchase-request` มันแจกแจง persona ที่อยู่ในการทดสอบ, ชี้ไปยังไฟล์ scenario แยกตาม persona สำหรับแต่ละ persona และจับเส้นทาง handoff ข้าม persona ที่ไม่มี persona เดียวเป็นเจ้าของ end-to-end Coverage ครอบคลุมสามมิติ: **functional** (happy path บวก validation error ที่คาดที่จับใน [02-business-rules.md](./02-business-rules.md)), **RBAC / authorization** (แต่ละ persona ถูกจำกัดกับ action ที่อนุญาตที่ stage ของ [03-user-flow.md](./03-user-flow.md) Section 2) และ **edge / negative** (boundary value, pre-condition ที่ขาด, send-back loop, split-reject, escalation และ void ธุรการ)

Scenario ต่อ persona — Happy Path, Permission / Authorization, Validation / Error และ Edge Case — อยู่ในห้าไฟล์ที่ link ใน Section 3 และตาม layout ใน `.specs/templates/04-test-scenarios.md` ตารางข้าม persona ใน Section 4 ด้านล่างรับช่วงที่ขอบเขต handoff ที่ระบุใน [03-user-flow.md](./03-user-flow.md) Section 4 และเชื่อมโยงเข้าด้วยกันเป็นเส้นทาง end-to-end เต็มสำหรับการรัน golden / regression Section 5 ผูก scenario แต่ละตัวกลับไปยัง Playwright spec ใน `../carmen-frontend-e2e/tests/`

## 2. Persona ที่อยู่ใน scope

- **Requestor**: สร้างและ submit PR; ตอบสนองต่อ send-back โดยแก้และ resubmit; ยกเลิก draft ของตัวเอง
- **Approver**: ทุก stage role `approve` (แสดงตัวอย่างเป็น Department Head, Budget Controller, Finance); approve / reject / send-back / split ต่อ stage ไม่มีการ *ตรวจ* งบที่บล็อก action ใด ส่วนแท็บ Budgets แบบอ่านอย่างเดียวแสดงการเปรียบเทียบ (`PR_VAL_015`)
- **Purchaser**: ถือ stage role `purchase` ในสายอนุมัติของ PR เอง (แก้ vendor / pricing แล้วตัดสินใจแบบ bulk เหมือน stage อื่น); แยกต่างหาก เมื่อ PR เป็น `approved` แล้ว รัน dialog Convert-to-PO ในโมดูล Purchase Order
- **Procurement Manager**: stage `approve`-role แบบ escalated / มูลค่าสูงใน chain เดียวกัน โดยใช้ UI Approver แบบเดียวกัน — ไม่มีหน้าจอตั้งค่าแยกต่างหากใน source ปัจจุบัน
- **Audit / Config**: Auditor (review PR และ activity log แบบอ่านอย่างเดียว); System Administrator (ตั้งค่า stage workflow, ตั้งค่า routing ตาม amount threshold; ลบ draft ของผู้ใช้อื่นในฐานะ super-admin) *(void ธุรการ — ยังไม่ยืนยัน ไม่มี endpoint; `PR_AUTH_007`)* *(กฎ delegation เคยถูกระบุในเอกสารรุ่นก่อนหน้า — ยังไม่ยืนยัน ไม่พบกลไกที่ตรงกัน ดู `02-business-rules.md` `PR_AUTH_006`)*

## 3. ไฟล์ test ต่อ persona

- [Requestor scenarios](./04-test-scenarios-requestor.md)
- [Approver scenarios](./04-test-scenarios-approver.md)
- [Purchaser scenarios](./04-test-scenarios-purchaser.md)
- [Procurement Manager scenarios](./04-test-scenarios-procurement-manager.md)
- [Audit / Config scenarios](./04-test-scenarios-audit-config.md)

## 4. Scenario ข้าม persona / Handoff

| # | Scenario | Persona ตามลำดับ | Pre-condition | สถานะปลายทางที่คาด |
| - | -------- | ----------------- | ------------- | ------------------ |
| X-PR-01 | Happy path เต็ม: สร้าง PR, เดินผ่าน chain อนุมัติ (รวม stage role `purchase` ของตัวเอง) แล้วภายหลังแปลงเป็น PO จากโมดูล Purchase Order | Requestor → Department Head → Budget Controller → Finance → Purchaser (stage role `purchase`, bulk-approve) → (แยกต่างหาก) dialog Convert-to-PO | workflow active ที่ stage สุดท้ายถูก tag เป็น `purchase`; header `base_total_amount` ใต้ threshold มูลค่าสูง; ข้อมูล vendor และ pricing พร้อม | PR `approved` เมื่อ stage role `purchase` bulk-approve แล้ว (`PR_POST_005`); `completed` ก็ต่อเมื่อมี action Convert-to-PO แยกต่างหากในภายหลัง bridge บรรทัดครบเข้ากับ `tb_purchase_order` หนึ่งใบหรือมากกว่า (`PR_POST_007`) |
| X-PR-02 | Send-back loop: ผู้อนุมัติส่ง PR กลับ, requestor แก้และ resubmit | Requestor → Approver (stage N) → Requestor → Approver (stage N) → … → Approver สุดท้าย | PR submit แล้วและรออนุมัติที่ stage N; ข้อความเหตุผล send-back valid และ stage เป้าหมาย | PR สุดท้าย `approved` หลังรอบที่สอง; `pr_status` คงอยู่ที่ `in_progress` ตลอด (send-back ย้ายแค่ `workflow_current_stage`, `purchase-request.service.ts:2052`); ประวัติการแก้ไขและ comment ผู้อนุมัติเก็บไว้ |
| X-PR-03 | Split-reject: ผู้อนุมัติ reject บางบรรทัด, approve ที่เหลือ, PR ดำเนินต่อกับ subset ที่รอด | Requestor → Approver (stage N) → Approver stage ถัดไป | PR มีอย่างน้อยสองบรรทัด; ผู้อนุมัติที่ reject ให้ข้อความเหตุผลต่อบรรทัด | PR ยังคง `in_progress` พร้อมบรรทัดที่ถูก reject flagged; บรรทัดที่รอดเลื่อนไป stage ถัดไป; บรรทัดที่ reject ถูกตัดจากการแปลง PO ใด ๆ ภายหลัง |
| X-PR-04 | Consolidate หลาย PR: สอง PR ที่ approved แล้วซึ่ง share vendor, วันส่งของ และสกุลเงินถูกแปลงรวมกันเป็น PO เดียว | Requestor (หลายคน) → chain Approver เต็ม (×2 PR) → dialog Convert-to-PO (โมดูล Purchase Order) | สอง PR เป็น `approved` ทั้งคู่ และตรง `(vendor, delivery_date, currency)` เดียวกัน | ขั้นตอน group-PR จัด bucket บรรทัดของทั้งสอง PR เข้า draft-PO group เดียว; ยืนยันแล้วสร้าง `tb_purchase_order` หนึ่งใบ; ทั้งสอง PR ต้นทางพลิกเป็น `completed` เมื่อ bridge ครบ (`PR_POST_007`) UI ปัจจุบันเลือกและแปลง PR ทั้งใบ — ไม่มีการแปลงบางส่วนระดับบรรทัด |
| X-PR-05 | Routing rule: ยอด header match เงื่อนไข `routing_rules` และกระโดดไป stage Procurement Manager | Requestor → Department Head → Budget Controller → (routing rule) → Procurement Manager | Workflow มี routing rule บน `total_amount` ที่เป้าหมายคือ stage Procurement Manager (`PR_AUTH_005`) | PR `approved` เฉพาะหลัง Procurement Manager เซ็น stage เป้าหมาย (ใช้ UI Approver แบบเดียวกัน); `workflow_history` บันทึกการกระโดด |
| X-PR-06 | เส้นทาง reject: ผู้อนุมัติ reject PR ทันที; workflow ยุติ | Requestor → Approver (stage ใด ๆ) | ผู้อนุมัติที่ reject ให้ข้อความเหตุผล | PR `voided`, ไม่มี action เพิ่มเติม, comment audit เขียน |
| X-PR-07 | Bounce-back จาก stage role `purchase` ของ Purchaser เอง: Purchaser ส่ง PR กลับเพื่อ clarification vendor / scope | Requestor → chain Approver → Purchaser (stage role `purchase`) → stage ก่อนหน้าหรือ Requestor | PR เป็น `in_progress` ที่ stage role `purchase`; Purchaser ไม่สามารถ satisfy vendor หรือ pricing ตามที่ขอ | Bulk **Send for Review** ย้าย PR กลับหนึ่ง stage (หรือไปที่ `draft` ถ้าเป้าหมายคือ create stage) กลไกเดียวกับ send-back ของ stage อื่น ๆ |
| X-PR-08 | Void ธุรการโดย System Administrator บน PR กลาง flow — **รันไม่ได้** | Requestor → Approver (stage N) → System Administrator | — | **ยังไม่ยืนยัน — ไม่มี endpoint หรือ control สำหรับ void** (`PR_AUTH_007`); เส้นทางเดียวไป `voided` คือ Reject ของผู้อนุมัติ เก็บไว้เป็น placeholder เพื่อให้ id คงที่ |
| X-PR-09 | Delete-own-draft: Requestor ทิ้ง draft ก่อน submit | Requestor เท่านั้น | PR เป็น `draft` และไม่เคย submit; Requestor เป็น `created_by_id` / `requestor_id` | Row ถูก soft-delete (`deleted_at` บน header และบรรทัด, `PR_POST_009`); หายจาก list และจาก `sys_v_my_pending`; `pr_status` ไม่ถูกแตะ (ไม่ใช่ `voided`) ผู้ที่ไม่ใช่เจ้าของได้ `PR_DELETE_FORBIDDEN`; PR ที่ submit แล้วได้ "Only draft purchase requests can be deleted" |
| X-PR-10 | Returned-PR round trip บน golden path Playwright | Requestor → HOD (Department Head) → Requestor → HOD → … | Seed ผ่าน helper `submitPRAsRequestor` + `sendForReviewAsHOD` ใน E2E suite (`tests/311-pr-returned-flow.spec.ts`) | PR แสดงที่ stage create ด้วย `last_action = reviewed` แล้วเดินหน้าอีกครั้งหลัง Requestor resubmit; `pr_status` อ่านได้ `in_progress` ทั้งสองขา; Workflow History สะท้อน loop เต็ม |

## 5. การ Map E2E Test

Playwright suite ใต้ `../carmen-frontend-e2e/tests/` มี coverage ของ PR แล้ว Spec persona-journey ใช้ convention การตั้งชื่อ test-case `TC-PR-NNNNNN`; ไฟล์ multi-role ต่อ action (`301-pr.spec.ts`) ครอบคลุม matrix action × role

### Requestor (Creator)
- `../carmen-frontend-e2e/tests/302-pr-creator-journey.spec.ts` (70 test; gap `docs/test-cases/gaps/302-pr-creator-journey-gap.md`, 34 case; flow from-template `TC-PR-0503xx`, gap `gaps/301-pr-from-template-gap.md`, 25 case) — spec persona-journey สำหรับ Requestor ครอบคลุมแท็บ list / `My Pending`, happy path การสร้าง PR และ validation error, edit / save draft, submit-for-approval, delete-own-draft และ smoke check ตาม block `TC-PR-050NNN` Map ไปยัง scenario Requestor ใน [04-test-scenarios-requestor.md](./04-test-scenarios-requestor.md)
- `../carmen-frontend-e2e/tests/311-pr-returned-flow.spec.ts` (21 test; gap `gaps/311-pr-returned-flow-gap.md`, 30 case) — flow Returned-PR ข้าม persona (Requestor แก้และ resubmit PR ที่ Approver ส่งกลับ) Map ไปยัง X-PR-02 และ X-PR-10 ใน Section 4 ด้านบนและไปยัง scenario send-back ในไฟล์ Requestor และ Approver

### Approver
- `../carmen-frontend-e2e/tests/303-pr-approver-journey.spec.ts` (62 test; gap `gaps/303-pr-approver-journey-gap.md`, 37 case) และ `tests/201-my-approvals.spec.ts` (21 test; gap `gaps/201-my-approvals-gap.md`, 34 case) — spec persona-journey สำหรับ Approver (HOD หลัก, Finance Controller สำหรับ scope ที่ต่างกัน) ครอบคลุมคิว My Approval (`/procurement/my-approval` — path ใน spec ย้ายมาจาก `/procurement/approval` เมื่อ 2026-10), edit mode ใน scope ของ approver (approved-qty / item-note / delivery-point แก้ได้, vendor / unit-price read-only), bulk approve / reject / send-for-review / split ผ่าน toolbar Map ไปยัง scenario Approver ใน [04-test-scenarios-approver.md](./04-test-scenarios-approver.md) และไปยัง X-PR-02, X-PR-03, X-PR-06 ใน Section 4 ด้านบน

### Purchaser
- `../carmen-frontend-e2e/tests/304-pr-purchaser-journey.spec.ts` (61 test; gap `gaps/304-pr-purchaser-journey-gap.md`, 36 case — หมายเหตุ block ราคาของ Step 3 ถูก skip เมื่อ row รายการถูกพับ ดู gap report) — spec persona-journey สำหรับ Purchaser ครอบคลุม list scoping ไปยัง stage `Purchase`, edit-mode permission (vendor / unit-price / discount / tax-profile แก้ได้, approved-qty read-only), Auto Allocate vendor, bulk approve / reject / send-for-review / split บวก scenario golden full-flow `TC-PR-070901` Map ไปยัง scenario Purchaser ใน [04-test-scenarios-purchaser.md](./04-test-scenarios-purchaser.md) และไปยัง X-PR-01, X-PR-04, X-PR-07 ใน Section 4 ด้านบน

### Procurement Manager
- ยังไม่มี spec Procurement Manager เฉพาะ เส้นทาง escalation (X-PR-05) และ override มูลค่าสูงถูก exercise บางส่วนผ่าน block `gmTest` ใน `../carmen-frontend-e2e/tests/301-pr.spec.ts` **TODO**: เพิ่ม `30X-pr-procurement-manager-journey.spec.ts` เมื่อไฟล์ scenario Procurement Manager publish

### Audit / Config
- ยังไม่มี spec Auditor / System Administrator เฉพาะ — flow config / threshold อยู่ในหน้า admin นอกโมดูล PR เอง **TODO**: เพิ่ม coverage ใต้ `../carmen-frontend-e2e/tests/` (การตั้งค่า stage workflow, การ setup routing rule) X-PR-08 (void ธุรการ) **ไม่ใช่** candidate — ไม่มี feature นี้อยู่

### Shared / Multi-Role
- `../carmen-frontend-e2e/tests/301-pr.spec.ts` (106 test; gap `gaps/301-pr-core-gap.md`, 46 case) — coverage ต่อ action × ต่อ role ที่มีก่อน spec persona-journey มีประโยชน์สำหรับ regression permission / authorization ข้าม fixture `requestorTest`, `hodTest`, `fcTest`, `purchaseTest`, `gmTest` และ `noAuthTest`
- `../carmen-frontend-e2e/tests/310-pr-template.spec.ts` (61 test; gap `gaps/310-pr-template-gap.md`, 49 case) — coverage การสร้าง / edit PR Template (purchase-role + requestor-deny) ใกล้กับไฟล์ scenario Purchaser

## 6. แหล่งอ้างอิง

- `../carmen-frontend-e2e/` — Playwright test suite (spec executable สำหรับแถวด้านบน)
- `../carmen/docs/purchase-request-management/testing.md` — กลยุทธ์ testing ต้นน้ำ, level unit / integration / E2E / performance / security, test ตัวอย่าง
- `../carmen/docs/purchase-request-management/troubleshooting.md` — mode failure ที่รู้, code error และการแก้ไขที่ขับเคลื่อน sub-section Validation / Error ในแต่ละไฟล์ persona
- หน้าพี่น้อง: [03-user-flow.md](./03-user-flow.md) — บริบท flow โดยเฉพาะ Section 4 (Handoff ข้าม Persona) จากที่ Section 4 ด้านบน derive
- หน้าพี่น้อง: [02-business-rules.md](./02-business-rules.md) — กฎที่ถูก verify โดย test negative ใต้ block Validation / Error ของแต่ละ persona
