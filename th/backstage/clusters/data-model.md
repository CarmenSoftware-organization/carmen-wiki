---
title: Cluster — แบบจำลองข้อมูล (Data Model)
description: Entity ของ cluster, ความสัมพันธ์กับ BU และ user, และโมเดล licence ledger ที่มาแทน cap แบบ static เดิม (max_license_bu/max_license_users)
published: true
date: 2026-12-09T13:00:00.000Z
tags: book/backstage, clusters, data-model
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# Cluster — Data Model

> **At a Glance**
> **ตาราง:** `tb_cluster` (หลัก) &nbsp;·&nbsp; `tb_cluster_user` (ตาราง join M:N ของ user, เอกสารเต็มอยู่ที่ [users](/th/backstage/users)) &nbsp;·&nbsp; `tb_business_unit` (ฝั่ง FK `cluster_id`, เอกสารเต็มอยู่ที่ [business-units](/th/backstage/business-units)) &nbsp;·&nbsp; `tb_cluster_license` (ledger การซื้อโควตา BU ของ cluster) &nbsp;·&nbsp; `tb_cluster_note` (บันทึกภายในของเจ้าหน้าที่ + ไฟล์แนบ, ใหม่ 2026-10-26) &nbsp;·&nbsp; **Enum:** `enum_cluster_user_role` (admin/user) &nbsp;·&nbsp; **Branding:** คอลัมน์ `logo_file_token` / `avatar_file_token` ซึ่ง API resolve เป็น object `logo`/`avatar` แบบ presigned ที่ฝังมาใน response &nbsp;·&nbsp; **Audit columns:** trio มาตรฐาน `created_*`/`updated_*`/`deleted_*` บน `tb_cluster` โดย API แสดงเป็น object `audit` แบบ nested &nbsp;·&nbsp; **Concurrency:** `doc_version Int @default(0)` บน `tb_cluster` และ `tb_cluster_user` บังคับใช้เป็น optimistic lock ตอน `PUT` &nbsp;·&nbsp; **โควตา BU ไม่ใช่ field แบบ static อีกต่อไป** `tb_cluster.max_license_bu` ถูกถอดออกแล้ว โควตา BU มาจาก `tb_cluster_license` ซึ่งเป็น ledger การซื้อที่มีวันที่ โดยแถวที่ *ชนะ* (ผ่าน view `v_cluster_bu_cap`) เป็นตัวกำหนด cap ที่มีผลจริง — ดู §2.4

> **แหล่งข้อมูลหลัก (source of truth):** Prisma schema ของแพลตฟอร์มฝั่ง backend ให้อ่านไฟล์นี้ก่อนเสมอเมื่อเขียนหรืออัปเดตหน้านี้:
> - `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma`
>
> ไฟล์ `generated/client/schema.prisma` เป็นสำเนาที่ generate อัตโนมัติและไม่ใช่แหล่งอ้างอิงหลัก ledger เรื่อง licensing/โควตาแบบเต็ม (`tb_cluster_license`, `tb_business_unit_license`, `tb_subscription`, `tb_license_feature` และ view ที่เกี่ยวข้อง) เป็นขอบเขตของโมดูล **licenses** — หน้านี้บันทึกเฉพาะรูปร่างของ ledger ฝั่ง cluster; ดูโมเดลเต็มที่ [licenses](/th/backstage/licenses) เมื่อหน้านั้นพร้อมใช้งาน

## 1. Overview

`tb_cluster` คือ container ระดับ tenant บนสุดใน Carmen BLUE ทุก business unit และทุกสมาชิก user ที่ผูกกับ cluster จะอยู่ใต้แถวของ cluster Cluster แทนกลุ่ม business unit ที่ขอใบอนุญาตได้ — โดยทั่วไปคือแบรนด์โรงแรมหนึ่งแบรนด์ กลุ่มโรงแรม หรือนิติบุคคลหนึ่งราย

**ระบบ licensing ถูกปรับโครงสร้างระหว่าง 2026-07-29 ถึง 2026-09-04** (Task 2–13 ของฟีเจอร์ licensing, ประวัติใน `../carmen-backstage`) cap แบบ static สองตัวที่หน้านี้ฉบับก่อนหน้าเคยบันทึกเป็นคอลัมน์บน `tb_cluster`/`tb_business_unit` **ไม่มีอยู่อีกแล้ว**:

- `tb_cluster.max_license_bu` (`Int?`, จำกัดจำนวน BU ที่ cluster มีได้) — ถูกถอดออกจาก Prisma model โค้ดฝั่ง SPA ตัวสุดท้ายที่อ่านค่านี้ถูกลบโดย commit `7fda015` ("ลบโค้ดที่อ่าน max_license_bu ที่เหลือทั้งหมด", Task 13) ส่วน field `code`/`name`/`alias_name`/`is_active`/`info`/`doc_version`/audit-trio ของ cluster ไม่ได้รับผลกระทบ
- `tb_business_unit.max_license_users` (`Int?`, จำกัดจำนวนแถว `tb_cluster_user` ที่ระบุ BU นั้นเป็น `parent_bu_id`) — คอลัมน์ถูก **drop ออกจากฐานข้อมูลจริง** โดย migration `20260821000000_drop_bu_max_license_users` (backfill จาก `tb_business_unit_license` ก่อน; ค่าเก่าที่ค้างของหนึ่ง cluster คือ 30 ของ CARMEN-FIFO ถูกทิ้งโดยเจตนาตามหมายเหตุของ migration เอง — ค่านั้นไม่เคยถูกบังคับใช้เลยตั้งแต่ seat pool ย้ายไปอยู่ที่ view)

แทนที่ทั้งสอง cap นี้ ปัจจุบันเป็นแถวที่ *มีผลจริง* ของ ledger การซื้อที่มีวันที่:

