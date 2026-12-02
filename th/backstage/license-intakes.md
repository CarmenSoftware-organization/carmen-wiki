---
title: License Intakes (คิวใบขายไลเซนส์)
description: คิวใบขายไลเซนส์ที่ license master ส่งเข้ามา — ใบขายทุกใบรอเป็น pending จนกว่าเจ้าหน้าที่จะเลือก business unit ตรวจการทับซ้อน แล้วยืนยัน (ออกไลเซนส์) หรือปฏิเสธ มีทั้ง API push สำหรับเครื่องและคิวสำหรับเจ้าหน้าที่
published: true
date: 2026-12-02T12:08:02.000Z
tags: book/backstage, license-intakes
editor: markdown
dateCreated: 2026-12-02T12:08:02.000Z
---

# License Intakes (คิวใบขายไลเซนส์)

**license intake** คือใบขายหนึ่งใบที่ระบบ **license master** ภายนอกส่งเข้ามาใน Backstage การ push ไม่สร้างไลเซนส์ใด ๆ ทุก intake รอในคิวเป็น `pending` จนกว่าเจ้าหน้าที่ที่มี `subscription.approve` จะเลือก business unit ที่ใบขายนั้นเป็นของ แล้วกดยืนยัน การยืนยันออกไลเซนส์ seat, subscription, interface, storage และ AI credit ที่ขายไว้ภายใน transaction เดียว intake ที่ถูกปฏิเสธจะถูกเก็บไว้พร้อมเหตุผลและยืนยันภายหลังไม่ได้อีก

> **At a Glance**
> **หน้าจอ:** `LicenseIntakeManagement` (`/license-intakes`) · `LicenseIntakeDetail` (`/license-intakes/:id`) &nbsp;·&nbsp; **Nav:** กลุ่ม License Management, `permission: 'subscription.read'`, `feature: 'license_intakes'`, ป้ายจำนวนที่รอ &nbsp;·&nbsp; **คีย์:** `subscription.read` (ดู), `subscription.approve` (ยืนยัน ปฏิเสธ) &nbsp;·&nbsp; **API:** `POST api-system/license-intakes` (เครื่อง) · `api-system/backstage/license-intakes` (เจ้าหน้าที่) &nbsp;·&nbsp; **ตาราง:** `tb_license_intake`

## 1. ภาพรวม

สองฝั่งมาพบกันที่ตารางเดียว:

- **ฝั่งเครื่อง** license master เรียก `POST /api-system/license-intakes` ด้วย `x-app-id` + `x-app-secret` ของแอปพลิเคชัน `license-master` หนึ่งครั้งคือหนึ่งใบขาย ใช้ `source_sale_id` เป็นคีย์ การส่งใบขายเดิมซ้ำปลอดภัย (idempotent) แต่การส่งซ้ำด้วยรายละเอียดที่ต่างไปจะถูกปฏิเสธ ดู [Lifecycle](/th/backstage/license-intakes/lifecycle) §2
- **ฝั่งเจ้าหน้าที่** `/license-intakes` แสดงคิว (ตัวกรองเริ่มต้น **Pending**) หน้ารายละเอียดแสดงสิ่งที่ขาย ให้ผู้อนุมัติเลือก business unit ปลายทาง (BU ที่ผูกกับลูกค้าจะถูกแนะนำก่อน) แสดงไลเซนส์ที่ BU นั้นมีอยู่พร้อมคำเตือนการทับซ้อน และมีปุ่ม **Confirm** และ **Reject** ดู [UI Screens](/th/backstage/license-intakes/ui-screens)

แถวใน sidebar มีป้ายจำนวน intake ที่รออยู่ (`countKey: licenseIntakesPending`) ดึงครั้งเดียวตอน mount และอีกครั้งหลังยืนยันหรือปฏิเสธในหน้ารายละเอียด ไม่มีการ poll

## 2. บริบททางธุรกิจ

การขายปิดใน Zoho แล้วไหลเข้า license master ซึ่งจะดูแลใบแจ้งหนี้ การลดและการยกเลิกด้วย Backstage มีหน้าที่บังคับใช้เท่านั้น หลักการออกแบบของคิว (จาก `../carmen-backstage/docs/superpowers/specs/2026-10-29-license-intake-customer-design.md`):

| หลักการ | ปรากฏอย่างไร |
|---|---|
| ใบขายต้องไม่ไปลง BU ผิดโดยไม่มีใครเห็น | ไม่มีการผูกอัตโนมัติ intake **ทุกใบ**ผ่านคิว แม้ AR นั้นจะมี BU เพียงแห่งเดียว |
| การ push ซ้ำต้องไม่ทำให้ seat เพิ่มเป็นสองเท่า | `source_sale_id` ไม่ซ้ำ ส่งซ้ำแบบเดิมได้ intake เดิมคืน ส่งซ้ำแบบเปลี่ยนค่าได้ 409 |
| ไลเซนส์ทุกใบต้องสืบย้อนได้ | ทุกแถวที่ถูกสร้างมี `license_intake_id` และ intake บันทึกว่าใครยืนยัน เมื่อไร และมีการแสดงคำเตือนการทับซ้อนหรือไม่ |

