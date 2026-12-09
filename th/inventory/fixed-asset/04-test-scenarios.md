---
title: สินทรัพย์ถาวร (Fixed Asset) — Test Scenarios
description: กรณีทดสอบและ edge-case matrix ของ Asset Category, Asset Register และ Depreciation Run แยกตาม persona พร้อมการจับคู่ unit test และ E2E (ยังไม่มี E2E)
published: true
date: 2026-12-09T12:00:00.000Z
tags: fixed-asset, test-scenarios, inventory, carmen-software
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# สินทรัพย์ถาวร (Fixed Asset) — Test Scenarios

> **At a Glance**
> **รหัสสถานการณ์:** `FA-TC-nnn` &nbsp;·&nbsp; **กฎที่อ้างอิง:** `FA_VAL_*`, `FA_CALC` (§ 3 ของ Business Rules), `FA_AUTH_*`, `FA_XMOD_*` จาก [02 — Business Rules](/th/inventory/fixed-asset/02-business-rules) &nbsp;·&nbsp; **ที่รันได้จริงตอนนี้:** unit spec เท่านั้น (`asset-category.logic.spec.ts`, `asset-register.logic.spec.ts`, `asset-depreciation.logic.spec.ts`, `asset-register-model.test.ts`, `asset-depreciation-model.test.ts`); **ไม่มี Playwright spec** &nbsp;·&nbsp; **นอกขอบเขต:** Asset Disposal (ยังไม่ได้ทำ)

## 1. ภาพรวม

ข้อมูลที่ต้องเตรียม: BU ที่มีงวด GL และงวดโมดูล Asset เปิดตรงวันที่ที่ใช้; แถวผังบัญชีที่ COA category ถูกต้อง (บัญชี `asset` สำหรับราคาทุน, บัญชี `asset` สำหรับค่าเสื่อมสะสม, บัญชี `expense` สำหรับค่าเสื่อมราคา และบัญชี clearing หนึ่งบัญชี); ตั้ง `gl_setting.asset_clearing_account_id` แล้ว; อย่างน้อยหนึ่งหมวดต่อวิธี (เส้นตรง, ยอดลดลง, ที่ดิน) ตัวอย่างใช้สกุลบาทเป็นสกุลฐาน ลบ record ทดสอบผ่าน API ทุกครั้งหลังรัน

เคล็ดลับ: สร้างบัญชีสามตัวและหมวดครั้งเดียว แล้วเปลี่ยนเฉพาะข้อมูล register

## 2. Persona ที่ครอบคลุม

- **Fixed-Asset Accountant**: หมวด, register, preview
- **Approver**: ขั้น workflow ของ register
- **Finance Manager**: post และ void run, void register ที่ post แล้ว, ปิดงวด Asset
- **Sysadmin**: ตั้งค่า GL, การออกเลข, workflow, allowlist

## 3. สถานการณ์ตาม Persona

### 3.1 Fixed-Asset Accountant

#### Happy Path

