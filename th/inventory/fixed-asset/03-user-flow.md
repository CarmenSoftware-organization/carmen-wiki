---
title: สินทรัพย์ถาวร (Fixed Asset) — User Flow
description: วงจรเอกสารและ flow ทีละหน้าจอของ Asset Category, Asset Register, Depreciation Run และการตั้งค่า GL ของสินทรัพย์ แยกตาม persona
published: true
date: 2026-12-09T12:00:00.000Z
tags: fixed-asset, user-flow, inventory, carmen-software
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# สินทรัพย์ถาวร (Fixed Asset) — User Flow

> **At a Glance**
> **หน้าจอ:** Asset Categories `/config/asset-category` &nbsp;·&nbsp; Asset Register `/asset/register` (list) และ `/asset/register/:id` (รายละเอียด; `new` สำหรับร่างใหม่) &nbsp;·&nbsp; Depreciation Run `/asset/depreciation` (list) และ `/asset/depreciation/:id` (run; `new` เพื่อเริ่มรอบใหม่) &nbsp;·&nbsp; ส่วน Fixed assets ของ Accounting Settings `/general-ledger/settings` &nbsp;·&nbsp; Close Period `/asset/close-period` &nbsp;·&nbsp; Workflow `/system-admin/workflow/asset-register` &nbsp;·&nbsp; **ยังไม่มี:** Asset Disposal (เมนู `/asset/disposal` เปิดเชลล์เอกสารบัญชีทั่วไป ไม่มี API รองรับ), หน้า list สินทรัพย์แยก, Asset dashboard ของตัวเอง (`/asset` ใช้ route dashboard บัญชีที่ใช้ร่วมกัน) &nbsp;·&nbsp; **Persona:** Fixed-Asset Accountant, Approver, Finance Manager, Sysadmin &nbsp;·&nbsp; **แหล่งข้อมูล:** frontend `e91a9ad7`

## 1. ภาพรวม

Asset เป็น **โมดูลระดับบนสุด** ใน app shell (พี่น้องของ General Ledger, Accounts Payable และ Accounts Receivable ใช้ tile บัญชีร่วมกัน) ไม่ใช่เมนูย่อยของ Inventory แถวใน sidebar คือ: Asset Dashboard, Asset Register, Depreciation (ชื่อเมนู `assetDepreciation`; ชื่อหน้า "Depreciation Run"), Asset Disposal, Close Period ส่วนมาสเตอร์หมวดอยู่ในเมนู **Config** ชื่อ "Asset Categories" ทุกแถวถูกคุมด้วย licence feature `accounting.asset` (หมวดและ close-period ใช้ `accounting.config.asset`)

## 2. วงจรเอกสาร

### 2.1 Asset Register

| จากสถานะ | การกระทำ | ไปสถานะ | ใครทำได้ | เงื่อนไขก่อน |
|---|---|---|---|---|
| (ใหม่) | Save | `draft` | Accountant | หมวด active, validation ตาม [Business Rules § 2.2](/th/inventory/fixed-asset/02-business-rules); โหมด auto code เป็น placeholder `DRAFT-` |
| `draft` | Submit | `in_review` | Accountant (`accounting.asset:view`) | งวดของวันที่ register เปิด (GL + Asset); โหมด manual ต้องพิมพ์ code; มี workflow `asset_register` ที่ active และขั้นแรกไม่ใช่ขั้นสุดท้าย |
| `draft` | Submit | `posted` | Accountant | เหมือนข้างต้น และ **ไม่มี workflow ที่ active หรือ workflow จบทันที** — post ทำภายใน submit |
| `draft` | Delete | ถูกลบ | Accountant | ไม่เคย submit |
| `draft` | Void (เหตุผล) | `void` | `accounting.asset:void` | เคย submit และถูกส่งกลับ |
| `in_review` | Approve | `in_review` (ขั้นถัดไป) | Approver ที่ขั้นปัจจุบัน | ไม่ใช่ผู้สร้าง เว้นแต่เปิด `asset.register.allow-creator-approve` |
| `in_review` | Approve (ขั้นสุดท้าย) | `posted` | Approver | ตั้ง clearing account แล้ว (register แบบ normal); งวดเปิด |
| `in_review` | ส่งกลับ | `draft` หรือขั้น `in_review` ก่อนหน้า | Approver | มีขั้นก่อนหน้า |
| `in_review` | Reject (เหตุผล) | `void` | Approver | กรอกเหตุผล; ยังไม่เคย post อะไร |
| `posted` | Void (เหตุผล) | `void` | `accounting.asset:void` | งวดของ **วันนี้** เปิด; ไม่มีชิ้นที่คิดค่าเสื่อมหรือจำหน่ายแล้ว |

