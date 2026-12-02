---
title: License Intakes — วงจรชีวิต (Lifecycle)
description: intake เปลี่ยนสถานะอย่างไร — สัญญาการ push ของเครื่อง (ฟิลด์ การทำให้เป็นรูปมาตรฐาน idempotency error และ rate limit) transaction ของการยืนยันและลำดับการเขียน และการปฏิเสธ
published: true
date: 2026-12-02T12:08:02.000Z
tags: book/backstage, license-intakes, lifecycle
editor: markdown
dateCreated: 2026-12-02T12:08:02.000Z
---

# License Intakes — Lifecycle

> **At a Glance**
> **การทำงาน:** push (เครื่อง) · ยืนยัน · ปฏิเสธ &nbsp;·&nbsp; **ไม่มีในผลิตภัณฑ์นี้:** แก้ไข ลบ เปิดใหม่ ลด/ยกเลิกสัญญา &nbsp;·&nbsp; **Endpoint:** `POST api-system/license-intakes` · `POST api-system/backstage/license-intakes/:id/{confirm,reject}` &nbsp;·&nbsp; **ผลต่อเอนทิตีอื่น:** สร้างแถวไลเซนส์ และอาจผูก BU กับลูกค้า

## 1. ภาพรวม

```
push ──► pending ──confirm──► confirmed   (ออกไลเซนส์ และผูก BU กับลูกค้าถ้ายังไม่มี)
                 └─reject───► rejected    (เก็บเหตุผล ไม่ออกอะไร)
```

ไม่มีการแก้ไข ลบ หรือเปิดใหม่ การแก้ไขคือใบขายใหม่ที่มี `source_sale_id` ใหม่ การลดและการยกเลิกสัญญาอยู่ที่ license master และอยู่นอกขอบเขต

## 2. Push (เครื่อง)

`POST /api-system/license-intakes` header `x-app-id` (แอปพลิเคชัน `license-master`) และ `x-app-secret` body เข้มงวด: ฟิลด์ที่ไม่รู้จัก หรือฟิลด์ไม่บังคับที่ส่งมาเป็น `null` จะได้ 400

| ฟิลด์ | ชนิด | กฎ |
|---|---|---|
| `source_sale_id` | string | บังคับ 1–128 ตัว `^[A-Za-z0-9._:\-/]+$` เป็นคีย์ idempotency |
| `ar_number` | string | บังคับ 1–30 ตัวหลังตัดช่องว่าง |
| `customer_hint` | object | ไม่บังคับ `company_name`, `hotel_name`, `account_name` (≤ 255 ตัวต่อฟิลด์) ใช้แสดงผลเท่านั้น |
| `seats` | int | ไม่บังคับ 0–100000 |
| `module_group_codes` | string[] | ไม่บังคับ ≤ 50 รายการ ต้องเป็นกลุ่มที่ยังใช้งานได้ของ kind `standard` |
| `interface_group_codes` | string[] | ไม่บังคับ ≤ 50 รายการ ต้องเป็นกลุ่มที่ยังใช้งานได้ของ kind `interface` |
| `start_date`, `end_date` | `YYYY-MM-DD` | บังคับ ต้องเป็นวันที่มีจริง `end_date` นับรวมวันสุดท้ายและต้องไม่ก่อน `start_date` |
| `note` | string | ไม่บังคับ ≤ 2000 ตัว |
| `storage_db_gb`, `storage_file_gb` | int | ไม่บังคับ 1–1000000 GB เต็ม เก็บเป็น byte |
| `ai_credits_per_month` | int | ไม่บังคับ 0–1000000 ถ้า > 0 ต้องมี module code อย่างน้อยหนึ่งตัว |
| `ai_credit_topup` | int | ไม่บังคับ 1–1000000 |

ต้องขายอะไรสักอย่าง: `seats ≥ 1`, group code, ตัวเลข storage หรือ AI credit top-up (ไม่เช่นนั้นได้ `LICENSE_INTAKE_NOTHING_SOLD`) AR ที่ไม่รู้จักถูกเก็บโดย `customer_id = null` และ response บอก `ar_found: false`

**การทำให้เป็นรูปมาตรฐาน** ก่อน hash: ตัดช่องว่าง AR เป็นตัวพิมพ์ใหญ่ group code ตัดช่องว่าง ตัดตัวซ้ำ และเรียงลำดับ ฟิลด์ hint และ note ที่ว่างถูกทิ้ง วันที่เก็บเป็น `00:00:00Z`

**Idempotency** ด้วย `source_sale_id` และ `payload_hash` (sha256 ของ payload ที่เป็นรูปมาตรฐานแล้ว):

| กรณี | ผลลัพธ์ |
|---|---|
| `source_sale_id` ใหม่ | 201, `created: true`, `status: pending` |
| id เดิม payload เดิม (หลังทำเป็นรูปมาตรฐาน) | 200 คืน intake เดิมไม่ว่าสถานะใด, `created: false` |
| id เดิม payload ต่าง | 409 `LICENSE_INTAKE_SALE_ID_CONFLICT` |

