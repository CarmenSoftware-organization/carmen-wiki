---
title: Storage Usage — แบบจำลองข้อมูล (Data Model)
description: tb_business_unit_storage_usage (ราย BU และชนิด — ที่ใช้ โควตา ขั้น exceeded_at ธง) tb_business_unit_storage_quota (exempt และ note) tb_storage_reclaim_job คีย์ config storage_quota และ endpoint ของ storage
published: true
date: 2026-12-09T13:00:00.000Z
tags: book/backstage, storage-usage, data-model
editor: markdown
dateCreated: 2026-12-02T12:10:57.000Z
---

# Storage Usage — Data Model

> **At a Glance**
> **ตาราง:** `tb_business_unit_storage_usage` · `tb_business_unit_storage_quota` · `tb_storage_reclaim_job` (เป็นเจ้าของ) · `tb_business_unit_storage_license` (อ่าน; Licenses เป็นเจ้าของ) &nbsp;·&nbsp; **Enum:** `enum_storage_kind` &nbsp;·&nbsp; **Config:** `storage_quota` &nbsp;·&nbsp; **ผู้เขียน:** storage-quota service ของ gateway

> **แหล่งข้อมูลจริง:** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma`; migration `20261104090000_add_bu_storage_quota`, `20261104100000_add_storage_reclaim_job`

## 1. ภาพรวม

ตารางผลวัดเก็บเฉพาะผลวัด**ล่าสุด**ต่อ BU และชนิด — ไม่มีประวัติ การวัดแต่ละครั้ง upsert แถว คำนวณขั้นใหม่ ตั้งหรือล้าง `exceeded_at` และส่งอีเมลถึงทีม แถว quota เก็บเฉพาะค่าราย BU ที่เจ้าหน้าที่ตั้งได้ (exempt, note) ส่วนตัวเลขโควตามาจากใบ STQ แล้ว (ดู [Licenses: Data Model](/th/backstage/licenses/data-model) §2.6)

## 2. เอนทิตี

### 2.1 `tb_business_unit_storage_usage`

| ฟิลด์ | ชนิด | คำอธิบาย |
|---|---|---|
| `bu_id` + `kind` | PK | `kind` เป็น `enum_storage_kind`: `database`, `attachment` |
| `used_bytes` | BigInt | ขนาดที่วัดล่าสุด |
| `quota_bytes` | BigInt | โควตาที่มีผลตอนวัด (DB เป็น 0 ระหว่างที่ `license_storage_quota` ปิด) |
| `measured_at` | Timestamptz | |
| `exceeded_at` | Timestamptz? | จุดเริ่มนับช่วงผ่อนผัน ตั้งเฉพาะเมื่อเต็มและเปิด `enforce` |
| `warned_step` | Int? | ขั้นต่ำสุดที่ส่งอีเมลไปแล้ว (20/10/5/3/0) |
| `blocked_notified_at` | Timestamptz? | เวลาที่ส่งอีเมล "now blocked" |
| `flag` | String? | `shared_schema`, `null_schema`, `measure_failed` |

### 2.2 `tb_business_unit_storage_quota`

| ฟิลด์ | ชนิด | คำอธิบาย |
|---|---|---|
| `bu_id` | PK | |
| `db_quota_bytes`, `file_quota_bytes` | BigInt? | ค่า override แบบเดิม `NULL` = ค่าเริ่มต้น ถูกแปลงเป็นใบ STQ โดย migration ของใบ storage |
| `exempt` | Boolean | ไม่บล็อก BU นี้เลย |
| `note` | String? | หมายเหตุภายใน |
| `updated_at`, `updated_by_id` | | |

### 2.3 `tb_storage_reclaim_job`

หนึ่งแถวต่อการรัน `VACUUM FULL` หนึ่งครั้ง เริ่มจากการ์ด Storage quota ของ BU `status` `queued` / `running` / `done` / `failed` มี job ที่ทำงานอยู่ได้ไม่เกินหนึ่งตัวต่อ database pool `heartbeat_at` ใช้ตรวจ job ที่ค้าง `bytes_before` / `bytes_after` และ `skipped_tables` แสดงตารางที่ข้ามเพราะถูก lock หรือหมดเวลา

## 3. Config `storage_quota`

| คีย์ | ค่าเริ่มต้น |
|---|---|
| `default_db_bytes` | 5 GB |
| `default_file_bytes` | 5 GB |
| `team_emails` | `[]` |
| `enforce` | `false` |
| `grace_days` | 7 (0–365) |

แก้ไขได้ที่ [Backstage Config](/th/backstage/backstage-config)

## 4. Endpoint

| Endpoint | คีย์ (ระดับ backstage ทั้งระบบ) | ใช้ทำอะไร |
|---|---|---|
| `GET /api-system/storage-usage` | `storage_quota.read` | ทุก BU ไม่แบ่งหน้า |
| `POST /api-system/storage-usage/measure-all` | `storage_quota.manage` | เริ่มรอบวัดทั้ง fleet ได้ 409 ถ้ามีรอบทำงานอยู่ |
| `GET /api-system/storage-usage/measure-all` | `storage_quota.read` | สถานะรอบ (`running`, `done`, `total`, `failed`) |
| `GET /api-system/business-units/:id/storage-quota` | `storage_quota.read` | ผลวัด โควตา และที่มาของ BU หนึ่ง |
| `PUT /api-system/business-units/:id/storage-quota` | `storage_quota.manage` | ตั้ง `exempt` / `note` เท่านั้น |
| `POST /api-system/business-units/:id/storage-quota/measure` | `storage_quota.manage` | วัด BU หนึ่งทันที |
| `POST`, `GET /api-system/business-units/:id/storage-quota/reclaim` | manage / read | เริ่ม / อ่าน reclaim job |
| `GET`, `POST measure` `/api/:bu_code/storage-usage` | แอปของ BU | ผลวัดของ tenant เอง (Carmen BLUE) |
| `GET /api/internal/storage/bu-codes`, `POST /api/internal/storage/measure` | `InternalJobGuard` | เรียกโดย cron job `storage_measure` |

## 5. รหัส error

| รหัส | HTTP | เมื่อไร |
|---|---|---|
| `STORAGE_QUOTA_EXCEEDED` | 403 | BU ที่ถูกบล็อกพยายามสร้างรายการหรืออัปโหลดไฟล์ |
| `STORAGE_LICENSE_NOT_IN_FORCE` | 409 | แก้ไขใบ storage ที่ถูกแทนที่แล้ว |
| `STORAGE_LICENSE_CONFLICT` | 409 | ออกใบ storage สองใบให้ BU เดียวกันพร้อมกัน |

## 6. แหล่งข้อมูลอ้างอิง

- `../carmen-turborepo-backend/apps/backend-gateway/src/storage-quota/` — service ตรรกะขั้น controller
- `../micro-cronjobs/internal/executor/storage_measure.go`
- [Storage Usage](/th/backstage/storage-usage), [UI Screens](/th/backstage/storage-usage/ui-screens)
