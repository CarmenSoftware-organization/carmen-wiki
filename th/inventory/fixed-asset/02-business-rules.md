---
title: สินทรัพย์ถาวร (Fixed Asset) — Business Rules
description: กฎ validation, สูตรค่าเสื่อม (pseudo-code), สิทธิ์, การ post / บรรทัด JV, ประตูงวด และกฎข้ามโมดูลของ Asset Category, Asset Register และ Depreciation Run ส่วน Asset Disposal ยังไม่ได้ทำ
published: true
date: 2026-12-09T12:00:00.000Z
tags: fixed-asset, business-rules, inventory, carmen-software
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# สินทรัพย์ถาวร (Fixed Asset) — Business Rules

> **At a Glance**
> **กลุ่มกฎ:** `FA_VAL_*` validation &nbsp;·&nbsp; `FA_CALC_*` การคำนวณ &nbsp;·&nbsp; `FA_AUTH_*` สิทธิ์ &nbsp;·&nbsp; `FA_POST_*` การ post &nbsp;·&nbsp; `FA_XMOD_*` ข้ามโมดูล &nbsp;·&nbsp; **Rule ID เป็นป้ายของ wiki นี้** (โค้ดใช้ error-catalog code ซึ่งอยู่ในคอลัมน์ขวา) &nbsp;·&nbsp; **แหล่งข้อมูล:** `apps/micro-business/src/asset/*` ที่ backend `6979c2c4b`; frontend `routes/accounting/asset/*` ที่ `e91a9ad7`

## 1. ภาพรวม

กฎอยู่ในสาม service: `AssetCategoryService`, `AssetRegisterService` (+ `AssetRegisterPosting`) และ `AssetDepreciationService` กฎล้วน (ไม่แตะฐานข้อมูล) อยู่ใน `asset-category.logic.ts`, `asset-register.logic.ts` และ `asset-depreciation.logic.ts` และมี unit spec ทุกยอดเงินเป็น `Prisma.Decimal` ปัด half-up 2 ตำแหน่ง ฝั่ง backend ไม่มีการคำนวณด้วย floating-point

## 2. กฎ Validation

### 2.1 Asset Category

| Rule ID | เงื่อนไข | บังคับใช้เมื่อ | ข้อผิดพลาด / พฤติกรรม |
|---|---|---|---|
| `FA_VAL_001` | `code` trim, ตัวพิมพ์ใหญ่, ยาว 1–20, ไม่ซ้ำในหมวดที่ยังไม่ลบ | create | 409 `ASSET_CATEGORY_DUPLICATE_CODE` |
| `FA_VAL_002` | วิธีที่คิดค่าเสื่อม (`straight_line`, `declining_balance`) ต้องมี `useful_life_months` > 0 **และ** `accum_dep_account_id` กับ `dep_expense_account_id` ครบ; วิธี `none` ไม่ต้องมี (ถูกตั้งเป็น null และ `salvage_rate` เป็น 0) | create, update (รวมกับค่าที่เก็บไว้) | 400 `ASSET_CATEGORY_DEPRECIATION_SETUP_REQUIRED` |
| `FA_VAL_003` | บัญชีที่ส่งมาต้องมีอยู่ active และไม่ใช่แถว COA ชนิด `header` / `summary` | create, update (เฉพาะ id ที่ส่ง) | 400 `GL_ACCOUNT_NOT_POSTABLE` |
| `FA_VAL_004` | COA `category` ต้องตรงช่อง: ราคาทุน → `asset`; ค่าเสื่อมสะสม → `asset` (บัญชีหักสินทรัพย์); ค่าเสื่อมราคา → `expense` ค่า `null` (แถวเก่า) ผ่านได้ | create, update | 400 `ASSET_CATEGORY_ACCOUNT_CATEGORY_MISMATCH` |
| `FA_VAL_005` | `salvage_rate` อยู่ระหว่าง 0–100 | DB check | DB error |
| `FA_VAL_006` | หมวดที่มี register ใช้อยู่ลบไม่ได้ (นอกนั้น soft delete และ `is_active = false`) | delete | 409 `ASSET_CATEGORY_IN_USE` |
| `FA_VAL_007` | `doc_version` ต้องตรง | update | optimistic-lock ล้มเหลว |

### 2.2 Asset Register

