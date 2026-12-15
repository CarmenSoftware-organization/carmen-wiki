---
title: Carmen BLUE Backstage
description: ภาพรวมผลิตภัณฑ์ Carmen BLUE Backstage admin — จุดเริ่มต้นของ book จัดตามแถว Dashboard บวกแปดกลุ่ม groupKey ของ sidebar (รวมเก้าส่วน) บวก persona cluster-admin แยกต่างหาก
published: true
date: 2026-12-15T12:00:00.000Z
tags: book/backstage, home
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# Carmen BLUE Backstage

คู่มืออ้างอิงสำหรับนักพัฒนาและ QA engineer ที่ทำงานกับ Carmen BLUE Backstage admin — tenancy (cluster, business unit และลูกค้า), การจัดการไลเซนส์และโควตาพื้นที่จัดเก็บ, identity และการเข้าถึง, การส่งมอบเนื้อหา, การวิเคราะห์, การจัดตารางเวลา, การตั้งค่าระดับแพลตฟอร์ม และฐานข้อมูลที่ใช้ร่วมกัน

รายการโมดูลด้านล่างเรียงจากบนลงล่างตามลำดับเดียวกับ sidebar ที่ผู้อ่านเพิ่งมาจาก: แถว Dashboard ที่ไม่อยู่ในกลุ่มใดก่อน ตามด้วยแปดกลุ่ม `groupKey` ที่ตัว SPA ใช้สร้าง navigation ของตัวเอง (`../carmen-backstage/src/components/nav/backstageNav.ts`) — รวมเป็นเก้าส่วน — ตามด้วยส่วนสุดท้ายสำหรับคอนโซล cluster-admin — persona แยกต่างหากที่มี nav file เป็นของตัวเอง ไม่ใช่กลุ่มเมนูที่สิบ

**โครงสร้างซอร์ส (ตั้งแต่ 2026-12-04):** Backstage เป็น host ขนาดเล็กกับ plugin 15 ตัว (13 ตัวจนถึง 2026-12-09 ซึ่ง Dashboard Templates และ Storage Usage แยกเป็น plugin ของตัวเอง) แต่ละตัวอยู่ใน repo `carmen-backstage-plugin-*` ของตัวเอง route, permission key และ API path ของแต่ละโมดูลไม่เปลี่ยน แต่ซอร์สของหน้าจอย้ายไปอยู่ใน repo ของ plugin; [Plugin Architecture](/th/backstage/plugins/architecture) §2 จับคู่ทุกโมดูลในวิกินี้กับ plugin ของมัน

## 1. Dashboard

แถวบนสุดของ sidebar เอง — ไม่อยู่ในกลุ่มใด อยู่เหนือทุกกลุ่ม `groupKey` และเข้าถึงได้โดย session ที่ authenticated ทุก session ไม่ว่าจะมีสิทธิ์อะไร

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Dashboard](/th/backstage/dashboard) | home hub สำหรับผู้ใช้ที่ signed-in — activity stream รวมทั่ว 6 โดเมน บวกแถบสรุปจำนวน active/total ต่อโดเมนแบบ sticky |

## 2. Organization

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Clusters](/th/backstage/clusters) | กลุ่ม tenant ระดับบนสุดที่เป็นเจ้าของ business unit และผู้ใช้ตามไลเซนส์ อ้างอิงจาก license ledger แบบมีวันหมดอายุ |
| [Business Units](/th/backstage/business-units) | เอนทิตีต่อสาขา/โรงแรม — ฟอร์มหกแท็บครอบคลุมข้อมูลระบุตัวตน รูปแบบ การผูก database pool และผู้ใช้/license ที่ผูกกับ BU |
| [Tenant Migrations](/th/backstage/tenant-migrations) | หน้าจอระดับ fleet ที่ตรวจสอบและ apply schema migration ของฐานข้อมูล tenant ที่ค้างอยู่ทั่วทุก business unit |
| [Tenant Seeds](/th/backstage/tenant-seed) | หน้าจอระดับ fleet ที่หาฐานข้อมูลของ business unit ที่ขาดข้อมูล seed พื้นฐาน แล้วเติมส่วนที่ขาดโดย stream การรันราย BU |
| [Tenant Imports](/th/backstage/tenant-imports) | wizard ที่นำเข้าข้อมูลหลักจาก `Preconfig.xlsx` เข้าฐานข้อมูล tenant ของหนึ่ง business unit ทีละขั้นตอน |
| [Users](/th/backstage/users) | บัญชีผู้ใช้ระดับแพลตฟอร์ม — identity, avatar และการ assign cluster/BU |
| [Customers](/th/backstage/customers) | ทะเบียนลูกค้าตามเลข AR ที่ business unit และ license intake ผูกอยู่ |