| # | สถานการณ์ | เงื่อนไขก่อน | ขั้นตอน | ผลที่คาดหวัง |
|---|---|---|---|---|
| FA-TC-001 | สร้างหมวดแบบเส้นตรง | มีบัญชีแล้ว | Add หมวด `FFE`, Straight-line, 60 เดือน, ซาก 10%, บัญชีสามช่อง | บันทึกได้; code แสดงเป็นตัวพิมพ์ใหญ่; แถวใน list แสดง "5 yrs" |
| FA-TC-002 | สร้างหมวดที่ดิน | — | Method "No depreciation (land)" | อายุ ซาก และบัญชีค่าเสื่อมสองช่องถูกซ่อน เก็บเป็น null / 0; บันทึกได้ด้วยบัญชีสินทรัพย์อย่างเดียว |
| FA-TC-003 | register 3 ชิ้น ไม่มี workflow | ไม่มี workflow `asset_register` ที่ active; ตั้ง clearing account แล้ว | New acquisition, qty 3, ราคาต่อชิ้น ฿40,000, Submit | สถานะ `posted`; JV `Dr asset ฿120,000.00 / Cr clearing ฿120,000.00`; ชิ้น `<code> - 0001..0003` ราคาทุน ฿40,000.00 สถานะ Active |
| FA-TC-004 | register สกุลต่างประเทศ | BU ฐานเป็น THB; มีเรทของวันนั้น | USD 1,000 × 2, เรท 35.50, ซากหมวด 10% | `base_unit_cost 35,500.00`, `base_total_amount 71,000.00`, ซาก ฿3,550.00 ต่อชิ้น; JV มียอดทั้งสกุลเอกสารและสกุลฐาน |
| FA-TC-005 | register แบบ opening | หมวด 60 เดือน | เลือก *Opening balance* ทุน ฿60,000 ค่าเสื่อมสะสม ฿24,000 as-of 2026-06-30 เริ่ม 2024-07-01 แล้ว Submit | post โดย **ไม่มี journal**; ชิ้นมี `accum_dep 24,000.00` NBV ฿36,000.00 |
| FA-TC-006 | ชิ้น opening ที่หมดค่าเสื่อมแล้ว | ซาก 0 | ค่าเสื่อมสะสมยกมา = ราคาทุน | ชิ้นถูกสร้างเป็น `fully_depreciated`; ไม่ปรากฏใน preview ของทุก run |
| FA-TC-007 | ออกเลขแบบ manual | `asset.register-number-format = manual` | พิมพ์ code `FA-001`, qty 2, Submit | ชิ้น `FA-001 - 0001`, `FA-001 - 0002` |
| FA-TC-008 | ออกเลข auto ที่มี token หมวด | รูปแบบ `FA{ASSET-CATEGORY}{yyMM}{4}` | Submit สอง register คนละหมวด | แต่ละหมวดนับชุดเลขของตัวเอง |

#### สิทธิ์

| # | สถานการณ์ | พฤติกรรมที่คาดหวัง |
|---|---|---|
| FA-TC-010 | ผู้ใช้ไม่มี `accounting.config.asset` สร้าง เปิด Add ใน Asset Categories | dialog อ่านอย่างเดียว / save ถูกปฏิเสธ; `POST` คืน 403 |
| FA-TC-011 | ผู้ใช้ไม่มี `accounting.asset:view` เรียก `POST …/submit` | ถูก `PermissionGuard` ปฏิเสธ |
| FA-TC-012 | `api_name` ของ gateway ไม่อยู่ใน allowlist | frontend เรียกไม่สำเร็จจนกว่าจะเพิ่ม (`FA_AUTH_002`) |
| FA-TC-013 | ผู้ใช้ไม่มี `accounting.asset:void` | ปุ่ม Void ซ่อน; `POST …/void` ถูกปฏิเสธ |

#### Validation / Error

