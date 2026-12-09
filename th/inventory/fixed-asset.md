---
title: สินทรัพย์ถาวร (Fixed Asset)
description: งานบัญชีสินทรัพย์ถาวรที่อยู่ข้างงานคลัง — มาสเตอร์ Asset Category, Asset Register (เอกสารซื้อสินทรัพย์และยอดยกมา สร้างสินทรัพย์หนึ่งแถวต่อหนึ่งชิ้น), Depreciation Run รายเดือน และการตั้งค่า GL ที่ใช้โพสต์ ส่วน Asset Disposal มีแค่ workflow type ยังไม่มีเอกสาร
published: true
date: 2026-12-09T12:00:00.000Z
tags: fixed-asset, accounting, inventory, carmen-software
editor: markdown
dateCreated: 2026-12-09T12:00:00.000Z
---

# สินทรัพย์ถาวร (Fixed Asset)

> **At a Glance**
> **วัตถุประสงค์ของโมดูล:** ขึ้นทะเบียนสินทรัพย์ถาวรที่ซื้อใหม่หรือยกมา (หนึ่งเอกสาร = หนึ่งรหัส หนึ่งหมวด จำนวน N ชิ้น) คิดค่าเสื่อมราคารายเดือน และโพสต์ทั้งสองขั้นลง General Ledger เป็น journal voucher (`source = asset`) &nbsp;·&nbsp; **ผู้ใช้:** นักพัฒนาและทีมทดสอบฝั่งบัญชีของ Carmen Blue; Finance / Fixed-Asset Accountant, Approver, Finance Manager, Sysadmin &nbsp;·&nbsp; **ขอบเขต:** โมดูลบัญชีที่ **อยู่ข้างงานคลัง** — ไม่มีการเคลื่อนไหวสต๊อก ไม่เขียน costing layer เกี่ยวกับ inventory เฉพาะโครงสร้างที่ใช้ร่วมกัน (workflow engine, running code, dimension, งวด GL) &nbsp;·&nbsp; **เอนทิตี/ตารางหลัก:** `tb_asset_category`, `tb_asset_register`, `tb_asset`, `tb_asset_depreciation_run`, `tb_asset_depreciation_line` (+ `tb_asset_register_dimension`, `tb_asset_dimension` ซึ่งตอนนี้ยังไม่มีโค้ดเขียน) &nbsp;·&nbsp; **สถานะเอกสาร:** `draft` → `in_review` → `posted` → `void` (`enum_asset_register_status`); รอบคิดค่าเสื่อม `posted` → `void` &nbsp;·&nbsp; **Frontend:** โมดูลระดับบนสุด `/asset` (Register `/asset/register`, Depreciation `/asset/depreciation`, Close Period `/asset/close-period`), มาสเตอร์ที่ `/config/asset-category`, ตั้งค่า GL ที่ `/general-ledger/settings` &nbsp;·&nbsp; **สิทธิ์:** `accounting.asset` (`view`, `post`, `void`), `accounting.config.asset` (`view`, `create`, `update`, `delete`, `close`, `reopen`) &nbsp;·&nbsp; **Sub-pages:** 4 &nbsp;·&nbsp; **ยังไม่มี:** เอกสาร Asset Disposal (มีแค่ workflow type), transfer, revaluation, ค่าเสื่อมทางภาษี, การ capitalize จาก AP invoice
>
> **ตรวจสอบเมื่อ 2026-12-09 กับ** `carmen-turborepo-backend` `6979c2c4b` (commit สินทรัพย์ `0c8feb338`, `1f6e06c01`, `164e918a9`, `b200beafd`, `3b3ada3b6`, `cf11648e2`, `cd9ded2f3` ทั้งหมดวันที่ 2026-12-04) **และ** `carmen-frontend` `e91a9ad7` (`41bd82f9`, `c544e9b9`, `44c4d223`, `7722abdc`, `e0a5bc70`) spec ออกแบบ `docs/superpowers/specs/2026-12-04-asset-register-disposal-design.md` ระบุสถานะ *ร่าง* และ **ไม่ตรงกับโค้ดหลายจุด** — wiki นี้ยึดตามโค้ด รายการที่ต่างกันอยู่ใน [01 — Data Model § 5](/th/inventory/fixed-asset/01-data-model)

