---
title: AI Credits — แบบจำลองข้อมูล (Data Model)
description: tb_bu_ai_credit_license (ใบ top-up AIC) tb_bu_ai_credit_balance (แถวสำหรับ lock) tb_bu_ai_credit_reservation และ tb_bu_ai_credit_ledger แบบ append-only พร้อม tb_subscription.ai_credits_per_month, endpoint และ AI_CREDIT_INSUFFICIENT
published: true
date: 2026-12-02T12:12:54.000Z
tags: book/backstage, ai-credits, data-model
editor: markdown
dateCreated: 2026-12-02T12:12:54.000Z
---

# AI Credits — Data Model

> **At a Glance**
> **ตาราง:** `tb_bu_ai_credit_license` · `tb_bu_ai_credit_balance` · `tb_bu_ai_credit_reservation` · `tb_bu_ai_credit_ledger` (เป็นเจ้าของ) · `tb_subscription.ai_credits_per_month` (คอลัมน์ของ Licenses) &nbsp;·&nbsp; **Migration:** `20261119090000_add_ai_credit` &nbsp;·&nbsp; **Ledger:** append-only มีเครื่องหมาย

> **แหล่งข้อมูลจริง:** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` และ `packages/prisma-shared-schema-backstage/src/ai-credit.ts` (helper คำนวณยอดและการแบ่งกอง)

## 1. ภาพรวม

ยอดคงเหลือไม่ถูกเก็บเป็นตัวเลข แต่คำนวณจาก ledger และ subscription ทุกครั้ง `tb_bu_ai_credit_balance` มีไว้เป็นแถวราย BU สำหรับ lock (`SELECT … FOR UPDATE`) เพื่อให้การจองพร้อมกันของ BU เดียวกันทำทีละรายการ

## 2. เอนทิตี

### 2.1 `tb_bu_ai_credit_license` — ใบ top-up

| ฟิลด์ | คำอธิบาย |
|---|---|
| `id`, `license_number` | `AIC-YYMM-####` unique เฉพาะแถวที่ยังไม่ถูกลบ |
| `business_unit_id` | |
| `credits` | Int, CHECK `credits >= 1` |
| `reference_no`, `note` | ไม่บังคับ |
| `license_intake_id` | ตั้งเมื่อออกโดยการยืนยัน [License Intake](/th/backstage/license-intakes) |
| `doc_version`, audit, `deleted_at` / `deleted_by_id` | void = soft delete (ต้องส่ง `doc_version`) |

### 2.2 `tb_bu_ai_credit_balance`

หนึ่งแถวต่อ BU (`business_unit_id` unique) ใช้เป็นเป้าของ lock เท่านั้น

### 2.3 `tb_bu_ai_credit_reservation`

| ฟิลด์ | คำอธิบาย |
|---|---|
| `business_unit_id`, `idempotency_key` | unique คู่กัน — การ reserve ซ้ำได้ reservation เดิม |
| `feature`, `ref_type`, `ref_id` | เครดิตใช้กับอะไร |
| `credits`, `from_monthly`, `from_topup` | จำนวนที่ขอและการแบ่งกอง |
| `month` | `Char(7)` เดือนกรุงเทพ `YYYY-MM` |
| `status` | `pending`, `committed`, `released` |
| `expires_at`, `release_reason`, `credits_actual` | การหมดอายุของ reservation ที่ถูกทิ้ง และจำนวนหน้าจริงตอน commit |

### 2.4 `tb_bu_ai_credit_ledger` — append-only

| ฟิลด์ | คำอธิบาย |
|---|---|
| `credits` | มีเครื่องหมาย |
| `entry_type` | `debit`, `topup`, `topup_void`, `adjust` |
| `pool` | `monthly`, `topup` |
| `month`, `feature`, `ref_type`, `ref_id` | |
| `reservation_id`, `license_id` | ลิงก์ย้อนกลับ |
| `reason` | บังคับสำหรับ `adjust` |

### 2.5 `tb_subscription.ai_credits_per_month`

`Int?` บน subscription โควตารายเดือนของ BU คือค่าสูงสุดของ subscription ที่ยังไม่ถูกลบ active และอยู่ในช่วงเวลา (ดู [AI Credits](/th/backstage/ai-credits) §3.1)

## 3. Endpoint

| Endpoint | Guard |
|---|---|
| `GET /api-system/business-units/:buId/ai-credit` | Keycloak; ตรวจขอบเขตใน micro-cluster |
| `GET …/ai-credit/ledger` (กรอง `entry_type`, `feature`, `month`) | เหมือนกัน |
| `GET …/ai-credit/licenses` | เหมือนกัน |
| `POST …/ai-credit/licenses` | `subscription.manage` ระดับ backstage ทั้งระบบ |
| `DELETE …/ai-credit/licenses/:id?doc_version=` | `subscription.manage` ระดับ backstage ทั้งระบบ |
| `POST …/ai-credit/adjustments` | `subscription.manage` ระดับ backstage ทั้งระบบ |
| `GET /api-system/backstage/ai-credit/summary` | Keycloak; ตรวจขอบเขตใน micro-cluster |
| `POST /api/internal/ai-credit/expire-reservations` | `InternalJobGuard` (cron `ai_credit_expire`) |

## 4. รหัส error

| รหัส | HTTP | เมื่อไร |
|---|---|---|
| `AI_CREDIT_INSUFFICIENT` | 402 | การ reserve ขอมากกว่า `available` (`params.requested`, `params.available`) |

## 5. แหล่งข้อมูลอ้างอิง

- Prisma: model `tb_bu_ai_credit_*`; migration `20261119090000_add_ai_credit`
- `apps/micro-cluster/src/cluster/ai-credit/ai-credit.service.ts`
- [AI Credits](/th/backstage/ai-credits)
