---
title: การใช้พื้นที่จัดเก็บ (Storage Usage)
description: มุมมองทั้ง fleet ของการใช้พื้นที่ฐานข้อมูลและไฟล์แนบของทุก business unit เทียบกับโควตา — ขั้นการเตือน ช่วงผ่อนผันและการบล็อก Measure all และที่มาของโควตา (ใบ storage หรือค่าเริ่มต้นใน config)
published: true
date: 2026-12-15T12:00:00.000Z
tags: book/backstage, storage-usage
editor: markdown
dateCreated: 2026-12-02T12:10:57.000Z
---

# Storage Usage (การใช้พื้นที่จัดเก็บ)

**Storage Usage** แสดงขนาดฐานข้อมูลและขนาดไฟล์แนบที่วัดล่าสุดของทุก business unit เทียบกับโควตา เรียงจากที่เต็มที่สุดก่อน เป็นคู่ระดับ fleet ของการ์ด **Storage quota** ในแท็บ Licenses ของหน้า business unit ค่าที่แสดงเป็นผลวัดที่เก็บไว้ ไม่ใช่ค่าสด cron job วัดทุก BU ทุกคืน และเจ้าหน้าที่ที่มี `storage_quota.manage` สั่งวัดทั้ง fleet ใหม่ได้ทันที

> **At a Glance**
> **หน้าจอ:** `StorageUsageList` (`/storage-usage`) &nbsp;·&nbsp; **Plugin:** `storage_usage` 1.0.0, repo `carmen-backstage-plugin-storage-usage` mount ที่ `src/plugins/storageUsage/` (แยกจาก Licensing 1.1.0 เมื่อ 2026-12-09, carmen-backstage `e16b1c0a`; route, แถว nav และคีย์ไม่เปลี่ยน) &nbsp;·&nbsp; **Nav:** กลุ่ม License Management, `permission: 'storage_quota.read'`, `widePermission`, **ไม่มี feature flag** &nbsp;·&nbsp; **คีย์:** `storage_quota.read` (ดู), `storage_quota.manage` (Measure all) — ทั้งสองต้องเป็นระดับ backstage ทั้งระบบ &nbsp;·&nbsp; **API:** `GET /api-system/storage-usage` · `POST|GET /api-system/storage-usage/measure-all` &nbsp;·&nbsp; **ตาราง:** `tb_business_unit_storage_usage`, `tb_business_unit_storage_quota`

## 1. ภาพรวม

แต่ละ BU มีพื้นที่สองชนิด วัดแยกกัน:

| ชนิด | วัดจาก | โควตามาจาก |
|---|---|---|
| `database` | ขนาด tenant schema ของ BU | `db_quota_bytes` ของใบ storage (STQ) ที่มีผลอยู่ ถ้าไม่มีใช้ `storage_quota.default_db_bytes` (5 GB) |
| `attachment` | ขนาดไฟล์ของ BU ใน file store (ไม่รวม `business_unit_note`, `cluster_note`, `news`) | `file_quota_bytes` ของใบ ถ้าไม่มีใช้ `storage_quota.default_file_bytes` (5 GB) |

คอลัมน์ **Quota from** แสดงเลขใบอนุญาต หรือ **Default** ใบ storage ออกและแทนที่ได้ที่หน้า [Licenses](/th/backstage/licenses) (แท็บ By storage license) หรือจากการยืนยัน [License Intake](/th/backstage/license-intakes)

## 2. บริบททางธุรกิจ

tenant โตได้ไม่มีขีดจำกัดถ้าไม่มีอะไรหยุด และ database pool ที่ใช้ร่วมกันเมื่อเต็มจะกระทบทุก BU ในนั้น โควตาช่วยให้ทีม Carmen ได้รับคำเตือนทางอีเมลล่วงหน้า แล้ว — เฉพาะเมื่อเปิด enforcement — จะบล็อก BU ที่เต็มไม่ให้สร้างรายการใหม่หรืออัปโหลดไฟล์หลังพ้นช่วงผ่อนผัน การดูและแก้ไขข้อมูลเดิมไม่ถูกบล็อกเลย

## 3. แนวคิดสำคัญ

### 3.1 ขั้นการเตือน

หลังวัดแต่ละครั้ง ระบบคำนวณขั้นจากเปอร์เซ็นต์ที่เหลือ:

```
quota <= 0            → ไม่มีขั้น (ไม่ถือว่าเต็ม)
used >= quota         → ขั้น 0 (เต็ม)
เหลือ <= 3%           → ขั้น 3
เหลือ <= 5%           → ขั้น 5
เหลือ <= 10%          → ขั้น 10
เหลือ <= 20%          → ขั้น 20
อื่น ๆ                → ไม่มีขั้น
```

ทีม (`storage_quota.team_emails`) ได้รับอีเมลเมื่อ BU ลงไปถึงขั้นที่ต่ำกว่าขั้นที่เตือนไปล่าสุด (`warned_step`) และอีกครั้งเมื่อเริ่มบล็อก

### 3.2 ช่วงผ่อนผันและการบล็อก

| ค่าตั้ง (config `storage_quota`) | ค่าเริ่มต้น | ผล |
|---|---|---|
| `enforce` | `false` | ปิด: วัดและเตือนเท่านั้น ไม่เริ่มนับช่วงผ่อนผัน |
| `grace_days` | 7 | เมื่อเปิด `enforce` ระบบตั้ง `exceeded_at` เมื่อชนิดใดเต็ม และบล็อกการเติบโตเมื่อ `exceeded_at + grace_days ≤ now` ขณะที่ยังเต็มอยู่ |

