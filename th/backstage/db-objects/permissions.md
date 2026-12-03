---
title: DB Objects — สิทธิ์ (Permissions)
description: คีย์ใดคุมแต่ละส่วนและ endpoint ของ DB Objects (sql_workbench.* สำหรับ route สแกนและ apply; db_object.* สำหรับที่เก็บกลาง) ผู้ถือที่ seed ไว้ และความไม่ตรงกันระหว่าง route กับรายการที่ QA ควรคาดไว้
published: true
date: 2026-12-02T12:25:10.000Z
tags: book/backstage, db-objects, permissions
editor: markdown
dateCreated: 2026-12-02T12:16:04.000Z
---

# DB Objects — Permissions

> **At a Glance**
> **ด่าน route:** `sql_workbench.read` + feature `sql_workbench` &nbsp;·&nbsp; **ที่เก็บกลาง:** `db_object.read` / `.manage` / `.approve` &nbsp;·&nbsp; **สแกน / apply ราย BU:** `sql_workbench.read` / `.manage` &nbsp;·&nbsp; **ผู้ถือที่ seed ไว้:** Backstage Admin เท่านั้น

## 1. ภาพรวม

คีย์สองตระกูลมาพบกันในหน้าเดียว `sql_workbench.*` คุมการแตะ schema ของ tenant (สแกน ลอง apply drop) `db_object.*` คุมที่เก็บกลาง (อ่าน เขียน อนุมัติ) ผู้ใช้ต้องมีทั้งสองตระกูลจึงจะใช้หน้านี้ได้ครบ

## 2. ตารางสิทธิ์

| ส่วน / endpoint | คีย์ |
|---|---|
| Route `/db-objects`, แถวใน nav | `sql_workbench.read` + feature `sql_workbench` |
| `GET api-system/db-objects` (รายการ), `GET :id`, `GET :id/deploy-log`, `GET :id/activity`, `GET activity`, `GET activity/:activity_id` | `db_object.read` |
| `POST`, `PUT :id`, `POST import`, `POST upload`, `DELETE :id` — Save, Add from a migration file, Import, Remove from central store | `db_object.manage` (UI: `canAuthor`) |
| `POST :id/approve` — Approve | `db_object.approve` (UI: `canApprove`) |
| `GET api/config/:bu_code/sql-query/db-objects/fingerprints` — สแกน BU | `sql_workbench.read` |
| `POST api/config/:bu_code/sql-query/db-objects/:id/apply` `{action: apply\|drop, dry_run}` — Try, Apply, Remove | `sql_workbench.manage` (dry-run ด้วย; UI: `canApply`) |
| โหลดรายการ BU เพื่อสแกน | สิทธิ์เข้าถึงรายการ BU (`fetchAllBusinessUnits`) |

การ apply หรือ drop จริงยังถูกปฏิเสธที่ฝั่ง server ถ้านิยามยังไม่อนุมัติ ("This definition is not approved — approve it before applying it for real")

## 3. ด่านสิทธิ์ไม่ตรงกัน (พฤติกรรมที่สังเกตได้)

route และแถวใน nav ตรวจ `sql_workbench.read` แต่รายการกลางที่หน้าโหลดเป็นอย่างแรกต้องมี `db_object.read` ทั้งสองเป็นคีย์แยกกัน custom role จึงถือตัวหนึ่งโดยไม่มีอีกตัวได้:

| Role ถือ | สิ่งที่ QA เห็น |
|---|---|
| `sql_workbench.read` อย่างเดียว | nav แสดง **DB Objects (all BUs)** หน้าเปิดได้ แล้วแสดง "Could not load the central definitions" |
| `db_object.read` อย่างเดียว | ไม่มีแถวใน nav และ route guard บล็อก `/db-objects` |
| ทั้งสอง | หน้าใช้งานได้แบบอ่านอย่างเดียว |

role ที่ seed ไว้ไม่เจอกรณีนี้ (Backstage Admin ถือทั้งสองตระกูล Support Manager ไม่มีเลย) ให้ทดสอบด้วย custom role

## 4. สิทธิ์ที่ seed ไว้

| Role | `sql_workbench.*` | `db_object.*` |
|---|---|---|
| Backstage Admin | มี | มี |
| Support Manager | ไม่มี | ไม่มี |
| Support Staff | ไม่มี | ไม่มี |
| Security Officer | ไม่มี | ไม่มี |

## 5. แหล่งข้อมูลอ้างอิง

- `../carmen-backstage/src/App.tsx`, `src/components/nav/backstageNav.ts`, `src/pages/dbObjectFleet/DbObjectFleet.tsx`
- `../carmen-turborepo-backend/apps/backend-gateway/src/config/config_sql-query/db-object-registry.controller.ts`, `config_sql-query.controller.ts`
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/seed.backstage-role-permission.data.ts` — สิทธิ์ของแต่ละ role (§4); นิยามคีย์อยู่ใน `seed.backstage-permission.data.ts`
- [DB Objects](/th/backstage/db-objects), [RBAC: Permissions](/th/backstage/rbac/permissions)
