---
title: ใบรับสินค้า — โมเดลข้อมูล — ตารางคอมเมนต์
description: ตารางคอมเมนต์ / ไฟล์แนบระดับเอกสารและระดับบรรทัดสำหรับโมดูลใบรับสินค้า — ข้อความ, JSON ไฟล์แนบ, และ enum ประเภทคอมเมนต์ (user/system)
published: true
date: '2026-12-02T13:22:10.000Z'
tags: good-receive-note, data-model, inventory, carmen-software, comments, attachments
editor: markdown
dateCreated: 2026-05-20T00:00:00.000Z
---

# ใบรับสินค้า — โมเดลข้อมูล — ตารางคอมเมนต์

## 1. ภาพรวม

โมดูลใบรับสินค้าเก็บข้อมูลโน้ตที่เขียนโดยผู้ใช้และที่ระบบสร้างขึ้น พร้อมไฟล์แนบ ไว้บนตาราง `*_comment` เฉพาะ แยกจากตาราง header / detail ที่ถือ lifecycle ซึ่งบันทึกไว้ใน [01 — โมเดลข้อมูล](/th/inventory/good-receive-note/01-data-model) ทุกแถวคอมเมนต์บรรจุ `message` แบบ free-text, `attachments` ในรูป JSON array ของ S3-token record (`{originalName, fileToken, contentType}`), และตัวแยกประเภท `type` (`enum_comment_type`) ที่แยกรายการที่ผู้ใช้เขียนออกจาก system-generated transition note ตารางคอมเมนต์ระดับเอกสารผูกกับ header ของเอกสาร; ตารางคอมเมนต์ระดับบรรทัดผูกกับบรรทัดเฉพาะ เพื่อให้บันทึกหลักฐานต่อบรรทัดได้ (เช่น "ภาพถ่ายความเสียหายของสินค้ารายการนี้")

## 2. โครงสร้างร่วม

ทุกแถว `*_comment` ในโมดูลนี้ใช้ column layout เดียวกัน:

```
id                  uuid / PK
<parent>_id         uuid / FK to header or detail row
message             text (free-form, nullable)
attachments         json — array of `{originalName, fileToken, contentType}` (nullable)
type                enum_comment_type — `user` (default) | `system`
created_at          timestamp
created_by_id       uuid / FK to tb_user
updated_at          timestamp
updated_by_id       uuid / FK to tb_user
```

โครงสร้างเดียวกันนี้ใช้กับคอมเมนต์ระดับ header และระดับ detail; ต่างกันเฉพาะ FK ของ parent

## 3. ตาราง

### 3.1 tb_good_received_note_comment

รายการ workflow / activity log ที่แนบกับ header GRN ไม่มีตาราง `tb_good_received_note_workflow` เฉพาะ — ตาราง comment นี้บวกกับ JSON workflow columns บน header คือบันทึกถาวรของ timeline workflow แต่ละแถวเป็น user comment (`type = user`) หรือ system event (`type = system`) เช่นการเปลี่ยนขั้น

| Field | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key |
| `doc_version` | `Int` | No | ตัวนับ optimistic-lock default `0` (`@default(0)`) เพิ่มขึ้นเมื่อ update โดย tenant client |
| `good_received_note_id` | `String @db.Uuid` | No | FK ไปยัง `tb_good_received_note.id` |
| `type` | `enum_comment_type` | No | `user` หรือ `system` default `user` |
| `user_id` | `String @db.Uuid` | Yes | user id ผู้เขียน (null สำหรับ `system`) |
| `message` | `String` | Yes | เนื้อ comment free-text |
| `attachments` | `Json @db.JsonB` | Yes | array ของ `{ originalName, fileToken, contentType }` default `[]` การอัปโหลดผ่าน gateway ถูกตรวจด้วย attachment policy ร่วม (`AttachmentPolicyService.assertFiles` ขับด้วย config key `attachment.*` ของ BU — ค่าเริ่มต้น 10 MB ต่อไฟล์ และกลุ่มชนิด `image` + `pdf`, `attachment-policy.ts:12-50`) แทนค่าคงที่ 10 MB / mime type ห้าชนิดที่ controller เคยฝังไว้ |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | timestamp การสร้าง |
| `created_by_id` | `String @db.Uuid` | Yes | id ผู้สร้าง |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | timestamp การอัปเดตล่าสุด |
| `updated_by_id` | `String @db.Uuid` | Yes | id ผู้อัปเดต |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | timestamp soft-delete |
| `deleted_by_id` | `String @db.Uuid` | Yes | id ผู้ soft-delete |

**ข้อจำกัด:** `@id` บน `id` FK `good_received_note_id → tb_good_received_note.id` (`NoAction` on delete/update)
**Indexes:** ไม่ประกาศนอกเหนือจาก primary key

