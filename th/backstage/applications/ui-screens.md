---
title: Applications — หน้าจอ UI (UI Screens)
description: list ApplicationManagement และฟอร์ม ApplicationEdit รวมถึง API Names selector แบบ accordion จัดกลุ่มและ fallback แบบ ChipInput ของมัน
published: true
date: 2026-10-29T03:30:00.000Z
tags: book/backstage, applications, ui
editor: markdown
dateCreated: 2026-06-10T15:15:00.000Z
---

# Applications — หน้าจอ UI (UI Screens)

> **At a Glance**
> **หน้าจอ:** `ApplicationManagement` (`/applications`) · `ApplicationEdit` (`/applications/new`, `/applications/:id/edit`) &nbsp;·&nbsp; **ใหม่ตั้งแต่ sync ก่อนหน้า (2026-09-02, `#254`/`#255`):** คอลัมน์ Access และการ์ด hero/API-access ของหน้า edit ตอนนี้ใช้ไม้บรรทัดวัดรัศมีร่วมกัน (`reachOf()` ใน `utils/apiReach.ts`) — บาร์ + เศษส่วน `granted/catalogSize` เทียบกับ catalog จริง (1,140 key / 181 โมดูล ตามที่นับเมื่อ 2026-10-27) แทนที่ badge "All APIs"/"N APIs" เดิม; คอลัมน์ Status ของ list ถูกยุบหายไปในเดือนกันยายนและกลับมาแล้วในรูปสถานะบริการสี่ค่า; Device เป็นข้อความเงียบแล้ว ไม่ใช่ badge; chip กริยา authority (`delete`/`approve`/`submit`/…) ถูกย้อมสีและเรียงก่อน; grant ที่ล้าสมัยและโมดูลที่ไม่เคยแตะถูกระบุตรงๆ แล้ว &nbsp;·&nbsp; **ใหม่ด้วย:** **View History** แบบ cross-cutting (`activity_log.read`, `BACKSTAGE_SCOPED_RECORD`) บน dropdown ของ row ในหน้า list และ hero ของหน้า edit; แถบ Registry อ่านจาก endpoint `GET /api-system/applications/summary` โดยเฉพาะ (2026-08-24) แทนการกวาดฝั่ง client; Created/Updated render ผ่าน `auditColumns()`/`AuditMeta` ที่ใช้ร่วมกัน (relative time + tooltip, การระงับด้วย `everEdited`) แทนสตริง timestamp ตายตัว; ทั้งสาม route ถือ flag `feature="applications"` &nbsp;·&nbsp; **Layout ของหน้า edit:** ยังคงเป็น toggle view/edit (ต่างจาก clusters/business-units ที่เขียนใหม่เป็น one-document) &nbsp;·&nbsp; **UI เอกลักษณ์:** API Names selector — accordion จัดกลุ่มตามโมดูล, ช่อง filter, All/None ต่อโมดูล, label ปุ่มแบบ action อย่างเดียว, การย้อมสีกริยา authority &nbsp;·&nbsp; **Fallback:** การกรอก free-text แบบ `ChipInput` เมื่อการ fetch catalog ล้มเหลว &nbsp;·&nbsp; **ใหม่ตั้งแต่ 2026-10-09:** โหมดสถานะบริการ (Running / Maintenance / Read-only / Disabled), รายการ bypass user และการ์ด `x-app-secret` ทั้งหมดอยู่ในโซน "Live controls" ของหน้า edit (§3.5) บวกคอลัมน์/filter Status และส่วนของแถบ Registry บนหน้า list &nbsp;·&nbsp; **สถานะ UI ที่จดจำ:** key `localStorage` 6 ตัวบนหน้า list

![Applications — หน้าจอ UI (UI Screens) screen](/screenshots/backstage/applications/ui-screens.png)

![Applications — หน้าจอ UI (UI Screens) form screen](/screenshots/backstage/applications/ui-screens-form.png)

## 1. ภาพรวม

Applications ทำตามรูปแบบ Management/Edit สองหน้าจอมาตรฐานของ SPA: list แบบ `DataTable` ฝั่ง server พร้อมการค้นหาแบบ debounce, filter แบบ Sheet, ส่งออก CSV, แถบสรุป **Registry** และจดจำสถานะ; บวกหน้า create/view/edit ที่สร้างรอบ `ApplicationIdentityHero` เหนือ layout สองคอลัมน์ **API access** / **Settings** มีสามสิ่งที่ยังคงเป็นของโมดูลนี้โดยเฉพาะ อย่างแรกคือการปฏิบัติกับ **App ID** — UUID ของเรคคอร์ดถูกแสดงแบบ read-only ผ่าน chip ที่ copy ได้ใน hero (และบนหน้า list อยู่ใต้ชื่อ application แบบ inline) เพราะมันคือ credential `x-app-id` ที่ operator ต้องคัดลอกไปใส่ใน configuration ของ client อย่างที่สองคือ **API Names selector** ซึ่งเป็น component เอกลักษณ์ของโมดูล (§3.4): accordion ของ key ใน catalog จัดกลุ่มตามโมดูล แสดงเฉพาะขณะที่ "Allow all APIs" ไม่ถูกติ๊ก (มี banner เตือนแสดงแทนเมื่อ `allow_all` เปิดอยู่) — ตั้งแต่ `#255` (2026-09-02) มันยังย้อมสีชิปกริยา authority และรายงานจำนวน stale/untouched-module ด้วย อย่างที่สามคือทั้งสองหน้าจอตอนนี้มีการ action **View History** แบบ cross-cutting (`activity_log.read` ผ่าน sentinel `clusterId={BACKSTAGE_SCOPED_RECORD}` เพราะ application ไม่มี cluster) — dropdown ของ row ในหน้า list และ actions slot ของ hero ในหน้า edit — ฟีเจอร์ Activity Trail เดียวกับที่ document ไว้สำหรับ [clusters](/th/backstage/clusters)/[business-units](/th/backstage/business-units)/[users](/th/backstage/users) การบันทึกเริ่มตั้งแต่ 2026-08-31 (`AUDIT_RECORDING_STARTED_ON_PHASE_2`)

