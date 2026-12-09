---
title: ชุดข้อมูลแดชบอร์ด (Dashboard Dataset)
description: แคตตาล็อก read-only ของ data feed ที่ลงทะเบียนในโค้ดของ micro-data (95 definition, เจ็ด shape รวม table, supported_renders ต่อ shape) ที่ widget บนแดชบอร์ดดึงข้อมูลจาก
published: true
date: 2026-12-09T12:00:00.000Z
tags: system-config, dashboard, dataset, widget, carmen-software
editor: markdown
dateCreated: 2026-06-04T00:00:00.000Z
---

# ชุดข้อมูลแดชบอร์ด (Dashboard Dataset)

> **At a Glance**
> **เจ้าของ:** Sysadmin (แคตตาล็อก read-only) &nbsp;·&nbsp; **Backing:** ลงทะเบียนไว้ในโค้ดบริการ **micro-data** (`GET /api/dashboard/datasets`) โดย backend-gateway เป็น proxy ผ่าน HTTP — **ไม่มีตาราง tenant เฉพาะ** &nbsp;·&nbsp; **ใช้โดย:** [reporting-audit/widget](/th/inventory/reporting-audit/widget) (widget picker), dashboard tile &nbsp;·&nbsp; **Permission / licence:** `dashboard.dataset.view` / `dashboard.dataset` (`module-list.ts:929-938`; licence route `app:datasets`, `app:dashboard-lab`) &nbsp;·&nbsp; **95 definition ที่ลงทะเบียน** (slice `ENTRIES` หลัง `init()` ใน `../micro-data/service/dashboard/` นับเมื่อ 2026-10-27 ด้วย Go test ชั่วคราว: 23 `scalar`, 13 `scalar_delta`, 13 `time_series`, 27 `categorical`, 8 `ranked`, 2 `matrix`, **9 `table`**) "62" เดิมนับเฉพาะ 61 แถวที่เขียนตรงใน `registry.go`; `init()` ต่อท้าย entry ของ pilot, lab, ตระกูล document, replenishment และ slow-moving เข้าไปอีก shape ที่เจ็ด `table` ตอนนี้ถูกใช้แล้ว (`document.pr-table`, `document.{pr,po,sr}-sent-back`, `document.{pr,po,sr}-rejected`, `inventory.below-par-items`, `inventory.slow-moving`)

> **หน้าจอถูกลบเมื่อ 2026-11-13** หน้า admin `/system-admin/dashboard-dataset` ถูกลบออกจาก frontend (FE `4673a237`) URL นี้จึงแสดงหน้า 404 ภายใน shell ส่วน **แคตตาล็อก dataset ยังเหมือนเดิม** API ด้านล่างยังให้บริการ และผู้ใช้เรียกดูได้ผ่าน dataset picker ใน **Dashboard → Add widget** (มีช่องค้นหาและ badge shape)

## สถานะการ implement (ตรวจสอบซ้ำ 2026-10-27; บันทึกการลบหน้าจอ 2026-12-02)

- **หน้า admin ถูกลบ** (FE `4673a237`, 2026-11-13): route, เมนู, การ์ดบน landing และภาพประกอบถูกลบออก ส่วน `hooks/use-dashboard-dataset.ts` และ `types/dashboard-dataset.ts` ยังอยู่เพราะ `/dashboard` ยังใช้ QA: เปิด `/system-admin/dashboard-dataset` ต้องเห็นหน้า 404 ภายใน shell พร้อมปุ่มกลับ System Administration

