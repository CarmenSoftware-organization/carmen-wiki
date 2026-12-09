---
title: Widget Workspace แดชบอร์ด (Widget Workspace Dashboard)
description: หน้า /dashboard ที่ live — widget ที่ขับเคลื่อนด้วย dataset: กริด drag-and-drop ส่วนตัว (คอลัมน์ตามความกว้างกล่อง 1/6/12/24) ส่วน widget ของ BU ที่ใช้ร่วมกัน ชื่อสองภาษา และลิงก์เอกสารใน table
published: true
date: '2026-12-09T12:00:00.000Z'
tags: dashboard, widget-workspace, kpi, carmen-software
editor: markdown
dateCreated: 2026-06-04T00:00:00.000Z
---

# Widget Workspace แดชบอร์ด (Widget Workspace Dashboard)

> **At a Glance**
> **Route:** `/dashboard` &nbsp;·&nbsp; **สำหรับ:** ทุก role ของผู้ปฏิบัติงานหลังเข้าระบบ &nbsp;·&nbsp; **สถานะ:** **Live** — ขับเคลื่อนด้วย API จริง; เนื้อหา dataset ขึ้นอยู่กับ dataset registry ของ micro-data &nbsp;·&nbsp; **ขอบเขต:** ส่วนบุคคล — layout widget ที่ user แต่ละคนบันทึกไว้ ต่อ business unit &nbsp;·&nbsp; **License feature:** `dashboard.widget` (`constant/module-list.ts`; license catalog `app:dashboard-widgets`)

![Widget Workspace แดชบอร์ด (Widget Workspace Dashboard) screen](/screenshots/dashboard/widget-workspace.png)

## สถานะการ implement (ตรวจสอบซ้ำ 2026-11-28)

**การตรวจสอบซ้ำ 2026-11-28** สิ่งใหม่ตั้งแต่ 2026-10-27 ทั้งหมด live: **(1) pop up "Add widget"** — ปุ่มบน header และปุ่มใน empty state เปิด `AddWidgetDialog` สองหน้า (แกลเลอรีการ์ดพร้อมรูปตัวอย่าง จัดตามหมวดโมดูลที่พับ/กางได้ → หน้าปรับแต่งที่มี preview จริงจากข้อมูลของ BU อยู่บนสุด เหนือฟอร์ม param/display/ชนิดกราฟชุดเดียวกับ dialog เฟือง, 2026-11-04/08/09) **(2) กริดแบบ container query** — จำนวนคอลัมน์ตามความกว้างของกล่องหน้า ไม่ใช่ความกว้างจอ: 1 / 6 / 12 / 24 คอลัมน์ (ชั้น 24 คอลัมน์ที่ ≥ 150 rem ≈ 4K ใส่การ์ด KPI ได้ 8 ใบต่อแถว, 2026-11-13/18) **(3) การ์ดบอกตรงกับที่คำนวณจริง** (2026-11-18) — บรรทัดเทียบใต้ตัวเลข KPI บอกให้ตรงกับสิ่งที่เทียบ (`delta_kind` จาก micro-data), การ์ดยอดเงินแสดงรหัสสกุลหลักของ BU แทนที่จะสมมติ `฿` และ data query ที่ล้มเหลวแสดงการ์ด error พร้อมปุ่มลองใหม่ (ซ่อนเงียบๆ เฉพาะ 404) — ดู § 1.7 **(4) param เลือกค่าจากรายการของ BU** (descriptor `lookup`/`multi`/`max`, 2026-11-03) พร้อมป้ายตัวเลือกขอบเขตเจ้าของ ช่วงเวลา และ "ภายใน N วัน" **(5)** ขนาดแบบมี **ตัวเลือกและขนาดต่ำสุดต่อชนิดกราฟ** ในฟอร์ม display (2026-11-05 `widget-display.ts`), dataset matrix วาดเป็นแท่งจัดกลุ่ม / หลายเส้น (เฉพาะแกนเวลา) / ตาราง และ dataset registry เพิ่มตระกูลหน้ารับของ คิวงาน/YTD จำนวนถูกปฏิเสธ และสินค้าใกล้/หมดอายุ (2026-11-25/26)

**การตรวจสอบซ้ำ 2026-10-27** กับ FE `391062b5`, backend `c9d788829`, micro-data `c9aa145` สิ่งใหม่ตั้งแต่ 2026-09-22 ทั้งหมด live: **ส่วน widget ของ BU** ที่ใช้ร่วมกันเหนือกริดส่วนตัว (§ 1.4), **ชื่อ widget สองภาษา** `title_i18n` (§ 1.5), **ลิงก์เอกสารภายใน widget แบบ table** และ dataset **`inventory.slow-moving`** (§ 1.6), **ปุ่มเพิ่มบน empty state** (`aa8c8689`), กราฟอ่านง่ายขึ้นในทุกขนาด card (`44d451fa`) และ header ของ status-group บรรทัดเดียวบนจอแคบ (`4050fa6b`) component ของ card/dialog ที่ใช้ร่วมกันถูกย้ายจาก `routes/dashboard/` ไป `components/dashboard-widget/` (`5d271cb9`) ข้อความระดับหน้าด้านล่างถูกตรวจซ้ำแล้ว และการอ้างตำแหน่งไฟล์เก่าถูกแก้ไขแล้ว

**การตรวจสอบ 2026-09-22 (เก็บไว้)**

ตรวจสอบซ้ำกับ `carmen-frontend`, `carmen-turborepo-backend` และ `micro-data` ที่ HEAD ตั้งแต่รอบ 2026-07 หน้านี้เพิ่มฟีเจอร์สี่อย่าง live ทั้งหมด: **(1)** การสลับ render ต่อ widget (`widget_type` บน `PATCH` ซึ่ง micro-data validate กับ shape ของ dataset, 2026-09-07 `74e3c795`), **(2)** card แบบ gauge บวก **กริด 12 คอลัมน์พร้อมขนาดต่อ widget** เก็บในคอลัมน์ JSONB ใหม่ `display` (2026-09-07 `493c78f0`; tenant migration `20260907143700_add_dashboard_widget_display`, micro-data migration `130_dash_widget_display`), **(3)** lazy loading ต่อ widget — แต่ละ card fetch ค่าของตัวเองเมื่อ scroll เข้ามาในสายตาเท่านั้น (`db046517`) และ **(4)** **dialog parameter/display** ของ widget บวก **card status-group** แบบเต็มความกว้าง (`f72f951c`) แก้ไขหนึ่งจุดจากเวอร์ชันก่อนของหน้านี้: backend ที่ให้บริการหน้านี้คือ **micro-data (Go, HTTP)** ไม่ใช่ `micro-cluster` ผ่าน TCP — ดู §5

## 1. คืออะไรและสำหรับใคร

Widget Workspace คือ **หน้าเดียวเท่านั้นบน route `/dashboard`** — ไม่มีชุดหน้าย่อยแบบมีชื่อของโดเมนต่างๆ อยู่เบื้องหลังมันแต่อย่างใด (เอกสารฉบับก่อนหน้าของ wiki นี้เคยอ้างว่ามัน "แทนที่" หน้า mock 6 หน้าที่ `/dashboard/pr`, `/dashboard/po` ฯลฯ — หน้าเหล่านั้นไม่เคยมีอยู่จริงในฐานะ route เลย ดูหน้าพี่น้อง [dashboard/main](/th/inventory/dashboard/main), [pr](/th/inventory/dashboard/pr) ฯลฯ ซึ่งแต่ละหน้าถูก flag ว่าเป็นข้อมูลเชิงประวัติศาสตร์เท่านั้น) หน้านี้ render กริด widget แบบ drag-and-drop ส่วนตัว โดยแต่ละ widget ผูกกับ dataset จาก catalog ของ micro-data

