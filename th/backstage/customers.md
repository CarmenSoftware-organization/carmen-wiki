---
title: ลูกค้า AR (Customers)
description: ลูกค้า AR ของฝ่ายบัญชี (tb_customer) และ business unit ที่เรียกเก็บเงินจากลูกค้าแต่ละราย — ทะเบียนเลข AR, การผูก/เลิกผูก BU, สรุปไลเซนส์แบบอ่านอย่างเดียว และเป็นปลายทางที่คิว license intake ใช้จับคู่เลข AR
published: true
date: 2026-12-02T12:03:41.000Z
tags: book/backstage, customers
editor: markdown
dateCreated: 2026-12-02T12:03:41.000Z
---

# Customers (ลูกค้า AR)

**ลูกค้า (customer)** คือสำเนาอ้างอิงของโปรไฟล์ AR (ลูกหนี้) ของฝ่ายบัญชี: บริษัทที่จ่ายเงินให้ business unit หนึ่งแห่งหรือมากกว่า Backstage ไม่เก็บยอดค้างและไม่ลงบัญชีใด ๆ ระบบบัญชีของ Carmen ยังเป็นแหล่งข้อมูลจริง ทะเบียนนี้มีไว้เพื่อให้ business unit รู้ว่าใครเป็นผู้จ่าย และเพื่อให้ใบขายที่ license master ส่งเข้ามา (ระบุด้วยเลข AR) จับคู่กับ business unit ที่ถูกต้องได้ในคิว [License Intakes](/th/backstage/license-intakes)

> **At a Glance**
> **หน้าจอ:** `CustomerManagement` (`/customers`) · `CustomerEdit` (`/customers/new`, `/customers/:id/edit`) &nbsp;·&nbsp; **Nav:** กลุ่ม Organization, `permission: 'customer.read'`, `feature: 'customers'` &nbsp;·&nbsp; **คีย์:** `customer.read` (ดูรายการ/รายละเอียด), `customer.manage` (สร้าง แก้ ลบ ผูก/เลิกผูก) &nbsp;·&nbsp; **API:** `api-system/backstage/customers` &nbsp;·&nbsp; **ตาราง:** `tb_customer` + `tb_business_unit.customer_id`

## 1. ภาพรวม

โมดูลนี้มีสองหน้าจอ:

- **`/customers` → `CustomerManagement`** — รายการแบบแบ่งหน้าฝั่ง server พร้อมแถบสรุป (All / Active / Inactive แต่ละช่องกดเป็นตัวกรองได้) ค้นหาด้วยเลข AR ชื่อบริษัท หรือเลขผู้เสียภาษี ส่งออก CSV และเมนูของแถว (Edit, Delete) ที่แสดงเฉพาะผู้ถือ `customer.manage`
- **`/customers/new` และ `/customers/:id/edit` → `CustomerEdit`** — ฟอร์มลูกค้า (เลข AR ชื่อบริษัท เลขผู้เสียภาษี สถานะ ที่อยู่ออกบิล หมายเหตุ) ตามด้วยการ์ดสองใบ: **Business units** (ผูกและเลิกผูก) และ **Licenses** (สรุปที่นั่ง subscription และ interface licence ของ BU ที่ผูกอยู่ แบบอ่านอย่างเดียว)

business unit หนึ่งแห่งผูกกับลูกค้าได้**ไม่เกินหนึ่งราย** ส่วนลูกค้าหนึ่งรายมีได้หลาย business unit (เช่น AR เดียวครอบทั้งฐานข้อมูลเจ้าของและฐานข้อมูลธุรกรรม) การผูกเก็บไว้ที่ business unit (`tb_business_unit.customer_id`) และตั้งได้จากทั้งสองฝั่ง: จากการ์ด Business units ของโมดูลนี้ หรือจากการ์ดลูกค้าในหน้า BU Edit (ดู [Business Units](/th/backstage/business-units))

รายละเอียด: [UI Screens](/th/backstage/customers/ui-screens) และ [Data Model](/th/backstage/customers/data-model)

## 2. บริบททางธุรกิจ