## 3. แนวคิดสำคัญ

### 3.1 สถานะ

`pending` → `confirmed` หรือ `pending` → `rejected` ทั้งสองเป็นสถานะสุดท้าย intake ไม่ถูกลบ การตัดสินทุกครั้งเป็นการ update แบบมีเงื่อนไข `status = 'pending'` และ `doc_version` ของผู้เรียก ผู้อนุมัติสองคนที่กดพร้อมกันจึงสำเร็จได้เพียงคนเดียว (`409 LICENSE_INTAKE_NOT_PENDING`)

### 3.2 สิ่งที่ใบขายพกมาได้

seat, code ของ feature group แบบ module (standard), code ของ feature group แบบ interface, โควตา storage (DB และ/หรือไฟล์ หน่วย GB เต็ม), AI credit ต่อเดือน (ต้องมี module ในใบขายเดียวกัน เพราะโควตาอยู่บน subscription ที่ module สร้างขึ้น) และ AI credit แบบ top-up ต้องมีอย่างน้อยหนึ่งอย่าง วันที่เป็นวันตามปฏิทิน และ `end_date` นับรวมวันสุดท้าย

### 3.3 การจับคู่ AR และการผูกกับลูกค้า

เลข AR ถูกทำให้เป็นรูปมาตรฐาน (ตัดช่องว่าง ตัวพิมพ์ใหญ่) AR ที่ไม่รู้จัก**ไม่ใช่** error ตอน push: intake ถูกเก็บโดยไม่มีลูกค้า และคิวแสดง "AR not found" พร้อมทางลัด **Create customer** ตอนยืนยัน ระบบค้นลูกค้าด้วย AR อีกครั้ง ถ้ายังไม่มีจะได้ `LICENSE_INTAKE_CUSTOMER_MISSING` ถ้า BU ที่เลือกยังไม่มีลูกค้า การยืนยันจะผูก BU นั้นกับลูกค้าของ intake ถ้า BU ผูกกับลูกค้ารายอื่นอยู่ การยืนยันจะถูกปฏิเสธ (`LICENSE_INTAKE_BU_CUSTOMER_MISMATCH`) ดู [Customers](/th/backstage/customers)

### 3.4 การทับซ้อนเป็นคำเตือน ไม่ใช่ตัวบล็อก

เมื่อเลือก BU ระบบแสดงไลเซนส์ที่ยังไม่ถูกลบและยังไม่หมดอายุของ BU นั้น และติดธงทุกแถวที่ช่วงเวลาทับกับใบขาย ถ้ายืนยันต่อ seat และ feature จะ**ซ้อนกัน**ในช่วงที่ทับ (เช่น ใบต่ออายุที่ถูก push ก่อนสัญญาเดิมจะหมด) ส่วนตัวเลข storage ไม่ซ้อน แต่จะ**แทนที่**ใบ storage ที่มีผลอยู่ของ BU คำขอยืนยันบันทึก `overlap_warning_shown` ไว้

## 4. สิทธิ์

| ชั้น | กฎ |
|---|---|
| Route `/license-intakes`, `/license-intakes/:id` | `subscription.read` + feature `license_intakes` |
| การ์ดตัดสิน (BU picker, Confirm, Reject) | `<Can permission="subscription.approve">` ถ้าไม่มี หน้ารายละเอียดเป็นแบบอ่านอย่างเดียว |
| API อ่านของเจ้าหน้าที่ (รายการ สรุป รายละเอียด ไลเซนส์ของ BU) | gateway ตรวจ `subscription.read` และ micro-cluster ตรวจเพิ่มว่าสิทธิ์ต้องเป็น**ระดับ backstage ทั้งระบบ** ผู้ถือสิทธิ์ระดับ cluster ได้ `403 LICENSE_INTAKE_SCOPE_DENIED` |
| ยืนยัน ปฏิเสธ | gateway ตรวจ `subscription.approve` และ micro-cluster ตรวจระดับ backstage ทั้งระบบเช่นเดียวกัน |
| การค้นหา BU ใน picker | ต้องมี `cluster.read` ถ้าไม่มีจะเห็นเฉพาะ BU ที่ระบบแนะนำ |
| ทางลัด Create customer | `customer.manage` |
| Push | guard ของเครื่องเท่านั้น: แอป `license-master` ที่ `require_secret`, มี `license-intake.push` ใน allow-list และผูก system user ไว้ ไม่ใช้ session Keycloak |
| Role ที่ seed ไว้ | `subscription.approve`: Backstage Admin (ผ่าน `subscription.*`) และ Support Manager; `subscription.read`: สองบทบาทนั้นบวก Support Staff |