| Rule ID | เงื่อนไข | บังคับใช้เมื่อ | ข้อผิดพลาด / พฤติกรรม |
|---|---|---|---|
| `FA_VAL_010` | หมวดต้องมีอยู่และ `is_active` | create, update | 404 `ASSET_CATEGORY_NOT_FOUND` / 422 `ASSET_REGISTER_CATEGORY_INACTIVE` |
| `FA_VAL_011` | ต้องมี `name`; `doc_date`, `depreciation_start_date`, `opening_as_of_date` ต้องเป็น `YYYY-MM-DD` | create, update | 422 `ASSET_REGISTER_INVALID` (มีข้อความเหตุผล) |
| `FA_VAL_012` | `quantity` เป็นจำนวนเต็ม 1–9,999; `unit_cost` > 0 | create, update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_013` | วิธี ≠ `none` ต้องมี `useful_life_months` เป็นจำนวนเต็ม > 0 | create, update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_014` | `0 ≤ salvage_value ≤ base_unit_cost` (ต่อชิ้น สกุลฐาน) | create, update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_015` | register แบบ `normal`: `opening_accum_dep` ต้องเป็น 0 และ `opening_as_of_date` ว่าง; `depreciation_start_date` ต้อง **ไม่ก่อน `doc_date`** | create, update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_016` | register แบบ `opening`: ต้องมี `opening_as_of_date`; `0 ≤ opening_accum_dep ≤ base_unit_cost − salvage_value` | create, update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_017` | `opening` และวิธี `none` (ที่ดิน): `opening_accum_dep` ต้องเป็น 0 | create, update (commit `cf11648e2`) | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_018` | `opening` ที่ `opening_accum_dep > 0` และมี `depreciation_start_date`: วันเริ่มต้อง **ไม่หลัง** `opening_as_of_date` (ค่าเสื่อมที่ยกมาแปลว่าเริ่มคิดแล้ว) | create, update (commit `cf11648e2`) | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_019` | สกุลเงินที่ไม่ใช่สกุลฐานของ BU: `exchange_rate` ที่ส่งต้อง > 0 ไม่เช่นนั้นระบบหาเรทจาก `doc_date` และรหัสสกุล BU ต้องมี `default_currency_id` | create, update | 422 `ASSET_REGISTER_INVALID` / `GL_SETTING_ACCOUNT_MISSING` (key `business_unit.default_currency_id`) / `CURRENCY_NOT_FOUND` |
| `FA_VAL_020` | department และ location ที่ส่งมาต้องมีอยู่ | create, update | `DEPARTMENT_NOT_FOUND` / `COMMON_LOCATION_NOT_FOUND` |
| `FA_VAL_021` | **โหมด auto** (`asset.register-number-format` ≠ `manual`): ส่ง `code` ใน payload ไม่ได้ ("code is issued automatically") | create, update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_022` | **โหมด manual:** `code` ที่พิมพ์ trim แล้วยาว 1–30 ตัว ห้ามขึ้นต้นด้วย `DRAFT-` และต้องไม่ซ้ำแม้กับ register ที่ลบแล้ว | create, update | 422 `ASSET_REGISTER_CODE_INVALID`; 409 `ASSET_REGISTER_DUPLICATE_CODE` |
| `FA_VAL_023` | โหมด manual และ code ยังเป็น placeholder `DRAFT-`: submit ไม่ได้ | submit | 422 `ASSET_REGISTER_CODE_REQUIRED` |
| `FA_VAL_024` | หลังเคย submit แล้ว แก้ code ไม่ได้ | update | 422 `ASSET_REGISTER_INVALID` |
| `FA_VAL_025` | แก้ได้เฉพาะ `draft` และ `doc_version` ที่ส่งต้องตรงกับที่เก็บ | update | 409 `ASSET_REGISTER_IMMUTABLE` |
| `FA_VAL_026` | ลบได้เฉพาะร่างที่ **ไม่เคย submit**; ที่เคยถูกส่งกลับต้อง void | delete | 409 `ASSET_REGISTER_IMMUTABLE` / 422 `ASSET_REGISTER_SUBMITTED_VOID_ONLY` |
| `FA_VAL_027` | void และ reject ต้องมีเหตุผล | void, reject | 422 `ASSET_REGISTER_VOID_REASON_REQUIRED` / `ASSET_REGISTER_REJECT_REASON_REQUIRED` |
| `FA_VAL_028` | รูปแบบเลข auto ที่มี `{DEPARTMENT}` ต้องมี department บน register | submit (ออกเลข) | 422 `ASSET_REGISTER_INVALID` ("needs a department") |

