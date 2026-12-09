---
title: User — แบบจำลองข้อมูล (Data Model)
description: Entity ของ user, ส่วนขยาย profile, สถานะ และการมอบหมาย BU ต่อ cluster
published: true
date: 2026-12-09T13:00:00.000Z
tags: book/backstage, users, data-model
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# User — Data Model

> **At a Glance**
> **ตาราง:** `tb_user` &nbsp;·&nbsp; `tb_cluster_user` &nbsp;·&nbsp; `tb_user_tb_business_unit` &nbsp;·&nbsp; `tb_user_profile` (ส่วนขยาย profile รวม `avatar_file_token` และ `signature_file_token` ตัวใหม่ที่ SPA ไม่ได้ใช้) &nbsp;·&nbsp; **Enum:** `enum_cluster_user_role` (admin/user) &nbsp;·&nbsp; `enum_user_business_unit_role` (admin/user) &nbsp;·&nbsp; **Audit columns:** trio มาตรฐาน `created_*`/`updated_*`/`deleted_*` บนทุกตาราง โดย API แสดงเป็น object `audit` แบบ nested &nbsp;·&nbsp; **Concurrency:** `doc_version Int @default(0)` บน `tb_user` และ `tb_user_profile` (เพิ่ม 2026-07-16) บังคับใช้เป็น optimistic lock ตอน `PUT` &nbsp;·&nbsp; **สิทธิ์เข้าถึงแพลตฟอร์ม:** ไม่ได้เก็บในตารางเหล่านี้ — การมอบหมาย role แบบ RBAC เป็นเจ้าของ (ดู [Backstage Roles](/th/backstage/rbac))

> **แหล่งข้อมูลหลัก (source of truth):** Prisma schema ของแพลตฟอร์มฝั่ง backend ให้อ่านไฟล์นี้ก่อนเสมอเมื่อเขียนหรืออัปเดตหน้านี้:
> - `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma`
>
> ไฟล์ `generated/client/schema.prisma` เป็นสำเนาที่ generate อัตโนมัติและไม่ใช่แหล่งอ้างอิงหลัก

## 1. Overview

โมดูล Users ขับเคลื่อนด้วยสี่ตาราง `tb_user` คือจุดยึดของ identity: หนึ่งแถวต่อหนึ่งคน เก็บ field ที่ต้องใช้ในการ sign-in (`username`, `email`) และ flag `is_active` / `is_consent` ที่ควบคุมการเข้าถึง สิ่งที่บัญชีทำได้ใน Backstage SPA **ไม่ได้** เก็บที่นี่ — คอลัมน์ `platform_role` เดิมถูกถอดพร้อม `enum_platform_role` (ดูหมายเหตุประวัติใน §4); สิทธิ์เข้าถึงแพลตฟอร์มตอนนี้อยู่ในตารางการมอบหมาย RBAC (`tb_user_tb_backstage_role` และตารางที่เกี่ยวข้อง) ซึ่งบันทึกไว้ใน [Backstage Roles data model](/th/backstage/rbac/data-model) ส่วนชื่อ (`firstname`, `middlename`, `lastname`), avatar (`avatar_file_token`) และ field ติดต่อเพิ่มเติมอยู่ในตารางคู่ `tb_user_profile` ซึ่งมีความสัมพันธ์ 1:M กับ `tb_user` ผ่าน `user_id` — ความสัมพันธ์ใน Prisma เป็น 1:M ที่ระดับ schema แต่ application ปฏิบัติต่อมันเป็นส่วนขยาย 1:1 ของ `tb_user` — ดูรายละเอียด constraint ใน §2.4

ตาราง join แบบ many-to-many สองตารางขยาย user เข้าสู่ขอบเขตองค์กร `tb_cluster_user` บันทึกว่า user สังกัด cluster ใดและมี role ต่อ cluster อะไร (`admin` หรือ `user`); ตารางนี้ถูกแก้ไขอย่างเป็นทางการจากหน้า edit ของ cluster ไม่ใช่จากโมดูล Users `tb_user_tb_business_unit` บันทึกว่า user ถูกมอบหมายให้ business unit ใดภายใน cluster เหล่านั้น พร้อม role ต่อ BU ของตัวเองและ flag `is_default` ที่ทำเครื่องหมาย BU ที่แอปสินค้าคงคลังควรพาไปลงตอน login; ตารางนี้ถูกแก้ไขจาก dialog Add BU บนหน้าจอ edit ของ user

