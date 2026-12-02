---
title: เครดิต AI (AI Credits)
description: เครดิต AI ราย BU — โควตารายเดือนที่อยู่บน subscription บวกใบ top-up (AIC) ที่ไม่หมดอายุ ใช้โดยฟีเจอร์ OCR ซ่อนไว้โดยค่าเริ่มต้นหลัง flag license_ai_credit และไม่มีแถวเมนูของตัวเอง
published: true
date: 2026-12-02T12:12:54.000Z
tags: book/backstage, ai-credits
editor: markdown
dateCreated: 2026-12-02T12:12:54.000Z
---

# AI Credits (เครดิต AI)

> **ซ่อนไว้โดยค่าเริ่มต้น** ทุกส่วนของ AI credit ใน Backstage อยู่ภายใต้ feature flag **`license_ai_credit`** ซึ่งค่าเริ่มต้นเป็น **`hide`** (เจ้าของตัดสินเมื่อ 2026-11-19: ซ่อนไว้จนกว่าจะมีฟีเจอร์ OCR ที่ใช้เครดิตจริง) เมื่อ flag อยู่ที่ค่าเริ่มต้นจะไม่เห็นหน้าจอใดด้านล่างเลย ให้เปลี่ยนเป็น `active` ที่ [Feature Flags](/th/backstage/feature-flags) ในสภาพแวดล้อมทดสอบก่อนทดสอบ endpoint และตารางฝั่ง backend มีอยู่เสมอไม่ว่า flag จะเป็นอะไร

**AI credit** คือสิทธิ์การใช้ราย business unit ที่ฟีเจอร์ AI แบบเสียเงิน (OCR) ใช้ไป หนึ่งหน้าเท่ากับหนึ่งเครดิต เครดิตของ BU มาจากสองกอง: **โควตารายเดือน** ที่ตั้งไว้บน subscription ซึ่งรีเซ็ตทุกเดือนตามปฏิทินและไม่ยกยอด และ **ใบ top-up** (`AIC-YYMM-####`) ที่ไม่หมดอายุ

> **At a Glance**
> **Flag:** `license_ai_credit` (ค่าเริ่มต้น `hide`) &nbsp;·&nbsp; **Nav:** ไม่มี — แสดงอยู่ในโมดูลอื่น &nbsp;·&nbsp; **คีย์:** การอ่านตรวจขอบเขตใน micro-cluster; การออก void และปรับยอดต้องมี `subscription.manage` ระดับ backstage ทั้งระบบ &nbsp;·&nbsp; **API:** `api-system/business-units/:buId/ai-credit` · `GET api-system/backstage/ai-credit/summary` &nbsp;·&nbsp; **ตาราง:** `tb_bu_ai_credit_license`, `_balance`, `_reservation`, `_ledger`

## 1. ภาพรวม

ไม่มีหน้าหรือแถวเมนู AI Credits โมดูลนี้ปรากฏเป็นห้าจุด ทั้งหมดถูกซ่อนเมื่อ flag ไม่ใช่ `active`:

| จุด | อยู่ที่ | ทำอะไร |
|---|---|---|
| แท็บ **AI credit** | [Licenses](/th/backstage/licenses) `?tab=ai-credit` (`AiCreditSummaryTable`) | ตารางทั้ง fleet: BU, cluster, ใช้รายเดือน / โควตา, top-up ที่เหลือ, ยอดใช้ได้, badge Low; CSV |
| การ์ด **AI credit** | หน้าแก้ไข [Business Units](/th/backstage/business-units) → แท็บ Licenses (`BusinessUnitAiCreditCard`) | ยอดคงเหลือ ใบ AIC (ออก void) dialog ปรับยอด ledger กรองตามชนิด ฟีเจอร์ และเดือน CSV |
| การ์ด **AI credit alerts** | [Backstage Config](/th/backstage/backstage-config) (`AiCreditConfigCard`) | `ai_credit.low_threshold` (ค่าเริ่มต้น 100) |
| ฟิลด์ **AI credits / month** | ฟอร์ม subscription ([Licenses](/th/backstage/licenses)) | ตั้ง `tb_subscription.ai_credits_per_month` |
| แถว AI credit | หน้ารายละเอียด [License Intakes](/th/backstage/license-intakes) | `ai_credits_per_month` และ `ai_credit_topup` ของใบขาย |

## 2. บริบททางธุรกิจ

ฟีเจอร์ OCR ใน Carmen Blue (`ocr_grn_po_match`, `ocr_ap_invoice`, `ocr_payment_reconcile`) มีต้นทุนต่อหน้า เครดิตทำให้การขายกำหนดได้ว่าแต่ละ BU ใช้ได้เท่าไร: สิทธิ์รายเดือนที่มากับ subscription บวก top-up ครั้งเดียวสำหรับเดือนที่ใช้มาก spec การออกแบบ: `../carmen-backstage/docs/superpowers/specs/2026-11-19-ai-credit-license-design.md`

## 3. แนวคิดสำคัญ

### 3.1 ยอดคงเหลือ