ตอน `update` ถ้าเปลี่ยนหมวด อายุและวิธีจะกลับไปใช้ค่าของหมวดใหม่ (ถ้าไม่ได้ส่งมา) ซากที่เท่ากับค่าเริ่มต้นของหมวดเดิมจะคิดใหม่ ซากที่พิมพ์เองจะคงไว้ และการเปลี่ยน register กลับเป็น `normal` จะล้างฟิลด์ opening (`mergeUpdate`)

### 2.3 Depreciation Run

| Rule ID | เงื่อนไข | บังคับใช้เมื่อ | ข้อผิดพลาด / พฤติกรรม |
|---|---|---|---|
| `FA_VAL_030` | `gl_period_id` ต้องเป็นงวดปกติ 1–12 ที่ยังไม่ลบ ไม่ใช่งวด 13 ปรับปรุงสิ้นปี | preview, post | 404 `ASSET_DEPRECIATION_PERIOD_NOT_FOUND` |
| `FA_VAL_031` | งวด GL **และ** งวดโมดูล Asset ต้องเปิด | post (ล็อกแถวงวด) | 409 `GL_PERIOD_NOT_OPEN` / `ASSET_PERIOD_NOT_OPEN` |
| `FA_VAL_032` | งวดนั้นยังไม่มี run ที่ post (partial unique index ก็กันไว้) | post | 409 `ASSET_DEPRECIATION_ALREADY_RUN` |
| `FA_VAL_033` | ไม่มี run ที่ post ของงวด **หลัง** (`run_date` เลยวันสิ้นงวดนี้) | post, void | 409 `ASSET_DEPRECIATION_LATER_RUN_EXISTS` |
| `FA_VAL_034` | มีอย่างน้อยหนึ่งชิ้นที่ค่าเสื่อมถึงกำหนด | post | 422 `ASSET_DEPRECIATION_NOTHING_TO_RUN` |
| `FA_VAL_035` | ทุกหมวดที่มีชิ้นถึงกำหนดต้องมีบัญชีค่าเสื่อมครบสองช่อง | post | 422 `ASSET_DEPRECIATION_CATEGORY_ACCOUNT_MISSING` |
| `FA_VAL_036` | void ต้องมีเหตุผล; run ต้องยังเป็น `posted` และ `doc_version` ไม่เปลี่ยน | void | 422 `ASSET_DEPRECIATION_VOID_REASON_REQUIRED` / 409 `ASSET_DEPRECIATION_IMMUTABLE` |
| `FA_VAL_037` | void ถูกปฏิเสธถ้าชิ้นใดใน line "ขยับ" ไปแล้ว: ถูก soft-delete, เป็น `disposed`, `last_depreciated_period_id` ไม่ใช่งวดของ run นี้, หรือ `accum_dep` ≠ `accum_dep_after` ของ line | void | 409 `ASSET_DEPRECIATION_UNIT_MOVED` |

## 3. กฎการคำนวณ

### 3.1 ยอดของ register

```
base_unit_cost   = round2(unit_cost * exchange_rate)            // half-up
total_amount     = unit_cost * quantity                          // สกุลเอกสาร
base_total_amount= base_unit_cost * quantity                     // ไม่ใช่ round(total * rate)
salvage_value    = ค่าที่ส่ง ไม่เช่นนั้น round2(base_unit_cost * category.salvage_rate / 100)   // ต่อชิ้น
```

`base_total_amount` สร้างจากราคาต่อชิ้นที่ปัดแล้วโดยตั้งใจ เพื่อให้ N ชิ้นที่สร้างตอน post (ชิ้นละ `base_unit_cost`) รวมได้เท่ายอดเดบิตของ JV พอดี

ตัวอย่าง: ราคาต่อชิ้น USD 1,000 จำนวน 2 เรท 35.50 ซาก 10% ตามหมวด → `base_unit_cost = ฿35,500.00`, `base_total_amount = ฿71,000.00`, `total_amount = USD 2,000.00`, `salvage_value = ฿3,550.00` ต่อชิ้น

### 3.2 เลขเดือนและช่วงที่คิด

```
month(d)        = year(d) * 12 + month(d)                 // เดือนปฏิทิน UTC; งวด GL เป็นเดือน UTC
start_month     = month(depreciation_start_date ?? acquisition_date)
first_month     = start_month                                         // register แบบ normal
                  max(start_month, month(opening_as_of_date) + 1)     // register แบบ opening
last_month      = เดือนของงวดใน unit.last_depreciated_period_id หรือไม่มี
```

