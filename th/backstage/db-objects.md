---
title: นิยาม object กลางของ tenant (DB Objects)
description: ที่เก็บกลางของ view, function และ procedure ของ tenant — เทียบทุก BU กับนิยามแต่ละตัว อนุมัติ ลองแบบ dry-run แล้ว apply หรือ drop ข้าม BU นำเข้าจาก BU และเพิ่ม object ใหม่จากไฟล์ migration
published: true
date: 2026-12-02T12:16:04.000Z
tags: book/backstage, db-objects
editor: markdown
dateCreated: 2026-12-02T12:16:04.000Z
---

# DB Objects (นิยาม object กลางของ tenant)

**DB Objects** เก็บ**นิยามกลาง**หนึ่งชุดของ view, function และ procedure ทุกตัวที่ควรมีใน schema ของแต่ละ BU และแสดงทีละ BU ว่าตรงกับนิยามกลางหรือไม่ จากหน้าจอเดียว เจ้าหน้าที่อนุมัตินิยาม ลองกับ BU ที่เลือก (dry-run แล้ว rollback) apply จริง ลบออกจาก BU นำเข้า object ที่ BU มีอยู่แล้ว และเพิ่ม object ใหม่จากไฟล์ migration ได้ โมดูลนี้อยู่คู่กับ [SQL Workbench](/th/backstage/sql-workbench) ซึ่งทำงานกับ BU ทีละแห่ง

> **At a Glance**
> **หน้าจอ:** `DbObjectFleet` (`/db-objects`) &nbsp;·&nbsp; **Nav:** กลุ่ม Database, "DB Objects (all BUs)", `permission: 'sql_workbench.read'`, `feature: 'sql_workbench'` &nbsp;·&nbsp; **คีย์:** `db_object.read` / `.manage` / `.approve` (ที่เก็บกลาง), `sql_workbench.read` / `.manage` (สแกนและ apply ราย BU) &nbsp;·&nbsp; **API:** `api-system/db-objects` · `api/config/:bu_code/sql-query/db-objects/*` &nbsp;·&nbsp; **ตาราง:** `tb_db_object`, `tb_db_object_deploy_log`

## 1. ภาพรวม

```
นิยามกลาง (tb_db_object)
      │  อนุมัติ (hash → approved_hash)
      ▼
dry-run กับ BU ที่เลือก ── ผ่านครบทุกตัว ──► apply / drop จริง
      │                                         │
      └── ไม่เก็บอะไร                           └── หนึ่ง transaction ต่อ BU บันทึกใน tb_db_object_deploy_log
```

หน้าโหลดรายการกลาง แล้วอ่าน BU ที่ active และมี tenant schema ทุกแห่ง (ทีละสาม) และหา fingerprint ของแต่ละ object ในนั้น แถว object แต่ละแถวแสดงว่ามีกี่ BU ที่ตรง การเลือก object จะแสดงสถานะของแต่ละ BU เทียบกับนิยามกลาง

## 2. บริบททางธุรกิจ

รายงานและการเชื่อมต่อพึ่ง view และ routine ภายใน schema ของแต่ละ tenant ก่อนมีโมดูลนี้ object เหล่านี้ถูกสร้างทีละ BU ด้วยมือใน SQL Workbench และค่อย ๆ ไม่ตรงกัน ที่เก็บกลางทำให้มีนิยามเดียวเป็นต้นแบบ บังคับให้มีคนที่สองอนุมัติก่อนเปลี่ยนจริง และเก็บร่องรอยว่าใครเปลี่ยน อนุมัติ apply หรือ drop อะไร ที่ไหน

## 3. แนวคิดสำคัญ

### 3.1 นิยาม hash และการอนุมัติ

นิยามเก็บเป็น spec แบบโครงสร้าง (ชื่อ argument ชนิดที่คืน และตัวเลือกตายตัวอื่น ๆ บวก body ที่เขียนเอง) ระบบประกอบ DDL จาก spec `hash` คือ 16 ตัวอักษร hex แรกของ sha256 ของนิยาม **อนุมัติแล้ว** หมายถึง `approved_hash = hash` การแก้ไขใด ๆ เปลี่ยน hash นิยามจึงกลับเป็น "Awaiting approval" object ที่นำเข้าจะมาพร้อมการอนุมัติ ส่วน object ที่เพิ่มจากไฟล์ migration จะรออนุมัติ

### 3.2 สถานะราย BU

| สถานะ | ความหมาย |
|---|---|
| Matches central | fingerprint ของ object ใน BU เท่ากับ hash กลาง |
| Differs from central | มีอยู่แต่ต่างกัน (**Compare** แสดง diff แบบเทียบข้าง) |
| Not installed | ไม่มีใน BU |
| Unreadable | สแกน BU ไม่ได้ จึงไม่นำมาเทียบ |

### 3.3 dry-run ก่อน apply