UI แสดงปุ่มตามสถานะดังนี้ (`assetRegisterActions`): draft → Submit + Delete (หรือ Submit + Void เมื่อเคย submit), in review → Approve / ส่งกลับ / Reject เท่าที่ server ระบุใน `allowed_actions`, posted → Void, void → ไม่มี

### 2.2 Depreciation Run

| จากสถานะ | การกระทำ | ไปสถานะ | ใครทำได้ | เงื่อนไขก่อน |
|---|---|---|---|---|
| (ไม่มี) | Preview | — (คำนวณสด ไม่เก็บ) | `accounting.asset:view` | เลือกงวดปกติ 1–12 |
| (ไม่มี) | Post | `posted` | `accounting.asset:post` | ไม่มี blocker (§ 3.3) |
| `posted` | Void (เหตุผล) | `void` | `accounting.asset:void` | เป็น run ล่าสุดที่ post, งวด Asset ของมันเปิด, ไม่มีชิ้นขยับ |

## 3. Flow ตาม Persona

### 3.1 Fixed-Asset Accountant

**บทบาทในโมดูลนี้:** ดูแลมาสเตอร์หมวด ขึ้นทะเบียนสินทรัพย์ และ preview ค่าเสื่อม
**จุดเริ่ม:** Config → Asset Categories; Asset → Asset Register; Asset → Depreciation

**A. ดูแล Asset Categories** (`/config/asset-category`)
1. หน้าแสดงรายการหมวด (code, name, method, useful life, Asset Cost A/C, Accum Dep A/C, Dep Expense A/C, status) ค้นหาได้ ดึง 100 แถวแรก การเพิ่ม / แก้ / ลบต้องมีสิทธิ์แก้ `accounting.config.asset` ไม่เช่นนั้น dialog เป็นแบบอ่านอย่างเดียว
2. **Add** เปิด dialog: Category Code (สูงสุด 20 ตัว แก้ไม่ได้หลังสร้าง), Name (สูงสุด 100), Local Name, Depreciation Method (Straight-line, Declining balance, No depreciation (land)), Useful Life (Months) และ Salvage Value (%) — ซ่อนเมื่อเป็นที่ดิน —, Asset Cost Account (บัญชีสินทรัพย์ในงบดุล), Accumulated Dep A/C และ Dep Expense A/C (ซ่อนเมื่อเป็นที่ดิน), สวิตช์ Active
3. ปุ่ม Save ใช้ไม่ได้จนกว่าจะกรอก code, name, อายุ (ถ้าคิดค่าเสื่อม) และบัญชีที่จำเป็นครบ error จาก server (code ซ้ำ, บัญชี post ไม่ได้, COA category ผิด) ขึ้นเป็น toast และ dialog ยังเปิดอยู่
4. **Delete** ต้องยืนยัน; ถูกปฏิเสธขณะมี register ใช้หมวดนี้

**B. สร้างและส่ง register** (`/asset/register` → New Register)
1. เลือก **Register Type**: *New acquisition* (`normal`) หรือ *Opening balance* (`opening`)
2. ส่วนหัว: Asset Code (ว่างในโหมด auto — "Assigned on submit"; พิมพ์เองในโหมด manual), Register Date, Asset Name, Description, Source Doc., Asset Category (เลือกแล้วจะเติม method, life, ซากเริ่มต้น), Department, Location
3. ต้นทุนและค่าเสื่อม: Quantity (1–9,999), Currency / Exchange Rate (ค้นเรทตามวันที่ เว้นแต่พิมพ์เอง), Unit Cost, ค่าที่คำนวณ Unit Cost (base) / Total Cost / Acquisition Cost, Depreciation Method, Useful Life (months) พร้อมแสดงเป็นปีและเดือน, Depreciation Start (ว่าง = วันที่ register), Salvage Value per Unit (hint แสดง % เริ่มต้นของหมวด)
4. สำหรับ *Opening balance*: Brought Forward As Of และ Accumulated Depreciation per Unit (hint แสดงค่าสูงสุด คือราคาทุนหักซาก) มีข้อความ "no journal is posted; the cost is already in the GL opening balance" ส่วน *New acquisition* ขึ้นว่า "On posting: Dr asset account of the category / Cr asset clearing account."
5. มี banner เตือนเมื่องวด GL หรืองวด Asset ของวันที่ register ไม่เปิด — submit และ post จะถูกปฏิเสธ
6. **Save** เก็บเป็นร่าง **Submit** แสดงข้อความยืนยัน ("The register gets its asset code and goes for approval. On final approval the units are created and the acquisition journal is posted"; แบบ opening ระบุว่าไม่ post journal) ถ้าไม่มี workflow จะ post ทันที
7. หลัง post ส่วน **Units (Asset No.)** แสดงทุกชิ้นพร้อม Asset No., Cost, Accumulated Dep., Net Book Value และ Status (Active / Fully depreciated / Disposed) และแสดงเลข Journal (GL) ก่อน post ส่วนนี้บอกว่าชิ้นจะถูกสร้างตอน post

