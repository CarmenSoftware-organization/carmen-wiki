---
title: ใบขอซื้อ (Purchase Request) — User Flow — Audit & Config
description: เส้นทางของ Auditor (activity log แบบอ่านอย่างเดียว) และ System Administrator (ตั้งค่า workflow / master data แบบ generic) ในโมดูล purchase-request — ไม่มี workbench เฉพาะ PR
published: true
date: '2026-12-02T07:45:02.000Z'
tags: purchase-request, user-flow, audit-config, inventory, carmen-software
editor: markdown
dateCreated: 2026-05-15T09:00:00.000Z
---

# ใบขอซื้อ (Purchase Request) — User Flow — Audit & Config

> **At a Glance**
> **Persona:** Audit / Config (Auditor + System Administrator) &nbsp;·&nbsp; **โมดูล:** [purchase-request](/th/inventory/purchase-request) &nbsp;·&nbsp; **Surface ที่ยืนยันแล้ว:** activity log แบบ generic ต่อเอกสาร (Auditor, read-only — `/system-admin/activity-log`); workflow-stage editor แบบ generic ที่มีแท็บ **Routing** รองรับ amount/department/category-threshold routing (`/system-admin/workflow`), tax-profile (`/config/tax-profile`), currency + exchange-rate (`/config/currency`, `/config/exchange-rate`), และหน้า user / role (`/system-admin/user`, `/system-admin/role`) ที่ใช้ร่วมกันข้ามทุกประเภทเอกสาร ไม่ใช่เฉพาะ PR (System Administrator) &nbsp;·&nbsp; **ยังไม่ยืนยัน:** "Audit workspace" query builder เฉพาะ PR, "Configuration workspace" เฉพาะ PR, delegation window, default ต่อประเภท PR **หรือการ void PR โดยผู้ดูแลระบบ** (ตรวจสอบซ้ำ 2026-09-22: `purchase-requests.controller.ts` ไม่มี route void; `voided` ถูกเขียนโดย Reject เท่านั้น)
>
> **เข้าสู่ระบบด้วย:** ไม่มีบัญชีทดสอบเฉพาะ — ดู [บัญชีทดสอบ](/th/inventory/test-accounts)

