---
title: Cluster — หน้าจอ UI (UI Screens)
description: หน้าจอ ClusterManagement (list) และ ClusterEdit (create/view/edit) — เลย์เอาต์ plate แบบมีแท็บ, แท็บ Licensing, filter, dialog และ state ที่คงไว้ในเบราว์เซอร์
published: true
date: 2026-12-02T12:48:32.000Z
tags: book/backstage, clusters, ui
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# Cluster — UI Screens

> **At a Glance**
> **หน้าจอ:** `ClusterManagement` (list, `/clusters`) &nbsp;·&nbsp; `ClusterEdit` โหมด create (`/clusters/new`) &nbsp;·&nbsp; `ClusterEdit` โหมด view/edit (`/clusters/:id/edit`) &nbsp;·&nbsp; **เลย์เอาต์หน้า edit (เขียนใหม่ 2026-08-23, commit `69027b9`):** header `ClusterPlate` ที่มองเห็นตลอด (identity, branding, status, rail licence สองเส้น) บวก `TabStrip` ของ **Licensing** (ค่าเริ่มต้น), **Business Units**, **Users** และ — ตั้งแต่ 2026-10-26 — **Notes** (เฉพาะเมื่อมี `cluster_note.view`) — มาแทนเอกสาร scrollspy 5 section เดิม (Overview/Details/Branding/Business Units/Users) &nbsp;·&nbsp; **Seats (2026-10):** แท็บ Users เพิ่มคอลัมน์ Seat, filter "Seat holders only", ปุ่ม Release/Restore seat รายแถว และ banner แจ้งเกินโควตา (§4.4) &nbsp;·&nbsp; **Dialog:** Add User to Cluster · ยืนยัน Remove Cluster User (เดี่ยว + bulk) · ยืนยัน Soft Delete Cluster &nbsp;·&nbsp; **การเข้าถึง:** route guard `cluster.read` / `cluster.create` / `cluster.update` โดยแต่ละตัวถูก gate ด้วย feature flag `clusters` ด้วย; ปุ่ม Add/Edit/Delete อยู่หลัง gate `<Can>` (ดู [Permissions](/th/backstage/clusters/permissions)) &nbsp;·&nbsp; **UI state ที่คงไว้:** `localStorage` 7 key บนหน้า list &nbsp;·&nbsp; **Concurrency:** optimistic lock ด้วย `doc_version` ตอน save &nbsp;·&nbsp; **โควตา BU อิงตาม licence แล้ว** — ฟอร์ม create ออก licence โควตา BU ใบแรกของ cluster; การซื้อโควตาต่อเนื่องทำในโมดูล **licenses** ไม่ใช่หน้านี้

![Cluster — UI Screens screen](/screenshots/backstage/clusters/ui-screens.png)

![Cluster — UI Screens form screen](/screenshots/backstage/clusters/ui-screens-form.png)

## 1. Overview

Platform SPA ใช้รูปแบบสองหน้าจอสำหรับการจัดการ cluster: หน้า list (`ClusterManagement`) ที่มี `DataTable` ฝั่ง server, Sheet ของ filter แบบ slide-over และแถบสรุป Fleet Capacity; และหน้า edit (`ClusterEdit`) ที่สร้างรอบ **plate** แสดง identity แบบถาวร (`ClusterPlate`) โดยมีเนื้อหาแบบแท็บอยู่ด้านล่าง ทั้งสองหน้าจอลงทะเบียนภายใต้ prefix `/clusters` และถูกป้องกันด้วย key `requiredPermission` — `cluster.read` (list), `cluster.create` (create), `cluster.update` (edit) — บวกการตรวจ flag `feature="clusters"` บน `PrivateRoute` เดียวกัน (ดู [Permissions](/th/backstage/clusters/permissions) §2)

**เลย์เอาต์ของหน้า edit เปลี่ยนสองครั้งตั้งแต่หน้านี้ได้รับการตรวจสอบเต็มครั้งล่าสุด (2026-07-29):** ครั้งแรกจาก card grid 3 คอลัมน์เป็นเอกสาร scrollspy คอลัมน์เดียว จากนั้น (2026-08-23, `69027b9`) จากเอกสาร scrollspy นั้นเป็นรูปแบบ plate-บวก-แท็บในปัจจุบัน ไม่มี `ClusterEditNav`/`useScrollSpy` บนหน้านี้อีกแล้ว — ไฟล์เหล่านั้นยังอยู่บนดิสก์ แต่ผู้เรียกที่เหลืออยู่เพียงรายเดียวคือ `ClusterProfile.tsx` ซึ่งเป็นหน้า cluster ของ persona **cluster-admin** (คนละโมดูล; ดู [business-units](/th/backstage/business-units) และแถว `cluster-admin` ของ source map) เช่นเดียวกัน `DetailsSection.tsx`/`BrandingSection.tsx` (section scrollspy เดิม) ตอนนี้ใช้เฉพาะในหน้า cluster-admin นั้น — `ClusterEdit.tsx` เองไม่ import ทั้งสองอีกต่อไป

`ClusterPlate` อยู่เหนือแท็บและไม่หายไปเมื่อสลับแท็บ: ตัวควบคุมอัปโหลดโลโก้/avatar, identity ที่แก้ไขได้ (name/status/code/alias), metadata ของ audit และ **licence rail** สองเส้น (Business Units, Seats) ที่วาดเป็น `AllocationTicks` — หนึ่ง tick ต่อหนึ่ง licence ไม่ใช่แถบเปอร์เซ็นต์ ใต้ plate มี `TabStrip` แบบ sticky (ปักไว้ใต้ header ของแอปเมื่อ plate เลื่อนพ้นสายตา ซึ่งตอนนั้นจะมี readout `used/cap` แบบกะทัดรัดค่อย ๆ ปรากฏข้างแท็บ) สลับระหว่างเนื้อหาแท็บได้สูงสุดสี่แท็บ: **Licensing** (ค่าเริ่มต้น — สรุป subscription แบบอ่านอย่างเดียวบวกลิงก์ไป License Center), **Business Units**, **Users** และ **Notes** (เฉพาะเจ้าหน้าที่, §4.6; มีเฉพาะ cluster ที่มีอยู่แล้วเมื่อถือ `cluster_note.view` พร้อม badge จำนวนบันทึก) แท็บที่ active สะท้อนใน URL เป็น `?tab=business-units` / `?tab=users` / `?tab=notes` (ลิงก์ `?tab=notes` โดยไม่มี key จะ degrade ไปที่ Licensing เหมือนค่าที่ไม่รู้จัก) (ผ่าน `replace` เพื่อให้การสลับแท็บไม่เพิ่มรายการใน browser history); URL เปล่าที่ไม่มี `?tab=` หมายถึง Licensing ไม่มีแท็บ "Details"/"Branding"/"Overview" แยกต่างหากอีกแล้ว — field เหล่านั้นอยู่ใน header ของ plate โดยตรง มองเห็นเสมอไม่ว่าแท็บใดจะเปิดอยู่

ในโหมด create (`isNew = true`) หน้าจะ render เลย์เอาต์สองคอลัมน์แทน: พรีวิว `ClusterDraftPlate` ที่อัปเดตสด (sticky, คอลัมน์ขวาที่ `lg`+) ข้างฟอร์มสองการ์ด (`ClusterCreateForm`) — Identity (code/alias/name) และ **First Quota Licence** (จำนวน BU และวันหมดอายุที่กลายเป็นแถว `tb_cluster_license` เปิดบัญชีของ cluster) ดู §3

มีสถานะ **not-found** เฉพาะที่ render เมื่อ `GET /api-system/clusters/:id` ไม่คืน record (id ผิดหรือถูกลบ): การ์ด `EmptyState` พร้อมปุ่ม "Back to clusters" ซึ่งปิดกั้น shell ของ plate/แท็บทั้งหมดไม่ให้ render ทับข้อมูลที่ว่างเปล่า

## 2. `ClusterManagement` — หน้า list (`/clusters`)

### 2.1 Layout

