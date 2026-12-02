---
title: User — วงจรชีวิตผู้ใช้ (Lifecycle)
description: การสร้าง, ปิดใช้งาน, hard/soft delete และการรีเซ็ตรหัสผ่าน
published: true
date: 2026-12-02T12:48:32.000Z
tags: book/backstage, users, lifecycle
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# User — Lifecycle

> **At a Glance**
> **การดำเนินการที่ครอบคลุม:** create (ตอนนี้ต้องมี `firstname`/`lastname` ไม่ใช่แค่ `username`/`email`) · edit · activate/deactivate (`is_active`) · soft-delete · hard-delete (เดี่ยว + bulk, เฉพาะ super-admin) · admin password reset · Keycloak sync · gate การ sign-in ด้วย effective permissions &nbsp;·&nbsp; **ไม่มีในผลิตภัณฑ์นี้:** SSO · MFA · OAuth · การรีเซ็ตรหัสผ่านผ่านลิงก์อีเมล &nbsp;·&nbsp; **Endpoint:** service method 9 ตัว (8 ตัวใต้ `/api-system/user` รวม endpoint directory-summary; Keycloak sync ที่ `/api-system/fetch-user`) &nbsp;·&nbsp; **ผลข้าม entity:** การมอบหมาย cluster (อ่านอย่างเดียวที่นี่) · การมอบหมาย BU (แก้ไขที่นี่ผ่าน dialog Add BU ตรวจ permission ตาม cluster เป้าหมาย) · การมอบหมาย role แบบ RBAC (แก้ไขที่ `/backstage/user-backstage` ไม่ใช่ที่นี่) &nbsp;·&nbsp; **Concurrency:** optimistic lock ด้วย `doc_version` ตอน save

## 1. Overview

หน้านี้ครอบคลุมทุกการดำเนินการที่เปลี่ยนแปลงข้อมูลซึ่ง admin ทำกับ record ของ user ผ่าน Platform SPA: การสร้างบัญชี, การแก้ไข field identity, การสลับ flag `is_active`, การ soft-delete และ hard-delete, การรีเซ็ตรหัสผ่านโดยไม่ต้องใช้ credential ปัจจุบันของ user และการดึง record ของ user จาก Keycloak เข้าฐานข้อมูลของแพลตฟอร์ม โมเดลข้อมูลที่รองรับการดำเนินการเหล่านี้ (นิยาม field, enum, constraint) อยู่ที่หน้าพี่น้อง [Data Model](/th/backstage/users/data-model)

ผลิตภัณฑ์ไม่ได้ implement SSO, MFA, OAuth หรือการรีเซ็ตรหัสผ่านผ่านลิงก์อีเมล การจัดการ credential ทั้งหมดถูกมอบหมายให้ Keycloak; SPA ทำการ push รหัสผ่านแบบ admin-override ผ่าน endpoint `reset-password` และการ sync แบบ pull-from-Keycloak ผ่าน endpoint `fetch-user` — ไม่มีลิงก์รีเซ็ตแบบบริการตนเองที่ส่งไปยังกล่องจดหมายของ user

ขอบเขตการเปลี่ยนแปลงแบ่งเป็นสามพื้นผิว หน้านี้ (หน้าจอ edit ของ user) เป็นเจ้าของ identity ของ user (field ของ `tb_user` + `tb_user_profile`) และการมอบหมาย BU (`tb_user_tb_business_unit`) การมอบหมาย cluster (`tb_cluster_user`) เป็นแบบอ่านอย่างเดียวบนหน้าจอนี้และแก้ไขจากหน้า edit ของ cluster; user ต้องมีสมาชิกภาพ cluster อย่างน้อยหนึ่งแห่งก่อนจึงจะมอบหมาย BU ได้ สิทธิ์ platform-admin (การมอบหมาย role แบบ RBAC) แก้ไขบนหน้าจอ `/backstage/user-backstage` แยกต่างหาก — ดู [Backstage Roles](/th/backstage/rbac); §4 ด้านล่างครอบคลุมว่าการมอบหมายเหล่านั้น gate การ sign-in อย่างไร