> ⚠️ **แก้ไขใหญ่ในรอบนี้** เวอร์ชันก่อนหน้าของหน้านี้บรรยาย sidebar workspace **"Audit"** เฉพาะทาง พร้อม query builder **"PR Activity Queries"** (audit template, filter chip, การ flag case file, export-approval workflow) และ sidebar workspace **"Configuration"** เฉพาะทางพร้อมหน้าลูก — **PR Workflow Settings** (stage editor บวก panel Threshold Rules, panel preview/forecast, และ versioning ด้วย `effective_from`), **PR Type Defaults**, **Delegation Rules**, **Tax Codes**, และ **Currency Rates** ข้อค้นพบนี้ถูก settle เทียบกับซอร์สปัจจุบันใน `.specs/resync-2026-07-15-progress.md` (commit `df8ab13`, "settle PR audit-config deferral vs system-admin screens") ซึ่งอ่านทุก route ใน `router.tsx` และทุก screen component ใต้ `routes/system-admin/` และ `routes/config/`:
> - **ไม่มี route หรือ component ใดตรงกับ "audit workspace," "PR Activity Queries," หรือ configuration workbench เฉพาะ PR อยู่เลย** ใน `carmen-frontend` และไม่มี "PR detail → Activity Log tab" ด้วย — หน้า detail ของ PR มีเฉพาะ comment sheet
> - "PR Activity Queries" map ได้เพียงบางส่วนกับหน้า **`/system-admin/activity-log`** แบบ generic (`activity-log-component.tsx`): list ธรรมดาที่ filter ได้ตาม `action` / `entity_type` / `user` ไม่ใช่ query-template builder — ไม่มี filter chip เพิ่มเติมนอกจากนี้ ไม่มี PR-specific scoping และไม่มี audit-of-audit log ต่อ query
> - "PR Workflow Settings" map กับ stage editor **`/system-admin/workflow`** แบบ generic (จริง: stages, SLA, assigned users, `hide_fields` สำหรับแถว `workflow_type = purchase_request` เป็นหนึ่งในหลายประเภท) ซึ่งมีแท็บ **Routing** ด้วย — การค้นหาทั่ว repo ทั้ง workflow route ฝั่ง frontend และ backend สำหรับคำ `threshold` และ `delegat` ไม่พบคำตรงกัน แต่รอบตรวจสอบติดตาม (2026-07-29) ที่ค้นหาด้วยคำที่ implementation ใช้จริง (`routing_rules`, `total_amount`, `evaluateCondition`) พบว่าแท็บ Routing นี้**คือ**กลไก amount-threshold routing ที่ live จริง: ชุดกฎต่อ workflow (`tb_workflow.data.routing_rules`) ที่เทียบ `total_amount` (ผลรวม `total_price` ของบรรทัด PR), `department`, หรือ `category` กับ operator (`eq`/`gt`/`lt`/`gte`/`lte`/`between`) แล้วเมื่อตรง จะข้ามหรือกระโดดไป stage ที่ระบุ — ประเมินโดย workflow orchestrator ทั้งตอน submit และทุกครั้งที่ approve กฎที่อิง `category` จะไม่ match เลยอย่างเงียบ ๆ — ไม่มี mapper ของ PR/PO/SR ตัวใดส่ง field `category` ระดับเอกสาร และ condition field ที่หายไปจะประเมินเป็น `false` ไม่ใช่ error (source comment, `workflows.navagation.service.ts` ~บรรทัด 455-456) ไม่มี panel preview/forecast และไม่มี versioning ด้วย `effective_from` (ส่วนที่เป็นการปรุงแต่งสมมติจากเวอร์ชันก่อนหน้าของหน้านี้) และเป็นแบบ generic (ใช้ร่วมกันระหว่าง workflow ของ PR, PO, และ SR) ไม่ใช่ "Threshold Rules panel" เฉพาะ PR ในทางกลับกัน กลไก **delegation** window ไม่พบเลยจากการค้นหาทั้งสองรอบ **นี่หมายความว่ารายการ `PR_AUTH_005`** (amount thresholds) **ใน [02-business-rules.md](./02-business-rules.md) เป็น live behavior ที่ยืนยันแล้ว ส่วนรายการ `PR_AUTH_006`** (delegation) **ยังคงเป็น design intent ที่ยังไม่ยืนยัน** — ทั้งรายการ business-rules และทุกหน้าอื่นในโมดูลนี้ที่อ้างถึงถูกแก้ไขในรอบตรวจสอบติดตามเดียวกันนี้แล้ว
> - "PR Type Defaults" และ "Delegation Rules" **ไม่มี equivalent อยู่เลย** ในซอร์สปัจจุบัน
> - "Tax Codes" map กับหน้า master-data **`/config/tax-profile`** แบบ generic (`tax-profile-component.tsx` / `tax-profile-dialog.tsx`) — ฟิลด์ `tax_rate` แบบแบนต่อแถว ไม่ใช่ตาราง rate แบบ effective-dated
> - "Currency Rates" map กับหน้า master-data **`/config/currency`** + **`/config/exchange-rate`** แบบ generic — ไม่พบ versioning ด้วย `effective_from` บนทั้งสองหน้า
> - "Users & Roles" map กับหน้า access-control จริง **`/system-admin/user`** + **`/system-admin/role`** — generic ไม่ใช่เฉพาะ PR
> pattern นี้ (audit-workspace + configuration-workspace ที่ elaborate โดยไม่มี route ที่ตรงกัน) ถูกพบและแก้ไขอย่างอิสระในรอบ resync ของโมดูล `purchase-order` เอง — ดู [purchase-order/03-user-flow-audit-config.md](/th/inventory/purchase-order/03-user-flow-audit-config) ซึ่งรัน search ทั่ว repo แบบเดียวกันและไม่พบสิ่งใดสนับสนุน workspace ทั้งสองในผลิตภัณฑ์เลย

