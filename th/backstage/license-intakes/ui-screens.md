---
title: License Intakes — หน้าจอ UI (UI Screens)
description: คิว intake (แถบสถานะที่เริ่มต้นที่ Pending ค้นหา CSV) และหน้ารายละเอียด intake (การ์ดสิ่งที่ขาย BU picker พร้อม BU ที่แนะนำ แผงการทับซ้อน dialog Confirm และ Reject บันทึกการตัดสินและไลเซนส์ที่ออก)
published: true
date: 2026-12-02T12:08:02.000Z
tags: book/backstage, license-intakes, ui-screens
editor: markdown
dateCreated: 2026-12-02T12:08:02.000Z
---

# License Intakes — UI Screens

> **At a Glance**
> **หน้าจอ:** `LicenseIntakeManagement` (`/license-intakes`) · `LicenseIntakeDetail` (`/license-intakes/:id`) &nbsp;·&nbsp; **ตัวกรองเริ่มต้น:** Pending &nbsp;·&nbsp; **Dialog:** Confirm · Reject (เหตุผล 1–500 ตัว) &nbsp;·&nbsp; **สิทธิ์:** `subscription.read` ดู, `subscription.approve` ตัดสิน &nbsp;·&nbsp; **สถานะที่จำไว้:** 5 คีย์ของหน้ารายการ

## 1. ภาพรวม

หน้ารายการคิวและหน้ารายละเอียด หน้ารายการไม่เปลี่ยนข้อมูลใด ๆ การตัดสินทั้งหมดเกิดในหน้ารายละเอียด ไม่มีหน้าสร้างหรือแก้ไข intake เข้ามาได้ทางการ push ของเครื่องเท่านั้น

## 2. `LicenseIntakeManagement` — คิว (`/license-intakes`)

### 2.1 โครงหน้า

หัวหน้า "License Intakes" / "Licence sales pushed by the license master, waiting to be bound to a business unit" แถบสรุป แล้วตามด้วยการ์ดค้นหาและตาราง

### 2.2 แถบสรุป

สี่ช่องจาก `GET …/license-intakes/summary` (นับทั้งคิว ไม่ขึ้นกับตัวกรอง): **Pending**, **Confirmed**, **Rejected**, **All** การกดช่องกรองรายการตามสถานะ การเข้าครั้งแรกหรือเมื่อไม่มีตัวกรองที่จำไว้จะแสดง **Pending** การส่งต่อ `?filter=<status>` (จากแถบ attention ของ Dashboard) มีผลเหนือตัวกรองที่จำไว้ และล้างคำค้นหาและหน้าที่จำไว้

### 2.3 ปุ่มบนหัวหน้าและการค้นหา

**Export CSV** ส่งออกหน้าที่โหลดอยู่: Sale ID, AR number, Customer, Status, Seats, Modules, Interfaces, Period (start), Period (end), Received การค้นหา: "Search by sale id or AR number..." server ไม่รับคีย์ filter, sort หรือ search ที่เป็นฟิลด์ของลูกค้า (`BACKSTAGE_CUSTOMER_QUERY_KEY_DENIED`)

### 2.4 คอลัมน์

| คอลัมน์ | หมายเหตุ |
|---|---|
| Status | Pending (warning) / Confirmed (success) / Rejected (secondary) |
| Sale ID | ลิงก์ไป `/license-intakes/:id` |
| AR number | monospace |
| Customer | ชื่อลูกค้า หรือ badge **AR not found** เรียงไม่ได้ |
| Seats | ตัวเลขหรือ `-` |
| Modules, Interfaces | ชื่อกลุ่ม code ที่กลุ่มไม่มีอยู่แล้วแสดงเป็น "missing" |
| Period | วันเริ่ม – วันสิ้นสุด |
| Received | `created_at` |

## 3. `LicenseIntakeDetail` (`/license-intakes/:id`)

หัวหน้าแสดง sale id พร้อม "AR number {{ar}}" และ badge สถานะ id ที่ไม่รู้จักจะแสดง "License intake not found" พร้อม **Back to license intakes**

### 3.1 การ์ดสิ่งที่ขาย — "Sold by the license master"

| แถว | เนื้อหา |
|---|---|
| Sale ID | `source_sale_id` |
| Customer | ชื่อลูกค้า หรือ **AR not found** พร้อม **Create customer** (`customer.manage`) ที่เปิด `/customers/new?ar_number=<AR>` |
| Seats, Modules, Interfaces | ตามที่ push มา |
| Storage | `DB <size> / File <size>`, "Default (<size>)" สำหรับตัวเลขที่ใช้ค่าเริ่มต้นของ config `storage_quota` หรือ "Not included" ระหว่างที่ `license_storage_quota` ไม่ active จะแสดงเฉพาะตัวเลขไฟล์ ใบขายที่มีแต่ DB จึงอ่านว่า "Not included" |
| AI credit | "N / month", "Top-up N" หรือ "Not included" — แสดงแถวนี้เฉพาะเมื่อ `license_ai_credit` เป็น `active` |
| Period, Note, Received | |