- **`supported_renders` อยู่บน entry ของแคตตาล็อก** (BE `6dfe58992`, 2026-09-07; `swagger/response.ts:50-57`, FE `types/dashboard-dataset.ts:19`): backend เป็นเจ้าของรายการ widget render type ที่ shape หนึ่งวาดได้ (`dashboard.SupportedRenders(shape)` ใน `../micro-data/service/widget_service.go:94-114`) และ `PATCH` widget ด้วย `widget_type` นอกรายการนั้นถูกปฏิเสธเป็น `ErrInvalidWidget` แทนที่จะ render tile ที่พัง
- **การเรียก Gateway → micro-data แนบ `x-internal-token`** ตั้งแต่ BE `c94a625ed` (2026-09-21) — ถ้าไม่มี ทั้ง dashboard ตอบ 401 หลัง middleware internal-token ของ micro-data ถูกเพิ่มเข้ามา สำหรับ browser ไม่มีอะไรเปลี่ยน ยังเรียก gateway เหมือนเดิม
- **shape `table` ใช้งานจริงแล้ว** (micro-data, ต.ค. 2026): `inventory.slow-moving` คืนหนึ่งแถวต่อสินค้า (`f_inventory_slow_moving_product`, migration 164-165) พร้อมช่วงเวลา idle ที่ปรับได้ (`days`: 30/60/90/180, ค่าเริ่มต้น 30) และเพดานจำนวนแถว (`limit`: 10/20/50/100, ค่าเริ่มต้น 20); `calculation_method` ของ BU ถูกฉีดเป็น context param (`CtxCalculationMethod`) เพราะ tenant schema ไม่เก็บมัน "การเคลื่อนไหวล่าสุด" = เอกสารจริงใด ๆ (RC / CN / SR / SI / SO / EOP-IN / EOP-OUT) ตามวันที่เอกสาร; การยกยอดเปิด/ปิดงวดไม่นับเป็นการเคลื่อนไหว (`service/dashboard/slow_moving.go`) `SupportedRenders(table)` คือ `["table"]` (`dashboard.go:161-185`)
- **ข้อมูล widget โหลดผ่านคิวฝั่ง client ขนาด 3** (`runWidgetDataTask`, `createConcurrencyLimiter(3)`, `hooks/use-dashboard-dataset.ts`, FE `9acb2b9b`): การดึง detail ของ dataset ถูกปล่อยทีละสามตัวตามลำดับที่ card เข้า viewport แทนที่จะพร้อมกันทั้งหมด QA: tile ด้านบนควรแสดงข้อมูลก่อน; ไม่เปลี่ยน endpoint หรือ cache key
- tile KPI "pending" ของ PR/PO/SR/GRN ย้ายจาก function `fn_dash_*_pending` ต่อเอกสารไปเป็น entry `document.{pr,po,sr,grn}-pending` เหนือ view `v_dash_*_base` ที่ใช้ร่วมกัน (comment ใน registry `:20-25`); id รูปแบบ `workflow.<doc>-pending-approval` สำหรับสี่ตัวนั้นไม่มีอยู่แล้ว
- **dataset ใหม่ 2026-12-01** (micro-data `9a4fdaa`, `ca7e3ac`, `7b7370a`): `document.sr-awaiting-issue` (+ `-count`), `inventory.physical-count-incomplete-locations`, `inventory.value-total`, `inventory.value-by-category`, `inventory.consumption-by-category`, `inventory.uncommitted-docs` (+ `-by-type`, dimension ใหม่ `document_type`), `procurement.po-on-time-delivery` และ `procurement.po-order-completeness` (unit `percent`) และ `procurement.purchasing-by-vendor.fiscal-ytd`; **2026-12-07:** `procurement.spend-vs-budget` (micro-data `9561da8`, scalar percent, param `calculation_method` — ยอดรับเข้าในปี GL ÷ งบทั้งปี วาดเป็นแถบงบ) ส่วน `inventory.physical-count-completed-locations` เปลี่ยนมาใช้กฎคลังของงวดปัจจุบันเดียวกับตัวนับที่ยังไม่เสร็จ ทั้งสองจึงรวมกันได้เท่ากับจำนวนคลังในการตรวจนับ จำนวนรวม (95) ใน description นับไว้ก่อน dataset ชุดนี้ รายละเอียด: [dashboard/widget-workspace](/th/inventory/dashboard/widget-workspace) § 1.8

## 1. คืออะไรและใครใช้