งานไลเซนส์และใบแจ้งหนี้กำลังย้ายออกจาก Zoho CRM ไปยังระบบ **license master** แยกต่างหาก ระบบนั้นใช้เลข AR ไม่ใช่รหัส BU Backstage เป็นฝั่งบังคับใช้ จึงต้องแปลงใบขายให้เป็นไลเซนส์บน business unit ที่ถูกต้อง ทะเบียนลูกค้าคือสะพานเชื่อม เมื่อใบขายเข้ามา ระบบค้นเลข AR ที่นี่ แล้วคิว intake จะแนะนำ business unit ที่ผูกกับลูกค้ารายนั้น ถ้าไม่พบ AR คิวจะแสดง "AR not found" พร้อมทางลัด **Create customer** ที่เปิด `/customers/new?ar_number=<AR>` โดยกรอกเลข AR ไว้ให้แล้ว

สถานะลูกค้า (`active` / `inactive`) บันทึกว่าลูกค้ายกเลิกแล้วหรือไม่ตามข้อมูลฝ่ายบัญชี Backstage ไม่ได้ทำอะไรกับค่านี้: ลูกค้าที่ inactive ยังคงการผูกและไลเซนส์ไว้ตามเดิม

## 3. แนวคิดสำคัญ

### 3.1 เลข AR

`ar_number` ถูกตัดช่องว่างและแปลงเป็นตัวพิมพ์ใหญ่ทุกครั้งที่เขียน ยาวไม่เกิน 30 ตัว และไม่ซ้ำ**เฉพาะในแถวที่ยังไม่ถูกลบ** ความไม่ซ้ำนี้เป็น partial unique index ใน SQL (`customer_ar_number_live_u`) เลข AR ของลูกค้าที่ถูกลบแล้วจึงนำกลับมาใช้ได้ service ตรวจก่อนเขียนเพื่อให้ผู้เรียกได้ `409 BACKSTAGE_CUSTOMER_AR_NUMBER_EXISTS` ที่อ่านเข้าใจได้

### 3.2 กฎการผูก

| กรณี | ผลลัพธ์ |
|---|---|
| ผูก BU ที่ผูกกับลูกค้ารายนี้อยู่แล้ว | ไม่ทำอะไร สำเร็จ |
| ผูก BU ที่ผูกกับลูกค้า**ที่ยังไม่ถูกลบ**รายอื่น | `409 BACKSTAGE_CUSTOMER_BU_LINKED_ELSEWHERE` ต้องเลิกผูกที่ลูกค้ารายนั้นก่อน |
| ผูก BU ที่ลูกค้าเดิมถูกลบไปแล้ว | ทำได้ ลูกค้าที่ถูกลบนับเป็นไม่มีการผูก |
| ผูกหรือเลิกผูก BU ใน cluster ที่ผู้เรียกจัดการไม่ได้ | ถูกปฏิเสธ (`CLUSTER_USER_NOT_CLUSTER_ADMIN`) การตรวจคือ `cluster.update` ผ่าน Backstage role ของผู้เรียกสำหรับ cluster ของ BU นั้น |
| ลบลูกค้าที่ยังมี BU ผูกอยู่ | `409 BACKSTAGE_CUSTOMER_IN_USE` toast ในหน้ารายการบอกจำนวน BU |
| เลิกผูก | ตั้ง `customer_id` ของ BU เป็น `NULL` ไม่เปลี่ยนส่วนอื่นของ BU |

### 3.3 Optimistic locking

การแก้ไขส่ง `doc_version` ไปด้วย และ `WHERE` ของการเขียนมีค่านี้ เวอร์ชันที่เก่าจึงได้ `409` ซึ่ง SPA แสดงเป็น version conflict การผูกและเลิกผูกเพิ่ม `doc_version` ของ **business unit** ไม่ใช่ของลูกค้า

## 4. สิทธิ์

| ชั้น | กฎ |
|---|---|
| Route `/customers`, `/customers/:id/edit` | `customer.read` + feature `customers` |
| Route `/customers/new` | `customer.manage` + feature `customers` |
| Gateway ทุก route | `KeycloakGuard`, `AppIdGuard('backstage-customer.*')`, `BackstagePermissionGuard` และ `BackstageWidePermissionGuard`: สิทธิ์ระดับ **cluster** ไม่นับ |
| การ์ด Licenses | แสดงเฉพาะเมื่อมี `subscription.read` ถ้าไม่มี การ์ดจะไม่ปรากฏเลย ไม่ใช่การ์ดว่าง |
| Role ที่ seed ไว้ | Backstage Admin `customer.*`; Support Manager `customer.read` + `customer.manage`; Support Staff `customer.read`; Security Officer ไม่มี |