| # | สถานการณ์ | ตัวกระตุ้น | ข้อผิดพลาดที่คาดหวัง |
|---|---|---|---|
| FA-TC-020 | code หมวดซ้ำ | สร้าง `ffe` ทั้งที่ `FFE` ยังอยู่ | 409 `ASSET_CATEGORY_DUPLICATE_CODE` |
| FA-TC-021 | หมวดที่คิดค่าเสื่อมแต่ไม่มีบัญชี | วิธีเส้นตรง ไม่มีบัญชีค่าเสื่อมสะสม | 400 `ASSET_CATEGORY_DEPRECIATION_SETUP_REQUIRED` |
| FA-TC-022 | ใช้บัญชีค่าใช้จ่ายในช่องราคาทุน | `asset_account_id` เป็นแถว COA ชนิด `expense` | 400 `ASSET_CATEGORY_ACCOUNT_CATEGORY_MISMATCH` |
| FA-TC-023 | เลือกบัญชีหัวข้อ | บัญชีชนิด `header` | 400 `GL_ACCOUNT_NOT_POSTABLE` |
| FA-TC-024 | ลบหมวดที่ใช้อยู่ | มี register ที่ยังไม่ลบใช้หมวดนี้ | 409 `ASSET_CATEGORY_IN_USE` |
| FA-TC-025 | หมวดไม่ active | register ที่ใช้หมวด `is_active = false` | 422 `ASSET_REGISTER_CATEGORY_INACTIVE` |
| FA-TC-026 | Quantity 0 / 10,000 / 1.5 | บันทึก | 422 "quantity must be a whole number from 1 to 9999" |
| FA-TC-027 | ราคาต่อชิ้น 0 | บันทึก | 422 `ASSET_REGISTER_INVALID` |
| FA-TC-028 | ซากมากกว่าราคาต่อชิ้น | ซาก > base unit cost | 422 |
| FA-TC-029 | register แบบ normal วันเริ่มคิดก่อนวันที่ register | บันทึก | 422 "depreciation_start_date must not be before doc_date" |
| FA-TC-030 | register แบบ normal ที่มีฟิลด์ opening | ส่ง `opening_accum_dep` > 0 | 422 |
| FA-TC-031 | register แบบ opening ไม่มีวัน as-of | บันทึก | 422 "opening_as_of_date is required" |
| FA-TC-032 | ค่าเสื่อมสะสมยกมามากกว่า cost − salvage | บันทึก | 422 |
| FA-TC-033 | ที่ดินที่มีค่าเสื่อมสะสมยกมา | วิธี `none`, ค่าเสื่อมสะสม > 0 | 422 "opening_accum_dep must be 0 when depreciation_method is none" |
| FA-TC-034 | opening วันเริ่มหลังวัน as-of | ค่าเสื่อมสะสม > 0, เริ่ม 2026-08-01, as-of 2026-06-30 | 422 "…must not be after opening_as_of_date…" |
| FA-TC-035 | ส่ง code ในโหมด auto | ส่ง `code` | 422 "code is issued automatically" |
| FA-TC-036 | โหมด manual ใช้ `DRAFT-001` หรือยาว 31 ตัว | บันทึก | 422 `ASSET_REGISTER_CODE_INVALID` |
| FA-TC-037 | code manual ซ้ำ รวมของร่างที่ลบแล้ว | บันทึก | 409 `ASSET_REGISTER_DUPLICATE_CODE` |
| FA-TC-038 | Submit โหมด manual โดยไม่มี code | Submit | 422 `ASSET_REGISTER_CODE_REQUIRED` |
| FA-TC-039 | งวดปิด | วันที่ register อยู่ในงวด GL ที่ปิด / งวด Asset ที่ปิด | Submit ถูกปฏิเสธ: `GL_PERIOD_NOT_OPEN` / `ASSET_PERIOD_NOT_OPEN`; แสดง banner |
| FA-TC-040 | ไม่ได้ตั้ง clearing account | post ขั้นสุดท้ายของ register แบบ normal | 422 `GL_SETTING_ACCOUNT_MISSING` (`gl_setting.asset_clearing_account_id`); ไม่สร้างอะไร |
| FA-TC-041 | แก้หลัง submit | PUT บน `in_review` หรือ `posted` | 409 `ASSET_REGISTER_IMMUTABLE` |
| FA-TC-042 | `doc_version` เก่า | PUT / submit ด้วย version เก่า | 409 `ASSET_REGISTER_IMMUTABLE` |
| FA-TC-043 | ลบร่างที่ถูกส่งกลับ | ลบหลัง submit และถูกส่งกลับ | 422 `ASSET_REGISTER_SUBMITTED_VOID_ONLY` |
| FA-TC-044 | void โดยไม่มีเหตุผล | เหตุผลว่าง | 422 `ASSET_REGISTER_VOID_REASON_REQUIRED` |

#### Edge Cases