Dashboard Dataset คือ **แคตตาล็อก data feed ของแดชบอร์ดแบบ read-only** หน้า admin ที่ `/system-admin/dashboard-dataset` ถูกลบเมื่อ 2026-11-13 ปัจจุบันเรียกดูแคตตาล็อกได้ผ่าน Add-widget picker ของแดชบอร์ดเท่านั้น แสดง data feed ทุกตัวที่มีชื่อซึ่ง widget บนแดชบอร์ดสามารถสมัครใช้ได้ แต่ละรายการในแคตตาล็อกคือ **definition ที่ลงทะเบียนไว้ในโค้ด** ใน microservice **micro-data** (Go) ซึ่ง execute กับฐานข้อมูล tenant และส่งผ่าน gateway ผ่าน HTTP — ไม่ใช่ row ในฐานข้อมูลที่ sysadmin แก้ไขได้ แคตตาล็อกถูกกำหนดตายตัวต่อเวอร์ชันของแอปพลิเคชัน; sysadmin เรียกดูและค้นหาเพื่อทำความเข้าใจว่ามี feed ใดบ้างก่อนที่จะวางหรือตั้งค่า widget

**ความแตกต่างจากสองแนวคิดที่เกี่ยวข้อง:**

| แนวคิด | ลักษณะ | แก้ไขได้? | เก็บใน |
|---|---|---|---|
| **Dashboard Dataset** (หน้านี้) | แคตตาล็อก data feed ที่มีชื่อ — query รันกับ tenant DB และคืนข้อมูลแบบ typed | Read-only; อัปเดตโดย code deployment | บริการ **micro-data** (Go) ให้บริการที่ `/api/dashboard/datasets` |
| [system-config/query-dataset](/th/inventory/system-config/query-dataset) | SQL Workbench — admin เขียน tenant view / stored procedure / function | Sysadmin สร้าง/drop catalog object | PostgreSQL catalog (`pg_class`, `pg_proc`) |
| [dashboard/widget-workspace](/th/inventory/dashboard/widget-workspace) | Widget tile แดชบอร์ดที่บันทึกไว้ — dataset ใดแสดง, ลำดับใด | BU admin (tile ระดับ BU) + ผู้ใช้แต่ละคน (tile ส่วนตัว) | `tb_dashboard_bu_widget` + `tb_dashboard_personal_widget` (tenant DB, lines ~6987/~7014 — เวอร์ชันก่อนหน้าอ้าง `tb_widget_dashboard`/`tb_widget_dashboard_item`/`tb_widget_default_layout` ซึ่งไม่มีตัวไหนอยู่ใน Prisma schema ใดเลย) |

**บำรุงรักษาโดย** Engineering (code release) **เรียกดูโดย** Sysadmin เพื่อตรวจสอบ feed ที่มี **บริโภคโดย** widget picker ภายใน dialog `Add widget` ของแดชบอร์ด

dataset แต่ละตัว execute ภายใน **read-only transaction** โดย `SET LOCAL search_path` ถูกตรึงไว้กับ tenant schema ของผู้เรียก ทำให้แคตตาล็อกที่ deploy ชุดเดียวให้บริการ tenant ทุกรายได้อย่างปลอดภัย backend-gateway ทำหน้าที่เป็น thin proxy: `GET /api/dashboard/datasets` รายการแคตตาล็อก (`{items,count}`) และ `GET /api/dashboard/datasets/:id?bu_code=&user_id=` execute feed เดียว (`{meta,data}`)

## 2. งานทั่วไป

| งาน | ที่ไหน | หมายเหตุ |
|---|---|---|
| เรียกดูแคตตาล็อก dataset ทั้งหมด | Dashboard → Add widget → dataset picker | จัดกลุ่มตาม module; หน้า System Admin ถูกลบเมื่อ 2026-11-13 |
| ค้นหา dataset เฉพาะ | ช่องค้นหาใน Add-widget picker | เมื่อค้นหา กลุ่ม module ที่ตรงจะขยายออก |
| ระบุ shape ของ dataset | badge `shape` บนแต่ละรายการใน picker | ดู §5.1 สำหรับความหมายของ shape |
| เพิ่ม dataset ลงใน widget | Dashboard → Add widget → dataset picker | เปิด popover ที่รองรับโดยแคตตาล็อกนี้ |
| ดูค่า live ของ dataset | Preview widget บนแดชบอร์ด | เรียก `GET /api/:bu_code/datasets/:dataset_id` |
| เพิ่ม data feed ใหม่ | แก้ไขโค้ดในบริการ **micro-data** | งานของ Engineering — ต้องมีการ deploy |

## 3. การตรวจสอบและ Error

