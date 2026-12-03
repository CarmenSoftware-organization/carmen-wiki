---
title: DB Objects — แบบจำลองข้อมูล (Data Model)
description: tb_db_object (spec แบบโครงสร้าง hash การอนุมัติ soft delete และ unique ของ type+name+args ที่ยังไม่ถูกลบ) และ tb_db_object_deploy_log แบบ append-only พร้อม enum migration และ endpoint
published: true
date: 2026-12-02T12:16:04.000Z
tags: book/backstage, db-objects, data-model
editor: markdown
dateCreated: 2026-12-02T12:16:04.000Z
---

# DB Objects — Data Model

> **At a Glance**
> **ตาราง:** `tb_db_object` · `tb_db_object_deploy_log` (เป็นเจ้าของ) &nbsp;·&nbsp; **Enum:** `enum_db_object_type`, `enum_db_object_deploy_action` &nbsp;·&nbsp; **การลบ:** soft (ที่เก็บกลาง); deploy log แบบ append-only &nbsp;·&nbsp; **Concurrency:** `doc_version`

> **แหล่งข้อมูลจริง:** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma`; migration `20261119090000_add_db_object_registry`, `20261119100000_add_ddl_deploy_role`, `20261119110000_db_object_spec_approval`

## 1. ภาพรวม

ที่เก็บกลางอยู่ใน schema backstage ที่ใช้ร่วมกัน หนึ่งแถวต่อ object ส่วน object ราย BU อยู่ใน schema ของแต่ละ tenant และไม่ถูกคัดลอกกลับยกเว้นการนำเข้า deploy log บันทึกการ apply หรือ drop จริงทุกครั้งราย BU

## 2. เอนทิตี

### 2.1 `tb_db_object`

| ฟิลด์ | คำอธิบาย |
|---|---|
| `id` | |
| `type` | `enum_db_object_type`: `view`, `function`, `procedure` |
| `name`, `identity_args` | ตัวระบุ `identity_args` ค่าเริ่มต้น `''` (view) |
| `definition` | ข้อความ DDL ที่ประกอบแล้ว |
| `spec` | JsonB นิยามแบบโครงสร้าง `NULL` = stale (บันทึกก่อนมี spec) |
| `hash` | VarChar(16) 16 ตัว hex แรกของ sha256 |
| `note` | |
| `approved_hash`, `approved_at`, `approved_by_id` | อนุมัติแล้วเมื่อ `approved_hash = hash` |
| `doc_version`, audit, `deleted_at` / `deleted_by_id` | |

**Index:** partial unique `db_object_type_name_args_live_u` (`type`, `name`, `identity_args` เฉพาะที่ยังไม่ถูกลบ); `db_object_type_name_args_idx`; `db_object_deleted_at_idx`

### 2.2 `tb_db_object_deploy_log` — append-only

| ฟิลด์ | คำอธิบาย |
|---|---|
| `db_object_id`, `object_key`, `doc_version`, `hash` | อะไรถูก deploy |
| `bu_code`, `db_schema` | ที่ไหน |
| `action` | `enum_db_object_deploy_action`: `apply`, `drop` |
| `ddl` | ข้อความที่รัน |
| `success`, `error`, `duration_ms` | ผลลัพธ์ |
| `actor_id`, `created_at` | ใคร เมื่อไร |

dry-run ไม่อยู่ใน deploy log แต่ปรากฏใน activity log เป็น "Tried apply" / "Tried drop"

## 3. Deploy role

Migration `20261119100000_add_ddl_deploy_role` สร้าง role ที่จำกัดสิทธิ์ การ apply แต่ละครั้งรันใน transaction ของ BU เดียว: ตั้ง `search_path` เป็น schema ของ BU, `lock_timeout` 5 วินาที ให้สิทธิ์ role เฉพาะที่ยังขาด แล้ว `SET LOCAL ROLE` เป็น role นั้นสำหรับคำสั่งและการตรวจเจ้าของ

## 4. Endpoint

| Endpoint | คีย์ |
|---|---|
| `GET /api-system/db-objects`, `GET :id`, `GET :id/deploy-log`, `GET :id/activity`, `GET activity`, `GET activity/:activity_id` | `db_object.read` |
| `POST /api-system/db-objects`, `PUT :id`, `POST import`, `POST upload`, `DELETE :id` | `db_object.manage` |
| `POST /api-system/db-objects/:id/approve` | `db_object.approve` |
| `GET /api/config/:bu_code/sql-query/db-objects/fingerprints` | `sql_workbench.read` |
| `POST /api/config/:bu_code/sql-query/db-objects/:id/apply` | `sql_workbench.manage` |

## 5. แหล่งข้อมูลอ้างอิง

- `apps/micro-business/src/sql-query/{db-object-registry.service,db-object-fleet.service,db-object-spec,ddl-deploy-role,db-object-activity.service}.ts`
- [DB Objects](/th/backstage/db-objects), [Permissions](/th/backstage/db-objects/permissions)
