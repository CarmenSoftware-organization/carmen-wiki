---
title: User — หน้าจอ UI (UI Screens)
description: UserManagement (list) และ UserEdit (เมทริกซ์การมอบหมาย BU)
published: true
date: 2026-12-02T12:48:32.000Z
tags: book/backstage, users, ui
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# User — UI Screens

> **At a Glance**
> **หน้าจอ:** `UserManagement` (list, `/users`) &nbsp;·&nbsp; `UserEdit` โหมด create (`/users/new`) &nbsp;·&nbsp; `UserEdit` โหมด view/edit (`/users/:id/edit`) &nbsp;·&nbsp; **ใหม่ตั้งแต่ sync ครั้งก่อน:** คอลัมน์ identity เซลล์เดียวที่ยุบรวม + คอลัมน์ Status แบบไม่สมมาตร (list, #219), ฟอร์มบัญชี 3 section ที่มองเห็นเฉพาะขณะ edit พร้อม `firstname`/`lastname` ที่จำเป็น (#220), แถบ Directory ที่ขับเคลื่อนด้วย `GET /api-system/user/summary`, action **View History** (`activity_log.read`, scope ทั้งแพลตฟอร์ม) ทั้งบนเมนูแถวของ list และ hero ของหน้า edit, Change Password ที่ gate ด้วย `<Can>`, audit meta รายแถว BU ใน Access tree &nbsp;·&nbsp; **Dialog:** Add BU &nbsp;·&nbsp; Change Password &nbsp;·&nbsp; ยืนยัน Soft Delete (เดี่ยว + bulk) &nbsp;·&nbsp; ยืนยัน Hard Delete แบบพิมพ์ (เดี่ยว + bulk ด้วยรหัสสุ่ม) &nbsp;·&nbsp; **การเข้าถึง:** route ถูกป้องกันด้วย `user.read` / `user.create` / `user.update` (+ `feature="users"`); gate `<Can>` ในหน้าบน Add (`user.create`), Fetch Keycloak (`user.create`), View History (`activity_log.read`, scope แพลตฟอร์ม), Edit + Change Password (`user.update`), Delete/Hard-Delete (`user.delete`); Add/Remove BU resolve `cluster.update` ต่อ cluster &nbsp;·&nbsp; **UI state ที่คงไว้:** `localStorage` 6 key บนหน้า list

![User — UI Screens screen](/screenshots/backstage/users/ui-screens.png)

![User — UI Screens form screen](/screenshots/backstage/users/ui-screens-form.png)

## 1. Overview

Platform SPA ใช้รูปแบบสองหน้าจอที่สม่ำเสมอสำหรับทุก entity ของ admin: หน้า list (`UserManagement`) ที่มี `DataTable` ฝั่ง server, filter ใน Sheet แบบ slide-over และปุ่ม action ใน header; และหน้า edit (`UserEdit`) ที่เริ่มในโหมด view แบบอ่านอย่างเดียวและเปลี่ยนเป็นฟอร์มที่แก้ไขได้ตามต้องการ — โมดูลนี้ ต่างจาก [clusters](/th/backstage/clusters)/[business-units](/th/backstage/business-units) ตรงที่คง toggle view/edit ไว้ แทนที่จะย้ายไปเป็นหน้าเอกสารเดียวที่แก้ไขได้เสมอ สาม route ภายใต้ prefix `/users` มี guard `requiredPermission` (`user.read` / `user.create` / `user.update`) และปุ่มที่ทำการเปลี่ยนแปลงแต่ละปุ่มถูกครอบด้วย gate `<Can>` — ไม่มีตัวใดส่ง `clusterId` ที่ระดับ route/แถว ต่างจากหน้า Clusters/Business Units (action มอบหมาย BU สองตัวภายในการ์ด Access เป็นข้อยกเว้น — ดู §4.2) ดู [Backstage Roles — Permissions](/th/backstage/rbac/permissions) สำหรับวิธีที่ gate ประกอบกัน

Users มีส่วนเพิ่มหลายอย่างที่ไม่พบใน entity ที่ง่ายกว่า หน้า list มีปุ่ม **Fetch Keycloak** ที่ดึง record ของ user จาก identity provider Keycloak เข้าฐานข้อมูลของแพลตฟอร์ม (gate ด้วย `<Can permission="user.create">`) และแถบสรุป **Directory** (`UserDirectorySummary`, §2.1a) หน้า view/edit มีปุ่ม **Change Password** (อยู่ในช่อง actions ของ `UserIdentityHero` เฉพาะโหมด view และ — ตั้งแต่การแก้ไขล่าสุด — gate ด้วย `<Can permission="user.update">` เหมือนปุ่ม Edit ข้างเคียง) และภายในการ์ด Access ที่รวมกัน ปุ่ม **Add BU** ที่ gate ด้วยการตรวจ permission ต่อ cluster จริง (`canAddBU`, §4.2) ไม่ใช่เพียง "user สังกัดอย่างน้อยหนึ่ง cluster" ทั้งเมนูแถวของ list และ hero ของหน้า edit ยังได้ action **View History** (`activity_log.read` scope ที่ record ระดับแพลตฟอร์มทั้งหมดไม่ใช่ cluster ใด cluster หนึ่ง — ฟีเจอร์ Activity Trail แบบ cross-cutting ที่บันทึกไว้สำหรับ [clusters](/th/backstage/clusters)/[business-units](/th/backstage/business-units) ด้วย) สำหรับ session ของ super-admin หน้า list ยังมี bulk soft/hard delete (§2.4a)

## 2. `UserManagement` — หน้า list (`/users`)

### 2.1 Layout

หน้า render ภายใน `Layout` ใต้ header สองแถว: แถว title/subtitle และแถว action ใต้ header เป็นการ์ดสรุป **Directory** (§2.1a) จากนั้นเป็นแถวค้นหาและ filter: input ค้นหาแบบ debounce ทางซ้าย ปุ่ม Filters (เปิด Sheet) ทางขวา badge ของ filter ที่ active แสดงเป็นแถบ chip เมื่อมี filter ใดถูกตั้ง พื้นที่เนื้อหาหลักคือ component `DataTable` ที่ทำงานในโหมด server-side พร้อมตัวควบคุม pagination ในตัว; สำหรับ session ของ super-admin ยัง render checkbox สำหรับเลือกเพิ่มเติม (§2.4a)

คอลัมน์ตามลำดับ: **User** (เซลล์ identity เดียวที่ยุบรวม แทนที่คอลัมน์ avatar/username/name/email แยกเดิม — การปรับดีไซน์ commit `fd1f6ae`, #219 ซึ่งเกิดจาก 9 ใน 10 แถวแสดง `username` และ `email` เป็นสตริงเดียวกันเป๊ะในสองคอลัมน์), `BU` (จำนวน active/ทั้งหมดของการมอบหมาย business-unit ของ user พร้อมไอคอน `Building2`), **Status** (ดูด้านล่าง — ไม่ใช่คู่ badge Active/Inactive ธรรมดาอีกต่อไป), `created_at` + `created_by_name`, `updated_at` + `updated_by_name` และ `deleted_at` + `deleted_by_name` แบบมีเงื่อนไข (ดู §2.5) คอลัมน์สุดท้ายเป็นเมนู row action แบบปุ่มไอคอน คอลัมน์ badge `platform_role` แบบเก่าหายไปพร้อม enum ของ role

**เซลล์ User** รวม avatar กับข้อความสองบรรทัดที่สร้างโดย `getNameDisplay` และขั้นตอนลดความซ้ำซ้อน: บรรทัดหลักคือชื่อที่ประกอบแล้ว (ส่วนที่ไม่ว่างของ `firstname`/`middlename`/`lastname` ต่อกันด้วยช่องว่าง fallback เป็น field `name` แบบแบน แล้วเป็น handle แล้วเป็น `-`); บรรทัดรองแสดงรายการ `username`/`email` โดยกรองทิ้งค่าใดที่ซ้ำกับบรรทัดหลักหรือซ้ำกันเอง คั่นด้วย `·` — ดังนั้นแถวที่ `username`, `name` และ `email` เหมือนกันทั้งหมดจะแสดงเพียงสตริงเดียว ขณะที่แถวที่ทั้งสามต่างกันยังแสดงครบทั้งสาม (หนึ่งบนบรรทัดหลัก สองบนบรรทัดรอง) badge "Deleted" สีแดงต่อท้ายในบรรทัดข้างบรรทัดหลักเมื่อแถวถูก soft-delete (ดู §2.5)

**คอลัมน์ Status** ตอนนี้ไม่สมมาตรแทนที่จะเป็นคู่ badge Active/Inactive ที่เข้าชุดกัน: `is_active: true` render เป็นข้อความ muted-foreground ธรรมดาว่า "Active" (ไม่มี chrome ของ badge เลย) ขณะที่ `is_active: false` ยังได้ `Badge` (`variant="secondary"`) ว่า "Inactive" — เหตุผลที่บันทึกไว้ในคอมเมนต์ของ component เองคือตารางที่ active ทั้งหมด (หรือเกือบทั้งหมด) ทำให้คอลัมน์ badge กลายเป็นกำแพงหมึกเขียวเหมือนกันที่ไม่ให้ข้อมูลใด; ตอนนี้เฉพาะสถานะผิดปกติที่ดึงสายตา

### 2.1a แถบ Directory

การ์ด `UserDirectorySummary` อยู่ระหว่าง header กับแถวค้นหา สรุป **ทุก user ที่ผู้เรียกมองเห็น** — มาจาก endpoint เฉพาะ `GET /api-system/user/summary` (`userService.getDirectorySummary()`) ไม่ใช่การรวมยอดฝั่ง client บนหน้าแถวที่ fetch แยกต่างหาก endpoint เพิกเฉย `search`/`advance` ดังนั้นตัวเลขอธิบาย directory ทั้งหมด ไม่ใช่มุมมองที่ filter อยู่ในขณะนี้:

- ตัวเลขจำนวนรวมขนาดใหญ่
- แถบสัดส่วน Active/Inactive แบบซ้อนพร้อม legend (Active, Inactive และ — เฉพาะเมื่อไม่เป็นศูนย์ — Archived คือที่ถูก soft-delete)
- สแต็ก avatar ซ้อนทับ **"Recently added"** ที่แสดง user ใหม่ล่าสุดที่ endpoint คืน (`summary.newest`) แต่ละรายด้วย pattern initials-fallback/รูป presigned เดียวกับเซลล์ identity ของ list โดยยุบส่วนที่เกินที่พอดีเข้า badge `+N`

response ยังมี field `business_units` — จำนวน business unit ที่ไม่ซ้ำกันซึ่ง user ที่ตรงเงื่อนไขสังกัดอยู่ที่ backend คำนวณ — แต่ **ปัจจุบันไม่ถูก render ที่ใดใน UI ของแถบ** เมื่อ refresh ล้มเหลว แถบคงตัวเลขล่าสุดที่รู้ไว้แทนการล้างให้ว่าง หรี่ลง และแสดงสัญญาณ "couldn't refresh" แทนหน้าจอ error; skeleton แสดงเฉพาะตอนโหลดครั้งแรก การ fetch ของตารางหลักเองไม่ได้รับผลกระทบไม่ว่ากรณีใด — สอง request เป็นอิสระต่อกัน

ภายในเซลล์ **User** avatar render เป็น `Avatar` วงกลมเล็ก (`h-8 w-8`): `AvatarFallback` แสดงตัวย่อ (ตัวอักษรแรกของ `firstname` + `lastname`; หากทั้งสองว่าง ใช้สองตัวอักษรแรกของ `name`/`username`/`email`; มิฉะนั้น `?`) และเมื่อ record มี `avatar_url` แบบ presigned จะวาง `AvatarImage` ทับด้านบน โดยซ่อนตัวเองอีกครั้งเมื่อโหลดผิดพลาดเพื่อให้ตัวย่อโผล่ผ่านมา

เมื่อแถวถูก soft-delete (มองเห็นเฉพาะเมื่อเปิด filter "Show soft-deleted users") เซลล์ Name ยัง render badge "Deleted" สีแดงที่ tooltip `title` อ่านว่า "Deleted by &lt;deleted_by_name&gt;" เมื่อมีชื่อนั้น

### 2.2 Filters (panel แบบ Sheet)

การคลิก **Filters** เปิด Sheet ด้านขวา มี filter สองกลุ่ม (filter Role แบบเก่าถูกถอดพร้อม enum ของ role — status จึงเป็น field filter เดียว):

- **Status** — ปุ่ม toggle สองปุ่ม: **Active** (`is_active = true`) และ **Inactive** (`is_active = false`) ไม่มีตัวเลือก "all" แบบสามสถานะ; การล้างทั้งสองปุ่มถอด filter ทั้งหมด — ปิดทั้งสองเทียบเท่าไม่มีเงื่อนไข status (แสดงทุกแถว) ลิงก์ **Clear** ปรากฏเมื่อมี status ใดถูกเลือก
- **Deleted** — checkbox ชื่อ "Show soft-deleted users" เมื่อปิด (ค่าเริ่มต้น) query จะต่อท้าย `deleted_at: null`; เมื่อเปิด แถวที่ถูก soft-delete จะโผล่ในตารางพร้อม badge `Deleted` สีแดงข้างชื่อ user

เมื่อมี filter ใด active ปุ่ม **Clear All Filters** จะปรากฏที่ท้าย Sheet และ chip ของ filter ที่ active ปรากฏในแถบใต้ header

### 2.3 Header actions

ปุ่มสามปุ่มปรากฏในแถว action ของ header จากซ้ายไปขวา:

- **Fetch Keycloak** — เรียก `userService.fetchKeycloakUsers()` → `POST /api-system/fetch-user` spinner แทนที่ไอคอนขณะ request กำลังทำงาน; เมื่อสำเร็จ toast ยืนยันการ sync และทั้งตารางและแถบ Directory โหลดใหม่ ครอบด้วย `<Can permission="user.create">`
- **Export** — export CSV ฝั่ง client (ใช้ยูทิลิตี `generateCSV` / `downloadCSV` รวมกับ `auditCsvFields(normalizeAudit(u))` ต่อแถว) export หน้าแถวที่โหลดอยู่ในปัจจุบันด้วย **7** คอลัมน์: `username`, `email`, `is_active` (ป้าย "Status"), `created_at`, `created_by`, `updated_at`, `updated_by` — สองคอลัมน์ชื่อ actor ของ audit เป็นของใหม่ตั้งแต่ sync ครั้งก่อน timestamp ใน CSV เป็นค่า ISO แบบสัมบูรณ์จาก `normalizeAudit()` เสมอ ไม่เคยเป็นสตริงเวลาสัมพัทธ์ที่เซลล์ตารางแสดง ปุ่มถูก disable ขณะโหลดหรือเมื่อตารางว่าง ชื่อไฟล์: `users-<YYYY-MM-DD>.csv` ไม่ gate ด้วย `<Can>`
- **Add User** — นำทางไป `/users/new` ครอบด้วย `<Can permission="user.create">` ทางลัด "Add User" ใน empty-state (prop `addAction` ของ `ListEmptyState` แสดงเมื่อตารางไม่มีแถว) **ก็** ครอบด้วย `<Can permission="user.create">` เช่นกัน (`UserManagement.tsx` บรรทัด 752) — gate โดย commit `239b4a9` (2026-06-10, "feat(rbac): gate Add/Edit/Delete on Management pages with `<Can>`") ที่ gate Add/Edit/Delete ข้ามเจ็ดหน้า Management พร้อมกัน หน้านี้ฉบับก่อนระบุว่าปุ่ม empty-state ไม่มี gate; ที่จริงมี และเกิดก่อน baseline 2026-07-29 ของงานนี้เอง — ข้อผิดพลาดที่มีอยู่ก่อน ไม่ใช่ drift ใหม่

### 2.4 Row actions

แต่ละแถวมี `DropdownMenu` (ปุ่มไอคอน ⋯) ที่มี **สี่** รายการ (ใหม่ตั้งแต่ sync ครั้งก่อน) แต่ละรายการครอบด้วย gate `<Can>`:

- **Edit** (`<Can permission="user.update">`, ไม่มี `clusterId`) — นำทางไป `/users/:id/edit`
- **View History** (`<Can permission="activity_log.read" clusterId={BACKSTAGE_SCOPED_RECORD}>`, ใหม่) — เปิด `ActivityTrailSheet` ที่ใช้ร่วมกันสำหรับ record ของ user นี้ (`entityType="user"`) ใช้ `clusterId` แบบ sentinel ระดับแพลตฟอร์มแทน cluster ใดเฉพาะ เพราะ user ไม่เคย scope อยู่กับ cluster เดียว; ฟีเจอร์ Activity Trail แบบ cross-cutting เดียวกันที่บันทึกบน [clusters](/th/backstage/clusters)/[business-units](/th/backstage/business-units) ด้วย ใช้ `onSelect` ไม่ใช่ `onClick` เพื่อให้ dropdown ปิดสนิทก่อน sheet เปิด — หลีกเลี่ยงการชนกันของ focus-trap ระหว่างสองชั้น Radix
- **Delete** (`<Can permission="user.delete">`) — ตั้ง state `deleteId`; trigger `ConfirmDialog` (§5.3) การ submit เรียก `DELETE /api-system/user/:id`
- **Hard Delete** (ก็ `<Can permission="user.delete">` คั่นด้วย `DropdownMenuSeparator` ภายใน gate เดียวกัน) — ตั้ง state `hardDeleteUser`; เปิด Dialog ยืนยันแบบพิมพ์ (§5.4) ซึ่งยังแสดงปุ่ม clipboard "copy username" สำหรับ super-admin เท่านั้น

session ที่ถือเพียง `user.read` เห็น dropdown ที่ไม่มีสี่รายการนี้เลย — gate ถอดรายการออกทั้งหมดแทนการ disable

### 2.4a Bulk action (เฉพาะ super-admin, ใหม่ตั้งแต่ sync ครั้งก่อน)

`enableRowSelection={isSuperAdmin}` — checkbox ของแถว render เฉพาะ session ของ super-admin (การตรวจ flag super-admin ไม่ใช่ permission key `user.*`) การเลือกหนึ่งแถวขึ้นไปเผย toolbar เหนือตาราง: **Delete** (เปิด `ConfirmDialog` ธรรมดา "Delete `<n>` user(s)... They can be restored later.") และ **Hard Delete** (เปิด dialog ยืนยันด้วยรหัสสุ่ม 6 ตัวอักษร, §5.5) และ **Clear** แต่ละ bulk action ยิงหนึ่ง request ต่อแถวที่เลือก (`Promise.allSettled` ทำต่อแม้บางรายการล้มเหลว) แล้วแสดง toast ผลรวม การเลือกมี scope อยู่ที่สถานะหน้า/filter ปัจจุบันและล้างอัตโนมัติเมื่อหน้า ขนาดหน้า การค้นหา การเรียงลำดับ หรือ filter เปลี่ยน

### 2.5 Audit columns

สองคอลัมน์ audit แสดงเสมอ ตอนนี้ render โดย factory `auditColumns()` ที่ใช้ร่วมกัน (`../carmen-backstage/src/components/auditColumns.tsx`) แทนตัวจัดรูปแบบเฉพาะหน้า:

| ส่วนหัวคอลัมน์ | Field ที่ render |
|---|---|
| Created | `AuditMeta variant="cell"` — เวลาสัมพัทธ์ (เช่น "5mo ago") ในบรรทัดแรก ชื่อ actor ในบรรทัดที่สอง โดยมี timestamp แบบสัมบูรณ์ `YYYY-MM-DD HH:mm:ss` เป็น tooltip `title` เมื่อ hover ไม่พิมพ์ในบรรทัด |
| Updated | render แบบเดียวกัน มาจาก `normalizeAudit(row).updated` — render `-` เมื่อไม่มีรายการนั้น |

ทั้งสองคอลัมน์อ่านผ่าน `normalizeAudit()` (`../carmen-backstage/src/utils/audit.ts`) ซึ่งลอง shape **nested** `audit.created`/`audit.updated` ก่อน และ fallback ไปคอลัมน์ flat `created_at`/`created_by_name` เฉพาะเมื่อรายการ nested ไม่มี — ไม่ใช่กลับกัน คอลัมน์ Updated ไม่ถูกระงับด้วยการเปรียบเทียบ `updated_at === created_at` ธรรมดา; `normalizeAudit()` ละ `updated` ออกจากผลลัพธ์เว้นแต่ `everEdited` เป็น true (actor ของ updated ที่ resolve แล้วมี `name` หรือ — หากไม่มีชื่อ — timestamp ต่างจาก `created.at`) ดังนั้นแถวที่ถูกแก้ไขโดย actor ที่ไม่ถูก resolve/ไม่มีชื่อยังแสดงค่า Updated ตราบที่ timestamp ต่างกัน

เมื่อเปิด toggle filter "Show soft-deleted users" คอลัมน์ audit ที่สามจะถูกต่อท้าย:

| ส่วนหัวคอลัมน์ | Field ที่ render |
|---|---|
| Deleted By | `AuditMeta variant="cell"` บน `normalizeAudit(row).deleted` (สไตล์ destructive-red); แสดง `-` สำหรับแถวที่ไม่ถูกลบ |

เวลา render เป็นแบบสัมพัทธ์ ("5mo ago") โดยมี timestamp แบบสัมบูรณ์ตาม timezone ท้องถิ่นใน attribute `title` ของเซลล์ — ไม่แสดงตัวบ่งชี้ UTC offset และการ export CSV (§2.3) เป็นที่เดียวที่คอลัมน์เหล่านี้ยังคงส่ง timestamp แบบสัมบูรณ์ที่ parse ได้เสมอ

## 3. `UserEdit` — โหมด create (`/users/new`)

โหมด create render การ์ดเดียวชื่อ **"Account details"** (`isNew ? "Account details" : "Edit account"`) พร้อมคำอธิบาย "Fill in the details for the new user" title ของ `PageHeader` คือ "Add User", subtitle "Create a new user" และทั้งหน้าถูกจำกัดความกว้างแล้ว (`mx-auto max-w-5xl`) เพื่อให้ฟอร์มอ่านง่าย ตรงกับหน้า create ของ `ClusterEdit` ไม่มีการ์ด hero, ไม่มีการ์ด Access และไม่มีปุ่ม Change Password — สิ่งเหล่านี้ปรากฏหลังบันทึก record เท่านั้น (`!isNew`)

**ตั้งแต่การปรับความสม่ำเสมอของดีไซน์ (commit `d21c57c`, #220) เจ็ด field จาก `UserFormData` ถูกจัดกลุ่มเป็นสาม section ที่มีป้ายกำกับ** แทนที่จะเป็น grid สองคอลัมน์แบบแบนหนึ่งเดียว — layout สองคอลัมน์แบบ row-major เดิมฉีก First/Middle/Last Name ข้ามสามแถวและอ่านเป็น "First → Last → Middle":

| Section | Field | Layout |
|---|---|---|
| Sign-in details ("How this person is identified and reached") | `username` (จำเป็น; `disabled={!isNew}`), `email` (จำเป็น) | 2 คอลัมน์ |
| Display name ("Shown across the platform. First and last name are required.") | `firstname` (**จำเป็น — ใหม่**), `middlename` (optional), `lastname` (**จำเป็น — ใหม่**) ตามลำดับนั้น จากนั้น `alias_name` (optional) ด้านล่าง | 3 คอลัมน์สำหรับแถวชื่อ ตามลำดับการอ่านที่เป็นธรรมชาติ — แทน grid แบบ row-major เดิมที่อ่านเป็น First → Last → Middle; `alias_name` อยู่แถวของตัวเอง |
| Status | `is_active` (checkbox, ค่าเริ่มต้น `true`) | — |

**`firstname` และ `lastname` ตอนนี้จำเป็น** — ทั้งคู่มี attribute HTML `required` และถูกตรวจโดย preflight ฝั่ง client (`validateOne`) ก่อน submit; ใหม่ตั้งแต่ sync ครั้งก่อน ซึ่งตอนนั้นทุก field ยกเว้น `username`/`email` เป็น optional คำใบ้ท้ายใต้ปุ่ม Save/Cancel ในโหมด create อ่านว่า "Next you will set a password and assign business units" — บัญชีที่สร้างที่นี่ยังไม่มีรหัสผ่านและยังไม่มีการมอบหมาย BU

ไม่มี field `password` บนฟอร์ม create — credential ถูกตั้งภายหลังผ่าน dialog admin-reset Change Password หรือผ่าน Keycloak — และไม่มี field access/role: select `platform_role` แบบเก่าถูกถอดพร้อม migration RBAC การให้สิทธิ์ Backstage เป็นขั้นตอนแยกต่างหากบน `/backstage/user-backstage` (ดู [Backstage Roles](/th/backstage/rbac))

Submit เรียก `POST /api-system/user` เมื่อสำเร็จ หาก response มี `id` หน้าจะ redirect ไป `/users/:id/edit` ด้วย `{ replace: true }` (เพื่อให้ Back ไปที่ list ไม่ใช่ฟอร์ม create) หากไม่มี `id` กลับมาจะ redirect ไป `/users`

## 4. `UserEdit` — โหมด view/edit (`/users/:id/edit`)

หน้าเริ่มใน **โหมด view** (`editing = false`) `BackLink` (component back-navigation ที่ใช้ร่วมกัน ตอนนี้ใช้ข้ามหน้า edit ประมาณหนึ่งโหล — commit `d56e1cc`, #262) อยู่เหนือการ์ด **`UserIdentityHero`**: avatar ขนาด `size-14` (initials fallback จาก `firstname`/`lastname` มิฉะนั้นเป็นสองตัวอักษรแรกของ username/email โดยวางรูป `avatar_url` แบบ presigned ทับเมื่อมี — โหลดเป็น `user.avatar_url || profile.avatar_url` ซ่อนอีกครั้งเมื่อโหลดผิดพลาด), ชื่อเต็มของ user เป็น `<h1>` เดียวของหน้า, chip ของ username/email/alias, badge Active/Inactive, บรรทัดสรุป — "Access to `<n>` business unit(s) across `<m>` cluster(s)" หรือ "No access assigned yet" — และ ใหม่ตั้งแต่ sync ครั้งก่อน บรรทัด audit-actor `created`/`updated` ที่ render โดย `<AuditMeta variant="header">` ในโหมด view ช่อง actions ของ hero แสดงปุ่ม **View History** (`<Can permission="activity_log.read" clusterId={BACKSTAGE_SCOPED_RECORD}>`, ใหม่ มองเห็นไม่ว่าโหมด edit) บวกสองปุ่มที่ render เฉพาะขณะ `!editing`: **Change Password** และ **Edit** — ทั้งคู่ตอนนี้ครอบด้วย `<Can permission="user.update">` (ก่อนหน้านี้มีเพียง Edit ที่มี gate นั้น; Change Password ไม่มี gate) การคลิก **Edit** ตั้ง `editing = true` บันทึกสถานะฟอร์มปัจจุบันลง `savedFormData` ซ่อนสองปุ่มนั้น (Save และ Cancel ปรากฏภายในการ์ดฟอร์มแทน) และเผยการ์ดฟอร์มที่ชื่อ "Edit account"

**ไม่มีการ์ด "User Details" แยกที่ปรากฏตลอดอีกแล้ว** การปรับดีไซน์ที่จัดกลุ่มฟอร์มบัญชีเป็น section (§3, commit `d21c57c`) ห่อ *ทั้งการ์ด* — รวม branch `editing ? <Input> : <ReadOnlyField>` ของมัน — ด้วย `{editing && (...)}` ทำให้เส้นทาง render แบบอ่านอย่างเดียวเข้าถึงไม่ได้ในตอนนี้: ในโหมด view ไม่มีอะไรระหว่าง hero กับการ์ด Access render เลย และเจ็ด field identity มองเห็นได้เฉพาะผ่าน chip/badge ของ Hero (username, email, alias, สถานะ active) หรือโดยการคลิก Edit สิ่งนี้แทนที่พฤติกรรมเดิมที่การ์ดซึ่งมองเห็นถาวรแสดงทั้งเจ็ด field เป็น `div` แบบอ่านอย่างเดียวแม้ในโหมด view

มีสองสิ่งซ้อนอยู่ใต้ hero: การ์ดรายละเอียดบัญชีที่อธิบายใน §3/§4.1 (เฉพาะขณะ `editing`) และ — สำหรับ user ที่มีอยู่เท่านั้น — การ์ด **Access** ที่รวมกันใบเดียว (`UserAccessTree` โครงสร้างไม่เปลี่ยนจาก sync ครั้งก่อน)

### 4.1 การ์ดรายละเอียดบัญชี (เฉพาะขณะ edit)

- **เงื่อนไขการ render**: ทั้งการ์ด — ไม่ใช่แค่ input — ถูก gate ด้วย `editing` แสดงเสมอในโหมด create (`editing` เริ่มต้นเป็น `isNew`) และแสดงในโหมด edit หลังคลิกปุ่ม Edit ของ hero เท่านั้น
- **Section**: โครงสร้างเหมือนฟอร์ม create (§3) — Sign-in details / Display name / Status — ชื่อ "Edit account" แทน "Account details"
- `username` เป็น `disabled={!isNew}` เสมอและเปลี่ยนไม่ได้หลังสร้าง; `firstname`/`lastname` จำเป็นเหมือนตอน create ทุกประการ
- **Save Changes** → `PUT /api-system/user/:id` พร้อมแนบ `doc_version` ที่โหลดมา; เมื่อสำเร็จ `fetchUser()` re-fetch (refresh `doc_version` ด้วย) และ `setEditing(false)` กลับสู่โหมด view `409` ที่เก่าแสดง toast ความขัดแย้งและโหลด record ใหม่แทน
- **ปุ่ม Cancel** → คืน `formData` จาก `savedFormData` เรียก `setEditing(false)` ไม่เรียก API; ในโหมด create ปุ่มเดียวกันนำทางไป `/users` แทน (`isNew ? () => navigate("/users") : handleCancelEdit`) ทั้งสองยังผูกเป็น keyboard shortcut ผ่าน `useGlobalShortcuts`: `Ctrl`/`⌘`+`S` submit ฟอร์มขณะ `editing && !saving`; `Escape` เรียก `handleCancelEdit()` เฉพาะขณะ `editing && !isNew` — ไม่ทำอะไรในโหมด create (shortcut Escape ไม่ trigger พฤติกรรม "navigate to /users" ของปุ่มในโหมด create)

### 4.2 การ์ด Access (`UserAccessTree`) — รวม Clusters + Business Units ใหม่ตั้งแต่ sync ครั้งก่อน

ลำดับชั้นเดียวสำหรับทั้ง cluster และ BU: `groupAccessByCluster()` พับสมาชิกภาพ `tb_cluster_user` และการมอบหมาย `tb_user_tb_business_unit` ของ user เป็นรายการ **กลุ่ม cluster** แต่ละกลุ่มแสดงชื่อ cluster (ลิงก์ไป `/clusters/:clusterId` — **ยังไม่ใช่ route ที่ลงทะเบียน**; ยืนยันซ้ำกับ `App.tsx` ปัจจุบันซึ่งลงทะเบียนเฉพาะ `/clusters`, `/clusters/new` และ `/clusters/:id/edit` — การคลิกชื่อ cluster ในการ์ดนี้ยังชนหน้า catch-all `NotFound` แบบ `*` ของ SPA ไม่ใช่หน้าจอ edit ของ cluster), code, badge role ต่อ cluster ของ user และ badge Active/Inactive ตามด้วย business unit ที่มอบหมายภายใน cluster นั้น การมอบหมาย BU ใดที่ cluster ของมันเองไม่อยู่ในสมาชิกภาพของ user จะรวมเข้ากลุ่มท้าย **"Other business units"** เพื่อไม่ให้สิ่งใดหล่นหายเงียบ ๆ แต่ละแถว BU แสดงชื่อ (ลิงก์ไป `/business-units/:id/edit` — route ที่ลงทะเบียนจริง), code, บรรทัด audit แบบกะทัดรัด (ใหม่ตั้งแต่ sync ครั้งก่อน — `latestActor()` เลือกอันที่เกี่ยวข้องระหว่าง `updated`/`created` และ render ผ่าน `<AuditMeta variant="compact">`), badge role ต่อ BU, badge `Default` (blue outline, `is_default`), badge Active/Inactive และไอคอน Remove (ถังขยะ)

header ของการ์ดแสดง "`<n>` business unit(s) across `<m>` cluster(s)" และปุ่ม **Add BU** การแก้ไข gating สองข้อตั้งแต่ sync ครั้งก่อน:

- **ปุ่ม Add BU** — มองเห็นเฉพาะเมื่อ `canAddBU` เป็น true: `hasPermission('cluster.update', { clusterId })` ประเมินข้ามสมาชิกภาพ cluster ของ user เอง **ไม่ใช่** แค่ "user สังกัดอย่างน้อยหนึ่ง cluster" (การตรวจของฉบับก่อน) ก่อนหน้านี้ไม่ได้บันทึกว่ามี gate เลย
- **ปุ่ม Remove (ถังขยะ) ต่อแถว BU** — ตอนนี้ครอบด้วย `<Can permission="cluster.update" clusterId={bu's own cluster_id}>` (cluster_id ของ BU เอง) scope ที่ cluster ของ BU นั้นเฉพาะ (ไม่ใช่สมาชิกภาพที่กว้างกว่าของผู้ดู) และ fallback เป็น sentinel ที่ไม่มีวันตรงกับ cluster จริงเมื่อ cluster ของ BU เองไม่ถูก resolve (กลุ่ม "Other business units") ก่อนหน้านี้ไม่ได้บันทึกว่ามี gate เลย

ยังคงไม่มีตัวควบคุม Add/Remove สำหรับ *สมาชิกภาพ cluster เอง* บนหน้านี้ — มีเพียงการมอบหมาย BU ที่แก้ไขที่นี่; สมาชิกภาพ cluster จัดการบนหน้า edit ของ cluster

### 4.3 การ์ด MCP tokens (`UserMcpTokensCard`) — ใหม่, 2026-10-14

สำหรับ user ที่มีอยู่ (ไม่ใช่โหมด create) `UserEdit` render `UserMcpTokensCard` หลังการ์ด Access (`UserEdit.tsx:842`) เพิ่มโดย `fda00568` (#350) แสดงรายการ MCP token (token ส่วนตัวที่ user สร้างสำหรับผู้ช่วย AI) ที่บุคคลนั้นถือ เพื่อให้ผู้ดูแลทำ offboarding ได้:

- **Gate** ทั้งการ์ดครอบด้วย `<Can permission="user.read">` และการ fetch ถูกข้ามหากไม่มี key นั้น ปุ่ม **Revoke all MCP tokens** ครอบเพิ่มด้วย `<Can permission="user.update">`
- **ข้อมูล** `GET /api-system/user/:id/mcp-tokens` (`userService.listMcpTokens`) คืนแถวโดยไม่มี token ดิบ; ตารางแสดง Name, Token (prefix ที่เก็บไว้บวก ellipsis), Created, Expires, Last used ("Never" เมื่อว่าง) และ badge Status ที่คำนวณใน SPA — Revoked (ตั้ง `revoked_at`), Expired (`expires_at` ผ่านไปแล้ว) หรือ Active แถวที่ไม่ active จางลง skeleton แสดงขณะโหลด "No MCP tokens" เมื่อว่าง และการโหลดล้มเหลวแสดง toast "Could not load MCP tokens"
- **Revoke all** ปุ่มถูก disable ขณะโหลดหรือเมื่อไม่มีแถว Active เปิดการยืนยันแบบ destructive ("All N unrevoked token(s) of "<name>" will stop working immediately. This cannot be undone.") และเรียก `DELETE /api-system/user/:id/mcp-tokens`; toast รายงาน `revoked_count` ของ server และ list โหลดใหม่ ไม่มีการเพิกถอนรายต่อ token ที่นี่
- **Stale-response guard** การ์ดเพิกเฉย response ที่มาถึงหลัง route ย้ายไป user อื่นหรือการ์ด unmount (`currentIdRef` / `mountedRef`) เพื่อไม่ให้ token ของ user หนึ่งแสดงบนหน้าของ user อื่น
- **Backend** ทั้งสอง route อยู่ใน `McpTokensAdminController` ของ gateway (`apps/backend-gateway/src/mcp/mcp-tokens-admin.controller.ts`): `GET user/:user_id/mcp-tokens` ต้องมี `user.read`, `DELETE user/:user_id/mcp-tokens` ต้องมี `user.update` (Backstage permission guard); การเพิกถอนแบบ bulk ถูกบันทึกพร้อม actor และเป้าหมาย และไม่มี `doc_version`

## 5. Dialogs

### 5.1 Dialog Add BU

ถูก trigger โดยปุ่ม **Add BU** ใน header ของการ์ด Access บน `/users/:id/edit` (§4.2) — render เฉพาะเมื่อ `canAddBU` เป็น true

Field ใน dialog:

1. **Cluster** — select ที่เติมจาก `userClusters` (สมาชิกภาพ cluster ที่มีอยู่ของ user) การเลือก cluster trigger การเรียก API (`GET /api-system/business-units?...&advance={"where":{"cluster_id":"..."}}` — endpoint ของ BU เป็นพหูพจน์) เพื่อโหลด BU ของ cluster นั้น
2. **Business Unit** — select ที่เติมจาก BU ของ cluster โดยกรองตัด BU ที่ user ถูกมอบหมายอยู่แล้วออก (`availableBUs`) แสดงเฉพาะหลังเลือก cluster
3. **BU Role** — select ที่มีค่า `Admin` และ `User`

ไม่มี checkbox `is_default` ใน dialog นี้ field `is_default` แสดงบนแถวการมอบหมาย BU ที่มีอยู่แต่ไม่ถูกตั้งระหว่าง flow Add BU ปัจจุบันไม่มีพื้นผิว Backstage SPA ใดตั้ง `is_default`; flag เขียนได้เฉพาะที่ระดับ backend API หรือ DB

Submit: ตรวจซ้ำ `hasPermission('cluster.update', { clusterId: selectedClusterId })` กับ cluster ที่เลือกจริง (ไม่ใช่แค่ `canAddBU` ที่กว้างกว่า) ก่อนเรียก `businessUnitService.createUserBusinessUnit({ user_id, business_unit_id, role })` → `POST /api-system/user/business-units` เมื่อสำเร็จ dialog ปิด toast ยืนยัน และ `fetchUser()` re-fetch ปุ่ม **Add** ถูก disable ขณะ request กำลังทำงานหรือหากยังไม่ได้เลือก BU (การลบผ่านไอคอนถังขยะ — gate ด้วย `<Can permission="cluster.update" clusterId={bu's own cluster_id}>` (cluster_id ของ BU เอง), §4.2 — เรียก `deleteUserBusinessUnit(id)` → `DELETE /api-system/user/business-units/:id` ซึ่งตรวจซ้ำกับ cluster ของ BU เองก่อนยิงด้วย)

### 5.2 Dialog Change Password

ถูก trigger โดยปุ่ม **Change Password** ที่มองเห็นใน header ของ `/users/:id/edit` เมื่ออยู่ในโหมด view

Field:

- **New Password** (input รหัสผ่าน) — จำเป็น; ตรวจ: ขั้นต่ำ 6 ตัวอักษร
- **Confirm Password** (input รหัสผ่าน) — จำเป็น; ต้องตรงกับ New Password

การตรวจทำฝั่ง client ตอน submit (ไม่ใช่ตอน blur) ข้อความ error แสดงในบรรทัดเหนือฟอร์ม

Submit: `PUT /api-system/user/:id/reset-password` พร้อม body `{ newPassword }` เมื่อสำเร็จ dialog ปิดและ toast ยืนยัน — ไม่มีการ re-fetch profile และไม่มีการ refresh `AuthContext` ปุ่ม **Update Password** แสดง spinner ขณะ request กำลังทำงาน

### 5.3 ยืนยัน Soft Delete

ถูก trigger โดย **Delete** ในเมนู row action บน `UserManagement`

ใช้ component `ConfirmDialog` ที่ใช้ร่วมกัน — dialog Yes/No แบบง่าย Title: "Delete User" คำอธิบาย: "Are you sure you want to delete this user? This action cannot be undone." ป้ายปุ่มยืนยัน: "Delete" (variant destructive) ไม่ต้องพิมพ์ยืนยัน

Submit: `DELETE /api-system/user/:id` (soft delete — ตั้ง `deleted_at`)

### 5.4 ยืนยัน Hard Delete

ถูก trigger โดย **Hard Delete** ในเมนู row action บน `UserManagement`

`Dialog` แบบกำหนดเอง (ไม่ใช่ `ConfirmDialog` ที่ใช้ร่วมกัน) Title: "Permanently Delete User" พร้อมไอคอนเตือน destructive dialog แสดง `username || email` ของ user เป้าหมาย (พร้อมชื่อเต็มด้านล่าง) ในกล่องข้อมูลที่เน้น แล้วให้ผู้ปฏิบัติพิมพ์ค่านั้นลงในช่อง input

ปุ่ม **Permanently Delete** ยัง disable จนกว่า `hardDeleteConfirm === (hardDeleteUser?.username || hardDeleteUser?.email || '')` การ fallback ไปที่ `email` ใช้เมื่อ `username` ไม่มีหรือว่าง

Submit: `DELETE /api-system/user/:id/hard` dialog ปิดไม่ได้ขณะ request ลบกำลังทำงาน (`hardDeleting = true`) **ใหม่ตั้งแต่ sync ครั้งก่อน:** สำหรับ session ของ super-admin ปุ่มไอคอน clipboard เล็กข้าง username/อีเมลที่แสดงจะคัดลอกค่านั้น (`navigator.clipboard.writeText`, ไอคอน `Check` ยืนยันเป็นเวลา 2 วินาที) — เป็นความสะดวก ไม่ใช่การควบคุมด้านความปลอดภัย

### 5.5 ยืนยัน Bulk Soft Delete และ Bulk Hard Delete (เฉพาะ super-admin, ใหม่ตั้งแต่ sync ครั้งก่อน)

ถูก trigger โดย **Delete**/**Hard Delete** ใน toolbar การเลือก (§2.4a) มองเห็นเฉพาะเมื่อ `isSuperAdmin` และเลือกอย่างน้อยหนึ่งแถว

**Bulk Soft Delete** ใช้ `ConfirmDialog` ที่ใช้ร่วมกัน Title: `Delete <n> user(s)` คำอธิบาย: "Soft-delete the selected user(s)? They can be restored later." ป้ายยืนยัน: "Delete." เมื่อยืนยัน ยิง `DELETE /api-system/user/:id` หนึ่งครั้งต่อแถวที่เลือก (ทำต่อแม้บางรายการล้มเหลว) และแสดง toast ผลรวม

**Bulk Hard Delete** เป็น `Dialog` แบบกำหนดเอง (ไม่ใช่ `ConfirmDialog`) Title: `Permanently Delete <n> User(s)` พร้อมไอคอนเตือน destructive แสดงรายการ user ที่เลือกทั้งหมดตาม username/อีเมล/id ในกล่องที่เลื่อนได้ แล้วให้ผู้ปฏิบัติพิมพ์ **รหัสตัวอักษรผสมตัวเลขสุ่ม 6 ตัว** ที่สร้างใหม่ทุกครั้งที่ dialog เปิด (input แปลงเป็นตัวพิมพ์ใหญ่อัตโนมัติขณะพิมพ์) — กลไกการยืนยันที่ต่างอย่างมีนัยสำคัญจาก "พิมพ์ username ที่แน่นอน" ของ flow แถวเดี่ยว เพราะไม่มีตัวระบุร่วมเดียวข้ามหลายแถว ปุ่ม **Permanently Delete** ยัง disable จนกว่าค่าที่พิมพ์ตรงกับรหัสที่สร้างทุกประการ เมื่อยืนยัน ยิง `DELETE /api-system/user/:id/hard` หนึ่งครั้งต่อแถวที่เลือกและแสดง pattern toast ผลรวมเดียวกัน

## 6. UI state ที่คงไว้

หน้า list เขียน 6 key ลง `localStorage` เพื่อให้ state ของ filter และ pagination รอดจากการโหลดหน้าใหม่ (key `role_filters_users` แบบเก่าหายไปพร้อม filter ของ role) หน้า edit ไม่เขียน key `localStorage`

| Key | ชนิดที่เก็บ | สิ่งที่คงไว้ |
|---|---|---|
| `search_users` | string | คำค้นปัจจุบัน |
| `page_users` | number (string) | หมายเลขหน้าปัจจุบัน (รีเซ็ตเป็น `1` เมื่อ filter เปลี่ยน) |
| `perpage_users` | number (string) | จำนวนแถวต่อหน้า |
| `sort_users` | string | คอลัมน์/ทิศทางการเรียงปัจจุบัน |
| `status_filters_users` | JSON array | ค่า filter status ที่ active (`["true"]` / `["false"]` / `[]`) |
| `filter_users_deleted` | JSON boolean | สถานะ toggle Show soft-deleted |

## 7. Screenshots

> **TODO:** Screenshot ถูกเลื่อนไปยัง batch screenshot ของ Platform ที่จะมาถึง ดู `.specs/2026-05-17-screenshots-coverage-checklist.md` สำหรับแผนครอบคลุมข้ามโมดูล **หมายเหตุ (2026-09-05):** ตั้งแต่หน้านี้ถูกจับภาพครั้งล่าสุด คอลัมน์ identity/status ของ list ถูกออกแบบใหม่เป็นเซลล์เดียวที่ยุบรวมและการแสดง Active/Inactive แบบไม่สมมาตร, action View History บนแถวและปุ่มบน hero ปรากฏขึ้น และโหมด view ของหน้า edit สูญเสียการ์ด User Details แยกไปทั้งหมด (Hero ตอนนี้แสดง identity ในโหมด view ทั้งหมด) — การจับภาพในอนาคตควรเล็งที่เลย์เอาต์ปัจจุบันที่อธิบายใน §2/§4

## 8. References

- `../carmen-backstage/src/App.tsx` — guard `requiredPermission` + `feature="users"` บนสาม route ของ user (บล็อก route บรรทัด 295–318) (`SITEMAP.md` ยังแสดงแถว "Authenticated" ก่อน RBAC และล้าหลังโค้ด)
- `../carmen-backstage/src/pages/UserManagement.tsx` และ `userManagement/UserDirectorySummary.tsx` — หน้า list: คอลัมน์ identity ที่ยุบรวมและคอลัมน์ Status แบบไม่สมมาตร (`fd1f6ae`, #219), แถบสรุป Directory ที่อ่าน `getDirectorySummary()`, `getNameDisplay`, คอลัมน์จำนวน BU, filter, header action (Fetch Keycloak/Add User ที่ gate ด้วย `<Can>`, Export ไม่ gate), เมนู row action ที่ gate ด้วย `<Can>` (Edit / View History / Delete / Hard Delete), bulk soft/hard-delete ของ super-admin พร้อมการเลือกแถว, คอลัมน์ audit
- `../carmen-backstage/src/pages/UserEdit.tsx` และ `userEdit/{UserIdentityHero,UserAccessTree}.tsx` — หน้า create/view/edit: การ์ดรายละเอียดบัญชีแบบแบ่ง section ที่ render เฉพาะขณะ `editing` (`d21c57c`, #220), บรรทัด audit ของ Hero + ปุ่ม View History, toggle Edit และ Change Password ที่ gate ด้วย `<Can>`, การตรวจ permission `canAddBU`/Remove ที่ scoped, dialog Add BU, การเดินสาย `doc_version`, พฤติกรรม `username` ที่ disable ในโหมด edit
- `../carmen-backstage/src/utils/audit.ts` และ `src/components/{auditColumns.tsx,AuditMeta.tsx}` — `normalizeAudit()`/`latestActor()` และตัว render เซลล์แบบเวลาสัมพัทธ์พร้อม tooltip ที่ใช้ทั่วหน้านี้
- `../carmen-backstage/src/components/activityTrail/{ActivityTrailSheet,useRowActivityTrail}.tsx` และ `src/utils/permissions.ts` (`BACKSTAGE_SCOPED_RECORD`) — ฟีเจอร์ View History
- `../carmen-backstage/src/utils/docVersion.ts` — helper optimistic-lock
- `../carmen-backstage/src/services/userService.ts` — พื้นผิว API: ทุก endpoint ที่อ้างในหน้านี้ รวม `getDirectorySummary` (`GET /api-system/user/summary`)
- Cross-links: [users](/th/backstage/users) (landing), [Data Model](/th/backstage/users/data-model) (มุมมอง schema), [Lifecycle](/th/backstage/users/lifecycle) (มุมมองการดำเนินการ), [rbac permissions](/th/backstage/rbac/permissions) (การประกอบ gate), [clusters](/th/backstage/clusters) (แก้ไข `tb_cluster_user`), [business-units](/th/backstage/business-units) (พื้นผิวอื่นที่แก้ไข `tb_user_tb_business_unit`)
