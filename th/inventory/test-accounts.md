---
title: บัญชีทดสอบ (Test Accounts)
description: บัญชีทดสอบ E2E ที่ต้องใช้ login สำหรับแต่ละหน้า persona ใน Inventory และ TEST business unit ที่ใช้ทดสอบ
published: true
date: '2026-12-02T11:00:00.000Z'
tags: test-accounts, e2e, qa, inventory, carmen-software
editor: markdown
dateCreated: 2026-12-02T07:45:02.000Z
---

# บัญชีทดสอบ (Test Accounts)

> **At a Glance**
> **สำหรับ:** tester ที่รัน scenario ใน book นี้ &nbsp;·&nbsp; **ที่มา:** `../carmen-frontend-e2e/tests/test-users.ts`, spec ใต้ `tests/` และ manual catalog ใต้ `docs/test-cases/`
> **หลักจำ:** ทุกหน้า `03-user-flow-*` / `04-test-scenarios-*` มีบรรทัด **เข้าสู่ระบบด้วย** อยู่ด้านบน — หน้านี้คือที่มาของบรรทัดเหล่านั้น

## 1. บัญชีทดสอบ

ชุดทดสอบ E2E ใช้ 9 บัญชี บัญชีละหนึ่ง role **ไม่มี**รหัสผ่านใน wiki นี้ — ดูได้จาก `tests/test-users.ts` ใน repo E2E

| Role | อีเมลสำหรับ login | การใช้งานหลักในชุดทดสอบ E2E |
|---|---|---|
| Requestor | `carmensoftware.dev+requestor@gmail.com` | สร้าง PR; เป็นบัญชีสิทธิ์น้อยที่ใช้ทดสอบกรณีถูกปฏิเสธสิทธิ์เป็นส่วนใหญ่ |
| HOD | `carmensoftware.dev+hod@gmail.com` | ขั้นอนุมัติ PR ขั้นเดียวบน TEST BU (workflow: Create → HOD Approval → Purchase); อนุมัติ SR; My Approvals |
| Purchase | `carmensoftware.dev+purchase@gmail.com` | ขั้นจัดซื้อ, PO, GRN, credit note, สร้าง/จ่าย SR, review period-end |
| FC | `carmensoftware.dev+fc@gmail.com` | ขั้นอนุมัติ PO (`403-po-approver-journey`); อนุมัติ GRN / CN; ฝั่ง PR ใช้แค่ทดสอบปฏิเสธสิทธิ์และขอบเขต |
| GM | `carmensoftware.dev+gm@gmail.com` | ทดสอบขอบเขตการ reject PR มูลค่าสูง (`301-pr.spec.ts`) — TEST BU ไม่มีขั้น escalate |
| Owner | `carmensoftware.dev+owner@gmail.com` | ยังไม่มี spec ฝั่ง inventory ใช้ |
| StoreManager | `carmensoftware.dev+storemanager@gmail.com` | ดูสต็อกได้อย่างเดียว — มีแค่ `stock_out.view` ชุดทดสอบจึง**ไม่**ใช้บัญชีนี้ทำ adjustment |
| Budget | `carmensoftware.dev+budget@gmail.com` | ทดสอบปฏิเสธสิทธิ์การดู PR; อนุมัติ AP payment |
| Admin | `carmensoftware.dev+admin@gmail.com` | Master data, inventory adjustment, physical count, spot check, setup — ข้ามการตรวจสิทธิ์ |

หน้า wiki และ spec รุ่นเก่าอ้าง `<role>@blueledgers.com` ซึ่งเป็น alias ของอีเมลข้างบน (`tests/fixtures/auth.paths.ts`)

## 2. TEST business unit

| รหัส BU | วิธีคิดต้นทุน | หมายเหตุ |
|---|---|---|
| `BU-GR2VYNKQ` | average | ค่าเริ่มต้น — ใช้ตัวนี้ถ้าหน้าไม่ได้ระบุเป็นอย่างอื่น |
| `BU-96EAT3GX` | fifo | สำหรับ scenario ต้นทุนแบบ FIFO |
| `BU-0706T34Y` | average_per_location | สำหรับ scenario ต้นทุนเฉลี่ยแยกตาม location |

ทั้ง 9 บัญชีเข้าได้ทั้ง 3 TEST BU