Apply และ Remove จะกดได้ก็ต่อเมื่อ dry-run ของนิยามที่**บันทึกแล้ว**ผ่านกับ BU ที่เลือก**ทุกแห่ง** การเปลี่ยนรายการ BU ต้อง dry-run ใหม่ dry-run นิยามที่ยังไม่อนุมัติได้ แต่การ apply หรือ drop จริงจะถูกปฏิเสธจนกว่าจะอนุมัติ แต่ละ BU commit แยกกัน ด้วย `lock_timeout` 5 วินาที ภายใต้ deploy role ที่จำกัดสิทธิ์ BU ที่ล้มเหลวจะคงสภาพเดิม

### 3.4 กฎของ body

เขียนเองได้เฉพาะ body body ของ view คือ `SELECT` หนึ่งคำสั่ง body ของ routine ใช้ได้เฉพาะ `SELECT` / `INSERT` / `UPDATE` / `DELETE` — ห้ามเปลี่ยน schema นิยามที่บันทึกก่อนมี spec แบบโครงสร้าง ("stale") แก้ไข อนุมัติ หรือ apply ไม่ได้จนกว่าจะนำเข้าใหม่จาก BU

## 4. สิทธิ์

ดูตารางเต็มที่ [Permissions](/th/backstage/db-objects/permissions) โดยสรุป: route ต้องมี `sql_workbench.read` แต่รายการกลางต้องมี `db_object.read` Role ที่ seed ไว้: มีเพียง **Backstage Admin** ที่ถือ `sql_workbench.*` และ `db_object.*`

## 5. Edge Cases

| กรณี | พฤติกรรม |
|---|---|
| custom role ที่มี `sql_workbench.read` แต่ไม่มี `db_object.read` | เข้าหน้าได้จาก nav แล้วรายการกลางโหลดไม่สำเร็จ ("Could not load the central definitions") เป็นพฤติกรรมที่สังเกตได้ ดู [Permissions](/th/backstage/db-objects/permissions) §3 |
| รายงานของ BU ถือ lock บน object อยู่ | BU นั้นล้มเหลวพร้อม "A report was holding this object. Wait a moment and retry this BU only." ปุ่ม **Failed only** เลือก BU ที่ล้มเหลวใหม่ |
| Remove ขณะที่ยังมีสิ่งที่พึ่ง object นี้ | ไม่ drop object ที่พึ่งอยู่ BU จะปฏิเสธและคงสภาพเดิม |
| ยังไม่บันทึกการแก้ไข | "Save the definition first — only the saved definition is applied." |
| ปิดหน้าระหว่างรัน | BU ที่เหลือถูกข้าม ("Stopped — the page was closed") |
| เลือกไฟล์ `.down.sql` เพื่ออัปโหลด | ถูกปฏิเสธ: "A .down.sql file undoes a migration and creates nothing — pick the .up.sql file" |
| Remove from central store | ลบเฉพาะนิยาม ทุก BU ยังเก็บสำเนาของตนไว้ |

ไม่มี e2e spec ที่ครอบคลุม DB Objects

## 6. โมดูลที่เกี่ยวข้อง

- [SQL Workbench](/th/backstage/sql-workbench) — ตัวแก้ query และ object ของ BU เดียว ใช้ flag และคีย์ `sql_workbench` ร่วมกัน
- [RBAC](/th/backstage/rbac) — คีย์ `db_object.*` และ `sql_workbench.*`
- [Backstage Migrations](/th/backstage/backstage-migrations) — migration ของ schema ส่วน DB Objects ครอบคลุมเฉพาะ view, function และ procedure

## 7. แหล่งข้อมูลอ้างอิง

- `../carmen-backstage/src/pages/dbObjectFleet/{DbObjectFleet,ObjectList,ObjectDetail,UploadPanel,ImportPanel,ActivityList,ObjectActivity,SqlDiffView,fleetMatrix,fleetRequest}.tsx`, `src/services/dbObjectService.ts`
- `../carmen-turborepo-backend/apps/backend-gateway/src/config/config_sql-query/{db-object-registry,config_sql-query}.controller.ts`
- `../carmen-turborepo-backend/apps/micro-business/src/sql-query/{db-object-registry,db-object-fleet,db-object-spec,ddl-deploy-role}.ts`
- ตรวจซ้ำกับ `carmen-backstage` `d0ee59d1` และ `carmen-turborepo-backend` `0439c1646` (2026-12-02)

## 8. หน้าในโมดูลนี้

- [UI Screens](/th/backstage/db-objects/ui-screens) — ช่องสรุป รายการ object แผงรายละเอียด ขั้นตอน apply แผงอัปโหลดและนำเข้า activity
- [Permissions](/th/backstage/db-objects/permissions) — ตารางสิทธิ์และความไม่ตรงกันระหว่าง route กับรายการ
- [Data Model](/th/backstage/db-objects/data-model) — `tb_db_object`, `tb_db_object_deploy_log`, endpoint