หน้า render ภายใน `Layout` พร้อม `PageHeader` (title "Cluster Management" / subtitle) และแถว action ที่มีปุ่ม **Export** และ **Add Cluster** ใต้ header เป็นแถบ **Fleet Capacity** (§2.1a) จากนั้นเป็นแถวค้นหาและ filter: `Input` ค้นหาแบบ debounce (400 ms) ทางซ้าย และตัวเปิด Sheet **Filters** ทางขวา (แสดง badge จำนวน filter ที่ active เมื่อมี filter ใด ๆ ถูกตั้ง) chip ของ filter ที่ active ปรากฏเป็นแถบใต้แถวค้นหาเมื่อมี filter ใด active พื้นที่เนื้อหาหลักคือ `DataTable` ในโหมด server-side พร้อม pagination โดยคอลัมน์ต้นทางถูกตรึงเมื่อเลื่อนแนวนอน (`stickyLeftColumns` เป็น 3 เมื่อแสดงคอลัมน์ checkbox สำหรับเลือก bulk มิฉะนั้นเป็น 2) **ต่ำกว่า viewport 1340 px ตาราง render เป็นการ์ดหนึ่งใบต่อ cluster** (`mobileBreakpoint="(min-width: 1340px)"`, 2026-11): ตารางต้องการประมาณ 1005 px ซึ่งการ์ดจะได้ก็ต่อเมื่อ viewport ตั้งแต่ 1340 px ขณะ sidebar เปิดอยู่; sidebar ที่ยุบระหว่าง 1180 ถึง 1339 px ก็ยังได้การ์ด

คอลัมน์ตามลำดับ (ตรวจซ้ำ 2026-12-02): checkbox สำหรับเลือกแบบ optional (§2.6), **Name** (chip `BrandMark` avatar/ตัวย่อขนาดเล็ก + ลิงก์หลัก; **ไม่มีคอลัมน์ Code แยกอีกแล้ว** — code เป็นบรรทัดที่สองแบบ monospace สีจางใต้ชื่อ และบรรทัดนั้น **ไม่ถูกวาดเมื่อ code เท่ากับ name** (trim แล้ว ไม่สนตัวพิมพ์เล็กใหญ่) เช่น `TEST-CLUSTER` / `TEST-CLUSTER`; badge `Deleted` สีแดงต่อท้ายเมื่อ `deleted_at` ไม่เป็น null — tooltip "Deleted by &lt;name&gt;" เมื่อมี `deleted_by_name`), **Status** (จุดเล็ก + ข้อความสีจางสำหรับ Active, ข้อความตัวหนาสำหรับ Inactive — สีสงวนไว้สำหรับสถานะผิดปกติ ไม่ใช่ badge ทึบทุกแถว), **Business Units** (`bu_count`/`bu` — แถบ `CapacityMeter` โหมด `finite`: `bu_used / bu_cap`, cap `0` อ่านเป็นศูนย์ไม่ใช่ไม่จำกัด, เรียงลำดับได้ — เรียงตาม `bu_used` ซึ่ง resolve ฝั่ง server เทียบกับ view join ไม่ใช่ cap), **Quota Expires** (`bu_cap_end_date` — เรียงลำดับได้, NULLS LAST ทั้งสองทิศทาง; แสดง "No expiry" สำหรับ sentinel แบบถาวร, "—" เมื่อไม่มี licence ที่ครอบคลุมเลย, มิฉะนั้นเป็นวันที่ `YYYY-MM-DD` ธรรมดา), **Users** (`user_count` — แถบ `CapacityMeter` เทียบกับ `total_max_license_users`, `finite`: `null`/ไม่มี/0 อ่านเป็น 0 ที่นั่งและเกินโควตา ไม่ใช่ `∞` อีกต่อไป; เรียงลำดับได้ด้วย `users_count`) จากนั้นเป็น `auditColumns()` ที่ใช้ร่วมกัน (Created; Updated ซึ่งถูกระงับเมื่อเท่ากับ Created — ทั้งสอง render น้ำหนักภาพเบากว่า Name/Users หนึ่งระดับ) และคอลัมน์ **Deleted By** แบบมีเงื่อนไข (เฉพาะเมื่อ filter "Show soft-deleted" เปิด) คอลัมน์สุดท้ายเป็น `DropdownMenu` ปุ่มไอคอนแคบสำหรับ row action

**ไม่มีคอลัมน์ thumbnail โลโก้โดยเฉพาะอีกแล้ว** (ถอดออกเมื่อมีแถบ Fleet Capacity ก่อน sync 2026-07-29) — แต่เซลล์ Name เองตอนนี้มี `BrandMark` avatar ขนาดเล็กข้างลิงก์ เพิ่มมาพร้อมชุดคอลัมน์ปัจจุบัน โลโก้/avatar ขนาดเต็มของ cluster ดูได้บนหน้า edit ของมันเอง (header `ClusterPlate`) และตัวควบคุมอัปโหลด Branding ที่นั่น

**สีระดับแถวสงวนไว้สำหรับความผิดปกติ** แถบ `CapacityMeter` ทั้งสอง (Business Units, Users — ตอนนี้ทั้งคู่ถูกส่ง `finite` ดังนั้น cap 0 อ่านเป็น "n / 0" และเกินโควตา ไม่เคย "ไม่จำกัด") render fill สีเทากลางเมื่อยังมี headroom ปกติ, สีเหลืองอำพันเมื่อ ≥ 90% ของ cap แบบ finite (ต่อท้าย tag "NEAR" ในบรรทัด) และสีแดงเมื่อถึง/เกิน 100% — ตรงกับ threshold `ok`/`warn`/`over` เดียวกับที่ใช้ทุกที่ที่วาดความจุ licence (`../carmen-backstage/src/utils/capacity.ts`, `NEAR = 0.9`)

### 2.1a แถบ Fleet Capacity

การ์ด `FleetCapacity` อยู่ระหว่าง header กับแถวค้นหา โดยอ่านจาก **endpoint สรุปเฉพาะที่ไม่ถูก filter** — `clusterService.getFleetSummary()` → `GET /api-system/clusters/summary` — ไม่ใช่จากหน้าของแถวที่ fetch มาในเครื่อง endpoint นี้ไม่รับ param `search`/`advance` ดังนั้นตัวเลขของแถบจึงอธิบาย fleet ทั้งหมดเสมอและไม่เลื่อนไหลตามที่ผู้ใช้พิมพ์ในช่องค้นหา (บั๊กที่แก้โดย commit `42a0fac`, "แถบ Fleet capacity เลิกเดินตามช่องค้นหา") โดยแสดง:

- แถบ `CapacityGauge` สองแถบ — **Business units** และ **Users** ทั้งคู่ในโหมด `finite` ตั้งแต่ 2026-10 (`bu.used`/`bu.cap` และ `users.used`/`users.cap` ทั้ง fleet; gauge ของ Users ถูกส่ง `cap={summary.users.cap ?? 0}`) helper `uncappedNote` ยังคง render บรรทัด "N clusters with no cap" หาก summary รายงาน cluster เช่นนั้น แต่ตั้งแต่ backend `b2e572173` ค่า `uncapped_count` และ `uncapped_used` ของ fleet summary **เป็น 0 เสมอ** คงไว้เพื่อความเข้ากันได้ของ contract เท่านั้น: seat pool 0 หมายถึงศูนย์ที่นั่ง และโควตา BU 0 หมายถึงไม่มี licence ที่ครอบคลุม จึงไม่มี cluster ใดถูกนับเป็น uncapped และโน้ตนั้นไม่ควรปรากฏเลย
- สถิติธรรมดาสี่ตัว: **Clusters** (ทั้งหมด), **Active**, **Near limit** (สีเหลืองอำพัน, จำนวน cluster ที่ ≥ 90% ของ cap ตัวใดตัวหนึ่ง) และ **Quota expiring** (สีเหลืองอำพัน, จำนวน cluster ที่ *licence โควตา BU ที่ชนะ* หมดอายุภายใน 30 วัน — เป็นมิติคนละอย่างกับ Near limit และกับ `bu_cap = 0` ซึ่งหมายถึง "ไม่มี licence เลย" ไม่ใช่ "ใกล้หมดอายุ"; การหมดอายุของ seat/subscription ไม่ถูกนับที่นี่)
- สถิติ **Quota expiring** คลิกได้เมื่อไม่เป็นศูนย์: การคลิกจะ toggle marker advance-filter `bu_quota_expiring_soon` (resolve ทั้งหมดฝั่ง server เทียบกับ view `v_cluster_bu_cap` — frontend ไม่มีสำเนากฎ "licence ใดชนะ, เหลือกี่วัน") และไฮไลต์สถิตินั้นเป็น active filter นี้ เช่นเดียวกับตัวอื่น ถูกบันทึกลง `localStorage` (`filter_clusters_quota_expiring`) และถูกล้างโดย **Clear All Filters**
- **การจัดการเมื่อล้มเหลว:** การโหลดครั้งแรกที่ล้มเหลวแสดง "Capacity unavailable"; การโหลดที่ล้มเหลว *หลัง* เคยสำเร็จมาก่อนจะคงตัวเลขเก่าไว้ให้เห็น (หรี่ลง พร้อมสัญญาณ "couldn't refresh") แทนที่จะค้างที่ spinner หรือแกล้งทำเป็นว่าเป็นค่าปัจจุบัน (แก้โดย commit `f7944bc`)