| อาการ | สาเหตุ | การดำเนินการ |
|---|---|---|
| หน้าแสดง "No datasets available" | ไม่ resolve business unit context หรือ API คืนค่าว่าง | ตรวจสอบ `bu_code` ใน session; ยืนยันว่า microservice กำลังทำงาน |
| Dataset หายจากแคตตาล็อก | ยังไม่ได้ลงทะเบียนในโค้ด registry | Engineering ต้องเพิ่ม entry `DatasetDefinition` และ deploy |
| Widget error ตอน load หลังเลือก dataset | `id` ของ dataset อ้างอิง entry ที่ถูกลบหรือเปลี่ยนชื่อในการ deploy | เลือก dataset ปัจจุบันจากแคตตาล็อกใหม่อีกครั้ง |
| 403 บน route `/system-admin/dashboard-dataset` | ผู้ใช้ขาด role Sysadmin หรือสิทธิ์ App ID | Grant ผ่าน [access-control/application-role](/th/inventory/access-control/application-role) |
| Dataset คืนค่าที่ล้าสมัย | รายการแคตตาล็อก cache ด้วย `CACHE_STATIC`; ค่ารายตัวใช้ `CACHE_DYNAMIC` (TTL 1 นาที) | Hard-refresh หน้าหรือรอ cache หมดอายุ |

## 4. กรณีพิเศษ

- **ไม่มีฐานข้อมูลรองรับแคตตาล็อก** endpoint รายการอ่านจาก registry ที่ compile ตอน build — ไม่มีตาราง `tb_dashboard_dataset` ที่จะ query หรือ migrate การเพิ่ม feed ต้องใช้ code release
- **Shape contract เข้มงวด** dataset แต่ละตัวประกาศหนึ่งในเจ็ด shape (`scalar`, `scalar_delta`, `time_series`, `categorical`, `ranked`, `matrix`, `table`) frontend widget renderer narrow ตาม `meta.shape`; ความไม่ตรงกันของ shape ระหว่าง registry กับโค้ด frontend ทำให้เกิด render error
- **การ execute scope ตาม tenant** เมื่อ widget ดึงข้อมูล **micro-data** จะรัน query ภายใน read-only transaction โดย `SET LOCAL search_path` ถูกตรึงไว้กับ tenant schema (`bu_code`) ของผู้เรียก — ทุก query ถูกจำกัดอยู่ใน tenant schema ที่ถูกต้อง; การเข้าถึงข้อมูล cross-tenant เป็นไปไม่ได้
- **Category เป็น soft field** `category` คือ string อิสระบน registry entry (ค่าทั่วไป: `inventory`, `workflow`, `movement`, `spend`, `variance`) UI จัดกลุ่ม card ตามตัวอักษรของ category; category ใหม่ในอนาคตจะปรากฏโดยอัตโนมัติ
- **Cache แยกกัน** รายการแคตตาล็อกใช้ `CACHE_STATIC` (อยู่นาน); payload ของ dataset รายตัวใช้ `CACHE_DYNAMIC` (1 นาที) รายการแคตตาล็อกที่ล้าสมัยจะคงอยู่จนกว่าจะมีการ hard-refresh ครั้งถัดไป
- **`unit` เป็น display เท่านั้น** ฟิลด์ `unit` (เช่น `items`, `฿`, `%`, `วัน`) คือ hint สำหรับ label ของ widget tile — ไม่ส่งผลต่อการคำนวณข้อมูล

---

## 5. รูปแบบข้อมูล (Dev)

**ไม่มีตาราง tenant เฉพาะ** แคตตาล็อกลงทะเบียนไว้ในโค้ดของ micro-data (Go); ตารางฟิลด์ด้านล่างอธิบาย wire contract ที่ส่งคืนไปยัง gateway และ frontend

### 5.1 `DatasetMeta` — shape ของรายการแคตตาล็อก