- **โควตา BU** — `tb_cluster_license` (§2.4): การซื้อโควตา BU ของ cluster ตามช่วงเวลา โควตาที่มีผลตอนนี้คือ **แถวที่ชนะ** เพียงแถวเดียว (วันที่ปัจจุบันอยู่ใน `[start_date, end_date]` และไม่ถูกยกเลิก) ซึ่ง resolve โดย view `v_cluster_bu_cap` — ไม่ใช่ผลรวมของทุกแถว `0` (ไม่มีแถวที่ชนะ) คือศูนย์จริง ไม่เคยแปลว่า "ไม่จำกัด"
- **ที่นั่งผู้ใช้ (User seats)** — `tb_business_unit_license` (§2.5): ledger การซื้อที่นั่งรายต่อ BU ซึ่งรวมยอดจากทุก BU ของ cluster ที่มีผลอยู่ในปัจจุบันผ่าน view `v_business_unit_seat` ได้เป็น cap ที่นั่งรวมของ cluster (`total_max_license_users` ใน read shape `Cluster` ของ SPA) **ไม่มี seat pool แบบ "ไม่จำกัด" อีกแล้ว**: ตั้งแต่รอบ 2026-10 SPA ถือว่า `total_max_license_users` ที่เป็น 0/null/ไม่มี คือ **ศูนย์ที่นั่ง** (`toSeatPool()` ใน `utils/seatPool.ts`, `seatUtilization()` ใน `utils/capacity.ts`; `CapacityMeter`/`CapacityGauge` ถูกส่ง `finite`) ตรงกับ backend ซึ่ง `assertSeatAvailable` ระบุไว้ว่า cap ของ pool "never null, nothing means unlimited" (`apps/micro-cluster/src/cluster/common/seat.helper.ts`) หน้านี้ฉบับก่อนเคยเขียนว่า `null` แปลว่าไม่จำกัด แต่ถูกย้อนกลับโดย commit `566418aa` สรุปภาพรวม fleet (`GET /api-system/clusters/summary`) ใช้กฎเดียวกัน: ตั้งแต่ backend `b2e572173` ค่า `uncapped_count` และ `uncapped_used` ของมัน **เป็น 0 เสมอ** และคงไว้เพียงเพื่อความเข้ากันได้ของ contract; cluster ที่ cap เป็น 0 จะบวก 0 เข้า `cap` และบวกที่นั่งของมันเข้า `used`

**`tb_cluster_user.parent_bu_id` ก็ไม่มีแล้วเช่นกัน** คอลัมน์นี้ไม่ปรากฏใน Prisma model `tb_cluster_user` ปัจจุบันเลย (ยืนยันว่าไม่มีจาก grep ทั้ง `schema.prisma`) ตรงกับที่ SPA ถอด field นี้ออกจาก UI แท็บ Users (`../carmen-backstage` commit `1fbaf35`, "ถอด UI ของ parent_bu_id ออกจากหน้า Cluster Edit") การเป็นสมาชิก cluster-user ไม่ได้ระบุ "BU เจ้าของการเรียกเก็บเงิน" อีกต่อไป — ดู §2.2

field audit และ soft-delete ทั้งหมดยังคงใช้รูปแบบเดียวกับทุกตารางใน platform schema คือ `created_at`/`created_by_id`, `updated_at`/`updated_by_id`, `deleted_at`/`deleted_by_id` แถว cluster ที่ `deleted_at` ไม่เป็น null คือถูก soft-delete; BU ลูกและสมาชิก cluster-user ของมันจะไม่ถูก soft-delete อัตโนมัติด้วย cascade ของฐานข้อมูล (ทุก FK ใช้ `onDelete: NoAction`) ดังนั้นตรรกะระดับ application ต้องรับผิดชอบ cascade การ soft-delete เมื่อจำเป็น

`tb_cluster` ยังเป็นเจ้าของความสัมพันธ์ 1:M กับ `tb_subscription` (แถว subscription สำหรับการเรียกเก็บเงิน; หนึ่ง subscription ผูกกับ BU เดียวพอดีตั้งแต่ `../carmen-backstage` commit `6626514`, "หน้าสัญญาเป็น 1 ใบ = 1 BU") — อยู่นอกขอบเขตของหน้านี้ บันทึกไว้ใต้โมดูล licenses ส่วน field `info` (`Json? @db.Json`) เป็น metadata blob แบบอิสระที่สงวนไว้สำหรับการขยายในอนาคต มีอยู่ใน Prisma model และเปิดเผยใน TS interface `Cluster` แต่ยังไม่มีโครงสร้าง key ที่บันทึกไว้ในปัจจุบัน

## 2. Entities

### 2.1 `tb_cluster`

record หลักของ cluster หนึ่งแถวต่อหนึ่ง tenant cluster เก็บ field identity ที่ใช้ทั่ว Platform SPA (`code`, `name`, `alias_name`), file token ของ branding (`logo_file_token`, `avatar_file_token`) และ audit/soft-delete trio แบบเต็ม ไม่มีคอลัมน์ cap ของ licence เป็นของตัวเองอีกต่อไป — ดู §1