### 2.2 Filters (panel แบบ Sheet)

การคลิก **Filters** เปิด Sheet ด้านขวา มี filter สองกลุ่มที่เชื่อมไว้:

- **Status** — ปุ่ม toggle สองปุ่ม: **Active** (`is_active = true`) และ **Inactive** (`is_active = false`) สองปุ่มสลับแยกกันได้; เมื่อ active ทั้งคู่หรือปิดทั้งคู่ จะไม่ใช้เงื่อนไข `is_active` ลิงก์ **Clear** ปรากฏใน header ของกลุ่มเมื่อมีค่า status ใดถูกเลือก
- **Deleted** — checkbox ชื่อ "Show soft-deleted clusters" เมื่อปิด (ค่าเริ่มต้น) query จะต่อท้าย `deleted_at: null`; เมื่อเปิด แถวที่ถูก soft-delete จะโผล่พร้อม badge `Deleted` สีแดงในเซลล์ `name` และคอลัมน์ audit `Deleted By` แบบมีเงื่อนไขจะถูกต่อท้ายใน `DataTable`

filter **Quota expiring** (§2.1a) ไม่ได้อยู่ใน Sheet นี้ — toggle จากสถิติของแถบ Fleet Capacity เอง หรือเปิดด้วยลิงก์ `?filter=quota-expiring` (ใหม่ 2026-11 ใช้โดยแถบ attention ของ [Dashboard](/th/backstage/dashboard)) การส่งต่อนั้นล้างการค้นหา, filter status, toggle deleted และหน้าที่เก็บไว้ เพื่อให้ list แสดง cluster ตรงตามที่ตัวเลขอธิบาย — แต่ยังนับเข้า badge ของ filter ที่ active และแถบ chip และ **Clear All Filters** ก็ล้างมันด้วย (การแก้ความสอดคล้องโดยเจตนา: สิ่งที่อยู่บนหน้าจอต้องเท่ากับสิ่งที่ส่งไป API)

เมื่อมี filter ใด active ปุ่ม **Clear All Filters** จะปรากฏที่ท้าย Sheet และ chip ของ filter ที่ active ปรากฏในแถบใต้แถวค้นหา แต่ละอันมีปุ่มลบในตัว

### 2.3 Header actions

- **Export** — export CSV ฝั่ง client (`generateCSV`/`downloadCSV`) คอลัมน์: `Code`, `Name`, `Alias`, `Status`, **`BU Quota`** (`bu_cap`), **`Quota Expires`** (`bu_cap_end_date`, sentinel แบบถาวรถูกแปลงเป็นข้อความ "No expiry" ก่อน export — ไม่เคยเป็นวันที่ 2099 ดิบ), `Users` (`users_count`), `Max Licensed Users` (`total_max_license_users`), `Created`/`Created By`, `Updated`/`Updated By` ชื่อไฟล์: `clusters-<YYYY-MM-DD>.csv` ถูก disable ขณะโหลดหรือเมื่อตารางว่าง **`Max Licensed BUs`/`max_license_bu` ไม่ใช่คอลัมน์อีกต่อไป** — คู่ `bu_cap`/`bu_cap_end_date` ที่ได้จาก ledger มาแทน
- **Add Cluster** — นำทางไป `/clusters/new` ครอบด้วย `<Can permission="cluster.create">` ปุ่ม Add Cluster ใน **empty-state** (แสดงเมื่อตารางไม่มีแถว) **ก็** ครอบด้วย `<Can permission="cluster.create">` เช่นกัน (`ClusterManagement.tsx` บรรทัด 670–671) — หน้านี้ฉบับก่อนเคยระบุว่าปุ่ม empty-state ไม่มี gate และ session ที่มีแค่ `cluster.read` เข้าถึงได้; ไม่เป็นจริง และ session นั้นไม่เคยเห็นปุ่มนี้ route guard `cluster.create` บน `/clusters/new` ยังคงเป็นชั้นที่สองเสมอ

ไม่มี action Hard Delete ที่ใดในการจัดการ cluster — เมนู row action มีเพียง Edit, View History และ Delete (soft) ไม่มี endpoint hard-delete ถูกเรียกจาก UI ของ clusters

### 2.4 Row actions

แต่ละแถวมี `DropdownMenu` (ปุ่มไอคอน ⋯) ที่มีสูงสุดสามรายการ แต่ละรายการอยู่หลัง **gate `<Can>` แบบ cluster-scoped** (`clusterId={row.original.id}` — ดู [Permissions](/th/backstage/clusters/permissions) §3):

- **Edit** — `<Can permission="cluster.update" clusterId={row.original.id}>`; นำทางไป `/clusters/:id/edit`
- **View History** — `<Can permission="activity_log.read" clusterId={row.original.id}>` — **ใหม่ตั้งแต่ sync ครั้งก่อน** เปิด `ActivityTrailSheet` ที่ใช้ร่วมกัน (หนึ่ง instance สำหรับทั้งตาราง, `entityId` ถูกสลับต่อแถวผ่าน `activityTrail.openFor(id)` แทนที่จะ mount ต่อแถว) แสดงประวัติการเปลี่ยนแปลงของ cluster นี้ การบันทึกประวัติการเปลี่ยนแปลงเริ่มเมื่อ `2026-08-31` เท่านั้น (`AUDIT_RECORDING_STARTED_ON_PHASE_2` — cluster ที่สร้างก่อนวันนั้นจะแสดง timeline ว่าง แทนที่จะสื่อว่า "ไม่เคยถูกแก้ไข")
- **Delete** — `<Can permission="cluster.delete" clusterId={row.original.id}>`; เรียก `handleDelete(id)` ถ้า `bu_count > 0` ของ cluster การคลิกจะถูกบล็อกฝั่ง client ด้วย error toast ("Can't delete `<name>`… it still has N business unit(s)…") และ **ไม่** เปิด `ConfirmDialog` — การลบ cluster ไม่ cascade ไปยัง BU ของมันที่ backend มิฉะนั้นจะเปิด `ConfirmDialog` Soft Delete Cluster (§5.4); เมื่อยืนยัน `DELETE /api-system/clusters/:id` (soft delete)

session ที่ grant ไม่ครอบคลุมทั้งสาม key สำหรับ cluster ใด ๆ จะเห็น dropdown ว่างสำหรับแถวนั้น

### 2.5 Audit columns

ไม่เปลี่ยนจาก sync ครั้งก่อน: object `audit` แบบ nested ของ API ถูกอ่านผ่าน helper `normalizeAudit()` ที่ใช้ร่วมกัน (`../carmen-backstage/src/utils/audit.ts`) ซึ่งรองรับทั้ง shape แบบ nested และแบบ flat เก่า (flat ชนะเมื่อมีอยู่) คอลัมน์ Created และ Updated render `at` + `by_name`; Updated ถูกระงับเมื่อเท่ากับ Created คอลัมน์ที่สาม **Deleted By** จะถูกต่อท้ายเฉพาะเมื่อ filter "Show soft-deleted clusters" เปิด ทุก timestamp จัดรูปแบบตาม timezone ท้องถิ่นของเบราว์เซอร์

### 2.6 Bulk delete (ใหม่ 2026-11)