> **หมายเหตุเรื่องชื่อ (แก้ไขเมื่อ 2026-07-16, แก้ไขการระบุ backend เมื่อ 2026-09-22):** ตาราง backend จริงคือ `tb_dashboard_personal_widget` (ข้อมูลของหน้านี้ — tenant schema, `packages/prisma-shared-schema-tenant/prisma/schema.prisma` `model tb_dashboard_personal_widget`: `dataset_id`, `widget_type`, `title`, `order_index`, `params`, `display`, scope ด้วย `user_id`) และตารางพี่น้อง `tb_dashboard_bu_widget` (scope ระดับ BU แสดงในส่วนที่อธิบายใน § 1.4 — ดู [reporting-audit/widget](/th/inventory/reporting-audit/widget)) ทั้งสองตารางถูกอ่านและเขียนโดย Go service **micro-data** (`micro-data/controller/dashboard_controller.go`, `/api/dashboard/personal-widgets*`); `DashboardPersonalWidgetsService` ของ NestJS gateway เป็น HTTP proxy บางๆ ที่ตอนนี้ต้องแนบ `x-internal-token` ที่แชร์กัน (`INTERNAL_RPC_SECRET`) ทุกครั้งที่เรียก — micro-data guard ทุก route ยกเว้น `/health`, `/` และ Swagger ด้วย `GinInternalAuth` (`micro-data/routes/routes.go`; gateway fix `c94a625ed`, 2026-09-21 — ถ้าไม่มี header ทั้ง dashboard จะตอบ 401) หมายเหตุฉบับก่อนหน้าอ้างว่าตารางอีกสี่ตารางเป็นของจริง — **ทั้งสี่ตารางไม่มีอยู่แล้วหรือไม่เคยมีอยู่จริง**: `tb_widget_dashboard`, `tb_widget_dashboard_item` และ `tb_widget_default_layout` ไม่ปรากฏใน Prisma schema ใดๆ หรือใน micro-data/micro-report เลย; `tb_widget_workspace` เคยมีอยู่ช่วงสั้นๆ (migration `20260512180928_widget_system_replace_dashboard`) และถูก drop โดย `20260521040013_remove_widget_system`

**Layout (`routes/dashboard/dashboard-component.tsx`, `components/dashboard-widget/sortable-widget-item.tsx`):**
- Header ทักทาย (ตามช่วงเวลาของวัน + ชื่อเต็มของผู้ใช้) render จาก user profile
- **ส่วน widget ของ BU** ("Business unit dashboard", § 1.4) ใต้ header ทักทายโดยตรง
- Section "Saved Widgets" พร้อมจำนวน card ที่ render ได้แบบ live และปุ่ม "+ Add widget" ที่เปิด pop up `AddWidgetDialog` แทน picker แบบ inline เดิม: **หน้า 1** เป็นแกลเลอรีการ์ดพร้อมรูปตัวอย่าง จัดตามหมวดโมดูลที่พับ/กางได้ (เปิดมาพับทุกหมวด ค้นหาแล้วกางทุกหมวดที่เจอ; มีช่องค้นหา) **หน้า 2** แสดง dataset ที่เลือกโดยมี preview จริงจากข้อมูลของ BU อยู่บนสุด และฟอร์ม param/display/ชนิดกราฟชุดเดียวกับ dialog เฟืองอยู่ข้างล่าง ("ย้อนกลับ" กลับแกลเลอรีในสถานะเดิม; ปุ่มเพิ่มกันดับเบิลคลิก)
- **Card status-group** (ถ้ามี) render ก่อน แบบเต็มความกว้าง นอกกริด drag — ดู §1.2
- กริด widget เป็น CSS grid ที่ **จำนวนคอลัมน์ตามความกว้างของกล่องที่ครอบมัน** (`@container` บน section ที่ห่อ, `WIDGET_GRID_CLASS` ใน `components/dashboard-widget/widget-display.ts`) — **1 คอลัมน์บน mobile, 6 ที่ ≥ 38 rem, 12 ที่ ≥ 64 rem (`@5xl`), 24 ที่ ≥ 150 rem (4K)** — โดยแถวสูงคงที่ **4 rem** (`auto-rows-[4rem]`) แต่ละ card กิน `display.width` คอลัมน์ × `display.height` แถว (`gridClasses()`) บังคับขนาดต่ำสุดต่อชนิดกราฟ (`minSizeFor()`); บนชั้น 6 คอลัมน์ การ์ดที่กว้างกว่าครึ่งแถวกินเต็มแถว ตัวที่เล็กกว่ากินครึ่งแถว (3 คอลัมน์) จอที่แคบจน sidebar กางเต็มที่ไม่ทำให้กริดเล็กลง — ให้ถือตามกล่องเท่านั้น card เรียงตาม `order_index`
- แต่ละ card ลาก (drag) ได้ผ่าน `@dnd-kit/core` (activation distance 6 px) การตรวจจับการชนใช้ `pointerWithin` โดยมี `closestCorners` เป็น fallback (`bc38a34c`) เพื่อให้ card ขนาดไม่เท่ากันลงตรงที่ pointer อยู่; การ drop เรียง list ใหม่และ PATCH อัปเดต `order_index` แบบ optimistic (`(index + 1) * 10`)
- ข้อมูลของแต่ละ card ถูก fetch **เมื่อ card scroll เข้ามาในสายตาเท่านั้น** (`useInViewport` → `onVisible`) หนึ่ง query ต่อ widget (`useQueries`) query ที่ล้มเหลว**ไม่**ถูกซ่อนเงียบๆ อีกต่อไป (2026-11-18): ซ่อนโดยไม่บอกเฉพาะ HTTP 404 (dataset ไม่มีใน BU นี้) ส่วน error อื่น (500 / เครือข่าย / param ไม่ผ่าน) การ์ดยังอยู่บนหน้าในรูปการ์ด error ("โหลดไม่สำเร็จ" + ปุ่ม **ลองใหม่**) กฎเดียวกันใช้กับการ์ดในส่วน BU ซึ่งเดิมค้างเป็นโครงเทาตลอด
- ปุ่มควบคุมเมื่อ hover ต่อ card: drag handle · **dropdown ประเภทกราฟ** (เฉพาะเมื่อมี render ให้เลือกมากกว่าหนึ่ง) · **gear** (เปิด dialog param/display; แสดงเสมอเมื่อ dataset ยังอยู่ใน catalog) · delete
- Empty state: แสดงเฉพาะเมื่อผู้ใช้ไม่มี widget ส่วนตัว ไม่มี card status-group **และ**ส่วน BU ว่าง (`buEmpty` เพื่อไม่ให้กะพริบก่อนส่วน BU โหลดเสร็จ) มีปุ่ม "add widget" ที่เปิด picker เดียวกับปุ่มบน header (state `pickerOpen`); chip KPI / Pie / Bar เป็นแค่ของตกแต่ง ไม่ใช่ปุ่ม

### 1.1 Shape ของ widget และประเภทการ render

Dataset เป็นเจ้าของ **shape** (ชนิดข้อมูล); **render** (`widget_type`) เป็นตัวเลือกระดับ widget ที่ผู้ใช้เปลี่ยนได้ micro-data ประกาศชุดที่เข้ากันได้ต่อ dataset เป็น `supported_renders` (`micro-data/service/dashboard/dashboard.go` `SupportedRenders()`) และ frontend intersect กับ card ที่วาดได้จริง (`components/dashboard-widget/render-support.ts` `RENDERERS`):