| Field | Prisma Type | Nullable | Default | คำอธิบาย |
| ----- | ----------- | -------- | ------- | -------- |
| `id` | `String @db.Uuid` | No | `gen_random_uuid()` | Primary key, UUID v4 |
| `code` | `String @db.VarChar(30)` | No | — | ตัวระบุสั้นของ cluster; unique ร่วมกับ `name` และ `deleted_at` |
| `name` | `String @db.VarChar` | No | — | ชื่อเต็มสำหรับแสดงผลของ cluster |
| `alias_name` | `String? @db.VarChar(3)` | Yes | — | alias สูงสุด 3 ตัวอักษร (cap `VarChar(3)` ที่แคบผิดปกติ — แคบกว่า varchar อื่นทุกตัวใน schema นี้) ใช้ใน UI แบบกะทัดรัดที่ `name` เต็มใส่ไม่พอ เช่น แถว identifier ของ cluster plate และคอลัมน์ "Alias" ใน CSV export |
| `logo_file_token` | `String? @db.VarChar` | Yes | — | file-storage token ของโลโก้สี่เหลี่ยมผืนผ้าของ cluster ไม่เคยส่งดิบไปให้ SPA — API resolve เป็น object `logo` แบบ presigned ที่ฝังมา (ดู §5) |
| `avatar_file_token` | `String? @db.VarChar` | Yes | — | file-storage token ของ avatar สี่เหลี่ยมจัตุรัสของ cluster เส้นทาง resolve เดียวกับโลโก้ (object `avatar` แบบ presigned ที่ฝังมา) `tb_business_unit` มีคู่ token เหมือนกันทุกประการ |
| `is_active` | `Boolean?` | Yes | `true` | เมื่อเป็น `false` cluster และ BU ของมันถือว่า inactive |
| `info` | `Json? @db.Json` | Yes | — | metadata blob แบบอิสระ; สงวนไว้สำหรับการขยายในอนาคต |
| `doc_version` | `Int` | No | `0` | token สำหรับ optimistic concurrency เพิ่มทั้งแพลตฟอร์ม (35 ตาราง รวม `tb_cluster` และ `tb_cluster_user`) เมื่อ 2026-07-16 SPA อ่านค่านี้ตอนโหลดและส่งกลับพร้อมทุก `PUT /api-system/clusters/:id`; การเขียนที่ค่าเก่าจะถูกปฏิเสธด้วย `409` และหน้า edit จะโหลด record ใหม่พร้อมแสดง toast "changed by someone else" แทนที่จะเขียนทับเงียบ ๆ |
| `created_at` | `DateTime? @db.Timestamptz(6)` | Yes | `now()` | Audit: เวลาที่สร้างแถว |
| `created_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้สร้าง |
| `updated_at` | `DateTime? @db.Timestamptz(6)` | Yes | `now()` | Audit: เวลาที่อัปเดตล่าสุด |
| `updated_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้อัปเดตล่าสุด |
| `deleted_at` | `DateTime? @db.Timestamptz(6)` | Yes | — | timestamp ของ soft-delete; `NULL` = แถวที่ยังใช้งานอยู่ |
| `deleted_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้ลบ |

**Constraints:**
- `@id` บน `id`
- `@@unique([code, name, deleted_at])` — map `"cluster_code_name_deleted_at_u"` — อนุญาตให้ใช้ code/name ซ้ำหลัง soft delete; cluster ที่มีคู่ `code`+`name` เดิมสร้างใหม่ได้หลัง soft-delete โดยไม่ละเมิด uniqueness
- FK: `created_by_id` → `tb_user.id` (NoAction / NoAction) — Prisma named relation `"tb_cluster_created_by_idTotb_user"`
- FK: `updated_by_id` → `tb_user.id` (NoAction / NoAction) — Prisma named relation `"tb_cluster_updated_by_idTotb_user"`
- `deleted_by_id` — เก็บเป็น `String? @db.Uuid` ตามธรรมเนียม โดยตรงกับ `tb_user.id` ของผู้ลบ; ไม่มี directive `@relation` ของ Prisma (FK ไม่ถูกบังคับที่ระดับ DB สำหรับเส้นทางการลบ สอดคล้องกับรูปแบบที่ใช้บน `tb_cluster_user` และ `tb_business_unit`)

**Indexes:**
- ไม่มีการประกาศ `@@index` แบบ explicit นอกจาก unique constraint ข้างต้น unique constraint บน `[code, name, deleted_at]` ครอบคลุมเส้นทาง lookup หลัก ส่วน index บน `id` (primary key) PostgreSQL สร้างให้อัตโนมัติ

### 2.2 `tb_cluster_user` (มุมมองฝั่ง cluster)

ตารางฟิลด์เต็มของ `tb_cluster_user` บันทึกไว้ที่ [users data-model](/th/backstage/users/data-model) (§2.2) จากมุมมองของ cluster ประเด็นสำคัญคือ:

- **FK `cluster_id`** — `String @db.Uuid` (non-nullable), FK ไป `tb_cluster.id` พร้อม `onDelete: NoAction, onUpdate: NoAction` การลบหรือ soft-delete cluster ไม่ลบแถว join อัตโนมัติ; โค้ดฝั่ง application ต้องจัดการ cascade cleanup เอง
- **`role`** — `enum_cluster_user_role` (non-nullable, default `user`) บันทึก role ต่อ cluster ของความสัมพันธ์ user-cluster นี้: `admin` หรือ `user` role นี้เป็นอิสระโดยสิ้นเชิงจากโมเดล platform RBAC ([rbac](/th/backstage/rbac)) ที่ควบคุม admin SPA — user หนึ่งอาจเป็น cluster `admin` ใน cluster หนึ่งและเป็น `user` ใน cluster อื่นได้ ไม่ว่า role ระดับแพลตฟอร์มของเขาจะให้ permission key `cluster.*` ใด (ถ้ามี)
- **ไม่มี `parent_bu_id` อีกแล้ว** field นี้ไม่มีอยู่บน model `tb_cluster_user` ปัจจุบัน — grep ทั้ง `schema.prisma` ไม่พบ การเป็นสมาชิก cluster-user มี scope ที่ cluster ทั้งก้อน; ไม่มี pointer "BU เจ้าของการเรียกเก็บเงิน" รายสมาชิก และตารางของแท็บ Users กับ dialog Add-User ก็ไม่มีคอลัมน์/field Business Unit (ดู [UI Screens](/th/backstage/clusters/ui-screens) §4)
- **`is_active`** — `Boolean?` (default `true`) flag สถานะการใช้งานของ membership; user สามารถถูก deactivate ภายใน cluster ได้โดยไม่ต้อง soft-delete แถว
- **Unique constraint** — `@@unique([user_id, cluster_id, deleted_at])` — อนุญาตให้เพิ่ม user กลับเข้า cluster ได้หลังจาก membership เดิมถูก soft-delete โดยไม่ชน unique key
- **`doc_version`** — `Int @default(0)` ตัวนับ optimistic-lock เดียวกับ `tb_cluster` (§2.1) การแก้ Role แบบ inline ในแท็บ Users (`PUT /api-system/user/clusters/:clusterUserId`) ยังคงไม่ส่งค่านี้ — มีเพียง `PUT` ระดับ cluster บนแถบ Save Changes ของ `ClusterEdit` เท่านั้นที่แนบ `doc_version`

สำหรับตารางฟิลด์ที่สมบูรณ์ คอลัมน์ audit ทั้งหมด และมุมมองความสัมพันธ์ฝั่ง user ดู [users](/th/backstage/users) และ [users data-model](/th/backstage/users/data-model)

### 2.3 `tb_business_unit` (ฝั่ง FK cluster_id)

ตารางฟิลด์เต็มของ `tb_business_unit` บันทึกไว้ที่ [business-units data-model](/th/backstage/business-units/data-model) จากมุมมองของ cluster ประเด็นสำคัญคือ:

- **FK `cluster_id`** — `String @db.Uuid` (non-nullable), FK ไป `tb_cluster.id` พร้อม `onDelete: NoAction, onUpdate: NoAction` นี่คือความสัมพันธ์ 1:M cluster→BU BU หนึ่งอยู่ใน cluster เดียวเท่านั้น และย้ายข้าม cluster ไม่ได้หากไม่ทำ data migration
- **`max_license_users` ไม่มีแล้ว** ถูก drop โดย migration `20260821000000_drop_bu_max_license_users` (2026-08-21) หลังจาก backfill ข้อมูลที่นั่งเข้า `tb_business_unit_license` (§2.5) cap ที่นั่งรายต่อ BU ที่คอลัมน์นี้เคยเก็บ ตอนนี้ได้มาจาก ledger นั้นผ่าน view `v_business_unit_seat` และรวมยอดระดับ cluster เป็น `total_max_license_users` ใน read shape ของ SPA (§5) เมื่อไม่มีคอลัมน์ cap รายต่อ BU แล้ว ตารางของแท็บ Business Units บน `ClusterEdit` จึงไม่แสดง meter ที่นั่ง/ผู้ใช้รายแถวเลย — ดู [UI Screens](/th/backstage/clusters/ui-screens) §4.2
- **การโต้ตอบกับโควตา BU** — โควตา BU ของ cluster (จาก `tb_cluster_license`, §2.4) จำกัดจำนวนแถว `tb_business_unit` ที่ยังใช้งานอยู่ (ไม่ถูก soft-delete) สำหรับ `cluster_id` นั้น การบังคับว่า "BU ไหนเกินเส้น" เมื่อจำนวนเกินโควตาเป็น **การจัดอันดับ** ไม่ใช่การบล็อกแบบเด็ดขาด: BU ถูกเรียงตาม `COALESCE(is_hq, false) DESC, created_at ASC, id ASC` (ตรงกับ view `v_cluster_bu_quota` ทุกประการ — ดู `../carmen-backstage/src/utils/businessUnitRank.ts`) และ BU ใดที่อันดับเกินโควตาจะถูกติดธง "Over limit" ในแท็บ Business Units ส่วนการสร้าง BU *ใหม่* ยังคงถูกบล็อกเด็ดขาดเมื่อ `businessUnits.length >= bu_cap` (ปุ่ม Add ถูก disable)
- **Unique constraint บน `tb_business_unit`** — `@@unique([cluster_id, code, deleted_at])` — รับประกันว่า code ของ BU ไม่ซ้ำภายใน cluster ในกลุ่มแถวที่ยังใช้งาน แต่อนุญาตให้ใช้ code ซ้ำหลัง soft delete

### 2.4 `tb_cluster_license` — ledger โควตา BU ของ cluster

ตารางใหม่ (เพิ่มพร้อมการปรับโครงสร้าง licensing) หนึ่งแถวต่อการซื้อโควตา BU หนึ่งครั้งของ cluster; โควตาที่ *มีผลจริง* คือแถวที่ชนะเพียงแถวเดียว ไม่เคยเป็นผลรวม

| Field | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | -------- |
| `id` | `String @db.Uuid` | No | Primary key |
| `license_number` | `String @db.VarChar` | No | เลขที่ที่ระบบออกให้ รูปแบบ `BUQ-YYMM-####`; แก้ไขไม่ได้หลังสร้าง uniqueness บังคับด้วย partial SQL index เท่านั้น (`WHERE deleted_at IS NULL`) ซึ่งเขียนเป็น Prisma `@@unique` ไม่ได้ |
| `cluster_id` | `String @db.Uuid` | No | FK ไป `tb_cluster.id` |
| `licensed_bus` | `Int @db.Integer` | No | โควตา BU ที่แถว licence นี้ให้ |
| `start_date` / `end_date` | `DateTime @db.Timestamptz(6)` | No | ช่วงเวลาที่ครอบคลุม licence แบบถาวร (perpetual) ใช้วันสิ้นสุด sentinel (ปี 2099) แทน `NULL` — helper `isPerpetual()` ของ SPA (`../carmen-backstage/src/utils/clusterLicense.ts`) ซ่อน sentinel นั้นจาก UI (แสดง "No expiry") |
| `reference_no` / `note` | `String?` | Yes | field อ้างอิงและหมายเหตุแบบข้อความอิสระ |
| `cancelled_at` / `cancelled_by_id` / `cancel_reason` | `DateTime?` / `String? @db.Uuid` / `String?` | Yes | การยกเลิกต่างจาก soft delete: แถวที่ถูกยกเลิกยังคงปรากฏในประวัติของ ledger และ CSV/UI แต่จะไม่มีวันเป็นแถวที่ชนะอีก (view `v_cluster_bu_cap` ที่เพิ่มโดย migration `20260901020000_cluster_license_cancel` กรอง `cancelled_at IS NULL`) ไม่มี endpoint สำหรับยกเลิกการยกเลิก — ถ้ายกเลิกผิดแถวต้องออกแถวใหม่ |
| `doc_version` | `Int @default(0)` | No | ธรรมเนียม optimistic-lock เดียวกับทุกตารางของแพลตฟอร์ม |
| Audit trio | — | — | `created_at`/`created_by_id`, `updated_at`/`updated_by_id`; model นี้ไม่มี `deleted_by_id` |