session ที่ถือ `cluster.delete` (ตรวจโดยไม่มี cluster จึงเป็น union ของ grant ของ session) จะได้คอลัมน์ checkbox แถวที่เลือกในหน้าปัจจุบันแสดง `BulkSelectionBar` พร้อมจำนวนที่ข้าม; **Delete** เปิด `BulkDeleteDialog` แถวที่ถูก soft-delete แล้วจะถูกข้าม และ **cluster ใดที่ยังมี business unit** ("has N business units") ก็ถูกข้ามด้วย ตรงกับ guard การลบแถวเดี่ยวใน §2.4 แถวที่เหลือถูกลบด้วย `DELETE /api-system/clusters/:id` หนึ่งครั้งต่อแถว (`Promise.allSettled`) และ toast รายงานว่าลบทั้งหมด ล้มเหลวทั้งหมด หรือสำเร็จบางส่วน การเลือกจะถูกล้างเมื่อหน้า, ขนาดหน้า, การค้นหา, การเรียงลำดับหรือ filter เปลี่ยน

## 3. `ClusterEdit` — โหมด create (`/clusters/new`)

**เขียนใหม่** (commit `50386b9`, "แผ่นป้ายร่างพรีวิวสด + แยกฟอร์มเป็น 2 section") เพื่อกำหนดให้ต้องมี licence โควตา BU เปิดบัญชีของ cluster ตอนสร้าง และแสดงพรีวิวสดข้างฟอร์ม แทนที่จะเป็น banner ใน header เหนือฟอร์ม

เลย์เอาต์: `BackLink` กลับไป list จากนั้นเป็น grid สองคอลัมน์ตั้งแต่ `lg` ขึ้นไป — ฟอร์มทางซ้าย (ลำดับ DOM มาก่อน จึงซ้อนอยู่เหนือพรีวิวบนหน้าจอแคบ), พรีวิว `ClusterDraftPlate` แบบ sticky ทางขวา พรีวิววาดตัวย่อ `BrandMark` ของ cluster (จาก `code` โดย fallback เป็น `name` ขณะที่ `code` ยังไม่ถูกต้อง), name/status/code/alias ตรงตามที่พิมพ์ และ — แทนที่จะเป็น licence rail สองเส้นของ edit plate — **Business units** tick-strip เส้นเดียวที่แสดงจำนวน `licensed_bus` เป็น licence ที่ออกแล้วแต่ยังไม่ใช้ (tick สีเทากลาง ไม่ใช่สีเขียว "ใช้งานอยู่") พร้อมโน้ตระบุว่าหมดอายุเมื่อใด หรือ "Never expires" หรือ (ขณะที่ field ยังว่าง) "No quota yet"

ฟอร์มเป็นสองการ์ด:

| การ์ด | Field | จำเป็น | หมายเหตุ |
|---|---|---|---|
| **Identity** | `code` (text, mono), `alias_name` (text, สูงสุด 3 ตัวอักษร), `name` (text) | `code`*, `name`* | สาม field เดิม; ตอนนี้จัดอยู่แถวเดียวแทนการซ้อนเรียงกัน |
| **First Quota Licence** | `licensed_bus` (number, min 1), `license_end_date` (date, min = วันนี้), **Never expires** (checkbox) | `licensed_bus`*, `license_end_date`* เว้นแต่ติ๊ก "Never expires" | **ใหม่** ค่านี้กลายเป็นแถว `tb_cluster_license` แรกของ cluster — ดู [Data Model](/th/backstage/clusters/data-model) §2.4 input วันที่ยังคง mount อยู่และเพียงแค่ disable เมื่อติ๊ก "Never expires" (เพื่อไม่ให้การติ๊ก checkbox ดึง field ออกจากใต้เมาส์) |

**ไม่มี field `max_license_bu` และไม่มี checkbox `is_active` บนฟอร์ม create อีกแล้ว** — status เริ่มต้นเป็น Active และตั้งจาก `StatusToggle` ของ draft plate ไม่ใช่ checkbox ในฟอร์ม Branding ยังไม่เป็นส่วนของฟอร์ม create — endpoint อัปโหลดต้องใช้ cluster id ตัวควบคุมโลโก้/avatar จึงปรากฏเมื่อ record มีอยู่แล้วเท่านั้น

เมื่อ submit หน้าจะสร้าง payload เป็น `{ code, name, alias_name, is_active, initial_license: { licensed_bus: Number(licensed_bus), end_date: <PERPETUAL_END_DATE or the chosen date, end-of-day> } }` และเรียก `POST /api-system/clusters` ป้ายปุ่ม submit: **Create Cluster** เมื่อสำเร็จ หาก response มี `id` จะนำทางไป `/clusters/:id/edit` ด้วย `{ replace: true }` หากไม่มี `id` กลับมาจะนำทางไป `/clusters` **Cancel** (ปุ่มสไตล์ ghost ไม่ใช่ outline — หน้านี้มี accent เพียงหนึ่งเดียว) นำทางไป `/clusters` โดยไม่เรียก API

## 4. `ClusterEdit` — โหมด view/edit (`/clusters/:id/edit`)

`canEdit = !isNew && hasPermission('cluster.update', { clusterId: id })` คำนวณครั้งเดียวแล้วส่งต่อลงไป; ทุก field/action ใน plate และทุกเนื้อหาแท็บถูก disable หรือซ่อนตาม boolean ตัวเดียวนี้ — ยังไม่มี toggle Edit ระดับหน้า พฤติกรรมของ `PageHeader`/back-link ถูกพับรวมเข้าไปใน plate เองแล้ว (§4.1) แทนที่จะเป็นแถว header แยก; ช่อง `headerAction` ข้าง back-link มีปุ่ม **View History** (`<Can permission="activity_log.read" clusterId={id}>`, pattern `ActivityTrailSheet` เดียวกับหน้า list โดยใช้วันที่คงที่ `2026-08-31` เป็นค่าคงที่เริ่มบันทึกของ cluster นี้เอง)

### 4.1 `ClusterPlate` — header identity ที่คงอยู่ตลอด

มาแทนสี่พื้นผิวที่ซ้อนกันใน sync ครั้งก่อน (hero card, section Details, section Branding และ nav ของ scrollspy) ด้วยการ์ดเดียวที่ไม่ออกจากหน้าจอขณะเปิดแท็บ:

- **พื้นที่ซ้าย/หลัก:** ตัวควบคุมอัปโหลดโลโก้ (`shape="rect"`) และ avatar (`shape="square"`) แบบกะทัดรัดวางเคียงกัน (ผ่าน `BrandingImageUpload`, โหมด `compact`) — การคลิกอันใดอันหนึ่งเปิด file picker โดยตรง; ไม่มีแท็บ "Branding" แยกอีกแล้ว ข้างเครื่องหมายเหล่านั้น: **ชื่อ** cluster เป็น `<h1>` ที่แก้ไขในบรรทัดได้ (คลิกเพื่อแก้, commit เมื่อ blur/Enter, ย้อนกลับเมื่อ Escape — ผ่าน control `HeroName` ที่ใช้ร่วมกัน), badge `StatusToggle` ข้างชื่อ (อยู่นอก heading เพื่อไม่ให้ "Active"/"Inactive" ถูกพับเข้าไปใน accessible name ของ `<h1>`) ที่ toggle `is_active` โดยตรงเมื่อคลิก จากนั้นเป็นแถวของ chip `PlateField` สองตัวสำหรับ **Code**\* และ **Alias** (พฤติกรรมคลิกเพื่อแก้เหมือนกัน แต่ละตัวแสดง validation error ในบรรทัดของตัวเอง) และบรรทัด `AuditMeta` (Created/Updated, ผู้กระทำ + เวลาแบบสัมพัทธ์)
- **พฤติกรรมการอัปโหลด Branding** (`BrandingImageUpload.tsx`, ยังถูกต้องในปัจจุบัน — ส่วนครอบคลุมเรื่องนี้ใน sync ครั้งก่อนถูกย่อจนหายและคืนกลับมาที่นี่): `validate()` ฝั่ง client ปฏิเสธไฟล์ที่ MIME type ไม่ใช่ `image/jpeg`/`image/png`/`image/webp` (รายการ `DEFAULT_ACCEPT`, บรรทัด 10) หรือขนาดเกิน `maxSizeMB` (ค่าเริ่มต้น `5`, บรรทัด 40; ตรวจที่บรรทัด 65 เป็น `file.size > maxSizeMB * 1024 * 1024`) — การปฏิเสธแสดง error toast และ **ไม่เรียก API เลย**; เฉพาะไฟล์ที่ผ่านทั้งสองการตรวจเท่านั้นที่ถึง `onUpload` เมื่ออัปโหลดสำเร็จ `handleUploadLogo`/`handleUploadAvatar` ใน `ClusterEdit.tsx` ตั้ง `logoUrl`/`avatarUrl` โดยตรงจาก presigned URL ที่ endpoint คืนมา และ **ตั้งใจไม่ re-fetch record ของ cluster** — คอมเมนต์ของ handler เองระบุว่าเป็น "so we don't refetch (which would clobber unsaved form edits)" นั่นคือการแก้ไข identity บน plate ที่กำลังทำอยู่และยังไม่ commit จะรอดจากการอัปโหลด branding เมื่อ `canEdit` เป็น `false` ตัวควบคุมจะ render เพียงพรีวิวโดยไม่มี wrapper ปุ่ม/file-input เลย (view-only คลิกไม่ได้) — สำหรับ avatar (square) พรีวิวนั้น fallback เป็นวงกลมตัวย่อ `BrandMark` เมื่อไม่มีรูป และสำหรับโลโก้ (rect) fallback เป็นกล่อง placeholder ขอบเส้นประที่มีไอคอนรูปภาพสีจาง; ทั้งสองกรณีไม่แสดงข้อความ "No logo"/"No avatar" ตรง ๆ (ถ้อยคำนั้นเป็นของ control เวอร์ชันก่อนที่ไม่ใช่ compact ซึ่งหน้านี้ไม่ใช้แล้ว)
- **แถบขวา/สีจาง** (ซ้อนอยู่ด้านล่างบนหน้าจอแคบ, อยู่ข้างกันที่ `lg`+): **licence rail** สองเส้น — **Business units** และ **Seats** — แต่ละเส้นวาดผ่าน `AllocationTicks`: หนึ่ง tick ต่อหนึ่ง licence แทนการเติมเปอร์เซ็นต์ เพราะ "5 จาก 5" เป็นสิ่งที่เห็นได้ทันทีว่าเต็ม ไม่ใช่สิ่งที่ต้องคำนวณจากแถบ 100% ตอนนี้ทั้งสอง rail เป็น finite เสมอ (`LicenceRail` ไม่มี switch `finite` หรือ branch `∞` อีกแล้ว): Business units ใช้ `bu_cap`/`bu_used` พร้อมจำนวนย่อย active/inactive; **Seats ใช้ `users_count` (ผู้ถือที่นั่งตามที่ backend นับ) เทียบกับ `total_max_license_users` โดย cap ที่ไม่มี/เป็น 0 หมายถึง 0 ที่นั่ง** (`toSeatPool()`) และบรรทัดโน้ตของมันคือ "N seats free" โดยไม่มีรูปแบบ "no seat cap"
- **แถบ compact แบบ sticky:** เมื่อ plate เลื่อนพ้นจากใต้ header ของแอป แถบบางที่มีเพียง `TabStrip` (ยังโต้ตอบได้) พร้อม readout `bu.used/bu.cap` · `users.used/users.cap` ที่ค่อย ๆ ปรากฏจะปักอยู่ใต้ header — เพื่อให้ headroom ของ licence ยังมองเห็นโดยไม่ต้องกินพื้นที่ viewport หนึ่งในสามถาวรด้วย plate เต็ม

field Details/Branding ทั้งหมดที่ scrollspy 5 section ก่อนหน้านี้เปิดเผยเป็น section แยกอยู่ที่นี่แล้ว: ไม่มีเนื้อหาแท็บ "Details" หรือ "Branding" โดยเฉพาะ

### 4.2 แท็บ Licensing (ค่าเริ่มต้น, ไม่มี `?tab=`)

การ์ดใบเดียวชื่อ "Subscriptions" ที่มีปุ่ม **Manage licences** (outline, ลิงก์ไป `/licenses/:id#quota` — anchor โควตา BU ของ License Center ซึ่งอยู่นอกขอบเขตโมดูลนี้) ใน header และใต้นั้นเป็น `SubscriptionCard` แบบฝังอ่านอย่างเดียว (prop `embedded` — ไม่มี chrome ของการ์ดเอง พับรวมเข้าในการ์ดใบนี้) `SubscriptionCard` render **ไม่มีอะไรเลย** และไม่ยิง request สำหรับ session ที่ไม่มี `subscription.read` — parent ซ่อนเส้นขอบ/พื้นที่ว่างทั้งหมด (`empty:hidden`) แทนที่จะแสดงเส้นบางทับเนื้อหาว่าง badge BU ของแต่ละแถว subscription ตอนนี้แสดง **ชื่อ** BU (fallback เป็น code ซึ่งย้ายไปอยู่ใน tooltip) — cluster หนึ่งมีหลาย BU และ BU หนึ่งถือได้หลายสัญญา ดังนั้น "BU ไหนมีสัญญาไหน" คือสิ่งที่การ์ดนี้ตอบ ตั้งแต่ 2026-11 แต่ละแถวแสดง **License Modules** ของ subscription (ชื่อโมดูล) แทนจำนวน feature; ตัวเลขอย่าง "98 features" ไม่บอกอะไรเกี่ยวกับสิ่งที่สัญญาซื้อ เฉพาะเมื่อ gateway ไม่ส่ง `groups` มาเท่านั้นแถวจึง fallback เป็นจำนวน feature ไม่มี UI แก้ไขโควตา BU บนหน้านี้อีกแล้ว — การซื้อหรือยกเลิก licence โควตา BU ทำได้เฉพาะใน License Center

### 4.3 แท็บ Business Units