ยังไม่ฝังภาพหน้าจอ: `assets/screenshots/inventory/` ยังไม่มีโฟลเดอร์ของสินทรัพย์

## 1. ภาพรวม

Fixed Asset เป็นโมดูลบัญชีใหม่ล่าสุด (Asset Category master, Asset Register และ Depreciation Run เข้ามาวันที่ 2026-12-04) ใช้รูปแบบเดียวกับ AP และ AR: เอกสารมีวงจร draft → review → posted และไม่เขียน ledger เอง แต่ส่งบรรทัดที่สมดุลให้ GL subledger facade (`GlSubledgerPostingService.postFromSource`) ซึ่งสร้าง journal voucher และทำซ้ำได้ (idempotent) ต่อ `(source, source_ref_type, source_ref_id)`

โมดูลมีสี่ส่วนที่ทำงานจริง:

| ส่วน | คืออะไร | หน้าจอ |
|---|---|---|
| **Asset Category** | มาสเตอร์ config: อายุใช้งานเริ่มต้น วิธีคิดค่าเสื่อม % ซาก และบัญชี GL สามช่อง (ราคาทุน ค่าเสื่อมสะสม ค่าเสื่อมราคา) | `/config/asset-category` |
| **Asset Register** | เอกสาร: หนึ่งรหัส หนึ่งหมวด จำนวน N เมื่อ post จะสร้าง `tb_asset` N แถว (`<code> - 0001` … `<code> - 000N`) และสำหรับ register แบบ `normal` สร้าง JV หนึ่งใบ `Dr บัญชีสินทรัพย์ / Cr บัญชีพัก (clearing)` ส่วน register ชนิด `opening` คือการยกสินทรัพย์มาจากระบบเดิม: สร้างชิ้นพร้อมค่าเสื่อมสะสม และ **ไม่ post JV** | `/asset/register` |
| **Depreciation Run** | หนึ่งรอบต่อหนึ่งงวด GL (1–12): preview ว่ามีอะไรถึงกำหนด แล้ว post JV หนึ่งใบจัดกลุ่มตามหมวด (`Dr ค่าเสื่อมราคา / Cr ค่าเสื่อมสะสม`) และขยับ `accum_dep` ของทุกชิ้น ใช้สิทธิ์ `accounting.asset:post` ไม่ผ่าน workflow | `/asset/depreciation` |
| **ตั้งค่า GL ของสินทรัพย์** | `gl_setting.asset_clearing_account_id` (ต้องมีก่อน post register แบบ normal) และ `gl_setting.asset_jv_prefix_id` ในส่วน "Fixed assets" ของ Accounting Settings | `/general-ledger/settings` |

Asset Disposal **มีแค่ workflow type** (`asset_disposal` เพิ่ม 2026-12-03) ยังไม่มีตาราง endpoint หรือเอกสาร เมนู `/asset/disposal` เปิดเชลล์เอกสารบัญชีแบบทั่วไป ไม่ใช่หน้า disposal จริง wiki บันทึกเพียงว่ายังไม่มี — ดู [Business Rules § 8](/th/inventory/fixed-asset/02-business-rules)

## 2. ขอบเขต: โมดูลบัญชีที่อยู่ข้างงานคลัง

Inventory book บันทึก General Ledger "เฉพาะส่วนที่แตะ inventory" ([General Ledger](/th/inventory/general-ledger)) แต่ Fixed Asset บันทึกลึกเต็มโมดูลตามการตัดสินใจของเจ้าของ (2026-12-09) แม้ไม่ขยับสต๊อก เพราะผู้พัฒนาและผู้ทดสอบที่ทำ GL, การปิดงวด และ workflow engine ต้องเจอบ่อย:

- การโพสต์ผ่าน facade เดียวกับ AP และ AR — ดู [GL Posting and the Inventory Seam](/th/inventory/general-ledger/gl-posting) เรื่อง `postFromSource`, `reverseBySource` และ `GL_JV_IMMUTABLE`
- ประตูงวดคืองวด GL รายโมดูล (`tb_gl_period_module`, `module = asset`) ตามที่อธิบายใน General Ledger landing § 1.1 และ § 2; โมดูล Asset ปิด/เปิดงวดแยกจาก AP และ AR
- การส่งอนุมัติใช้ workflow type `asset_register` ใน [system-config/workflow](/th/inventory/system-config/workflow)
- ค่า `enum_gl_jv_source.asset` ที่ประกาศไว้ล่วงหน้า ตอนนี้ **ถูกเขียนแล้ว** (โดยการ post register และ post depreciation)
- ไม่มีโค้ดฝั่ง inventory (GRN, adjustment, costing) สร้างสินทรัพย์: register กรอกด้วยมือ และ `source_doc_ref` เป็นข้อความอ้างอิง ไม่ใช่ foreign key