| Shape (dataset) | `supported_renders` ฝั่ง backend | Card ฝั่ง frontend | ค่าเริ่มต้นตอนเพิ่ม |
|---|---|---|---|
| `scalar`, `scalar_delta` | `kpi`, `gauge` | `kpi`, `gauge` | `kpi` |
| `time_series` | `line`, `area`, `bar`, `sparkline` | `line`, `area`, `bar` | `line` |
| `categorical` | `bar`, `pie`, `table` | `pie`, `bar`, `table` | `pie` |
| `ranked` | `bar`, `table` | `pie`, `bar`, `table` | `bar` |
| `table` | `table` | `table` | `table` |
| `matrix` | `bar`, `line`, `table`, `heatmap` | `bar` (จัดกลุ่ม), `line` (เฉพาะแกน x ที่เป็นเวลา), `table` | `bar` |

Picker (`SUPPORTED_SHAPES` ใน `components/dashboard-widget/widget-shape.ts`) เสนอ shape ทั้งเจ็ด — dataset matrix เลือกได้ตั้งแต่ 2026-11-05 dataset ยังประกาศ `default_render` ของตัวเองได้ ซึ่งชนะเป็นค่าเริ่มต้นเมื่อชุด card ที่ตัดกันแล้วอนุญาต (`defaultWidgetTypeFor`) `enum_dashboard_widget_type` ยังมี 9 ค่า (`kpi`/`line`/`area`/`bar`/`pie`/`heatmap`/`gauge`/`table`/`sparkline`); `sparkline` และ `heatmap` ไม่มี card ใน frontend render `line`/`area` ของ `matrix` ถูกเสนอเฉพาะเมื่อแกน x เป็นแกนเวลา (`period`/`day`/`month`/`date`, `render-support.ts` `TIME_DIMENSIONS`) — widget ที่บันทึกไว้ก่อนหน้าซึ่งแกนเป็นสถานะ/คลังจะถูกวาดเป็นแท่งจัดกลุ่มแทนเส้นที่สื่อผิด และ `area` ระบายพื้นที่ใต้เส้นจริง ต่างจาก `line` ที่ไม่ระบาย การสลับ render เป็น optimistic ใน cache และ `PATCH` `{ widget_type }`; micro-data ตอบ **400** เมื่อ shape นั้นวาดแบบนั้นไม่ได้ (`micro-data/service/widget_service.go` `validateRender()` — เช่น pie ของ scalar)

### 1.2 Card status-group

Card status-group คือ **การ encode เฉพาะฝั่ง frontend** ที่เก็บเป็น row personal-widget ธรรมดา (`routes/dashboard/status-group.ts`): `dataset_id = "group@document.{pr|po|sr}-count"`, `params.statuses` (list คั่นด้วย comma), `params.time_range` (`@today` / `@3days` / `@7days` / `@1month`) และ `params.owner_visibility` (`@everyone` / `@current_user`) pop up AddWidgetDialog แสดงเป็นรายการเพิ่มหกรายการ ("PR/PO/SR summary (status pipeline)" × everyone/mine); เลือก preset แล้วข้ามฟอร์มตั้งค่า — หน้าปรับแต่งโชว์การ์ดจริงเป็น preview และปุ่มเพิ่มสร้างด้วย params คงที่ (`time_range @today`) micro-data ไม่เคยรัน id `group@` — card เองเรียก `POST /api/{bu}/dashboard-lab/datasets/document.{doc}-by-status` ด้วย params เหล่านั้นแล้ววางจำนวนเป็น pipeline ของ tile สถานะ (อ่านอย่างเดียว — tile ไม่มี navigation handler ที่ HEAD; ส่วนหัวของการ์ดมี dropdown เลือก time_range และปุ่มลบ) ชุดสถานะเริ่มต้น: PR `draft, in_progress, approved, completed`; PO `draft, in_progress, approved, sent_or_print, completed` (enum PO เปลี่ยน 2026-09-14); SR `draft, in_progress, completed` card แบบ group ไม่ได้อยู่ในกริด drag

### 1.3 Parameter และการตั้งค่า display

Dataset ที่ประกาศ `params[]` จะเปิดฟอร์มตั้งค่าในหน้าปรับแต่งของ AddWidgetDialog ก่อนสร้าง widget (widget ที่บันทึกแล้วแก้ผ่านฟิลด์ชุดเดียวกันใน `WidgetConfigDialog`); dataset ที่มี parameter ปักหมุดได้มากกว่าหนึ่งครั้ง (เช่น trend 30 วันและ 365 วัน) descriptor คืนเฉพาะจาก endpoint catalog ของ `dashboard-lab` ได้แก่ `name`, `label`, `type` `text|int`, `required`, `default`, `options` และตั้งแต่ 2026-11-03 `lookup` (เลือกค่าจากรายการของ BU — category, location, vendor, department หรืองวดของรายการรายงานผ่าน `inventory_period`) โดยมี `multi` และ `max` จำกัดจำนวนที่เลือกได้; ค่าที่เก็บเป็น id คั่นด้วย comma ใน string เดียว ตัวเลือกได้ป้ายที่อ่านง่ายแทน token ดิบ: ขอบเขตเจ้าของ `@everyone`/`@current_user` → "ทั้งหมด"/"ของฉัน", token ช่วงเวลา `@…` → "งวดปัจจุบัน"/"งวดที่แล้ว" (ช่องเลือกหลายงวดซ่อนรหัสงวดที่ token ที่เลือกแล้วชี้ถึงด้วย เพื่อไม่ให้ติ๊กงวดเดียวกันซ้ำ), param ที่ชื่อลงท้าย `*_within` มองไปข้างหน้าจึง render เป็น "ภายใน N วัน", option และ enum สถานะที่รู้จักแปลตาม locale; param ที่ไม่บังคับและไม่มี default ที่มีความหมายมีตัวเลือก "ทั้งหมด" ให้เลือก dialog เดียวกันแก้ไขการตั้งค่า **display** ของทุก widget: ขนาด (`width × height` จาก list ต่อประเภท — `widget-display.ts` `SIZE_OPTIONS` โดยตัวแรกของแต่ละประเภทคือขนาดต่ำสุด), `decimals` (0–4) และสำหรับ gauge `min`, `max` และ `thresholds[0] {value, color}` หนึ่งค่า ค่าเริ่มต้นเมื่อไม่ตั้ง: `kpi` 3×2, `gauge` 3×3, `pie`/`bar`/`line`/`area` 6×3, `table` 12×4; ขนาดที่ต่ำกว่าขั้นต่ำของประเภทถูก clamp ตอน render (เกี่ยวข้องหลังสลับ render) และการสลับชนิดกราฟในฟอร์มจะล้างขนาดที่ชนิดใหม่ไม่มีให้เลือก (`fitDisplayToType`) `display` เก็บแบบทึบ — micro-data ตรวจแค่ว่าเป็น JSON object ≤ 8 KB (`maxDisplayBytes`) ดังนั้น frontend เพิ่ม key ได้โดยไม่ต้อง release backend (ข้อความ swagger ของ gateway ยังอธิบาย shape เก่า `width: 1|2|4, height: "sm"|"md"|"lg"` — `WidgetDisplay` ใน `types/dashboard-widget.ts` ของ frontend คือ authority)

### 1.4 ส่วน widget ของ BU (ใช้ร่วมกันโดยทุกคนใน business unit)

`BuWidgetSection` (`components/dashboard-widget/bu-widget-section.tsx`) render แถวของ `tb_dashboard_bu_widget` ตาม `module`: `main` บน `/dashboard` และ `procurement`, `inventory`, `product`, `config`, `vendor-management`, `operation-plan` หรือ `store-operation` ที่ท้ายของ dashboard โมดูลที่ตรงกัน (`routes/{procurement,inventory-management,product-management,vendor-management,store-operation,operation-plan,config}/…-dashboard.tsx`) ใช้ component ของ card, ขนาด, param และการสลับ render ชุดเดียวกับกริดส่วนตัว