**comment แบบ system ที่เขียนตอนสร้าง (ใหม่ 2026-12)** เมื่อสร้าง GRN จาก wizard From-PO หลังสแกนใบส่งของด้วย AI คำขอสร้างจะแนบ `ocr_scan_file_token` หลังเขียน header แล้ว gateway (`attachOcrScanFile`, `apps/backend-gateway/src/application/good-received-notes/good-received-notes.service.ts`) ตรวจ token (ลงลายเซ็นผูกกับผู้ใช้และ BU เดียวกัน อายุ 24 ชั่วโมง) แล้วเพิ่มแถวในตารางนี้หนึ่งแถว:

```
type        = system
message     = "ใบส่งของที่สแกนด้วย AI / Delivery note scanned by AI"
attachments = [ { fileName, fileToken, fileUrl, contentType, size } ]   -- ใบส่งของที่สแกน
```

จากนั้นไฟล์ถูก tag ด้วย `reference_type = good_received_note` และ id ของ GRN ความล้มเหลวใด ๆ (token ผิดหรือหมดอายุ, หาไฟล์ไม่เจอ, insert comment ไม่สำเร็จ) ถูก log เป็น warning และ GRN ไม่มีไฟล์แนบ แต่การสร้างยังสำเร็จ ดู [ใบรับสินค้า](/th/inventory/good-receive-note) §1.2 และ [02 — กฎทางธุรกิจ](/th/inventory/good-receive-note/02-business-rules) `GRN_VAL_029`

### 3.2 tb_good_received_note_detail_comment

คู่ขนานระดับบรรทัดของ `tb_good_received_note_comment` จับ comment และ system event ที่แนบกับบรรทัด GRN เดียว **แก้ไขในรอบนี้:** โมดูลนี้ไม่มีประตู "การตรวจสอบ" (inspection) หรือฟิลด์ `accepted_qty` แบบเป็นทางการ (ดู [01-data-model.md](/th/inventory/good-receive-note/01-data-model) §1 และ §5) — comment แบบ free-text เป็นกลไกเดียวที่มีสำหรับบันทึก note ความคลาดเคลื่อนในการรับของบนบรรทัด ให้ถือว่า "ใช้ในระหว่างการตรวจสอบเพื่อบันทึก acceptance/rejection" เป็นเพียงการใช้งาน free-text แบบหนึ่ง ไม่ใช่ขั้นตอน workflow ที่มีโครงสร้าง

| Field | Prisma Type | Nullable | คำอธิบาย |
| ----- | ----------- | -------- | ----------- |
| `id` | `String @db.Uuid` | No | Primary key |
| `doc_version` | `Int` | No | ตัวนับ optimistic-lock default `0` (`@default(0)`) เพิ่มขึ้นเมื่อ update โดย tenant client |
| `good_received_note_detail_id` | `String @db.Uuid` | No | FK ไปยัง `tb_good_received_note_detail.id` |
| `type` | `enum_comment_type` | No | `user` หรือ `system` default `user` |
| `user_id` | `String @db.Uuid` | Yes | user id ผู้เขียน (null สำหรับ `system`) |
| `message` | `String` | Yes | เนื้อ comment free-text |
| `attachments` | `Json @db.JsonB` | Yes | array attachment default `[]` |
| `created_at` | `DateTime @db.Timestamptz(6)` | Yes | timestamp การสร้าง |
| `created_by_id` | `String @db.Uuid` | Yes | id ผู้สร้าง |
| `updated_at` | `DateTime @db.Timestamptz(6)` | Yes | timestamp การอัปเดต |
| `updated_by_id` | `String @db.Uuid` | Yes | id ผู้อัปเดต |
| `deleted_at` | `DateTime @db.Timestamptz(6)` | Yes | timestamp soft-delete |
| `deleted_by_id` | `String @db.Uuid` | Yes | id ผู้ soft-delete |

**ข้อจำกัด:** `@id` บน `id` FK `good_received_note_detail_id → tb_good_received_note_detail.id` (`NoAction` on delete/update)
**Indexes:** ไม่ประกาศนอกเหนือจาก primary key

## 4. อ้างอิงข้าม

- ส่วนคู่ขนาน: [01 — โมเดลข้อมูล](/th/inventory/good-receive-note/01-data-model) — ตาราง header และ detail, นิยาม enum, ERD, ตารางความต่างจาก design.
- ส่วนคู่ขนาน: [02 — กฎเชิงธุรกิจ](/th/inventory/good-receive-note/02-business-rules) — กฎ validation ของวงจรชีวิต GRN.
- ต้นทาง: [ภาพรวมโมดูลใบรับสินค้า](/th/inventory/good-receive-note) — หน้า landing ของโมดูล.
