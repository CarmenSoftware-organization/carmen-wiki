---
title: Business Unit — UI Screens
description: BusinessUnitManagement (list) และ BusinessUnitEdit เจ็ดแท็บ — code สร้างอัตโนมัติ, ปุ่มสุ่มชื่อ schema, attachment policy, แท็บ Licenses สองการ์ด, การ์ด advanced สองใบ และแท็บ Notes สำหรับเจ้าหน้าที่
published: true
date: 2026-12-02T11:19:57.000Z
tags: book/backstage, business-units, ui
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# Business Unit — UI Screens

![Business Unit — UI Screens screen](/screenshots/backstage/business-units/ui-screens.png)

![Business Unit — UI Screens form screen](/screenshots/backstage/business-units/ui-screens-form.png)

## 1. At a Glance

- หน้ารายการ **ดีดเลขหน้าเก่าที่เก็บไว้กลับเข้าช่วง** (PR #298, 2026-09-21): `page_business_units` ใน `localStorage` อาจอยู่นานกว่าชุดผลลัพธ์ที่มันเคยใช้ได้ และการขอหน้าเกินหน้าสุดท้ายคืน `200` โดยไม่มีแถว — ซึ่งเคยแทนที่ทั้งตาราง *รวม pager* ทิ้งผู้ปฏิบัติงานไว้กับรายการ "ว่าง" ทั้งที่แถบ Overview ยังนับแถวอยู่ `outOfRangePage()` (`src/utils/pageRange.ts`) คำนวณหน้าสุดท้ายจาก `paginate.total` แล้วขอหน้านั้นใหม่
- หน้ารายการ: แถบสรุป **Overview** (`BuSummary`, ตอนนี้อ่านจาก endpoint สรุปเฉพาะ `GET /api-system/business-units/summary`), `BrandMark` avatar เล็ก ๆ ข้างชื่อ BU ในคอลัมน์ Name (กลับมาใหม่), คอลัมน์ audit Created/Updated และ row action **สามรายการ** — Edit / View History (`activity_log.read`, ใหม่) / Delete — ทั้งหมด gate ด้วย `<Can>` แบบ cluster-scoped — ไม่มี client-side deletion guard คอลัมน์ CSV ตัด "Max Licensed Users" ออกแล้ว (ฟิลด์เดิมถูกถอดออกจาก schema)
- Route guard reuse key `cluster.read` / `cluster.create` / `cluster.update` **บวก feature flag `business_units`** — ไม่มี key `business_unit.*` (ดู [business-units](/th/backstage/business-units) §4)
- หน้าแก้ไข **เขียนใหม่เป็นครั้งที่สอง** นับตั้งแต่ sync ก่อนหน้า — จากหน้าเอกสารเดียวแบบ scroll ต่อเนื่อง ให้กลายเป็น **เอกสารแบบหลายแท็บ (เจ็ดแท็บตั้งแต่ 2026-10)**: General (Details รวม Code แบบอ่านอย่างเดียว + Max users แบบอ่านอย่างเดียว, Calculation Settings — `calculation_method` เพิ่มค่า `average_per_location`, Branding) → Location (Hotel/Company/Tax) → Formats (Date & time, Number Formats — ฟิลด์ **Per Page** ถูกถอดออกพร้อมคอลัมน์ `perpage_format`) → Technical (Configuration, **Attachment policy** (ใหม่ 2026-10: ชนิดไฟล์และขนาดสูงสุดของไฟล์แนบคอมเมนต์ เก็บเป็นแถว `attachment.*` ใน `config[]`), Database Connection ใหม่ทั้งหมด, การ์ด advanced **สองใบ** — Tenant Migrations และ Tenant Seed; การ์ด **Interface Entitlement** ถูกลบใน PR #286 (2026-09-08) เพราะ interface entitlement กลายเป็น licence ที่ขายจากโมดูล [Licenses](/th/backstage/licenses) §3.6) → Users (เฉพาะ BU ที่มีอยู่แล้ว) → Licenses (เฉพาะ BU ที่มีอยู่แล้ว, **แท็บใหม่**) → **Notes** (ใหม่ 2026-10-26: timeline บันทึกและไฟล์สำหรับเจ้าหน้าที่ ไม่แสดงให้ tenant เห็น เฉพาะ BU ที่มีอยู่แล้วและมี `bu_note.view`) — ยังไม่มี toggle read/edit; boolean `canEdit` ตัวเดียว gate ทุกอย่าง
- **`code` ไม่ให้ผู้ใช้กรอกอีกต่อไป** — backend สุ่มให้ตอนสร้าง ฟอร์มสร้างไม่มีช่อง code เลย หน้าแก้ไขแสดงแบบอ่านอย่างเดียว
- **Database Connection ถูกสร้างใหม่ทั้งหมด** — ไม่มี field host/port/database/user/password/ssl อีกต่อไป (และไม่มีปุ่ม Reveal password ด้วย) แทนที่ด้วย dropdown เลือก Database Pool (gate ด้วย `database_pool.read`) + ช่อง Schema พร้อม**ปุ่ม "Generate schema" สุ่มชื่อ** (`bu_` + ตัวอักษร/ตัวเลขสุ่ม 16 ตัว) เปลี่ยนค่า pool/schema จากค่าที่เคย save ไว้ต้องผ่าน confirm dialog ก่อน
- **แท็บ Licenses** แยกออกจาก Users — ตั้งแต่ PRs #287–#289 (2026-09-09) มี**สองการ์ด**และ badge ของแท็บนับทั้งสอง ledger: การ์ด 1 `BusinessUnitLicensesCard` (สรุปที่นั่งแบบอ่านอย่างเดียว + subscription ทุกใบของ BU นี้บน `LicenseTimeline` ร่วมกัน, ปุ่ม Manage licences และ **New subscription** ที่ gate ด้วย `subscription.manage`) และการ์ด 2 `BusinessUnitInterfaceLicensesCard` (interface licence `INF` ของ BU, badge ทุกตัวมาจาก `in_force` ของ backend — แถวที่ยังอยู่ในช่วงวันที่แต่สัญญาหลักหมดอายุแสดง **Capped by contract**, ปุ่ม **Add interface license** gate ด้วย `subscription.manage` เดียวกัน)
- **Gating ของการ์ด advanced เปลี่ยนในรอบ 2026-10:** Tenant Migrations / Tenant Seed render เมื่อมี `tenant_migration.read` / `tenant_seed.read` เท่านั้น และ action ที่เปลี่ยนข้อมูลต้องมี `.apply` (ไม่ใช่ `isSuperAdmin` อีกต่อไป)
- **Tenant Migrations card** ตั้งแต่ PR #297 (2026-09-16) เก็บ error ของการตรวจสอบสถานะไว้บนการ์ด (`role="alert"`) และมีปุ่ม **Resolve** ที่เปิด `TenantMigrationResolveDialog` ตัวเดียวกับหน้าจอ fleet [Tenant Migrations](/th/backstage/tenant-migrations) §3.2a
- หัวคอลัมน์ Key/Label/Type ของ Configuration section และ Name/Email/Username/BU Role/BU Status ของการ์ด Users เรียงใน memory ได้ผ่าน `SortableTableHead` ตั้งแต่ PR #292 (2026-09-09)
- แท็บ Users: badge "Shared" รายแถวถูกถอดออกใน 2026-10 แล้ว `frees_seat` ขับเคลื่อน hint ผลต่อที่นั่งใน dialog แก้ไข/ลบแทน; ตัวเลขที่นั่ง cluster ที่ขาด cap ถือเป็น 0
- Max users บนแท็บ General ไม่ใช่ integer ที่พิมพ์ได้อีกต่อไป — เป็นผลรวมที่นั่ง active จาก `tb_business_unit_license` แบบอ่านอย่างเดียว
- **ยังใช้งานได้จริงหลังการเขียนใหม่ทั้งสองรอบ**: แต่ละ field ยัง commit ตอน blur/Enter และ revert ตอน `Escape` ผ่าน `InlineField`; แถบล่าง sticky ยังมี `Ctrl/⌘+S` (save, เช็ก `canEdit` ซ้ำเอง) และ `Escape` (cancel — ทำงานเฉพาะ BU ที่มีอยู่แล้วและมีการเปลี่ยนแปลงค้างอยู่ ไม่ทำอะไรตอนสร้างใหม่)
- **หน้ารายการ (ใหม่ 2026-11):** ลบหลายแถวพร้อมกัน (checkbox + `BulkSelectionBar` + `BulkDeleteDialog`, ต้องมี `cluster.delete`; แถวที่ลบแล้วถูกข้ามพร้อมเหตุผล) คอลัมน์ **Alias** และ avatar ใช้ alias เป็นตัวอักษรเมื่อมี แบนเนอร์ alias ที่ต้องแก้ (`GET /api-system/business-units/alias-conflicts`) พร้อมปุ่ม **View list** ที่ตั้ง `?alias=conflicts` และแสดงคอลัมน์ "Needs fixing because"
- **แท็บ General (ใหม่ 2026-11):** Alias ไม่บังคับ 1–3 ตัวอักษร ห้ามซ้ำใน cluster (`aliasTakenError`); ช่อง Cluster เป็น `ClusterPicker` ค้นหาฝั่ง server; Calculation Settings เป็นแถว `InlineField` แบบเดียวกับการ์ด Details (ป้ายซ้าย ค่าขวา คลิกเพื่อเลือก) แท็บ General จึงอ่านเป็นแผ่นสเปกเดียว; การ์ด **Customer** (`BusinessUnitCustomerCard`) สำหรับผูก BU กับลูกค้า (`customer.read` เพื่อเลือก, `customer.manage` เพื่อ Assign/Change/Remove; บันทึกด้วยปุ่มของการ์ดเอง ไม่ผ่าน Save ของ BU) แสดงเฉพาะ session ที่มีสิทธิ์ระดับ backstage ทั้งระบบ; Branding: ช่องโลโก้สัดส่วน **4:1** (ย่อกว้างไม่เกิน 500 px ก่อนอัปโหลด), avatar ตัดเป็นวงกลมไม่เกิน 250 px และ gateway ย่อซ้ำฝั่ง server (`resizeBrandingImage`)
- **แท็บ Licenses (ใหม่ 2026-11):** `LicenseSummaryStrip` สามช่อง (ที่นั่ง, interface, storage) กดแล้วเลื่อนไปการ์ด; แถว subscription แสดง **License Modules** แทนจำนวน feature; การ์ด **Storage quota** (`BuStorageQuotaCard` ไฟล์อยู่ใต้ `clusterAdmin/businessUnitForm/` แต่ mount เฉพาะหน้านี้ ฟอร์ม BU ของ cluster admin ไม่มีการ์ดนี้, ต้องมี `storage_quota.read` ระดับ backstage ทั้งระบบ) โควตามาจากใบ storage licence ไม่ได้แก้ที่การ์ด แถบ database ซ่อนเมื่อ `license_storage_quota` ไม่ active, `storage_quota.manage` ให้ Measure now, สวิตช์ exempt และ **Reclaim space** (ยืนยันก่อน, แสดงสถานะงานและขนาดก่อน/หลัง แล้ววัดใหม่); การ์ด AI credit เฉพาะเมื่อ `license_ai_credit` active

## 2. References

- ../carmen-backstage/src/pages/BusinessUnitManagement.tsx, businessUnitManagement/BuSummary.tsx
- ../carmen-backstage/src/pages/BusinessUnitEdit.tsx, businessUnitEdit/{BusinessUnitDocument,BusinessUnitTabs,HeroName,BusinessUnitLicensesCard,BusinessUnitInterfaceLicensesCard,LicenseTimeline,useBusinessUnitSubscriptions,types}.ts(x), sections/{CalculationSettingsSection,DatabaseConnectionSection,ConfigurationSection,NumberFormatsSection}.tsx
- ../carmen-backstage/src/pages/businessUnitEdit/sections/AttachmentPolicySection.tsx, src/components/notes/*, src/services/businessUnitNoteService.ts — attachment policy และแท็บ Notes
- ../carmen-backstage/src/utils/{databasePool,buLicense,pageRange}.ts — ตัวสุ่มชื่อ schema, การคำนวณ ledger ที่นั่ง, `outOfRangePage()` (PR #298)
- ../carmen-backstage/src/components/{TenantMigrationCard,TenantSeedCard,TenantMigrationResolveDialog,SortableTableHead,BrandingImageUpload}.tsx — `InterfaceEntitlementCard.tsx` ถูกลบใน PR #286
- ../carmen-backstage/src/components/bulkDelete/*, src/pages/businessUnitManagement/{AliasConflictBanner,aliasConflicts}.ts(x), src/pages/businessUnitEdit/{BusinessUnitCustomerCard,LicenseSummaryStrip,SubscriptionRows}.tsx, src/pages/clusterAdmin/businessUnitForm/BuStorageQuotaCard.tsx — ส่วนที่เพิ่มรอบ 2026-11 (ตรวจซ้ำกับ `d0ee59d1`, 2026-12-02)

## 3. TODO

- [ ] เขียนเนื้อหาฉบับเต็มตาม en/backstage/business-units/ui-screens (เลย์เอาต์เปลี่ยนเป็นเจ็ดแท็บแล้ว — เอกสารเดียวที่เคยบันทึกไว้เป็นประวัติศาสตร์ไปแล้ว)
- [ ] Screenshot แต่ละแท็บ (เลย์เอาต์ใหม่ทั้งหมด — capture เดิมถ้ามีจะ stale)
