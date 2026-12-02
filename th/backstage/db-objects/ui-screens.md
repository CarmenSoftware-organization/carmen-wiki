---
title: DB Objects — หน้าจอ UI (UI Screens)
description: DbObjectFleet — ช่องสรุป รายการ object พร้อมตัวกรองชนิดและการค้นหา แผงรายละเอียด (นิยาม การอนุมัติ สถานะราย BU dry-run apply remove ประวัติ rollout) แผงไฟล์ migration และนำเข้า และ activity log
published: true
date: 2026-12-02T12:16:04.000Z
tags: book/backstage, db-objects, ui-screens
editor: markdown
dateCreated: 2026-12-02T12:16:04.000Z
---

# DB Objects — UI Screens

> **At a Glance**
> **หน้าจอ:** `DbObjectFleet` (`/db-objects`) &nbsp;·&nbsp; **โครงหน้า:** รายการ object (ซ้าย) + แผงรายละเอียด (ขวา) &nbsp;·&nbsp; **แผง:** Add from a migration file · Import from a BU · Activity log &nbsp;·&nbsp; **การสแกน:** ทุก BU ที่ active และมี schema ทีละ 3 ลองใหม่เมื่อได้ 429

## 1. ภาพรวม

หัวหน้า "DB objects" / "The central definitions of tenant views, functions and procedures — and which BUs match them" พร้อม **Rescan all BUs**, **Add from a migration file** (`db_object.manage`) และ **Activity log** ระหว่างอ่าน BU จะแสดง "Read {{done}} / {{total}} BUs ({{ok}} readable)" BU ที่อ่านไม่ได้จะถูกแจ้งเตือนและไม่นำมาเทียบ

## 2. ช่องสรุป

| ช่อง | นับ |
|---|---|
| Central definitions | แถวในที่เก็บกลางทั้งหมด |
| Matches in every BU | นิยามที่ BU ที่อ่านได้ทุกแห่งตรงกัน |
| Need applying to a BU | นิยามที่มี BU อย่างน้อยหนึ่งแห่งไม่มีหรือไม่ตรง |
| To import from a BU | object ที่พบใน BU แต่ไม่มีนิยามกลาง บวกนิยามที่ stale |

การกดช่องกรองรายการ ใต้ช่องสรุปจะมีแถบเตือน stale เมื่อมีนิยามที่บันทึกก่อนมี spec แบบโครงสร้าง พร้อม **Import again from a BU**

## 3. รายการ object

ตัวกรองชนิด **All / View / Function / Procedure** และ "Search object name…" แต่ละแถวแสดงชื่อ ชนิด และ "All match", "{{count}} BU(s) to apply" หรือ "Awaiting approval"

## 4. แผงรายละเอียด

| ส่วน | เนื้อหา |
|---|---|
| หัวแผง | ชื่อ "Matches the central definition in {{match}} of {{total}} BUs" และ badge Approved / Awaiting approval |
| ตัวแก้ body | แก้ได้เมื่อมี `db_object.manage` และมี spec แบบโครงสร้าง ไม่เช่นนั้นเป็น SQL แบบอ่านอย่างเดียว ด้านล่างมี "DDL the system composes from the saved definition" |
| ปุ่ม | **Save** (`db_object.manage`), **Approve** (`db_object.approve`), **Remove from central store** (`db_object.manage`) |
| Business units | หนึ่งแถวต่อ BU: checkbox สถานะ **Compare** ผลลัพธ์ ตัวเลือกด่วน: BUs that need it / All / Failed only / None |
| ปุ่มรัน (`sql_workbench.manage`) | **Try on {{count}} BU(s) — no changes kept** แล้วจึง **Apply to {{count}} BU(s)** และ **Remove from {{count}} BU(s)** แต่ละปุ่มมี dialog ยืนยัน |
| Rollout history | แถว apply/drop จริงจาก deploy log |
| Activity | activity ของนิยามนี้ พร้อม diff ก่อน/หลังจาก **Show code** |

คำแนะนำในแผง: "Apply unlocks after a dry-run passes on every selected BU. Changing the BU list requires a new dry-run." และเมื่อยังไม่อนุมัติ "This version is not approved yet. It can be tried, but applying or removing it for real needs an approval."

## 5. Add from a migration file

เลือกไฟล์ `.up.sql` (≤ 1 MB) และ BU ที่ **Try it in** แล้วกด **Read the file** ไฟล์จะรันใน BU นั้นแล้ว rollback object ที่สร้างขึ้นจะแสดงเป็น **New**, **Already there, same** หรือ **Already there, differs** ("Not replaced — edit it on its own page") คำสั่งอื่นแสดงเป็น "run in the trial but not kept" ปุ่ม **Add {{count}} object(s)** บันทึกตัวใหม่ในสถานะรออนุมัติ

## 6. Import from a BU

แสดง object ที่มีใน BU แต่ไม่มีนิยามกลาง และนิยามที่ stale เลือก BU ต้นทางที่ **Import from** แล้วกด **Import {{count}} object(s)** object จะถูกคัดลอกตามที่ BU นั้นมีอยู่ทุกประการ และมาพร้อมการอนุมัติ

## 7. Activity log

ทั้งหน้า ใหม่สุดก่อน: ใคร เมื่อไร จาก IP ใด การกระทำ (Created, Read a file, Added from a file, Edited, Approved, Removed from the central store, Imported from a BU, Applied, Dropped from a BU, Tried apply, Tried drop) ผลลัพธ์และเวอร์ชัน รวมนิยามที่ถูกลบแล้ว **Load more** ใช้โหลดหน้าถัดไป

## 8. ภาพหน้าจอ

ถ่ายใหม่ในรอบถ่ายภาพหน้าจอของ Backstage

## 9. แหล่งข้อมูลอ้างอิง

- `../carmen-backstage/src/pages/dbObjectFleet/*`
- `../carmen-backstage/src/i18n/en.ts` — `pages.dbObjectFleet.*`
- [DB Objects](/th/backstage/db-objects), [Permissions](/th/backstage/db-objects/permissions), [Data Model](/th/backstage/db-objects/data-model)