**ทางแยก:**
- validation ฝั่ง client ไม่ผ่าน → ข้อความ inline จากรายการใน [Business Rules § 2.2](/th/inventory/fixed-asset/02-business-rules) (เช่น "Depreciation cannot start before the register date")
- ยังไม่มีหมวด → dropdown ขึ้นว่า "No asset category yet. Add one in Config > Asset Categories first."
- register ที่เคย submit แล้วถูกส่งกลับ ลบไม่ได้อีก ให้ใช้ **Void**

**C. Preview depreciation run** (`/asset/depreciation` → New Run) — ดู § 3.3; การ post ต้องใช้สิทธิ์ของ Finance Manager

**จุดจบ:** register เป็น `posted` (มีชิ้นแล้ว) หรือ `void`

### 3.2 Approver

**บทบาท:** ขยับ register ที่เป็น `in_review`
**จุดเริ่ม:** Asset Register list → register ที่สถานะ In review
**Flow หลัก:**
1. เปิด register; ส่วนหัวแสดง "Stage: {stage}"
2. **Approve** → ยืนยัน "Approve {number} and move it to the next step?" ที่ขั้นสุดท้าย register จะ post และมีชิ้นสินทรัพย์
3. **ส่งกลับ** → เลือกขั้นก่อนหน้า (โหลดจาก `GET …/previous-stages`) และหมายเหตุ (ไม่บังคับ); register กลับไปขั้นนั้นหรือ `draft`
4. **Reject** → ต้องมีเหตุผล; register ถูก void ("rejected and voided" เปิดใหม่ไม่ได้)

**ทางแยก:** ถ้าผู้อนุมัติเป็นผู้สร้าง register ปุ่ม Approve ถูกบล็อกพร้อม hint "You created this register, so you cannot approve it… turn on asset.register.allow-creator-approve in Default Setting." ถ้างวดถูกปิดระหว่างนั้น การอนุมัติขั้นสุดท้ายล้มด้วย error ของงวดและไม่ post อะไร
**จุดจบ:** `posted` หรือ `void`; การส่งกลับคืนเอกสารให้ Accountant

### 3.3 Finance Manager

**บทบาท:** รับผิดชอบงานสิ้นงวด: ค่าเสื่อม, void, ปิดงวด

**A. Post ค่าเสื่อมรายเดือน** (`/asset/depreciation` → New Run ต้องมี `accounting.asset:post`)
1. เลือก **Period** (เฉพาะงวดปกติ 1–12 แสดงเป็น "{year} / {no} ({month})") หน้าจะเสนองวดแรกถัดจาก run ล่าสุดที่ post ไม่เช่นนั้นเสนองวดปัจจุบัน
2. **preview** โหลด: งวด, Journal Date (วันสุดท้ายของงวด), จำนวนสินทรัพย์, ค่าเสื่อมรวม, ตาราง **Journal by category** (Dr ค่าเสื่อม / Cr ค่าเสื่อมสะสม พร้อมธง "account missing") และตาราง **Assets** (Asset No., Name, Category, Cost, Accum. Before, This Run, Accum. After, Status After; ป้าย "{n} months" บอกว่าเป็นการคิดย้อน)
3. ถ้ามี **blocker** ปุ่ม Post ถูกปิดพร้อมข้อความเดียว: "The GL period is closed" / "The asset period is closed" / "This period was already run" / "A later period is already run" / "Set the depreciation expense and accumulated depreciation accounts on category …" / "No asset has depreciation due in this period."
4. **Post** → ยืนยัน ("{count} assets, {total} {currency}. One journal is posted on the last day of the period…") เมื่อสำเร็จขึ้น "Depreciation posted {journal}" และเปิดหน้า run
5. หน้า run แสดงงวด เลข journal และ journal กลับรายการ journal รายหมวด และรายการสินทรัพย์

**B. Void run** (หน้า run, `accounting.asset:void`)
1. **Void** → ต้องมีเหตุผล ข้อความยืนยัน "Only the newest run can be voided, while the asset period is open."
2. JV กลับรายการลงวันที่ของ run; ทุกชิ้นกลับไปยอดและสถานะก่อนหน้า; งวดนั้นรันใหม่ได้

