---
title: Business Unit — หน้าจอ UI (UI Screens)
description: BusinessUnitManagement (list) และ BusinessUnitEdit แบบเจ็ดแท็บ — การสร้าง code อัตโนมัติ, ตัวสุ่มชื่อ schema, attachment policy, แท็บ Licenses ที่แยกออกจาก Users และแท็บ Notes สำหรับเจ้าหน้าที่เท่านั้น
published: true
date: 2026-12-02T12:48:32.000Z
tags: book/backstage, business-units, ui
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# Business Unit — UI Screens

> **At a Glance**
> **หน้าจอ:** `BusinessUnitManagement` (list, `/business-units`) &nbsp;·&nbsp; `BusinessUnitEdit` โหมด create (`/business-units/new`) &nbsp;·&nbsp; `BusinessUnitEdit` โหมด edit (`/business-units/:id/edit`) &nbsp;·&nbsp; **เลย์เอาต์หน้า edit — เขียนใหม่เป็นครั้งที่สองตั้งแต่ sync ครั้งก่อน:** การเลื่อนต่อเนื่องแบบ "เอกสารเดียว" (hero + กลุ่มแบบ inline + section ที่พับได้ในหน้าเดียว) ถูกแทนที่ด้วย **เอกสารแบบแท็บ** — General, Location, Formats, Technical, Users, Licenses และ (ใหม่ 2026-10) **Notes** — ภายใต้ hero แบบ `ClusterPlate` ที่ปักไว้ + `TabStrip` ซึ่งเป็น pattern การออกแบบใหม่เดียวกับที่ [clusters](/th/backstage/clusters/ui-screens) ผ่านมา &nbsp;·&nbsp; **การเปลี่ยนแปลงล่าสุด (รอบ 2026-10-27):** แท็บ **Notes** สำหรับเจ้าหน้าที่เท่านั้น (`bu_note.view`/`bu_note.manage`), section **Attachment policy** รายต่อ BU บนแท็บ Technical, `average_per_location` เป็นวิธีคิดต้นทุนที่สาม, ถอด field Per Page format และ re-gate การ์ด Tenant Migration/Seed ด้วย `tenant_migration.*`/`tenant_seed.*` แทน `isSuperAdmin` **การเปลี่ยนพฤติกรรมที่ยืนยันก่อนหน้านี้:** (a) `code` ผู้ใช้ไม่พิมพ์อีกต่อไป — backend สร้างให้; (b) แท็บ Technical มีปุ่มสุ่มชื่อ schema; (c) **Licenses เป็นแท็บของตัวเอง** แยกจาก Users; (d) แท็บ Licenses มีปุ่ม **New subscription** &nbsp;·&nbsp; **Dialog:** Add User to BU · Edit BU User · ยืนยัน Remove BU User · ยืนยัน Soft Delete BU · ยืนยัน Repoint database pool/schema &nbsp;·&nbsp; **การเข้าถึง:** route guard ใช้ `cluster.read` / `cluster.create` / `cluster.update` ซ้ำ ทั้งสามถูก gate ด้วย feature flag `business_units` ด้วย; ปุ่ม Add/Edit/Delete อยู่หลัง gate `<Can>` (ดู [business-units](/th/backstage/business-units) §4) &nbsp;·&nbsp; **UI state ที่คงไว้:** `localStorage` 6 key บน list; แท็บที่ active ของหน้า edit อยู่ใน `?tab=` ไม่ใช่ `localStorage` &nbsp;·&nbsp; **Concurrency:** optimistic lock ด้วย `doc_version` ตอน save

![Business Unit — UI Screens screen](/screenshots/backstage/business-units/ui-screens.png)

![Business Unit — UI Screens form screen](/screenshots/backstage/business-units/ui-screens-form.png)

## 1. Overview

พื้นผิวของ business-unit ใช้รูปแบบสองหน้าจอมาตรฐานของ Platform SPA: หน้า list แบบ `DataTable` ฝั่ง server (`BusinessUnitManagement`) และหน้า create/edit ที่ใช้ร่วมกัน (`BusinessUnitEdit`) หน้า edit ถูกเขียนใหม่ **สองครั้ง** ตั้งแต่โมดูลถูก sync ครั้งล่าสุด: ครั้งแรกจาก `CollapsibleSection` 9 การ์ดที่ขยายตลอดใน grid 2 คอลัมน์ เป็นการเลื่อนต่อเนื่องแบบ "เอกสารเดียว" และจากนั้น — การเปลี่ยนแปลงที่ sync นี้บันทึก — จากการเลื่อนแบบเอกสารเดียวนั้นเป็น **เอกสารแบบ 6 แท็บ** (`dde5787`/`fd087f1`/`c305b61`, 2026-08-31 ถึง 2026-09-01) ตรงกับการออกแบบใหม่ที่ [clusters](/th/backstage/clusters/ui-screens) ได้รับในช่วงเวลาใกล้เคียงกัน ยังไม่มีการแยกโหมด read/edit: boolean `canEdit` ตัวเดียว gate ทุก field ในทุกแท็บ ทุก field, toggle และ section render ฟอร์มที่แก้ไขได้เมื่อ `canEdit` เป็น true และแสดงแบบอ่านอย่างเดียวในกรณีอื่น การเขียนใหม่ทั้งสองครั้งทิ้ง pattern การโต้ตอบหนึ่งไว้ไม่แตะ: แต่ละ field ยัง commit ลง `formData` เมื่อ blur หรือ Enter และย้อนกลับเมื่อ `Escape` ผ่าน control คลิกเพื่อแก้ `InlineField` ที่ใช้ร่วมกัน (`businessUnitEdit/InlineField.tsx` — โหมดอ่านแสดงค่าพร้อมสัญลักษณ์ดินสอ; การคลิกเปิด input ในบรรทัดแบบ autofocus)

แถบ sticky ด้านล่าง (Cancel / Save Changes หรือเพียง Create Business Unit + Cancel ในโหมด create) ปรากฏเมื่อใดก็ตามที่เอกสาร dirty; `Ctrl/⌘+S` บันทึกและ `Escape` ยกเลิกทั้งหน้าผ่าน hook `useGlobalShortcuts` ที่ใช้ร่วมกัน (`components/KeyboardShortcuts.tsx`) — ยืนยันว่ายังเดินสายอยู่ใน source ปัจจุบัน (`BusinessUnitEdit.tsx` บรรทัด 161) ข้อสังเกตสองข้อ ตรวจซ้ำกับ handler ปัจจุบันแทนที่จะยกมาจาก sync ครั้งก่อนโดยไม่ตรวจ: shortcut save เรียก `handleSave()` เฉพาะเมื่อ `canEdit && !saving && (isNew || hasChanges)` และ `handleSave()` ตรวจ `canEdit` ซ้ำเองที่ต้นฟังก์ชัน — ดังนั้นปุ่ม Save ที่ถูก disable เพียงอย่างเดียวไม่ใช่สิ่งเดียวที่กั้นระหว่าง session แบบอ่านอย่างเดียวกับการเขียน เหมือนที่บันทึกไว้ก่อนการเขียนใหม่นี้ shortcut cancel เรียก `handleCancelEdit()` (ย้อนกลับไปยัง snapshot ที่บันทึกล่าสุด ไม่ใช่การนำทาง) เฉพาะเมื่อ `!isNew && hasChanges` — ไม่ทำอะไรในโหมด create และไม่ทำอะไรกับ record ที่มีอยู่และยังสะอาด ซึ่งเป็นข้อสังเกตที่ถ้อยคำของ sync ครั้งก่อนไม่ได้ระบุ

เจ็ดแท็บตามลำดับที่แถบ render (`BU_TAB_IDS`, `businessUnitEdit/BusinessUnitTabs.tsx`):