FK: `tb_cluster_license.cluster_id` → `tb_cluster.id` (`onDelete: NoAction, onUpdate: NoAction`) Index บน `[cluster_id, deleted_at]`, `[end_date]`, `[cluster_id, cancelled_at]`

**สอง view สองหน้าที่ — อย่าปะปนกัน** ทั้งสองสร้างโดย migration `20260822000000_add_cluster_license` (`v_cluster_bu_cap` ถูก `CREATE OR REPLACE` ภายหลังโดย `20260901020000_cluster_license_cancel` เพื่อเพิ่มตัวกรองการยกเลิก โดยไม่เปลี่ยน column signature):

- **`v_cluster_bu_cap`** — หนึ่งแถว **ต่อ cluster** (`cluster_id`, `cap`) เลือกแถว `tb_cluster_license` ที่ชนะเพียงแถวเดียวด้วย `LEFT JOIN LATERAL` (`deleted_at IS NULL AND cancelled_at IS NULL AND start_date <= now() AND end_date > now()`, ตัดสินเสมอด้วย `start_date DESC, created_at DESC, id DESC`) และคืนค่า `licensed_bus` ของมัน โดย `COALESCE` เป็น `0` เมื่อไม่มีแถวที่ชนะ **นี่คือ view ที่คำนวณโควตาที่มีผลจริง** — ผลลัพธ์กลายเป็น `bu_cap`/`bu_cap_end_date` บนทุกหน้า SPA ที่อ่าน cluster (list, plate, CSV export) และเป็นสิ่งที่ตัวกรอง "Quota expiring" ของแถบ Fleet Capacity ใช้ resolve (ดู [UI Screens](/th/backstage/clusters/ui-screens) §2.1a)
- **`v_cluster_bu_quota`** — หนึ่งแถว **ต่อ business unit** (`business_unit_id`, `cluster_id`, `rank`, `cap`) join `tb_business_unit` กับ `v_cluster_bu_cap` และคำนวณอันดับ (เริ่มที่ 1) ของแต่ละ BU ภายใน cluster (`ROW_NUMBER() OVER (PARTITION BY cluster_id ORDER BY COALESCE(is_hq, false) DESC, created_at ASC, id ASC)`) — มัน **ยืม** cap จาก `v_cluster_bu_cap` แทนที่จะคำนวณใหม่ และไม่กรองด้วย `is_active` (BU ที่ inactive ยังกินโควตาและยังได้อันดับ) **นี่คือ view ที่ badge อันดับ "Over limit" ใช้ตรงกัน** (`../carmen-backstage/src/utils/businessUnitRank.ts`, §2.3 ด้านบน และ [UI Screens](/th/backstage/clusters/ui-screens) §4.3) — ไม่ใช่ต้นทางของ `bu_cap` เอง