คิดค่าเสื่อม **เต็มเดือน** ตั้งแต่เดือนของวันเริ่ม — ไม่มี pro-rata รายวัน ชิ้น opening มีค่าเสื่อมถึงสิ้นเดือนของวันยกยอดแล้ว ระบบจึงเริ่มเดือนถัดไป แต่ **อายุใช้งานยังนับจากเดือนเริ่มเดิม**

### 3.3 ค่าเสื่อมของหนึ่งเดือน (`monthAmount`)

```
remaining   = cost - salvage_value - accum
if method = none or life <= 0:        return 0
if remaining <= 0 or month < start_month:  return 0
months_left = life - (month - start_month)
if months_left <= 1:                  return remaining          // เดือนสุดท้ายรับยอดที่เหลือ

if method = straight_line:
    amount = round2((cost - salvage_value) / life)
if method = declining_balance:
    declining = round2((cost - accum) * 2 / life)               // = NBV * (2 / ปี) / 12
    straight  = round2(remaining / months_left)
    amount    = max(declining, straight)                        // เปลี่ยนเป็นเส้นตรงเมื่อได้ค่ามากกว่า
return min(amount, remaining)                                   // ไม่ต่ำกว่าซาก
```

ตัวอย่าง:

| กรณี | ข้อมูล | ผล |
|---|---|---|
| เส้นตรง หารลงตัว | ทุน ฿120,000 ซาก ฿12,000 อายุ 60 | ฿1,800.00 ต่อเดือน |
| เส้นตรง มีเศษสตางค์ | ทุน ฿100,000 ซาก 0 อายุ 36 | ฿2,777.78 × 35 เดือน เดือนสุดท้าย **฿2,777.70** รวม ฿100,000.00 |
| ยอดลดลง | ทุน ฿120,000 ซาก ฿12,000 (10%) อายุ 60 | เดือน 1 ฿4,000.00; เดือน 2 ฿3,866.67 (ทางเลือกเส้นตรง ฿1,762.71); ตั้งแต่ **เดือน 44** เส้นตรง (฿937.10) มากกว่ายอดลดลง (฿931.02) จึงเปลี่ยนไปใช้เส้นตรง รวม ฿108,000.00 ใน 60 เดือน |
| ยอดยกมา | ทุน ฿60,000 ซาก 0 อายุ 60 เริ่ม 2024-07-01 ยกมา ณ 2026-06-30 ค่าเสื่อมสะสม ฿24,000 | คิดครั้งแรก ก.ค. 2026 = ฿1,000.00; `months_left` ตรงนั้นคือ 36 เพราะอายุนับจาก ก.ค. 2024 |

### 3.4 ค่าเสื่อมของชิ้นใน run (`chargeForRun`)

```
from  = max(first_month, last_month + 1)            // last_month ไม่มี -> first_month
accum = unit.accum_dep ; months = 0
for m = from .. run_month:
    a = monthAmount(unit, accum, m)
    if a <= 0: break
    accum += a ; months += 1
amount = accum - unit.accum_dep
if amount <= 0: ไม่ถึงกำหนด
status_after = fully_depreciated ถ้า accum >= cost - salvage_value ไม่เช่นนั้น active
```

ถ้าชิ้นถูกขึ้นทะเบียนช้าแต่วันเริ่มย้อนหลัง run แรกจะ **คิดย้อน** ทุกเดือนที่ตกหล่นรวมเป็นบรรทัดเดียว (`months > 1`) ยอดลดลงก็ยังลดทีละเดือน ตัวอย่าง: ฿36,000 อายุ 36 เริ่ม ม.ค. run แรกเดือน มี.ค. → หนึ่งบรรทัด ฿3,000.00 ครอบ 3 เดือน พิจารณาเฉพาะชิ้น `active` ที่วิธี ≠ `none`

### 3.5 JV ของ run

```
สำหรับแต่ละหมวดที่มีชิ้นถึงกำหนด (เรียงตามรหัสหมวด):
    total = ผลรวมค่าเสื่อมของชิ้นในหมวดนั้น
    Dr  category.dep_expense_account   total
    Cr  category.accum_dep_account     total
```

สกุลฐาน เรท 1 วันที่ JV = **วันสุดท้ายของงวด GL** คำอธิบาย `Depreciation YYYY-MM` (+ รหัสหมวดต่อบรรทัด) ยอดต่อชิ้นปัดแล้ว แต่ละหมวดจึงสมดุล