| ฟิลด์ | Type | คำอธิบาย |
|---|---|---|
| `id` | `string` | ตัวระบุแบบ dot-namespaced เช่น `inventory.low-stock-count` ใช้เป็น reference `dataset_id` ของ widget |
| `name` | `string` | Label แบบอ่านได้ที่แสดงบน catalog card |
| `description` | `string?` | คำอธิบายแบบยาวแบบ optional |
| `shape` | `enum_dataset_shape` | หนึ่งใน: `scalar`, `scalar_delta`, `time_series`, `categorical`, `ranked`, `matrix`, `table` กำหนดโครงสร้าง payload ที่ widget renderer คาดหวัง |
| `category` | `string` | การจัดกลุ่มเชิงฟังก์ชัน ค่าที่พบใน registry: `inventory`, `workflow`, `document`, `movement`, `spend`, `variance`, … |
| `unit` | `string?` | Hint แบบ display เท่านั้น เช่น `items`, `฿`, `%` |
| `supported_renders` | `string[]?` | widget render type ที่ใช้ได้กับ shape นี้ (backend เป็นเจ้าของ; 2026-09-07) |

### 5.2 `enum_dataset_shape` — payload contract

| Shape | โครงสร้าง payload | Widget ทั่วไป |
|---|---|---|
| `scalar` | `{ value: number }` | KPI tile |
| `scalar_delta` | `{ value: number; prev: number; change?: string }` | KPI tile พร้อมลูกศรแนวโน้ม |
| `time_series` | `Array<{ date: string; value: number }>` | Line / area / sparkline chart |
| `categorical` | `Array<{ label: string; value: number; color?: string }>` | Bar / pie / donut chart |
| `ranked` | `Array<{ rank: number; label: string; value: number; extras?: … }>` | Ranked bar / data table |
| `matrix` | `{ rows: string[]; cols: string[]; values: number[][] }` | Heatmap / cross-tab table |
| `table` | `{ columns: [{ key, label, type? }]; rows: [{ <key>: <val> }] }` | ตารางข้อมูล (ประกาศใน `model/dashboard.go`; มี 9 entry ใน registry ใช้) |

### 5.3 API endpoints

```
GET  /api/:bu_code/datasets              → { items: DatasetMeta[], count: number }
GET  /api/:bu_code/datasets/:dataset_id  → { meta: DatasetMeta, data: DatasetData<shape> }
```

ทั้งคู่ต้องการ `Authorization: Bearer <token>` และ header `X-App-Id` response `list` ใช้สำหรับ widget picker; response `get` ป้อน widget tile ที่ live ภายในนั้น gateway ไม่ได้รัน query เอง — มันส่งต่อผ่าน HTTP ไปยังบริการ micro-data (`GET /api/dashboard/datasets` และ `GET /api/dashboard/datasets/:id?bu_code=&user_id=`) ซึ่งจะ execute dataset และส่งคืนผลลัพธ์

### 5.4 ที่ตั้งของ registry

แคตตาล็อก dataset ลงทะเบียนไว้ในโค้ดของบริการ **micro-data** (Go): handler อยู่ใน `../micro-data/controller/dashboard_controller.go`, logic ของ dataset/widget อยู่ใน `../micro-data/service/dashboard/` (`registry.go` `ENTRIES` บวก `document.go`, `ops.go`, `replenishment.go`, `visibility.go`, `windows.go`) และ `../micro-data/service/widget_service.go`, และ model อยู่ใน `../micro-data/model/dashboard.go` ที่ HEAD (2026-10-27) แคตตาล็อกมี **95** dataset แบบมี shape หลัง `init()` (ไฟล์ตอนนี้รวม `lab.go`, `slow_moving.go`, `source.go` ด้วย)

## 6. กฎทางธุรกิจ

- **แคตตาล็อก read-only** Sysadmin ไม่สามารถสร้าง แก้ไข หรือลบรายการแคตตาล็อกผ่าน UI — แคตตาล็อกถูกจัดการด้วยโค้ด
- **Query scope ตาม tenant** ทุก dataset query รันใน micro-data ภายใน read-only transaction โดย `SET LOCAL search_path` ถูกตรึงไว้กับ schema ของ `bu_code` ของผู้เรียก — ข้อมูลทั้งหมดอ่านจาก schema ของ tenant ที่เรียกใช้
- **Shape contract เข้มงวด** frontend widget renderer switch ตาม `meta.shape`; การเพิ่ม shape ใหม่ต้องมีการเปลี่ยนแปลง frontend และ backend พร้อมกัน
- **ไม่ต้องมีสิทธิ์ CRUD เพื่อเรียกดู** หน้าจอมองเห็นได้สำหรับ Sysadmin โดยการเข้าถึงผ่าน navigation; ไม่มี granularity สิทธิ์ต่อ dataset — dataset ที่ลงทะเบียนทั้งหมดอ่านได้โดยผู้ใช้ที่ยืนยันตัวตนแล้วซึ่งสามารถโหลดแดชบอร์ดได้
- **`id` มีความเสถียร** dot-namespaced id (เช่น `workflow.pr-pending-approval`) ถูกเก็บเป็น `dataset_id` ใน row ของ widget tile (`tb_dashboard_bu_widget` / `tb_dashboard_personal_widget`) การเปลี่ยนชื่อหรือลบ registry entry ทำลาย widget config ที่มีอยู่