| # | สถานการณ์ | เงื่อนไข | ผลที่คาดหวัง |
|---|---|---|---|
| FA-TC-050 | เปลี่ยนหมวดของร่าง | เปลี่ยนหมวดหลังกรอกอายุแล้ว | อายุและวิธีเปลี่ยนตามหมวดใหม่ (ถ้าไม่ได้ส่ง); ซากเริ่มต้นคิดใหม่ ซากที่พิมพ์เองคงไว้ |
| FA-TC-051 | สลับ Opening → New acquisition | update ร่าง | ฟิลด์ opening ถูกล้าง |
| FA-TC-052 | ราคาต่อชิ้นมีเศษสตางค์ | qty 3, ราคา ฿33.335 สกุลฐาน | `base_unit_cost = 33.34` (half-up), `base_total_amount = 100.02` (ไม่ใช่ 100.01); สามชิ้นรวมเท่ายอดเดบิตฐานของ JV |
| FA-TC-053 | code ของร่างที่ลบ | ลบร่าง แล้วสร้างใหม่ด้วย code manual เดิม | 409 ซ้ำ |
| FA-TC-054 | ลบหมวดแล้วสร้างใหม่ | soft-delete `FFE` แล้วสร้าง `FFE` | ทำได้ (partial unique index) |
| FA-TC-055 | ไม่มี department | รูปแบบ running code มี `{DEPARTMENT}` แต่ register ไม่มี | Submit ถูกปฏิเสธ: "needs a department" |

### 3.2 Approver

#### Happy Path

| # | สถานการณ์ | เงื่อนไขก่อน | ขั้นตอน | ผลที่คาดหวัง |
|---|---|---|---|---|
| FA-TC-060 | อนุมัติสองขั้น | workflow ที่ active มีขั้น create + approve | Accountant submit; Approver approve | `in_review` หลัง submit; `posted` หลัง approve; JV และชิ้นถูกสร้างตอนอนุมัติขั้นสุดท้าย |
| FA-TC-061 | ส่งกลับแล้วส่งใหม่ | `in_review` | Approver ส่งกลับพร้อมหมายเหตุ; Accountant แก้แล้วส่งใหม่ | `draft` แล้วกลับ `in_review`; code ไม่เปลี่ยน |
| FA-TC-062 | Reject | `in_review` | Reject พร้อมเหตุผล | `void`; ไม่มี JV; ไม่มีชิ้น |

#### สิทธิ์

| # | สถานการณ์ | พฤติกรรมที่คาดหวัง |
|---|---|---|
| FA-TC-065 | ผู้สร้างอนุมัติ register ตัวเอง สวิตช์ปิด | Approve ถูกปฏิเสธ; UI แสดง hint ที่ระบุ `asset.register.allow-creator-approve` |
| FA-TC-066 | เหมือนกัน แต่สวิตช์เปิด | Approve ได้ |
| FA-TC-067 | ผู้ใช้ไม่ได้ถูกมอบหมายที่ขั้นปัจจุบัน | `allowed_actions` ว่าง; ไม่แสดง Approve / ส่งกลับ / Reject |

#### Validation / Error

| # | สถานการณ์ | ตัวกระตุ้น | ข้อผิดพลาดที่คาดหวัง |
|---|---|---|---|
| FA-TC-070 | Reject โดยไม่มีเหตุผล | เหตุผลว่าง | 422 `ASSET_REGISTER_REJECT_REASON_REQUIRED` |
| FA-TC-071 | Approve register ที่ไม่ได้เป็น `in_review` แล้ว | action พร้อมกัน | 409 `ASSET_REGISTER_IMMUTABLE` |
| FA-TC-072 | ส่งกลับทั้งที่ไม่มีขั้นก่อนหน้า | ขั้นแรก | UI: "There is no earlier stage to send back to" |

#### Edge Cases

| # | สถานการณ์ | เงื่อนไข | ผลที่คาดหวัง |
|---|---|---|---|
| FA-TC-075 | งวดปิดระหว่าง submit กับอนุมัติขั้นสุดท้าย | ปิดงวด Asset ขณะ `in_review` | อนุมัติขั้นสุดท้ายล้มด้วย `ASSET_PERIOD_NOT_OPEN`; register ยังเป็น `in_review` |
| FA-TC-076 | ลบ clearing account ออกระหว่าง submit กับอนุมัติ | | อนุมัติขั้นสุดท้ายล้มด้วย `GL_SETTING_ACCOUNT_MISSING` |
| FA-TC-077 | routing ตาม department | กฎ "department = X" | ไม่มีวันตรง — เอกสาร routing ส่ง `department = null` (ข้อจำกัดที่ทราบ) |
| FA-TC-078 | routing ตาม Acquisition cost ≥ ฿100,000 | register ฐาน ฿120,000 | ตรง; ฿99,999.99 ไม่ตรง |