## 4. กฎสิทธิ์

| การกระทำ | Endpoint (gateway) | สิทธิ์ / guard |
|---|---|---|
| list / get หมวด | `GET api/config/:bu_code/asset-categories[/:id]` | allowlist ของ app-id `asset-categories.findAll` / `.findOne`; licence `accounting.config.asset` (route-map key `config:asset-categories`) |
| create / update / delete หมวด | `POST` / `PUT` / `DELETE …/asset-categories` | `accounting.config.asset` `create` / `update` / `delete` |
| list / get register | `GET api/:bu_code/asset-register[/:id]` | allowlist ของ app-id เท่านั้น ไม่มี `@Permission` |
| create / update / delete ร่าง | `POST` / `PUT` / `DELETE …/asset-register` | allowlist ของ app-id เท่านั้น ไม่มี `@Permission` |
| submit | `POST …/asset-register/:id/submit` | `accounting.asset` `view` (ผู้ที่ไม่มีสิทธิ์เข้าโมดูลจะขยับ register ไม่ได้) |
| approve / ส่งกลับ / reject | `POST …/:id/approve`, `/review`, `/reject` | ไม่มี `@Permission`; **workflow stage engine** เป็นผู้ตัดสิน (`assertCanAct`); `GET …/:id/previous-stages` ใช้แสดงรายการขั้นสำหรับส่งกลับ |
| void | `POST …/:id/void` | `accounting.asset` `void` (กลับรายการ JV และทำให้ `tb_gl_balance` ขยับ) |
| list / get / preview run | `GET api/:bu_code/asset-depreciation[/:id]`, `GET …/preview?gl_period_id=` | `accounting.asset` `view` |
| post run | `POST …/asset-depreciation` `{ gl_period_id, note? }` | `accounting.asset` `post` |
| void run | `POST …/asset-depreciation/:id/void` `{ reason, doc_version? }` | `accounting.asset` `void` |
| ปิด / เปิดงวด Asset | `POST …/gl-periods/:id/modules/asset/{close,reopen}` | `accounting.config.asset` `close` / `reopen` (ดู [General Ledger](/th/inventory/general-ledger)) |

| Rule ID | กฎ |
|---|---|
| `FA_AUTH_001` | **ผู้สร้างอนุมัติ register ของตัวเองไม่ได้** เว้นแต่เปิด BU config `asset.register.allow-creator-approve` (default ปิด) frontend แสดง hint ที่ระบุชื่อคีย์ |
| `FA_AUTH_002` | `api_name` ของ gateway ที่เพิ่มใหม่ทุกตัว (`asset-register.*`, `asset-depreciation.*`, `asset-categories.*`) ต้องอยู่ใน application allowlist ของแต่ละ environment ก่อน frontend จะเรียกได้ |
| `FA_AUTH_003` | Frontend: แถวเมนู Asset ต้องมี licence `accounting.asset`; Close Period และหน้าหมวดต้องมี `accounting.config.asset`; ปุ่ม "New Run" ปิดเมื่อไม่มี `accounting.asset.post`; ปุ่ม submit และ void ของ register ซ่อนเมื่อไม่มี `view` / `void` |
| `FA_AUTH_004` | depreciation run **ไม่มี workflow** — `accounting.asset:post` เป็นด่านเดียว |

แถว `tb_permission` ที่ seed (backend `seed.permission.data.ts`): `accounting.asset` → `view`, `post`, `void`; `accounting.config.asset` → `view`, `create`, `update`, `delete`, `close`, `reopen` ไม่มี resource แยกสำหรับ register / depreciation / disposal

## 5. กฎการ Post

### 5.1 Register: submit → post

```
submit(draft):
  ต้องเปิดงวดของ doc_date  (งวด GL + โมดูล asset)            // ไม่เช่นนั้น GL_PERIOD_NOT_OPEN / ASSET_PERIOD_NOT_OPEN
  workflow = workflow ชนิด asset_register ที่ active เก่าที่สุด (หรือไม่มี)
  ถ้าไม่มี workflow หรือ submit ไปถึงขั้นสุดท้าย:   post(register)   // ใน transaction เดียว
  ไม่เช่นนั้น:                                       doc_status = in_review

post(register)  // transaction เดียว error ใดก็ abort ทั้งหมด
  ล็อก header (version + status), ออกเลขจริงถ้ายังเป็น DRAFT- (running code ASSET-REGISTER)
  ล็อกและตรวจงวดของ doc_date
  ถ้า register_type = normal:
      ต้องมี gl_setting.asset_clearing_account_id         // ไม่เช่นนั้น GL_SETTING_ACCOUNT_MISSING 422
      postFromSource(source=asset, ref_type=asset_register, ref_id=register.id,
                     jv_date=doc_date, description="<code> <name>")
  สร้าง tb_asset N แถว: asset_no = "<code> - 0001".."<code> - 000N", cost = base_unit_cost,
        accum_dep = opening_accum_dep, status = fully_depreciated ถ้า opening_accum_dep >= cost - salvage
        และวิธี != none ไม่เช่นนั้น active
  doc_status = posted, gl_jv_id / gl_jv_no / posted_at / posted_by_id
```