ไม่มีแถวที่ชนะใน `v_cluster_bu_cap` ⇒ `bu_cap = 0` — ศูนย์จริง ไม่เคยเป็น "ไม่จำกัด" (และตั้งแต่ 2026-10 มิติที่นั่งใน §2.5 ก็เป็นเช่นเดียวกัน) หน้านี้บันทึกเฉพาะรูปร่างของ ledger ฝั่ง cluster; UI สำหรับซื้อ/ยกเลิก/แก้ไขแบบเต็มอยู่ในโมดูล **licenses** (License Center, `/licenses/:clusterId`) — อยู่นอกขอบเขตของหน้านี้ มีลิงก์อ้างอิงจาก [UI Screens](/th/backstage/clusters/ui-screens) §3

### 2.5 `tb_business_unit_license` — ledger ที่นั่งรายต่อ BU (อ้างอิงข้ามเท่านั้น)

เป็นตารางใหม่เช่นกัน และอยู่นอกขอบเขตของโมดูลนี้ที่จะบันทึกแบบเต็ม (เป็นของ **licenses**) แต่เป็นเหตุผลที่ `tb_business_unit.max_license_users` ไม่มีอยู่อีก: หนึ่งแถวต่อการซื้อโควตาที่นั่งของ BU หนึ่งครั้ง (`license_number` รูปแบบ `SEAT-YYMM-####`, FK `business_unit_id`, `licensed_users Int`, `start_date`/`end_date`) ต่างจาก ledger โควตา cluster ตรงที่ที่นั่ง **รวมยอด**: ทุกแถวที่มีผลอยู่ในปัจจุบัน (ผ่าน view `v_business_unit_seat`) ของทุก BU ใน cluster จะบวกเข้า cap ที่นั่งรวมของ cluster นั้น ถ้าไม่มีแถวที่ครอบคลุมเลยหมายถึง pool 0 ที่นั่ง (ดู §1)

### 2.6 `tb_cluster_note` — บันทึกภายในของเจ้าหน้าที่ (ใหม่ 2026-10-26)

เพิ่มโดย migration `20261026150000_add_cluster_note` (บรรทัด 374 ของ schema) บันทึกอิสระและไฟล์แนบที่เจ้าหน้าที่ Backstage เก็บไว้บน cluster — **tenant ไม่เห็นเลย** (shell ของ cluster-admin ไม่มีแท็บ Notes) ตารางคู่ฝั่ง BU คือ `tb_business_unit_note` ([Business Units — Data Model](/th/backstage/business-units/data-model) §2.6); รูปร่างเหมือนกันทุกประการ