> ⚠️ **ใช้ร่วมกับ automation** BU เหล่านี้ถูกสร้างข้อมูลใหม่ด้วย `bun run data:reset --bu <code|all>` และชุดทดสอบปิดงวด (`9xx-period-close-*`) แก้ข้อมูลบางส่วนแบบย้อนกลับไม่ได้ ข้อมูลที่สร้างเองด้วยมืออาจถูกล้างหรือเปลี่ยนเมื่อ automation รัน — จดเลขเอกสารไว้ก่อนใช้อ้างอิง ชุด E2E ทดสอบ frontend ที่ `E2E_BASE_URL` (ค่าเริ่มต้น `http://localhost:3000`); repo E2E ไม่ได้กำหนด environment กลางไว้

ชุดทดสอบ `movement` และ `period-close` (ต้องเปิดใช้เอง) ใช้บัญชี**อีกชุดหนึ่ง** (`admin@`, `requestor@`, `purchase@`, `hod@`, `fc@carmen.com`) บน BU CARMEN-AVG / CARMEN-FIFO (`tests/movement-users.ts`) หน้าใน book นี้ใช้ 9 บัญชีข้างบน เว้นแต่จะระบุไว้

> **`BLAVG` เป็นชื่อ BU เก่า** ชื่อเทส E2E, annotation, comment ใน helper และ persona doc ใน repo E2E (`docs/persona-doc/`) รุ่นเก่ายังเขียนว่า "BU = BLAVG" แต่บัญชีทดสอบไม่ได้อยู่ใน BU ชื่อ BLAVG บัญชีทั้งหมดใช้ TEST BU ข้างบน และชุดเทสตั้ง `BU_CODE` เป็น `BU-GR2VYNKQ` ให้อ่าน "BLAVG" เป็น `BU-GR2VYNKQ` ส่วน `SEED_BU_CODE=BLAVG` ใน `.env.example` ไม่มีผลกับ `data:reset` เพราะคำสั่งนี้ใช้ TEST BU และบัญชี admin ของ BU นั้นเสมอ

## 3. ตาราง persona → บัญชี

"ไม่มีบัญชีทดสอบเฉพาะ" หมายถึง persona นั้นไม่มี role จริงใน source ปัจจุบัน (หน้า correction / status) หรือเป็นบุคคลภายนอกที่ไม่มี login ส่วนกรณีที่ฟังก์ชันมีอยู่แต่ไม่มีบัญชีเฉพาะ persona ตารางจะระบุ **Admin** — ทำ action ได้ แต่เพราะข้ามการตรวจสิทธิ์ จึง**ใช้ทดสอบแถว permission ไม่ได้**

