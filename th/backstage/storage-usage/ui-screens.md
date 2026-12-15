---
title: Storage Usage — หน้าจอ UI (UI Screens)
description: StorageUsageList — การ์ดยอดรวมทั้ง fleet แถบสรุปห้าช่อง ตารางราย BU พร้อมแถบการใช้ Quota from และ badge สถานะ Measure all ที่ poll ความคืบหน้า และการส่งออก CSV
published: true
date: 2026-12-15T12:00:00.000Z
tags: book/backstage, storage-usage, ui-screens
editor: markdown
dateCreated: 2026-12-02T12:10:57.000Z
---

# Storage Usage — UI Screens

> **At a Glance**
> **หน้าจอ:** `StorageUsageList` (`/storage-usage`) &nbsp;·&nbsp; **ข้อมูล:** เรียกครั้งเดียวไม่แบ่งหน้า กรองฝั่ง browser &nbsp;·&nbsp; **การกระทำ:** Measure all (`storage_quota.manage`) &nbsp;·&nbsp; **สถานะที่จำไว้:** ไม่มี

## 1. ภาพรวม

หน้ารายการแบบอ่านอย่างเดียว หัวหน้า "Storage Usage" / "Database and attachment usage of every business unit, fullest first (last stored measurement)" ทุกแถวมาจาก `GET /api-system/storage-usage` ในการเรียกครั้งเดียว การค้นหา ตัวกรองสรุป และการเรียงทำใน browser

## 2. ยอดรวมทั้ง fleet

การ์ดสองใบ: **Total database storage** และ **Total attachment storage** แต่ละใบแสดง "of {{quota}} allocated across {{count}} business units" ระหว่างที่ `license_storage_quota` ปิด การ์ดฐานข้อมูลแสดงเฉพาะยอดที่ใช้

## 3. แถบสรุป

| ช่อง | นับ BU ที่… |
|---|---|
| Business units | ทั้งหมด (ล้างตัวกรอง) |
| Near limit (≥ 80%) | มีชนิดใดใช้ตั้งแต่ 80% ของโควตาขึ้นไปแต่ยังไม่ถึง 100% |
| Over quota | มีชนิดใดถึงหรือเกิน 100% |
| Blocked | ถูกบล็อกอยู่ |
| On a storage licence | ใช้โควตาจากใบ STQ ไม่ใช่ค่าเริ่มต้น |

ชนิดที่ใช้ถึง 100% ขึ้นไปนับใน **Over quota** ไม่นับใน Near limit BU ที่มีชนิดเกิน 100% เพียงชนิดเดียวที่ติดธงจึงอยู่ใน Over quota เท่านั้น ส่วน BU ที่ชนิดหนึ่งใกล้เต็มและอีกชนิดเกินโควตาจะอยู่ในทั้งสองช่อง

## 4. ตาราง

การค้นหา: "Search BU code or name…" ไม่พบผลจะแสดง "No business unit matches" พร้อม **Clear filters**

| คอลัมน์ | เนื้อหา |
|---|---|
| Business unit | รหัสและชื่อ ลิงก์ไป `/business-units/:id/edit?tab=licenses` |
| Database | ที่ใช้ / โควตา พร้อมแถบที่สเกลถึง 120% และขีดที่ 80% และ 100% เมื่อ flag DB ปิดแสดงเฉพาะขนาดที่ใช้ |
| Attachment | เหมือนกัน สำหรับไฟล์แนบ |
| Quota from | เลขใบ STQ หรือ **Default** |
| Status | **Exempt**, **Blocked** และ badge ธง **Shared schema** / **No schema** / **Measure failed** |
| Measured | เวลาที่วัดล่าสุด หรือ "Never" |

การเรียงเริ่มต้นคือเต็มที่สุดก่อน (เปอร์เซ็นต์สูงสุด หรือตามขนาดที่ใช้เมื่อ flag DB ปิด)

## 5. Measure all

แสดงเฉพาะผู้มี `storage_quota.manage` `POST …/storage-usage/measure-all` เริ่มรอบวัดทุก BU ทีละตัว ปุ่มจะเปลี่ยนเป็น "Measuring {{done}}/{{total}}" และหน้าจะ poll `GET …/measure-all` ทุก 5 วินาที เมื่อจบจะ toast "Measured {{total}} BUs" หรือ "Measured {{total}} BUs, {{failed}} failed" แล้วโหลดรายการใหม่ ถ้ามีรอบกำลังรันอยู่จะได้ 409 ("A measurement run is already active") การเปิดหน้านี้ใหม่ระหว่างรอบจะแสดงความคืบหน้าต่อ

## 6. ส่งออก CSV

ไฟล์ `storage-usage` (UTF-8 พร้อม BOM): รหัส BU ชื่อ ตามด้วยไบต์ที่ใช้ ไบต์โควตา และ % ของแต่ละชนิด แล้ว Quota from, Exempt, Blocked, Measured ระหว่างที่ flag DB ปิดจะตัดคอลัมน์โควตาและ % ของ DB ออก (ไบต์ที่ใช้ยังอยู่)

## 7. ภาพหน้าจอ

ถ่ายใหม่ในรอบถ่ายภาพหน้าจอของ Backstage

## 8. แหล่งข้อมูลอ้างอิง

- `../carmen-backstage-plugin-storage-usage/pages/StorageUsageList.tsx` (plugin ของตัวเองตั้งแต่ 2026-12-09; ก่อนหน้านั้น `src/pages/licenses/` ใน carmen-backstage แล้วจึงอยู่ใน plugin licensing), `src/shared/tenancy/clusterAdmin/businessUnitForm/StorageMeter.tsx` ของ host, `src/services/storageQuotaService.ts` ของ host
- `../carmen-backstage/src/i18n/en.ts` — `pages.storageQuota.*`
- [Storage Usage](/th/backstage/storage-usage), [Data Model](/th/backstage/storage-usage/data-model)