## 1. บทบาทในโมดูลนี้

**Auditor** เป็น role read-only surface ที่ยืนยันได้มีเพียงหน้า **`/system-admin/activity-log`** แบบ generic — list ที่ filter ได้ของ event `action` / `entity_type` / `user` ข้ามทุกประเภทเอกสาร รวมถึงแถว `purchase_request` — บวก comment sheet ของหน้า detail PR เอง (`tb_purchase_request_comment`, immutable สำหรับแถว `type = system` ตาม `PR_POST_008`) ที่ผู้ใช้ที่มีสิทธิ์อ่าน PR เห็นได้อยู่แล้ว ยังไม่ยืนยันในรอบนี้ว่า role "Auditor" ที่แยกต่างหาก gate surface ใดต่างจากผู้อ่านคนอื่นหรือไม่ Auditor ไม่สามารถ approve, reject, send back, แก้บรรทัด หรือ void PR ได้

**System Administrator** ตั้งค่า workflow definition ที่ PR อ้างอิงผ่าน `workflow_id` (stages, `stage_role`, การเป็นสมาชิกของ `user_action.execute[]`, และกฎ amount/department/category-threshold ในแท็บ **Routing** — เป็น system-config functionality แบบ generic ที่ใช้ร่วมกันข้ามประเภทเอกสารผ่าน `/system-admin/workflow` ไม่ใช่เฉพาะ PR), tax rate (`/config/tax-profile`), currency และ exchange-rate master (`/config/currency`, `/config/exchange-rate`), และ RBAC user/role assignment (`/system-admin/user`, `/system-admin/role`) สวิตช์ระดับ stage สองอย่างที่เปลี่ยนสิ่งที่ผู้อนุมัติ PR เห็นและทำได้ก็อยู่ใน workflow editor เช่นกัน: **hide price** (`price_per_unit`, `total_price`) และ **available actions** ต่อ stage (approve / reject / send back) — ดู `PR_AUTH_010` / `PR_AUTH_011` ใน [02-business-rules](/th/inventory/purchase-request/02-business-rules); และ provider **Ask AI** กับ **นโยบายไฟล์แนบ** (ชนิดไฟล์, ขนาด) ของ BU เป็นการตั้งค่าของ BU (Ask AI อยู่ใต้ System Admin; นโยบายไฟล์แนบตั้งจาก Backstage เท่านั้น) ไม่พบ amount-threshold editor เฉพาะ PR (ตัวจริงเป็น generic ไม่ใช่เฉพาะ PR), delegation-window manager (ไม่มี equivalent อยู่เลย), หรือ screen default ต่อประเภท PR เฉพาะ PR ใดๆ *(สิทธิ์ **void** ระดับสูงตาม `PR_AUTH_007` ถูกอธิบายที่นี่ว่ายืนยันแล้วในเอกสารรุ่นก่อน — ไม่ใช่: ไม่มี endpoint void ใน `purchase-requests.controller.ts`, ไม่มี control Void ในฟอร์ม PR และ `enum_purchase_request_doc_status.voided` ถูกเขียนโดยเส้นทาง Reject ของผู้อนุมัติเท่านั้น `purchase-request.service.ts:2201` Backstage super-admin ทำได้เพียง bypass กฎ*ความเป็นเจ้าของ*ตอนลบ `draft` (`PR_VAL_018`))*

### ตำแหน่งเทียบกับ flow transactional