| ประเด็น | พฤติกรรม |
|---|---|
| ใครเห็น | ทุกคนใน BU เห็นชุดเดียวกัน (แถวอยู่ใน tenant schema ของ BU ไม่มี `user_id`) |
| ใครแก้ไข | `useCan(PERMISSIONS.dashboard.bu_widget.{create,update,delete})` = `dashboard.bu_widget:create/update/delete`; ถ้าไม่มี card เป็นแบบอ่านอย่างเดียว (ไม่มี handle, gear, delete) Backend บังคับ key เดียวกันด้วย `@Permission` บน `POST`, `PATCH reorder`, `PATCH :id`, `DELETE :id` (`dashboard-bu-widgets.controller.ts:139,171,203,236`); `GET` สองตัวไม่มี |
| การมองเห็น | ซ่อนทั้งส่วนเมื่อการเรียก list ล้มเหลวและไม่มีข้อมูลใน cache (backend ยังไม่ deploy) หรือเมื่อ BU ไม่มี widget และผู้ดูสร้างไม่ได้ |
| ลำดับ | `order_index` จากน้อยไปมาก; drag-reorder ส่ง `PATCH …/dashboard-widgets/bu/reorder` (bulk, micro-data `POST /api/dashboard/bu-widgets/reorder`); แถวใหม่ได้ `last + 10` |
| ข้อมูล | `GET …/dashboard-lab/widgets/{id}/data?scope=bu` แบบ lazy หนึ่งครั้งต่อ card ผ่านคิว concurrency เดียวกัน (`runWidgetDataTask`) กับ widget ส่วนตัว |
| ค่าเริ่มต้นของ platform | response ของ list มี `deploy_state { deployed_version, deployed_at, customized_at }` platform admin deploy ชุดเริ่มต้นได้ (Backstage dashboard-templates → micro-data `POST /api/dashboard/bu-widgets/deploy`, `skip_customized` หรือ `overwrite`; ชุดว่างถูกปฏิเสธ) การเปลี่ยนด้วยมือใดๆ จะประทับ `customized_at`; การแก้ไขครั้งแรกต่อการโหลดหน้าแสดง toast เตือนว่าการอัปเดตของ platform ในอนาคตจะไม่ถูกนำมาใช้อัตโนมัติอีก (`dashboard.buWidget.customizeWarning`) |
| การจัดเก็บ | `tb_dashboard_bu_widget` เพิ่ม `module` ที่เป็น nullable (`NULL` = หน้า main) และ `tb_dashboard_bu_widget_deploy` แถวเดียว (`id = 1`) — micro-data migration `131_dash_bu_widget_module`, tenant migration `20261006100100_dashboard_bu_widget_module_deploy` (ทั้งสองใช้ `IF NOT EXISTS`) BU ที่มี BU widget อยู่แล้วถูก seed เป็น customised |
| ส่วนตัว vs BU | `PATCH` บน widget ส่วนตัวที่ส่งแค่ `module` ได้ 400; `module` มีความหมายสำหรับ BU widget เท่านั้น |

### 1.5 ชื่อสองภาษา (`title_i18n`)

ชื่อของ widget คือ `{ en, th? }` (`LocalizedTitle`) dialog ให้ผู้ใช้ตั้งชื่อภาษาอังกฤษและชื่อภาษาไทย (ไม่บังคับ); เมื่อบันทึกจะส่งทั้ง `title` (= `en` สำหรับ backend รุ่นเก่า) และ `title_i18n` **widget ใหม่ไม่เก็บชื่อ dataset เป็น `title` อีกต่อไป** (`afcf28b2`/`79e1c8aa`): เมื่อไม่มีชื่อที่กำหนดเอง card จะแสดงชื่อ dataset ที่แปลแล้ว (ชื่อ dataset 94 รายการถูกแปลในไฟล์ message ของ FE) ถอยไปใช้ชื่อใน catalog แล้วจึง `dataset_id` แถวเก่าที่ title เท่ากับชื่อ dataset และไม่มีข้อความภาษาไทยถือว่า "ไม่ได้กำหนดเอง" (`customWidgetTitle`, `components/dashboard-widget/widget-title.ts`) มิฉะนั้นผู้ใช้ภาษาไทยจะเห็นชื่อภาษาอังกฤษตลอดไป กฎฝั่ง backend (micro-data `service/widget_title.go`, migration `132_dash_widget_title_i18n`): รองรับเฉพาะ locale `en` และ `th`; ต้องมี `en` เมื่อมีการให้ title ใดๆ; ค่าถูก trim และจำกัด 255 ตัวอักษร; `null`, `{}` หรือค่าว่างจะล้าง title; คอลัมน์ `title` เดิมถูกเขียนคู่เป็น `title_i18n.en` แถวที่มีอยู่ถูก backfill เป็น `{ "en": title }`

### 1.6 Widget แบบ table: ลิงก์แถวและ dataset slow-moving

Widget รูป table เปิดเอกสารต้นทางได้ มีสองกลไก ทั้งสองแก้ใน frontend (micro-data ส่งแค่ id — `components/dashboard-widget/table-row-link.ts`):

- **ลิงก์ทั้งแถว** (`docHref`) สำหรับ dataset ใน map ขนาดเล็ก (`components/dashboard-widget/table-row-link.ts`) โดยใช้คอลัมน์ `id` ที่ซ่อนอยู่: `document.pr-table`, `document.pr-sent-back`, `document.pr-rejected`, `document.po-sent-back`, `document.po-rejected`, `document.sr-sent-back`, `document.sr-rejected`, `document.sr-awaiting-approval`, `document.sr-awaiting-issue`, `procurement.slowest-pr-approvals`, `procurement.slowest-po-approvals`, `procurement.po-expected-deliveries`, `procurement.po-overdue`, `procurement.po-partially-received`, `procurement.po-over-received`, `procurement.pr-awaiting-po`, `workflow.my-pending-pr`, `inventory.physical-count-by-location` dataset `ranked` ของเอกสารที่พก id มาใน extras ของแถวก็คลิกได้เช่นกันเมื่อวาดเป็นตาราง (converter ยก id ขึ้นเป็นคอลัมน์ที่ซ่อน)
- **ลิงก์ระดับเซลล์** (`cellDocHref`, 2026-10-22) สำหรับคอลัมน์ที่มี `link { doc_type, doc_id, title? }`: เซลล์ลิงก์ไปยังเอกสารที่ระบุโดยอีกสองคอลัมน์ ประเภทที่ map: `good_received_note` → `/procurement/goods-receive-note/{id}`, `credit_note` → `/procurement/credit-note/{id}`, `store_requisition` → `/store-operation/store-requisition/{id}`, `stock_in` / `stock_out` → `/inventory-management/inventory-adjustment/{id}?type=stock-in|stock-out` ประเภทอื่นแสดงเป็นข้อความธรรมดา