JV การได้มา (สองบรรทัด สมดุลทั้งคอลัมน์สกุลเอกสารและสกุลฐาน):

| # | บัญชี | เดบิต | เครดิต |
|---|---|---|---|
| 1 | `tb_asset_category.asset_account_id` | `total_amount` (ฐาน: `base_total_amount`) | — |
| 2 | `gl_setting.asset_clearing_account_id` | — | `total_amount` (ฐาน: `base_total_amount`) |

ตัวอย่าง: 3 ชิ้น × ฿40,000 → `Dr บัญชีสินทรัพย์ ฿120,000.00 / Cr clearing ฿120,000.00` และชิ้น `<code> - 0001` … `<code> - 0003` ราคาทุนชิ้นละ ฿40,000.00

register แบบ `opening` **ไม่ post JV** — ถือว่าราคาทุนอยู่ในยอดยกมา GL แล้ว ถ้า facade ตอบ `already_posted` ทั้งที่ register ยังไม่ post จะถือเป็นข้อมูลไม่สอดคล้อง (`GL_JV_IMMUTABLE`) ไม่ใช่สำเร็จ

### 5.2 Register: void

| สถานะ register | สิ่งที่เกิด |
|---|---|
| `draft` | ตั้งเป็น `void` พร้อมเหตุผล; รหัสยังถูกจอง (ร่างที่ไม่เคย submit ปกติใช้ลบแทน) |
| `in_review` | void ไม่ได้; ใช้ **reject** (ต้องมีเหตุผล) ซึ่งจะ void ให้ |
| `posted` | ใน transaction เดียว: ตรวจงวด Asset + GL ของ **วันนี้** (ไม่ใช่ `doc_date`); ล็อกชิ้น; ปฏิเสธถ้ามีชิ้นที่เป็น `disposed`, มี `last_depreciated_period_id`, หรือ `accum_dep ≠ opening_accum_dep` (409 `ASSET_REGISTER_UNITS_IN_USE` ระบุ Asset No.); กลับรายการ JV ด้วย `reverseBySource` ลงวันที่วันนี้ (ข้ามสำหรับ `opening`); **soft-delete ชิ้น** (Asset No. ยังถูกจองไว้); ตั้ง `doc_status = void`, `void_gl_jv_id` |

### 5.3 Depreciation run

```
post(gl_period_id):                                  // transaction เดียว
  period = งวดปกติ 1-12; ล็อก; ต้องเปิดทั้งงวด GL และโมดูล asset
  ต้องไม่มี run ที่ post ของงวดนี้ และไม่มี run ที่ post ของงวดหลัง
  ล็อกชิ้น active ทั้งหมด; due = ชิ้นที่ chargeForRun(unit, month(period)) > 0
  ต้องมี due; ต้องมีบัญชีครบสองช่องในทุกหมวดที่เกี่ยวข้อง
  สร้าง run(status=posted, run_date=วันสุดท้ายของงวด, asset_count, total_amount)
  สร้าง line หนึ่งบรรทัดต่อชิ้น (accum_dep_before/after, status_before/after, last_depreciated_period_id)
  postFromSource(source=asset, ref_type=asset_depreciation, ref_id=run.id, บรรทัดตาม 3.5)
  ทุกชิ้น: accum_dep = accum_after, last_depreciated_period_id = period, status = status_after
  ตั้ง run.gl_jv_id / gl_jv_no

void(run, reason):                                    // transaction เดียว
  run ต้องเป็น posted; งวดของมันยังเปิด (GL + asset); ไม่มี run ที่ post ของงวดหลัง
  ล็อกแถวชิ้น; abort ถ้ามีชิ้นขยับ (FA_VAL_037)
  reverseBySource(ref_type=asset_depreciation, ref_id=run.id, date=run.run_date)
  คืนทุกชิ้นจาก line (accum_dep_before, last_depreciated_period_id, status_before)
  run.status = void, void_gl_jv_id / void_gl_jv_no, เหตุผล
```