```mermaid
graph LR
    subgraph transactional["Transactional Happy Path"]
        draft(("draft")) --> inprog(("in_progress"))
        inprog --> approved(("approved"))
        approved --> completed(("completed"))
        inprog --> voided(("voided"))
    end
    auditor["Auditor<br/>(read-only activity log)"]:::audit -.->|"อ่าน /system-admin/activity-log,<br/>PR comments"| transactional
    sysadmin["System Administrator<br/>(generic system-config)"]:::cfg -.->|"Workflow / tax / currency / RBAC<br/>(shared config)"| transactional
    sysadmin -.->|"Delete a draft as super-admin (PR_VAL_018)"| draft
    classDef audit fill:#eab308,color:#000,stroke:#eab308;
    classDef cfg fill:#7c3aed,color:#fff,stroke:#7c3aed;
```

### ตารางสิทธิ์ — Action × Sub-persona (Audit / Config)

| Action | Auditor | System Administrator |
|---|---|---|
| อ่าน `/system-admin/activity-log` (filter ตาม `action` / `entity_type` / `user`) | ✅ | ✅ |
| อ่าน header / บรรทัด / `tb_purchase_request_comment` ของ PR (ผ่านหน้า detail PR เหมือนผู้อ่านทั่วไป) | ✅ | ✅ |
| แก้ workflow stages / `stage_role` / `user_action.execute[]` (`/system-admin/workflow`, generic) | ❌ | ✅ |
| แก้ tax rate (`/config/tax-profile`, generic) | ❌ | ✅ |
| แก้ currency / exchange-rate master (`/config/currency`, `/config/exchange-rate`, generic) | ❌ | ✅ |
| แก้ RBAC user / role assignment (`/system-admin/user`, `/system-admin/role`, generic) | ❌ | ✅ |
| ตั้งค่ากฎ routing ตาม amount threshold (แท็บ **Routing** ของ `/system-admin/workflow`, generic) | ❌ | ✅ |
| ตั้งค่า delegation window | **ยังไม่ยืนยันว่ามีอยู่จริง** | **ยังไม่ยืนยันว่ามีอยู่จริง** |
| แก้ header / บรรทัด / vendor / pricing ของ PR | ❌ | ❌ |
| Approve / Reject / Send-back / Split-Reject | ❌ | ❌ |
| Void PR ที่ in-flight หรือ approved (`PR_AUTH_007`) | **ยังไม่ยืนยันว่ามีอยู่** | **ยังไม่ยืนยันว่ามีอยู่** |
| ลบ PR สถานะ `draft` ของผู้ใช้อื่น (super-admin bypass กฎความเป็นเจ้าของ, `PR_VAL_018`) | ❌ | ✅ (Backstage super-admin เท่านั้น) |

## 2. Entry Point และ Primary Flow

### 2.1 Auditor

**Entry point:** Sidebar → **System Admin** → **Activity Log** (`/system-admin/activity-log`) **ยังไม่ยืนยัน:** query workspace ที่ scope เฉพาะ PR, ตัวเลือก query-template, หรือหน้า drill-down นอกเหนือจาก detail sheet ของ activity log เอง

**Flow ที่ยืนยันแล้ว:** เปิด `/system-admin/activity-log`, filter ด้วย `entity_type = purchase_request` (หรือ filter `action` / `user` ที่แคบกว่า) และ review list ที่ได้ — แต่ละแถวแสดง action, actor, และ timestamp; คลิกแถวเปิด detail sheet (`activity-log-detail-sheet.tsx`) พร้อม event payload ที่บันทึกไว้ สำหรับ comment history ของ PR เฉพาะ เปิดหน้า detail PR โดยตรงและอ่าน `tb_purchase_request_comment` (แถว `type = system` immutable ตาม `PR_POST_008`) ไม่มีการเปลี่ยนสถานะ PR จากทั้งสอง read path

### 2.2 System Administrator