| Field | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | -------- |
| `id` | `String @db.Uuid` | No | Primary key |
| `cluster_id` | `String @db.Uuid` | No | FK ไป `tb_cluster.id` (`NoAction`/`NoAction`) |
| `message` | `String?` | Yes | ข้อความของบันทึก; อาจว่างเมื่อบันทึกมีแต่ไฟล์แนบ |
| `attachments` | `Json @default("[]") @db.JsonB` | No | array ของ `{ fileName, fileToken, contentType, size?, uploaded_at, uploaded_by_id, removed_at?, removed_by_id? }` การลบไฟล์หนึ่งไฟล์จะตั้ง `removed_at`/`removed_by_id` บน element นั้น; file token ยังคงอยู่ในแถวเพื่อให้ประวัติยังแสดงได้ |
| `doc_version` | `Int @default(0)` | No | Optimistic lock — `PATCH` ต้องส่งค่านี้ ค่าที่เก่าจะได้ 409 |
| audit trio + soft delete | — | Yes | `created_*`, `updated_*`, `deleted_*`; บันทึกที่ถูกลบกู้คืนได้ |

**Index:** `(cluster_id, deleted_at, created_at DESC)` (`cluster_note_cluster_id_deleted_at_created_at_idx`) ประวัติของบันทึกไม่ได้เก็บที่นี่ — history sheet อ่านจาก activity log Permission `cluster_note.view` / `cluster_note.manage`; ดู [Permissions](/th/backstage/clusters/permissions) §9

#### ตัวบ่งชี้การปล่อยที่นั่ง (ไม่ได้อยู่บน `tb_cluster`)

การปล่อย/กู้คืนที่นั่งของ cluster (UI Screens §4.4) เขียนลงตาราง join ระหว่าง user↔BU ไม่ใช่ตารางของ cluster: `tb_user_tb_business_unit.seat_released_at` (`DateTime?`, migration `20261027090000_add_user_bu_seat_released_at`) จะถูกประทับเมื่อ link ถูกปล่อย (การอัปเดตเดียวกันตั้ง `is_active = false` ด้วย) และการกู้คืนจะ re-activate เฉพาะ link ที่มีตราประทับนั้น

## 3. Relationships

```
tb_cluster  1 ─── M  tb_business_unit          (via tb_business_unit.cluster_id)
tb_cluster  1 ─── M  tb_cluster_user  M ─── 1  tb_user
tb_cluster  1 ─── M  tb_cluster_license         (BU-quota purchase ledger)
tb_cluster  1 ─── M  tb_cluster_note            (internal staff notes, §2.6)
tb_cluster  1 ─── M  tb_subscription            (billing rows; 1 subscription : 1 BU as of 2026-08-21)
tb_business_unit  1 ─── M  tb_business_unit_license  (per-BU seat purchase ledger)
tb_cluster  self-FK  created_by_id, updated_by_id  → tb_user.id  (audit relations)
```

ทิศทางของ FK (ทั้งหมดเป็น `onDelete: NoAction, onUpdate: NoAction` เว้นแต่ระบุไว้):

- `tb_business_unit.cluster_id` → `tb_cluster.id`
- `tb_cluster_user.cluster_id` → `tb_cluster.id`
- `tb_cluster_license.cluster_id` → `tb_cluster.id`
- `tb_cluster_note.cluster_id` → `tb_cluster.id`
- `tb_business_unit_license.business_unit_id` → `tb_business_unit.id`
- `tb_subscription.cluster_id` → `tb_cluster.id` (แถว subscription อ้างอิง cluster; แต่ละแถวยังผูกกับ BU เดียวพอดีผ่าน `tb_subscription_bu`)
- `tb_cluster.created_by_id` → `tb_user.id`
- `tb_cluster.updated_by_id` → `tb_user.id`

หมายเหตุ: `deleted_by_id` บน `tb_cluster` **ไม่ได้** ประกาศเป็น FK relation ของ Prisma (`@relation`) — field เก็บ UUID ของผู้ลบตามธรรมเนียมแต่ไม่มีการบังคับ FK ระดับ Prisma ซึ่งตรงกับรูปแบบบน `tb_cluster_user` และ `tb_business_unit` Platform API resolve field audit-ID ทั้งสาม (`created_by_id`, `updated_by_id`, `deleted_by_id`) เป็นรายการ actor ภายใน object `audit` แบบ nested (`audit.created/updated/deleted` แต่ละตัวเป็น `{ at, id, name, avatar }`) ก่อนส่ง record ของ cluster กลับให้ SPA; ดูรายละเอียดความต่างใน §5

## 4. Enums

### `enum_cluster_user_role` — 2 ค่า

อยู่บน `tb_cluster_user.role` ควบคุมสิ่งที่ user ทำได้ภายใน cluster หนึ่ง ๆ enum นี้ยังบันทึกไว้ที่ [users](/th/backstage/users) / [users data-model](/th/backstage/users/data-model) §4 — นำมาสรุปซ้ำที่นี่เพราะผู้อ่านโมดูล Clusters อาจยังไม่ได้เปิดหน้านั้น

| ค่า | ความหมาย |
| --- | -------- |
| `admin` | ผู้ดูแลระดับ cluster; จัดการ BU และรายชื่อ user ของ cluster ได้ |
| `user` | สมาชิก cluster ทั่วไป; เข้าถึงแบบอ่านและปฏิบัติการภายใน cluster |

role นี้ orthogonal กับโมเดล platform RBAC ([rbac](/th/backstage/rbac)) สถานะ `admin`/`user` ของ cluster-user เป็นคุณสมบัติของ tenant-membership; ไม่มี permission gate ของ SPA ใดตรวจสอบมัน และ user หนึ่งอาจมี `role = admin` ใน cluster หนึ่งและ `role = user` ในอีก cluster หนึ่งพร้อมกัน แอปพลิเคชันประเมินสองแกนนี้แยกจากกัน