| โมดูล | Persona | เข้าสู่ระบบด้วย | ที่มา | หมายเหตุ |
|---|---|---|---|---|
| costing | auditor | ไม่มีบัญชีทดสอบเฉพาะ | หน้า correction (2026-07-22) — พื้นผิวที่อ้างไม่มีใน source | — |
| costing | finance | ไม่มีบัญชีทดสอบเฉพาะ | หน้า correction (2026-07-22) — ไม่มี Finance role หรือ permission key | — |
| costing | inventory-controller | ไม่มีบัญชีทดสอบเฉพาะ | หน้า correction (2026-07-22) | พฤติกรรมต้นทุนทดสอบผ่าน flow adjustment และ GRN (Admin / Purchase) |
| good-receive-note | audit-config | ไม่มีบัญชีทดสอบเฉพาะ | หน้า correction — ไม่มี GRN config console หรือ RBAC panel | — |
| good-receive-note | finance | ไม่มีบัญชีทดสอบเฉพาะ | หน้า status — GRN ไม่มี Finance persona หรือหน้าจอ | AP Invoice from GRN ทดสอบด้วย Admin (`805-ap-from-grn.spec.ts`) |
| good-receive-note | purchaser | Purchase | `501-grn.spec.ts` (`purchaseTest`) | ขั้นอนุมัติใช้ FC |
| good-receive-note | receiver | Purchase | `501-grn.spec.ts` — รับของ / commit ด้วย Purchase | ไม่มีบัญชี store-keeper สำหรับ GRN |
| inventory | audit-config | ไม่มีบัญชีทดสอบเฉพาะ | หน้า correction (2026-07-15) | — |
| inventory | finance | ไม่มีบัญชีทดสอบเฉพาะ | หน้า correction (2026-07-15) | — |
| inventory | inventory-controller | Purchase | `900-period-end.spec.ts` — list / review ด้วย Purchase | แถวปฏิเสธสิทธิ์ใช้ Requestor; activity log ใช้ Admin |
| inventory | store-keeper | Purchase | spec `501-grn`, `601-cn`, `701-sr` — เอกสารเคลื่อนไหวสต็อกรันด้วย Purchase | — |
| inventory-adjustment | audit-config | ไม่มีบัญชีทดสอบเฉพาะ | Correction notice | master เหตุผลการปรับทดสอบด้วย Admin (`031-adjustment-type.spec.ts`) |
| inventory-adjustment | finance | ไม่มีบัญชีทดสอบเฉพาะ | Correction notice — ไม่มีคิวอนุมัติของ Finance | — |
| inventory-adjustment | inventory-controller | Admin | `731` / `732-inventory-adjustment*.spec.ts` — ใช้ Admin เพราะ StoreManager มีแค่ `stock_out.view` | ไม่มีบัญชีเฉพาะ; Admin ทดสอบแถว permission ไม่ได้ |
| inventory-adjustment | store-keeper | Admin | เหมือน inventory-controller (สิทธิ์และหน้าจอเดียวกัน) | ไม่มีบัญชีเฉพาะ |
| physical-count | audit-config | ไม่มีบัญชีทดสอบเฉพาะ | กลุ่ม persona ที่ยืนยันแล้วว่าไม่มี | — |
| physical-count | count-lead | Admin | Manual catalog `docs/test-cases/750-physical-count.md` (Admin) — ไม่มี Playwright spec | ไม่มีบัญชีเฉพาะ |
| physical-count | counter | Admin | catalog เดียวกับ count-lead | ไม่มีบัญชีเฉพาะ |
| product | product-admin | Admin | `101-product-category.spec.ts`, `044-eco.spec.ts` (Admin) | — |
| product | purchaser | Purchase | `101-product-category.spec.ts`, `301-pr.spec.ts` — ใช้ catalogue แบบอ่านอย่างเดียว | — |
| product | store-keeper | Purchase | spec `501-grn`, `701-sr` — ค้นสินค้าระหว่างรับของ / จ่ายของ | อ่านอย่างเดียว |
| purchase-order | audit-config | ไม่มีบัญชีทดสอบเฉพาะ | ไม่มี PO config workbench ใน source ปัจจุบัน | — |
| purchase-order | finance | FC | `601-cn.spec.ts`, `403-po-approver-journey.spec.ts` (`fcTest`) | หน้านี้ระบุว่า Finance ยังไม่ยืนยันว่าเป็น persona แยก |
| purchase-order | procurement-manager | FC | `403-po-approver-journey.spec.ts` (`fcTest`) | ผู้อนุมัติตามขั้น workflow |
| purchase-order | purchaser | Purchase | spec `401-po`, `402-po-purchaser-journey` | — |
| purchase-order | receiver | Purchase | `401-po.spec.ts` | — |
| purchase-order | vendor | ไม่มีบัญชีทดสอบเฉพาะ | บุคคลภายนอก — ไม่มี login Carmen Blue | — |
| purchase-request | approver | HOD | `303-pr-approver-journey.spec.ts` (`hodTest`) | workflow PR ของ TEST BU มีขั้นอนุมัติเดียว (HOD); FC / GM / Budget ใช้แค่ทดสอบสิทธิ์และขอบเขต |
| purchase-request | audit-config | ไม่มีบัญชีทดสอบเฉพาะ | ไม่มี PR config workbench ใน source ปัจจุบัน | — |
| purchase-request | procurement-manager | GM | `301-pr.spec.ts` (`gmTest`) | ทดสอบขอบเขตการ reject มูลค่าสูงเท่านั้น (`301-pr.spec.ts`); TEST BU ไม่มีขั้น escalate |
| purchase-request | purchaser | Purchase | `304-pr-purchaser-journey.spec.ts` (`purchaseTest`) | — |
| purchase-request | requestor | Requestor | spec `302-pr-creator-journey`, `311-pr-returned-flow` (`requestorTest`) | — |
| recipe | audit-config | Admin | spec master data `110`, `111`, `121`, `131` (Admin) | — |
| recipe | chef | Admin | Manual catalog `docs/test-cases/120-recipe.md` (Admin) — ไม่มี recipe spec | ไม่มีบัญชีเฉพาะ |
| recipe | cost-controller | Admin | catalog เดียวกัน | ไม่มีบัญชีเฉพาะ |
| recipe | outlet-manager | Admin | catalog เดียวกัน | ไม่มีบัญชีเฉพาะ; persona อ่านอย่างเดียว |
| recipe | procurement-fb-ops | Admin | catalog เดียวกัน | ไม่มีบัญชีเฉพาะ |
| spot-check | audit-config | ไม่มีบัญชีทดสอบเฉพาะ | กลุ่ม persona ที่ยืนยันแล้วว่าไม่มี | — |
| spot-check | counter | Admin | Manual catalog `docs/test-cases/760-spot-check.md` (Admin) — ไม่มี Playwright spec | ไม่มีบัญชีเฉพาะ |
| spot-check | inventory-controller | Admin | catalog เดียวกัน | ไม่มีบัญชีเฉพาะ |
| store-requisition | approver | HOD | `701-sr.spec.ts` (`hodTest`) | ขั้นสูงกว่าตาม SR workflow |
| store-requisition | audit-config | ไม่มีบัญชีทดสอบเฉพาะ | กลุ่ม persona ที่ส่วนใหญ่ยังไม่ยืนยัน | — |
| store-requisition | fulfiller | Purchase | `720-stock-issue.spec.ts` — ขั้น issue ด้วย Purchase | — |
| store-requisition | receiver | ไม่มีบัญชีทดสอบเฉพาะ | ยังไม่ยืนยันว่าเป็น persona แยก | — |
| store-requisition | requester | Purchase | `701-sr.spec.ts` — สร้าง / บันทึก / submit ด้วย Purchase | แถวปฏิเสธสิทธิ์ใช้ Requestor |
| vendor-pricelist | audit-config | ไม่มีบัญชีทดสอบเฉพาะ | หน้า correction | — |
| vendor-pricelist | finance | ไม่มีบัญชีทดสอบเฉพาะ | หน้า correction | — |
| vendor-pricelist | purchaser | Purchase | spec `150-vendor`, `159-pl` (Purchase) | Template (`160-pl-template`) ใช้ Admin |
| vendor-pricelist | vendor | ไม่มีบัญชีทดสอบเฉพาะ | บุคคลภายนอก — ใช้ portal ผ่าน token เท่านั้น | — |