หลัง void งวดนั้นไม่มี run ที่ post อยู่ จึงรันใหม่ได้

Idempotency: JV ผูกกับ `(source = asset, source_ref_type, source_ref_id)` (`gljvheader_source_ref_u`); การแข่งกันถูกกันอีกชั้นด้วย partial unique index ของ run

## 6. กฎข้ามโมดูล

| Rule ID | กฎ |
|---|---|
| `FA_XMOD_001` | **ประตูงวด** submit, post และ void ต้องเปิดงวด GL (งวดปกติ 1–12) **และ** แถว `asset` ของ `tb_gl_period_module` สถานะแปลงเป็น error ผ่าน `periodError`: GL ปิด → `GL_PERIOD_NOT_OPEN`; โมดูลปิด → `ASSET_PERIOD_NOT_OPEN` submit/post ของ register ใช้ `doc_date`; void register ใช้วันนี้; post run ใช้วันเริ่มงวด; void run ใช้งวดของ run |
| `FA_XMOD_002` | **Workflow** workflow `asset_register` ที่ active ได้หนึ่งต่อ BU เอกสารที่ส่งเข้า routing มี `total_amount` = `abs(base_total_amount)` และ `department = null` ดังนั้นมีเพียงเงื่อนไข **Acquisition cost** ที่จับคู่ได้ กฎตาม department จะไม่มีวันตรง |
| `FA_XMOD_003` | **Running code** โหมด auto ออกเลขจริงตอน submit ผ่านรูปแบบ `ASSET-REGISTER` (`{ASSET-CATEGORY}` ใส่รหัสหมวด, `{DEPARTMENT}` ใส่รหัส department เมื่อมี) เพราะ token หมวดอยู่หน้าเลขรัน แต่ละหมวดจึงนับชุดเลขของตัวเอง เลขร่างใช้ placeholder `DRAFT-` จากตัวนับต่อ tenant |
| `FA_XMOD_004` | **GL facade** JV ทั้งสองแบบสร้างโดย subledger facade (`source = asset`); prefix คือ `gl_setting.asset_jv_prefix_id` แล้วจึง `auto_jv_prefix_id` เมื่อได้ error ใด ๆ ผู้เรียก abort transaction ชิ้น header และ JV จึง commit หรือ rollback ด้วยกัน |
| `FA_XMOD_005` | **ไม่ผูกกับ inventory** ไม่มีโค้ด GRN, adjustment, costing หรือ stock ที่สร้างหรืออ่านสินทรัพย์; `source_doc_ref` เป็นข้อความ |
| `FA_XMOD_006` | **ยังไม่ทำการ capitalize จาก AP** (ข้อตัดสินใจ D2 ใน spec): มีบัญชี clearing ไว้เพื่อให้ AP invoice ในอนาคตเดบิตเข้า |

## 7. Edge Cases

| # | กรณี | พฤติกรรม |
|---|---|---|
| 1 | หมวดที่ดิน (`none`) กับ register opening ที่มีค่าเสื่อมสะสม | 422 `ASSET_REGISTER_INVALID` |
| 2 | register opening ที่ `opening_accum_dep` เท่ากับ cost − salvage | สร้างชิ้นเป็น `fully_depreciated` ไม่ปรากฏในทุก run |
| 3 | run ของงวดหลังเดือนสุดท้ายของอายุชิ้น | ชิ้นเป็น `fully_depreciated` แล้ว ข้าม |
| 4 | ชิ้นที่ขึ้นทะเบียนหลังเวลาผ่านไปหลายเดือน | run แรกคิดย้อนทุกเดือนที่ตกหล่นเป็นบรรทัดเดียว |
| 5 | post run เดือน มี.ค. ทั้งที่ ก.พ. ยังไม่มี run | ทำได้ ชิ้นที่ยังไม่ได้คิดของ ก.พ. ถูกคิดย้อนใน run เดือน มี.ค. (ไม่มีการตรวจงวดก่อนหน้าที่ยังไม่ run) |
| 6 | post run เดือน ก.พ. หลังจาก มี.ค. ถูก post แล้ว | 409 `ASSET_DEPRECIATION_LATER_RUN_EXISTS` |
| 7 | void register หลัง run คิดค่าเสื่อมครั้งแรก | 409 `ASSET_REGISTER_UNITS_IN_USE` จนกว่าจะ void run |
| 8 | void run เมื่อชิ้นถูกเปลี่ยนภายหลัง (เช่นถูก disposed — ตอนนี้ยังเป็นไปไม่ได้) | 409 `ASSET_DEPRECIATION_UNIT_MOVED` |
| 9 | แก้หมวดหลังมี register แล้ว | register และชิ้นที่มีอยู่คงอายุ / วิธี / ซากที่คัดลอกไว้ มีเฉพาะบัญชีของหมวด (อ่านสดตอนทำ JV) ที่เปลี่ยน |
| 10 | แก้บัญชีของหมวดระหว่างที่ post register กับ void | void กลับรายการ JV ตามบรรทัดเดิมที่ post ไว้; JV ของ run ใช้บัญชี ณ เวลา run |
| 11 | ลบหมวด | ถูกบล็อกขณะมี register ที่ยังไม่ลบใช้อยู่; รหัสของหมวดที่ลบแล้วใช้ซ้ำได้ |
| 12 | รหัสของร่างที่ลบแล้ว | ยังถูกจอง (`assetregister_code_u` ไม่สน `deleted_at`) |
| 13 | quantity 10,000 | 422 (เพดาน 9,999) |