ทั้งสี่ตารางมี audit trio แบบเต็ม — `created_at`/`created_by_id`, `updated_at`/`updated_by_id`, `deleted_at`/`deleted_by_id` — รองรับ soft-delete และ audit trail ครบถ้วน unique constraint ที่อิง `deleted_at` บนทุกตาราง join หมายความว่าความสัมพันธ์ user-cluster หรือ user-BU สามารถถูกลบเชิงตรรกะแล้วสร้างใหม่ได้โดยไม่ชน unique-key

## 2. Entities

### 2.1 `tb_user`

แถว identity หนึ่งแถวต่อหนึ่ง user ของแพลตฟอร์ม ขับเคลื่อนการ sign-in ตารางนี้ไม่ได้เก็บ password hash โดยตรง — การจัดการ credential ถูกมอบหมายให้ Keycloak; การเรียก API `fetchKeycloakUsers` ซิงก์ record ของ user จาก Keycloak เข้าตารางนี้ field สถานะออนไลน์ (`socket_id`, `is_online`) ติดตามสถานะ WebSocket แบบเรียลไทม์ **หมายเหตุประวัติ:** จนถึง 2026-06-10 ตารางนี้มีคอลัมน์ enum `platform_role` (`enum_platform_role`, 7 ค่า) ที่ขับเคลื่อนทุก access gate ใน SPA; ทั้งคอลัมน์และ enum หายไปจาก schema แล้ว แทนที่ด้วยการมอบหมาย role แบบ RBAC — ดู [Backstage Roles §5](/th/backstage/rbac) สำหรับการ map ของเก่า→ตัวแทน