## 7. การอ้างอิงข้าม

- [reporting-audit/widget](/th/inventory/reporting-audit/widget) — widget บนแดชบอร์ดเลือกแหล่งข้อมูลจากแคตตาล็อกนี้; ฟิลด์ `dataset_id` บนแต่ละ widget row อ้างอิง `id` ในแคตตาล็อก
- [system-config/query-dataset](/th/inventory/system-config/query-dataset) — เครื่องมือ admin เสริม: sysadmin เขียน tenant view / stored procedure / function ด้วย SQL; object เหล่านั้นสามารถรองรับ report template ได้ feed ของ Dashboard Dataset เขียนด้วยโค้ด ไม่ใช่ SQL
- [dashboard/widget-workspace](/th/inventory/dashboard/widget-workspace) — widget tile แดชบอร์ดที่บันทึกไว้ใน `tb_dashboard_bu_widget` (scope ระดับ BU) + `tb_dashboard_personal_widget` (ต่อผู้ใช้); แต่ละ tile row อ้างอิง `dataset_id` จากแคตตาล็อกนี้ (เวอร์ชันก่อนหน้าอ้าง `tb_widget_dashboard`/`tb_widget_dashboard_item` และตาราง saved-queries `tb_widget_workspace` แยกต่างหาก — ไม่มี model เหล่านี้อยู่ใน Prisma schema ใดเลย; ดู [reporting-audit/widget](/th/inventory/reporting-audit/widget) ซึ่ง flag ไว้ให้แก้ใน iteration ของมันเอง)
- [access-control/application-role](/th/inventory/access-control/application-role) — การเข้าถึง navigation และ route ไปยัง `/system-admin/dashboard-dataset`

## 8. แหล่งข้อมูลอ้างอิง

- **micro-data service (Go):** `../micro-data/` — dashboard datasets + widget CRUD. Handlers: `controller/dashboard_controller.go`; logic: `service/dashboard/`, `service/widget_service.go`; models: `model/dashboard.go`; routes: `routes/routes.go`; overview: `README.md`
- **Gateway proxy:** `../carmen-turborepo-backend/apps/backend-gateway/src/application/dashboard-datasets/dashboard-datasets.service.ts` — HTTP proxy ไปยัง micro-data (ส่ง `x-internal-token`, `c94a625ed`); controller `dashboard-datasets.controller.ts` เปิด `GET /api/:bu_code/datasets` และ `GET /api/:bu_code/datasets/:dataset_id`
- **Nav / permission:** `../carmen-frontend/constant/module-list.ts:929-938` — `PERMISSIONS.dashboard.dataset.view`, `licenseFeature: "dashboard.dataset"`
- **E2E:** `../carmen-frontend-e2e/docs/test-cases/1112-dashboard-dataset.md` — แคตตาล็อกเท่านั้น
- **Swagger response DTOs:** `../carmen-turborepo-backend/apps/backend-gateway/src/application/dashboard-datasets/swagger/response.ts` — `DatasetMetaDto`, `DatasetListResponseDto`, `DatasetResponseDto`
- **Platform enum:** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` — `enum_dataset_shape` (บรรทัด ~815)
- **Frontend route:** `../carmen-frontend/routes/system-admin/dashboard-dataset/dashboard-dataset.route.tsx` + `dashboard-dataset-component.tsx`
- **Frontend hook:** `../carmen-frontend/hooks/use-dashboard-dataset.ts` — `useDashboardDatasets()`, `useDashboardDatasetDetail(id)`
- **Frontend type:** `../carmen-frontend/types/dashboard-dataset.ts` — `DashboardDataset`, `DashboardDatasetShape`, `DashboardDatasetCategory`