## 8. Asset Disposal — สิ่งที่มีอยู่

| ส่วน | มีหรือไม่ |
|---|---|
| `enum_workflow_type.asset_disposal`, หน้าตั้งค่า workflow `/system-admin/workflow/asset-disposal`, ฟิลด์ routing `net_book_value`, `proceeds_amount`, `cost_amount` | มี (2026-12-03) — ดู [workflow](/th/inventory/system-config/workflow) |
| running code `ASSET-DISPOSAL` (seed `FD{yyMM}{4 หลัก}`) และ helper `generateAssetDisposalNo` | มี แต่ยังไม่มีใครใช้ |
| BU config `asset.disposal.allow-creator-approve` | มี ยังไม่มีผู้ใช้ |
| ตาราง, endpoint, service, JV, ตัวเขียนสถานะ `disposed` | **ไม่มี** |
| Frontend `/asset/disposal` | มีแถวเมนูและ route ที่แสดงเชลล์เอกสารบัญชีแบบทั่วไป ไม่มี disposal API |

อย่าเขียนหรือทดสอบเรื่อง disposal เกินกว่านี้จนกว่าจะมีเอกสารจริง เมื่อมีแล้วค่อยขยายโมดูลนี้

## 9. ข้อเสนอแนะ

- ถือว่า `accounting.asset:post` เป็นสิทธิ์อ่อนไหว: เป็นด่านเดียวหน้า JV ค่าเสื่อม
- ตั้ง `asset_clearing_account_id` ก่อนเปิดใช้ workflow `asset_register` ไม่เช่นนั้นผู้อนุมัติขั้นสุดท้ายจะเจอ `GL_SETTING_ACCOUNT_MISSING` ตอนขั้นท้ายสุด
- เปิดงวดโมดูล Asset ของวันที่ register **ก่อน** submit; งวดที่ปิดบล็อกตั้งแต่ submit ไม่ใช่แค่ตอน post
- รัน depreciation ตามลำดับงวด และเปิดงวด Asset ค้างไว้จนตรวจ JV เสร็จ เมื่อปิดงวดแล้วจะ void run ไม่ได้อีก

## 10. อ้างอิง

- Backend: `asset-category.logic.ts`, `asset-register.logic.ts`, `asset-register.posting.ts`, `asset-register.service.ts`, `asset-depreciation.logic.ts`, `asset-depreciation.service.ts`, `asset.running-code.ts`, `gl/gl-period/gl-period-module.ts`, `gl/gl-subledger-posting/`; รายการ `ASSET_*` ใน `packages/error-catalog/src/catalog.ts`
- Frontend: `routes/accounting/asset/asset-register-model.ts` (ฝั่ง client ที่สะท้อน validation), `asset-depreciation-model.ts` (blocker `periodGlClosed`, `periodModuleClosed`, `alreadyRun`, `laterRun`, `missingAccounts`, `nothingDue`)
- ที่เกี่ยวข้อง: [GL Posting and the Inventory Seam](/th/inventory/general-ledger/gl-posting), [workflow](/th/inventory/system-config/workflow), [running-code](/th/inventory/system-config/running-code)