ฟิลด์ `status` ใน body เป็น 200 แม้ HTTP จะเป็น 201 ผู้เรียกควรแยกกรณีด้วย HTTP status หรือ `data.created` Rate limit: 60 request ต่อนาทีต่อ IP ต้นทาง 4xx ไม่บันทึกอะไรเลย

> สัญญาภายนอก `../carmen-turborepo-backend/docs/external-api/license-intake.md` เขียนก่อนมีฟิลด์ storage และ AI credit DTO ด้านบน (`license-intake.dto.ts`) คือแหล่งที่ถูกต้อง

## 3. ยืนยัน (Confirm)

`POST …/license-intakes/:id/confirm` `{ business_unit_id, doc_version, overlap_warning_shown }` ต้องมี `subscription.approve` (ระดับ backstage ทั้งระบบ) ทำใน transaction เดียว:

1. โหลด intake ต้องเป็น `pending` (`LICENSE_INTAKE_NOT_PENDING`) โหลด BU (`LICENSE_INTAKE_BU_NOT_FOUND`)
2. ค้นลูกค้าที่ยังไม่ถูกลบด้วย AR (ไม่พบได้ `LICENSE_INTAKE_CUSTOMER_MISSING`) ผูก BU กับลูกค้าถ้ายังไม่ได้ผูก ปฏิเสธถ้าผูกกับรายอื่น (`LICENSE_INTAKE_BU_CUSTOMER_MISMATCH`)
3. ตรวจซ้ำว่า group code ทุกตัวยังมีอยู่ ใช้งานได้ และเป็น kind ที่ถูกต้อง (`LICENSE_INTAKE_GROUP_UNAVAILABLE`)
4. คำนวณภาพรวมการทับซ้อน**ก่อน**เขียน แถวใหม่จึงไม่ติดธงตัวเอง
5. เขียนตามลำดับนี้:

| ขั้น | เขียนเมื่อ | แถว |
|---|---|---|
| Subscription | มี module code | `tb_subscription` สำหรับ cluster ของ BU + BU พร้อมกลุ่มเหล่านั้น ตั้ง `ai_credits_per_month` บน subscription นี้เมื่อ > 0 |
| Seat licence | `seats ≥ 1` | `tb_business_unit_license` |
| Interface licence | มี interface code | หนึ่ง `tb_business_unit_interface_license` ต่อ code ต้องมีสัญญาหลักครอบวันเริ่ม: subscription ที่เพิ่งสร้าง หรือ subscription ที่ active ของ BU (`LICENSE_INTAKE_NO_MAIN_CONTRACT`) |
| Storage licence | มีตัวเลข storage | `tb_business_unit_storage_license` แทนที่ใบที่มีผลอยู่ของ BU |
| AI credit top-up | มี `ai_credit_topup` | `tb_bu_ai_credit_license` (AIC) พร้อมแถว ledger `topup` |

6. เปลี่ยน intake เป็น `confirmed` ด้วย update แบบมีเงื่อนไข (`status = 'pending'` และ `doc_version` ตรงกัน) ถ้า update ได้ศูนย์แถว ทุกอย่างจะ rollback และได้ `LICENSE_INTAKE_NOT_PENDING`

ทุกแถวที่สร้างมี `license_intake_id` การชนของเลขไลเซนส์ (P2002) ทำให้รัน transaction ทั้งหมดใหม่ ความล้มเหลวอื่นไม่ลองซ้ำ

## 4. ปฏิเสธ (Reject)

`POST …/license-intakes/:id/reject` `{ reason (1–500 ตัว ตัดช่องว่าง), doc_version }` ต้องมี `subscription.approve` (ระดับ backstage ทั้งระบบ) update แบบมีเงื่อนไขเป็น `rejected` พร้อม `rejected_by_id`, `rejected_at`, `reject_reason` ไม่เขียนอย่างอื่น

## 5. ผลต่อเอนทิตีอื่น

| ผล | โมดูลเจ้าของ |
|---|---|
| subscription, seat, interface licence ใหม่ | [Licenses](/th/backstage/licenses) |
| ใบ storage แทนที่ใบที่มีผล และคำนวณโควตาใหม่ | [Storage Usage](/th/backstage/storage-usage) |
| AIC top-up และโควตารายเดือน | [AI Credits](/th/backstage/ai-credits) |
| ตั้ง `tb_business_unit.customer_id` เมื่อยังเป็น null | [Customers](/th/backstage/customers) |

## 6. แหล่งข้อมูลอ้างอิง

- `../carmen-turborepo-backend/apps/backend-gateway/src/common/dto/license-intake/license-intake.dto.ts` (push), `src/license-intakes/license-intake-staff.dto.ts` (ยืนยัน ปฏิเสธ)
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/license-intake/{license-intake.service,license-intake.normalize,license-intake-decision.service,license-intake-overlap}.ts`
- `../carmen-turborepo-backend/docs/external-api/license-intake.md`
- `../carmen-turborepo-backend/packages/error-catalog/reference/error-codes.md` (`8150001`–`8150013`)
- [License Intakes](/th/backstage/license-intakes), [Data Model](/th/backstage/license-intakes/data-model)