BU ที่ถูกบล็อกจะได้ `403 STORAGE_QUOTA_EXCEEDED` เมื่อสร้างรายการหรืออัปโหลด ไม่ถูกบล็อกเลย: BU ที่ตั้ง **Exempt** ไว้ในการ์ด Storage quota และ BU ที่ผลวัดติดธง (`shared_schema`, `null_schema`, `measure_failed`)

### 3.3 flag ของโควตาฐานข้อมูล

โควตาฐานข้อมูลมีผลเฉพาะเมื่อ feature flag `license_storage_quota` เป็น `active` เท่านั้น ไม่เช่นนั้นถือว่าโควตา DB เป็น 0 (ไม่เต็ม ไม่ถูกบล็อก) แต่ยังวัดขนาด DB และแสดงโดยไม่มีเปอร์เซ็นต์ โควตาไฟล์แนบมีผลเสมอ ดู [Feature Flags](/th/backstage/feature-flags)

## 4. สิทธิ์

| ชั้น | กฎ |
|---|---|
| Route `/storage-usage` และแถวใน nav | `storage_quota.read`, `widePermission` (สิทธิ์ระดับ cluster ไม่นับ) |
| ปุ่ม **Measure all** | `<Can permission="storage_quota.manage">` |
| ลิงก์ชื่อ BU | เปิด `/business-units/:id/edit?tab=licenses` หน้าปลายทางต้องมี `cluster.update` |
| Gateway | `BackstageWidePermissionGuard` บนทุก endpoint ของ storage quota: read สำหรับ `GET`, manage สำหรับการวัด reclaim และ `PUT` exempt/note |

## 5. Edge Cases

| กรณี | พฤติกรรม |
|---|---|
| กด **Measure all** ขณะมีรอบกำลังรัน (ผู้ใช้คนใดก็ตาม) | `409` toast "A measurement run is already active" |
| gateway หลาย instance | สถานะรอบอยู่ในหน่วยความจำของแต่ละ instance instance ที่สองจึงไม่เห็นรอบของ instance แรก |
| BU วัดไม่สำเร็จ | เก็บตัวเลขเดิมไว้และติดธง `measure_failed` toast ตอนจบเป็น "Measured N BUs, M failed" |
| `license_storage_quota` ปิด | % และโควตา DB หายไปจากแถว ตัวกรอง การเรียง และ CSV แต่ยังแสดงขนาด DB |
| BU บน schema ที่ใช้ร่วมหรือไม่มี schema | ติดธง "Shared schema" / "No schema" และไม่ถูกบล็อก |

E2E: `../carmen-backstage-e2e/tests/backstage-pages/backstage-pages-smoke.spec.ts` เคส `TC-STU-010001`–`TC-STU-010003` (หน้าแสดงผล ลิงก์ใน sidebar จำนวนแถว) เป็นแบบอ่านอย่างเดียว ไม่ทดสอบ Measure all

## 6. โมดูลที่เกี่ยวข้อง

- [Business Units](/th/backstage/business-units) — การ์ด Storage quota ราย BU (Measure now, Exempt, note, Reclaim space)
- [Licenses](/th/backstage/licenses) — ใบ storage (STQ) ที่กำหนดโควตา
- [Backstage Config](/th/backstage/backstage-config) — นโยบาย `storage_quota` (ค่าเริ่มต้น อีเมลทีม ช่วงผ่อนผัน enforcement)
- [Cronjobs](/th/backstage/cronjobs) — job `storage_measure` (`0 2 * * *`)
- [License Intakes](/th/backstage/license-intakes) — ใบขายที่มีตัวเลข storage

## 7. แหล่งข้อมูลอ้างอิง

- `../carmen-backstage-plugin-storage-usage/pages/StorageUsageList.tsx` (ตั้งแต่ 2026-12-09 โค้ดไม่เปลี่ยน; head `d86beec` ระหว่าง 2026-12-04 ถึง 2026-12-09 คือ `pages/licenses/StorageUsageList.tsx` ใน plugin licensing ก่อนหน้านั้น `src/pages/licenses/` ใน carmen-backstage) การ์ดของ BU คือ `components/BuStorageQuotaCard.tsx` ใน `../carmen-backstage-plugin-organization/`; `StorageMeter.tsx` อยู่ใน host ที่ `src/shared/tenancy/clusterAdmin/businessUnitForm/`; `src/services/storageQuotaService.ts` และ `src/utils/storageQuota.ts` ยังอยู่ใน host (ตรวจใหม่ 2026-12-15 ที่ `1da8e493`)
- `../carmen-turborepo-backend/apps/backend-gateway/src/storage-quota/{storage-quota.service,storage-step,storage-quota-system.controller}.ts`
- `../carmen-backstage/docs/superpowers/specs/2026-11-03-storage-quota-license-design.md`
- ตรวจซ้ำกับ `carmen-backstage` `d0ee59d1` และ `carmen-turborepo-backend` `0439c1646` (2026-12-02)

## 8. หน้าในโมดูลนี้

- [UI Screens](/th/backstage/storage-usage/ui-screens) — การ์ดยอดรวม แถบสรุป ตาราง Measure all CSV
- [Data Model](/th/backstage/storage-usage/data-model) — ตารางผลวัด ตาราง quota และ reclaim job, endpoint