ทั้งสองหน้าจอมาพร้อม **Debug Sheet** เฉพาะ dev (ปุ่มลอยสีเหลืองอำพัน, เฉพาะ `import.meta.env.DEV`) ที่เปิดเผย raw JSON ของ `GET /api-system/applications` (list) หรือ `GET /api-system/applications/:id` (edit) — วิธีที่เร็วที่สุดสำหรับ QA ในการยืนยัน envelope จริงและการซ้อนของ audit ทั้งคู่ยังลงทะเบียน global keyboard shortcuts ของ SPA (`useGlobalShortcuts`): บนหน้า list shortcut ค้นหาจะ focus ช่องค้นหา; บนฟอร์ม edit shortcut save จะ submit ขณะกำลังแก้ไข และ shortcut cancel จะออกจากโหมด edit (เฉพาะ route view/edit ไม่ใช่ create)

## 2. `ApplicationManagement` — list (`/applications`)

### 2.1 Layout และ action ใน header

Header (`PageHeader`): title "Application Management" / subtitle "Manage applications and their API access" พร้อมสอง action — **Export** (CSV ฝั่ง client ของหน้าที่โหลดอยู่ 10 คอลัมน์: Name, App ID, Description, Access, Status, Expected back (`status_until`), Created At, Created By, Updated At, Updated By — คอลัมน์ audit ทั้งสี่ถูกเพิ่มเมื่อ `2026-08-22` พร้อมการย้ายไปใช้ `auditColumns()`; ไฟล์ `applications-<YYYY-MM-DD>.csv`; ถูก disable ขณะกำลังโหลดหรือว่างเปล่า) และ **Add Application** (นำทางไป `/applications/new`; ห่อด้วย `<Can permission="application.create">`) ใต้ header คือแถบสรุป **Registry** (§2.1a) แล้วตามด้วยแถวค้นหา/filter

### 2.1a แถบ Registry

การ์ด `ApplicationRegistrySummary` สรุป **application ทุกตัว** ในทะเบียน — ตั้งแต่ 2026-08-24 (`99a93c8`, หนึ่งใน 5 หน้า Management ที่ย้ายวันเดียวกัน) มันอ่านจาก endpoint `GET /api-system/applications/summary` โดยเฉพาะและไม่กรอง แทนที่การกวาดทุก row ด้วย fetch ฝั่ง client `perpage: -1`:

- จำนวนรวมขนาดใหญ่ ข้างล่างเป็นส่วน **Service status** (แถบซ้อนบนสี่สถานะ, legend แสดง Running เสมอและตัวอื่นเฉพาะเมื่อไม่เป็นศูนย์) เมื่อ summary มี `statuses`; backend ที่เก่ากว่าโหมดสถานะไม่ส่งมา และแถบจะ fallback ไปที่ "`<n>` active" / "`<n>` active · `<n>` inactive"
- ส่วน **"App secret"** (แสดงเฉพาะเมื่อ summary มี `secrets`): Enforced / Unenforced / None ซึ่งรวมกันเท่ากับ full-access + scoped
- แถบสัดส่วน **"API access scope"** — full-access (`allow_all`, ใช้สีเตือนเพราะ app ที่ไม่จำกัดควรถูก audit) เทียบกับ scoped (รายการระบุชัด) พร้อม legend; รายการ legend "Full access" จะสลับเป็นไอคอนสามเหลี่ยมเตือนเมื่อจำนวนไม่ใช่ศูนย์
- ส่วนแบ่ง **"Devices"** — หนึ่ง chip ต่อค่า device ที่ใช้งานอยู่ เรียงตาม `web`/`mobile`/`desktop`/`pos` แล้วตามด้วยตัวอักษร (`byPlatform()` ใช้ตอน render เพื่อให้กติกานี้ยึดอยู่ไม่ว่า endpoint จะส่ง `devices` มาลำดับใด) แต่ละอันแสดงจำนวนผ่าน label `formatDevice()` ที่ใช้ร่วมกัน

response ยังมีจำนวน `deleted` (soft-deleted ทั้งทะเบียน) ที่**การ์ดนี้ไม่ render** — อยู่บน wire แต่ไม่ได้ใช้ เหมือนรูปแบบ "นับแล้วแต่ไม่แสดง" ที่พบในแถบสรุปอื่น แสดง skeleton ตอนโหลดครั้งแรก; ความล้มเหลวที่ยังไม่มีข้อมูลมาก่อนจะแสดง retry banner (`FetchErrorState`) ส่วนความล้มเหลว**หลัง**โหลดสำเร็จแล้วจะคงตัวเลขเดิมไว้ (ไม่ล้าง) พร้อมสไตล์จางลงและข้อความ "couldn't refresh" ที่ประกาศให้ทราบ แทนที่จะทำให้แถบว่างเปล่า — สะท้อนแบบเดียวกับแถบ Fleet Capacity ของ `ClusterManagement` ตารางหลักด้านล่างไม่ได้รับผลกระทบไม่ว่ากรณีใด

### 2.2 การค้นหาและ filter