**Entry point:** screen system-config และ config แบบ generic — **`/system-admin/workflow`** (workflow stages และ stage-role assignment), **`/config/tax-profile`** (tax rate), **`/config/currency`** และ **`/config/exchange-rate`** (currency master และ rate), และ **`/system-admin/user`** / **`/system-admin/role`** (RBAC) ไม่มีตัวใดเฉพาะ PR แต่ละตัวใช้ร่วมกันข้ามทุกประเภทเอกสารในผลิตภัณฑ์ และ document ไว้ในตัวของมันเองภายใต้ [system-config](/th/inventory/system-config) (นอกขอบเขตที่จะ duplicate ที่นี่)

**Flow ที่ยืนยันแล้ว:** เปิด screen ที่เกี่ยวข้อง, แก้ไขแถว (workflow stage / `stage_role` / assigned user, tax rate, exchange rate, หรือ role-permission grant) และ save การแก้ workflow มีผลกับ PR ที่สร้างหลังการเปลี่ยน; PR ที่อยู่ใน `in_progress` แล้วยังคง `workflow_id` และ stage cursor ที่ assign ไว้ ดังนั้น PR ที่ in-flight ไม่ถูก reroute เงียบๆ กลางทาง workflow ด้วยการแก้ stage-definition ภายหลัง (เป็นผลจากที่ workflow ถูกอ้างอิงด้วย ID ไม่ใช่ re-resolve แบบ live — ขอบเขตจริงของพฤติกรรม "snapshot" นอกเหนือจากนี้ยังไม่ verified ในรอบนี้) **ยังไม่ยืนยัน:** panel preview/forecast ใดๆ ที่แสดงจำนวน PR ที่ in-flight หรือคาดการณ์ที่ได้รับผลกระทบก่อน save หรือ configuration history แบบ versioned/effective-dated สำหรับ screen เหล่านี้

## 3. Decision Branches

- **หาก Auditor พบช่องว่างใน activity log หรือ entry ที่ผิดปกติ**: escalate นอกโมดูล — ไม่พบ feature "case file" หรือการ flag เฉพาะ PR ที่ยืนยันได้ feature activity-log หรือ audit-trail แบบ generic นอกเหนือจาก list ที่ filter ได้ ถ้ามีอยู่ document ไว้ใน [reporting-audit](/th/inventory/reporting-audit) ไม่ใช่ที่นี่
- **หาก Sysadmin ต้องยุติ PR ที่ค้าง** (เช่น การแก้ workflow ทำให้ไม่มี approver ที่เหมาะสมเหลือที่ stage หนึ่งหลังการเปลี่ยน RBAC): **ไม่มี** void โดยผู้ดูแลระบบและไม่มีกลไก delegation remediation ที่ยืนยันได้มีเพียงการแก้ assigned user ของ stage ใน `/system-admin/workflow` เพื่อให้มีคน Reject หรือ Approve ได้ หรือ — เฉพาะ `draft` — ลบมันในฐานะ super-admin
- **หาก Sysadmin แก้ tax rate, exchange rate, หรือ workflow stage ขณะที่ PR อยู่ in-flight ภายใต้ค่าเก่า**: การแก้ไม่ปรากฏว่าเขียนทับ field ที่ snapshot ไว้แล้วของ PR ที่ in-flight แบบย้อนหลัง (`exchange_rate`, `vat_rate` ฯลฯ ที่ capture ตอน submit — ดู [02-business-rules.md](./02-business-rules.md) Section 6) แต่ไม่พบ preview panel ฝั่ง configuration หรือจำนวน PR ที่ได้รับผลกระทบที่ยืนยันว่าสิ่งนี้ surface ให้ Sysadmin เห็นก่อน save

## 4. Exit Point / Handoffs

ทั้งสอง role ไม่ transition PR ข้าม `enum_purchase_request_doc_status = { draft, in_progress, voided, approved, completed }` ผ่านเส้นทาง read หรือ configuration ที่บรรยายข้างต้น