cluster admin (สมาชิกภาพอย่างเดียว) ไม่เห็นคิวนี้

## 5. Edge Cases

| กรณี | พฤติกรรม |
|---|---|
| Confirm/Reject แล้ว network timeout | toast "No response from the server. The action may or may not have gone through; the page has been refreshed." หน้าอ่าน intake ใหม่ ไม่ลองซ้ำเอง |
| โหลดภาพรวมของ BU ไม่สำเร็จ | **Confirm** ถูกปิด เพราะ `overlap_warning_shown` ต้องตรงกับสิ่งที่แสดงจริง |
| ขาย interface โดยไม่มี module ในใบขาย และ BU ไม่มี subscription ครอบวันเริ่มของ interface | `400 LICENSE_INTAKE_NO_MAIN_CONTRACT` ไม่มีการเขียนใด ๆ |
| group code ถูกปิดใช้งานระหว่าง push กับการยืนยัน | `400 LICENSE_INTAKE_GROUP_UNAVAILABLE` ไม่มีการเขียนใด ๆ |
| `?filter=pending` จากแถบ attention ของ Dashboard | เปิดรายการที่สถานะนั้น และล้างคำค้นหาและหน้าที่จำไว้ |
| `license_ai_credit` ไม่ active | แถว AI credit และลิงก์ AIC ที่ออกแล้วถูกซ่อนในหน้ารายละเอียด ข้อมูลยังถูกเก็บและออกไลเซนส์ตามปกติ |

E2E: `../carmen-backstage-e2e/tests/backstage-pages/backstage-pages-smoke.spec.ts` เคส `TC-LIN-010001`–`TC-LIN-010003` (หน้าแสดงผล, ลิงก์ใน sidebar, จำนวน "All" เท่ากับ total ของ API) เป็นแบบอ่านอย่างเดียว ไม่ทดสอบการยืนยันหรือปฏิเสธ

## 6. โมดูลที่เกี่ยวข้อง

- [Customers](/th/backstage/customers) — ทะเบียน AR ที่ intake ใช้จับคู่
- [Licenses](/th/backstage/licenses) — บัญชีที่การยืนยันเขียนลงไป และที่ไลเซนส์ที่ออกแล้วเปิดดูได้
- [Storage Usage](/th/backstage/storage-usage) — ผลของใบ storage ที่มาจาก intake
- [AI Credits](/th/backstage/ai-credits) — โควตารายเดือนและ top-up จาก intake
- [Applications](/th/backstage/applications) — แอปพลิเคชัน `license-master` และ secret ของมัน
- [Dashboard](/th/backstage/dashboard) — ช่อง attention ของ intake ที่รออยู่

## 7. แหล่งข้อมูลอ้างอิง

- `../carmen-backstage/src/pages/LicenseIntakeManagement.tsx`, `LicenseIntakeDetail.tsx`, `src/pages/licenseIntakes/{IntakeSoldCard,IntakeOverlapPanel,RejectIntakeDialog,format}.tsx`, `src/services/licenseIntakeService.ts`, `src/hooks/useLicenseIntakePendingCount.ts`
- `../carmen-turborepo-backend/apps/backend-gateway/src/license-intakes/{license-intakes.controller,license-intakes-staff.controller,license-intake-app.guard,license-intake-staff.dto}.ts`, `src/common/dto/license-intake/license-intake.dto.ts`
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/license-intake/` — service ของ push คิว การตัดสิน และการทับซ้อน
- `../carmen-turborepo-backend/docs/external-api/license-intake.md` — สัญญาที่ส่งให้ทีม license master
- Migration `20261029140000_add_license_intake`, `20261030090000_license_intake_carrier`
- ตรวจซ้ำกับ `carmen-backstage` `d0ee59d1` และ `carmen-turborepo-backend` `0439c1646` (2026-12-02)

## 8. หน้าในโมดูลนี้

- [UI Screens](/th/backstage/license-intakes/ui-screens) — รายการคิว หน้ารายละเอียด การ์ดสิ่งที่ขาย การ์ดตัดสิน แผงการทับซ้อน dialog
- [Lifecycle](/th/backstage/license-intakes/lifecycle) — สัญญาการ push และ idempotency ลำดับและกฎของการยืนยัน การปฏิเสธ
- [Data Model](/th/backstage/license-intakes/data-model) — `tb_license_intake`, คอลัมน์ `license_intake_id` ที่พกไว้ enum และรหัส error