ช่องค้นหาแบบ debounce (400 ms) เหนือ `name`/`description` (ฝั่ง server ผ่านพารามิเตอร์ `search`) บวก Sheet **Filters** (description "Filter applications by status and device") ที่มีสองกลุ่ม: กลุ่ม **Status** — ปุ่ม toggle สี่ปุ่ม (Running / Maintenance / Read-only / Disabled เลือกได้หลายค่า) ที่แปลเป็น query `advance` `{ where: { status: { in: [...] } } }` เมื่อเลือกอย่างน้อยหนึ่งค่า (ค่าที่เก็บไว้ซึ่งไม่ใช่หนึ่งในสี่จะถูกทิ้งตอนโหลด) — และ dropdown **Device** ที่มีตัวเลือก "All devices" (ล้าง filter) บวก `mobile` / `web` / `desktop` / `pos` (`DEVICE_OPTIONS`); device ที่เลือกจะเพิ่ม `{ where: { device } }` เข้าไปใน clause `advance` เดียวกัน filter ที่ทำงานอยู่แต่ละตัว (ทั้ง status และ device) นับรวมเข้า badge ของ filter และ render เป็น chip ใต้แถวค้นหา พร้อมปุ่มลบต่อ chip และลิงก์ "Clear all"

### 2.3 คอลัมน์

**คอลัมน์ App ID และ Description ไม่มีอยู่แยกต่างหาก** — ถูกยุบเข้า Name (สะท้อนตาราง "แบบ report-templates" ที่นำมาใช้ทั่วทั้ง SPA) ตั้งแต่ `897ebdc4` (2026-10-09) ทุกแถวมีคอลัมน์ **Status** อีกครั้ง โดยแสดงสถานะบริการสี่ค่า; badge Inactive แบบวาดเฉพาะข้อยกเว้นข้าง Name ถูกแทนที่ด้วย chip Secret-required:

| คอลัมน์ | การ render |
|---|---|
| Name | ซ้อนกันเล็ก ๆ: ชื่อ (ลิงก์ไป `/applications/:id/edit`) พร้อม `Badge` **Secret required** แบบ outline (ไอคอนกุญแจ) ข้างๆ แสดงเฉพาะเมื่อ application เปิด `require_secret` (chip เดียวกับที่ hero ของหน้า edit แสดง); UUID ของเรคคอร์ดข้างล่างเป็น monospace สีจางพร้อมปุ่ม copy-to-clipboard แบบ inline (สลับไอคอน `Copy`/`Check`, ยืนยัน 2 วินาที, toast ตอน copy); และคำอธิบาย (ถ้ามี) ข้างล่างนั้นด้วยข้อความสีจางขนาดเล็กกว่า |
| Access | **ไม่ใช่ badge ธรรมดาอีกต่อไป** `ApplicationReachCell` (ใหม่, `#254`): บาร์อิงขนาด catalog จริง บวกเศษส่วน `granted/catalogSize` (เช่น `207/900`) เปลี่ยนเป็นสีเตือนพร้อมไอคอนสามเหลี่ยมเมื่อ reach เท่ากับทั้ง catalog; `allow_all` วาดเป็น `n/n` บนไม้บรรทัดเดียวกัน ไม่ใช่คำว่า "All APIs" บรรทัดรองเล็กกว่าบอกจำนวนโมดูลที่เข้าถึง คอลัมน์ความกว้างคงที่ (`lg:w-56`) เพื่อให้บาร์ทุกแถวเทียบกันได้; **sort ได้ตั้งแต่ 2026-09-09** (PR #293) ผ่าน key `access` ที่ backend derive ให้ — `DERIVED_SORT_KEYS = ['access']` ใน `application.service.ts:119` ของ `micro-cluster` ซึ่งแก้บั๊กที่การตรวจสอบ sortable-headers เจอไปพร้อมกันด้วย: service เคยวาง `orderBy` แบบ hard-code *ทับหลัง* query args ของผู้เรียก ทำให้ทุก `sort` ที่หัวตารางส่งมาถูกทิ้งเงียบ ๆ ถ้าการ fetch ขนาด catalog ของ list เอง (แยกต่างหาก, best-effort) ล้มเหลวหรือยังไม่เสร็จ บาร์และตัวหารจะหายไปและ cell ถอยไปแสดงจำนวนที่ได้รับ grant เปล่าๆ — ไม่มี retry UI สำหรับ fetch นี้ |
| Device | ข้อความสีจางเงียบๆ ผ่าน `formatDevice(row.original.device || 'web')` (เช่น `POS`, `Mobile`) — fallback เป็น `web` เมื่อไม่มีค่าเหมือนเดิม; ไม่ใช่ `Badge` อีกต่อไป เพราะ `#254` เห็นว่า pill รายแถวซ้ำซ้อนกับ histogram อุปกรณ์ของแถบ Registry แล้ว |
| Status | ความกว้างคงที่ (`w-36`) ไม่ sort ได้ จุดสีบวก label (Running สีจาง; Maintenance, Read-only และ Disabled น้ำหนักตัวอักษรระดับ foreground พร้อมจุดสี warning / info / กลวง) tooltip ของ cell แสดงเวลา "Expected back …" หรือคำเตือนว่าเวลาผ่านไปแล้วเมื่อ `status_until` อยู่ในอดีต (ไอคอนสามเหลี่ยมปรากฏข้าง label) อ่านผ่าน `statusOf()` ซึ่ง fallback ไป `is_active` สำหรับ backend ที่ไม่มีโหมดสถานะ |
| Created | render ผ่าน helper ที่ใช้ร่วมกัน `auditColumns()`/`AuditMeta` (ตั้งแต่ `a85a166`, 2026-08-22 — หนึ่งใน 5 ตารางหน้า Management ที่ย้ายออกจาก `fmt()` ของตัวเอง): relative time (เช่น "5mo ago") พร้อม timestamp เต็มเป็น tooltip `title` ชื่อ actor อยู่บรรทัดล่าง อ่านผ่าน `normalizeAudit()` ซึ่งลอง shape แบบ **nested** (`audit.created`) ก่อน แล้วถอยไปใช้คอลัมน์แบบ **flat** (`created_at`/`created_by_name`) เฉพาะเมื่อ nested ไม่มี |
| Updated | shape `AuditMeta` cell เดียวกันจาก `audit.updated`/flat fallback **ไม่ใช่การเทียบ `updated_at === created_at` ตรงๆ** — actor จะแสดงเฉพาะเมื่อ `everEdited` (มีชื่อ actor หรือ `at` ต่างจาก timestamp ตอนสร้าง) |
| Actions | dropdown `⋯` — ดู §2.4 ตอนนี้มีสามรายการ |

ค่าเริ่มต้นของการ sort คือ `name:asc` การโหลดครั้งแรก render `TableSkeleton` ตามจำนวนคอลัมน์ปัจจุบัน; การโหลดครั้งถัด ๆ ไปวาง scrim "Loading applications..." ทับตารางเดิม

### 2.4 action ของ row และ dialog ลบ

dropdown ของ action มี **Edit** (นำทางไป route edit) ห่อด้วย `<Can permission="application.update">`; **View History** (ใหม่ — เปิด `ActivityTrailSheet` ที่ใช้ร่วมกันสำหรับ application นี้) ห่อด้วย `<Can permission="activity_log.read" clusterId={BACKSTAGE_SCOPED_RECORD}>` ใช้ `onSelect` แทน `onClick` เพื่อให้ dropdown menu ปิดเสร็จก่อนที่ sheet จะเปิด (หลีกเลี่ยง focus trap ของ Radix สองชั้นชนกัน); และ **Delete** (สไตล์ destructive) ห่อด้วย `<Can permission="application.delete">` Delete เปิด `ConfirmDialog` ("Delete Application — Are you sure you want to delete this application? This action cannot be undone."); การยืนยันเรียก `DELETE /api-system/applications/:id`, toast แล้ว refetch หน้านั้น (และ reload แถบ Registry) ไม่มี affordance สำหรับลบที่อื่นใดในโมดูลนี้

### 2.5 Empty state และสถานะ UI ที่จดจำ

ผลลัพธ์ว่างเปล่า render การ์ด `EmptyState` (ไอคอน AppWindow) ที่ title เป็น "No applications yet" เสมอ; มีเพียง description ข้างใต้ที่เปลี่ยนไป — `No applications matching "<term>"` เมื่อมี search term ทำงานอยู่ หรือ "Get started by creating your first application." พร้อม CTA **Add Application** แบบ inline เมื่อไม่มี **แก้ไขจาก sync ก่อนหน้า: CTA นี้ตอนนี้ถูกห่อด้วย `<Can permission="application.create">` แล้ว** เหมือนปุ่ม header — ช่องว่างที่เคยพบใน [Permissions](/th/backstage/applications/permissions) ปิดแล้ว

| Key `localStorage` | ชนิดที่เก็บ | จดจำ |
|---|---|---|
| `search_applications` | string | term การค้นหา |
| `filters_applications` | JSON string array | การเลือก filter ของ Status |
| `devicefilter_applications` | string | การเลือก filter ของ Device (ว่าง = ทุกอุปกรณ์) |
| `page_applications` | number string | หน้าปัจจุบัน |
| `perpage_applications` | number string | ขนาดหน้า |
| `sort_applications` | string | การ sort (`column:dir`, ค่าเริ่มต้น `name:asc`) |

หน้า edit ไม่จดจำสถานะ UI ใด ๆ

## 3. `ApplicationEdit` (`/applications/new`, `/applications/:id/edit`)

### 3.1 โหมด create (`/applications/new`)

Title "Add Application" (`PageHeader`, ไม่มี hero — hero ต้องมี `id` อยู่แล้วสำหรับ chip App ID และบรรทัด audit ของมัน) การ์ดทั้งสอง (API access, Settings) render แบบแก้ไขได้ทันทีใน layout สองคอลัมน์ตามที่อธิบายใน §3.3 ตอน submit SPA validate `name` (required; validate ตอน blur ด้วย โดย error ถูกล้างตอน focus), เรียก `POST /api-system/applications` (payload มี `doc_version: undefined` ซึ่ง client ทิ้งไป), toast แล้ว redirect ไป `/applications/:id/edit` ของ id ที่ถูกสร้าง (`replace: true`) โดย fallback ไปหน้า list เมื่อ response ไม่มี id มาด้วย

### 3.2 โหมด view (`/applications/:id/edit`, ค่าเริ่มต้น)

โหลดผ่าน `GET /api-system/applications/:id` (skeleton แบบ hero + สองการ์ดระหว่างรอ ตรงกับ layout ที่โหลดแล้วเป๊ะ ๆ) สถานะ **not-found** เฉพาะ (ใหม่ตั้งแต่ sync ก่อนหน้า) แทนที่ shell ทั้งหมดด้วย `EmptyState` ("Application not found... Back to applications") เมื่อ id หา record ที่ยังใช้งานอยู่ไม่เจอ แทนที่จะ render หน้า edit ทับข้อมูลว่างเปล่า

เหนือฟอร์มคือ **`ApplicationIdentityHero`**: กล่อง avatar ไอคอน `AppWindow`, ชื่อเป็น `<h1>` ของหน้า, badge Device และ Active/Inactive, chip App ID (monospace พร้อมปุ่ม copy ของตัวเอง) แสดงเมื่อ record มีอยู่แล้ว, และบรรทัด audit Created/Updated **ตั้งแต่ `#255` (2026-09-02) บรรทัด reach ใช้ไม้บรรทัดเดียวกับ list** (`reachOf()` ใน `utils/apiReach.ts`, อิง catalog): เมื่อ catalog โหลดแล้ว บาร์บวกเศษส่วน `granted/catalogSize` (โทนเตือนพร้อมไอคอนสามเหลี่ยมเมื่อ reach เต็ม) และบรรทัด "`N` จาก `M` โมดูล" — พร้อมจำนวน authority "`N` can delete or approve" ต่อท้ายเมื่อชุดที่ได้รับ grant มี key กริยา authority อยู่ ถ้า catalog ยังไม่โหลด (หรือล้มเหลว) hero จะถอยไปแสดงบทสรุปแบบไม่มีตัวหารที่เคยมี: "Full access to every endpoint" (สีเตือน, ไอคอนสามเหลี่ยม) หรือ "`<n>` endpoint(s) across `<m>` module(s)" / "No endpoints granted yet" ด้วยข้อความสีจาง ในโหมด view actions slot ของ hero แสดงปุ่ม **View History** (แสดงเสมอ ไม่ขึ้นกับโหมด, `<Can permission="activity_log.read" clusterId={BACKSTAGE_SCOPED_RECORD}>`) และปุ่ม **Edit** เดียวห่อด้วย `<Can permission="application.update">` — ถ้าไม่มี key หลังนี้ หน้านี้จะ read-only ถาวร เพราะ Save เข้าถึงไม่ได้นอกโหมด edit

ส่วน body สองคอลัมน์ render แบบ read-only ในโหมด view: การ์ด **API access** แสดง banner เตือน (`allow_all` — ใหม่ตั้งแต่ `#255` มีบรรทัดบอกเมื่อยังมี `api_names` เก็บไว้ข้างใต้: "ยังเก็บ `N` endpoint ที่จำกัดขอบเขตไว้...") หรือเมื่อมี names ที่ได้รับ grant จะแสดง badge จัดกลุ่มแบบ read-only — หนึ่ง sub-list ต่อโมดูล (`groupApiNames` เหนือ `api_names` ที่โหลดมา) แต่ละอันมี label เป็นเศษส่วน `known/total` อิง catalog (ถอยไปแสดงจำนวนเปล่าๆ เมื่อ catalog ยังไม่โหลด) และเมื่อมี grant ที่ชี้ไป key ที่ catalog เลิกมีแล้ว จะมี annotation เตือน `+N` แยกจากตัวเศษ chip ภายในโมดูลเรียงกริยา authority ไว้ก่อน แต่ละอันมี label เป็น segment ของ action เท่านั้น (`actionOf`) และถือ key เต็มใน attribute `title` ของมัน (หรือ "No endpoints granted." เมื่อว่าง) chip กริยา authority จะย้อมสี (ขอบ/พื้นเตือน) พร้อม `title` บอกว่ามันทำอะไร บรรทัด legend "`N` can delete or approve in this app's name" ปรากฏเหนือกลุ่มเมื่อมีการ grant ใดๆ และบรรทัด "`N` more module(s) never reached" ปรากฏใต้กลุ่มเหล่านั้น ระบุทุกโมดูลใน catalog ที่ `api_names` ของ application นี้ไม่เคยแตะ (กติกา "บอกสิ่งที่เอื้อมไม่ถึงด้วย" ของ `#252`) การ์ด **Settings** แสดง Name/Description เป็น field แบบ static; **Device และ Status ตอนนี้ render เป็นข้อความอ่านอย่างเดียวเงียบๆ** (`ReadOnlyField`) ไม่ใช่ badge — `#255` ถอด badge ซ้ำที่ห่างจาก badge Device/Active ของ hero เอง 60px ออก

### 3.3 โหมด edit — layout สองคอลัมน์

toggle Edit (ปุ่ม action บน hero) จะ snapshot ฟอร์มปัจจุบัน แล้วสลับทั้งสองการ์ดเป็นแก้ไขได้ **การ์ด "Application Details" การ์ดเดียวจาก sync ก่อนหน้าไม่มีอยู่อีกต่อไป** — ฟอร์มตอนนี้เป็น `grid-cols-1 lg:grid-cols-[1fr_minmax(300px,340px)]`: คอลัมน์ซ้ายกว้างถือการ์ด **"API access"** (title + description "Which endpoints this app may call.") พร้อม checkbox `allow_all` และ selector; คอลัมน์ขวาแคบกว่าถือการ์ด **"Settings"** แบบ **sticky** พร้อม field ที่เหลือ:

| Field | Control ในโหมด edit | หมายเหตุ |
|---|---|---|
| Full access to every API (`allow_all`) | Checkbox ในการ์ด API access | label "Full access to every API" พร้อมบรรทัดคำอธิบาย; การติ๊กแทนที่ selector ด้วย banner เตือน (แสดงในโหมด view ด้วย) |
| API Names | selector แบบ accordion จัดกลุ่ม (§3.4) ในการ์ด API access | เฉพาะเมื่อ `allow_all` ไม่ถูกติ๊ก |
| Name * | Text input ในการ์ด Settings | Required; validate ตอน blur + ก่อน submit |
| Description | Text input ในการ์ด Settings | Optional |
| Device | `<select>` ของ `mobile` / `web` / `desktop` / `pos` (`DEVICE_OPTIONS`) ในการ์ด Settings | ค่าเริ่มต้นเป็น `web` (และเป็น fallback เมื่อค่าที่โหลดมาอยู่นอกชุดตัวเลือก); **render เป็นข้อความอ่านอย่างเดียวเงียบๆ ผ่าน `formatDevice()` ในโหมด view ไม่ใช่ badge** — hero มี badge Device อยู่แล้ว `#255` จึงลบข้อความซ้ำใน rail ให้เป็นข้อความธรรมดา |
| ~~Active (`is_active`)~~ | **ถูกถอดออกแล้ว** | **render เป็นข้อความอ่านอย่างเดียวธรรมดา ("Active"/"Inactive") ในโหมด view ไม่ใช่ badge Status** — การลดความซ้ำแบบเดียวกับ Device เพราะ badge Active/Inactive ของ hero บอกไว้แล้ว |

**App ID ไม่ใช่ field row ของการ์ด Settings อีกต่อไป** — ตอนนี้อยู่เฉพาะใน chip ของ hero (§3.2) ไม่ซ้ำในฟอร์ม

แถบ **sticky ด้านล่าง** (ใหม่ตั้งแต่ sync ก่อนหน้า แทนที่แถว Save/Cancel ในการ์ดเดิม) แสดง **Save Changes** / **Create Application** (พร้อม spinner ขณะบันทึก) และ **Cancel** บวกตัวบ่งชี้ "Unsaved changes" / "No changes" ติดอยู่กับด้านล่างของ viewport ขณะ `editing` เป็น true Cancel คืนค่า snapshot ก่อนแก้ไขและออกจากโหมด edit (ในโหมด create จะนำทางกลับไปหน้า list) การเปลี่ยนแปลงที่ยังไม่บันทึก (diff ใด ๆ เทียบกับ snapshot ขณะแก้ไข) จะเปิดใช้งาน navigation guard `useUnsavedChanges` และ global keyboard shortcuts สั่ง save และ cancel ได้ เมื่ออัพเดทสำเร็จ หน้าจะ **refetch application (รีเฟรช `doc_version` ด้วย) แล้วถอยกลับสู่โหมด view**; การ save ที่ล้าหลัง (`409`) แสดง toast แจ้ง conflict และโหลดใหม่แทนที่จะเขียนทับ

### 3.4 API Names selector

component เอกลักษณ์ของโมดูล render แบบ inline ในการ์ด API access (ไม่มีไฟล์ component แยกต่างหาก) ตัวเลือกมาจาก `GET /api-system/applications/api-catalog` fetch ครั้งเดียวตอน mount; จนกว่ากลุ่มจะมาถึง กล่องจะแสดง "Loading catalog…" และ catalog ที่ว่างเปล่าจริง ๆ ("No API endpoints are defined in the catalog yet.") ตอนนี้แยกออกจากสถานะกำลังโหลดแล้ว (แก้ไขตั้งแต่ sync ก่อนหน้า)

- **Accordion จัดกลุ่มตามโมดูล** — หนึ่ง row ต่อ `ApiCatalogGroup` ใน scroll container ที่มีเส้นขอบ (`max-h-80`, ~320 px) แต่ละ row ของโมดูลเป็น tap target ≥44px จริง (`min-h-11` บน toggle ไม่ใช่ overlay) มันอัดแน่นด้วย: chevron (expand/collapse), ชื่อโมดูล, badge นับ `selected/total` (เปลี่ยนเป็น variant แบบ filled ทันทีที่มีการเลือกอะไรก็ตาม) และปุ่ม **All/None** (มี overlay `HIT_SLOP_44` บนปุ่มขนาดกะทัดรัดนี้ เพราะมีแค่หนึ่งปุ่มต่อ row ของโมดูล) ที่เลือกหรือล้างทั้งโมดูลในคลิกเดียว
- **ช่อง filter** — match กับชื่อโมดูล *หรือ* `api_name` ใดก็ได้ (ไม่สนตัวพิมพ์ใหญ่เล็ก) การ match ที่ชื่อโมดูลแสดงทั้งกลุ่ม; ไม่เช่นนั้นกลุ่มจะแคบลงเหลือเฉพาะ names ที่ match กลุ่มที่ match จะ **auto-expand** ขณะ filter ทำงานอยู่ (การ toggle chevron ด้วยมือถูกระงับ); filter ที่ไม่ match อะไรเลยแสดง `No API names matching "<term>"`
- **Expand all / Collapse all** — toggle เดียวที่มีผลกับกลุ่มที่*มองเห็น*อยู่ในปัจจุบัน จึงประกอบเข้ากับ filter ได้
- **ปุ่ม toggle ต่อ key** — ภายในกลุ่มที่ expand แล้ว แต่ละ `api_name` เป็นปุ่มเล็กที่มี label เป็น **segment ของ action เท่านั้น** (`actionOf(api)`) โดย key เต็มอยู่ใน attribute `title`; key ที่ถูกเลือก render แบบ filled พร้อม glyph `X` **ตั้งแต่ `#255` (2026-09-02) key กริยา authority** (`isAuthorityAction()` — `delete`, `approve`, `submit`, `revoke` และใกล้เคียง; จงใจแคบกว่า "การเขียนใดๆ" `create`/`update`/`upload` จึงไม่ถูกย้อม) **render แบบย้อมสี** (ขอบสีเตือนเมื่อไม่ถูกเลือก, พื้นสีเตือนเมื่อถูกเลือก) พร้อม `title` อธิบายเหตุผล **chip เหล่านี้จงใจไม่ได้รับ overlay hit-slop 44px** — ที่ขนาดกะทัดรัด (`h-7`) พร้อม gap ระหว่างแถวแค่ 6px overlay 44px ที่อยู่ตรงกลางจะล้นเกินขอบมากกว่า gap ทำให้ tap zone ของแถวที่อยู่ติดกันแนวตั้งซ้อนทับกัน บน surface ที่มอบสิทธิ์แบบนี้ tap ที่ซ้อนทับอาจมอบ API ผิดตัวได้ จึง chip เหล่านี้ยังคงขนาดเล็กกว่าที่ไม่ซ้อนทับแทน (การตัดสินใจ trade-off ด้าน accessibility ที่จงใจ ไม่ใช่การมองข้าม) **บรรทัด "N selected" ถูกแทนที่ด้วยมิเตอร์สด** (`#255`): บาร์ + เศษส่วน `granted/catalogSize` บนไม้บรรทัดเดียวกับ list และ hero บวกตัวนับ "`N` can delete or approve" เมื่อมี key กริยา authority ถูกเลือก ทั้งคู่ขยับทุกครั้งที่คลิก (ยืนยันใน commit ต้นทางด้วยการคลิก Delete แล้วดูมิเตอร์ขยับ เช่น `207→208`)
- **Fallback แบบ `ChipInput`** — ถ้าการ fetch catalog ล้มเหลว (`catalogFailed`) selector จะลดรูปเป็น chip input แบบ free-text ("Type an api_name and press Enter") อยู่หลัง banner retry ของ `FetchErrorState` grant จึงยังแก้ไขได้โดยไม่มี catalog; รายการถูก join ด้วย comma เข้า array `api_names` เดียวกัน

การเลือกอยู่ใน form state แบบแบน (`api_names: string[]`); ตอน save service แปลงมันเป็น `details.add[]` ของ payload การเขียน (semantics แบบ replace — ดู [Data Model](/th/backstage/applications/data-model) §5)

### 3.5 Live controls (เรคคอร์ดที่มีอยู่แล้วเท่านั้น)

ใต้ฟอร์ม `ZoneHeading` "Live controls" ("Each section applies with its own button and takes effect right away — not with Save.") นำเข้าสู่การ์ดสถานะและ secret; ฟอร์มด้านบนมีหัวข้อ "Access definition" ("Changed with Edit, applied with Save.") โซนนี้ไม่ render บน `/applications/new` การ์ดสถานะอยู่ในช่อง grid ทางซ้าย โดยมีส่วน bypass-users ฝังอยู่ข้างใน (คั่นด้วยเส้น); การ์ด secret อยู่ช่องทางขวาตั้งแต่ `lg` ขึ้นไป และปรากฏเฉพาะเมื่อเรคคอร์ดที่โหลดมี `has_secret` แบบ boolean ไม่งั้นการ์ดสถานะจะกว้างเต็มแถว

**การ์ด Service status** (`ApplicationStatusCard.tsx`):

- radiogroup ของสี่สถานะ แต่ละอันมีคำอธิบายผลหนึ่งบรรทัดและ badge "Current" บนอันที่บันทึกไว้ draft ที่ไม่ใช่ running จะเผย textarea ข้อความ (สูงสุด 1000 ตัวอักษร) และช่อง **Expected back** แบบ `datetime-local` ("Shown to users only — the app does not switch back by itself")
- **Apply status** ถูก disable จนกว่า draft จะต่างจากสถานะที่บันทึก เมื่อคลิกจะตรวจว่าเวลา expected-back ที่กรอกอยู่ในอนาคต ("Expected-back time must be in the future") แล้วเปิด dialog ยืนยันหัวข้อ "Switch {name} to {status}?" พร้อมข้อความผลของแต่ละสถานะ (มีผลภายในประมาณหนึ่งนาที; maintenance → 503 สำหรับ caller ที่ไม่อยู่ในรายการ bypass ยกเว้น sign-in; read-only → เฉพาะคำขอ GET; disabled → 403 ทุกคนรวมถึง bypass user) การ apply สถานะปัจจุบันซ้ำด้วยข้อความ/เวลาที่เปลี่ยนคือการอัปเดต "notice only" ที่มีหัวข้อของตัวเองและปุ่มที่ไม่ใช่ destructive
- สถานะที่ไม่ใช่ running ที่บันทึกไว้แสดงว่าใครเปลี่ยนและเมื่อไร ("Changed by {name} · {when}") และบรรทัดเตือนเมื่อเวลาที่ประกาศไว้ผ่านไปแล้ว ("the app stays {status} until someone switches it back")
- Self-lock: ถ้า App ID ของหน้าเองคือตัวที่กำลังแก้ ทุกสถานะยกเว้น Running ถูก disable พร้อมหมายเหตุ; `409 APP_SELF_LOCK` จาก server ทำให้ toast "Refused — this page uses this App ID, so it cannot leave Running" ส่วน `409` จาก `doc_version` ที่เก่าแสดง toast conflict ที่ใช้ร่วมกันและ refetch
- ถ้าไม่มี `application.update` การ์ดจะเป็นมุมมองอ่านอย่างเดียว (badge, ข้อความ, expected-back)

**Bypass users** (`ApplicationBypassUsersCard.tsx`, ฝังอยู่): `UserMultiSelect` ("Search users by name or email…"), "No one — every user is held to the status" เมื่อว่าง และปุ่ม **Save bypass list** ของตัวเอง (ส่งทั้งชุดผ่าน `PUT …/bypass-users`; toast "Bypass list saved") คำอธิบายว่า "Keep full access during Maintenance and Read-only. Has no effect on Disabled." ถ้าไม่มี `application.update` ผู้ใช้ที่บันทึกไว้แสดงเป็น badge

**การ์ด App secret** (`ApplicationSecretCard.tsx`):

- Header: "App secret" / "Clients send it as the x-app-secret header." พร้อม badge Enforced / Not enforced เมื่อยังไม่มี secret: "No secret yet" และปุ่ม **Generate secret** (manage เท่านั้น)
- เมื่อมี secret: stub ที่ปิดบัง (`cas_` + จุด + สี่ตัวท้าย ประกาศให้ screen reader ว่า "Secret ending in …"), ปุ่มตา Reveal/Hide และปุ่ม Copy (ทั้งคู่ใช้ `application.secret.reveal` หรือขณะที่ plaintext ที่เพิ่ง generate แสดงอยู่) การ reveal เรียก `GET …/secret` แสดง plaintext 44 ตัวอักษรในที่เดิม และปิดบังอีกครั้งหลัง 30 วินาที (`REMASK_MS`) พร้อมแถบที่ไหลลด (นิ่งเมื่อผู้ใช้ตั้งค่าลดการเคลื่อนไหว) Copy จะ reveal ก่อนถ้ายังปิดบังอยู่ response ที่มาถึงหลังแอดมินไปหน้า application อื่นแล้วจะถูกทิ้ง plaintext ของ app หนึ่งจึงไม่ไปปรากฏบนการ์ดของอีก app
- บรรทัด meta: "Rotated {when} by {name}" และขณะช่วงผ่อนผันยังเปิด "Previous secret valid until {when}"
- สำหรับ `application.secret.manage`: สวิตช์ **Require secret** (ถูก disable จนกว่าจะมี secret และ disable เมื่อการเปิดจะล็อกหน้านี้เอง) พร้อม dialog ยืนยันทั้งสองทาง ("Make sure every client of this app already sends it" / "anyone who knows the App ID can call the API as this app again") และปุ่ม **Rotate secret** ที่ข้อความใน dialog เปลี่ยนเมื่อ app ถูก enforce ("Every client must switch to the new secret within 24 hours…") หรือเป็น app ของหน้านี้เอง ("set REACT_APP_API_APP_SECRET to the new secret and redeploy this site within 24 hours")
- การจัดเส้นทาง error (`reportError`): `APP_SECRET_INVALID` จัดการด้วย toast ของ axios interceptor เอง; `APP_SECRET_SELF_LOCK`, `APP_SECRET_KEY_UNAVAILABLE` ("…check SECRET_ENCRYPTION_KEY") และ `APP_SECRET_MISSING` มี toast ของตัวเอง (missing และ not-found ยัง refetch เรคคอร์ดด้วย); version conflict แสดง toast conflict แล้ว refetch
- หน้า list และแถบ Registry แสดงสถานะเดียวกัน: chip Secret-required บนแถวและส่วน App-secret

## 4. แหล่งข้อมูลอ้างอิง

path ทั้งหมดคือ `../carmen-backstage` เว้นแต่ระบุไว้เป็นอย่างอื่น

- `src/pages/ApplicationManagement.tsx` และ `applicationManagement/{ApplicationRegistrySummary,ApplicationReachCell}.tsx` — หน้า list: แถบสรุป Registry (endpoint สรุปโดยเฉพาะ), คอลัมน์ Access แบบบาร์วัดรัศมี (`ApplicationReachCell`, `#254`), การยุบ App-ID/description/chip Secret-required เข้าคอลัมน์ Name, คอลัมน์ Status สี่ค่า, Sheet ของ filter, ส่งออก CSV, gate `<Can>` (รวม View History ของ row), Created/Updated ผ่าน `auditColumns()`, key ที่จดจำ
- `src/pages/ApplicationEdit.tsx` และ `applicationEdit/ApplicationIdentityHero.tsx` — การ์ด hero (ไม้บรรทัดวัดรัศมีร่วมกัน, จำนวน authority, action View History), ฟอร์มสองคอลัมน์ API-access/Settings, ทางแยก `allow_all` พร้อมบรรทัด dormant-grant, accordion selector แบบ inline (ย้อมสี authority, นับ stale/untouched-module, มิเตอร์การเลือก), fallback แบบ ChipInput, flow การ save ที่รู้จัก `doc_version`, gate not-found
- `src/pages/applicationEdit/{ApplicationStatusCard,ApplicationBypassUsersCard,ApplicationSecretCard,ZoneHeading}.tsx`, `src/utils/{applicationStatus,applicationSecret}.ts` — โซน Live controls (§3.5); `src/pages/ApplicationEdit.tsx:930` คือจุดที่โซนเริ่ม
- `src/utils/apiReach.ts` — `reachOf()` ฟังก์ชันคำนวณรัศมีตัวเดียวที่ `ApplicationReachCell` และ `ApplicationIdentityHero` ใช้ร่วมกัน
- `src/utils/apiCatalog.ts` — `moduleOf` / `actionOf` / `groupApiNames` (ใช้ร่วมกันโดย selector และมุมมอง badge แบบ read-only) บวก (ใหม่, `#255`) `verbOf` / `isAuthorityAction` / `countAuthority` และเซ็ต `AUTHORITY_VERBS`
- `src/utils/device.ts` — `formatDevice()` ฟังก์ชัน format label อุปกรณ์ตัวเดียวที่แถบ Registry, คอลัมน์ Device ของ list, และข้อความอ่านอย่างเดียวของ rail Settings ใช้ร่วมกัน
- `src/utils/permissions.ts` — `BACKSTAGE_SCOPED_RECORD` sentinel `clusterId` ที่ gate View History ใช้
- `src/components/activityTrail/{ActivityTrailSheet,useRowActivityTrail,constants}.tsx` — ฟีเจอร์ View History; `AUDIT_RECORDING_STARTED_ON_PHASE_2` (2026-08-31)
- `src/utils/audit.ts` และ `src/components/{AuditMeta,auditColumns}.tsx` — `normalizeAudit()` (ลอง nested ก่อน flat เป็นทางถอย; การระงับด้วย `everEdited`) และคอลัมน์ Created/Updated ที่ใช้ร่วมกัน
- `src/utils/docVersion.ts` — helper optimistic-lock
- `src/services/applicationService.ts` — endpoint, `toWritePayload` (รวม `doc_version`), `getApiCatalog` พร้อม fallback การจัดกลุ่ม, `getRegistrySummary()`
- `src/App.tsx` — นิยาม route (บรรทัด 139–162) แต่ละตัวมี `feature="applications"`
- `CLAUDE.md` — ส่วน "Application Management Specifics" (ความไม่สมมาตรของ read/write, รูปแบบ catalog แบบจัดกลุ่ม)

**Cross-link:** [หน้า landing ของ Applications](/th/backstage/applications) &nbsp;·&nbsp; [Data Model](/th/backstage/applications/data-model) &nbsp;·&nbsp; [Permissions](/th/backstage/applications/permissions)