## 4. Edge Cases

| กรณี | สิ่งที่ต้องทำ |
|---|---|
| อนุมัติหลายขั้น | workflow PR ของ TEST BU คือ Create → HOD Approval → Purchase scenario ที่มีขั้นอนุมัติมากกว่านี้ต้องใช้ BU ที่ตั้ง workflow ไว้แบบนั้น; login ด้วยผู้ใช้ของแต่ละขั้นตามลำดับ — แถว scenario จะระบุบัญชีถ้าต่างจากบัญชีหลักของหน้า |
| Scenario ปฏิเสธสิทธิ์ | ใช้บัญชีที่แถวระบุ (ส่วนใหญ่คือ Requestor) ห้ามใช้ Admin — Admin ข้ามการตรวจสิทธิ์ |
| Persona ที่ map ไป Admin | ใช้ได้กับแถว happy path และ validation; แถว permission ทดสอบไม่ได้จนกว่าจะมีบัญชีเฉพาะ |
| หน้า correction / status | ไม่มีบัญชี — หน้าเหล่านี้บันทึกสิ่งที่**ไม่มี**อยู่จริง |
| `bann@`, `pa@`, `sk@blueledgers.com` ในแถวเก่า | ไม่มีบัญชีทดสอบปัจจุบันที่ตรงกัน; ใช้บัญชีตามบรรทัด เข้าสู่ระบบด้วย ของหน้า |
| Scenario ขึ้นกับวิธีคิดต้นทุน | สลับไปใช้ TEST BU ที่ตรงกัน (§2) |
| เทส E2E หรือ persona doc เขียนว่า "BU = BLAVG" | ชื่อเก่า — ใช้ `BU-GR2VYNKQ` (§2) ถ้า case fail พร้อมกันหลายตัว ให้เปิด screenshot ของ failure ดูก่อนจะสรุปว่าเป็นเพราะ BU |

## 5. Recommendations

- เมื่อเพิ่มหน้า persona ใหม่ ให้เพิ่มแถวใน §3 และบรรทัด เข้าสู่ระบบด้วย ในหน้านั้นใน change เดียวกัน
- เมื่อชุด E2E มีบัญชีเฉพาะเพิ่ม (เช่น role store-keeper หรือ physical-count) ให้แทนแถว Admin ข้างบน เพื่อให้ทดสอบแถว permission ได้
- รัน `bash scripts/check_login_as.sh th` (และ `en`, `parity`) ก่อนเปิด PR ที่แก้หน้า persona
