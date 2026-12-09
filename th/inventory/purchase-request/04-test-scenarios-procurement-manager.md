---
title: ใบขอซื้อ (Purchase Request) — Test Scenarios — Procurement Manager
description: Test case ของ Procurement Manager (อนุมัติมูลค่าสูงแบบ escalated) สำหรับโมดูล purchase-request
published: true
date: '2026-12-09T12:00:00.000Z'
tags: purchase-request, test-scenarios, procurement-manager, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T09:00:00.000Z
---

# ใบขอซื้อ (Purchase Request) — Test Scenarios — Procurement Manager

> **At a Glance**
> **Persona:** Procurement Manager / General Manager (stage approve แบบ escalated / มูลค่าสูง — UI เดียวกับ chain Approver พื้นฐาน) &nbsp;·&nbsp; **โมดูล:** [purchase-request](/th/inventory/purchase-request) &nbsp;·&nbsp; **Scenario:** ~7
> **หมวด:** Happy Path &nbsp;·&nbsp; Permission &nbsp;·&nbsp; Validation
> **E2E coverage:** ยังไม่มี persona-journey spec เฉพาะของ Procurement Manager; เส้นทาง escalation / มูลค่าสูงถูกทดสอบผ่าน fixture `gmTest` ใน `tests/301-pr.spec.ts` ใน `../carmen-frontend-e2e/`
>
> **เข้าสู่ระบบด้วย:** GM — `carmensoftware.dev+gm@gmail.com` · [บัญชีทดสอบทั้งหมด](/th/inventory/test-accounts)

> **Executable coverage (2026-09-22; นับ spec 301 ซ้ำ 2026-11-28)** มีเพียง block `gmTest` ของ `../carmen-frontend-e2e/tests/301-pr.spec.ts` (รวม 106 test) ที่แตะ persona นี้; case ที่ catalogue ไว้ใน gap อยู่ใน `docs/test-cases/gaps/301-pr-core-gap.md` (46 case) และ `gaps/303-pr-approver-journey-gap.md` (37 — UI เดียวกัน) ไม่มี spec, gap report หรือ story `3xx-pr-procurement-manager`

หน้านี้จับ test scenario ที่ persona Procurement Manager ขับในโมดูล `purchase-request` ตามที่บันทึกใน [03-user-flow-procurement-manager.md](./03-user-flow-procurement-manager.md) source ปัจจุบันไม่มีหน้าจอเฉพาะของ Procurement Manager — persona นี้คือ stage role `approve` ใน workflow **เดียวกัน** กับ chain Approver พื้นฐาน โดยเข้าถึงผ่าน threshold-based escalation (`PR_AUTH_005`, ยืนยันแล้ว) หรือ workflow route ตรง Scenario ด้านล่างเป็น subset ระดับ stage-escalated ของ scenario Approver พื้นฐานใน [04-test-scenarios-approver.md](./04-test-scenarios-approver.md); scenario ระดับบรรทัดและ threshold-boundary ของหน้านั้นใช้ที่นี่ตรงตัวเช่นกัน *(scenario ด้าน delegation ของหน้านั้นไม่ใช้ — `PR_AUTH_006` ยังไม่ยืนยัน ดู correction note ที่หน้านั้น)*

> ⚠️ **หมายเหตุความคลาดเคลื่อน:** เนื้อหารุ่นก่อนหน้าของหน้านี้อธิบาย "configurational surface" (scoring weight ของ Vendor Allocation Rules, override priority ต่อ vendor, bulk action Stuck PR Oversight) พร้อม scenario เพิ่มเติมอีก ~20 รายการ ไม่พบหน้าจอ, route หรือ endpoint ที่ตรงกันใน `../carmen-frontend/` หรือ `../carmen-turborepo-backend/` ในรอบตรวจสอบนี้ — ดูรายการ discrepancy log ใน progress log ของการ resync scenario เหล่านั้นถูกลบออกแทนที่จะคงไว้เป็นเนื้อหาสมมติ

## 1. Happy Path