## 3. License Management

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Licenses](/th/backstage/licenses) | License centre — บัญชีโควตา BU ต่อ cluster, บัญชีที่นั่งต่อ BU และสัญญา subscription ที่พก feature-group entitlement |
| [License Catalog](/th/backstage/license-catalog) | แคตตาล็อก feature ที่ขายได้ (Features) และชุดที่จัดไว้ล่วงหน้าที่ขายจากมัน (Bundles) — หน้าจอเดียว สองแท็บ |
| [License Intakes](/th/backstage/license-intakes) | คิวใบขายที่ license master ส่งเข้ามา เจ้าหน้าที่เลือก BU ตรวจการทับซ้อน แล้วยืนยัน (ออกไลเซนส์) หรือปฏิเสธ |
| [Storage Usage](/th/backstage/storage-usage) | การใช้พื้นที่ฐานข้อมูลและไฟล์แนบของทุก BU เทียบกับโควตา — ขั้นการเตือน ช่วงผ่อนผัน การบล็อก และ Measure all |
| [AI Credits](/th/backstage/ai-credits) | AI credit ราย BU (โควตารายเดือนบวก top-up) ไม่มีแถวเมนูของตัวเองและ**ซ่อนไว้โดยค่าเริ่มต้น**หลัง flag `license_ai_credit` แสดงอยู่ใน Licenses, Business Units และ Backstage Config |

## 4. Content

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Report Templates](/th/backstage/report-templates) | แคตตาล็อกเทมเพลตรายงานแบบ XML — editor แบบแท็บ, การผูก data source กับฐานข้อมูล, การกำหนดขอบเขต BU แบบ allow/deny, default form ต่อ report group |
| [Form Groups](/th/backstage/report-form-groups) | การ์ดหนึ่งใบต่อ `report_group` code ที่ตายตัว แต่ละใบแสดง form template พร้อม action ตั้งเป็น default — surface ที่เข้ามาแทนที่โมดูล print-template-mapping ที่ถูกลบไป |
| [Dashboard Templates](/th/backstage/dashboard-templates) | เทมเพลต widget แดชบอร์ดที่แพลตฟอร์มจัดการ — widget system แบบอ่านอย่างเดียวและชุด BU default ที่มีเวอร์ชันซึ่ง deploy เข้าแต่ละ BU |
| [News](/th/backstage/news) | ประกาศแบบ markdown พร้อม lifecycle draft → published → archived กำหนดเป้าหมายแบบ global หรือราย BU |
| [Broadcasts](/th/backstage/broadcasts) | push notification สาม target mode พร้อมการกำหนดเวลา แก้ไข และวงจรชีวิตฝั่งผู้ส่งแบบเต็ม |

## 5. Analytics

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Usage Analytics](/th/backstage/usage-analytics) | แดชบอร์ด UI telemetry — StatCard, กราฟรายวัน และ Top List จากอีเวนต์กิจกรรมที่บันทึกไว้ |
| [Activity Events](/th/backstage/activity-events) | explorer ของ UI telemetry แบบรายอีเวนต์ — ทุกตัวกรองและคอลัมน์เบื้องหลังอีเวนต์ที่ Usage Analytics สรุปไว้ |

## 6. Scheduling

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Scheduled Jobs](/th/backstage/cronjobs) | คอนโซลจัดตารางเวลาของแพลตฟอร์มบนตาราง Cronjob ที่ใช้ร่วมกัน — ประเภทงาน ใครเป็นคนรัน และจุดที่จะเห็นว่า run ไหนล้มเหลว |

## 7. Backstage

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Backstage Config](/th/backstage/backstage-config) | หน้าจอเดียว เก้าการ์ด — คำเชิญ การสมัคร ตั้งรหัสผ่านใหม่ การบังคับใช้ license เกณฑ์เตือนใกล้หมดอายุ และอื่น ๆ |
| [Email Settings](/th/backstage/email-settings) | โปรไฟล์ผู้ส่ง SMTP ที่ตั้งชื่อได้ และแผนที่เส้นทางที่ตัดสินว่าอีเมลขาออกทั้งห้าเส้นทางใช้โปรไฟล์ไหน |
| [Applications](/th/backstage/applications) | API client ที่ลงทะเบียน — identity แบบ `x-app-id` และการมอบสิทธิ์เข้าถึงแบบ allow-all เทียบกับ `api_name` ที่ระบุชัด |
| [Backstage Roles](/th/backstage/rbac) | permission catalog, role, การ assign ผู้ใช้แบบมี scope และ super-admin bypass |
| [Backstage Users](/th/backstage/user-backstage) | มอบ role แบบ RBAC — ทั้งแพลตฟอร์มหรือเฉพาะ cluster — ให้บัญชีผู้ใช้ที่มีอยู่แล้ว |
| [Super Admins](/th/backstage/super-admins) | บัญชีดำ god-mode ของแพลตฟอร์ม — ทะเบียน add/remove ของผู้ใช้ที่ bypass ทุกการตรวจสอบ permission |
| [Feature Flags](/th/backstage/feature-flags) | หน้าเดียวที่ตั้งค่าการมองเห็นของทุกฟีเจอร์ (active/inactive/hide) ทั้งฝั่ง Backstage และ Cluster-admin |
| [Plugins](/th/backstage/plugins) | หน้า super admin สำหรับอัปโหลด zip ของ plugin ที่เซ็นแล้วและเปิด/ปิดทั้ง plugin พร้อม[สถาปัตยกรรม host + plugin 15 ตัว](/th/backstage/plugins/architecture)และตารางจับคู่ plugin → โมดูล |