ตารางที่ filter/เรียงฝั่ง client (`TableToolbar` ค้นหา + filter toggle Active/Inactive; ตั้งแต่ PR #292 header **Code**/**Name**/**Status** เป็นปุ่ม `SortableTableHead` — `src/components/SortableTableHead.tsx` ไอคอนลูกศรเดียวกับที่ `DataTable` ใช้ วนรอบ ไม่เรียง → asc → desc → ไม่เรียง ผ่าน `cycleSort`/`sortRows` จาก `src/utils/tableSort.ts` ซึ่งย้ายออกจาก `clusterEdit/` ใน PR นั้นเพื่อให้ตารางดิบของหน้า edit BU ใช้ร่วมได้) บนทุกแถว `tb_business_unit` ที่ `cluster_id` ตรงกับ cluster นี้ (fetch ด้วย `fetchAllBusinessUnits({ clusterId })` — `GET /api-system/business-units` แบ่งหน้าครั้งละ 100 พร้อม filter `cluster_id` ฝั่ง server สูงสุด 1,000 แถว เรียง `code:asc`; การเรียก `perpage=-1` แบบเดิมเลิกใช้แล้วเพราะ gateway ตอบ 400) คอลัมน์: **Code** (outline badge), **Name** (พร้อม badge แดง "Over limit" ต่อท้ายเมื่ออันดับของ BU — ตาม `../carmen-backstage/src/utils/businessUnitRank.ts` ซึ่งตรงกับ `is_hq DESC, created_at ASC, id ASC` ของ `v_cluster_bu_quota` — เกิน `bu_cap` ของ cluster; บวกบรรทัด audit แบบกะทัดรัดที่แสดงผู้กระทำ/คำกริยาล่าสุด), **Status** (ข้อความสีจางสำหรับ Active, badge สำหรับ Inactive) และไอคอน **Edit** ชิดขวา (นำทางไป `/business-units/:buId/edit`)

**ไม่มีคอลัมน์ Users/seat รายต่อ BU อีกแล้ว** — seat pool ตอนนี้เป็นระดับ cluster ทั้งก้อน (§ Data Model §2.5) ไม่ใช่ cap รายต่อ BU จึงไม่มีอะไรที่มีความหมายให้วัดต่อแถวที่นี่ โน้ตเหนือตารางรายงานว่ามี BU กี่รายการที่เกินเส้นโควตาอยู่ขณะนี้เมื่อ `overLimitCount > 0` Action ใน toolbar: ไอคอน **Refresh** และปุ่ม **Add** (`<Can permission="cluster.create">`, unscoped) ที่นำทางไป `/business-units/new?cluster_id=<id>` โดย disable พร้อม tooltip "License limit reached (N/M)" เมื่อ `businessUnits.length >= bu_cap` ยังคงไม่มีปุ่ม Remove/Unlink บนแถว BU

### 4.4 แท็บ Users

ตารางที่ filter ฝั่ง client (pattern `TableToolbar` เดียวกัน: ค้นหาทั้ง name/email/username, filter Active/Inactive) บนแถว `tb_cluster_user` ของ cluster นี้ (hook `useClusterUsers`, `GET /api-system/user/clusters/:id`) เรียงตามชื่อที่แสดงแล้วตามอีเมลเป็นค่าเริ่มต้น และตั้งแต่ PR #292 เรียงใหม่ในหน่วยความจำได้ด้วยการคลิก header **Name**/**Role**/**Status** (`SortableTableHead`, วนรอบเหมือนแท็บ Business Units) คอลัมน์: **checkbox** นำหน้าแบบ optional (render เมื่อ `canEdit` เท่านั้น), **Name** (พร้อมอีเมลพับไว้ในบรรทัดที่สอง — ไม่มีคอลัมน์ Email แยก), **Role** (select `InlineCell` ที่แก้ไขในบรรทัดได้ `admin`/`user` commit ผ่าน `PUT /api-system/user/clusters/:clusterUserId` ทุกครั้งที่เปลี่ยนค่า พร้อม optimistic update ที่ rollback เมื่อล้มเหลว), badge **Status** กึ่งกลาง, **Seat** (ใหม่ ด้านล่าง) และ (เมื่อ `canEdit`) ไอคอน **Remove** (ถังขยะ) ชิดขวารายแถว

**การจัดการ Seat (ใหม่, 2026-10-26/27 — `components/clusterSeat/`, `UsersSection.tsx`)** ตอนนี้หน้านี้ปฏิบัติต่อ seat pool ของ cluster เป็นเรื่องชั้นหนึ่ง:

- **Banner เกินโควตา** (`SeatOverQuotaBanner`) เหนือ toolbar เมื่อ `used > cap` (pool = `users_count` / `total_max_license_users`): ระบุ used, cap และจำนวนที่เกิน; หากผู้ถือที่นั่งที่ปรากฏในรายชื่อสมาชิกมีน้อยกว่า `used` จะเพิ่มบรรทัด "hidden holders" สำหรับส่วนที่เหลือ ("N seat holder(s) are not in this member list (inactive cluster membership). Free their seats from the business unit's Users tab") บรรทัดหลักเตือนว่าขณะที่การบังคับใช้ licence เปิดอยู่ carmen-frontend ไม่สามารถบันทึกสิ่งใดใน business unit ของ cluster นี้ได้
- **คอลัมน์ Seat** (`SeatCell`) ปรากฏเมื่อ backend ส่ง `seat` มาในสมาชิกอย่างน้อยหนึ่งคนเท่านั้น (`hasSeatData`; backend รุ่นเก่าจะแสดง "No seat" ทุกแถว) แต่ละเซลล์เป็น badge **Holds seat** (success) หรือ **No seat** (secondary) ตามด้วย **ชื่อ** BU ของสมาชิก (code อยู่ใน tooltip) เรียงตามชื่อและคั่นด้วยจุลภาค; link ที่ถูก release, inactive หรืออยู่ใน BU ที่ inactive จะถูกทำให้จางและขีดฆ่า โดยมี "released"/"inactive" ใน tooltip
- **filter "Seat holders only"** ข้าง Active/Inactive (เฉพาะเมื่อ `hasSeatData` เช่นกัน); เหมือน filter อื่น มันล้างการเลือกแถว
- **ปุ่ม Release / Restore** (`SeatActions`, render เมื่อ `canEdit`): **Release** แสดงเมื่อสมาชิกถือที่นั่ง, **Restore** เมื่อ link อย่างน้อยหนึ่งอันของเขาถูก release ทั้งสองเปิด `ConfirmDialog` (Release ใช้สไตล์ destructive และเพิ่มคำเตือน self-release เมื่อเป้าหมายคือผู้ใช้ที่ sign-in อยู่) **Release** เรียก `POST /api-system/clusters/:id/users/:userId/seat/release`: ทุก link ที่ active ของผู้ใช้ใน BU ของ cluster (ไม่สนสถานะ BU) ถูกตั้ง `is_active = false` และประทับ `seat_released_at` **Restore** เรียก `.../seat/restore`: เฉพาะ link ที่ถูกประทับตราเท่านั้นที่ถูก re-activate, link ที่เข้า BU ที่ inactive หรือของผู้ใช้ที่ inactive ถูกข้าม และ pool ที่เต็มตอบ 403 `SEAT_LIMIT_REACHED` — toast จะรายงาน used/cap/adding การ release ที่ไม่แตะ link ใดเลยจะ toast ข้อความ info แทน success หลังเรียกอย่างใดอย่างหนึ่ง หน้าจะ refetch สมาชิก **และ** meta ของ cluster (`refreshClusterMeta` ซึ่งตั้งใจไม่แตะข้อมูลฟอร์มที่ยังไม่บันทึกของ plate)
- **อำนาจที่ backend** สอง route ของ seat ไม่มี RBAC key; ผู้เรียกต้องเป็น super admin หรือ cluster admin ของ cluster นั้น (ดู [Permissions](/th/backstage/clusters/permissions) §9) ดังนั้นปุ่มอาจแสดงให้ผู้ถือ `cluster.update` ที่ไม่ใช่ทั้งสองและล้มเหลวด้วย 403
- เหตุการณ์ release/restore ถูกเขียนลง activity log เป็น `seat.released` / `seat.restored` (`ClusterSeatService.auditSeat`)

badge ของแท็บ Users เองยังคงใช้จำนวน **membership** ขณะที่ rail Seats ของ plate ใช้จำนวนผู้ถือที่นั่ง — ทั้งสองต่างกันได้โดยออกแบบ

**ไม่มีคอลัมน์ Parent Business Unit, select หรือ action bulk "Move to BU" อีกแล้ว** — `tb_cluster_user.parent_bu_id` ถูกถอดออกจากทั้ง schema และ UI (ดู [Data Model](/th/backstage/clusters/data-model) §2.2) แถบ bulk-action (มองเห็นเฉพาะเมื่อ `canEdit` และเลือกอย่างน้อยหนึ่งแถว) ตอนนี้เสนอ action เดียว: **Remove** (destructive, เปิด bulk confirm, §5.3) header มีไอคอน **Refresh** และเมื่อ `canEdit` ปุ่ม **Add User** (เปิด dialog Add User to Cluster, §5.1)

### 4.5 แถบ "Unsaved changes" แบบ sticky

ปรากฏติดอยู่ที่ท้าย viewport (offset ด้วยความกว้างของ sidebar ที่ `md`+/`lg`+, พื้นผิวแบบ iOS-glass ตั้งแต่ commit `cf5bdc6`) เมื่อใดก็ตามที่ `formData !== savedFormData` — นั่นคือมีการแก้ไขที่ยังไม่ commit ของ field identity ใน `ClusterPlate` (name/status/code/alias) การอัปโหลด Branding และ action ของแท็บ Business-Units/Users ถูกบันทึกอิสระและไม่เคย trigger แถบนี้ `Ctrl/⌘+S` trigger **Save Changes** และ `Escape` trigger **Cancel** ผ่าน hook `useGlobalShortcuts` ที่ใช้ร่วมกัน

- **Save Changes** → `PUT /api-system/clusters/:id` พร้อมแนบ `doc_version` ที่โหลดมา (เมื่อมี) — payload ไม่มี field โควตา BU ใด ๆ เลยอีกต่อไป เพราะโควตาอยู่ใน licence ledger เท่านั้น เมื่อสำเร็จ `fetchCluster()` จะ re-fetch record (refresh `doc_version`) เมื่อเกิด `409` version conflict จะแสดง toast "changed by someone else" และโหลด record ใหม่
- **Cancel** → คืน `formData` จาก `savedFormData` และล้าง field error ที่ค้างอยู่ ไม่เรียก API
- hook `useUnsavedChanges` ยังทำงานหากผู้ใช้พยายามนำทางออกขณะมีการเปลี่ยนแปลงค้างอยู่

### 4.6 แท็บ Notes (ใหม่, 2026-10-26)

สมุดบันทึกสำหรับเจ้าหน้าที่เท่านั้นของ cluster: ข้อความอิสระบวกไฟล์แนบสูงสุดห้าไฟล์ต่อบันทึก ไม่เคยมองเห็นโดย tenant และไม่มีใน shell ของ cluster-admin สร้างจากชุด `components/notes/` ที่ไม่ผูกกับเจ้าของ (`NotesSection` และลูก) โดยส่ง `clusterNoteService` เป็น `NotesAdapter` และ `permissions = { view: 'cluster_note.view', manage: 'cluster_note.manage' }`; หน้า edit ของ Business Units ใช้ชุดเดียวกันซ้ำ ([Business Units — UI Screens](/th/backstage/business-units/ui-screens) §4.8)

- **การมองเห็นและวงจรชีวิต** แท็บมีอยู่เฉพาะเมื่อ `!isNew && hasPermission('cluster_note.view', { clusterId: id })` badge จำนวนถูก seed ตอนโหลดหน้าด้วย list request 1 แถว (อ่านเฉพาะ `paginate.total`) และอัปเดตให้ทันสมัยโดย `onTotalChange` ของ `NotesSection` ซึ่งรายงานหลังโหลดจริงเท่านั้น เพื่อให้จำนวนที่ seed ไว้ไม่ถูกเขียนทับด้วยค่า 0 เริ่มต้นของ hook panel mount แบบ lazy เมื่อเปิดครั้งแรก จากนั้นคง mount ไว้แต่ `hidden` เพื่อให้บันทึกที่พิมพ์ค้างหรือ draft ที่กำลังแก้อยู่รอดจากการสลับแท็บ
- **Layout** Timeline ทางซ้าย, panel **All files (N)** ทางขวา (ซ้อนอยู่เหนือ timeline ต่ำกว่า `lg`) timeline โหลดบันทึกหน้าละ 20 รายการพร้อมปุ่ม **Load more**
- **Composer** (เฉพาะเมื่อมี `cluster_note.manage` **และ** `view`): textarea "Write a note…" (⌘/Ctrl+Enter เพื่อส่ง), ตัวควบคุมแนบไฟล์ และการตรวจฝั่ง client — 10 MB ต่อไฟล์, 5 ไฟล์ต่อการเลือกหนึ่งครั้ง (`validatePickedFiles`; ชนิดที่รับ pdf, jpg/png, doc/docx, xls/xlsx — รายการ accept ที่แน่นอนคือ `NOTE_ACCEPT`) server บังคับขีดจำกัด 5 × 10 MB เดียวกัน
- **แต่ละบันทึก** แสดงผู้เขียนและเวลา, เครื่องหมาย **Edited** เมื่อถูกอัปเดต, ไฟล์แนบเป็น chip พร้อมไอคอนชนิดไฟล์ และเมนู ⋯ ที่มี **Edit** และ **Delete** (เฉพาะ manage) บวก **View history** การ Edit ทำในบรรทัด: แก้ข้อความ, ลบไฟล์แนบเดิม, เพิ่มไฟล์ใหม่; Save ส่งเฉพาะ field ที่เปลี่ยนพร้อม `doc_version` ของบันทึก `409` (เวอร์ชันเก่า หรือบันทึกถูกลบไปแล้วระหว่างนั้น) จะแสดง toast "changed by someone else" ที่ใช้ร่วมกันและ refetch list บันทึกจะบันทึกว่างไม่ได้ เว้นแต่ยังมีไฟล์แนบเหลืออย่างน้อยหนึ่งไฟล์
- **ไฟล์** การคลิกไฟล์แนบเรียก `POST .../notes/files/url` (token อยู่ใน body ไม่เคยอยู่ใน path เพื่อไม่ให้ติดใน access log) และเปิด presigned URL ที่คืนมา (ประมาณ 300 วินาที) ในแท็บใหม่; `openNoteFile` เปิดแท็บว่างแบบ synchronous ก่อนเพราะ Safari บล็อก `window.open` หลัง `await` panel **All files** ทางขวารวมไฟล์แนบของทุกบันทึก (`GET .../notes/files`) และ refresh หลังการ create/update/delete/restore ใด ๆ
- **บันทึกที่ถูกลบ** ตัวขยาย **Show deleted notes (N)** ใต้ timeline โหลดบันทึกที่ถูก soft-delete แบบ lazy (`?deleted=true`) แบบอ่านอย่างเดียว พร้อมบอกว่าใครลบ และสำหรับ manager มีปุ่ม **Restore** (`POST .../:noteId/restore`)
- **ประวัติ** **View history** เปิด sheet ที่แสดงทุกเวอร์ชันของบันทึก ใหม่สุดก่อน (`GET .../:noteId/history`) รวมถึงไฟล์แนบที่ถูกลบภายหลัง (ขีดฆ่า ทำเครื่องหมาย removed) ประวัติสร้างจาก activity log จึงย้อนไปได้เท่าที่เริ่มบันทึกเท่านั้น
- **API และ key:** ดู [Permissions](/th/backstage/clusters/permissions) §9 และ [Data Model](/th/backstage/clusters/data-model) §2.6

## 5. Dialogs

### 5.1 Dialog Add User to Cluster

ถูก trigger โดย **Add User** ในแท็บ Users (render เมื่อ `canEdit` เท่านั้น) ค้นหา user pool ส่วนกลาง ([users](/th/backstage/users), `GET /api-system/user`) ด้วย input แบบ debounce 400 ms ข้าม `username`/`email`/`firstname`/`lastname` แบ่งหน้าละ 10 พร้อม load-more แบบ infinite-scroll (ภายใน 40 px จากด้านล่าง) user ที่อยู่ใน cluster นี้แล้วจะถูกตัดออก การเลือก user จะแสดงการ์ดยืนยัน (`username`, `email`, ชื่อเต็ม); กด X บนการ์ดนั้นเพื่อยกเลิกการเลือก

Field หลังเลือก: **Cluster Role** (select, `admin`/`user`, ค่าเริ่มต้น `user`) **ไม่มี field Business Unit อีกแล้ว** — dialog ไม่ถามอีกว่าสมาชิกใหม่สังกัด BU ใด ตรงกับการถอด `parent_bu_id` ปุ่ม **Add User** ถูก disable เมื่อไม่ได้เลือก user, มี request กำลังทำงาน หรือ seat pool รวมของ cluster ถึง cap แล้ว (`userCap != null && userUsed >= userCap` — ตอนนี้เป็นการตรวจระดับ cluster ไม่ใช่รายต่อ BU) เมื่อ submit จะ `POST /api-system/user/clusters` พร้อม body `{ user_id, cluster_id, role, is_active: true }` — ไม่มี `parent_bu_id` ใน payload

### 5.2 ยืนยัน Remove Cluster User (เดี่ยว)

ถูก trigger โดยไอคอน **Trash** ระดับแถวในแท็บ Users ซึ่ง render เฉพาะเมื่อ `canEdit` เป็น `ConfirmDialog` Yes/No แบบง่าย (ไม่ต้องพิมพ์ยืนยัน) คำอธิบายระบุชื่อ user (first/middle/last, fallback เป็น `name` แล้วเป็น `email`) เมื่อยืนยัน `DELETE /api-system/user/clusters/:clusterUserId`; เมื่อสำเร็จ `fetchClusterUsers()` จะ re-fetch

### 5.3 ยืนยัน Remove selected users (bulk)

ถูก trigger โดย action **Remove** แบบ bulk ยิง `DELETE` หนึ่งครั้งต่อ id ที่เลือก (ทำต่อแม้บางรายการล้มเหลว) จากนั้นแสดง toast ผลรวมและล้างการเลือก

### 5.4 ยืนยัน Soft Delete Cluster

ถูก trigger โดย row action **Delete** ของหน้า list และหลังจากผ่าน guard `bu_count > 0` ฝั่ง client แล้วเท่านั้น เป็น `ConfirmDialog` Yes/No แบบง่าย การยืนยันเรียก `DELETE /api-system/clusters/:id` (soft delete) ไม่มี dialog hard-delete สำหรับ cluster ที่ใดใน Platform SPA

## 6. UI state ที่คงไว้

หน้า list เขียน 7 key ลง `localStorage` หน้า `ClusterEdit` ไม่เขียน key `localStorage` ของตัวเอง (การเลือกแท็บอยู่ใน query string ของ URL แทน, §1)

| Key | ชนิดที่เก็บ | สิ่งที่คงไว้ |
|---|---|---|
| `search_clusters` | string | คำค้นปัจจุบัน |
| `page_clusters` | number (string) | หมายเลขหน้าปัจจุบัน (รีเซ็ตเป็น `1` เมื่อ filter หรือการค้นหาเปลี่ยน) |
| `perpage_clusters` | number (string) | จำนวนแถวต่อหน้า |
| `sort_clusters` | string | คอลัมน์/ทิศทางการเรียงปัจจุบัน (ค่าเริ่มต้น `created_at:desc`) |
| `filters_clusters` | JSON array | ค่า filter status ที่ active (เช่น `["true"]`, `["false"]`, `[]`) |
| `filter_clusters_deleted` | JSON boolean | สถานะ toggle "Show soft-deleted clusters" (ค่าเริ่มต้น `false`) |
| `filter_clusters_quota_expiring` | JSON boolean | สถานะ toggle ของสถิติ "Quota expiring" บนแถบ fleet (ค่าเริ่มต้น `false`) — **ใหม่ตั้งแต่ sync 2026-07-29** |

## 7. เครื่องมือสำหรับนักพัฒนา

ทั้ง `ClusterManagement` และ `ClusterEdit` mount `DevDebugSheet` (ปุ่ม action ลอยสำหรับ dev เท่านั้น) ที่เปิดเผย payload ดิบของ API เบื้องหลังหน้า — record ของ cluster, list ของ business-units, list ของ cluster-users และ (บนหน้า edit) response ของประวัติกิจกรรม — พร้อมป้ายสตริง endpoint ที่แน่นอน ไม่ใช่สิ่งที่ผู้ใช้เห็น; มีประโยชน์เมื่อ QA ต้องเทียบสิ่งที่ API คืนจริงกับสิ่งที่หน้า render

## 8. Screenshots

> **TODO:** Screenshot ถูกเลื่อนไปยัง batch screenshot ของ Platform ที่จะมาถึง **หมายเหตุ (2026-09-05):** เลย์เอาต์ของหน้า edit เปลี่ยนอีกครั้งตั้งแต่หมายเหตุการจับภาพครั้งล่าสุด (2026-07-29) — จากเอกสาร scrollspy คอลัมน์เดียวเป็นเลย์เอาต์ plate-บวก-3-แท็บปัจจุบัน (`69027b9`, 2026-08-23) และหน้า create เพิ่มพรีวิว draft สดแบบเคียงข้างกัน (`50386b9`) การจับภาพในอนาคตควรเล็งที่ `ClusterPlate` + `TabStrip` (Licensing/Business Units/Users) และเลย์เอาต์ create สองคอลัมน์ที่อธิบายใน §3–§4 ไม่ใช่เลย์เอาต์เก่าอันใดอันหนึ่ง

## 9. References

- `../carmen-backstage/src/App.tsx` — สาม route ของ cluster พร้อม key `requiredPermission` โดยแต่ละตัวมี `feature="clusters"` ด้วย (ดู [Permissions](/th/backstage/clusters/permissions) §2)
- `../carmen-backstage/src/pages/ClusterManagement.tsx` — หน้า list: แถบ Fleet Capacity, filter (Status + Deleted + Quota-expiring), header action, guard การลบ, เมนู row action ที่ gate ด้วย `<Can>` (Edit / View History / Delete soft), การ map คอลัมน์ audit แบบ nested, `localStorage` 7 key, `DevDebugSheet`
- `../carmen-backstage/src/pages/ClusterEdit.tsx` — ตัวประสานงาน create/edit: `ClusterPlate`/`ClusterDraftPlate`, เนื้อหา 3 แท็บ, optimistic locking ด้วย `doc_version`, dialog Add User (ไม่มี field BU), action Activity Trail ใน header
- `../carmen-backstage/src/pages/clusterManagement/{FleetCapacity,CapacityGauge,CapacityMeter,ClusterCreateForm,ClusterIdentityFields}.tsx`, `../carmen-backstage/src/utils/capacity.ts` — gauge ความจุทั้ง fleet และรายแถว, ฟอร์ม create สองการ์ด
- `../carmen-backstage/src/components/clusterSeat/{SeatCell,SeatActions,SeatOverQuotaBanner,useSeatActions}.ts(x)`, `src/components/notes/*`, `src/services/clusterNoteService.ts`, `src/utils/{seatPool,fetchAllBusinessUnits,fetchAllPages}.ts` — การจัดการ seat และ Notes (§4.4, §4.6)
- `../carmen-backstage/src/pages/clusterEdit/{ClusterPlate,ClusterDraftPlate,PlateField,clusterTabs,useClusterUsers,TableToolbar,BulkActionBar,InlineCell,tableSort}.ts(x)` และ `sections/{BusinessUnitsSection,UsersSection,SubscriptionCard}.tsx` — plate ปัจจุบัน, นิยามแท็บ และ component รายแท็บ `ClusterEditNav.tsx`/`useScrollSpy.ts` และ `sections/{DetailsSection,BrandingSection}.tsx` ยังอยู่บนดิสก์แต่หน้านี้ไม่ import แล้ว — ผู้เรียกเพียงรายเดียวตอนนี้คือ `ClusterProfile.tsx` ของ persona cluster-admin
- `../carmen-backstage/src/utils/businessUnitRank.ts` — `rankBusinessUnits()`/`countOverLimit()` เบื้องหลัง badge "Over limit" ของแท็บ Business Units
- `../carmen-backstage/src/components/activityTrail/{ActivityTrailSheet,useRowActivityTrail}.tsx`, `constants.ts` — sheet ประวัติการเปลี่ยนแปลงที่ใช้ร่วมกันโดยทั้งสองหน้าจอของ cluster
- `../carmen-backstage/src/components/BrandingImageUpload.tsx` — control อัปโหลดที่ใช้ร่วมกัน (โหมด compact บน plate; การตรวจชนิด/ขนาด, รูปทรงพรีวิว rect/square) โลโก้และ avatar ที่อัปโหลดยังถูกย่อขนาดฝั่ง server ก่อนเก็บ (`resizeBrandingImage`, `../carmen-turborepo-backend/apps/backend-gateway/src/common/helpers/branding-image-resize.ts`)
- `../carmen-backstage/src/components/bulkDelete/*`, `src/hooks/useHandoffParam.ts` — bulk delete และการส่งต่อ `?filter=quota-expiring` (§2.6, §2.2)
- ตรวจซ้ำกับ `carmen-backstage` `d0ee59d1` และ `carmen-turborepo-backend` `0439c1646` (2026-12-02)
- `../carmen-backstage/src/services/clusterService.ts` — พื้นผิว API: `GET/POST /api-system/clusters`, `GET /api-system/clusters/summary`, `PUT/DELETE /api-system/clusters/:id`, `POST /api-system/clusters/:id/users/:userId/seat/{release,restore}`, `GET /api-system/user/clusters/:clusterId`, `POST /api-system/clusters/:id/logo`, `POST /api-system/clusters/:id/avatar`
- Cross-links: [clusters](/th/backstage/clusters) (หน้า landing ของโมดูล), [rbac](/th/backstage/rbac) (โมเดล permission เบื้องหลังทุก gate บนหน้าจอเหล่านี้), [users](/th/backstage/users) (user pool ส่วนกลางที่ dialog Add User ค้นหา; เอกสาร `tb_cluster_user`), [business-units](/th/backstage/business-units) (flow Add BU แบบ navigate-to-new; FK `cluster_id`), [licenses](/th/backstage/licenses) (License Center — UI ซื้อ/ยกเลิกโควตา BU), [Data Model](/th/backstage/clusters/data-model), [Permissions](/th/backstage/clusters/permissions)

## 10. E2E note

`../carmen-backstage-e2e/tests/clusters/` (7 spec file, ประมาณ 900 บรรทัด) ถูกปรับให้เข้ากับโมเดล plate โดย commit `a5197f4` (2026-09-18, "follow the cluster plate onto the same edit-in-place model") ซึ่งปรับ `pages/ClusterEditPage.ts` ด้วย; หน้านี้ฉบับก่อนเรียก suite ว่าล้าสมัยเพราะยัง assert toggle Edit ระดับหน้า และสิ่งนั้นไม่เป็นจริงแล้วสำหรับ page object ยังมีข้อควรระวังสองข้อ: suite ถูกเขียนก่อนแท็บ Notes และตัวควบคุม seat (ไม่มี spec ใดครอบคลุม) และ `cluster-create.spec.ts` ไม่ได้ถูกตรวจซ้ำที่นี่เทียบกับ field First Quota Licence ที่จำเป็นของฟอร์ม create — ให้อ่านซ้ำก่อนอ้างว่าเป็นหลักฐานของ flow create