**C. Void register ที่ post แล้ว** — ตาม § 2.1; ถูกปฏิเสธด้วย `ASSET_REGISTER_UNITS_IN_USE` ที่ระบุ Asset No. แรกที่คิดค่าเสื่อมแล้ว (ต้อง void run นั้นก่อน)

**D. ปิดหรือเปิดงวด Asset** (`/asset/close-period`, `accounting.config.asset:close/reopen`) — panel ปิดงวดที่ใช้ร่วมกัน (โมดูล Asset ใช้ป้าย "FA"); ดูหน้า [General Ledger](/th/inventory/general-ledger) ปิดหลังโพสต์และตรวจสอบค่าเสื่อมแล้วเท่านั้น

**จุดจบ:** run เป็น `posted` พร้อม JV; งวดถูกปิด

### 3.4 Sysadmin

**บทบาท:** ตั้งค่าครั้งแรกและเป็นครั้งคราว
1. **Accounting Settings** (`/general-ledger/settings` ส่วน "Fixed assets"): ตั้ง **Asset clearing account** (hint: "Credited when an Asset Register is posted… Required before a register can post") และ **Asset JV prefix** ฟอร์มบันทึกทั้งก้อน `gl_setting`; ช่องที่ล้างจะถูกตัดคีย์ออก
2. **Default Setting** (ส่วน Company Profile): *Asset register number format* — Auto (เลขจาก running code `ASSET-REGISTER`) หรือ Manual (ผู้ใช้พิมพ์ code) และสวิตช์ **creator may approve** ของ Asset Register (และของ Asset Disposal ซึ่งยังไม่ใช้)
3. **Running code:** ตรวจรูปแบบ `ASSET-REGISTER`; รูปแบบที่มี `{DEPARTMENT}` บังคับให้ทุก register ต้องมี department
4. **Workflow** (`/system-admin/workflow/asset-register`): กำหนดขั้น (role `create` / `approve`) และ routing ตาม **Acquisition cost** (ไม่บังคับ); active ได้หนึ่ง workflow ต่อ BU หน้า `/system-admin/workflow/asset-disposal` มีอยู่แต่ยังไม่มีเอกสารใดใช้ได้
5. ตรวจว่า `api_name` ของ gateway (`asset-register.*`, `asset-depreciation.*`, `asset-categories.*`) อยู่ใน allowlist ของ environment

## 4. การส่งต่อข้าม Persona

| จาก | ตัวกระตุ้น | ถึง | สถานะเอกสารตอนส่งต่อ |
|---|---|---|---|
| Sysadmin | ตั้ง clearing account, prefix, เลข, workflow แล้ว | Accountant | — |
| Accountant | Submit | Approver (ขั้นแรกของ workflow) | register `in_review` ออกเลขจริงแล้ว |
| Approver | ส่งกลับ | Accountant | `draft` (หรือขั้นก่อนหน้า); คงเลขเดิม; แก้ได้ ลบไม่ได้ |
| Approver | Approve ขั้นสุดท้าย | — (ระบบ) | register `posted` สร้าง JV และชิ้นแล้ว |
| Accountant | ขอให้คิดค่าเสื่อม | Finance Manager | มีชิ้น active ในงวด |
| Finance Manager | Post run | — | run `posted`, JV post แล้ว, `accum_dep` ของชิ้นขยับ |
| Finance Manager | ปิดงวด Asset | — | void ที่ลงวันที่ในงวดนั้นถูกปฏิเสธแล้ว |

## 5. อ้างอิง

- Frontend: `routes/accounting/asset/asset-register-list.route.tsx`, `asset-register-detail.route.tsx`, `asset-register-units.tsx`, `asset-register-model.ts`, `asset-depreciation-list.route.tsx`, `asset-depreciation-run.route.tsx`, `asset-depreciation-model.ts`, `use-asset-register.ts`, `use-asset-depreciation.ts`; `routes/config/asset-category/asset-category-page.tsx`; `routes/accounting/settings/accounting-settings-form.tsx`; `constant/module-list.ts`; `messages/en.json` (`accounting.assetRegister`, `accounting.assetDepreciation`, `accounting.settings`)
- หมายเหตุ: หน้า Asset Category ใช้ label ภาษาอังกฤษที่เขียนตรงในโค้ด (ไม่มี i18n key) ดังนั้นใน UI ภาษาไทยก็เป็นภาษาอังกฤษเหมือนกัน
- หน้า wiki ที่เกี่ยวข้อง: [Business Rules](/th/inventory/fixed-asset/02-business-rules), [workflow](/th/inventory/system-config/workflow), [General Ledger](/th/inventory/general-ledger)