## 2. Create flow

**Trigger:** ปุ่ม "Add User" ใน header ของ `UserManagement` (`/users`) ครอบด้วย `<Can permission="user.create">` เรียก `navigate("/users/new")` ซึ่ง render `UserEdit.tsx` ด้วย `isNew = true` ตัว route `/users/new` เองถูกป้องกันด้วย `requiredPermission="user.create"`

**Endpoint:** `POST /api-system/user` ผ่าน `userService.create(formData)`

**Request body:** อ็อบเจกต์ `UserFormData` เต็มถูก post ตามที่เป็น 7 field ของมัน ซึ่งตอนนี้จัดกลุ่มบนฟอร์มเป็นสาม section ที่มีป้ายกำกับ — Sign-in details / Display name / Status (การปรับดีไซน์ commit `d21c57c`, #220) — คือ:

| Field | ชนิด | หมายเหตุ |
| ----- | ---- | -------- |
| `username` | string | จำเป็น; ตั้งครั้งเดียว; input เปิดใช้เฉพาะตอน create — เป็น `disabled={!isNew}` ในฟอร์ม |
| `email` | string (email) | จำเป็น |
| `firstname` | string | **จำเป็น (ใหม่ตั้งแต่ sync ครั้งก่อน)** — มี attribute HTML `required` และถูกตรวจโดย preflight ฝั่ง client ก่อน submit; เก็บใน `tb_user_profile` |
| `middlename` | string | optional; เก็บใน `tb_user_profile` |
| `lastname` | string | **จำเป็น (ใหม่ตั้งแต่ sync ครั้งก่อน)** — การตรวจเดียวกับ `firstname`; เก็บใน `tb_user_profile` |
| `alias_name` | string | optional |
| `is_active` | boolean | ค่าเริ่มต้น `true` ตอน create |

ก่อนหน้านี้จำเป็นเพียง `username` และ `email`; ตอนนี้ `firstname`/`lastname` ก็จำเป็นด้วย กรณี "field ขั้นต่ำที่ต้องมี" จึงเป็นสี่ field ไม่ใช่สอง

ไม่มี field รหัสผ่านแยกต่างหากใน `UserFormData` บัญชีถูกสร้างโดยไม่มี credential ใน payload ของ SPA; admin ต้องใช้ปุ่ม "Change Password" (§6) หลังสร้าง หรือ credential ของ user ถูกจัดการโดย Keycloak ทั้งหมด

ไม่มี field สิทธิ์เข้าถึงเช่นกัน: การสร้างบัญชี **ไม่** ให้สิทธิ์ Backstage ด้วยตัวเอง user ใหม่ไม่มีการมอบหมาย role แบบ RBAC เลย ดังนั้น sign-in gate (§4) จะปฏิเสธเขาจนกว่าผู้ปฏิบัติจะมอบหมาย role บน `/backstage/user-backstage` (ประวัติ: จนถึง 2026-06-10 ฟอร์มมี field `platform_role` ที่ค่าของมันตัดสินสิทธิ์เข้าถึง — ถูกถอดพร้อม migration RBAC; ดู [Backstage Roles](/th/backstage/rbac))

**สำเร็จ:** เมื่อ `POST` สำเร็จ SPA เรียก `navigate('/users/:id/edit', { replace: true })` (โดย `:id` คือ UUID ของ user ที่เพิ่งสร้าง) สลับไปที่ route edit ของ record ใหม่ เนื่องจากทั้งสอง route render component `UserEdit` ตัวเดียวกัน React จึงรักษา state ไว้ข้ามการนำทาง — `editing` ถูกกำหนดเริ่มต้นเป็น `true` บน `/users/new` และไม่มีสิ่งใดรีเซ็ต — หน้าจึงอยู่ในโหมด edit หลัง create; มีเพียงการเข้า `/users/:id/edit` ใหม่ (เช่นจาก list) เท่านั้นที่เปิดในโหมด view `toast.success('User created successfully')` ปรากฏ

**ล้มเหลว:** response `4xx`/`5xx` ใด ๆ ถูกดักและแสดงเป็น `setError("Failed to save user: " + detail)` ในแถบแจ้งเตือนสีแดงด้านบนฟอร์ม

## 3. Edit flow

**Trigger:** รายการ "Edit" ในเมนู row action (ตาราง `/users` ครอบด้วย `<Can permission="user.update">`) นำทางไป `/users/:id/edit` ซึ่งเปิดในโหมด view ปุ่ม "Edit" — ตอนนี้เป็นส่วนของช่อง action ของการ์ด `UserIdentityHero` (เฉพาะโหมด view) ไม่ใช่ปุ่มเปล่า ๆ ใน header — (ก็ครอบด้วย `<Can permission="user.update">`) เรียก `handleEditToggle()` ซึ่งบันทึก `formData` ปัจจุบันลง `savedFormData` และตั้ง `editing = true`

**Endpoint:** `PUT /api-system/user/:id` ผ่าน `userService.update(id, formData)` โดยต่อท้าย `doc_version` ที่โหลดมาใน payload เมื่อมี (optimistic lock — ดู [Data Model](/th/backstage/users/data-model) §2.1) การ save ที่เก่า (`409`) แสดง toast "changed by someone else" และโหลด record ใหม่ผ่าน `fetchUser()` แทนการเขียนทับ

**ล็อก username:** input `username` มี `disabled={!isNew}` จึงถูก disable เสมอในโหมด edit SPA ส่งอ็อบเจกต์ `formData` เต็มรวม `username` เสมอ; การจัดการ field นี้ของ backend บน `PUT` ไม่สะท้อนใน source ของ SPA

**การสลับโหมด:** การคลิก "Edit" เผยปุ่ม "Save" และ "Cancel" "Cancel" เรียก `handleCancelEdit()` ซึ่งคืน `formData` เป็น snapshot ที่เก็บตอน `handleEditToggle()` — ไม่เรียก API การเปลี่ยนแปลงที่ยังไม่บันทึกถูกติดตามโดยเปรียบเทียบ `formData` กับ `savedFormData` ด้วย `JSON.stringify`; hook `useUnsavedChanges` จะถาม user ก่อนนำทางหากมีการเปลี่ยนแปลงค้าง Save และ Cancel ยังผูกเป็น keyboard shortcut ผ่าน `useGlobalShortcuts`: `Ctrl`/`⌘`+`S` submit ฟอร์มขณะ `editing && !saving`; `Escape` เรียก `handleCancelEdit()` เฉพาะขณะ `editing && !isNew` (ไม่ทำอะไรในโหมด create)

**สำเร็จ:** `toast.success('Changes saved successfully')` ปรากฏ; หน้า re-fetch user จาก server ผ่าน `fetchUser()` และออกจากโหมด edit

**ล้มเหลว:** `setError("Failed to save user: " + detail)` แสดง error ในแถบแจ้งเตือน

## 4. Activate / Deactivate

**Field:** boolean `is_active` บน `tb_user` (nullable, default `false` ที่ระดับ DB; SPA กำหนดเริ่มต้นเป็น `true` สำหรับ record ใหม่และอ่าน `user.is_active ?? true` ตอนโหลด record ที่มีอยู่)

**UI:** checkbox ชื่อ "Active" ในการ์ดรายละเอียดบัญชี (ดู [UI Screens](/th/backstage/users/ui-screens) §4.1) — การ์ดนั้นทั้งใบ รวม checkbox render เฉพาะขณะ `editing` ดังนั้น branch โหมด view แบบ `Badge` ของมันเองเข้าถึงไม่ได้; สถานะ Active/Inactive ที่ผู้ดูเห็นจริงในโหมด view มาจาก badge ของ `UserIdentityHero` แทน checkbox แก้ไขได้เฉพาะเมื่อฟอร์มอยู่ในโหมด edit; การ toggle อัปเดต `formData.is_active` การเปลี่ยนแปลงถูกบันทึกเมื่อ "Save" ครั้งถัดไปผ่าน request `PUT /api-system/user/:id` ปกติ — ไม่มี endpoint toggle เฉพาะ

**ผลต่อการ sign-in:** เมื่อ `is_active` เป็น `false` แถวของ user ยังอยู่ในฐานข้อมูลแต่แอปสินค้าคงคลังปลายทางปฏิบัติต่อบัญชีเหมือนถูกบล็อก `AuthContext` ของ Platform SPA ไม่ตรวจ `is_active` ตอน login เอง — gate ถูกบังคับโดยแอปที่ใช้งาน

**Sign-in gate ของ Platform SPA (แยกจาก `is_active`):** บัญชีสามารถ sign-in เข้า Backstage SPA ได้หรือไม่ ตัดสินตอน login ด้วย **effective permissions** ไม่ใช่ field ใดบนแถว user `login()` fetch `GET /api/user/permission/backstage` และรับ session เข้าเฉพาะเมื่อถืออย่างน้อยหนึ่ง permission (ระดับแพลตฟอร์มหรือ cluster-scoped), มี flag super-admin หรือใช้ข้อยกเว้น bootstrap (จำนวน user ทั้งหมด 0–1 ช่องทางหนีของ admin คนแรก); มิฉะนั้น session บางส่วนถูกรื้อและฟอร์มแสดง "Access Denied. You are not authorized to access this platform." (ประวัติ: จนถึง 2026-06-10 gate นี้เป็น allow-list ของ `platform_role` — `ALLOWED_ROLES` — ถูกถอดใน `carmen-backstage` commit `5f629f2`) ขั้นตอนเต็ม รวมลำดับการ resolve ของ `hasPermission` และ edge case สำหรับ tester อยู่ใน [Backstage Roles](/th/backstage/rbac) §3 และ [RBAC Permissions](/th/backstage/rbac/permissions) §4–§5 — หน้านี้ไม่ทำซ้ำ

**ความเป็นอิสระจาก soft-delete:** `is_active = false` เป็น flag ที่ย้อนกลับได้; soft-delete ประทับ `deleted_at` และซ่อนแถวจากมุมมอง list เริ่มต้น สองสถานะเป็นอิสระต่อกัน — record อาจ inactive โดยไม่ถูก soft-delete หรือถูก soft-delete ขณะที่ยังมี `is_active = true`

## 5. Soft delete vs. Hard delete

### 5.1 Soft delete

**Trigger:** รายการ "Delete" ใน dropdown ของ row action (`DropdownMenuItem` ครอบด้วย `<Can permission="user.delete">`) ใน `UserManagement` เรียก `handleDelete(row.original.id)` ซึ่งตั้ง state `deleteId`

**Dialog ยืนยัน:** component `ConfirmDialog` เปิดพร้อม title "Delete User" และข้อความ "Are you sure you want to delete this user? This action cannot be undone." ต้องกดปุ่มเดียว ("Delete") — ไม่ต้องพิมพ์ยืนยัน

**Endpoint:** `DELETE /api-system/user/:id` ผ่าน `userService.delete(id)`

**ผลฝั่ง server:** backend ประทับ `deleted_at` (และ `deleted_by_id` / `deleted_by_name`) บนแถว `tb_user`; แถวไม่ถูกลบทางกายภาพ

**พฤติกรรมมุมมอง list:** โดยค่าเริ่มต้น query ของ list เพิ่ม `where.deleted_at = null` (ผ่าน `buildAdvance()`) จึงซ่อนแถวที่ถูก soft-delete การ toggle "Show soft-deleted users" (state `showDeleted`, checkbox ใน panel filter) ถอดเงื่อนไขนั้น เมื่อเปิด `showDeleted` และแถวมี `deleted_at` ไม่เป็น null คอลัมน์ Name render badge "Deleted" สีแดง (tooltip `title` อ่านว่า "Deleted by &lt;deleted_by_name&gt;" เมื่อมีชื่อ) และคอลัมน์ "Deleted By" ที่แสดง `deleted_at` + `deleted_by_name` ปรากฏในตาราง

**สำเร็จ/ล้มเหลว:** `toast.success('User deleted successfully')` หรือ `toast.error('Failed to delete user', ...)`

### 5.2 Hard delete

**Trigger:** รายการ "Hard Delete" (พร้อมไอคอน `AlertTriangle`) ใน dropdown ของ row action ครอบด้วย `<Can permission="user.delete">` เช่นเดียวกับ soft delete เรียก `handleHardDelete(row.original)` ซึ่งตั้ง state `hardDeleteUser` และเปิด dialog แบบกำหนดเอง

**Dialog ยืนยันแบบพิมพ์:** title ของ dialog คือ "Permanently Delete User" แสดง `username` ของ user (fallback เป็น `email`) และชื่อเต็ม ผู้ปฏิบัติต้องพิมพ์ค่าที่แน่นอนของ `hardDeleteUser?.username || hardDeleteUser?.email` ลงใน input ข้อความ; ปุ่ม "Permanently Delete" เป็น `disabled` จนกว่า `hardDeleteConfirm === (hardDeleteUser?.username || hardDeleteUser?.email)` นั่นหมายความว่า: หากมี `username` ผู้ปฏิบัติพิมพ์ username; หากไม่มี `username` (เช่น record ที่ sync จาก Keycloak ซึ่งมีแค่อีเมล) ผู้ปฏิบัติพิมพ์อีเมล

**Endpoint:** `DELETE /api-system/user/:id/hard` ผ่าน `userService.hardDelete(id)`

**ผลต่อแถว join:** ทั้ง `tb_cluster_user.user_id → tb_user.id` และ `tb_user_tb_business_unit.user_id → tb_user.id` ประกาศ `onDelete: NoAction` ใน Prisma platform schema การ hard-delete แถว `tb_user` จึงล้มเหลวที่ระดับฐานข้อมูลหากมีแถว `tb_cluster_user` หรือ `tb_user_tb_business_unit` อ้างอิง user — เอนจินฐานข้อมูลจะยก foreign-key violation แทนการ cascade SPA แสดงเป็น `toast.error('Failed to permanently delete user', ...)` ผู้ปฏิบัติต้องลบหรือ soft-delete สมาชิกภาพ cluster และ BU ของ user ก่อน hard delete จึงจะสำเร็จ

**สำเร็จ:** `toast.success('User permanently deleted')`; ตารางและแถบสรุป Directory โหลดใหม่ทั้งคู่

**ทางลัดคัดลอก username สำหรับ super-admin (ใหม่ตั้งแต่ sync ครั้งก่อน):** เมื่อ `isSuperAdmin` เป็น true dialog ยืนยันแสดงปุ่ม clipboard เล็ก ๆ ข้าง username/อีเมลที่แสดง ซึ่งคัดลอกไปยัง clipboard (`navigator.clipboard.writeText`, ไอคอน `Check` ยืนยันเป็นเวลา 2 วินาที) — เป็นความสะดวกสำหรับการวางสตริงยืนยันที่แน่นอน ไม่ใช่การควบคุมด้านความปลอดภัย

### 5.3 Bulk soft delete และ bulk hard delete (เฉพาะ super-admin, ใหม่ตั้งแต่ sync ครั้งก่อน)

**Trigger:** checkbox ของแถวบน `UserManagement` render เฉพาะเมื่อ `isSuperAdmin` เป็น true (`enableRowSelection={isSuperAdmin}` บน `DataTable`) — นี่เป็นการตรวจความสามารถของ super-admin ไม่ใช่ permission key `user.*` การเลือกหนึ่งแถวขึ้นไปเผย toolbar การเลือกพร้อมปุ่ม **Delete** และ **Hard Delete**; การเลือกถูกรีเซ็ตเมื่อหน้า, ขนาดหน้า, การค้นหา, การเรียงลำดับหรือ filter เปลี่ยน เพื่อให้แถวนอกหน้าจอไม่เคยค้างถูกเลือกเงียบ ๆ

**Bulk soft delete:** Delete เปิด `ConfirmDialog` ธรรมดา ("Delete `<n>` user(s)... They can be restored later."); เมื่อยืนยัน `DELETE /api-system/user/:id` หนึ่งครั้งต่อ user ที่เลือกยิงผ่าน `Promise.allSettled` ตามด้วย toast ผลรวม (`Deleted N user(s)` หรือคำเตือนสำเร็จบางส่วนที่ระบุทั้งสองจำนวน)

**Bulk hard delete:** Hard Delete เปิด dialog ที่แสดงรายการ user ที่เลือกทั้งหมดตาม username/อีเมล และสร้างรหัสตัวอักษรผสมตัวเลขสุ่ม 6 ตัวที่ผู้ปฏิบัติต้องพิมพ์ซ้ำให้ตรง (แปลงเป็นตัวพิมพ์ใหญ่ตามที่พิมพ์) — กลไกการยืนยันที่ต่างอย่างมีนัยสำคัญจากข้อกำหนด "พิมพ์ username ที่แน่นอน" ของ flow แถวเดี่ยว เลือกเช่นนี้เพราะไม่มีตัวระบุร่วมเดียวข้ามหลายแถว เมื่อยืนยัน `DELETE /api-system/user/:id/hard` หนึ่งครั้งต่อ user ที่เลือกยิงผ่าน `Promise.allSettled` ด้วย pattern toast ผลรวมเดียวกัน ข้อควรระวังเรื่อง FK-cascade เดียวกับ §5.2 ใช้ต่อแถว — user ที่มีสมาชิกภาพ cluster/BU ที่ยังใช้งานจะล้มเหลวเงียบ ๆ เข้าไปในจำนวน "failed" ของ toast ผลรวม ไม่ได้บล็อกส่วนที่เหลือของ batch

## 6. Admin-initiated password reset

**Trigger:** ปุ่ม "Change Password" (พร้อมไอคอน `KeyRound`) เป็นส่วนของช่อง action ของการ์ด `UserIdentityHero` บน `/users/:id/edit` (มองเห็นเฉพาะเมื่อ `!isNew && !editing`) **เช่นเดียวกับปุ่ม Edit ข้างเคียง ตอนนี้มันถูกครอบด้วย `<Can permission="user.update">`** — ก่อนหน้านี้ไม่มี gate ในหน้าเลยและ render ให้ session ใดก็ตามที่ผ่าน route guard `user.update`; gate ของหน้านี้เองซ้ำซ้อนในเชิงหน้าที่กับ route guard แต่มีอยู่ใน source ปัจจุบัน เรียก `handleOpenPasswordDialog()` ซึ่งรีเซ็ต field ของ dialog และตั้ง `showPasswordDialog = true`

**Field ของ dialog:**

| Field | การตรวจ |
| ----- | ------- |
| New Password | จำเป็น; ขั้นต่ำ 6 ตัวอักษร (`newPassword.length < 6` ปฏิเสธฝั่ง client) |
| Confirm Password | จำเป็น; ต้องเท่ากับ New Password |

**ไม่** ต้องใช้รหัสผ่านปัจจุบันของ user — นี่คือ admin override หากการตรวจล้มเหลว ข้อความ `passwordError` แบบ inline ปรากฏภายใน dialog

**Endpoint:** `PUT /api-system/user/:id/reset-password` ผ่าน `userService.resetPassword(id, newPassword)` พร้อม body `{ newPassword }`

**พฤติกรรมหลังเรียก:** เมื่อสำเร็จ dialog ปิดและ `toast.success('Password changed successfully')` ปรากฏ SPA ไม่ re-fetch record ของ user, ไม่ refresh `AuthContext` และไม่ส่งอีเมลแจ้งเตือน user เมื่อล้มเหลว `passwordError` ถูกตั้งเป็น `'Failed to change password: ' + detail` และแสดงภายใน dialog

สำหรับการเปลี่ยนรหัสผ่านด้วยตนเองโดย user เอง ดู [profile](/th/backstage/profile)

## 7. Keycloak sync

**Trigger:** ปุ่ม "Fetch Keycloak" (ไอคอน `RefreshCw`) ใน header ของ `UserManagement` เรียก `handleFetchKeycloak()` ซึ่งตั้ง `syncing = true` และเรียก `userService.fetchKeycloakUsers()`

**Endpoint:** `POST /api-system/fetch-user` (ไม่มี request body จาก SPA)

**ผล:** backend ดึงรายชื่อ user ปัจจุบันจาก Keycloak และ upsert record ที่ตรงกันเข้า `tb_user` หลังการเรียก SPA trigger การโหลดตารางใหม่ด้วย `setPaginate(prev => ({ ...prev }))` และ refresh แถบสรุป Directory ปุ่มแสดงไอคอน `Loader2` หมุนและป้าย "Fetching..." ขณะ `syncing` เป็น true

**การควบคุมการเข้าถึง — แก้ไขตั้งแต่ sync ครั้งก่อน:** ตอนนี้ปุ่มครอบด้วย `<Can permission="user.create">` — ก่อนหน้านี้ไม่มี gate ในหน้าเลย (session `user.read` ใดก็เห็นและคลิกได้) มองเห็นเฉพาะ session ที่ถือ `user.create`; การบังคับใช้ที่ backend ยังเป็นเส้นแบ่งความปลอดภัยจริงไม่ว่ากรณีใด

## 8. ผลข้าม entity

**MCP token (offboarding)** User สร้าง MCP token สำหรับผู้ช่วย AI ด้วยตัวเอง (`api/user/mcp-tokens` ใน gateway) ผู้ดูแลที่ถือ `user.update` สามารถเพิกถอนทุก token ที่ยังไม่ถูกเพิกถอนของ user จากการ์ด MCP tokens บนหน้า edit (`DELETE /api-system/user/:user_id/mcp-tokens`; ดู [UI Screens](/th/backstage/users/ui-screens) §4.3) — คำอธิบายของการ์ดเองบอกให้ทำเช่นนี้เมื่อ offboarding การดำเนินการ activate/deactivate และ delete ของโมดูลนี้ (§4, §5) ไม่เรียกมัน; ไม่ได้ตรวจสำหรับหน้านี้ว่าการ deactivate ทำให้ token เป็นโมฆะที่อื่นด้วยหรือไม่


**การมอบหมาย cluster (`tb_cluster_user`):** หน้าจอ edit ของ user (`UserEdit.tsx`) แสดงสมาชิกภาพ cluster ของ user แบบอ่านอย่างเดียว ซ้อนอยู่ในการ์ด `UserAccessTree` (ซึ่งมาแทนการ์ด Clusters แยกเดิม) dialog Add BU query business unit ที่กรองด้วย `cluster_id` จากแถว `tb_cluster_user` ที่มีอยู่ของ user — ต้องมีสมาชิกภาพ cluster ก่อนจึงจะมอบหมาย BU ได้ ตัวสมาชิกภาพ cluster เองถูกสร้างและลบจากหน้า edit ของ cluster ไม่ใช่ที่นี่

**การมอบหมาย BU (`tb_user_tb_business_unit`):** การ์ด `UserAccessTree` บนหน้าจอ edit ของ user มีปุ่ม "Add BU" ที่เปิด dialog สองขั้น: เลือก cluster (จากสมาชิกภาพที่มีอยู่ของ user) แล้วเลือก BU จาก cluster นั้น **การตรวจ permission แก้ไขตั้งแต่ sync ครั้งก่อน:** ตัวปุ่ม Add BU render เฉพาะเมื่อ `canAddBU` เป็น true — คำนวณเป็น `hasPermission('cluster.update', { clusterId })` ข้ามสมาชิกภาพ cluster ของ user เอง ไม่ใช่แค่ "user สังกัดอย่างน้อยหนึ่ง cluster" (ฉบับก่อนปะปนเงื่อนไขเบื้องต้นของข้อมูลกับการตรวจ permission; `handleAddBU` ยังตรวจซ้ำกับ cluster เฉพาะที่เลือกใน dialog ก่อน submit เพราะ admin อาจถือ `cluster.update` บน cluster ใด cluster หนึ่งของ user แต่ไม่ใช่อันที่เลือกจริง) การเรียก `businessUnitService.createUserBusinessUnit()` (`POST /api-system/user/business-units`) เขียนแถวใหม่ลง `tb_user_tb_business_unit` ด้วย `user_id`, `business_unit_id` และ `role` ที่เลือก แถว BU ที่มีอยู่ลบได้ผ่านปุ่มไอคอนถังขยะข้างแต่ละรายการ — ตอนนี้ครอบด้วย `<Can permission="cluster.update" clusterId={bu's own cluster_id}>` (cluster_id ของ BU เอง) (scope ที่ cluster ของ BU เอง ไม่ใช่สมาชิกภาพที่กว้างกว่าของผู้ดู และ fallback เป็น sentinel ที่ไม่มีวันตรงกับ cluster จริงเมื่อ cluster ของ BU ไม่ถูก resolve ดังนั้นแถว "Other business units" ที่กำพร้า fail closed) — ซึ่งเรียก `businessUnitService.deleteUserBusinessUnit(id)` (`DELETE /api-system/user/business-units/:id`) หลัง `ConfirmDialog`

สำหรับพฤติกรรม FK cascade ที่กระทบ join เหล่านี้เมื่อ hard delete ดู §5.2 (และคู่ bulk ของมัน §5.3)

## 9. References

**แหล่ง SPA (หลัก):**
- `../carmen-backstage/src/services/userService.ts` — API method ทั้ง 9 ตัว: `getAll`, `getById`, `getDirectorySummary`, `create`, `update`, `delete`, `hardDelete`, `resetPassword`, `fetchKeycloakUsers`
- `../carmen-backstage/src/pages/UserManagement.tsx` — `ConfirmDialog` ของ soft-delete, dialog ยืนยันแบบพิมพ์ของ hard-delete (+ ปุ่มคัดลอก username สำหรับ super-admin), dialog bulk soft/hard-delete (เฉพาะ super-admin ยืนยันด้วยรหัสสุ่ม), handler "Fetch Keycloak" ที่ gate ด้วย `<Can permission="user.create">`, toggle "Show soft-deleted users", logic filter `buildAdvance()`, gate `<Can>` บน row action
- `../carmen-backstage/src/pages/UserEdit.tsx` และ `userEdit/{UserIdentityHero,UserAccessTree}.tsx` — dialog "Change Password" (`handleResetPassword` ตอนนี้ gate ด้วย `<Can permission="user.update">`), `handleSubmit` (create/update รับรู้ `doc_version` preflight ของ field จำเป็น), `handleCancelEdit` (การสลับโหมด), `handleAddBU` / `handleDeleteBU` (การมอบหมาย BU การตรวจ permission แบบ `canAddBU` / `<Can>` ที่ scoped), `<Can permission="user.update">` บน toggle Edit
- `../carmen-backstage/src/utils/docVersion.ts` — helper optimistic-lock ที่ `handleSubmit` ใช้
- `../carmen-backstage/src/context/AuthContext.tsx` — gate effective-permissions ของ `login()` และข้อยกเว้น bootstrap (§4)

**แหล่ง schema:**
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` (backend HEAD `3bae0679d`) — FK `onDelete: NoAction` บน `tb_cluster_user.user_id` และ `tb_user_tb_business_unit.user_id`; model `tb_user` (บรรทัด 582 ณ backend HEAD `c9d788829`); `doc_version` เพิ่มลง `tb_user`/`tb_user_profile` เมื่อ 2026-07-16

**Cross-links:**
- [users](/th/backstage/users) — หน้า landing ของโมดูล: ภาพรวม, แนวคิดหลัก, แผนที่การนำทาง
- [Data Model](/th/backstage/users/data-model) — เอกสารอ้างอิง schema: นิยาม field, enum, constraint, divergence ของ SPA
- [rbac](/th/backstage/rbac) — login gate แบบ effective-permissions, การมอบหมาย role (`/backstage/user-backstage`) และข้อยกเว้น bootstrap ที่อ้างใน §4
- [profile](/th/backstage/profile) — การเปลี่ยนรหัสผ่านด้วยตนเองโดย user ที่ sign-in อยู่