| Field | Prisma Type | Nullable | Default | คำอธิบาย |
| ----- | ----------- | -------- | ------- | -------- |
| `id` | `String @db.Uuid` | No | `gen_random_uuid()` | Primary key, UUID v4 |
| `username` | `String @db.VarChar` | No | — | handle สำหรับ sign-in; unique (ร่วมกับ `deleted_at`); ตั้งครั้งเดียวตอนสร้างและถูก disable ในฟอร์ม edit |
| `email` | `String @db.VarChar` | No | — | ที่อยู่อีเมล; มี index |
| `alias_name` | `String? @db.VarChar` | Yes | — | alias สำหรับแสดงผล แสดงแทนชื่อเต็มเมื่อตั้งค่า |
| `is_active` | `Boolean?` | Yes | `false` | เมื่อเป็น `false` การ sign-in ถูกบล็อกไม่ว่าสถานะ Keycloak จะเป็นอย่างไร |
| `is_consent` | `Boolean?` | Yes | `false` | ติดตามว่า user ยอมรับ flow เงื่อนไข/ความยินยอมแล้วหรือไม่ |
| `consent_at` | `DateTime? @db.Timestamptz(6)` | Yes | — | timestamp ของการยอมรับความยินยอม |
| `socket_id` | `String?` | Yes | — | ตัวระบุ WebSocket socket ของ session ปัจจุบัน (ถ้ามี) |
| `is_online` | `Boolean` | No | `false` | flag สถานะออนไลน์แบบเรียลไทม์ที่เลเยอร์ WebSocket อัปเดต |
| `email_verified_at` | `DateTime? @db.Timestamptz(6)` | Yes | — | เพิ่มโดย migration `20260804000000_user_email_verification` **ไม่มีพื้นผิว SPA บนหน้าจอของโมดูลนี้เอง** — `UserEdit.tsx`/`UserManagement.tsx` ไม่เคยอ่าน; แสดงเฉพาะบนหน้าจอ [Backstage Users](/th/backstage/user-backstage) (`UserBackstageEdit.tsx` บรรทัด 44, 198, `!!userRecord?.email_verified_at`) — ดูหน้าของโมดูลนั้นเองว่าอะไรตั้งค่าคอลัมน์นี้และอีกสองตัวด้านล่าง |
| `email_verification_token_hash` | `String? @db.VarChar` | Yes | — | migration เดียวกับ `email_verified_at` ไม่พบพื้นผิว SPA ที่ใดใน `carmen-backstage/src` — เฉพาะ backend |
| `email_verification_expires_at` | `DateTime? @db.Timestamptz(6)` | Yes | — | migration เดียวกัน ไม่พบพื้นผิว SPA |
| `is_system_account` | `Boolean` | No | `false` | เพิ่ม 2026-10-29 (migration `20261029140000_add_license_intake`, backend `130e8bd97`) ทำเครื่องหมาย identity ที่ไม่ใช่มนุษย์และไม่มี user ใน Keycloak เช่น `license-master` (seed โดย `seed-system-user` อีเมล `license-master@system.invalid`) การ login, การ refresh token และการค้นหา sign-in ของ Keycloak ตอบ system account เหมือน user ที่ไม่รู้จักทุกประการ (`auth.service.ts`) ถูกอ้างอิงโดย `tb_application.system_user_id` (ดู [Applications — Data Model](/th/backstage/applications/data-model)) ไม่มีพื้นผิว SPA |
| `doc_version` | `Int` | No | `0` | token สำหรับ optimistic concurrency เพิ่มทั้งแพลตฟอร์ม (35 ตาราง รวม `tb_user` และ `tb_user_profile`) เมื่อ 2026-07-16 `UserEdit` ส่งค่านี้กลับทุก `PUT`; การเขียนที่ค่าเก่าจะถูกปฏิเสธด้วย `409` และ SPA โหลด record ใหม่พร้อม toast แจ้งความขัดแย้งแทนที่จะเขียนทับเงียบ ๆ |
| `created_at` | `DateTime? @db.Timestamptz(6)` | Yes | `now()` | Audit: เวลาที่สร้างแถว |
| `created_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้สร้าง |
| `updated_at` | `DateTime? @db.Timestamptz(6)` | Yes | `now()` | Audit: เวลาที่อัปเดตล่าสุด |
| `updated_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้อัปเดตล่าสุด |
| `deleted_at` | `DateTime? @db.Timestamptz(6)` | Yes | — | timestamp ของ soft-delete; NULL = แถวที่ยังใช้งานอยู่ |
| `deleted_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้ลบ |

**Constraints:**
- `@id` บน `id`
- `@@unique([username, deleted_at])` — map `"user_username_deleted_at_u"` — อนุญาตให้ใช้ username ซ้ำหลัง soft delete
- FK: `created_by_id` → `tb_user.id` (NoAction / NoAction)
- FK: `updated_by_id` → `tb_user.id` (NoAction / NoAction)

**Indexes:**
- `@@index([email])` — map `"user_email_idx"`
- `@@index([username])` — map `"user_username_idx"`

### 2.2 `tb_cluster_user`

ตาราง join แบบ many-to-many ระหว่าง `tb_user` และ `tb_cluster` แต่ละแถวบันทึกว่า user เฉพาะรายสังกัด cluster เฉพาะแห่ง ด้วย role ใด และสมาชิกภาพนั้น active อยู่หรือไม่ ตารางนี้เป็นแหล่งอ้างอิงหลักของสมาชิกภาพ cluster; โมดูล Users แสดงแถวเหล่านี้แบบอ่านอย่างเดียวในการ์ด Access (`UserAccessTree`)

**`parent_bu_id` ถูก drop จริง** โดย migration `20260825000000_drop_cluster_user_parent_bu` (ยืนยันว่าไม่มีใน model ปัจจุบัน อ่านทั้งไฟล์แล้ว) คอมเมนต์ของ migration เองอธิบายเหตุผล: คอลัมน์นั้นระบุว่า BU ใด "เป็นเจ้าของ" ที่นั่งของ user สำหรับการออกใบแจ้งหนี้ในอนาคต แต่ไม่มี service ใดอ่านมันเลย — ไม่มีโค้ด license/seat/subscription/invoice ที่แตะมัน เป็นเพียง passthrough ใน select/create/update และโควตาที่นั่งเป็นระดับ cluster (ไม่ใช่รายต่อ BU) มานานก่อนการ drop นี้ สมาชิกภาพ BU จริงอยู่ใน `tb_user_tb_business_unit` ทั้งหมด (§2.3); interface `UserCluster`/`AccessCluster` ของ SPA ก็ไม่เคยมี field นี้

| Field | Prisma Type | Nullable | Default | คำอธิบาย |
| ----- | ----------- | -------- | ------- | -------- |
| `id` | `String @db.Uuid` | No | `gen_random_uuid()` | Primary key |
| `user_id` | `String? @db.Uuid` | Yes | — | FK ไป `tb_user.id` |
| `cluster_id` | `String @db.Uuid` | No | — | FK ไป `tb_cluster.id` |
| `is_active` | `Boolean?` | Yes | `true` | flag สมาชิกภาพ active |
| `role` | `enum_cluster_user_role` | No | `user` | role ต่อ cluster: `admin` หรือ `user` |
| `created_at` | `DateTime? @db.Timestamptz(6)` | Yes | `now()` | Audit: เวลาที่สร้างแถว |
| `created_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้สร้าง |
| `updated_at` | `DateTime? @db.Timestamptz(6)` | Yes | `now()` | Audit: เวลาที่อัปเดตล่าสุด |
| `updated_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้อัปเดตล่าสุด |
| `deleted_at` | `DateTime? @db.Timestamptz(6)` | Yes | — | timestamp ของ soft-delete; NULL = แถวที่ยังใช้งานอยู่ |
| `deleted_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้ลบ |