### 3.3 Finance Manager

#### Happy Path

| # | สถานการณ์ | เงื่อนไขก่อน | ขั้นตอน | ผลที่คาดหวัง |
|---|---|---|---|---|
| FA-TC-080 | run แรก เส้นตรง | ชิ้นที่ post แล้ว ฿120,000 ซาก ฿12,000 อายุ 60 เริ่ม ม.ค. 2027 | Preview ม.ค. 2027 แล้ว Post | บรรทัด ฿1,800.00; JV `Dr expense ฿1,800.00 / Cr accum dep ฿1,800.00` ลงวันที่ 2027-01-31; ชิ้น `accum_dep 1,800.00`, `last_depreciated_period_id` = ม.ค. |
| FA-TC-081 | JV จัดกลุ่มตามหมวด | ชิ้นในสองหมวด | Post | `Dr/Cr` หนึ่งคู่ต่อหมวด เรียงตามรหัสหมวด |
| FA-TC-082 | คิดย้อน | ชิ้นเริ่ม ม.ค. 2027 ฿36,000 อายุ 36 ซาก 0; ยังไม่มี run ก่อนหน้า | Post มี.ค. 2027 | บรรทัด ฿3,000.00 ป้าย "3 months" |
| FA-TC-083 | ชิ้น opening | ดู FA-TC-005 | Post ก.ค. 2026 | คิด ฿1,000.00 (เดือนหลัง as-of); มิ.ย. 2026 ไม่คิด |
| FA-TC-084 | เดือนสุดท้ายรับยอดเศษ | ฿100,000 อายุ 36 ซาก 0 | run เดือนที่ 36 | ยอดเดือนที่ 36 ฿2,777.70; รวม ฿100,000.00; สถานะ `fully_depreciated` |
| FA-TC-085 | ยอดลดลง | ฿120,000 ซาก ฿12,000 อายุ 60 | run เดือน 1, 2 | ฿4,000.00 แล้ว ฿3,866.67; เปลี่ยนเป็นเส้นตรงตั้งแต่เดือน 44 |
| FA-TC-086 | Void run ล่าสุด | run ที่ post แล้ว งวดเปิด | Void พร้อมเหตุผล | JV กลับรายการลงวันที่ของ run; ยอด สถานะ และ `last_depreciated_period_id` ของชิ้นถูกคืน; รันงวดนั้นใหม่ได้ |
| FA-TC-087 | Void register ที่ post แล้ว | ยังไม่คิดค่าเสื่อม | Void พร้อมเหตุผล | JV กลับรายการลงวันที่วันนี้; ชิ้นถูก soft-delete; สถานะ `void` |
| FA-TC-088 | Void register แบบ opening | post แล้ว | Void | ไม่มี JV ให้กลับ; ชิ้นถูกปลด; `void_gl_jv_id` เป็น null |

#### สิทธิ์

| # | สถานการณ์ | พฤติกรรมที่คาดหวัง |
|---|---|---|
| FA-TC-090 | ผู้ใช้ไม่มี `accounting.asset:post` | "New Run" ปิดใช้งาน; `POST …/asset-depreciation` ถูกปฏิเสธ |
| FA-TC-091 | ผู้ใช้ไม่มี `accounting.asset:void` | void run หรือ register ที่ post แล้วไม่ได้ |
| FA-TC-092 | ผู้ใช้มีแค่ `accounting.asset:view` | ดู list และ preview ได้ post ไม่ได้ |

#### Validation / Error