| # | Scenario | Pre-condition | Steps | คาดหวัง |
| - | -------- | ------------- | ----- | -------- |
| PM-HP-01 | รับและ review PR ที่ถูก route มา | PR `pr_status = in_progress`, route ไปยัง Procurement Manager เพราะเงื่อนไข `routing_rules` บน `total_amount` match (`PR_AUTH_005`) หรือผ่านการตั้งค่า workflow ตรง | เปิด **My Approval** (`/procurement/my-approval`) หรือแท็บ **My Pending** ของ list PR; เปิด PR; review header, บรรทัด, Workflow History และ comment *(panel Budget Impact — ยังไม่มี ดูแท็บ Budgets แบบอ่านอย่างเดียว `PR_VAL_015`)* | หน้า PR detail load ด้วย UI read-mostly / Edit Mode เดียวกันกับ chain Approver พื้นฐาน; footer แสดง Approve / Reject / Send Back, bulk toolbar แสดง Approve / Reject / Send for Review / Split |
| PM-HP-02 | Approve PR ที่ escalated ที่ stage สุดท้าย | PR อยู่ที่ stage ของ Procurement Manager ซึ่งเป็น stage `approve`-role สุดท้ายของ chain | เข้า Edit Mode, เลือกทั้งหมด, bulk **Approve**, ยืนยัน | `PR_POST_005` fire: `pr_status` พลิก `in_progress → approved`; PR เข้าเกณฑ์สำหรับ dialog Convert-to-PO แยกต่างหาก |
| PM-HP-03 | Reject PR มูลค่าสูงมาก | PR ถูกมอบหมายให้ Procurement Manager / General Manager เพื่ออนุมัติ (`TC-PR-060005`) | เปิด PR; คลิก **Reject**; กรอกเหตุผล; ยืนยัน | `pr_status` พลิกเป็น `voided`; requestor ได้รับแจ้ง; Auditor review เหตุผลได้ภายหลัง |
| PM-HP-04 | ส่ง PR escalated กลับเพื่อแก้ไข | PR อยู่ที่ stage escalated; เหตุผลไม่เพียงพอ | Bulk **Send for Review** พร้อมเหตุผล | `workflow_current_stage` ย้ายกลับหนึ่ง step (หรือถึง create stage ของ Requestor ทั้งหมด — `pr_status` ยังคง `in_progress` ไม่เคยเป็น `draft`) |

## 2. Permission / Authorization

| # | Scenario | พฤติกรรมที่คาด (allow/deny + เหตุผล) |
| - | -------- | --------------------------------------- |
| PM-PERM-01 | Procurement Manager เปิด PR ที่ stage escalated ซึ่งมอบหมายให้ตน | **Allow** — สิทธิ์เดียวกับ chain Approver พื้นฐาน (`PR_AUTH_002`, `PR_AUTH_003`, `PR_AUTH_004`) |
| PM-PERM-02 | Procurement Manager เปิด PR ที่ยังอยู่ stage ก่อนหน้า (เช่น Budget Controller) ที่ยังไม่ escalate | **Deny action, read-only** (ถ้ามองเห็นเลย) — `user_action.execute[]` ของ stage ปัจจุบันไม่มี Procurement Manager |
| PM-PERM-03 | Procurement Manager พยายามแก้ vendor / ราคาต่อหน่วย / ส่วนลด / tax บนบรรทัด | **Deny.** ฟิลด์เหล่านั้นสงวนสำหรับ stage role `purchase` ตาม `PR_AUTH_008`; stage approve-role แบบ escalated ได้เฉพาะ `approved_qty` ตาม `PR_VAL_013` |

## 3. Validation / Error

| # | Scenario | Trigger | Error ที่คาด |
| - | -------- | ------- | -------------- |
| PM-VAL-01 | Reject / Send for Review โดยไม่มีเหตุผล | ทิ้งฟิลด์เหตุผลว่าง, คลิก Confirm | Reject — ปุ่ม Confirm ยังคง disabled หรือ server reject การเรียก; เหตุผลเป็น mandatory ทั้งสอง action |
| PM-VAL-02 | ปรับ `approved_qty` เกิน `requested_qty` | ตั้ง `approved_qty` เกิน `requested_qty` บนบรรทัด, คลิก Approve | **ยอมรับ** — ไม่มีกฎฝั่ง client หรือ server ที่เปรียบเทียบสองค่านี้ (เพดานของ `PR_VAL_013` ยังไม่ยืนยัน) รายงานเฉพาะ `approved_qty` ติดลบ และเฉพาะโดย `POST …/verify` เอกสารรุ่นก่อนคาดว่าจะถูก reject — ไม่มี code path |

## 4. แหล่งอ้างอิง

- ภาพรวมหลัก: [04-test-scenarios.md](./04-test-scenarios.md) — handoff ข้าม persona `X-PR-05` (threshold escalation)
- User flow: [03-user-flow-procurement-manager.md](./03-user-flow-procurement-manager.md)
- กฎทางธุรกิจ: [02-business-rules.md](./02-business-rules.md) Section 4 (`PR_AUTH_005` routing ตาม threshold, ยืนยันแล้ว; `PR_AUTH_006` delegation, ยังไม่ยืนยัน), Section 5 (`PR_POST_003`, `PR_POST_005`, `PR_POST_006`)
- หน้าพี่น้อง: [04-test-scenarios-approver.md](./04-test-scenarios-approver.md) — scenario Approver พื้นฐานที่ชุดนี้ extend ตรงตัว (validation ระดับบรรทัด, edge case threshold-boundary; scenario ด้าน delegation ของหน้านั้นถูก flag ว่ายังไม่ยืนยัน)
- E2E: **ช่องว่าง** — ยังไม่มี `30X-pr-procurement-manager-journey.spec.ts` เฉพาะ Scenario escalation / มูลค่าสูงถูกทดสอบผ่าน fixture `gmTest` ใน `../carmen-frontend-e2e/tests/301-pr.spec.ts` (เช่น `TC-PR-060005`)
- Cross-link: [purchase-order](/th/inventory/purchase-order) — โมดูลปลายน้ำที่รับ PR ที่ final-approved สำหรับการแปลง