**Constraints:**
- `@id` บน `id`
- FK: `cluster_id` → `tb_cluster.id` (NoAction / NoAction)
- FK: `user_id` → `tb_user.id` (NoAction / NoAction)

**Indexes:**
- `@@unique([user_id, cluster_id, deleted_at])` — map `"user_cluster_deleted_at_u"` — อนุญาตให้มอบหมายใหม่หลัง soft delete

### 2.3 `tb_user_tb_business_unit`

ตาราง join แบบ many-to-many ระหว่าง `tb_user` และ `tb_business_unit` แต่ละแถวบันทึกว่า user เฉพาะรายถูกมอบหมายให้ business unit เฉพาะแห่ง ด้วย role ใด การมอบหมายนั้น active อยู่หรือไม่ และเป็น BU เริ่มต้นของ user หรือไม่ (BU ที่แอปสินค้าคงคลังพาไปลงตอน login) ตารางนี้ถูกแก้ไขจาก dialog Add BU บนหน้าจอ edit ของ user; การ์ด Users ของโมดูล `business_unit` อ่านแถวชุดเดียวกัน

| Field | Prisma Type | Nullable | Default | คำอธิบาย |
| ----- | ----------- | -------- | ------- | -------- |
| `id` | `String @db.Uuid` | No | `gen_random_uuid()` | Primary key |
| `user_id` | `String? @db.Uuid` | Yes | — | FK ไป `tb_user.id` |
| `business_unit_id` | `String? @db.Uuid` | Yes | — | FK ไป `tb_business_unit.id` |
| `role` | `enum_user_business_unit_role` | No | `user` | role ต่อ BU: `admin` หรือ `user`; orthogonal กับการมอบหมาย RBAC ระดับแพลตฟอร์ม |
| `is_default` | `Boolean?` | Yes | `false` | ทำเครื่องหมาย BU ที่แอปสินค้าคงคลังพาไปลงตอน login |
| `is_active` | `Boolean?` | Yes | `true` | flag การมอบหมาย active |
| `created_at` | `DateTime? @db.Timestamptz(6)` | Yes | `now()` | Audit: เวลาที่สร้างแถว |
| `created_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้สร้าง |
| `updated_at` | `DateTime? @db.Timestamptz(6)` | Yes | `now()` | Audit: เวลาที่อัปเดตล่าสุด |
| `updated_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้อัปเดตล่าสุด |
| `deleted_at` | `DateTime? @db.Timestamptz(6)` | Yes | — | timestamp ของ soft-delete; NULL = แถวที่ยังใช้งานอยู่ |
| `deleted_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้ลบ |

**Constraints:**
- `@id` บน `id`
- FK: `business_unit_id` → `tb_business_unit.id` (NoAction / NoAction)
- FK: `user_id` → `tb_user.id` (NoAction / NoAction)

**Indexes:**
- `@@unique([user_id, business_unit_id, deleted_at])` — map `"user_businessunit_user_business_unit_deleted_at_u"` — อนุญาตให้มอบหมายใหม่หลัง soft delete

### 2.4 `tb_user_profile`

ส่วนขยาย profile ของ `tb_user` เก็บชื่อและ field ติดต่อเพิ่มเติมที่ SPA แสดงในฟอร์ม User Details เป็น field ที่แก้ไขได้ ความสัมพันธ์ใน Prisma เป็น 1:M (`user_id` เป็น nullable และไม่มี UNIQUE constraint ที่ระดับ Prisma) แต่ application ปฏิบัติต่อมันเป็นส่วนขยาย 1:1 โดยสร้างหรืออัปเดตแถว profile เพียงหนึ่งแถวต่อ user

| Field | Prisma Type | Nullable | Default | คำอธิบาย |
| ----- | ----------- | -------- | ------- | -------- |
| `id` | `String @db.Uuid` | No | `gen_random_uuid()` | Primary key |
| `user_id` | `String? @db.Uuid` | Yes | — | FK ไป `tb_user.id` |
| `firstname` | `String @db.VarChar(100)` | No | `""` | ชื่อจริง |
| `middlename` | `String? @db.VarChar(100)` | Yes | `""` | ชื่อกลาง |
| `lastname` | `String? @db.VarChar(100)` | Yes | `""` | นามสกุล |
| `telephone` | `String? @db.VarChar(20)` | Yes | — | หมายเลขโทรศัพท์ติดต่อ |
| `bio` | `Json? @db.Json` | Yes | `{}` | ประวัติ/บันทึกแบบอิสระเป็น JSON |
| `avatar_file_token` | `String? @db.VarChar` | Yes | — | การอ้างอิงถึงรูป avatar ของ user ใน file service ของแพลตฟอร์ม API resolve เป็นสตริง `avatar_url` แบบ presigned บน response ของ user แบบ list และ detail — token ดิบไม่ถูกส่งให้ SPA (pattern การเก็บ `file_token` เดียวกับ `tb_cluster.avatar_file_token` และ `tb_business_unit.logo_file_token`; ดู §5) เพิ่ม 2026-05-20 |
| `signature_file_token` | `String? @db.VarChar` | Yes | — | file-storage token pattern เดียวกับ `avatar_file_token` น่าจะสำหรับรูปลายเซ็นอิเล็กทรอนิกส์ **ใหม่ตั้งแต่ sync ครั้งก่อน — ไม่พบพื้นผิว SPA ที่ใดเลย** (ไม่มีการอ้างอิงใน `UserEdit.tsx`, `UserIdentityHero.tsx` หรือโมดูล service ใด); ยืนยันว่ามีเฉพาะใน schema |
| `doc_version` | `Int` | No | `0` | token สำหรับ optimistic concurrency เพิ่มทั้งแพลตฟอร์มเมื่อ 2026-07-16 (ดู `tb_user` ด้านบน) |
| `created_at` | `DateTime? @db.Timestamptz(6)` | Yes | `now()` | Audit: เวลาที่สร้างแถว |
| `created_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้สร้าง |
| `updated_at` | `DateTime? @db.Timestamptz(6)` | Yes | `now()` | Audit: เวลาที่อัปเดตล่าสุด |
| `updated_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้อัปเดตล่าสุด |
| `deleted_at` | `DateTime? @db.Timestamptz(6)` | Yes | — | timestamp ของ soft-delete; NULL = แถวที่ยังใช้งานอยู่ |
| `deleted_by_id` | `String? @db.Uuid` | Yes | — | Audit: FK ไป `tb_user.id` ของผู้ลบ |

**Constraints:**
- `@id` บน `id`
- FK: `user_id` → `tb_user.id` (NoAction / NoAction)

**Indexes:**
- `@@index([firstname, lastname])` — map `"userprofile_firstname_lastname_idx"`
- `@@index([user_id])` — map `"userprofile_user_idx"`

## 3. Relationships

```
tb_user  1 ─── M  tb_cluster_user  M ─── 1  tb_cluster
tb_user  1 ─── M  tb_user_tb_business_unit  M ─── 1  tb_business_unit
tb_user  1 ─── M  tb_user_profile
tb_user  self-FK  created_by_id, updated_by_id  (audit relations)
```

ทิศทาง FK หลัก (ทั้งหมดเป็น `onDelete: NoAction, onUpdate: NoAction`):

- `tb_cluster_user.user_id` → `tb_user.id`
- `tb_cluster_user.cluster_id` → `tb_cluster.id`
- `tb_user_tb_business_unit.user_id` → `tb_user.id`
- `tb_user_tb_business_unit.business_unit_id` → `tb_business_unit.id`
- `tb_user_profile.user_id` → `tb_user.id`

หมายเหตุ: `tb_user_tb_business_unit` **ไม่มี** คอลัมน์ `cluster_id` ใน Prisma schema การจำกัด BU ที่เลือกได้ให้อยู่ใน cluster ที่ user สังกัดอยู่บังคับที่ชั้น application (dialog Add BU query BU ที่กรองตามสมาชิกภาพ cluster ปัจจุบันของ user) ไม่ใช่เป็น FK constraint ที่ระดับฐานข้อมูล

## 4. Enums

### `enum_platform_role` — ถูกถอด (ประวัติ)

จนถึง 2026-06-10 schema กำหนด `enum_platform_role` 7 ค่า (`super_admin`, `platform_admin`, `support_manager`, `support_staff`, `security_officer`, `integration_developer`, `user`) อยู่บน `tb_user.platform_role` และ login gate ของ SPA ตรวจค่าเทียบกับ allow-list `ALLOWED_ROLES` ทั้ง enum และคอลัมน์หายไปจาก Prisma platform schema แล้ว และ frontend ถอดทุกการอ้างอิง (commit `6091ffc`, `5f629f2` ใน `carmen-backstage`) สิทธิ์เข้าถึงแพลตฟอร์มตอนนี้แสดงเป็นการมอบหมาย role แบบ permission-key ใน `tb_backstage_role` / `tb_user_tb_backstage_role` (พร้อมตาราง flag แยก `tb_backstage_super_admin`) — ดู [Backstage Roles data model](/th/backstage/rbac/data-model) สำหรับตารางเหล่านั้น และ [Backstage Roles §5](/th/backstage/rbac) สำหรับการ map ของเก่า→ตัวแทนแบบเต็ม

### `enum_cluster_user_role` — 2 ค่า

อยู่บน `tb_cluster_user.role` ควบคุมสิ่งที่ user ทำได้ภายใน cluster หนึ่ง ๆ เป็นอิสระจากการมอบหมาย RBAC ระดับแพลตฟอร์ม — วิศวกร support ของ Carmen BLUE อาจมีสิทธิ์ cluster `admin` ใน cluster หนึ่งและสิทธิ์ cluster `user` ในอีก cluster หนึ่งได้

| ค่า | ความหมาย |
| --- | -------- |
| `admin` | ผู้ดูแลระดับ cluster; จัดการ BU และรายชื่อ user ของ cluster ได้ |
| `user` | สมาชิก cluster ทั่วไป; เข้าถึงแบบอ่านและปฏิบัติการภายใน cluster |

### `enum_user_business_unit_role` — 2 ค่า

อยู่บน `tb_user_tb_business_unit.role` ควบคุมสิ่งที่ user ทำได้ภายใน business unit หนึ่ง ๆ เป็นอิสระจากทั้งการมอบหมาย RBAC ระดับแพลตฟอร์มและ `enum_cluster_user_role`

| ค่า | ความหมาย |
| --- | -------- |
| `admin` | ผู้ดูแลระดับ BU; จัดการการตั้งค่าและการดำเนินงานสินค้าคงคลังของ BU ได้ |
| `user` | สมาชิก BU ทั่วไป; เข้าถึงเชิงปฏิบัติการใน workflow สินค้าคงคลังของ BU |

## 5. Divergences จาก shape ของ carmen-backstage SPA

interface `UserFormData` ใน `UserEdit.tsx` (บรรทัด 73–81) ประกาศ field ที่แก้ไขได้ 7 ตัว: `username`, `email`, `alias_name`, `firstname`, `middlename`, `lastname`, `is_active` (ประวัติ: `platform_role` เป็น field ตัวที่ 8 จนกระทั่ง migration RBAC ถอดมันออกจากฟอร์มและ schema — commit `6091ffc`)

divergence ระดับ Prisma คือ `firstname`, `middlename` และ `lastname` **ไม่ได้** อยู่ใน `tb_user` แต่อยู่ใน `tb_user_profile` SPA แบนทั้งสองตารางเป็นอ็อบเจกต์ `UserFormData` เดียวและแยกการเขียนระหว่าง `tb_user` (field หลัก) กับ `tb_user_profile` (field ชื่อ) อย่างโปร่งใส ฟังก์ชัน load ของ `UserEdit.tsx` ยืนยันเรื่องนี้: มัน merge `profile.firstname || user.firstname` ตอนเติมฟอร์ม สะท้อนว่า record เก่าบางรายอาจมี field ชื่อบนแถว user ก่อนที่จะมีตารางส่วนขยาย profile

interface `User` ใน `src/types/index.ts` ก็มี `firstname`, `middlename`, `lastname` โดยตรง (ไม่ได้ซ้อนอยู่ใต้ key `user_profile`) ซึ่งเป็น shape ของ API response ที่แบนแล้ว ไม่ใช่ shape การเก็บของ Prisma

ฟังก์ชัน load ยังอ่าน `profile.alias_name || user.alias_name` ด้วย; เนื่องจาก `alias_name` ไม่เคยอยู่บน `tb_user_profile` ขา profile จึง resolve เป็น undefined เสมอและ `user.alias_name` เป็นค่าที่มีผลจริง — fallback เชิงป้องกันที่ SPA มีแต่ไม่ได้พึ่งพา

divergence ด้าน read-shape เพิ่มเติมอีกสามข้อ:

- **Audit columns** — Prisma เก็บ trio แบบ flat (`created_at`/`created_by_id`, `updated_at`/`updated_by_id`, `deleted_at`/`deleted_by_id`, ID ดิบ); API resolve FK `_id` เป็นชื่อ actor และจัดกลุ่มทั้งหมดไว้ใต้ object `audit` แบบ nested (`audit.created/updated/deleted` แต่ละตัวเป็น `{ at, id, name, avatar }`) helper `normalizeAudit()` ที่ใช้ร่วมกัน (`src/utils/audit.ts`) อ่านทั้งสอง shape แต่ **shape แบบ nested ถูกลองก่อนและคอลัมน์ flat เป็นเพียง fallback** — `fromNested(nested?.created) ?? fromFlat(record.created_at, record.created_by_name, record.created_by)` และเช่นเดียวกันสำหรับ `updated`/`deleted` — กลับกับที่หน้านี้ฉบับก่อนระบุไว้ รายการ `updated` ของ record จะแสดงเฉพาะเมื่อ `everEdited` เป็น true: actor ของ updated ที่ resolve แล้วมี `name` หรือ (หากไม่มีชื่อ) `at` ของมันต่างจาก `created.at` — การเปรียบเทียบ `updated_at === created_at` ธรรมดาไม่ใช่สิ่งที่ gate มัน เพราะ `updated_at` มี default `now()` ทุกครั้งที่ insert และมิฉะนั้นจะดูเหมือน "ถูกแก้ไข" บนแถวใหม่เอี่ยมเมื่อ timestamp ทั้งสองต่างกันเพราะความละเอียดของนาฬิกา
- **Avatar** — Prisma เก็บ `avatar_file_token` บน `tb_user_profile`; API คืน **สตริง `avatar_url`** แบบ presigned บน response แบบ list และ detail และ SPA อ่าน `user.avatar_url || profile.avatar_url` สังเกตความต่างกับ clusters/business units ซึ่ง pattern token เดียวกัน resolve เป็น *object* `PresignedImage` ที่ฝังมา (`{ url, expires_at }`) บน key `logo`/`avatar` — user ได้สตริงธรรมดา
- **Array การมอบหมายแบบ nested** — response detail (`GET /api-system/user/:id`) ฝัง `clusters` ของ user (แถว `tb_cluster_user` พร้อม object `cluster` แบบ nested) และ `business_units` (แถว `tb_user_tb_business_unit` พร้อม object `business_unit` แบบ nested); response แบบ list ฝัง array `business_unit` ที่ใช้สำหรับคอลัมน์จำนวน BU active/ทั้งหมด

ไม่พบ divergence อื่นเมื่อ 2026-09-05 (ตรวจซ้ำกับ backend HEAD `3bae0679d`; `doc_version` ตรงกันทั้งสองฝั่ง ไม่ใช่ divergence)

| field ของ SPA | แหล่งใน SPA | ตาราง Prisma | หมายเหตุ |
| ------------- | ----------- | ------------ | -------- |
| `username` | `UserFormData` | `tb_user.username` | ตรงกัน |
| `email` | `UserFormData` | `tb_user.email` | ตรงกัน |
| `alias_name` | `UserFormData` | `tb_user.alias_name` | โหลดผ่าน `profile.alias_name \|\| user.alias_name`; ขา profile เป็น undefined เสมอ — ตรงกันโดยผล |
| `is_active` | `UserFormData` | `tb_user.is_active` | ตรงกัน |
| `firstname` | `UserFormData` | `tb_user_profile.firstname` | SPA แบน profile เข้าฟอร์ม user |
| `middlename` | `UserFormData` | `tb_user_profile.middlename` | SPA แบน profile เข้าฟอร์ม user |
| `lastname` | `UserFormData` | `tb_user_profile.lastname` | SPA แบน profile เข้าฟอร์ม user |
| `avatar_url` | `UserRecord` / read shape ของ detail (อ่านอย่างเดียว) | `tb_user_profile.avatar_file_token` | resolve เป็น presigned URL ฝั่ง server; ไม่ใช่ส่วนของฟอร์ม |

## 6. References

**หลัก (source of truth):**
- `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` (เลขบรรทัดตรวจซ้ำกับ backend HEAD `c9d788829`, 2026-10-27) — model `tb_cluster_user` (บรรทัด 405), `tb_user_profile` (บรรทัด 778), `tb_user_tb_business_unit` (บรรทัด 826), `tb_user` (บรรทัด 582); enum `enum_cluster_user_role` (บรรทัด 934), `enum_user_business_unit_role` (บรรทัด 972) `doc_version` เพิ่มลง `tb_user`/`tb_user_profile` เมื่อ 2026-07-16 (`8e53bbe`); `tb_cluster_user.parent_bu_id` ถูก drop โดย migration `20260825000000_drop_cluster_user_parent_bu`; `email_verified_at`/`email_verification_token_hash`/`email_verification_expires_at` เพิ่มลง `tb_user` โดย migration `20260804000000_user_email_verification` (`enum_platform_role` และ `tb_user.platform_role` ไม่มีอยู่แล้ว — ดู §4)

**รอง (shape ฝั่ง consumer):**
- `../carmen-backstage/src/pages/UserEdit.tsx` — interface `UserFormData` (บรรทัด 73–81); ค่าคงที่ `BU_ROLES`; logic load ที่ merge field ของ `tb_user` + `tb_user_profile` และ resolve `avatar_url`; การเดินสาย `doc_version` ผ่าน `../carmen-backstage/src/utils/docVersion.ts` interface `UserCluster`/`ClusterBU` ที่นี่ (และ `AccessCluster`/`AccessBU` ใน `userEdit/UserAccessTree.tsx`) ยืนยันว่า SPA ไม่เคยจำลอง `parent_bu_id`
- `../carmen-backstage/src/pages/userEdit/{UserIdentityHero,UserAccessTree}.tsx` — การ์ด hero (ตอนนี้มีบรรทัด `AuditMeta`) และลำดับชั้นการเข้าถึง cluster+BU ที่รวมกันซึ่งมาแทนการ์ด Clusters/Business Units แยก; แต่ละแถว BU ยัง render บรรทัด audit แบบกะทัดรัดผ่าน `latestActor()`
- `../carmen-backstage/src/pages/UserManagement.tsx` — shape ของ `UserRecord` ใน list (รวม `avatar_url`, คอลัมน์จำนวน BU)
- `../carmen-backstage/src/utils/audit.ts` — `normalizeAudit()`, `latestActor()`, `auditCsvFields()` — ตัวอ่านเดียวสำหรับทั้ง shape audit แบบ nested และ flat
- `../carmen-backstage/src/pages/UserBackstageEdit.tsx` (บรรทัด 44, 198) — พื้นผิว SPA เดียวของ `tb_user.email_verified_at`; `UserEdit.tsx`/`UserManagement.tsx` ของโมดูลนี้เองไม่เคยอ่าน
- `../carmen-backstage/src/types/index.ts` — interface `User` (shape ของ API response ที่แบนแล้ว), interface `UserInfo`, `Audit`/`AuditEntry`
- `../carmen-backstage/src/services/userService.ts` — REST client ที่ `/api-system/user` รวมถึง `getDirectorySummary` ที่ `/api-system/user/summary`
- `../carmen-backstage/src/context/AuthContext.tsx` — login gate แบบ permission-based (permission ที่มีผลจริง ไม่ใช่ allow-list ของ role); ดู [Backstage Roles](/th/backstage/rbac)

**ลิงก์ไปหน้า landing:** [users](/th/backstage/users)