ค่าทั้งสองถูก mirror เป็น `const` tuple `CLUSTER_ROLES = ['admin', 'user'] as const` ใน `ClusterEdit.tsx` ใช้เติมตัวเลือก role ใน dialog Add-User และตัวแก้ไข role แบบ inline ของแท็บ Users SPA ไม่ได้เพิ่มค่าใดนอกเหนือจากที่ Prisma enum ประกาศ

ไม่มี enum ที่เป็นของ `tb_cluster` เอง `tb_cluster` ไม่มี enum สถานะหรือประเภท — `is_active` เป็น flag `Boolean?` ธรรมดา

## 5. Divergences จาก shape ของ carmen-backstage SPA

interface `Cluster` ใน `../carmen-backstage/src/types/index.ts` (บรรทัด 26–51) และ interface `ClusterFormData` (`../carmen-backstage/src/pages/clusterManagement/ClusterIdentityFields.ts`, บรรทัด 12–21) ถูกเปรียบเทียบกับ Prisma model `tb_cluster` (ตรวจซ้ำ 2026-10-27, source HEAD ของ `../carmen-backstage` คือ `8405788f`)

| # | รายการ | Prisma มี | SPA คาดหวัง | หมายเหตุ |
| - | ------ | --------- | ----------- | -------- |
| 1 | `description` | ไม่มีบน `tb_cluster` | `description?: string` บน interface `Cluster` | ตกค้างมาจาก schema เวอร์ชันก่อน; `ClusterFormData` ไม่รวม field นี้ จึงไม่มีเส้นทาง edit ใดเขียนค่านี้ |
| 2 | `bu_cap` / `bu_used` / `bu_cap_end_date` | ไม่มีบน `tb_cluster` (คำนวณจาก `tb_cluster_license` ผ่าน `v_cluster_bu_cap`) | `bu_cap?: number`, `bu_used?: number`, `bu_cap_end_date?: string \| null` บน `Cluster` | มาแทน field `max_license_bu` เดิมทั้งหมด (ดู §1) `bu_used` คือจำนวน BU ที่ไม่ถูก soft-delete รวม BU ที่ inactive ด้วย `bu_cap_end_date` ถือ sentinel ของ licence แบบถาวร (ปี 2099) เมื่อแถวที่ชนะไม่มีวันหมดอายุ — SPA ซ่อน sentinel นั้นไว้หลังข้อความ "No expiry" ไม่เคยแสดงวันที่ดิบ |
| 3 | `bu_count` | ไม่มีบน `tb_cluster` | `bu_count?: number` บน interface `Cluster` | alias เก่าของจำนวน BU เดียวกับที่ `bu_used` ใช้เรียกในตอนนี้; row mapper ของ `ClusterManagement.tsx` ยัง fallback ไป `item._count?.tb_business_unit` เมื่อไม่มีทั้งสองค่า |
| 4 | `users_count` | ไม่มีบน `tb_cluster` | `users_count?: number` บน interface `Cluster` | **ใน response ของ cluster แบบ *detail* และ *list* ค่านี้คือจำนวนผู้ถือที่นั่งตามที่ backend นับ** (คนที่ไม่ซ้ำกันซึ่งมี link active เข้าไปยัง BU ใดBUหนึ่งของ cluster — `seat.helper.ts`) ไม่ใช่จำนวนแถว membership; `ClusterEdit` อ่านเป็น `users_count` สำหรับ Users rail (commit `566418aa`) ขณะที่ badge ของแท็บ Users ยังใช้จำนวน membership |
| 5 | `total_max_license_users` | ไม่มีบน `tb_cluster` (คำนวณจาก `tb_business_unit_license` ผ่าน `v_business_unit_seat` รวมต่อ cluster) | `total_max_license_users?: number` บน interface `Cluster` | **ไม่ใช่** ผลรวมของคอลัมน์ static `tb_business_unit.max_license_users` อีกต่อไป — คอลัมน์นั้นถูก drop แล้ว (§2.3) ค่าที่ไม่มี/`null`/`0` ตอนนี้ SPA อ่านเป็น **0 ที่นั่ง** เหมือน `bu_cap` ข้างต้น (เปลี่ยน 2026-10; ดู §1) |
| 6 | Audit columns | `created_at`/`created_by_id`, `updated_at`/`updated_by_id`, `deleted_at`/`deleted_by_id` (คอลัมน์แบบ flat, ID ดิบ) | object `audit` แบบ nested — `audit.created`, `audit.updated`, `audit.deleted` แต่ละตัวเป็น `AuditEntry` `{ at, id, name, avatar }` | API resolve FK `_id` เป็นชื่อ actor และจัดกลุ่มทั้งหมดไว้ใต้ `audit` ทุก reader ของ SPA ตอนนี้ผ่าน helper `normalizeAudit()` ที่ใช้ร่วมกัน (`../carmen-backstage/src/utils/audit.ts`) ซึ่งรองรับทั้ง shape แบบ nested และแบบ flat เก่า (flat ชนะเมื่อมีอยู่) |
| 7 | Branding | `logo_file_token`, `avatar_file_token` (storage token แบบ `String? @db.VarChar`) | `logo?: PresignedImage \| null`, `avatar?: PresignedImage \| null` — object ที่ฝังมา `{ url, expires_at }` | ไม่เปิดเผย token ดิบเลย รูปภาพถูกเขียนผ่าน endpoint multipart เฉพาะ (`POST /api-system/clusters/:id/logo` ด้วย form field `logo`, `POST /api-system/clusters/:id/avatar` ด้วย form field `avatar`) ซึ่งแต่ละตัวคืน `{ file_token, url, expires_at }`; payload `PUT` ปกติไม่มี field ของ branding |
| 8 | `doc_version` | `Int @default(0)` | `doc_version?: number` | ตรงกัน — ทั้งสองฝั่งมีตัวนับ optimistic-lock ไม่มี divergence |