## 8. AI

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [AI Purchase Request Price Finder](/th/backstage/ai-purchase-request-price-finder) | แค็ตตาล็อกผู้ให้บริการ "Ask AI" (plugin ที่เดิมชื่อ AI Providers) พร้อม prompt เริ่มต้นและ link template ที่หน้า Purchase Request ใช้ |

## 9. Database

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Backstage Migrations](/th/backstage/backstage-migrations) | คอนโซลสำหรับ super-admin รัน Prisma migration ต่อฐานข้อมูลแพลตฟอร์มที่ใช้ร่วมกัน พร้อม seed และ drift check |
| [SQL Workbench](/th/backstage/sql-workbench) | รัน SQL ใด ๆ ก็ได้ และ browse/สร้าง/drop view, procedure, function กับฐานข้อมูลของ tenant ที่เลือก |
| [DB Objects](/th/backstage/db-objects) | ที่เก็บกลางของ view, function และ procedure ของ tenant — เทียบทุก BU อนุมัติ dry-run แล้ว apply หรือ drop ข้าม BU |
| [Database Pools](/th/backstage/database-pools) | ทะเบียน CRUD ของ Postgres connection pool ที่แชร์กันระดับแพลตฟอร์ม — แหล่งเดียวของ credential ฐานข้อมูล tenant |

## 10. คอนโซล Cluster Admin

เข้าถึงที่ `/cluster-admin/:clusterId/*` และสร้างจาก nav file เป็นของตัวเอง `clusterAdminNav.ts` — ไม่ใช่หนึ่งในแปดกลุ่ม `groupKey` ด้านบน นี่คือ persona ที่สอง ไม่ใช่กลุ่มเมนูเพิ่มเติม: cluster admin แบบ membership-only (ไม่มี permission ระดับแพลตฟอร์มเลย) จะถูกส่งมาที่นี่แทนที่จะเข้ากลุ่มด้านบน และทุก route ในนี้พก id ของคลัสเตอร์ปัจจุบันไปด้วย จึง sidebar ของมันเองไม่สามารถนำทางออกนอกคลัสเตอร์นั้นได้

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Cluster Admin](/th/backstage/cluster-admin) | nav และ persona ที่สอง จำกัดอยู่ที่คลัสเตอร์เดียวต่อครั้ง — ไม่มี RBAC permission key ใดในโมดูลนี้เลย กั้นด้วยสมาชิกภาพของคลัสเตอร์แทน |

## 11. Account และ Product Chrome

หน้าที่อยู่นอก sidebar ทั้งหมด — เข้าถึงจาก flow การล็อกอิน เมนู avatar หรือ version badge ไม่ใช่จาก nav ด้านบนทั้งสองชุด

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Profile](/th/backstage/profile) | หน้าจัดการตนเองสำหรับผู้ใช้ที่ล็อกอินอยู่ ดูและแก้ไขข้อมูลตัวตนของตน รวมถึงเปลี่ยนรหัสผ่าน |
| [Landing](/th/backstage/landing) | หน้าการตลาดสาธารณะที่ `/` — redirect session ที่ authenticated ไปยัง Dashboard ทันที |
| [Changelog](/th/backstage/changelog) | บันทึกการเปลี่ยนแปลงของแพลตฟอร์มแบบมีเวอร์ชัน (สาธารณะ) พร้อม version badge |

## 12. การใช้งาน book นี้

- เริ่มจากหน้า landing ของแต่ละโมดูลเพื่อภาพรวม
- เจาะลึก sub-pages ของมันสำหรับ data model, UI flow, edge cases
- ดู [global wiki landing](/th/home) สำหรับ Carmen BLUE book