`inventory.slow-moving` (micro-data `service/dashboard/slow_moving.go`, shape `table`, group `inventory`) แสดง **หนึ่งแถวต่อสินค้าทั้ง BU** ของสินค้าที่สต๊อกไม่เคลื่อนไหวอย่างน้อย N วัน เรียงมูลค่าสูงสุดก่อน Params: `days` (30 / 60 / 90 / 180, ค่าเริ่มต้น 30), `limit` (10 / 20 / 50 / 100, ค่าเริ่มต้น 20) และ `calculation_method` ที่ context ฉีดให้จาก BU (`fifo`, `average`, `average_per_location`) ส่งให้ SQL function `f_inventory_slow_moving_product` "เคลื่อนไหว" = เอกสารจริงใดๆ (RC, CN, SR, SI, SO, EOP-IN, EOP-OUT) ที่ location ใดก็ได้ ตามวันที่เอกสาร; ยอดยกมาตอนเปิด/ปิดงวดไม่นับ; "slow" = การเคลื่อนไหวล่าสุดเมื่อหรือก่อนวันนี้ − N (Asia/Bangkok) หรือไม่เคยเคลื่อนไหว คอลัมน์: Product ID, Product, Last Active, Type (ลิงก์ระดับเซลล์ไปยังเอกสารล่าสุด), Idle (วัน), On Hand, Unit, Amount รายงานที่ตรงกันคือ Slow Moving Report (ดู [reporting-audit/report](/th/inventory/reporting-audit/report)) สิ่งที่เปลี่ยนใน micro-data เพิ่มเติม: dashboard ฝั่ง inventory ตอนนี้ไม่รวมเอกสารที่ void (`cadf401`, 2026-10-01) และ dataset รับ `@calculation_method` ของ BU หรือค่า `@bu_config:<key>` เป็น source parameter ได้

### 1.7 สิ่งที่การ์ดบอกเรื่องตัวเลขของตัวเอง (2026-11-18 "honest widgets")

ส่วนประกอบของการ์ดบอกตรงกับที่คำนวณจริง แทนที่จะเดาหรือประมาณ (`components/dashboard-widget/dashboard-widget-grid.tsx`, `widget-labels.ts`; micro-data `service/dashboard/delta.go` `delta_kind`, `service/dashboard/dimension.go`):

| ส่วนประกอบ | พฤติกรรม |
|---|---|
| บรรทัดเทียบใต้ตัวเลข KPI | คำบรรยายตาม `meta.delta_kind` ของ backend: `aged` (การ์ดเอกสารค้าง) — "ค้างเกิน N วัน N ใบ" (`params.aging_days`, default 7; เป็น **ส่วนหนึ่ง**ของตัวเลขหลัก ไม่ใช่ค่างวดก่อน และบรรทัดหายไปเมื่อไม่มีใบค้างนาน); `previous_window` — เทียบช่วงก่อนหน้าที่ยาวเท่ากัน; `compare_period` — เทียบกับงวดที่เลือกใน `compare_to` (token แปลตาม locale); ไม่มี — คำบรรยายกลางเดิม ผลต่างเป็นศูนย์**ไม่แสดงบรรทัดเลย** บรรทัดนี้อยู่แถวเดียวเสมอ (`h-4`, ไม่ห่อบรรทัด) |
| สกุลเงิน | ยอดเงินทุกตัวเป็น **สกุลหลักของ BU** (unit token `currency`); คำต่อท้ายตัวเลขบน KPI/gauge คือรหัสสกุลของ BU จากโปรไฟล์ (`useBaseCurrencyCode`, เช่น `THB`) ไม่ใช่ `฿` ที่ล็อกตาย — BU ที่ไม่รู้สกุลจะไม่พิมพ์รหัส กราฟ/ตารางยอดเงินแสดงรหัสสกุลเป็น badge ข้างชื่อการ์ดด้วย unit `"฿"` แบบเก่ายังรับไว้ |
| ทศนิยมของเงิน | KPI/gauge ที่ unit เป็นเงินแสดง **2 ตำแหน่ง**เมื่อผู้ใช้ยังไม่ตั้ง `decimals` เอง; ผลต่างในบรรทัดเทียบปัดแบบเดียวกัน คอลัมน์ตาราง type `currency` แสดง 2 ตำแหน่งเท่ากันทุกแถว |
| หัวคอลัมน์และแกน | หัวคอลัมน์และชื่อแกนมาจาก `meta.dimension`/`meta.series_dimension` ("สถานะ", "ผู้ขาย", …) แทนหัวกลาง "รายการ"; ค่าสถานะและความสำคัญแปลเป็นชื่อตาม locale; หัวคอลัมน์ค่าของตารางบอกหน่วย ("ยอดเงิน (THB)") |
| เปอร์เซ็นต์ | unit `percent` (micro-data `UnitPercent` สัดส่วน 0–100 เช่น ส่งของตรงเวลา) แสดงเป็นเปอร์เซ็นต์; gauge ที่ไม่ได้ตั้ง `display.max` ใช้ scale คงที่ 0–100 แทนการประมาณ (`gaugeRange`, `widget-display.ts`) |
| ไม่มีค่า | KPI หรือ gauge ที่ข้อมูลเป็น `{ value: null }` แสดงการ์ด "ไม่มีข้อมูล" (`isNoValueScalar`, `types/dashboard-widget.ts`) ไม่ใช่ 0 หรือ 0% |
| ส่วนหัวการ์ด | `description` ของ dataset (โน้ตสำหรับคนตั้งค่า เช่น "(proxy)") ย้ายไปหลังไอคอน ⓘ; widget `document.*` ที่กรองตามสถานะเปลี่ยนไอคอนเป็น tile สถานะ workflow |


### 1.8 Dataset ที่เพิ่มเมื่อ 2026-12-01

micro-data `9a4fdaa`, `ca7e3ac` และ `7b7370a` (merge เป็น `656e6af`) เพิ่ม entry ในแคตตาล็อกดังนี้ ฝั่ง frontend ใส่ป้ายชื่อใน `messages/{en,th}.json` และ `widget-labels.ts` (FE `368559ae`, `6fa1dd82`, `41582172`):