```
monthly_quota     = MAX(ai_credits_per_month) ของ subscription ของ BU
                    ที่ไม่ถูกลบ status active
                    start_date <= now และ end_date > now      (ไม่มี → 0)
month             = เดือนปฏิทิน Asia/Bangkok "YYYY-MM"
monthly_used      = debit ของกองรายเดือนในเดือนนี้ + ส่วนรายเดือนของ reservation ที่ค้าง
monthly_remaining = max(0, monthly_quota - monthly_used)
topup_remaining   = ผลรวมแถว ledger ของกอง top-up ทั้งหมด (topup, topup_void, adjust, debit)
                    - ส่วน top-up ของ reservation ที่ค้าง                     (ติดลบได้)
available         = monthly_remaining + max(0, topup_remaining)
low               = BU มีสิทธิ์ (quota > 0 หรือเคยมี top-up) และ available < low_threshold
```

### 3.2 การใช้และการคืน

ฟีเจอร์จะ **reserve** เครดิตก่อนทำงาน (idempotent ต่อ BU ด้วย `idempotency_key`) แล้ว **commit** ตามจำนวนหน้าที่ใช้จริง หรือ **release** การจอง การใช้ตัดจากเครดิตรายเดือนก่อนแล้วจึง top-up การคืนเข้า top-up ก่อน reservation ที่ค้างจะหมดอายุผ่าน cron job `ai_credit_expire` (`*/5 * * * *`) การ reserve, commit และ release เป็น RPC ภายใน ไม่ใช่ REST เครดิตไม่พอจะได้ `402 AI_CREDIT_INSUFFICIENT`

### 3.3 ใบ top-up และการปรับยอด

ใบ top-up มี `credits ≥ 1` ไม่หมดอายุ และบวกเข้ากอง top-up แก้จำนวนเครดิตไม่ได้ — ให้ void แล้วออกใบใหม่ การ void ดึงเครดิตของใบออกแม้จะถูกใช้ไปแล้ว `topup_remaining` จึงติดลบได้ **การปรับยอด** เพิ่มหรือลดเครดิตเฉพาะกอง top-up และต้องระบุเหตุผล

## 4. สิทธิ์

| การทำงาน | กฎ |
|---|---|
| อ่านยอด ledger ใบ และสรุปทั้ง fleet | ไม่มีคีย์สิทธิ์ที่ gateway; micro-cluster จำกัดขอบเขต — backstage admin เห็นทุก BU, cluster admin เห็น BU ใน cluster ของตน |
| ออก top-up, void, ปรับยอด | `subscription.manage` ระดับ backstage ทั้งระบบ (`BackstageWidePermissionGuard`) |
| เกณฑ์ low | สิทธิ์แก้ไข Backstage Config |

## 5. Edge Cases

| กรณี | พฤติกรรม |
|---|---|
| flag อยู่ที่ค่าเริ่มต้น `hide` | ไม่มี UI ของ AI credit ที่ใดเลย intake และ subscription ยังเก็บและออก AI credit ตามปกติ |
| **วันสุดท้ายของ subscription** (พฤติกรรมที่สังเกตได้) | query โควตาใช้ `end_date > now` แต่ subscription เก็บ `end_date` ที่ 00:00Z และนับรวมวันสุดท้าย (ยัง active จนถึง `end_date + 1 วัน`) ในวันสุดท้าย subscription ยังแสดง active แต่โควตา AI รายเดือนของ BU อ่านได้ 0 |
| มี subscription ที่ active หลายตัว | โควตาเป็น**ค่าสูงสุด**ของ `ai_credits_per_month` ไม่ใช่ผลรวม |
| ขึ้นเดือนใหม่ | เครดิตรายเดือนที่ไม่ได้ใช้หายไปตอนเที่ยงคืนวันที่ 1 ตามเวลากรุงเทพ |
| void หลังจากใช้ไปแล้ว | `topup_remaining` ติดลบ และ `available` ปัดเป็น 0 |
| ยอดเท่ากับเกณฑ์พอดี | โค้ดติดธง low เฉพาะเมื่อ `available < low_threshold` แต่ข้อความในการ์ด config บอกว่า "falls to or below" |

ไม่มี e2e spec ที่ครอบคลุม AI credit

## 6. โมดูลที่เกี่ยวข้อง

- [Licenses](/th/backstage/licenses) — แท็บ AI credit และฟิลด์ใน subscription
- [Business Units](/th/backstage/business-units) — การ์ด AI credit ราย BU
- [Backstage Config](/th/backstage/backstage-config) — `ai_credit.low_threshold`
- [Feature Flags](/th/backstage/feature-flags) — `license_ai_credit`
- [License Intakes](/th/backstage/license-intakes) — ใบขายที่มีโควตารายเดือนและ top-up
- [Cronjobs](/th/backstage/cronjobs) — `ai_credit_expire`

## 7. แหล่งข้อมูลอ้างอิง

- `../carmen-backstage/src/pages/licenses/AiCreditSummaryTable.tsx`, `src/pages/businessUnitEdit/BusinessUnitAiCreditCard.tsx`, `src/pages/backstageConfig/AiCreditConfigCard.tsx`
- `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/backstage_ai-credits/backstage_ai-credits.controller.ts`, `src/ai-credit/ai-credit-internal.controller.ts`
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/ai-credit/ai-credit.service.ts`, `packages/prisma-shared-schema-backstage/src/ai-credit.ts`
- ตรวจซ้ำกับ `carmen-backstage` `d0ee59d1` และ `carmen-turborepo-backend` `0439c1646` (2026-12-02)

## 8. หน้าในโมดูลนี้

- [Data Model](/th/backstage/ai-credits/data-model) — ตารางทั้งสี่ enum endpoint และรหัส error