- **Auditor** — การอ่าน activity log ไม่เปลี่ยนสถานะเลย remediation ใดที่ review ของ Auditor surface ถูก handoff แบบ out-of-band ไปยัง Finance, Compliance, หรือ System Administrator
- **System Administrator (configuration)** — การแก้ workflow / tax / currency / RBAC ถูก save และมีผลกับ PR ในอนาคตและ (สำหรับ RBAC) action ในอนาคต ไม่เคยเปลี่ยน `pr_status` ของ PR เอง
- **System Administrator (ลบโดย super-admin)** — action เดียวที่กระทบ PR ซึ่งยืนยันได้สำหรับแกน persona นี้: soft-delete `draft` ของผู้ใช้อื่น (`PR_VAL_018` / `PR_POST_009`) ไม่เปลี่ยน `pr_status` — row แค่หายไป *(void โดยผู้ดูแลระบบตาม `PR_AUTH_007` เคยระบุในเอกสารรุ่นก่อน — ยังไม่ยืนยัน)*

## 5. แหล่งอ้างอิง

- ภาพรวม parent: [03-user-flow.md](./03-user-flow.md)
- กฎการให้สิทธิ์: [02-business-rules.md](./02-business-rules.md) Section 4 — `PR_AUTH_002` (ผู้ execute ต่อ stage), `PR_AUTH_007` (void ระดับสูง — **ยังไม่ยืนยัน**), `PR_AUTH_008` (ความเป็นเจ้าของ `enum_stage_role` สำหรับ PO conversion) **`PR_AUTH_005`** (amount thresholds) เป็น live behavior ที่ยืนยันแล้วผ่านแท็บ **Routing** ของ `/system-admin/workflow` (ดู correction note ด้านบน) **`PR_AUTH_006`** (delegation) ยังคงไม่ยืนยัน — ไม่พบโค้ด delegation ที่ตรงกันเลย
- กฎการ post: [02-business-rules.md](./02-business-rules.md) Section 5 — `PR_POST_006` (reject), `PR_POST_009` (ลบ draft), `PR_POST_008` (audit comment ที่ immutable)
- กฎ cross-module: [02-business-rules.md](./02-business-rules.md) Section 6 — snapshot semantics (`exchange_rate`, ฟิลด์ tax) ที่ capture ตอน submit เกี่ยวข้องกับสิ่งที่การแก้ master-data ของ Sysadmin มีผลย้อนหลังหรือไม่
- เกี่ยวข้อง (generic config ไม่ใช่เฉพาะ PR): [system-config/workflow](/th/inventory/system-config/workflow)
- Sibling: [03-user-flow-requestor.md](./03-user-flow-requestor.md) — persona ต้นน้ำที่ action ปรากฏใน activity log
- Sibling: [03-user-flow-approver.md](./03-user-flow-approver.md) — การตัดสินใจใน approval chain ที่จับใน `workflow_history` สำหรับ audit review
- Sibling: [03-user-flow-purchaser.md](./03-user-flow-purchaser.md) — persona ปลายน้ำที่ handoff การแปลงเป็น PO สังเกตได้ใน activity log
- Sibling: [03-user-flow-procurement-manager.md](./03-user-flow-procurement-manager.md) — เส้นทาง escalation สำหรับ PR ที่ค้าง ซึ่งไม่ผ่านแกน persona นี้
- Cross-link: [purchase-order/03-user-flow-audit-config.md](/th/inventory/purchase-order/03-user-flow-audit-config) — โมดูลพี่น้องที่พบและแก้ไข narrative audit/config-workspace แบบเดียวกันอย่างอิสระ; รายการ search ทั้งหมดที่รัน
- Cross-link: [inventory-adjustment](/th/inventory/inventory-adjustment) — โมดูลพี่น้องที่มี audit surface เป็น generic activity log เท่านั้นเหมือนกัน