| Dataset id | Shape | นับอะไร |
|---|---|---|
| `document.sr-awaiting-issue` | `table` | SR ที่อนุมัติแล้วและรอจ่ายของ คลิกแถวเพื่อเปิด SR (ลิงก์ทั้งแถว) |
| `document.sr-awaiting-issue-count` | `scalar` | จำนวน SR ชุดเดียวกัน |
| `inventory.physical-count-incomplete-locations` | `scalar` | คลังที่อยู่ในการตรวจนับซึ่งการนับของงวดสินค้าคงคลังปัจจุบันยังไม่เสร็จ — ยังไม่เริ่มหรือกำลังนับ |
| `inventory.physical-count-completed-locations` | `scalar` | คลังชุดเดียวกันที่นับเสร็จแล้ว **กฎเปลี่ยน (`7b7370a`):** ตอนนี้ใช้กฎงวดปัจจุบันเดียวกับ `-incomplete-locations` — คลังที่อยู่ในการตรวจนับคือคลังที่ active ไม่ใช่ `direct` และ `physical_count_type = yes` — ดังนั้น **เสร็จ + ยังไม่เสร็จ = จำนวนคลังในการตรวจนับ** ก่อนหน้านี้ ตัวนับเสร็จนับคลังที่ **สถานะของใบนับล่าสุด** เป็น `completed` และ tile ที่ค้างนับนับจากเอกสาร จึงอาจแสดง 0 ทั้งที่ยังมีคลังต้องนับ |
| `inventory.value-total` / `inventory.value-by-category` | `scalar` / `categorical` | มูลค่าสินค้าคงคลังรวม และแยกตามหมวด |
| `inventory.consumption-by-category` | `categorical` | มูลค่าการใช้แยกตามหมวด |
| `inventory.uncommitted-docs` / `inventory.uncommitted-docs-by-type` | `scalar` / `categorical` | เอกสารที่ยังไม่ commit กราฟแยกชนิดใช้ dimension ใหม่ `document_type` (GRN draft/saved, Stock In, Stock Out, SR และ CN ที่ draft/in_progress) |
| `procurement.po-on-time-delivery`, `procurement.po-order-completeness` | `scalar`, unit `percent` | ผลการส่งของเป็นค่า 0–100 |
| `procurement.spend-vs-budget` | `scalar`, unit `percent`, param `calculation_method` (ใหม่ 2026-12-07, micro-data `9561da8`; FE `794fb460`) | **Actual Spend vs Budget** — ยอดรับเข้าของ **ปีบัญชี GL** ปัจจุบันเทียบเป็นสัดส่วนของงบปีนั้น ปี = ปีบัญชี GL ที่ครอบวันนี้ (`tb_gl_period` งวด 1–12, Asia/Bangkok; ไม่ใช้งวด inventory เพราะปีบัญชี GL กับ inventory อาจต่างกัน) ยอดจริง = GRN ที่ `committed` (หรือ `saved` แล้วเมื่อ BU ใช้ต้นทุน `average` / `average_per_location`) บวก Stock In ที่ `completed` ลงวันที่ในปีนั้น มูลค่า GRN = net หลังส่วนลดก่อนภาษี สกุลเงินหลัก; ไม่รวม location แบบ consignment งบ = งบ **ทั้งปี** (ไม่ใช่สะสมถึงวันนี้) ของ revision สูงสุดที่มีบรรทัด เฉพาะบรรทัดของบัญชีที่ใบรับลงได้ (mapping `grn` ของ GL + บัญชี `inventory` / `direct` ของสินค้า) ไม่มีปี GL หรือไม่มีงบในบัญชีเหล่านั้น = `null` (การ์ดแสดง *ไม่มีข้อมูล* ไม่ใช่ 0% หรือ ∞) การ์ด KPI วาดเป็น **แถบแนวนอน** พร้อม "N% of total budget used" (`SHARE_BAR_CAPTION`, FE `82029850`); เกิน 100% แถบเต็มและเป็นสีแดง ตัวเลขบอกว่าเกินเท่าไร; KPI `percent` อื่นยังเป็นตัวเลขธรรมดา |
| `procurement.purchasing-by-vendor.fiscal-ytd` | `categorical` (vendor) | มูลค่า PO ต่อผู้ขายตั้งแต่ต้นปีการเงินถึงปัจจุบัน ตามวันที่สั่ง ค่าเริ่มต้น 5 แถว ส่วน `procurement.po-by-vendor-top` ยังเป็นยอดตลอดกาล |

ใน `7b7370a` ยังมี: `purchasing-by-department` ใส่ป้าย `no_pr` (แสดงเป็น "ไม่ระบุ (PO ที่ไม่ได้มาจาก PR)") ให้บรรทัด PO ที่ไม่มี PR อยู่เบื้องหลัง แทน `unknown`; PR ที่ไม่มีแผนกยังเป็น `unknown`

**กลุ่มผู้ใช้**

- **ผู้ใช้ที่เข้าระบบทุกคน** — ทุก operator สร้าง workspace ของตัวเองต่อ business unit ไม่มี layout ตายตัว workspace เริ่มว่างเปล่าและเติบโตเมื่อผู้ใช้ปักหมุด widget
- **นักพัฒนา** — compositing layer คือ `dashboard-component.tsx`; การ render card คือ `SortableWidgetItem` → `WidgetRouter` (`components/dashboard-widget/dashboard-widget-grid.tsx`)

## 2. Tile และการ Drill-down

Widget Workspace ไม่มีชุด tile ตายตัว — กริดเป็น dynamic ทั้งหมดและเป็นส่วนตัวของผู้ใช้แต่ละคน:

| Widget Card | แหล่งข้อมูล | เพิ่มผ่าน |
|---|---|---|
| Dataset ที่ปักหมุดใดก็ได้ (6 shape) | `GET /api/{bu}/dashboard-lab/widgets/{widget_id}/data?scope=personal` — micro-data โหลด `dataset_id` + `params` ที่เก็บไว้ของ widget และคืน `{ meta, data }` | picker "+ Add widget" (+ dialog param เมื่อ dataset มี params) |
| Card status-group | `POST /api/{bu}/dashboard-lab/datasets/document.{doc}-by-status` พร้อม `{ params: { time_range, owner_visibility } }` | picker "+ Add widget" → "PR/PO/SR summary (status pipeline)" |
| Dataset shape `table` (เช่น `document.pr-table`) | Row มีคอลัมน์ `id` ที่ซ่อนอยู่ (`TableColumn.type = "id"`, micro-data `dbfde10`) ทำให้คลิก row เปิดเอกสารได้ (`3bd0b68f`) | picker |

สีของ tile ตาม prefix ของ dataset id (`inventory.*` → Inventory Management ที่เหลือ Procurement) ผ่าน `inferModuleName` / `inferSubTile` ใน `components/dashboard-widget/widget-shape.ts`

## 3. คำถามที่พบบ่อย

| คำถาม | คำตอบ |
|---|---|
| ทำไมหน้าแสดง greeting แทนที่จะเป็น tile? | Workspace โหลดรายการ widget ที่บันทึกไว้ของผู้ใช้ — ถ้าว่างจะแสดง empty-state เพิ่ม widget อย่างน้อยหนึ่งรายการผ่าน picker "+ Add widget" |
| dataset ที่ใช้ได้มาจากไหน? | pop up AddWidgetDialog query `GET /api/{bu}/dashboard-lab/datasets` (`hooks/use-dashboard-dataset.ts`, `CACHE_STATIC`) — registry ที่ code-registered ใน `micro-data/service/dashboard/registry.go` ดู [system-config/dashboard-dataset](/th/inventory/system-config/dashboard-dataset) |
| ทำไมฉันเพิ่ม dataset เดิมได้สองครั้ง? | เฉพาะ dataset ที่**มี** parameter เท่านั้นที่ปักหมุดได้มากกว่าหนึ่งครั้ง; dataset ไม่มี parameter ที่ปักหมุดแล้วถูกยกเว้นจาก picker (`excludeIds`) |
| ทำไมปุ่มประเภทกราฟหายไปบน card? | มี render ให้เลือกแค่ตัวเดียวสำหรับ shape นั้นหลัง intersect `supported_renders` กับ card ฝั่ง frontend (เช่น `table`) |
| ทำไมสลับเป็น gauge/pie แล้วล้มเหลว? | micro-data ปฏิเสธ render สำหรับ shape ของ dataset นั้น (400, `validateRender`); list ถูก fetch ใหม่และ card กลับเป็นเดิม |
| ฉันสามารถ reset layout ไปยังค่าเริ่มต้นได้ไหม? | ยังไม่เปิดให้ใช้ใน UI ไม่มีตาราง default-layout (`tb_dashboard_personal_widget` ไม่มีแนวคิด seed — กริดของผู้ใช้แต่ละคนเริ่มต้นว่างเปล่า) |
| ทำไม drag-and-drop บางครั้ง revert? | การเรียงใหม่เป็นแบบ optimistic — TanStack Query cache อัปเดตทันที จากนั้น PATCH หนึ่งครั้งต่อ widget ที่ย้าย ถ้า PATCH ล้มเหลวจะแสดง toast error; cache ไม่ revert อัตโนมัติสำหรับการเรียงใหม่ (การสลับประเภทและการเปลี่ยน time-range ของ group จะ invalidate เมื่อ error) |
| ทำไม widget ที่ฉันปักหมุดใน BU อื่นไม่แสดงที่นี่? | Widget เก็บใน tenant schema ของ BU และ dataset resolve ต่อ BU; widget ที่ dataset 404 ใน BU ปัจจุบันถูกตัดออกจากกริดเงียบๆ (filter `renderable`) ส่วนความล้มเหลวอื่นตรงข้ามกัน — การ์ดยังอยู่และแสดงการ์ด error พร้อมปุ่มลองใหม่ (§1) |
| `order_index` เก็บที่ไหน? | บน row `tb_dashboard_personal_widget` เพิ่มทีละ 10 ต่อ slot |