### 3.2 การ์ดตัดสิน (เฉพาะ pending, `subscription.approve`)

"Pick the business unit this sale belongs to, review its existing licences, then confirm or reject."

- **Business unit** — `BusinessUnitPicker` ที่วาง `suggested_business_units` ของ intake (BU ที่ยังไม่ถูกลบของลูกค้าที่จับคู่ได้) ไว้ก่อน การค้นหา BU ต้องมี `cluster.read` ถ้าไม่มีจะเห็นเฉพาะที่แนะนำ ถ้าไม่มี BU แนะนำจะแสดง "No business unit is linked to this customer yet."
- **แผงการทับซ้อน** — โหลด `GET …/:id/business-units/:buId/licenses` ของ BU ที่เลือก: ส่วน **Seat licences**, **Subscriptions**, **Interface licences** แต่ละแถวติดธง **Overlaps** เมื่อช่วงเวลาทับกับใบขาย ถ้ามีการทับ: "Some existing licences overlap this sale period. If you confirm, the licences will stack during the overlap." ใบขายที่มี storage จะแสดง "Will replace STQ-… (DB … / File …)"
- **Confirm** กดได้เมื่อเลือก BU แล้ว โหลดภาพรวมของ BU สำเร็จโดยไม่มี error และรู้ `doc_version` ของ intake
- **Reject** เปิด dialog ปฏิเสธ

### 3.3 การ์ด Confirmed / Rejected

Confirmed: business unit, **Confirmed by**, **Confirmed at**, **Overlap warning shown** (Yes / No / `-` เมื่อเป็น null) และ **Licences issued** — ลิงก์ไปหน้าแก้ไขของ subscription, seat, interface และ storage licence ที่ออกแต่ละใบ บวกใบ top-up AIC (ลิงก์ไปมุมมอง AI credit ของ BU เฉพาะเมื่อ `license_ai_credit` active) Rejected: **Reason**, **Rejected by**, **Rejected at**

## 4. Dialog

| Dialog | ข้อความ | Request |
|---|---|---|
| Confirm this license intake | "This will issue the sold licences to {{name}} ({{code}}). This cannot be undone." บวก "Existing licences overlap this period, so they will stack during the overlap." เมื่อมีธง | `POST …/:id/confirm` `{ business_unit_id, doc_version, overlap_warning_shown }` |
| Reject this license intake | "The sale will be marked as rejected and no licence will be created. This cannot be undone." ต้องกรอกเหตุผล ไม่เกิน 500 ตัว | `POST …/:id/reject` `{ reason, doc_version }` |

หลังทำอย่างใดอย่างหนึ่ง หน้าจะอ่าน intake ใหม่และยิง event `license-intakes:changed` ซึ่งรีเฟรชป้ายใน nav error แสดงข้อความจาก catalog ของ backend (`NOT_PENDING`, `BU_NOT_FOUND`, `CUSTOMER_MISSING`, `BU_CUSTOMER_MISMATCH`, `GROUP_UNAVAILABLE`, `NO_MAIN_CONTRACT`, `SCOPE_DENIED`) ส่วน version conflict แสดง toast conflict ที่ใช้ร่วมกัน

## 5. สถานะ UI ที่จำไว้

| คีย์ | ชนิดที่เก็บ | เก็บอะไร |
|---|---|---|
| `search_license_intakes` | string | คำค้นหา |
| `status_license_intakes` | `pending` / `confirmed` / `rejected` / `all` | ตัวกรองจากแถบ (ค่าเริ่มต้น `pending`) |
| `page_license_intakes` | number | หน้า |
| `perpage_license_intakes` | number | จำนวนแถวต่อหน้า |
| `sort_license_intakes` | `field:dir` | การเรียง ค่าเริ่มต้น `created_at:desc` |

หน้ารายละเอียดไม่จำค่าใด ๆ

## 6. ภาพหน้าจอ

ถ่ายใหม่ในรอบถ่ายภาพหน้าจอของ Backstage

## 7. แหล่งข้อมูลอ้างอิง

- `../carmen-backstage/src/pages/LicenseIntakeManagement.tsx`, `LicenseIntakeDetail.tsx`
- `../carmen-backstage/src/pages/licenseIntakes/IntakeSoldCard.tsx`, `IntakeOverlapPanel.tsx`, `RejectIntakeDialog.tsx`, `format.ts`
- `../carmen-backstage/src/hooks/useLicenseIntakePendingCount.ts`, `src/services/licenseIntakeService.ts`
- `../carmen-backstage/src/i18n/en.ts` — `pages.licenseIntakes.*`
- [License Intakes](/th/backstage/license-intakes), [Lifecycle](/th/backstage/license-intakes/lifecycle), [Data Model](/th/backstage/license-intakes/data-model)