**พฤติกรรมที่สังเกตได้สำหรับ QA:** route `/customers` และแถวเมนูไม่มี `widePermission` แต่ API ทุกตัวมี session ที่มี `customer.read` เฉพาะแบบผูก cluster จะเห็นแถวเมนูและเปิดหน้าได้ จากนั้นทุก request จะตอบ 403

## 5. Edge Cases

| กรณี | พฤติกรรม |
|---|---|
| server สร้างค่าสรุปไม่สำเร็จ | รายการยังโหลดได้ แถบสรุปถูกซ่อน (ไม่มี `summary` ใน response) |
| เรียงตามคอลัมน์ **Business units** | ทำไม่ได้: `bu_count` คำนวณต่อหน้าด้วย `groupBy` ไม่ใช่คอลัมน์ |
| sort key นอกเหนือ `ar_number`, `company_name`, `tax_no`, `status`, `created_at`, `updated_at` | ถูกทิ้งฝั่ง server ลำดับเริ่มต้นคือ `updated_at desc` |
| ลบลูกค้าที่มี BU ผูกอยู่ | toast "still linked to N business unit(s); unlink them first" แล้วรายการรีเฟรช |
| แก้ `ar_number` เป็นเลขที่ลูกค้ารายอื่นใช้อยู่ | `409 BACKSTAGE_CUSTOMER_AR_NUMBER_EXISTS` แสดงข้อความในช่อง "A customer with this AR number already exists" |

E2E: `../carmen-backstage-e2e/tests/backstage-pages/backstage-pages-smoke.spec.ts` เคส `TC-CUS-010001`–`TC-CUS-010003` (หน้าแสดงผล, ลิงก์ใน sidebar, จำนวน "All" และเลข AR แถวแรกตรงกับ `GET /api-system/backstage/customers`) เป็นแบบอ่านอย่างเดียว ไม่ทดสอบการเขียน

## 6. โมดูลที่เกี่ยวข้อง

- [License Intakes](/th/backstage/license-intakes) — จับคู่เลข AR ของใบขายกับทะเบียนนี้ และผูก BU ที่เลือกเข้ากับลูกค้าตอนยืนยัน
- [Business Units](/th/backstage/business-units) — เจ้าของ `tb_business_unit.customer_id` และการ์ดลูกค้าฝั่ง BU
- [Licenses](/th/backstage/licenses) — เจ้าของบัญชี seat, subscription และ interface ที่การ์ด Licenses อ่าน
- [Backstage Roles](/th/backstage/rbac) — คีย์ `customer.*` และการให้สิทธิ์ที่ seed ไว้

## 7. แหล่งข้อมูลอ้างอิง

- `../carmen-backstage/src/pages/CustomerManagement.tsx`, `CustomerEdit.tsx`, `src/pages/customerEdit/{CustomerBusinessUnitsCard,CustomerLicensesCard,customerErrors}.tsx`, `src/services/customerService.ts`, `src/components/CustomerPicker.tsx`
- `../carmen-backstage/src/App.tsx` (route `/customers*` สามตัว), `src/components/nav/backstageNav.ts` (แถว Customers)
- `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/backstage_customers/backstage_customers.controller.ts` — guard และคีย์ต่อ route
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/customer/customer.service.ts` — การตรวจข้อมูล การผูก และกฎการลบ
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/migrations/20261029120000_add_customer`
- `../carmen-backstage/docs/superpowers/specs/2026-10-29-license-intake-customer-design.md` — design ที่ทั้งโมดูลนี้และ License Intakes มาจาก
- `../carmen-turborepo-backend-bruno/collections/carmen-inventory/backstage/customers/` — ตัวอย่าง request
- ตรวจซ้ำกับ `carmen-backstage` `d0ee59d1` และ `carmen-turborepo-backend` `0439c1646` (2026-12-02)

## 8. หน้าในโมดูลนี้

- [UI Screens](/th/backstage/customers/ui-screens) — รายการ แถบสรุป ฟิลด์ในฟอร์ม การ์ด Business units และ Licenses และสถานะรายการที่จำไว้
- [Data Model](/th/backstage/customers/data-model) — `tb_customer`, foreign key ของ BU, enum, รูปแบบ API และรหัส error