## 4. การแก้ปัญหา

| อาการ | สาเหตุ | การดำเนินการ |
|---|---|---|
| ทั้งหน้าแสดง load error / dashboard ทุกอัน 401 | การเรียก gateway → micro-data ไม่มี `x-internal-token` (`INTERNAL_RPC_SECRET` ไม่ตรงกันระหว่าง service) | Ops: ทำให้ `INTERNAL_RPC_SECRET` ตรงกันระหว่าง backend-gateway และ micro-data (`c94a625ed`) |
| `GET /api/me/dashboard-widgets?bu_code=` คืน 500 | ฝั่ง backend (ดู `routes/dashboard/CLAUDE.md` ใน repo frontend — reproduce ได้ทั้งตรงและผ่าน proxy) | รายงานทีม backend; หน้า degrade เป็น error banner |
| Workspace โหลดแต่ไม่แสดง widget | ผู้ใช้ยังไม่มี widget ที่บันทึกไว้ | คลิก "+ Add widget" เพื่อปักหมุด dataset อย่างน้อยหนึ่งรายการ |
| picker "+ Add widget" แสดงรายการว่าง | การ fetch catalog ล้มเหลว หรือ dataset ไม่มี parameter ที่รองรับทั้งหมดถูกปักหมุดแล้ว | ตรวจ `GET /api/{bu}/dashboard-lab/datasets`; dataset ที่มี parameter ยังเพิ่มได้ |
| KPI หรือ gauge แสดง "ไม่มีข้อมูล" | dataset ตอบ `{ value: null }` (ไม่มีอะไรให้วัด เช่น ไม่มีการส่งของในช่วงเวลานั้น) — แสดงเป็น "ไม่มีข้อมูล" ไม่ใช่ 0% | ขยายช่วงเวลา หรือตรวจเอกสารต้นทาง |
| Card ค้างเป็น skeleton | Card ยังไม่เข้า viewport (lazy load) หรือ data query ยัง pending | Scroll ไปหา; ตรวจการเรียก `dashboard-lab/widgets/{id}/data` ต่อ widget |
| Card แสดง "โหลดไม่สำเร็จ" พร้อมปุ่มลองใหม่ | data query ล้มเหลวด้วย error ที่ไม่ใช่ 404 (500 / เครือข่าย / param ไม่ผ่าน) | กดลองใหม่; ถ้ายังเป็นเช่นเดิม ตรวจ response ของ `dashboard-lab/widgets/{id}/data` เพื่อหาสาเหตุ |
| Gauge แสดง scale แปลกๆ | ไม่ได้ตั้ง `display.max` — frontend ประมาณค่า max แบบปัดเศษที่สูงกว่าค่าปัจจุบัน (`gaugeRange()`, `isEstimated`) ยกเว้น gauge ที่เป็น `percent` ซึ่งใช้ 0–100 เสมอ | ตั้ง `max` (และ `min`) ใน dialog gear |
| Save ใน dialog gear ล้มเหลวด้วย 400 | `display` เกิน 8 KB หรือ `params` ไม่ผ่านการ validate param ของ dataset | ลดขนาด display object; ตรวจ `params` กับ descriptor ของ dataset |
| Drag-and-drop ไม่ทำงาน | Pointer เลื่อนน้อยกว่า 6 px ก่อน release (activation constraint) | กดแล้วลากอย่างน้อย 6 px ก่อน release |
| ลำดับ revert หลัง refresh | PATCH request ล้มเหลว | ตรวจ browser console สำหรับ toast error; backend validate `order_index` (ต้อง ≥ 0) |

---

## 5. แหล่งข้อมูล (Dev)

การเรียก personal-widget ทั้งหมดพก `?bu_code=` เพราะ row อยู่ใน tenant schema ของ BU ที่เลือก (`routes/dashboard/use-my-dashboard-widgets.ts`)

- **รายการ widget ที่บันทึกไว้** — `GET /api/me/dashboard-widgets?bu_code=` → `{ items: WidgetConfig[], count }` Hook: `useMyDashboardWidgets` (`CACHE_DYNAMIC`)
- **ค่าของ widget** — `GET /api/{bu}/dashboard-lab/widgets/{widget_id}/data?scope=personal` → `{ meta, data }` (gateway `dashboard-lab.controller.ts` `widgetData`, micro-data `/api/dashboard-lab/widgets/{id}/data`; `scope` default เป็น `bu`) Query options: `myDashboardWidgetDataQueryOptions(buCode, widgetId, enabled)` — `enabled` เปลี่ยนเมื่อ card อยู่ในสายตา Bruno: `_uncategorized/dashboard-lab/GET-widget-data-dashboard-lab.bru`
- **Dataset catalog** — `GET /api/{bu}/dashboard-lab/datasets` → `{ items: DashboardDataset[], count }` พร้อม descriptor `params[]` และ `supported_renders[]` ต่อ dataset (`6dfe58992`) Hook: `useDashboardDatasets` (`CACHE_STATIC`) Bruno: `GET-list-dashboard-lab.bru`
- **Preview / tile ของ group** — `POST /api/{bu}/dashboard-lab/datasets/{dataset_id}` พร้อม `{ params }` → `{ meta, data }` Hook: `useDashboardDatasetPreview` Bruno: `POST-preview-dashboard-lab.bru`
- **สร้าง widget** — `POST /api/me/dashboard-widgets?bu_code=` พร้อม `{ dataset_id, widget_type, title?, title_i18n?, order_index?, params?, display? }` → `{ id }` (201); หน้าปรับแต่งของ AddWidgetDialog ส่ง `title` + `title_i18n` เฉพาะเมื่อผู้ใช้ตั้งชื่อเอง ส่วน preset status-group ถูกสร้างด้วย `title` = ชื่อ preset และ params คงที่ Hook: `useCreateMyDashboardWidget`
- **อัปเดต widget** — `PATCH /api/me/dashboard-widgets/{id}?bu_code=` พร้อมฟิลด์ใดก็ได้ใน `{ title, title_i18n, order_index, params, widget_type, display }` — `params` และ `display` **แทนที่**ทั้ง object (ไม่ merge); `widget_type` ถูก validate กับ shape ของ dataset (400) Hook: `useUpdateMyDashboardWidget` Bruno: `_uncategorized/dashboard-widgets/PATCH-update-dashboard-widgets-dashboard-widgets.bru`
- **เรียงใหม่แบบ bulk** — `PATCH /api/me/dashboard-widgets/reorder?bu_code=` พร้อม `{ items: [{ id, order_index }] }` (atomic, micro-data `PersonalReorder` ใน transaction เดียว) — มีบน gateway และใน Bruno (`PATCH-reorder-dashboard-widgets-dashboard-widgets.bru` เปลี่ยนชื่อจาก `PATCH-reorder-dashboard-widgets.bru` ใน Bruno `758dca4`) แต่หน้านี้ปัจจุบันยิง `PATCH /{id}` หนึ่งครั้งต่อ widget ที่ย้ายแทน
- **ลบ widget** — `DELETE /api/me/dashboard-widgets/{id}?bu_code=` (soft delete) Hook: `useDeleteMyDashboardWidget`
- **ทางเลือกแบบรวม (หน้านี้ไม่ใช้)** — `GET /api/{bu}/dashboard-widgets/me` คืน list ส่วนตัวเดียวกันพร้อม `{ meta, data }` แนบต่อรายการใน round-trip เดียว (`system-widgets.controller.ts` `@Get('me')`); ไม่มีผู้เรียกฝั่ง frontend
- **ตาราง backend:** `tb_dashboard_personal_widget` (tenant schema) — `id`, `user_id`, `dataset_id` (VarChar 100), `widget_type` (`enum_dashboard_widget_type`), `title`, `order_index` (default 0), `params` (JSONB), `display` (JSONB เพิ่มโดย `20260907143700_add_dashboard_widget_display` / micro-data `130_dash_widget_display.up.sql` ใช้ `IF NOT EXISTS` ทั้งสองฝั่งเพื่อให้ migration ทางไหนรันก่อนก็ได้), `doc_version`, คอลัมน์ audit มาตรฐาน; index `[user_id, deleted_at]` ให้บริการโดย **micro-data** (`controller/dashboard_controller.go` → `service/widget_service.go` → `db/widget_repo.go`) หน้าด่านโดย `DashboardPersonalWidgetsController` ของ `backend-gateway` (`api/me/dashboard-widgets`, `KeycloakGuard` + `x-app-id`) ซึ่ง service `fetch` ไปที่ `http://DATASET_SERVICE_HOST:DATASET_SERVICE_HTTP_PORT/api/dashboard/personal-widgets…` พร้อม header `x-internal-token` ไม่มี default/seed layout