| แท็บ | เนื้อหา | มองเห็นเมื่อ |
|---|---|---|
| **General** | กลุ่ม Details (Code — อ่านอย่างเดียว, Alias, Cluster, Max users — อ่านอย่างเดียว, Description), section Calculation Settings, การ์ด **Customer** (ใหม่ 2026-11, เฉพาะ BU ที่มีอยู่แล้ว, เฉพาะ session ระดับ backstage ทั้งระบบ), section Branding | เสมอ |
| **Location** | กลุ่ม Hotel (11 field), กลุ่ม Company (11 field + Copy from hotel address), กลุ่ม Tax | เสมอ |
| **Formats** | กลุ่ม Date & time, section Number Formats | เสมอ |
| **Technical** | section Configuration, section **Attachment policy** (ใหม่), section Database Connection (picker ของ pool + schema), การ์ดขั้นสูงสองใบ (Tenant Migrations/Tenant Seed — Interface Entitlement ถูกถอดใน PR #286) | เสมอ (การ์ดขั้นสูง render เนื้อหาเฉพาะเมื่อ `!isNew` และถือ key `*.read` ที่ตรงกัน) |
| **Users** | การ์ด Users | `!isNew` เท่านั้น — แท็บถูกตัดออกจากแถบทั้งหมดขณะสร้าง |
| **Licenses** | แถบสรุป จากนั้น seat licence + subscription, interface licence, การ์ด **Storage quota** (ต้องมี `storage_quota.read` ระดับ backstage ทั้งระบบ) และการ์ด **AI credit** (เฉพาะขณะ `license_ai_credit` เป็น `active`) — ดู §4.9 | `!isNew` เท่านั้น — ถูกตัดออกจากแถบขณะสร้าง |
| **Notes** (ใหม่) | `NotesSection` — timeline ของบันทึกและไฟล์สำหรับเจ้าหน้าที่เท่านั้นของ BU นี้ (§4.8) | `!isNew` **และ** ถือ `bu_note.view` สำหรับ cluster ของ BU (`hasPermission('bu_note.view', { clusterId: savedFormData.cluster_id })` จึงรอให้ BU โหลดก่อน); `?tab=notes` โดยไม่มี key จะถูกเพิกเฉย |

แท็บของ field ถูก resolve โดย `tabForField()` (ตาม prefix: `hotel_*`/`company_*`/`tax_no`/`branch_no` → Location; `timezone`/`*_format` → Formats; `database_pool_id`/`db_schema`/`config*` → Technical; อื่น ๆ ทั้งหมด → General; `name` ไม่คืนแท็บเพราะอยู่ใน header ของหน้า มองเห็นจากทุกแท็บ) เมื่อ Save ไม่ผ่าน validation `tabsWithErrors()` เดินตามลำดับแท็บและกระโดดไปแท็บแรกที่มี field ผิดพลาด และ trigger ของแท็บนั้นแสดงตัวบ่งชี้จุดแดง — ดังนั้นการ save ที่ล้มเหลวบน field `db_schema` ของแท็บ Technical เป็นต้น มองเห็นได้แม้ก่อนผู้ใช้สลับแท็บ แท็บที่ active ลิงก์ตรงได้ผ่าน `?tab=<id>` (รอด reload, bookmark/แชร์ได้); การสลับแท็บเรียก `replace: true` บน URL เพื่อไม่ให้การกระโดดแท็บรบกวนประวัติปุ่ม Back ของเบราว์เซอร์ ค่า `?tab=` ที่ไม่รู้จักหรือไม่มีจะ fallback เป็น General

สาม route ที่ลงทะเบียนถูกป้องกันด้วย key `requiredPermission` ที่ **ใช้ซ้ำจากโมดูล Clusters** — `cluster.read` (list), `cluster.create` (create), `cluster.update` (edit) — **และ ใหม่ตั้งแต่ sync ครั้งก่อน ทั้งสามต้องมี `feature="business_units"`** บน `PrivateRoute` ด้วย (`src/App.tsx`) ตรวจหลัง permission gate ยังไม่มี key `business_unit.*` gate matrix เต็มและข้อควรระวังเรื่องใช้ key ซ้ำอยู่ใน [business-units](/th/backstage/business-units) §4

หมายเหตุ: ไม่มี UI การเปิดใช้โมดูลบนหน้านี้ และไม่สามารถมีได้ — ตาราง join `tb_business_unit_tb_module` และ catalog `tb_module` ถูก drop โดย migration `20260818000000_license_model` (หน้านี้ฉบับก่อนระบุว่า join ยังมีอยู่ใน schema) feature ที่ BU ใช้ได้ถูกตัดสินโดย licence ของมัน แสดงบนแท็บ Licenses

## 2. `BusinessUnitManagement` — หน้า list (`/business-units`)

### 2.1 Layout

หน้า render ภายใน `Layout` พร้อม header สองแถว: แถว title/subtitle ("Business Unit Management" / "Manage business units and departments") และแถว action ที่มีปุ่ม **Export** และ **Add Business Unit** (ป้ายปุ่มย่อเป็น "Add BU" บนหน้าจอเล็ก) ใต้ header เป็นการ์ดสรุป **Overview** (§2.1a) จากนั้นเป็นแถวค้นหาและ filter ภายใน `Card` `DataTable` render ในโหมด server-side พร้อม pagination และคอลัมน์ sticky-left 3 คอลัมน์

**การดีดกลับของหน้าที่เก็บไว้ (PR #298, 2026-09-21)** หมายเลขหน้าคงอยู่ใน `localStorage` (`page_business_units`, §6) และอาจอยู่ยืนกว่าชุดผลลัพธ์ที่มันเคยใช้ได้ — แถวถูกลบ, filter แคบลง, `perpage` เพิ่มขึ้น การเข้าครั้งถัดไปจะขอหน้าที่เกินปลายทาง backend ตอบ `200` พร้อม `data: []` และหน้า render `ListEmptyState` ซึ่งแทนที่ `DataTable` **ทั้งตัว** รวมส่วนท้าย pagination — ไม่เหลือ control ให้กดขณะที่แถบ Overview ด้านบนยังนับแถวอยู่ ตอนนี้ `outOfRangePage(page, perpage, total)` (`src/utils/pageRange.ts`) ตรวจจับกรณีนี้จาก `paginate.total` — เป็นเลขคณิตล้วน ๆ ไม่ใช่ "ได้แถวศูนย์ไหม" ดังนั้น backend ที่ clamp ฝั่ง server ก็ถูกแก้ด้วย — และขอ **หน้าสุดท้ายที่มีแถว** ใหม่ (ไม่ใช่หน้า 1: คนที่ไล่ 12 หน้าของชุดที่หดเหลือ 3 ต้องการหน้า 3) มันไม่ทำงานเมื่อ `perpage: -1`, หน้า 1 และ list ที่ว่างจริง (`total = 0`) ซึ่ง empty state ถูกต้องอยู่แล้ว

### 2.1a แถบ Overview

**เปลี่ยนตั้งแต่ sync ครั้งก่อน:** `BuSummary` ตอนนี้อ่าน endpoint เฉพาะตัวเดียว — `GET /api-system/business-units/summary` (`businessUnitService.getSummary()`) — แทนแนวทางเดิมที่ fetch ทุกอย่างแบบไม่แบ่งหน้าแล้วนับ การ์ดยังแสดงตัวเลขเดิม (total, active, inactive, archived, จำนวน cluster) ด้วยเลย์เอาต์เดิม (ตัวเลขรวมขนาดใหญ่ + โน้ต "across N cluster(s)" ทางซ้าย; แถบสัดส่วน Active/Inactive แบบซ้อนพร้อม legend รวมถึงรายการ legend Archived เฉพาะเมื่อไม่เป็นศูนย์ ทางขวา) การ refresh ที่ล้มเหลวคงตัวเลขล่าสุดที่รู้ไว้บนหน้าจอ (หรี่ลง พร้อมโน้ต "could not refresh") แทนที่จะล้างการ์ดให้ว่าง — pattern แบบ stale-แต่-น่าเชื่อเดียวกับที่ `FleetCapacity` ใช้บน list ของ clusters

### 2.2 Filters (panel แบบ Sheet)

ไม่เปลี่ยนตั้งแต่ sync ครั้งก่อน การคลิก **Filters** เปิด `Sheet` ด้านขวา badge จำนวน filter ที่ active ปรากฏบนปุ่ม Filters เมื่อมี filter ใดถูกตั้ง มี filter สองกลุ่มที่เชื่อมไว้:

- **Status** — ปุ่ม toggle สองปุ่ม: **Active** (`is_active = true`) และ **Inactive** (`is_active = false`) สลับแยกกัน; เมื่อเลือกค่าใดค่าหนึ่งพอดี query จะต่อท้ายเงื่อนไข equality ของ `is_active` และเมื่อเลือกทั้งสองหรือไม่เลือกเลยจะไม่ใช้เงื่อนไข status
- **Deleted** — checkbox ชื่อ "Show soft-deleted business units" เมื่อปิด (ค่าเริ่มต้น) query จะต่อท้าย `deleted_at: null`; เมื่อเปิด แถวที่ถูก soft-delete จะโผล่ในตารางพร้อม badge `Deleted` สีแดงในเซลล์ `name` และคอลัมน์ `Deleted By` แบบมีเงื่อนไขจะถูกต่อท้ายใน `DataTable`

ไม่มีกลุ่ม filter ของ cluster บนหน้า list chip ของ filter ที่ active ปรากฏใต้แถวค้นหาเมื่อมี filter ใดถูกตั้ง แต่ละอันมีปุ่มลบในตัว; ลิงก์ **Clear all** และปุ่ม **Clear All Filters** ที่ท้าย Sheet ต่างล้างทุกอย่างพร้อมกัน

### 2.3 Header actions

- **Export** — export CSV ฝั่ง client (`generateCSV`/`downloadCSV` ไม่เรียก server) ของหน้าแถวที่โหลดอยู่ในปัจจุบัน **คอลัมน์เปลี่ยนตั้งแต่ sync ครั้งก่อน**: `Code`, `Name`, `Alias Name`, `Cluster`, `Status`, `Created At`, `Created By`, `Updated At`, `Updated By` — **คอลัมน์ `Max Licensed Users` หายไปแล้ว** (field เบื้องหลังถูก drop ดู [Data Model](/th/backstage/business-units/data-model) §1) และ Created/Updated ตอนนี้เป็นสี่คอลัมน์แยกกัน (ผ่าน helper `auditCsvFields()` ที่ใช้ร่วมกัน) แทนที่จะเป็นเซลล์ข้อความ "timestamp + name" รวมสองเซลล์ ชื่อไฟล์ไม่เปลี่ยน: `business-units-<YYYY-MM-DD>.csv` `is_active` ถูก map เป็น label ที่แปลแล้วก่อน export เพื่อให้ไฟล์แสดง "Active"/"Inactive" แทน boolean ดิบ
- **Add Business Unit** — นำทางไป `/business-units/new` ครอบด้วย `<Can permission="cluster.create">`

**การแก้ไขพฤติกรรมที่ sync ครั้งก่อนบันทึกไว้:** ปุ่ม Add Business Unit ใน **empty-state** (แสดงเมื่อตารางไม่มีแถวและไม่มีคำค้น) ตอนนี้ครอบด้วย gate `<Can permission="cluster.create">` เดียวกับปุ่มใน header อย่างถูกต้องแล้ว — session ที่มีแค่ `cluster.read` ไม่เห็นปุ่ม Add ที่คลิกได้ซึ่งจะเด้งไปหน้า 403 อีกต่อไป (หน้าของ sync ครั้งก่อนอ้างว่าปุ่มนี้ *ไม่* มี gate; ข้ออ้างนั้นไม่เป็นจริงอีก ไม่ว่าจะเปลี่ยนไปหรือเพียงตรวจผิดมาก่อน — อย่างไรก็ตาม prop `addAction` ของ `ListEmptyState` ถูกครอบด้วย `<Can>` ใน source ปัจจุบัน)

ไม่มีปุ่ม Fetch Keycloak (ความสามารถนั้นมีเฉพาะบน list ของ Users) และไม่มี action Hard Delete ที่ใดในการจัดการ business-unit

### 2.4 Row actions

คอลัมน์ตามลำดับ: `code` (ลิงก์คลิกได้ → หน้า edit), `name` (ลิงก์คลิกได้ → หน้า edit; **ตอนนี้จับคู่กับ avatar `BrandMark` ขนาดเล็ก** — `avatar.url` ของ BU ถ้ามี มิฉะนั้นเป็น token ไม่เกินสามตัวอักษร: **alias** ของ BU เมื่อมี (ใหม่ 2026-11) ไม่เช่นนั้นเป็นตัวย่อที่สร้างจาก code/name โดยตัด prefix `BU-` ของ code หลัง 2026-10-01 ออกก่อน — นำกลับมาในคอลัมน์นี้ด้วยวิธีเดียวกับที่ list ของ clusters เพิ่มกลับมา; badge `Deleted` สีแดงต่อท้ายเมื่อ `deleted_at` ไม่เป็น null), Status (badge `is_active` — ย้ายมาอยู่ถัดจาก Name ก่อน Cluster เพื่อให้สองสิ่งที่ผู้อ่านจับคู่กันจริง ๆ อยู่ด้วยกัน), `cluster_name` (เรียงลำดับฝั่ง server ได้ผ่าน column id `tb_cluster.name`, ตัดข้อความพร้อม tooltip ของ title), `alias_name` (คอลัมน์ **Alias** สีจาง ตัดข้อความ; `-` เมื่อว่าง), Created/Updated (ผ่าน helper `auditColumns()` ที่ใช้ร่วมกัน) และ Deleted By แบบมีเงื่อนไข (เฉพาะเมื่อเปิด "Show soft-deleted") คอลัมน์สุดท้ายเป็นปุ่มไอคอน `DropdownMenu` (⋯) ที่ตอนนี้มี **สามรายการ** ไม่ใช่สอง:

- **Edit** — `<Can permission="cluster.update" clusterId={row.original.cluster_id}>`; นำทางไปหน้า edit
- **View History** — `<Can permission="activity_log.read" clusterId={row.original.cluster_id || UNRESOLVED_CLUSTER_ID}>` (ใหม่ตั้งแต่ sync ครั้งก่อน ตรงกับฟีเจอร์ Activity Trail แบบ cross-cutting ที่เพิ่มทั่ว Platform SPA — ดู [clusters ui-screens](/th/backstage/clusters/ui-screens) §4) — เปิด `ActivityTrailSheet` ที่ใช้ร่วมกันสำหรับ BU นี้
- **Delete** — `<Can permission="cluster.delete" clusterId={row.original.cluster_id}>`; เปิด `ConfirmDialog` Soft Delete BU (§5.4) ยังไม่มี guard เรื่อง dependency ฝั่ง client — BU ลบได้ไม่ว่ามันจะเป็นเจ้าของอะไร

session ที่ grant ไม่ครอบคลุม key เหล่านี้สำหรับ cluster แม่ของ BU ใด ๆ จะเห็น dropdown ว่างสำหรับแถวนั้น ไม่มีตัวเลือก Hard Delete list เรียกเฉพาะ `DELETE /api-system/business-units/:id` (soft delete)

### 2.5 Audit columns

กลไกไม่เปลี่ยนตั้งแต่ sync ครั้งก่อน แต่ตอนนี้เป็นโค้ดที่ใช้ร่วมกัน: ทั้ง `BusinessUnitManagement` และ `BusinessUnitEdit` อ่านทุกค่า audit ผ่าน `normalizeAudit()` (`src/utils/audit.ts`) ซึ่งลอง shape nested `audit.{created,updated,deleted}.{at,id,name,avatar}` ก่อน (`fromNested()`) และ fallback ไป shape flat เก่า (`fromFlat()` — `created_at`/`created_by_name` หรือ `created_by` ฯลฯ) เฉพาะเมื่อค่า nested ไม่มีหรือว่าง รายการ `updated` ถูกรวมเฉพาะเมื่อ record ถูกแก้ไขจริง: `everEdited` เป็น true เมื่อ actor ของ updated มีชื่อ หรือ — หากไม่มีชื่อ — เมื่อ timestamp ต่างจากของ `created`; record ที่ไม่มีทั้งสองถือว่าไม่เคยถูกแก้ไขและเซลล์ Updated ของมันถูกละไว้ (ไม่ใช่การตรวจ `updated_at === created_at` ธรรมดา เพราะ `updated_at` มี default เป็น `now()` ทุกแถว ขณะที่ `updated_by_id` ถูกเขียนเฉพาะเมื่อมีการอัปเดตจริง) คอลัมน์ Created/Updated ของ list มาจาก helper `auditColumns()` ที่ใช้ร่วมกัน แทนตัวจัดรูปแบบเฉพาะหน้า

### 2.6 Bulk delete และ banner alias-conflict (ใหม่ 2026-11)

**Bulk delete** session ที่ถือ `cluster.delete` (ตรวจโดยไม่มี cluster จึงเป็น union ของ grant ของ session) จะได้คอลัมน์ checkbox การเลือกแถวในหน้าปัจจุบันแสดง `BulkSelectionBar`; **Delete** เปิด `BulkDeleteDialog` ซึ่งแสดงรายการสิ่งที่จะถูกลบและสิ่งที่ถูกข้าม (แถวที่ถูก soft-delete แล้วถูกข้ามพร้อมเหตุผล) การลบรัน `DELETE /api-system/business-units/:id` หนึ่งครั้งต่อแถว (`Promise.allSettled`) ดังนั้น toast ผลลัพธ์อาจเป็นลบทั้งหมด ล้มเหลวทั้งหมด หรือสำเร็จบางส่วน การเลือกถูกล้างเมื่อหน้า, ขนาดหน้า, การค้นหา, การเรียงลำดับหรือ filter เปลี่ยน เมนูรายแถวยังตรวจ `cluster.delete` เทียบกับ cluster ของแถวนั้นเอง; backend เป็นผู้ตัดสินสุดท้ายต่อแถว

**Banner alias-conflict** ตอน mount หน้าเรียก `GET /api-system/business-units/alias-conflicts` (`useAliasConflicts`) หาก BU ที่ใช้งานอยู่ใดมี alias ที่ผิดกฎ 1–3 ตัวอักษร หรือใช้ alias ซ้ำกับ BU อื่นใน cluster เดียวกัน `AliasConflictBanner` จะแสดง "N BUs have an alias that needs fixing (longer than 3 characters, or duplicated in the cluster)" พร้อมปุ่ม **View list** ซึ่งตั้ง `?alias=conflicts` และสลับตารางเป็นรายการ conflict ที่มีคอลัมน์ **Needs fixing because** ("Longer than 3 characters", "Trimmed to X, clashes with …" หรือ "Same as …"); แต่ละแถวลิงก์ไปหน้า edit ของ BU **Show all** กลับไปที่ list ปกติ param นี้จะหลุดไปเองเมื่อไม่มี conflict เหลือ request conflict ที่ล้มเหลวจะเงียบ (banner เป็นส่วนเสริม ไม่ใช่ gate)

## 3. `BusinessUnitEdit` — โหมด create (`/business-units/new`)

ในโหมด create (`isNew = true`) title ของหน้าคือ `HeroName` ที่แก้ไขในบรรทัดได้ (ว่าง, placeholder "(unnamed business unit)") และ subtitle คือ "Create a new business unit" แสดงเพียงสี่แท็บ — General, Location, Formats, Technical — เพราะ Users และ Licenses ต้องมี BU อยู่แล้ว (`base.push(...)` สำหรับสองแท็บนั้นมีเงื่อนไข `!isNew`) Branding, การ์ดขั้นสูงทั้งสามใบ, Users และ Licenses เป็นช่อง `null` ทั้งหมดขณะ `isNew`

**ไม่มี field `code` ที่ใดบนฟอร์ม create** PR #279 ถอดออก: แพลตฟอร์มกำหนด `code` เมื่อสร้างแถว (ดู [Data Model](/th/backstage/business-units/data-model) §2.1, `generateBusinessUnitCode()`) และไม่มีอะไรให้ผู้ปฏิบัติพิมพ์หรือตรวจ `code` ยังหลุดจากรายการ field ที่บังคับของ `validateRequired()` — เหลือเพียง `cluster_id` และ `name` ที่จำเป็น

**query parameter `?cluster_id=<id>`:** state ฟอร์มเริ่มต้นอ่าน `searchParams.get('cluster_id') || ''` และ seed `formData.cluster_id` เมื่อมาจาก section Business Units ของ [clusters](/th/backstage/clusters) ผ่าน `/business-units/new?cluster_id=<id>` จะเลือก field Cluster ในกลุ่ม Details ไว้ล่วงหน้า; ผู้ปฏิบัติยังเปลี่ยนได้ก่อนบันทึก

**การตรวจโควตา BU ตอน submit, เปลี่ยนแหล่งที่มาตั้งแต่ sync ครั้งก่อน:** ก่อนเรียก `POST /api-system/business-units` หากตั้ง `cluster_id` ไว้ ฟอร์มจะ fetch cluster นั้นด้วย `GET /api-system/clusters/:id` และอ่าน `cluster.bu_cap` / `cluster.bu_used` (field ของ licence-view จาก Task 7 ที่บันทึกใน [clusters data-model](/th/backstage/clusters/data-model) §2) — **ไม่ใช่** คอลัมน์ `max_license_bu` ที่เลิกใช้แล้วซึ่งหน้าของ sync ครั้งก่อนอธิบาย หาก `buUsed >= buCap` การ submit จะถูกบล็อกด้วย inline error ก่อนเรียก create backend บังคับขีดจำกัดเดียวกันอย่างเป็นทางการ (`createBusinessUnit()` ของ `business-unit.service.ts`) ดังนั้น pre-flight นี้เป็นเพียงข้อความที่เป็นมิตรกว่า ไม่ใช่ gate จริง

**ชื่อซ้ำ (409):** หาก backend ปฏิเสธ create เพราะ BU อื่นที่ยังใช้งานใน cluster เดียวกันมี `name` นี้แล้ว (`BUSINESS_UNIT_ALREADY_EXISTS`, บังคับโดย partial index `business_unit_cluster_name_u` — ดู [Data Model](/th/backstage/business-units/data-model) §2.1) SPA จะส่ง error ไปที่ field `name` โดยเฉพาะ (การตรวจ `isDuplicateName` ใน catch block ของ `doSave()`) แทนที่จะแสดง toast save-failed ทั่วไป เพราะ `name` คือ field ที่ผู้ปฏิบัติต้องเปลี่ยนจริง ๆ

ป้ายปุ่ม submit: **Create Business Unit** (แถบ sticky ด้านล่าง มองเห็นเสมอในโหมด create) เมื่อสำเร็จ หาก response มี `id` จะนำทางไป `/business-units/:id/edit` ด้วย `{ replace: true }` หากไม่มี `id` กลับมาจะนำทางไป `/business-units` **Cancel** นำทางไป `/business-units` โดยไม่เรียก API

## 4. `BusinessUnitEdit` — edit แบบแท็บ (`/business-units/:id/edit`)

`canEdit` (`hasPermission('cluster.update', { clusterId: formData.cluster_id || UNRESOLVED_CLUSTER_ID })` สำหรับ BU ที่มีอยู่) คำนวณครั้งเดียวและส่งผ่านทุกแท็บ; แต่ละ control render แบบแก้ไขได้เมื่อ `canEdit` เป็น true และแบบอ่านอย่างเดียวในกรณีอื่น แถบ identity ที่ปักไว้อยู่เหนือแถบแท็บ: โลโก้/avatar (หรือตัวย่อ/placeholder ของ code), ชื่อ cluster ที่ resolve แล้ว และ badge สถานะที่คลิกได้สองตัว (Active/Inactive, HQ) ที่ toggle `is_active`/`is_hq` โดยตรง (`disabled={!canEdit}`) ชื่อของ BU แก้ผ่าน `HeroName` ในช่อง title ของ `PageHeader` ไม่ใช่ภายในแถบนี้ แถบแท็บเองเป็น sticky (`sticky top-14`/`md:top-16` ตรงกับความสูง header ของ `Layout`) และแสดง chip `code` ของ BU ข้างแท็บเพื่อให้มองเห็นต่อเนื่องหลังแถบ identity เลื่อนพ้นสายตา

### 4.1 แท็บ General

**กลุ่ม Details** — field แบบ inline: **Code** (แสดงแบบอ่านอย่างเดียว, mono; ไม่ใช่ `InlineField` — ไม่มีอะไรให้คลิกเข้าโหมดแก้ไข ดูด้านล่าง), **Alias** (optional, **1–3 ตัวอักษร** — `BU_ALIAS_MAX = 3` ตั้งแต่ 2026-11; ต้อง unique ภายใน cluster ไม่สนตัวพิมพ์เล็กใหญ่ — การชนแสดงบน field เป็น "Another business unit in this cluster already uses this alias" (`aliasTakenError`, backend `BUSINESS_UNIT_ALIAS_TAKEN`); alias ยังเป็น token avatar ของ BU ด้วย), **Cluster** (จำเป็น; `ClusterPicker` ที่ค้นหาฝั่ง server ซึ่งเปิดตรงเข้ารายการค้นหาเมื่อคลิก แทน `<select>` แบบรายการเต็มเดิม), **Max users** (แสดงแบบอ่านอย่างเดียว — ดูด้านล่าง), **Description** (`textarea` สูงสุด 500 ตัวอักษร) `validateRequired()` บังคับเฉพาะ `cluster_id` และ `name` (อย่างหลังอยู่ใน header ของหน้า)

- **Code แก้ไขไม่ได้แล้ว ทั้งตอน create และ edit** แพลตฟอร์มกำหนดให้ตอนสร้างและ backend เพิกเฉยค่าใด ๆ ที่ส่งมาตอน update — `buildPayload()` ลบ `payload.code` โดยไม่มีเงื่อนไขก่อนทุกการ save แถวนี้ปรากฏเฉพาะเมื่อ `!isNew` (BU ที่กำลังสร้างยังไม่มี code ให้แสดง)
- **Max users ไม่ใช่จำนวนเต็มที่พิมพ์ได้อีกต่อไป** ตอนนี้อ่าน `activeSeats` — ผลรวมของทุกแถวที่ active ในปัจจุบันใน ledger `tb_business_unit_license` ของ BU นี้ (`sumActiveLicenses()`) คำนวณใน `BusinessUnitEdit.tsx` และส่งลงมาเป็น prop ไม่ใช่ส่วนของ `formData` บรรทัดคำอธิบายใต้ค่าอ่านว่า "from N active license(s)" แถวนี้ไม่มีสัญลักษณ์คลิกเพื่อแก้ — วิธีเดียวที่จะเปลี่ยนตัวเลขคือเพิ่ม/แก้/ยกเลิกแถว licence บน **แท็บ Licenses** (§4.6)

**section Calculation Settings** (`CollapsibleSection`, `forceOpen`) — อยู่ตำแหน่งเดิมในแท็บ; ตั้งแต่ 2026-11 สอง field ของมันเป็นแถว `InlineField` รูปแบบเดียวกับการ์ด Details (label ซ้าย, ค่าขวา, คลิกเพื่อเลือก) เพื่อให้แท็บ General อ่านเป็นแผ่นข้อมูลจำเพาะแผ่นเดียว และแต่ละ `InlineField` มีขนาดตามข้อมูลที่ถือ: **Calculation Method** (`average`/`fifo`/`average_per_location` — ตัวเลือกที่สาม "Average per location" เพิ่มพร้อม migration `20260928090000`) และ **Default Currency** — `<select>` ที่เติมจาก `GET /api/config/:buCode/currencies` (โหลดแบบ lazy เมื่อรู้ `formData.code` แล้ว เฉพาะ BU ที่มีอยู่) แสดง `code - name` ต่อตัวเลือก (สกุลเงินที่ inactive ต่อท้ายด้วย `(inactive)`) และ fallback เป็น input UUID แบบข้อความอิสระหาก fetch ล้มเหลวหรือยังไม่เริ่ม; id ที่บันทึกไว้แต่ไม่อยู่ในรายการที่ fetch มายังถูกสังเคราะห์เป็นตัวเลือกพิเศษเพื่อให้ค่าไม่ถูกทิ้งเงียบ ๆ ซ่อนทั้งหมดในโหมด create (`showCurrencyField={!isNew}`) เพราะยังไม่มี code ของ BU ให้ fetch สกุลเงิน ในโหมดอ่านอย่างเดียว เมื่อมีข้อมูล `defaultCurrency` (fetch มาพร้อม record ของ BU) panel รายละเอียดสกุลเงินแบบอ่านอย่างเดียว (Code/Name/Symbol/Decimal Places/Description/badge Active) ยัง render ใต้ field — ยืนยันซ้ำว่าไม่เปลี่ยนใน `CalculationSettingsSection.tsx`

**การ์ด Customer** (`BusinessUnitCustomerCard`, ใหม่ 2026-11) — เฉพาะ BU ที่มีอยู่ และเฉพาะเมื่อ record ของ BU มี field `customer` ซึ่ง backend คืนให้เฉพาะผู้เรียกระดับ backstage ทั้งระบบ (session ของ cluster-admin ไม่เห็นการ์ดเลย) แสดง customer ที่เชื่อมโยง (เลข AR, ชื่อ, สถานะ) หรือ "no customer" เมื่อมี `customer.read` จะ mount picker; เมื่อมี `customer.manage` จะมีปุ่ม **Assign / Change / Remove** การ์ดบันทึกด้วยปุ่มของตัวเอง (`PUT`/`DELETE /api-system/backstage/customers/:id/business-units/:buId`) ไม่ผ่าน Save ของ BU; การย้ายไป customer อื่นจะยกเลิกการเชื่อมโยงเดิมก่อนและยืนยันใน dialog ดู [Customers](/th/backstage/customers)

**section Branding** — เฉพาะ BU ที่มีอยู่ control `BrandingImageUpload` สองตัว (Logo `rect`, Avatar `square`) แต่ละตัว `disabled={!canEdit}` การตรวจฝั่ง client: JPEG/PNG/WebP สูงสุด 5 MB ตั้งแต่ 2026-11 ช่องโลโก้เป็น **4:1** (ช่องว่างกินพื้นที่ 4:1 เต็ม; ช่องที่มีรูปคงความสูงและตามอัตราส่วนของภาพ จำกัดที่ 4:1) และเบราว์เซอร์ย่อโลโก้ให้กว้างไม่เกิน 500 px ก่อนอัปโหลด; avatar เปิด dialog ครอปและอัปโหลดสี่เหลี่ยมจัตุรัสที่ครอปเป็นวงกลมขนาดไม่เกิน 250 px gateway ยังย่อทั้งสองฝั่ง server ก่อนเก็บ (`resizeBrandingImage`, backend `6a3b55d5e`) avatar ที่ว่างแสดงตัวย่อ alias/code เดียวกับ list อัปโหลดผ่าน `POST /api-system/business-units/:id/logo`/`/avatar`; หน้าตั้งพรีวิวจาก presigned URL ที่คืนมาโดยตรงแทนที่จะ refetch record ทั้งหมด (เพื่อไม่ให้การแก้ไขที่ยังไม่บันทึกบนแท็บอื่นถูกเขียนทับ)

### 4.2 แท็บ Location

รูปร่าง field ไม่เปลี่ยนจาก sync ครั้งก่อน เพียงย้ายที่ กลุ่ม **Hotel** (11 field: name, ที่อยู่สองบรรทัด, sub-district, district, city, province, postal code, country, latitude, longitude บวกโทรศัพท์และอีเมล) จากนั้นกลุ่ม **Company** (รูปร่าง 11 field เหมือนกันทุกประการ `company_*` บวกปุ่ม **Copy from hotel address** ที่คัดลอกทางเดียวสิบ field ที่อยู่ — ไม่รวมโทรศัพท์/อีเมล — ไปยัง field คู่ของ company; ผ่านเส้นทาง edit-in-place ปกติ จึงทำให้เอกสาร dirty เหมือนการแก้ด้วยมือ) จากนั้นกลุ่ม **Tax** (Tax ID, Branch)

### 4.3 แท็บ Formats

รูปร่าง field ไม่เปลี่ยน กลุ่ม **Date & time** (Timezone, Date format, Date-time format, Time format, Long time format, Short time format — ทั้งหมดเป็นข้อความอิสระ ไม่มี picker) จากนั้น section **Number Formats** (รูปแบบ Amount/Quantity/Recipe — field **Per Page** ถูกถอดพร้อมคอลัมน์ `perpage_format` ในช่วง 2026-09/10 — แต่ละตัวเป็นสตริง JSON ที่ parse กลับเป็น object ตอน save พร้อมพรีวิวสดของสิ่งที่รูปแบบ render จริง)

### 4.4 แท็บ Technical

แท็บนี้รับการเปลี่ยนแปลงเชิงโครงสร้างที่ใหญ่ที่สุดของโมดูล

**section Configuration** — รายการแถว `{ key, label, datatype, value }` ที่แก้ไขได้ (ตัวเลือก Data Type `string`/`number`/`boolean`/`date`/`enum`/`json`) เพิ่ม/ลบในบรรทัด ไม่มีการยืนยันเมื่อลบ ตั้งแต่ PR #292 (2026-09-09) header **Key** / **Label** / **Type** เป็นปุ่ม `SortableTableHead` (`src/components/SortableTableHead.tsx` — ไอคอนลูกศรเดียวกับที่ `DataTable` ใช้ เพื่อให้ตารางสองตระกูลดูเหมือนกัน) วนรอบ ไม่เรียง → asc → desc → ไม่เรียง ในหน่วยความจำ (`cycleSort`/`sortRows`, `src/utils/tableSort.ts`) `<Table>` ดิบนี้ตั้งใจไม่ถูกแปลงเป็น `DataTable`: ไม่มี pagination ไม่มีคอลัมน์ `#` และมี lane ความกว้างเฉพาะ

**section Database Connection — สร้างใหม่ทั้งหมด** BU ไม่ถือ `host`/`port`/`database`/`user`/`password`/`ssl` เลยอีกต่อไป (ฟอร์มแบบ hybrid ที่แก้ไขได้ทั้งหมดนั้น รวมปุ่มเปิดเผยรหัสผ่านแบบมี guard หายไปพร้อมคอลัมน์ Prisma เบื้องหลัง — ดู [Data Model](/th/backstage/business-units/data-model) §1, §2.4) แทนที่ด้วย:

- **Database Pool** — `<select>` ของ record `tb_database_pool` ที่ใช้ร่วมกันและแพลตฟอร์มดูแล (โหลดครั้งเดียวต่อการ mount ผ่าน `fetchAllPages` ซึ่งเดินหน้าไปจนถึงเพดาน 1,000 แถวแทนการเรียก `perpage: 200` ครั้งเดียว; เฉพาะ pool ที่ active บวก pool ใดก็ตามที่ผูกอยู่แล้วแม้จะ inactive หรือเกินเพดานนั้น — สังเคราะห์เข้ารายการตัวเลือกเพื่อให้ dropdown ไม่ "ลืม" ค่าที่ผูกไว้เงียบ ๆ) gate ด้วย `<Can permission="database_pool.read">`: session `canEdit` ที่ขาด permission ที่แคบกว่านี้ยังเห็นชื่อ pool และค่า schema แบบอ่านอย่างเดียว บวกโน้ตว่าการเปลี่ยนต้องมี `database_pool.read` **host/port/username/password ไม่เคยถูก fetch เข้าหน้านี้เลย** ในทั้งสองโหมด — เป็นของโมดูล Database Pools (`/backstage/database-pools`) ซึ่งเข้าจากที่นี่ไม่ได้แม้แต่ super-admin ที่แก้ BU
- **Schema** — field ข้อความอิสระสำหรับ `db_schema` ตรวจเทียบ pattern ของ Postgres identifier (`^[A-Za-z_][A-Za-z0-9_]{0,62}$`) เมื่อ blur และไม่ว่าง; นอกนั้นเป็น optional
- **ปุ่ม "Generate schema" (ไอคอน Wand2) — ใหม่ตั้งแต่ sync ครั้งก่อน, PR #280** เติม field Schema ด้วยชื่อที่สุ่ม: `bu_` ตามด้วยตัวอักษร/ตัวเลขพิมพ์เล็กสุ่ม 16 ตัว (เช่น `bu_k3f9x2mq7pv1zt8w`) สุ่มผ่าน `crypto.getRandomValues()` พร้อม rejection sampling เพื่อให้ชุดตัวอักษรไม่เอนเอียง (`src/utils/databasePool.ts`, `generateSchemaName()`) ปุ่ม **ถูก disable เมื่อ field Schema มีค่าที่ไม่ว่างใด ๆ** — ตั้งใจ disable ไม่ใช่ซ่อน เพื่อให้ตำแหน่งของ field ไม่กระโดดและผู้ปฏิบัติเห็นว่าการล้าง field จะเปิดให้สุ่มได้อีก ไม่มีการตรวจความไม่ซ้ำฝั่ง client (SPA ไม่มี endpoint ที่แสดงรายชื่อ schema ที่มีอยู่ของ pool); ปริภูมิสุ่มคือ 36¹⁶ (~8×10²⁴) การชนจริงจึงปล่อยให้ backend ปฏิเสธตอน provisioning
- **การยืนยัน Repoint** การเปลี่ยน `database_pool_id` หรือ `db_schema` ออกจากค่าที่เคยบันทึกไว้แล้ว (ไม่ใช่จากค่าว่าง — BU ที่ตั้งค่าครั้งแรกไม่ต้องยืนยัน) เปิด `ConfirmDialog` ก่อนที่ Save จะ submit จริง โดยระบุ schema ที่จะชี้ไป ป้องกันการย้าย tenant ที่ provision แล้วไปยังฐานข้อมูลกายภาพอื่นแบบเงียบ ๆ
- **การ render แบบอ่านอย่างเดียว** แสดงเพียงชื่อ pool และสตริง schema — ไม่ต้องมี logic การปิดบังอีกแล้ว เพราะไม่เหลืออะไรที่ sensitive บนหน้านี้ให้ปิดบัง

**section Attachment policy (ใหม่, 2026-10)** — `CollapsibleSection` ระหว่าง Configuration และ Database Connection ที่ให้เจ้าหน้าที่ Backstage เลือกว่าแอปฝั่ง tenant รับไฟล์ชนิดใดและขนาดสูงสุดเท่าใดสำหรับ **ไฟล์แนบของคอมเมนต์** ใน BU นี้ Control: checkbox ของกลุ่มชนิดหกกลุ่ม (`image`, `pdf`, `excel`, `word`, `csv`, `text`) และขนาดสูงสุดเป็นจำนวนเต็ม MB (1 ถึง 25); ปุ่ม **reset to default** (ค่าเริ่มต้น: `image` + `pdf`, 10 MB) และคำเตือนเรื่อง macro เมื่อติ๊ก `excel` หรือ `word` policy ไม่ใช่คอลัมน์ — เก็บเป็นแถว `config[]` ธรรมดาสองแถว `attachment.allowed_types` (JSON array ของรหัสกลุ่ม) และ `attachment.max_size_mb` (number); การ reset ลบทั้งสองแถว รายการ Configuration ทั่วไปซ่อนแถวใดที่ขึ้นต้นด้วย `attachment.` เพื่อไม่ให้ตัวแก้ไขสองตัวแย่งกัน การตรวจตอน Save (`BusinessUnitEdit.tsx`): อย่างน้อยหนึ่งชนิด และขนาดเป็นจำนวนเต็มใน 1..25 มิฉะนั้นแสดง toast และกระโดดไปแท็บ Technical ตอนนี้ `buildPayload()` ส่ง `config` เสมอ (แม้เป็น `[]`) เพราะ backend แทนที่ config เฉพาะเมื่อมี field นี้ — การละไว้จะทำให้การ reset หายเงียบ ๆ การบังคับใช้อยู่ที่ gateway (`apps/backend-gateway/src/common/attachment-policy/attachment-policy.ts`): รหัสกลุ่มที่ไม่รู้จักให้ 400 `ATTACHMENT_POLICY_INVALID` และ `PUT/PATCH api/business-units` ฝั่ง tenant เขียน key `attachment.*` ไม่ได้

**การ์ดขั้นสูง** (เฉพาะ BU ที่มีอยู่ แต่ละใบ render เมื่อถือ key `*.read` ของมัน — ดู §4.5) render ที่ท้ายแท็บนี้ หลัง Database Connection โดยตำแหน่งสัมพัทธ์ไม่เปลี่ยน

### 4.5 การ์ดขั้นสูง (Tenant Migrations / Tenant Seed)

สองการ์ดตั้งแต่ PR #286 (2026-09-08) ไม่ใช่สาม บนแท็บ Technical สำหรับ BU ที่มีอยู่ **Gating เปลี่ยนใน 2026-10 (RBAC สำหรับ tenant operation):** แต่ละการ์ดตอนนี้ render เฉพาะเมื่อ session ถือ `tenant_migration.read` / `tenant_seed.read` (ตรวจด้วย `{ clusterId: BACKSTAGE_SCOPED_RECORD }` คือ branch แบบ unscoped) และ action ที่เปลี่ยนแปลงต้องมี `tenant_migration.apply` / `tenant_seed.apply` (ส่งเข้ามาเป็น prop `canApply`; tooltip เมื่อ disable อ่านว่า "permission required: tenant_migration.apply") การตรวจสถานะเองไม่ได้จำกัดเฉพาะ super-admin อีกต่อไป — มีเพียงการขาด DB pool/schema ที่ disable มัน Role ที่ seed ไว้: Backstage Admin ถือ `tenant_migration.*` และ `tenant_seed.*`; Support Manager และ Support Staff ถือเฉพาะสอง key `.read` (นี่แทนที่การตรวจ `isSuperAdmin` เดิมภายในการ์ด)

- **Tenant Migrations** (`TenantMigrationCard`) — ตรวจ schema migration ที่ค้างของฐานข้อมูล tenant ของ BU นี้และ apply ผ่าน deploy แบบ stream พร้อม readout applied/total สดหลัง dialog ยืนยัน ปุ่มตรวจสถานะถูก disable เฉพาะเมื่อ BU ยังไม่ได้ตั้ง pool/schema (`hasDbConnection={!!(database_pool_id && db_schema)}`); action Apply และ Resolve ต้องมี `tenant_migration.apply` เพิ่ม **ตั้งแต่ PR #297 (2026-09-16)** การตรวจสถานะที่ล้มเหลวถูกเก็บไว้บนการ์ด — badge **Error** บวกข้อความดิบในกล่อง `role="alert"` — แทนที่จะถูกกลืนเป็น toast สี่วินาทีที่ทำให้ BU อ่านว่า "Not checked" ตลอดไป ใต้นั้นมีปุ่ม **Resolve** ที่เปิด `TenantMigrationResolveDialog` ตัวเดียวกับที่หน้าจอ [Tenant Migrations](/th/backstage/tenant-migrations) ระดับ fleet ใช้ (§3.2a ที่นั่น: ชื่อ migration เติมไว้ล่วงหน้าจากข้อความ error ของ Prisma, action ค่าเริ่มต้น `rolled-back`) ทุกปุ่มใน dialog นั้นเป็น `type="button"` เพราะการ์ดนี้อยู่ภายใน `<form>` ของหน้า edit — `<button>` เปล่า ๆ จะ submit BU
- **Tenant Seed** (`TenantSeedCard`) — pattern ตรวจสถานะ/ยืนยัน/แสดงความคืบหน้าแบบ stream เดียวกันสำหรับสคริปต์ seed พร้อมตัวเลือกเลือกเซ็ตย่อย Gating เหมือน Tenant Migrations โดยใช้ `tenant_seed.read`/`tenant_seed.apply`

การ์ดที่สามเดิม **Interface Entitlement** (`InterfaceEntitlementCard` พร้อม `interfaceEntitlementService` และ `utils/interfaceCatalog.ts`) ถูกลบทิ้งทั้งหมดใน PR #286 โดยไม่มีตัวแทนแบบอ่านอย่างเดียว: ตาราง `tb_business_unit_interface` ที่มันแก้ไขถูก drop เมื่อ 2026-09-08 (`20260908000000_drop_business_unit_interface`) และ entitlement ของ interface ตอนนี้คือ feature group ชนิด `interface` ที่ BU ถือผ่าน interface licence ของมัน — ดู §4.7 และ [Licenses](/th/backstage/licenses) §3.6 เอกสารออกแบบสำหรับการถอดนั้น (`../carmen-backstage/docs/superpowers/specs/2026-09-07-interface-entitlement-to-license-design.md`) ยังบันทึกด้วยว่าโน้ต "empty selection = unrestricted" ของการ์ดนั้นเป็นเท็จมาตลอด — แอปสินค้าคงคลังปฏิบัติต่อ `[]` และ `undefined` เหมือนกันว่า "ไม่มี interface ที่มองเห็น"

การ์ดที่เหลือทั้งสองไม่มีอยู่ก่อน commit `8fc1124`/`88ae453`; แต่ละใบเรียก service เฉพาะของตัวเอง ไม่ใช่ `businessUnitService`

### 4.6 แท็บ Users

เฉพาะ BU ที่มีอยู่; แท็บถูกตัดออกจากแถบในโหมด create เนื้อหาคือการ์ด Users (`BusinessUnitUsersCard`) รูปร่างส่วนใหญ่ไม่เปลี่ยนจาก sync ครั้งก่อนแต่มีส่วนเพิ่ม (ข้อที่สาม PR #292: header **Name** / **Email** / **Username** / **BU Role** / **BU Status** เป็นปุ่ม `SortableTableHead` ที่เรียงในหน่วยความจำ; `.sort()` ตายตัวที่มีอยู่ก่อนของการ์ดยังเป็นลำดับเมื่อไม่มี header ใด active):

- **ตัวบ่งชี้ cluster seat pool** การ์ดแสดง "N / M cluster seats used" เหนือตาราง user (โดย `M = 0` เมื่อ cluster ไม่มี seat licence) เปลี่ยนเป็นสี destructive (พร้อมคำใบ้ "deactivate N more users") เมื่อผู้ถือที่นั่งของ cluster เกิน pool นี่คือ seat pool ที่ **cluster** ใช้ร่วมกัน ไม่ใช่ licence ledger ของ BU นี้เอง (§4.7) — user ที่ active ในหลาย BU ของ cluster เดียวกันยังใช้เพียงหนึ่งที่นั่งของ pool ร่วมนั้น
- **ถอด badge Shared (2026-10)** badge "Shared" รายแถวและบรรทัดอธิบายของมันถูกถอด — ใน BU จริงเกือบทุกสมาชิกเป็น shared จึงปรากฏ badge เกือบทุกแถว flag ที่ backend ส่งหรือไม่ก็ได้ตัวเดิม `frees_seat` (ไม่มี ไม่เคยเดา) ตอนนี้ขับ **คำใบ้ผลต่อที่นั่งหนึ่งบรรทัดภายใน dialog Edit-user (ตอน deactivate) และ Remove confirm**: "this frees a cluster seat" เทียบกับ "this does not free a seat — the user is in another BU of the cluster" แถวที่ `frees_seat === undefined` หรือ inactive อยู่แล้วจะไม่มีคำใบ้
- **Layout** คอลัมน์ `#` และ title ของการ์ดหายไป (แถบแท็บแสดงจำนวนอยู่แล้ว); แถว header ปรากฏเฉพาะเมื่อผู้ดูเพิ่ม user ได้, แสดง cluster seat pool หรือมีสมาชิกบางคน inactive (แล้วมันระบุจำนวน inactive) BU role ปกติ render เป็นข้อความสีจางและ `admin` เป็นข้อความตัวหนา; สถานะ Active เป็นข้อความสีจางและเฉพาะ Inactive ที่ยังมี badge ชื่อของ user ลิงก์ไป `/users/:id/edit` เว้นแต่การ์ดถูก render ด้วย `linkToUser={false}` (shell ของ cluster-admin ซึ่งเข้า route นั้นไม่ได้)
- **เลขคณิตของ seat pool** pool ของ cluster คือ `toSeatPool(users_count, total_max_license_users)`: cap ที่ไม่มีหรือเป็น 0 ตอนนี้หมายถึง **0 ที่นั่ง** ไม่ใช่ "ไม่มี meter" (`BusinessUnitEdit.tsx`) ดังนั้น cluster ที่มีสมาชิกแต่ไม่มี seat licence อ่านเป็น "n / 0" และเกินโควตา

Dialog (Add User to BU, Edit BU User, Remove BU User) ไม่เปลี่ยนจาก sync ครั้งก่อน — ดู §5

### 4.7 แท็บ Licenses — ใหม่ แยกออกจาก Users (PR #276)

ก่อนหน้านี้ข้อมูลที่นั่งอยู่ภายในแท็บ/การ์ด Users ตั้งแต่ PR #276 มันเป็นแท็บของตัวเอง ขับเคลื่อนโดย `BusinessUnitLicensesCard` และ ledger `tb_business_unit_license` (ดู [Data Model](/th/backstage/business-units/data-model) §2.3) เหตุผล จากคอมเมนต์ใน source ของการ์ดเอง: ที่นั่งและรายชื่อผู้ใช้ตอบสองคำถามต่างกัน — ที่นั่งมาจากสัญญาระดับ cluster, รายชื่อคือใครที่ถูกมอบหมายจริง — และการรวมไว้ในแท็บเดียวทำให้ "เรามีกี่ที่นั่ง" และ "ใครใช้อยู่" แย่งหน้าจอเดียวกัน ตั้งแต่ PR #287–#289 (2026-09-09) แท็บมี **สองการ์ด** และ badge บนแถบนับทั้งสอง ledger (`licenses.length + interfaceLicenses.length`, `BusinessUnitEdit.tsx:152`)

**การ์ด 1 — `BusinessUnitLicensesCard`** เป็น **สรุปแบบอ่านอย่างเดียว + ลิงก์** — ไม่มีฟอร์มแก้ไขที่นั่งแบบ inline ที่นี่:

- บรรทัดสรุป: "N seats from M active license(s)" (`sumActiveLicenses()`/จำนวนแถวที่ `licenseStatus() === 'active'`)
- บรรทัด cluster-pool สะท้อนตัวบ่งชี้ของแท็บ Users เอง (§4.6) ด้วยสไตล์เกินขีดจำกัดเดียวกัน
- badge เตือนต่อ licence ที่ใกล้หมดอายุ (`isExpiringSoon()`, threshold จาก `useExpiryThresholds()` — ตั้งค่าได้ตาม platform config ไม่ได้ hardcode — แสดง "N days left")
- **subscription ของ BU (PR #288)** ทุก `tb_subscription` ที่ออกให้ BU นี้ เรียง `end_date` ใหม่สุดก่อน แต่ละแถวแสดงเลขที่, badge สถานะ (backend คำนวณ), จำนวน feature, ช่วงที่ครอบคลุม, แถบ `LicenseTimeline` รายแถว และ badge ใกล้หมดอายุเทียบกับ `subscription_days`; ทุกแถวลิงก์ไป `/licenses/subscriptions/:id/edit` เหนือแถวมี `LicenseTimeline` ระดับกลุ่ม (PR #289 — `businessUnitEdit/LicenseTimeline.tsx` เป็น wrapper ของ `LicenseCoverageBar` ที่ใช้ร่วมกัน โดยมีหน้าต่างที่ปัดเป็นเดือนหนึ่งหน้าต่างสำหรับทั้งแท็บ) ซ้อนทุกสัญญาบนแถบเดียวเพื่อให้เห็นช่องว่างและส่วนซ้อนทับโดยไม่ต้องอ่านวันที่ รายการถูก fetch โดย `useBusinessUnitSubscriptions` — ไม่มี endpoint subscription รายต่อ BU จึง filter `GET /api-system/backstage/subscriptions` ด้วย relation `advance.where` บน `tb_subscription_bu` และ **ตรวจ `subscription.read` ก่อนร้องขอ ไม่ใช่เพียงก่อน render**: session ที่ไม่มี (cluster admin ที่เปิดหน้านี้ผ่าน shell ของตัวเอง) มิฉะนั้นจะได้ 401 ที่ `tokenRefresh.ts` แยกไม่ออกจาก token หมดอายุ และถูก logout การ์ด render รายการเฉพาะเมื่อ parent ส่ง `subscriptions` มา — shell ของ cluster-admin ส่งผ่าน route `/clusters/:id/subscriptions` ที่ตรวจ membership และปิดลิงก์ของแถว
- ปุ่ม **Manage licences** — แสดงเสมอ ลิงก์ไป `/licenses/:clusterId#seats` (License Center — โมดูล [Licenses](/th/backstage/licenses) แยกต่างหาก) href ถูกส่งโดยหน้า parent ไม่ได้สร้างที่นี่ เพราะการ์ดเดียวกันนี้ถูกใช้ซ้ำใน shell (cluster-admin) ที่เข้า `/licenses/*` ไม่ได้เลย (ไม่มี `subscription.read`) — ผู้เรียกที่ route ไปที่นั่นไม่ได้ส่ง href สำรองมา
- **ปุ่ม New subscription — ใหม่ตั้งแต่ sync ครั้งก่อน, PR #275** render เฉพาะเมื่อหน้า parent ส่ง `createHref` (ซึ่งทำเฉพาะเมื่อ session ถือ `subscription.manage` **และ** BU ตั้ง cluster ไว้ — ปุ่มและ route ปลายทาง `/licenses/subscriptions/new` ถูก gate ด้วย permission เดียวกัน `subscription.manage` โดยตั้งใจไม่ใช่ `canEdit` ของหน้านี้เอง: การแก้ BU กับการขาย licence ให้มันเป็นอำนาจคนละอย่าง และ session ของ cluster-admin มีอย่างแรกโดยไม่มีอย่างหลัง) ลิงก์เติม `cluster_id` และ `business_unit_id` เป็น query parameter ล่วงหน้า เพื่อให้ฟอร์ม subscription เต็มหน้าเปิดมาโดยมี scope เป็น BU นี้แล้ว
- โน้ตท้าย: "Seats are managed in the License Center" — ย้ำว่าแท็บนี้ไม่ได้สร้างหรือแก้ไขแถว licence เอง

**การ์ด 2 — `BusinessUnitInterfaceLicensesCard` (PR #287, PR #289)** แสดงรายการ interface licence ของ BU (`tb_business_unit_interface_license` — หนึ่ง feature group ชนิด `interface` ต่อแถว ดู [Licenses — Data Model](/th/backstage/licenses/data-model) §2.4) header อ่านว่า "N of M licenses in force" และมี `LicenseTimeline` ระดับกลุ่มเดียวกัน; แต่ละแถวแสดงเลขที่ licence, ชื่อกลุ่ม, ช่วงที่ครอบคลุม, timeline รายแถว และ badge **ทุก badge มาจาก backend** — `in_force` → Active; `state === 'active' && !in_force` → **Capped by contract** (พร้อมคำใบ้ที่ระบุสถานะของสัญญาหลัก: "some licenses are still within their dates, but the main contract is expired — interfaces stay off until it is renewed"); `scheduled`; `expired` — คอมเมนต์ของการ์ดเองเรียกแถวที่อยู่ในช่วงวันที่แต่ถูก cap ว่า "the point where this screen most easily lies" และห้ามคำนวณสิ่งใดจากวันที่ฝั่ง client badge ใกล้หมดอายุทำงานเฉพาะแถว `in_force` ภายใน `interface_days` แถวลิงก์ไป `/licenses/interface/:id/edit` (`editHref` ส่งโดย parent — shell ของ cluster-admin ละไว้เพราะ route นั้นต้องมี `subscription.read`); **Manage licences** ลิงก์ไป `/licenses?tab=interface`; **Add interface license** ปรากฏเฉพาะเมื่อ parent ส่ง `createHref` ซึ่ง `BusinessUnitEdit` ทำเฉพาะเมื่อมี `subscription.manage` — key เดียวกับที่ `/licenses/interface/new` ตรวจ — เติม `?bu=` และ `?ownerLabel=` ล่วงหน้า

### 4.8 แท็บ Notes — ใหม่ (2026-10-26)

บันทึกสำหรับเจ้าหน้าที่เท่านั้นของ BU: คอมเมนต์ภายในและไฟล์แนบที่ **ผู้ใช้ tenant ไม่เคยเห็น** หน้าคือ `NotesSection` — component ที่ไม่ผูกกับเจ้าของชุดเดียวกับที่แท็บ Notes ของ cluster ใช้ (`src/components/notes/`) โดยป้อน `businessUnitNoteService` เป็น adapter, `BU_NOTE_PERMISSIONS = { view: 'bu_note.view', manage: 'bu_note.manage' }` และ `scopeClusterId = the BU's cluster_id` (cluster_id ของ BU) ดู [Clusters — UI Screens](/th/backstage/clusters/ui-screens) §4.6 สำหรับการไล่ component ฉบับเต็ม; ประเด็นเฉพาะของ BU:

- **การมองเห็นแท็บ** เฉพาะ BU ที่มีอยู่ซึ่ง `cluster_id` โหลดแล้ว และเมื่อ `hasPermission('bu_note.view', { clusterId })` เป็น true แถบแสดงจำนวน ซึ่ง seed ตอนโหลดหน้าด้วย list request 1 แถว (`perpage=1` อ่านเฉพาะ `paginate.total`) และรักษาให้ทันสมัยด้วย `onTotalChange` panel mount แบบ lazy เมื่อเปิดครั้งแรกแล้วคง mount ไว้ (hidden ไม่ unmount) เพื่อให้ composer ที่ยังไม่ส่งหรือ draft ที่กำลังแก้รอดจากการสลับแท็บ
- **สิทธิ์เขียน** (`bu_note.manage` **และ** `bu_note.view`): composer, แก้ในบรรทัด, ลบ, กู้คืน, เพิ่ม/ลบไฟล์แนบ `bu_note.view` อย่างเดียวให้ timeline แบบอ่านอย่างเดียว, panel ไฟล์, รายการบันทึกที่ถูกลบ และ sheet ประวัติ
- **Role (ที่ seed)** Backstage Admin `bu_note.*`; Support Manager `bu_note.view` + `bu_note.manage`; Support Staff `bu_note.view` อย่างเดียว (`seed.backstage-role-permission.data.ts`)
- **Empty state** ใช้ข้อความของตัวเอง (`pages.clusterNotes.buEmptyDescription`)
- **API** (`BackstageBusinessUnitNotesController`, `@Controller('api-system/business-units/:businessUnitId/notes')`, `backstage_business-unit-notes.controller.ts`): `GET` list (`bu_note.view`, บรรทัด 205-207), `GET files` (255-257), `POST files/url` (291-293; presigned URL, token อยู่ใน body เพื่อไม่ให้ติด access log), `POST` create (339-342, สูงสุด 5 ไฟล์ ไฟล์ละ 10 MB, multipart), `PATCH :noteId` (391-394, ต้องมี `doc_version`), `DELETE :noteId` (455-457, soft delete), `POST :noteId/restore` (494-496), `GET :noteId/history` (535-537) การเขียนต้องมี `bu_note.manage`

### 4.9 ส่วนเพิ่มของแท็บ Licenses (2026-11)

ตอนนี้แท็บเปิดด้วย **`LicenseSummaryStrip`**: สามเซลล์ (ที่นั่ง, interface licence, storage) ที่ตอบเพียง "มีอะไรต้องใส่ใจไหม" — pool เกือบเต็ม, licence ใกล้หมดอายุ, โควตาเกือบเต็ม แต่ละเซลล์เป็นปุ่มที่เลื่อนไปยังการ์ดของมันด้านล่าง; ตัวเลขรายละเอียดอยู่ในการ์ดเท่านั้น เซลล์ storage ปรากฏเฉพาะ session ที่อ่านโควตา storage ได้

- **แถว subscription ของการ์ด Seat** ตอนนี้แสดง **License Modules** ของ subscription (ชื่อโมดูล) แทนจำนวน feature และ header ของแต่ละ section ใช้เลย์เอาต์ `LicenseSectionHeader` เดียวกัน
- **การ์ด Storage quota** (`BuStorageQuotaCard`; ไฟล์อยู่ใต้ `clusterAdmin/businessUnitForm/` แต่ mount เฉพาะบนหน้านี้ — ฟอร์ม BU ของ cluster-admin ไม่มีการ์ด storage) — render เฉพาะเมื่อ session ถือ `storage_quota.read` ระดับ backstage ทั้งระบบ (`hasPermission('storage_quota.read', { clusterId: BACKSTAGE_SCOPED_RECORD })`) แสดงแถบฐานข้อมูลและแถบไฟล์แนบ (`StorageMeter`) พร้อมแหล่งที่มาของโควตา — ลิงก์ไป [storage licence](/th/backstage/licenses/ui-screens) ของ BU หรือ "Default" **โควตาไม่ได้แก้ที่นี่**: มาจากแถว licence และ **Issue / Replace licence** ลิงก์ไปฟอร์ม storage-licence (`subscription.manage`) แถบฐานข้อมูลถูกซ่อนเว้นแต่ flag `license_storage_quota` เป็น `active` เมื่อมี `storage_quota.manage` การ์ดยังเสนอ **Measure now**, สวิตช์ **exempt** ("Never block growth for this business unit, even when enforcement is on") พร้อมโน้ต และ **Reclaim space** Reclaim ขอการยืนยันก่อน (รัน `VACUUM FULL` ซึ่งล็อกตารางของ BU และต้องมีพื้นที่ดิสก์ว่างเท่าตารางที่ใหญ่ที่สุด) จากนั้นแสดงสถานะงาน (queued, running, done, failed) พร้อมขนาดก่อนและหลังและตารางที่ข้าม และวัดซ้ำเมื่อเสร็จ ดู [Storage Usage](/th/backstage/storage-usage)
- **การ์ด AI credit** (`BusinessUnitAiCreditCard`) — เฉพาะขณะ `license_ai_credit` เป็น `active` ดู [AI Credits](/th/backstage/ai-credits)

## 5. Dialogs

### 5.1 Dialog Add User to BU

**Trigger:** ปุ่ม **Add User** ใน header ของการ์ด Users (§4.6) ใช้ได้เฉพาะ BU ที่มีอยู่ และ render เฉพาะเมื่อ `canEdit`

โหลดรายชื่อ user ของ cluster เมื่อตั้ง `formData.cluster_id` และยังไม่ได้ cache (`GET /api-system/user/clusters/:clusterId`) แสดงรายการเลื่อนได้ของ cluster user ที่ยังไม่อยู่ใน BU นี้ พร้อมการค้นหาฝั่ง client ในบรรทัด (username/email/ชื่อเต็ม ไม่มี debounce) หลังเลือก user การแสดง user ที่เลือกจะแทนรายการค้นหา; ปุ่ม X ยกเลิกการเลือก

Fields:
- **BU Role** — select จาก `BU_ROLES = ['admin', 'user']` ค่าเริ่มต้น: `user`

ไม่มี checkbox `is_default` — field นั้นมีบนแถว join แต่ไม่เปิดเผยใน UI นี้ (ดู [Data Model](/th/backstage/business-units/data-model) §2.5) เมื่อ submit จะ `POST /api-system/user/business-units` พร้อม `{ user_id, business_unit_id, role }`

### 5.2 Dialog Edit BU User

**Trigger:** ไอคอน Edit (ดินสอ) บนแถว user — คอลัมน์ render เฉพาะเมื่อ `canEdit`

Field ที่แก้ไขได้: **BU Role** (`admin`/`user`), **BU Status** (Active/Inactive — `is_active` ของแถว join ไม่ใช่สถานะบัญชี user ส่วนกลาง) เมื่อ submit จะ `PATCH /api-system/user/business-units/:id` พร้อม `{ role, is_active }`; ตารางในเครื่องอัปเดตแบบ optimistic โดยไม่ re-fetch ทั้งหมด

### 5.3 ยืนยัน Remove BU User

**Trigger:** ไอคอน Delete (ถังขยะ) บนแถว user — คอลัมน์ render เฉพาะเมื่อ `canEdit`

`ConfirmDialog` ที่ใช้ร่วมกัน Title: "Remove User" เมื่อยืนยัน `DELETE /api-system/user/business-units/:id` (id ของแถว join เอง ไม่ใช่ `user_id`); รายการที่ตรงกันถูกลบออกจาก state ในเครื่อง

### 5.4 ยืนยัน Soft Delete BU

**Trigger:** row action Delete ใน `BusinessUnitManagement` ซึ่งเองก็ render ภายใน `<Can permission="cluster.delete" clusterId={row.original.cluster_id}>` เท่านั้น (§2.4)

`ConfirmDialog` ที่ใช้ร่วมกัน Title: "Delete Business Unit" เมื่อยืนยัน `DELETE /api-system/business-units/:id` (soft delete) ไม่มีตัวเลือก hard-delete ที่ใดใน UI การจัดการ BU

### 5.5 ยืนยัน Repoint database pool/schema — ใหม่

**Trigger:** การคลิก Save บนแท็บ Technical เมื่อ `database_pool_id` หรือ `db_schema` เปลี่ยนจากค่าที่เคยบันทึกไว้และไม่ว่าง (§4.4) ไม่แสดงสำหรับ BU ที่ตั้งค่าครั้งแรก (จากค่าว่างเป็นค่าไม่ต้องยืนยัน — ไม่มีอะไรให้ชี้ออกจาก)

`ConfirmDialog` ที่ใช้ร่วมกัน ระบุ schema เป้าหมายในคำอธิบาย เมื่อยืนยัน จะเรียก save จริงโดยตรง ข้าม Save gate ปกติ (การกด `Ctrl/⌘+S` ครั้งที่สองขณะ dialog นี้เปิดอยู่ถูกกลืนโดยตั้งใจ แทนที่จะหลุดผ่านไปบันทึกโดยไม่ได้ยืนยัน)

## 6. UI state ที่คงไว้

หน้า list เขียน 6 key ลง `localStorage` ไม่เปลี่ยนจาก sync ครั้งก่อน `BusinessUnitEdit` ไม่เขียน key `localStorage` — UI state เดียวของมันที่ต้องรอด reload (แท็บที่ active) อยู่ใน query parameter `?tab=` ของ URL แทน (§1)

| Key | ชนิดที่เก็บ | สิ่งที่คงไว้ |
|---|---|---|
| `search_business_units` | string | คำค้นปัจจุบัน |
| `page_business_units` | number (string) | หมายเลขหน้าปัจจุบัน (รีเซ็ตเป็น `1` เมื่อ filter หรือการค้นหาเปลี่ยน) |
| `perpage_business_units` | number (string) | จำนวนแถวต่อหน้า |
| `sort_business_units` | string | คอลัมน์/ทิศทางการเรียงปัจจุบัน (ค่าเริ่มต้น `created_at:desc`) |
| `filters_business_units` | JSON array | ค่า filter status ที่ active (เช่น `["true"]`, `["false"]`, `[]`) |
| `filter_business_units_deleted` | JSON boolean | สถานะ toggle "Show soft-deleted business units" (ค่าเริ่มต้น `false`) |

## 7. Screenshots

> **TODO:** Screenshot ถูกเลื่อนไปยัง batch screenshot ของ Platform ที่จะมาถึง ดู `.specs/2026-05-17-screenshots-coverage-checklist.md` สำหรับแผนครอบคลุมข้ามโมดูล **หมายเหตุ (2026-09-05):** เลย์เอาต์ของหน้า edit เปลี่ยน *อีกครั้ง* ตั้งแต่การจับภาพครั้งก่อนใด ๆ — ครั้งแรกเป็นการเลื่อนแบบเอกสารเดียว จากนั้นเป็นเอกสาร 6 แท็บปัจจุบัน การจับภาพในอนาคตควรเล็งที่เลย์เอาต์แบบแท็บที่อธิบายใน §4 ไม่ใช่เลย์เอาต์เอกสารเดียวที่ §1 กล่าวถึงเป็นประวัติเท่านั้น

## 8. References

- `../carmen-backstage/src/App.tsx` — สาม route ของ BU พร้อม `requiredPermission` (`cluster.read`/`cluster.create`/`cluster.update`) **และ** `feature="business_units"`
- `../carmen-backstage/src/components/nav/backstageNav.ts` — รายการ sidebar (`permission: 'cluster.read'`, `feature: 'business_units'`); นิยาม nav item อยู่ที่นี่ ไม่ใช่ใน `Layout.tsx`
- `../carmen-backstage/src/pages/BusinessUnitManagement.tsx` และ `businessUnitManagement/BuSummary.tsx` — หน้า list: endpoint สรุปเฉพาะ, filter, header action, เมนู row action ที่ gate ด้วย `<Can>` (Edit / View History / Delete), avatar `BrandMark` ในเซลล์ Name, รายการคอลัมน์ CSV export
- `../carmen-backstage/src/pages/BusinessUnitEdit.tsx` — ตัวประสานงานแบบแท็บ: การ gate `canEdit`, state ของแท็บ (`?tab=`), `tabsWithErrors`/`tabForField`, optimistic locking ด้วย `doc_version`, การตรวจ pre-flight โควตา BU ตอน create, การจัดการชื่อซ้ำ (409), gate ยืนยันการชี้ pool ใหม่
- `../carmen-backstage/src/pages/businessUnitEdit/BusinessUnitTabs.tsx` — รายการ id ของแท็บ, `tabForField`/`tabsWithErrors`, wrapper บาง ๆ ของ component `TabStrip` ที่ใช้ร่วมกัน (ใช้โดยฟอร์ม BU ของ cluster-admin ด้วย)
- `../carmen-backstage/src/pages/businessUnitEdit/BusinessUnitDocument.tsx` — การประกอบเนื้อหารายแท็บ; แถบ identity ของ hero; แถบแท็บแบบ sticky
- `../carmen-backstage/src/pages/businessUnitEdit/{HeroName,shared,types,InlineField}.ts(x)` — `InlineField`, `Group`, ค่าคงที่ `BU_ROLES`/`BU_ALIAS_MAX`, `BusinessUnitFormData`/`initialFormData`
- `../carmen-backstage/src/pages/businessUnitEdit/sections/{CalculationSettingsSection,NumberFormatsSection,ConfigurationSection,DatabaseConnectionSection}.tsx` — สี่ section ที่ซับซ้อนที่เหลือ; `DatabaseConnectionSection` สร้างใหม่รอบ picker ของ database-pool (ไม่มี field host/port/user/password อีก — ดู §4.4)
- `../carmen-backstage/src/utils/databasePool.ts` — `generateSchemaName` (ตัวสุ่ม), `poolDsn`/`isDerivedName` (การจัดรูปแบบที่อยู่ที่ใช้ร่วมกับโมดูล Database Pools)
- `../carmen-backstage/src/pages/businessUnitEdit/BusinessUnitLicensesCard.tsx`, `src/pages/licenses/useLicenseLedger.ts`, `src/utils/buLicense.ts` — แท็บ Licenses
- `../carmen-backstage/src/components/{TenantMigrationCard,TenantSeedCard,TenantMigrationResolveDialog}.tsx` — การ์ดขั้นสูงสองใบและ dialog Resolve ที่ใช้ร่วมกัน (§4.5)
- `../carmen-backstage/src/pages/businessUnitEdit/sections/AttachmentPolicySection.tsx`, `src/constants/attachmentTypes.ts` — ตัวแก้ attachment-policy และกลุ่มชนิดของมัน (§4.4); `src/components/notes/*`, `src/services/businessUnitNoteService.ts` — แท็บ Notes (§4.8)
- `../carmen-backstage/src/pages/businessUnitEdit/{BusinessUnitInterfaceLicensesCard,LicenseTimeline,useBusinessUnitSubscriptions}.ts(x)`, `src/services/businessUnitInterfaceLicenseService.ts` — การ์ดที่สองของแท็บ Licenses, timeline ที่ใช้ร่วมกัน และรายการ subscription (§4.7)
- `../carmen-backstage/src/components/SortableTableHead.tsx`, `src/utils/tableSort.ts` — การเรียงตาม header ในหน่วยความจำบนการ์ด Users และ section Configuration (§4.4, §4.6)
- `../carmen-backstage/src/utils/pageRange.ts` — `outOfRangePage()` การดีดกลับของหน้าที่เก็บไว้บนหน้า list (§2.1)
- `../carmen-backstage/src/services/{businessUnitService,businessUnitLicenseService,databasePoolService,currencyService}.ts` — REST client
- `../carmen-backstage/src/pages/businessUnitEdit/{BusinessUnitUsersCard,useBusinessUnitUsers}.ts(x)` — แท็บ Users และ logic dialog Add/Edit/Remove ของมัน; ส่วนเพิ่ม `frees_seat`/ตัวบ่งชี้ cluster-seat
- `../carmen-backstage/src/components/BrandingImageUpload.tsx` — control อัปโหลดที่ใช้ร่วมกัน (ช่องโลโก้ 4:1, ครอป avatar เป็นวงกลม)
- `../carmen-backstage/src/components/bulkDelete/*`, `src/pages/businessUnitManagement/{AliasConflictBanner,aliasConflicts,aliasConflictColumns}.ts(x)`, `src/components/BrandMark.tsx` — bulk delete, banner alias-conflict และ token ของ avatar (§2.6, §2.4)
- `../carmen-backstage/src/pages/businessUnitEdit/{BusinessUnitCustomerCard,LicenseSummaryStrip,LicenseSectionHeader,SubscriptionRows,BusinessUnitAiCreditCard}.tsx`, `src/pages/clusterAdmin/businessUnitForm/{BuStorageQuotaCard,StorageMeter}.tsx`, `src/components/ClusterPicker.tsx` — การ์ด customer, ส่วนเพิ่มของแท็บ Licenses และ cluster picker (§4.1, §4.9)
- `../carmen-turborepo-backend/apps/backend-gateway/src/common/helpers/branding-image-resize.ts` — การย่อโลโก้/avatar ฝั่ง server; `backstage_business-units` `GET api-system/business-units/alias-conflicts`; migration `20261106090000_bu_alias_trim_to_3`
- ตรวจซ้ำกับ `carmen-backstage` `d0ee59d1` และ `carmen-turborepo-backend` `0439c1646` (2026-12-02)
- Cross-links: [business-units](/th/backstage/business-units) (หน้า landing ของโมดูล; gate matrix §4), [clusters](/th/backstage/clusters) (cluster แม่; ต้นทางของ `?cluster_id` navigate-to-new; pattern การออกแบบ edit แบบแท็บเดียวกัน), [users](/th/backstage/users) (พื้นผิวอื่นที่เปลี่ยน `tb_user_tb_business_unit`), [Data Model](/th/backstage/business-units/data-model)