## 3. รายการเอนทิตี

| เอนทิตี | หน้าที่ | ผู้ดูแล | สถานะการทำงาน |
|---|---|---|---|
| `tb_asset_category` | มาสเตอร์หมวด พร้อมอายุ / วิธี / % ซากเริ่มต้น และ id บัญชีสามช่อง | Finance (`accounting.config.asset`) | หน้าจอจริง `/config/asset-category`, soft delete, ลบไม่ได้ขณะมี register ใช้อยู่ |
| `tb_asset_register` | เอกสารซื้อ / ยอดยกมา | Fixed-Asset Accountant, ผู้อนุมัติตามขั้น workflow | หน้าจอจริง `/asset/register`, `/asset/register/:id` |
| `tb_asset` | หนึ่งแถวต่อหนึ่งชิ้น สร้างตอน post ห้ามแก้ตรง | ระบบ (post register, depreciation run, void) | เห็นในส่วน "Units (Asset No.)" ของ register ที่ post แล้ว; **ไม่มีหน้า list สินทรัพย์แยก** |
| `tb_asset_depreciation_run` / `tb_asset_depreciation_line` | หนึ่งรอบต่อหนึ่งงวด และบรรทัดรายชิ้น | Finance Manager (`accounting.asset:post` / `void`) | หน้าจอจริง `/asset/depreciation`, `/asset/depreciation/:id` |
| `tb_asset_register_dimension`, `tb_asset_dimension` | ค่า dimension ของ register / ชิ้น | — | มีตาราง แต่ **ไม่มีโค้ดเขียนหรืออ่าน** |
| Asset Disposal | ขาย / ทิ้ง / ตัดจำหน่ายสินทรัพย์ | — | **ยังไม่ทำ** — มีแค่ workflow type |

## 4. Persona

โมดูลไม่มีบทบาทของตัวเอง persona ด้านล่างเป็นชื่อเรียกชุดสิทธิ์และ workflow ที่ปรากฏในโค้ด ใช้ในหน้า user-flow และ test-scenario

| Persona | ทำอะไร | ต้องมี |
|---|---|---|
| **Fixed-Asset Accountant** | ดูแลหมวด สร้างและส่ง register, preview และ (ถ้ามีสิทธิ์ post) โพสต์ค่าเสื่อม | `accounting.config.asset:create/update/delete`, `accounting.asset:view`; ขั้น workflow ที่มี role `create` |
| **Approver** | อนุมัติ ส่งกลับ หรือปฏิเสธ register ที่ `in_review` | ขั้นที่มี role `approve` ใน workflow `asset_register` ที่ active |
| **Finance Manager** | post และ void depreciation run, void register ที่ post แล้ว, ปิดงวด Asset | `accounting.asset:post`, `accounting.asset:void`, `accounting.config.asset:close/reopen` |
| **Sysadmin** | ตั้ง clearing account และ JV prefix, รูปแบบเลข register, สวิตช์ creator-may-approve และ workflow `asset_register` | สิทธิ์แก้ `configuration.app_config`, workflow admin, Default Setting |

## 5. วงจรโดยสรุป

```
Asset Register (tb_asset_register.doc_status)

  draft ──submit──► in_review ──approve (ขั้นสุดท้าย)──► posted ──void──► void
    │                  │  │
    │                  │  └─review (ส่งกลับ)─► draft / ขั้นก่อนหน้า
    │                  └────reject (ต้องมีเหตุผล)────► void
    ├──submit, ไม่มี workflow หรือมีขั้นเดียว──────► posted   (post ทำภายใน submit)
    ├──delete (เฉพาะที่ไม่เคย submit)──► soft-deleted
    └──void (เคย submit แล้ว, ต้องมีเหตุผล)──► void

Depreciation Run (tb_asset_depreciation_run.status)

  (preview) ──post──► posted ──void (รอบล่าสุด, งวด asset เปิด, ไม่มีชิ้นขยับ)──► void
```