- **BU widgets** — ดู § 1.4: `GET/POST /api/{bu}/dashboard-widgets/bu[?module=]`, `PATCH/DELETE …/bu/{id}`, `PATCH …/bu/reorder`; hooks ใน `hooks/use-bu-dashboard-widgets.ts`

## 6. จังหวะการ Refresh

- **รายการ widget** — `CACHE_DYNAMIC` (TanStack Query, staleTime 1 min) Refetch on focus; ไม่ poll
- **ข้อมูล widget** — หนึ่ง query ต่อ widget, `CACHE_DYNAMIC` เริ่มเมื่อ card เข้า viewport ครั้งแรก; การ save param/display จะ invalidate เฉพาะ data query ของ widget นั้น
- **Catalog** — `CACHE_STATIC` (registry เป็น code เปลี่ยนเฉพาะตอน deploy)
- **เรียงใหม่ / สลับ render / time-range ของ group** — optimistic cache update จากนั้น PATCH; list ถูก invalidate เมื่อ error สำหรับการสลับ render และ time-range ไม่ใช่สำหรับการเรียงใหม่

## 7. โมดูลที่เกี่ยวข้อง

- [reporting-audit/widget](/th/inventory/reporting-audit/widget) — เอกสาร data-model สำหรับตาราง widget (BU + personal), endpoint ของ micro-data, กฎการ validate
- [system-config/dashboard-dataset](/th/inventory/system-config/dashboard-dataset) — dataset catalog ที่ code-registered ซึ่งเติมข้อมูลให้ picker
- [purchase-request/my-approval](/th/inventory/purchase-request/my-approval) — approval inbox ที่ live จริง (`/procurement/approval`); preset "mine" ของ status-group คือสิ่งที่ใกล้เคียงที่สุดบน dashboard
- [dashboard/my-pending](/th/inventory/dashboard/my-pending), [dashboard/my-approval](/th/inventory/dashboard/my-approval), [dashboard/pr](/th/inventory/dashboard/pr), [dashboard/main](/th/inventory/dashboard/main) — **ข้อมูลเชิงประวัติศาสตร์เท่านั้น**; ไฟล์ demo ถูกลบเมื่อ 2026-06-27 ไม่เคยถูก route

## 8. แหล่งข้อมูลอ้างอิง

- **Route:** `../carmen-frontend/routes/dashboard/dashboard.route.tsx`
- **Composition:** `../carmen-frontend/routes/dashboard/dashboard-component.tsx` (กริด, dnd, ชุด lazy visibility, handler add/config/type-switch)
- **Card และ helper:** `routes/dashboard/status-group.ts` + `status-group-card.tsx`; `components/dashboard-widget/sortable-widget-item.tsx` (drag handle, dropdown render, gear, delete, การ์ด error), `add-widget-dialog.tsx` (picker สองหน้า) + `widget-config-form.tsx` + `use-widget-config-state.ts` + `widget-lookup-field.tsx` (param จากรายการของ BU) + `widget-sample-thumb.tsx`/`widget-sample-data.ts` (รูปตัวอย่างในแกลเลอรี) + `widget-module.ts` (การจัดกลุ่มหมวดในแกลเลอรี), `bu-widget-section.tsx`, `widget-config-dialog.tsx` + `widget-param-fields.tsx` + `widget-display-fields.tsx`, `widget-shape.ts`, `widget-title.ts` + `use-widget-title.ts`, `table-row-link.ts`, `widget-display.ts` (ขนาดกริด, ตัวเลือกต่อชนิด, gauge range, thresholds), `widget-labels.ts` (ป้าย dimension/unit/สกุลเงิน), `render-support.ts` (shape ↔ render, กฎแกนเวลา), `dashboard-widget-grid.tsx` (`WidgetRouter`, card, `LazyWidget`, คำบรรยายบรรทัดเทียบ)
- **Hooks:** `routes/dashboard/use-my-dashboard-widgets.ts` (ย้ายออกจาก `hooks/` เมื่อ 2026-08-28, `0d9757f3`), `hooks/use-dashboard-dataset.ts`
- **Types:** `types/dashboard-widget.ts` (`WidgetConfig`, `WidgetDisplay`, `DatasetParam`, `TableColumn`, shape guard), `types/dashboard-dataset.ts` (`supported_renders`)
- **API constants:** `constant/api-endpoints.ts` → `MY_DASHBOARD_WIDGETS`, `MY_DASHBOARD_WIDGET_BY_ID`, `DASHBOARD_LAB_DATASETS`, `DASHBOARD_LAB_DATASET_EXEC`, `DASHBOARD_LAB_WIDGET_DATA`
- **Gateway:** `../carmen-turborepo-backend/apps/backend-gateway/src/application/dashboard-widgets/dashboard-personal-widgets.controller.ts` + `.service.ts` (HTTP proxy, `x-internal-token`), `swagger/response.ts` (`WidgetUpdateRequestDto.widget_type`/`display`), `dashboard-lab/dashboard-lab.controller.ts` (`GET widgets/:widget_id/data`)
- **micro-data:** `../micro-data/controller/dashboard_controller.go`, `service/widget_service.go` (`validateRender`, `validateDisplay`, cap 8 KB), `service/dashboard/dashboard.go` (`SupportedRenders`), `service/dashboard/lab.go` (catalog พร้อม `params`/`supported_renders`), `service/dashboard/delta.go` (`delta_kind` ที่อยู่เบื้องหลังคำบรรยายใน §1.7), `service/dashboard/dimension.go` (token มิติที่อยู่เบื้องหลังหัวการ์ด/แกน), `service/dashboard/document.go` (dataset `document.*`, row ตารางพร้อม `id`), `model/dashboard.go`, `migrations/tenant/130_dash_widget_display.up.sql`
- **Prisma:** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `tb_dashboard_personal_widget`, `tb_dashboard_bu_widget`, `tb_dashboard_bu_widget_deploy` (`:7040`), `enum_dashboard_widget_type`; migration `20260907143700_add_dashboard_widget_display`
- **Bruno:** `../carmen-turborepo-backend-bruno/collections/carmen-inventory/_uncategorized/dashboard-lab/*`, `_uncategorized/dashboard-widgets/*` (`GET-me`, `PATCH-reorder-dashboard-widgets-dashboard-widgets`, `PATCH-update`, `POST-create`, `GET-module-config`)
- **Backend design (ประวัติศาสตร์):** `../carmen-turborepo-backend/docs/superpowers/archive/widget/2026-05-12-widget-backend-design.md`