**Field ที่ถูกถอดตั้งแต่ sync ครั้งก่อน (2026-07-29):** `max_license_bu` — เดิมถูกระบุที่นี่ว่าเป็น `Int?` บน Prisma เทียบกับ `max_license_bu: string` บน `ClusterFormData` (การแปลงเป็น string ระดับ form) ตอนนี้หายไปทั้งสองฝั่งแล้ว; อย่าฟื้นแถวนี้จากหน้าฉบับเก่า

field identity หลักทั้งหมด (`id`, `code`, `name`, `alias_name`, `is_active`, `info`, `deleted_at`) ตรงกันระหว่าง Prisma และ read shape ของ SPA

## 6. References

**หลัก (source of truth):**
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` — `model tb_business_unit` (บรรทัด 213), `model tb_cluster` (บรรทัด 342), `model tb_cluster_note` (บรรทัด 374), `model tb_cluster_user` (บรรทัด 405), `model tb_business_unit_license` (บรรทัด 1395), `model tb_cluster_license` (บรรทัด 1463), `enum enum_cluster_user_role` (บรรทัด 934) เลขบรรทัดตาม 2026-10-27 (source HEAD ของ `../carmen-turborepo-backend` คือ `c9d788829` ซึ่งเป็นคนละ repo กับ HEAD ของ `../carmen-backstage` ที่อ้างถึงด้านบน — ทั้งสองถูกต้อง เป็นสอง checkout แยกกัน); `doc_version` เพิ่มลงทั้ง 35 ตารางของแพลตฟอร์มเมื่อ 2026-07-16 (`8e53bbe`); `max_license_users` ถูก drop จาก `tb_business_unit` โดย migration `20260821000000_drop_bu_max_license_users` (2026-08-21)
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/migrations/20260822000000_add_cluster_license/migration.sql` — `CREATE VIEW "v_cluster_bu_cap"` (การคำนวณ cap จากแถวที่ชนะ) และ `CREATE VIEW "v_cluster_bu_quota"` (อันดับรายต่อ BU ที่ยืม cap นั้น) — อ่านทั้งไฟล์เพื่อแยกหน้าที่ที่ต่างกันของสอง view (§2.4)
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/migrations/20260901020000_cluster_license_cancel/migration.sql` — เพิ่ม `cancelled_at`/`cancelled_by_id`/`cancel_reason` ให้ `tb_cluster_license` และ `CREATE OR REPLACE VIEW "v_cluster_bu_cap"` เพื่อเพิ่มตัวกรอง `cancelled_at IS NULL` (column signature คงเดิม ตามคอมเมนต์ของ migration เอง)

**รอง (shape ฝั่ง consumer):**
- `../carmen-backstage/src/types/index.ts` — interface `Cluster` (บรรทัด 26–51 รวม `bu_cap`/`bu_used`/`bu_cap_end_date`/`doc_version`), `PresignedImage` (บรรทัด 100–103), `ClusterUser` (บรรทัด 448–464 ไม่มี `parent_bu_id`), `AuditEntry` (บรรทัด 864–869), `Audit` (บรรทัด 871–875)
- `../carmen-backstage/src/pages/clusterManagement/ClusterIdentityFields.ts` — interface `ClusterFormData` (บรรทัด 12–21; ยังมี field เฉพาะตอนสร้าง `licensed_bus`/`license_end_date`/`license_no_expiry` ที่ใช้ seed แถว `tb_cluster_license` แรกของ cluster ตอนสร้าง — ดู [UI Screens](/th/backstage/clusters/ui-screens) §3)
- `../carmen-backstage/src/utils/docVersion.ts` — helper optimistic-lock `getDocVersion`/`isVersionConflict`/`notifyVersionConflict` ที่ `ClusterEdit.tsx` ใช้
- `../carmen-backstage/src/utils/capacity.ts` — `utilization()` (กฎเดิมที่ `null`/`0` แปลว่าไม่จำกัด คงไว้สำหรับผู้เรียกที่ไม่ส่ง `finite` เท่านั้น) เทียบกับ `seatUtilization()` (กฎ finite-เสมอ ที่ตอนนี้ใช้กับ **ทั้ง** โควตา BU และที่นั่ง) รวมถึง `toSeatPool()` ใน `utils/seatPool.ts`; คอมเมนต์หัวไฟล์เป็นข้อความที่เชื่อถือได้ว่ากฎใดใช้กับ field ใด
- `../carmen-backstage/src/utils/businessUnitRank.ts` — `rankBusinessUnits()`/`countOverLimit()` การจัดอันดับที่แน่นอน (`is_hq DESC, created_at ASC, id ASC`) ที่ต้องตรงกับ view `v_cluster_bu_quota`
- `../carmen-backstage/src/services/clusterService.ts` — REST client สำหรับการเรียก cluster API (`/api-system/clusters`, `/api-system/clusters/summary` รวมถึง endpoint อัปโหลด multipart `/logo` และ `/avatar`)

**ลิงก์ไปหน้า landing:** [clusters](/th/backstage/clusters) สำหรับภาพรวมของโมดูล

**ลิงก์ไปหน้าพี่น้อง:** [Permissions](/th/backstage/clusters/permissions) &nbsp;·&nbsp; [UI Screens](/th/backstage/clusters/ui-screens)

**ลิงก์ไปโมดูลที่เกี่ยวข้อง:** [users](/th/backstage/users) (ตารางฟิลด์ `tb_cluster_user` เต็มและเอกสาร enum) &nbsp;·&nbsp; [business-units](/th/backstage/business-units) (ตารางฟิลด์ `tb_business_unit` เต็ม) &nbsp;·&nbsp; [licenses](/th/backstage/licenses) (โมเดล ledger เต็มของ `tb_cluster_license`/`tb_business_unit_license`/`tb_subscription` และ UI ของ License Center)