| # | สถานการณ์ | ตัวกระตุ้น | ข้อผิดพลาดที่คาดหวัง |
|---|---|---|---|
| FA-TC-100 | งวด 13 หรือ id ที่ไม่มี | Preview / post | 404 `ASSET_DEPRECIATION_PERIOD_NOT_FOUND` |
| FA-TC-101 | งวดปิด (GL หรือ Asset) | Post | 409 `GL_PERIOD_NOT_OPEN` / `ASSET_PERIOD_NOT_OPEN`; preview แสดง `period_state` |
| FA-TC-102 | run ซ้ำงวดเดิม | Post | 409 `ASSET_DEPRECIATION_ALREADY_RUN` (รวมกรณีกดพร้อมกัน ผ่าน unique index) |
| FA-TC-103 | งวดก่อนหน้าหลังจากงวดหลัง post แล้ว | Post ก.พ. หลัง มี.ค. | 409 `ASSET_DEPRECIATION_LATER_RUN_EXISTS` |
| FA-TC-104 | ไม่มีอะไรถึงกำหนด | ทุกชิ้นหมดค่าเสื่อมหรือยังไม่เริ่ม | 422 `ASSET_DEPRECIATION_NOTHING_TO_RUN` |
| FA-TC-105 | หมวดขาดบัญชี | ลบบัญชีค่าเสื่อมราคาออกจากหมวดที่มีชิ้นถึงกำหนด | preview แสดง `missing_account_categories`; post 422 `ASSET_DEPRECIATION_CATEGORY_ACCOUNT_MISSING` |
| FA-TC-106 | Void run โดยไม่มีเหตุผล | เหตุผลว่าง | 422 `ASSET_DEPRECIATION_VOID_REASON_REQUIRED` |
| FA-TC-107 | Void run เก่ากว่า | มี run ของงวดหลังที่ post อยู่ | 409 `ASSET_DEPRECIATION_LATER_RUN_EXISTS` |
| FA-TC-108 | Void run สองครั้ง | void ครั้งที่สอง | 409 `ASSET_DEPRECIATION_IMMUTABLE` |
| FA-TC-109 | Void เมื่อชิ้นขยับ | แก้ยอดชิ้นตรง ๆ ในฐานข้อมูล | 409 `ASSET_DEPRECIATION_UNIT_MOVED` |
| FA-TC-110 | Void register หลังมี run | run ที่ post แล้ว | 409 `ASSET_REGISTER_UNITS_IN_USE` ระบุ Asset No.; สำเร็จหลัง void run |
| FA-TC-111 | Void register ที่ post แล้วขณะงวดปิด | งวด Asset ของวันนี้ปิด | `ASSET_PERIOD_NOT_OPEN` |

#### Edge Cases

| # | สถานการณ์ | เงื่อนไข | ผลที่คาดหวัง |
|---|---|---|---|
| FA-TC-115 | ชิ้นของหมวดที่ดิน | วิธี `none` | ไม่ปรากฏใน preview |
| FA-TC-116 | run เมื่อเหลือแต่ชิ้นที่หมดค่าเสื่อมแล้ว | | ไม่มีอะไรถึงกำหนด |
| FA-TC-117 | ข้ามงวด | run เดือน มี.ค. ทั้งที่ ก.พ. ยังไม่ run | ทำได้; การคิดย้อนรวม ก.พ. |
| FA-TC-118 | การปัดเศษข้ามชิ้น | หลายชิ้นที่มีเศษ ฿0.005 | แต่ละบรรทัดปัด half-up 2 ตำแหน่งก่อนรวม; เดบิตต่อหมวดเท่าเครดิต |
| FA-TC-119 | post ซ้ำเมื่อ retry | retry เครือข่ายหลังสำเร็จแล้ว | ครั้งที่สอง: `ASSET_DEPRECIATION_ALREADY_RUN` ไม่มี JV ที่สอง |
| FA-TC-120 | Run → void → run | void แล้ว post ใหม่ | ได้ run ใหม่; ชิ้นถูกคิดครั้งเดียว; มี JV ที่ post สองใบและ JV กลับรายการหนึ่งใบ |
| FA-TC-121 | pro-rata รายวัน | สินทรัพย์ได้มาวันที่ 28 | คิด **เต็มเดือน** ตั้งแต่เดือนเริ่ม — ไม่มี pro-rata |

### 3.4 Sysadmin

#### Happy Path