รายละเอียดและเงื่อนไขทุกข้ออยู่ใน [03 — User Flow § 2](/th/inventory/fixed-asset/03-user-flow)

## 6. การพึ่งพาข้ามโมดูล

| พึ่งพา | เพื่อ | เอกสาร |
|---|---|---|
| [general-ledger](/th/inventory/general-ledger) | สร้าง / กลับรายการ JV ผ่าน subledger facade; JV prefix; ประตูงวด GL และงวดโมดูล Asset | [gl-posting](/th/inventory/general-ledger/gl-posting) |
| [system-config/workflow](/th/inventory/system-config/workflow) | workflow `asset_register` (active ได้หนึ่งต่อ BU; routing ตาม `total_amount` = Acquisition cost); type `asset_disposal` มีแต่ยังไม่มีเอกสาร | หน้า workflow |
| [system-config/running-code](/th/inventory/system-config/running-code) | เลข `ASSET-REGISTER` (token `{ASSET-CATEGORY}`, `{DEPARTMENT}`); type `ASSET-DISPOSAL` มีใน seed แต่ไม่มีที่ใช้ | หน้า running-code |
| [system-config/company-profile](/th/inventory/system-config/company-profile) | คีย์ Default Setting `asset.register-number-format`, `asset.register.allow-creator-approve`, `asset.disposal.allow-creator-approve` | หน้า company-profile |
| [system-config](/th/inventory/system-config) | แถว Asset Category (หน้า config) และการปิดงวด Accounting Period แท็บ Asset | system-config § 3 |
| ผังบัญชี (ดู [general-ledger § 1.1](/th/inventory/general-ledger)) | บัญชีของหมวดต้อง post ได้และอยู่ COA category ที่ถูกช่อง | [01 — Data Model](/th/inventory/fixed-asset/01-data-model) |
| มาสเตอร์ Department / Location | snapshot (id, code, name) ที่คัดลอกลง register และชิ้นสินทรัพย์ | [01 — Data Model](/th/inventory/fixed-asset/01-data-model) |

## 7. หน้าในโมดูลนี้

- [01 — Data Model](/th/inventory/fixed-asset/01-data-model) — ตาราง ฟิลด์ constraint enum ความสัมพันธ์ และจุดที่ต่างจาก spec ร่าง
- [02 — Business Rules](/th/inventory/fixed-asset/02-business-rules) — validation, สูตรค่าเสื่อม (pseudo-code), สิทธิ์, การ post / บรรทัด JV, ประตูงวด, สถานะ Asset Disposal
- [03 — User Flow](/th/inventory/fixed-asset/03-user-flow) — วงจรเอกสารและ flow ของ Asset Category / Asset Register / Depreciation Run / ตั้งค่า GL
- [04 — Test Scenarios](/th/inventory/fixed-asset/04-test-scenarios) — สถานการณ์ทดสอบตาม persona, edge-case matrix, การจับคู่ unit test และ E2E (ยังไม่มี E2E)

## 8. อ้างอิง

- **Backend:** `apps/micro-business/src/asset/{asset-category,asset-register,asset-depreciation}/`, `apps/backend-gateway/src/application/{asset-register,asset-depreciation}/`, `apps/backend-gateway/src/config/config_asset-categories/`, migration `20261203100000_asset_workflow_types`, `20261204100000_asset_category`, `20261204120000_asset_register`, `20261205100000_asset_depreciation_run`
- **Frontend:** `routes/accounting/asset/*`, `routes/config/asset-category/*`, `routes/accounting/settings/accounting-settings-form.tsx`, `constant/module-list.ts` (เมนู), `routes/router.tsx` (route `asset` และ `config/asset-category`)
- **Spec (ร่าง ถูกโค้ดแทนที่บางส่วน):** `carmen-turborepo-backend/docs/superpowers/specs/2026-12-04-asset-register-disposal-design.md`
- **E2E:** `carmen-frontend-e2e` **ไม่มีเทสต์สินทรัพย์** — `docs/test-cases/COVERAGE.md` ระบุ `/asset`, `/asset/register`, `/asset/disposal` และ `/config/asset-category` เป็น "none"