| # | สถานการณ์ | ขั้นตอน | ผลที่คาดหวัง |
|---|---|---|---|
| FA-TC-130 | ตั้งค่า GL ของสินทรัพย์ | Accounting Settings → Fixed assets → เลือก clearing account และ JV prefix → Save | บันทึกได้; เลข JV ใช้ prefix นั้น |
| FA-TC-131 | สลับเป็นเลข manual | Default Setting → Asset register number format → Manual | register ใหม่รับ code ที่พิมพ์ |
| FA-TC-132 | active ได้หนึ่ง workflow | สร้างสอง workflow `asset_register` ที่ active | อันที่สองถูกปฏิเสธ `WORKFLOW_SINGLE_ACTIVE_EXISTS` (422) |

#### Validation / Error และ Edge

| # | สถานการณ์ | ผลที่คาดหวัง |
|---|---|---|
| FA-TC-135 | บันทึก settings ทั้งที่ select ของ prefix ว่าง | prefix ที่เก็บไว้ไม่ถูกเขียนทับด้วย `""` (แก้ใน `7722abdc`) |
| FA-TC-136 | post register ก่อนตั้ง clearing account | `GL_SETTING_ACCOUNT_MISSING` ในขั้นสุดท้าย |
| FA-TC-137 | เปิด `/asset/disposal` | เชลล์เอกสารทั่วไป ไม่มี disposal API (บันทึกเป็นช่องว่างที่ทราบ) |

## 4. สถานการณ์ข้าม Persona / การส่งต่อ

| # | Flow | ผลที่คาดหวัง |
|---|---|---|
| FA-TC-140 | Sysadmin ตั้งค่า → Accountant ขึ้นทะเบียน → Approver อนุมัติ → Finance Manager รันค่าเสื่อม | JV การได้มาหนึ่งใบ แล้ว JV ค่าเสื่อมหนึ่งใบต่องวด; แท็บ Units ของ register แสดง Accum Dep และ NBV |
| FA-TC-141 | Register → run → void run → void register | void register สำเร็จหลัง void run เท่านั้น |
| FA-TC-142 | ปิดงวด Asset แล้วลอง post / void | ถูกปฏิเสธทั้งหมดด้วย `ASSET_PERIOD_NOT_OPEN`; สถานะงวด GL ไม่ถูกกระทบ |
| FA-TC-143 | เอกสารเดียวกันในสองเบราว์เซอร์ | action ที่สองได้ `ASSET_REGISTER_IMMUTABLE` (`doc_version` เก่า) |

## 5. การจับคู่ E2E Test

`carmen-frontend-e2e` **ไม่มีเทสต์ของสินทรัพย์** `docs/test-cases/COVERAGE.md` ระบุ `/asset` (1 route), `/asset/disposal` (2), `/asset/register` (2) และ `/config/asset-category` (1) เป็น "none" และไม่มี `/asset/depreciation` ในรายการเลย สิ่งที่รันได้อยู่ตอนนี้คือ unit spec:

| Spec | ครอบคลุม |
|---|---|
| `asset-category.logic.spec.ts` (backend) | `isDepreciationSetupComplete`, `accountCategoryFits` |
| `asset-register.logic.spec.ts` (backend) | ยอด, `registerViolation` รวมกฎที่ดิน / วันเริ่ม, บรรทัด JV, `unitStatus`, `firstUnitInUse` |
| `asset-depreciation.logic.spec.ts` (backend) | `monthAmount`, `chargeForRun` (คิดย้อน, opening), `buildDepreciationJvLines` |
| `asset-register-model.test.ts`, `asset-depreciation-model.test.ts` (frontend) | ตัวสะท้อน validation ของฟอร์ม, action ตามสถานะ, สถานะงวด, blocker |

spec ออกแบบต้องการ e2e "register → approve → post → void" และสถานการณ์ค่าเสื่อม รวมถึง "ลบ record ผ่าน API ทุกครั้ง" ยังไม่มีข้อใดถูกเขียน

## 6. อ้างอิง

- Backend spec: `apps/micro-business/src/asset/**/*.spec.ts` Frontend test: `routes/accounting/asset/*.test.ts`
- [02 — Business Rules](/th/inventory/fixed-asset/02-business-rules), [03 — User Flow](/th/inventory/fixed-asset/03-user-flow)
- `../carmen-frontend-e2e/docs/test-cases/COVERAGE.md` (ส่วน asset)
