---
title: รายงาน (Report)
description: pipeline รายงาน — แคตตาล็อก template ของ Backstage (รายงานแบบรายการ + print form), print-viewer ต่อเอกสาร, QR / ชื่อไฟล์ / revision ท้ายกระดาษ, ฟังก์ชันรายงาน tenant 169–177 และตาราง job ที่ยังไม่มีข้อมูล
published: true
date: 2026-12-09T12:00:00.000Z
tags: reporting-audit, report, configuration, carmen-software
editor: markdown
dateCreated: 2026-05-16T08:00:00.000Z
---

# รายงาน (Report)

> **At a Glance**
> **เจ้าของ:** Backstage admin (template) + BU admin (เลือก print form ใน Default Setting) &nbsp;·&nbsp; **ตาราง:** `tb_report_template` (Backstage schema — รายงานแบบรายการ **และ** print form, `template_type` + `is_default`), `tb_report_job` (tenant — มีอยู่จริงแต่ไม่มีข้อมูล) &nbsp;·&nbsp; **หายไปแล้ว:** `tb_print_template_mapping` (ลบเมื่อ 2026-07-23), `tb_report_schedule` (ตายแล้ว) &nbsp;·&nbsp; **ใช้โดย:** รายการรายงาน ("Run"), ทุกปุ่ม "Print" (endpoint `print-viewer` ต่อเอกสาร 11 ตัว), อีเมล PO/RFP พร้อม PDF, การ fire ตามเวลา — ไม่มีเส้นทางใดเขียนแถว job เลย

![รายงาน (Report) screen](/screenshots/reporting-audit/report.png)

## สถานะการทำงานจริง (ตรวจสอบซ้ำเมื่อ 2026-12-02)

การเปลี่ยนแปลงตั้งแต่ 2026-10-27 (SQL รายงานของ tenant `packages/prisma-shared-schema-backstage/migrations/tenant/169`–`177`, BE `70d0e279f`..`894bf1ff9` ช่วง 2026-10-28 ถึง 2026-11-16; micro-report `efab7a29a..65fb790b3`):

1. **รายงานแบบรายการใหม่** ที่มีฟังก์ชัน tenant ของตัวเอง: Requisition Cost Summary (169), Expired Items (172), Price List Comparison by Product (177) ส่วน Recipe Card (170 แก้การปัดเศษใน 176) และ Material Consumption (173) ก็อ่านจากฟังก์ชันใหม่เช่นกัน รายละเอียดแต่ละตัวอยู่ที่ § 5.5
2. **Recipe Card เป็น print form ได้ด้วย** นอกจากรายงานแบบรายการแล้ว ยัง seed `Recipe Card Report Landscape` และ `Recipe Card Report Portrait` เป็น template แบบ `form` ใน `report_group` `Recipe` ปุ่ม Print ในหน้าสูตรพิมพ์ด้วย print form ของ Recipe ที่ BU เลือก หรือใช้ Portrait ถ้า BU ยังไม่ได้เลือก (§ 5.5.2)
3. **ตัวเลขในรายงานเดิมเปลี่ยน** (§ 5.6): Inventory Balance ของ BU ที่คิดต้นทุนแบบ average ใช้ค่าเฉลี่ยของงวดที่อ่าน (171) ใบรับเข้า/จ่ายออกที่ถูก void หักล้างเป็นศูนย์ในวันของเอกสารเองใน Inventory Balance, Stock Card, Monthly Inventory Movement และ Slow Moving (174) ส่วน Receiving Detail, PR Detail, PO Detail และ Credit Note Detail พิมพ์เป็นสกุลเงินหลักของ BU (175)
4. **ผลการพิมพ์** (§ 1.7): QR code ในที่ว่างของเอกสารที่พิมพ์ใบเดียว, ไฟล์ที่บันทึกตั้งชื่อตามรายงาน (ไม่ใช่ `1.pdf`), รายงานว่างยังพิมพ์หัวคอลัมน์ และป้าย `Rev. major.minor` สีเทาต่อจากวันที่พิมพ์ นอกจากนี้ micro-report อ่านทะเบียนรายงานใหม่ทุกนาที template ที่เพิ่ง seed จึงเปิดได้โดยไม่ต้อง restart

**ผลการตรวจสอบ 2026-10-27 (คงไว้)** การเปลี่ยนแปลงตั้งแต่ 2026-09-22 (micro-report `c9ebf77..origin/main`, FE `0713cbc9..391062b5`, backend `ef4d6f08f..c9d788829`):

1. **Export data (CSV)** action ที่สองถัดจาก Run: `POST /api/{bu}/reports/export { template_id, filters }` → micro-report `POST /api/{bu}/report/export` map dataset ของ template ผ่าน **Export XML** (`tb_report_template.export_xml`) เป็น CSV แบบ UTF-8 with BOM (§ 1.4)
2. **สวิตช์ต่อ template และ availability** `allow_run` (ค่าเริ่มต้นเปิด) และ `allow_export` (ค่าเริ่มต้นปิด) บน template กำหนดว่าปุ่มใดแสดงในรายการรายงาน; template ที่ถูกปฏิเสธสำหรับ BU จะตอบ **403 `REPORT_TEMPLATE_UNAVAILABLE`** พร้อม `reason` (§ 1.5)
3. **Dialog พารามิเตอร์ฉลาดขึ้น** `<Dialog Cols>`, `<Group>`, `Label=` บน control, `<TextBox>`, `<Note>`, ช่อง From-To เป็นคู่ในแถวเดียว, ความจำพารามิเตอร์ล่าสุด 30 นาทีต่อ BU/รายงาน, รายการ picker ดึงใหม่ทุกครั้งที่เปิด dialog และการค้นหา picker ฝั่ง server (§ 1.6)
4. **Template รายงานแบบรายการใหม่** ที่ seed ใน micro-report: Landed Cost Report (เปลี่ยนชื่อจาก Extra Cost Report), Monthly Inventory Movement, Slow Moving, Receiving List, Purchase Request List, Purchase Order List, Product List, Vendor List รวมถึง form Vendor Detail และ Product Category (สองตัวหลังพิมพ์จากหน้า vendor และ category) รายงานเดิมหลายตัวได้ layout ใหม่ (§ 5.3)
5. **เปลี่ยนชื่อ** schema "platform" ตอนนี้คือ "Backstage": package `prisma-shared-schema-backstage`, route ของ gateway `api-system/backstage/*` (API admin ของ report-template ยังคงเป็น `api-system/report-templates`), env `PLATFORM_*` → `BACKSTAGE_*`

**การตรวจสอบ 2026-09-22 (คงไว้)**

หน้านี้ฉบับ 2026-07-22 ยังอธิบายว่า `tb_print_template_mapping` เป็น print mapping ที่ใช้งานอยู่ platform migration `20260723120000_print_form_default` (2026-07-23) **ลบตารางนั้นทิ้งแล้ว**: default ย้ายไปอยู่บน template เอง (`tb_report_template.is_default` หนึ่งตัวต่อ `report_group` ในบรรดาแถว `template_type = 'form'` ที่ยังมีชีวิต บังคับโดย partial unique index `idx_report_template_default_per_group`), `kind` กลายเป็น `template_type` (`form` | `list`) และ group `RFQ` ถูกเปลี่ยนชื่อเป็น `RFP` request print-template-mapping ใน Bruno ถูก archive เมื่อ 2026-07-29 ("endpoint not found in gateway controllers") การ Print ไม่ผ่านคู่ resolve + viewer แบบ generic อีกต่อไป — แต่ละประเภทเอกสารมี `GET /api/{bu}/{documents}/{id}/print-viewer` ของตัวเอง (§1.2)

ไม่เปลี่ยน: flow "Run" แบบ on-demand (`report-component.tsx` → `useRunReportMutation` → `POST /api/{bu}/reports/viewer`) และทุกปุ่ม Print resolve ตรงไปยัง viewer URL; ไม่มีเส้นทางใดเรียก `generate-async` จึงไม่มีเส้นทางใดเขียนแถว `tb_report_job` — การค้นหาทั่ว frontend ที่ HEAD ยังคงไม่พบผู้เรียก `generate-async` / `job-status` เลย ดู [reporting-audit/history](/th/inventory/reporting-audit/history) และ [reporting-audit/schedule](/th/inventory/reporting-audit/schedule)

ใหม่ตั้งแต่ 2026-07-29 (ทั้งหมดอยู่ใน `micro-report` เว้นแต่ระบุไว้): export PDF สำหรับไฟล์แนบอีเมล (§1.3, 2026-09-08), รูปลายเซ็นฝังลงใน form template (2026-08-05), form template Stock In / Stock Out (`145630b`), การ resolve tenant DB ผ่าน `tb_database_pool` (2026-08-18), raw SQL `tb_inventory_period` สำหรับ lookup งวด (2026-09-16) และ internal RPC token ที่ใช้ร่วมกัน — micro-report ป้องกันทุก route ยกเว้น `/health`, `/`, `/swagger` ด้วย `GinInternalAuth` (`ffb1abf`, 2026-09-14) และ gateway/micro-business ต้องส่ง `x-internal-token` (`bb7ea9e61`, "ไม่งั้นพิมพ์เอกสารไม่ได้")

## 1. ภาพรวมและผู้ใช้งาน

เอนทิตี report คือ **pipeline การสร้างรายงาน** — การ render แบบ ad-hoc on-demand, print layout เบื้องหลังทุกปุ่ม "Print", export PDF สำหรับอีเมลขาออก และ (ในเชิงโครงสร้าง แม้จะยังไม่มีข้อมูลจริง) การ export แบบเกิดซ้ำตามเวลา มีสองตารางที่เกี่ยวข้อง บวกฐานข้อมูล scheduler ภายนอก:

- `tb_report_template` (Backstage schema) — แคตตาล็อกเดียวสำหรับทั้ง **รายงานแบบรายการ** (`template_type = 'list'`, analytical, แสดงบน `/report`) และ **print form** (`template_type = 'form'`, layout เอกสารหนึ่งแบบต่อ `report_group` เช่น `PR`, `PO`, `GRN`, `SR`, `CN`, `SI`, `SO`, `IA`, `PC`, `SC`, `RFP`) เก็บ layout (`dialog`, `content`), data binding (`source_type` + `source_name` + `source_params`, `builder_key`), `orientation`, `signature_config`, `is_default`, `export_xml`, `allow_run`, `allow_export`, `calculation_methods` ที่รองรับ, รายการ allow/deny BU และ (2026-10-08) `name`/`description` หลายภาษากับตารางประวัติเวอร์ชัน `tb_report_template_version` สร้าง/แก้บน Backstage admin (`api-system/report-templates`, สิทธิ์ Backstage `report_template.*`); แอป inventory อ่านอย่างเดียว
- `tb_report_job` (tenant) — ตาราง job/history มีอยู่จริงและเชื่อมกับ `/report/history` ถูกต้อง แต่ยืนยันแล้วว่าไม่มีการเขียนจากเส้นทาง UI ที่เข้าถึงได้เลยในปัจจุบัน

**Schedule** ของรายงานอยู่ใน service micro-cronjobs แยกต่างหาก — ดู [reporting-audit/schedule](/th/inventory/reporting-audit/schedule)

**ดูแลโดย** Backstage admin (template) BU admin เลือกว่า form ใดจะพิมพ์แต่ละประเภทเอกสารบนหน้าจอ **Default Setting** (`/system-admin/default-setting` ส่วน "Print form" ป้อนจาก `GET /api-system/report-templates/forms?perpage=-1` — เปิดให้ผู้ใช้ BU เมื่อ `685da259b`; เหลือเพียง `AppIdGuard('report-template.findAll')` บน route นั้น) **อ่านโดย** รายการรายงาน, ทุกปุ่ม Print, การส่งอีเมล PO/RFP

### 1.1 Dataset เทียบกับการ render — การแยก micro-data

การสร้างรายงานแบ่งออกเป็นสอง Go service โดยมีออบเจกต์ **`Dataset`** (columns + rows + totals + summary) เป็นสัญญาขอบเขต:

| ความรับผิดชอบ | Columns บน `tb_report_template` | เจ้าของ | หน้าที่ |
|---|---|---|---|
| **Dataset** | `source_type`, `source_name`, `source_params`, `dialog`, `view_name`, `builder_key` | **micro-data** | แก้ไข view / function / procedure, ประกอบ WHERE clause จาก filter, กระจายไปยัง BU ของ tenant, คืน `Dataset` ไม่ render อะไรทั้งนั้น |
| **Report** | `content`, `template_type`, `report_group`, `orientation`, `signature_config`, `is_default` | **micro-report** | รับผิดชอบรูปแบบ output (viewer URL / PDF), layout ของ template, default ของ form และการติดตาม job |

micro-report เรียก `POST /api/datasets/execute` ของ micro-data (`micro-report/service/dataset/client.go`) แล้ว render `Dataset` ที่ได้รับกลับมา; แถว `tb_report_template` ยังคงเก็บทั้งสองชุด column ไว้จริง

### 1.2 เส้นทาง Print (ต่อประเภทเอกสาร)

`printDocument()` ของ `lib/print-document.ts` map แต่ละ `PrintDocumentType` ไปยัง gateway endpoint เฉพาะ เช่น `GET /api/{bu}/purchase-orders/{id}/print-viewer?template_id=` — รูปแบบเดียวกันมีสำหรับ PR, GRN, SR, CN, SI (`stock-ins`), SO (`stock-outs`), IA, PC (`physical-counts`), SC (`spot-checks`) และ RFP (`request-for-pricings`); gateway controller 11 ตัวมี route `print-viewer` (Bruno `*/GET-print-to-report-*.bru`) **EOP** ไม่มี form template และไม่มี endpoint — ตั้งค่าได้ แต่พิมพ์ไม่ได้

แต่ละ endpoint รัน `print-report.helper.ts` ของ micro-business: เลือก template — `template_id` ของผู้เรียก (print form ที่ BU เลือก) เมื่อส่งมาและใช้ได้กับ group นั้น มิฉะนั้นใช้ form `is_default` ที่ `report_group` เท่ากับประเภทเอกสาร (error ถ้าไม่มี) — สร้าง payload header/detail, แนบคำบรรยายและรูปลายเซ็นที่ resolve จาก stage ของ workflow (`loadSignatureBlock()`, ผู้ลงนามสูงสุด 5 คน) แล้ว `POST http://micro-report/api/{bu}/report/viewer-with-data` พร้อม `x-internal-token` micro-report ดึงแต่ละ `Sig<N>Image` ออกจาก payload แล้ว **ฝังลงใน `PictureObject` ของ template** ก่อนเรียก FastReport viewer (`9a8e48a`, 2026-08-05 — viewer ไม่เคย hydrate คอลัมน์ `System.Byte[]` จาก JSON การ bind จึง render ว่างเปล่าเงียบ ๆ) viewer URL ถูกเปิดผ่าน `safeNavigationHref` (ปฏิเสธ `javascript:`/`data:`) สิ่งที่ micro-report เติมลงหน้าพิมพ์ระหว่างส่งไป viewer (QR, ชื่อไฟล์, ท้ายกระดาษบอก revision) อยู่ที่ § 1.7

### 1.3 export PDF สำหรับอีเมล

`POST /api/{bu}/report/export-pdf-with-data` (`904a1c6`, 2026-09-08) render เอกสารเดียวกับที่ print จะได้ แต่คืน PDF bytes ผ่าน `/api/Report/Export/Pdf` ของ viewer (`service/render/viewer_client.go` `ExportPDF()`, `ExportReportWithExternalData()`) micro-business ใช้มันเพื่อแนบ PDF เมื่อส่ง PO ให้ vendor ทางอีเมล (`1897b4fc1`) และเมื่อส่ง RFP (`2b750267e`); ทั้งคู่เขียนแถว `email_sent` ลง `tb_activity` ไม่ว่าสำเร็จหรือล้มเหลว — ดู [reporting-audit/activity](/th/inventory/reporting-audit/activity)

### 1.4 Export data (CSV ผ่าน Export XML)

| ด้าน | พฤติกรรม |
|---|---|
| ปุ่ม | "Export data" ใน dialog พารามิเตอร์ของรายงาน แสดงเฉพาะเมื่อ template `has_export` (= `allow_export` และ `export_xml` ไม่ว่าง); ป้องกันการดับเบิลคลิกด้วย ref (`d71ef5f0`) hook เดียวกัน (`hooks/use-export-report.ts`) ขับปุ่ม Print/Export บนหน้า product-category (`82e9c12d`, form Product Category Report) |
| Request | `POST /api/{bu}/reports/export` (gateway `reports.controller.ts:398`) พร้อม `{ template_id, filters }`; filter เดียวกับ Run |
| Response | `200 text/csv; charset=utf-8` (BOM), `Content-Disposition: attachment; filename="<slug>_<yyyyMMdd_HHmmss>.csv"` (นาฬิกา Asia/Bangkok), `X-Row-Count`; gateway เพิ่ม `Access-Control-Expose-Headers: Content-Disposition, X-Row-Count` เพื่อให้ SPA อ่านได้ ถ้าไม่มีแถวเลย FE แสดง info toast แทนการดาวน์โหลด |
| Error | `400 export_not_configured` (ไม่มี/ว่าง Export XML) หรือ XML ไม่ถูกต้อง; `403 REPORT_TEMPLATE_UNAVAILABLE` (`export_disabled` หรือ BU/costing-method ปฏิเสธ) |
| Mapping | `<Export FileName GroupBy?>` พร้อม key `<Sort Field Desc?>` เรียงลำดับ และ `<Column Header Field|Value|Expression Format?>`; ลำดับคอลัมน์ = ลำดับ CSV `GroupBy` ตรึงการจัดกลุ่มให้ export เป็นหนึ่งแถวต่อเอกสารไม่ว่า Group By บนหน้าจอจะเป็นอะไร; สตริงตัวเลข (รวม `NUMERIC` ที่คืนเป็นข้อความ) เรียงและพิมพ์เป็นตัวเลข; สตริง `inf`/`NaN` ที่ใช้ format ตัวเลขไม่นับเป็นตัวเลข; เซลล์ที่ขึ้นต้นด้วยอักขระสูตรจะถูกทำให้เป็นกลาง (ป้องกัน CSV formula-injection, `6cbd433`) Parser: `micro-report/service/export_xml.go` |
| ข้อมูล | row builder เดียวกับ viewer (`buildRowsForTemplate`) โดยฉีดคอลัมน์ที่คำนวณ ปล่อยวันที่เป็นค่าดิบเพื่อให้ `Format` parse ได้; เพิ่ม `GroupBy`, `BuName` และ (เมื่อ template ประกาศ) `CalculationMethod` ต่อแถว |

Template ที่ seed พร้อม Export XML ที่ HEAD: Product List, Product Category, Credit Note Detail, Purchase Order List (ไฟล์ `db/seed/report-templates/*.export.xml`); ตัวอื่นตั้งค่าได้ใน Backstage

### 1.4a Export Excel (รายงานแบบ list ในรูปแบบ Carmen, ใหม่ 2026-12-04)

export ที่สองถัดจาก CSV สำหรับ template ที่สร้างด้วย **Carmen Report Designer** (ดู [report-designer](/th/backstage/report-templates/report-designer); `IsDesigner()` และ `template_type = list`) — ไม่ต้องมี Export XML

| ด้าน | พฤติกรรม |
|---|---|
| ปุ่ม | "Export Excel" ใน dialog พารามิเตอร์ของรายงาน แสดงเฉพาะเมื่อรายการ template มี `has_excel` (= template แบบ designer **และ** `template_type = list` **และ** `RunAllowed()`; `controller/template_controller.go`, FE `report-param-dialog.tsx`, `types/report.ts` `has_excel`) ไม่ขึ้นกับ `allow_export` และ `export_xml`: Excel ถูกคุมด้วย **Run** ไม่ใช่สวิตช์ของ CSV ทำได้ทีละหนึ่ง export หรือ run (`exportInFlight` ref) |
| Request | `POST /api/{bu}/reports/export-excel` (gateway `reports.controller.ts`, operation `exportReportExcel`, BE `d7fcd7893`) → micro-report `POST /api/:buCode/report/export-excel` body `{ template_id, filters }` เหมือน CSV FE ใช้ `useExportReportMutation("excel")` จาก `hooks/use-export-report.ts` ซ้ำ |
| Response | `200` `application/vnd.openxmlformats-officedocument.spreadsheetml.sheet`, `Content-Disposition: attachment; filename="<slug>_<yyyyMMdd_HHmmss>.xlsx"` (นาฬิกา Asia/Bangkok), `X-Row-Count`; gateway เพิ่ม `Access-Control-Expose-Headers: Content-Disposition, X-Row-Count` |
| Workbook | **Sheet 1 = เลย์เอาต์รายงาน** ที่ designer renderer วาด (`render.FormatXLSX`), **sheet 2 = ข้อมูล** (แถวหลักของ dataset พร้อม `BuName`) — แถวมาจาก dataset ตรง ๆ ไม่ผ่าน mapping ของ Export XML |
| Error | `400` เมื่อ template ไม่ใช่ designer list template (`ErrExcelNotSupported`) ; `403 REPORT_TEMPLATE_UNAVAILABLE` เมื่อ BU / costing-method ปฏิเสธ หรือ `run_disabled` (`allow_run = false`); `400` เมื่อไม่มี `template_id` |

### 1.5 Availability, `allow_run` และ `allow_export`

`EnsureAvailable` รันก่อนทุก view/export template จะถูกปฏิเสธสำหรับ BU ด้วย `403 { code: "REPORT_TEMPLATE_UNAVAILABLE", reason }`:

| `reason` | สาเหตุ |
|---|---|
| `bu_denied` | BU อยู่ใน `deny_business_unit` |
| `bu_not_allowed` | `allow_business_unit` ไม่ว่างและไม่มี BU นี้ |
| `calculation_method_unsupported` | `calculation_methods` ไม่ว่างและไม่รวม costing method ของ BU (`fifo`, `average`, `average_per_location`) |
| `run_disabled` | `allow_run = false` บน template แบบ `list` สำหรับ **Run** แบบ interactive เท่านั้น (`ViewReportForUser`); form และการรันตาม schedule ไม่สนใจ |
| `export_disabled` | `allow_export = false` |

`GET /api/{bu}/reports/templates?actionable=true` (ใช้เฉพาะ `/report`) ซ่อน template ที่ไม่มีทั้ง Run และ Export; ตัวเลือกรายงานในฟอร์ม schedule เรียกโดยไม่ใส่ `actionable` จึงเห็นทั้งหมด `GET /api/{bu}/reports/templates/:template_id` คืน 200 หรือ 403 เดียวกัน (404 เมื่อไม่พบ/ไม่ active) FE map `run_disabled` / `export_disabled` ไปเป็น toast "action disabled" และ reason อื่นทั้งหมดเป็น "unavailable for this business unit" ดู [schedule](/th/inventory/reporting-audit/schedule) § 1.2 สำหรับวิธีที่การรันตาม schedule จัดการ template ที่ถูกปฏิเสธ

### 1.6 Dialog พารามิเตอร์ (XML `dialog` ของ template)

Parse ในเบราว์เซอร์ (`routes/report/list/parse-report-dialog.ts`; ฟอร์ม schedule มี parser ของตัวเอง `routes/report/schedules/parse-schedule-dialog.ts` ซึ่งทำ `<Group>` ให้แบนและรองรับ `Label=` แต่ไม่สนใจ layout)

| Element / attribute | ผล |
|---|---|
| `<Dialog Cols="n">` | จัด control เป็น `n` คอลัมน์ (สูงสุด 4, `MAX_COLS`); modal กว้างขึ้น (`sm:max-w-3xl` / `sm:max-w-5xl`) `ColSpan` บน control ขยายข้ามคอลัมน์ |
| `<Group Label?>` | กล่องที่ผู้เขียนกำหนด พร้อมหัวข้อได้; ซ้อน group ได้; ไม่มีการจับคู่ From/To อัตโนมัติภายใน |
| `Label="…"` บน control | มีผลเหนือ `<Label>` ก่อนหน้า; ค่าว่างแสดง `Name` ของ control |
| `<Lookup Name DataSource|Items+Values Multi?>` | Picker; `Multi="true"` render เป็น checkbox group และส่งค่าคั่นด้วยจุลภาค รายการตัวเลือกมาจาก `GET /api/{bu}/reports/lookups?types=` และดึงใหม่ทุกครั้งที่เปิด dialog (`staleTime 0`) |
| `<Date Name Value>` | ช่องวันที่ |
| `<TextBox Name Value Type="Number" Min>` | ข้อความอิสระ; `Type="Number"` รับจำนวนเต็ม ≥ `Min` (ค่าเริ่มต้น 1) และจำเป็นต้องกรอก (Slow Moving: `Day`) |
| `<Note Text>` | ข้อความที่ไม่ใช่ filter ใต้ช่อง; `@today` ถูกแทนด้วยวันที่วันนี้ `dd/MM/yyyy` |
| คู่ `…From` / `…To` | render ในแถวเดียวกันและเติมค่าล่วงหน้าเพื่อไม่ให้ช่วงว่าง (`6e1ee12a`) |

การค้นหาใน picker: การพิมพ์ส่ง `GET …/reports/lookups?types=<source>&search=<text>&limit=50` (debounce 150 ms) เพื่อให้เข้าถึงแถวที่เกิน 500 แถวแรกตามรหัสได้; ค่าเริ่มต้นและสูงสุดของ lookup ใน micro-report คือ **500 แถวต่อ type**, `limit` รับ 1-500, `search` เป็นการจับคู่รหัสหรือชื่อแบบไม่สนตัวพิมพ์เล็ก/ใหญ่ (ไม่ใช้กับ `period`) หน่วยความจำพารามิเตอร์: ค่าและป้ายของ picker จาก **Run** ล่าสุดถูกเก็บใน `localStorage` ต่อ BU + รายงาน เป็นเวลา **30 นาที** (`carmen.report-params:<bu>:<report>`, `report-param-memory.ts`); ถ้าหมดอายุหรืออ่าน storage ไม่ได้จะ fallback เป็นค่าเริ่มต้นเงียบ ๆ หัวรายการรายงานแสดงคำอธิบาย template ใต้ชื่อในโหมด list (`bbdfa238`) และล้างเลขหน้าเมื่อค้นหาจากหน้า 2+ (`e76637ce`)

### 1.7 สิ่งที่ micro-report เติมให้ทุกการพิมพ์

micro-report ใส่สิ่งเหล่านี้ตอนส่ง template เข้า viewer ผู้เขียน template ไม่ต้องใส่เอง

| การเปลี่ยนแปลง | ใช้กับ | พฤติกรรม | ที่มา |
|---|---|---|---|
| QR code สำหรับเปิดรายการนั้น | เอกสารที่พิมพ์ใบเดียว: form เอกสารผ่าน `viewer-with-data` (micro-business ส่งชนิดและ id ของรายการมาให้) รวมถึง Vendor Detail และ recipe card (ตัวกรอง `RecordType` / `RecordId`) | QR ขนาดประมาณ 12 มม. (44 หน่วยของรายงาน) เก็บ `<FRONTEND_BASE_URL>/qr/<type>/<id>?bu=<bu_code>` route `/qr/:type/:id` ของหน้าบ้านเปิดรายการนั้นและสลับไป BU นั้นให้ ชนิดที่รองรับ: `pr`, `po`, `grn`, `sr`, `cn`, `si`, `so`, `pc`, `sc`, `rfp`, `vendor`, `recipe` (ไม่มี `ia` ใบ Inventory Adjustment จึงไม่มี QR) วางลงที่ว่างเท่านั้น โดยไล่หาจากมุมขวาบนลงมาใน band แรกที่พิมพ์ (ReportTitle แล้ว PageHeader) ไม่มีอะไรใน template ขยับหรือขยาย | `e4cc177`, `da41893`, `service/template_qr_link.go` |
| ไม่มี QR | ไม่ได้ตั้ง `FRONTEND_BASE_URL` หรือไม่ใช่ http(s); ชนิดที่ไม่อยู่ในรายการ; id ไม่ใช่ UUID; ไม่มีมุมว่าง; PDF ที่แนบอีเมลถึงผู้ขาย (`export-pdf-with-data`) | พิมพ์ตามเดิม ไม่มี QR และไม่มี error | เดียวกัน |
| ชื่อไฟล์ | รายงานแบบรายการ (`ViewReport`) และเอกสารที่พิมพ์ (`viewer-with-data`, `export-pdf`) | ประทับชื่อ template เป็น `ReportInfo.Name` เมนู Save File → PDF/Excel/Word และ title ของ "Print from browser" จึงใช้ชื่อรายงานแทน `1.pdf` อักขระที่ใช้ในชื่อไฟล์ไม่ได้ (`/`, `\`, `:`, `*`, `?`, `"`, `<`, `>`, ขีดตั้ง, อักขระควบคุม) ถูกแทนด้วย `-` | `92c2c36`, `service/template_report_name.go` |
| ท้ายกระดาษบอก revision | ทุก template ที่ท้ายหน้ามี `Print On [Date]` รายงานแบบรายการมีครบ และ form เอกสาร 10 ตัวได้เพิ่มใน `ac99077` | `Print On [Date]   Rev. 1.2 (23/11/2026)` บอก `revision_major.revision_minor` ของ template และวันที่บันทึกล่าสุด (เวลาไทย) ป้ายเป็นสีเทา `#808080` ส่วนวันที่พิมพ์คงสีเดิมของ template ถ้าตาราง Backstage ยังไม่มีคอลัมน์ revision หรือเมื่อ `revision_major` เป็น 0 จะใช้ `<doc_version>.0` แทน และจะไม่พิมพ์อะไรเลยเมื่อ `revision_major` และ `doc_version` เป็น 0 ทั้งคู่ | `bf7aaa7`, `bc0a7eb`, `c4fdd41`, `service/template_report_revision.go` |
| รายงานว่างยังมีหัวคอลัมน์ | Menu Engineering, Material Consumption, Receiving Detail Summary by Product, Requisition Cost Summary, Expired Items, Price List Comparison | เมื่อไม่มีข้อมูล band หัวคอลัมน์ยังพิมพ์ ซ่อนเฉพาะชื่อกลุ่มบนแถว placeholder ไม่มีข้อความ "ไม่พบข้อมูล" เหมือนรายงานตัวอื่น | `df03b23` |
| อ่านทะเบียนรายงานใหม่ | ทุกรายงานแบบรายการ | micro-report สร้างทะเบียนรายงานใหม่ทุก `REPORT_REGISTRY_REFRESH_INTERVAL` (ค่าเริ่มต้น `1m`) สร้างใหม่เฉพาะเมื่อช่องที่ใช้สร้าง definition เปลี่ยน และถ้าอ่านพลาดจะใช้ชุดเดิม template ที่ seed หรือแก้ใน Backstage จึงรันได้ภายในประมาณหนึ่งนาทีโดยไม่ต้อง restart | `a878c32`, `service/report/registry.go` |

## 2. งานที่พบบ่อย

| งาน | ที่ไหน | หมายเหตุ |
|---|---|---|
| รันรายงาน on demand | `/report` → เลือกรายงาน → Run | `POST /api/{bu}/reports/viewer` — render viewer URL โดยตรง; **ไม่มีการเขียนแถว `tb_report_job`** พารามิเตอร์มาจาก `dialog` ของ template (§ 1.6, `report-param-dialog.tsx`); lookup จาก `GET .../reports/lookups` ปุ่ม Run ถูกซ่อนเมื่อ template มี `allow_run = false` |
| ดาวน์โหลดข้อมูลของรายงานเป็น CSV | `/report` → เลือกรายงาน → Export data | § 1.4; เฉพาะ template ที่มี Export XML และ `allow_export` |
| Print เอกสาร | action Print ของเอกสารใดก็ได้ | `GET /api/{bu}/{documents}/{id}/print-viewer?template_id=` → viewer URL — พฤติกรรม "ไม่มีแถว job" เหมือนกัน |
| ส่งอีเมล PO / RFP พร้อมแนบ PDF | หน้า detail ของ PO / RFP → Send email | micro-business → `export-pdf-with-data` → ไฟล์แนบ; activity `email_sent` |
| เลือกว่า form ใดจะพิมพ์แต่ละประเภทเอกสารใน BU นี้ | `/system-admin/default-setting` → Print form | dropdown หนึ่งตัวต่อ `report_group`; ว่าง = form `is_default` ของ group |
| กรองรายการรายงาน | ช่องค้นหา + filter กลุ่มรายงาน, saved view | ค้นหาแบบ server-side; filter กลุ่มบนหน้าปัจจุบัน |
| เพิ่มหรือเปลี่ยน print layout | Backstage admin (นอก UI ของ inventory) | `POST/PUT api-system/report-templates` (`report_template.create/update`); form `is_default` หนึ่งตัวต่อ group เท่านั้น |
| BU-scope template | แก้ `allow_business_unit` / `deny_business_unit` ของ template | Null allow-list = ทุก BU |
| ตั้งเวลา export เกิดซ้ำ | ดู [reporting-audit/schedule](/th/inventory/reporting-audit/schedule) | service scheduler แยกต่างหาก |

## 3. ข้อผิดพลาดและการตรวจสอบ

| อาการ | สาเหตุ | การจัดการ |
|---|---|---|
| หน้าจอ history ไม่แสดงอะไรเลยสำหรับ run ที่เพิ่งทำ | ตามที่คาดไว้ — ไม่มีเส้นทางที่เข้าถึงได้เขียน `tb_report_job` | ไม่ใช่ bug ในเส้นทางการอ่าน |
| Print คืน "no default template for this document type" | ไม่มีแถว `template_type = 'form'` ที่ยังมีชีวิตพร้อม `is_default = true` สำหรับ `report_group` นั้น และ BU ยังไม่ได้เลือก | Backstage admin ตั้ง default; หรือเลือก form ใน Default Setting |
| Print คืน "template is not a valid form for this type" | `template_id` ที่ส่งมาชี้ไปที่ template ของ `report_group` อื่นหรือ template แบบ `list` | แก้การเลือก print form ของ BU |
| ทุกการ print ล้มเหลวด้วย 401 จาก micro-report | `x-internal-token` (`INTERNAL_RPC_SECRET`) ขาดหรือไม่ตรงกันระหว่าง micro-business/gateway กับ micro-report | Ops: จัด secret ให้ตรงกัน (`bb7ea9e61`) |
| บล็อกลายเซ็นว่างบนงานพิมพ์ | template ไม่มีบล็อก `signature_config` สำหรับ slot นั้น หรือ stage ของ workflow resolve ผู้ลงนามไม่ได้ | เช็ค `signature_config.blocks` บน template และ stage ของ workflow ของเอกสาร |
| ข้อมูลรายงานล้มเหลวด้วย "view not found" | `source_type` / `source_name` drift | จัด template binding ให้ตรงกับ DB object |
| ตัวเลือกงวดว่างใน dialog ของรายงาน | lookup อ่าน `tb_inventory_period` (เปลี่ยนชื่อจาก `tb_period`, `cf4ea57`) — build เก่าของ micro-report ยัง query `tb_period` | deploy micro-report ≥ 2026-09-16 |
| Template ไม่เห็นใน BU | `allow_business_unit` exclude; หรือ `deny_business_unit` include; costing method ไม่อยู่ใน `calculation_methods`; หรือทั้ง `allow_run` และ export ปิด (`actionable=true` ซ่อนไว้) | แก้ BU scoping / สวิตช์ใน Backstage |
| Toast "action disabled" / "unavailable for this business unit" | 403 `REPORT_TEMPLATE_UNAVAILABLE` พร้อม `reason` (§ 1.5) | เช็คสวิตช์ของ template, รายการ BU และ costing method |
| Export คืน 400 `export_not_configured` | Template มี `allow_export` แต่ไม่มี `export_xml` หรือ XML parse ไม่ได้ | เพิ่ม/แก้ Export XML ใน Backstage |
| รายงานใหม่ล้มเหลวด้วย "declares source … but has no registered dataset definition" | micro-report ยังไม่ได้อ่านทะเบียนใหม่ หรือ `builder_key` ของ template ว่าง (Receiving Summary และ Menu Engineering เป็นแบบนี้จนถึง `a878c32`) | รอไม่เกิน `REPORT_REGISTRY_REFRESH_INTERVAL` (1 นาที) ถ้ายังล้มเหลวให้ตั้ง `builder_key` |
| เอกสารที่พิมพ์ไม่มี QR code | ไม่ได้ตั้ง `FRONTEND_BASE_URL` บน micro-report, ชนิดของรายการไม่มี route `/qr` หรือหัวกระดาษไม่มีมุมว่าง (§ 1.7) | เป็นไปตามที่ออกแบบ ตั้ง env ให้ environment นั้น |

## 4. กรณีพิเศษ

- **การรัน on-demand และ Print เป็นการ render แบบ synchronous ผ่าน viewer ไม่ใช่ job แบบ queue** ไม่มีแถว `tb_report_job`, ไม่มี entry ใน history, ไม่มี retention `expires_at` ใด ๆ ใช้กับทั้งสอง
- **default หนึ่งตัวต่อ group ตอนนี้เป็น invariant ของ DB** (partial unique index) ไม่ใช่การเช็คในแอป — migration 2026-07-23 จะล้มเหลวอย่างชัดเจนถ้ามี mapping ที่ active สองตัวสำหรับประเภทเอกสารเดียว
- **connection ของ tenant ประกอบจากสองตาราง Backstage** micro-report resolve `tb_business_unit.db_schema` + `tb_database_pool` (`host`, `port`, `database`, `username`, `password` เป็น ciphertext `enc:v1`) ผ่าน LEFT JOIN (`micro-report/db/db.go` `resolveTenantDBURL`, Backstage migration `20260813010000_database_pool_drop_db_connection`); BU ที่ไม่มี pool หรือ schema คือ `ErrTenantNotProvisioned` (ข้ามได้) และ pool password แบบ plaintext เป็น hard error
- **รูปลายเซ็นไม่เดินทางเป็นข้อมูล** ถูกฝังลงใน template XML ต่อการ render; คำบรรยายเป็นคอลัมน์ string ธรรมดา
- **รายงานว่างไม่ได้แปลว่ารายงานพัง** รายงาน 6 ตัวใน § 1.7 พิมพ์หัวคอลัมน์และยอดสรุปเป็นศูนย์เมื่อไม่มีแถวที่ตรงเงื่อนไข ก่อน `df03b23` พิมพ์แค่ `Summary 0.00`
- **เอกสารที่ถูก void หักล้างเป็นศูนย์ในวันของเอกสาร** (174) ใบรับเข้าหรือจ่ายออกที่ถูก void และรายการกลับรายการอยู่ในวันที่เอกสารเดิมทั้งคู่ วันที่ "ณ วันที่" ที่อยู่ระหว่างวันเอกสารกับวัน void จึงไม่เห็นทั้งสองรายการ
- **งวดที่ปิดแล้วกับงวดที่เปิดอยู่ตีมูลค่าต่างกันบน BU แบบ average** งวดที่ปิดแล้วใช้แถวปิดงวด งวดที่เปิดอยู่ใช้ค่าเฉลี่ยปัจจุบัน สินค้าที่ไม่มี layer ในงวดที่อ่านจะใช้ค่าเฉลี่ยของงวดก่อนหน้าที่ใกล้ที่สุด (171)
- **ยอดสกุลเงินหลักอาจต่างจากหน้าจอเอกสาร** Receiving, PR, PO และ CN Detail พิมพ์ยอดเป็นสกุลเงินหลัก และแสดงสกุลเงินกับอัตราของเอกสาร (เช่น "USD 35") เฉพาะใน Receiving Detail (175) ส่วน Price List Comparison **ไม่**แปลงราคาในใบราคา (§ 5.5.5)
- **Lifecycle ของ job แบบ async มีอยู่จริงแต่ไม่ถูกใช้งาน** `queued → processing → (completed | failed | cancelled)` ยังเป็นสัญญาของโมเดล; มีเพียง `generate-async` ที่เดินหน้ามัน และไม่มีอะไรใน frontend เรียกใช้เลย

---

## 5. โมเดลข้อมูล (Dev)

แหล่ง: **ผสม** — tenant สำหรับตาราง job/history, Backstage schema สำหรับ template Schedule **ไม่ใช่** ตาราง tenant — ดู [reporting-audit/schedule](/th/inventory/reporting-audit/schedule) §5

### 5.1 `tb_report_job` (tenant — มีอยู่จริง ปัจจุบันไม่มีข้อมูล; ดู [reporting-audit/history](/th/inventory/reporting-audit/history))

| ฟิลด์ | Prisma Type | Nullable | คำอธิบาย |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key |
| `report_type` | `String @db.VarChar(100)` | No | identifier เชิง logical |
| `report_category` | `enum_report_category` | No | `inventory`, `procurement`, `recipe`, `vendor`, `financial`, `operational` |
| `format` | `enum_report_format` | No | `pdf`, `excel`, `csv`, `json` |
| `status` | `enum_report_job_status` | No | Default `queued` |
| `filters` / `options` | `Json? @db.JsonB` | Yes | Default `{}` |
| `file_url` / `file_name` / `file_size` / `row_count` | — | Yes | metadata output |
| `error_message` | `String?` | Yes | populate เมื่อ `failed` |
| `started_at` / `completed_at` / `expires_at` | `DateTime?` | Yes | เวลา |
| `duration_ms` | `Int?` | Yes | cached duration |
| `requested_by_id` | `String @db.Uuid` | No | ผู้ใช้ที่ขอ |
| คอลัมน์ audit | — | Yes | `created_*`, `updated_*`, `deleted_*` |

**Indexes:** `status`, `report_type`, `requested_by_id`, `created_at DESC`

### 5.2 Schedule — ไม่ใช่ตาราง tenant

tenant schema ยังประกาศ `tb_report_schedule` อยู่ แต่ไม่มีโค้ดอ้างอิงถึงมัน ที่เก็บ schedule จริงคือตาราง `Cronjob` (`job_type = "report"`) ใน micro-cronjobs — [reporting-audit/schedule](/th/inventory/reporting-audit/schedule) §5

### 5.3 `tb_report_template` (Backstage)

| ฟิลด์ | Type | คำอธิบาย |
| --- | --- | --- |
| `name`, `description` | text | `@@unique([name, deleted_at])` |
| `report_group` | `VarChar(100)` | กลุ่ม analytical สำหรับ list; **ประเภทเอกสาร** สำหรับ form (`PR`, `PO`, `GRN`, `SR`, `CN`, `SI`, `SO`, `IA`, `PC`, `SC`, `RFP`, …) |
| `template_type` | text, default `list` | `form` (layout เอกสารระเบียนเดียว) หรือ `list` (รายงานแบบตาราง) มาแทน `kind` |
| `dialog`, `content` | text | dialog + layout XML ของ FastReport |
| `builder_key` | `VarChar(100)`, default `''` | เชื่อมไปยัง `report.Definition` ของ Go (เช่น `po-document`, `cn-document-landscape`) |
| `view_name` | text? | legacy; ให้ใช้ `source_type` + `source_name` แทน |
| `source_type` / `source_name` / `source_params` | `view`/`function`/`procedure`, ชื่อ, `{ "params": [...] }` | อ่านโดย micro-data |
| `orientation` | `portrait` / `landscape` | มาแทน suffix ชื่อ "Document Landscape" แบบเดิม |
| `signature_config` | JSONB `{ "blocks": [{ "key": "Sig1Name", "label": "Requestor", "required": true }, …] }` | slot ลายเซ็นที่มี label บน print layout |
| `is_standard` | bool, default `true` | template ที่ seed มา (`db/seed/report-templates/*.xml` + `_metadata.json`) |
| `is_default` | bool, default `false` | form ที่ใช้เมื่อ BU ยังไม่ได้เลือกสำหรับ group นี้ partial unique index `idx_report_template_default_per_group` บน `(report_group) WHERE is_default AND template_type = 'form' AND deleted_at IS NULL` — มีเฉพาะใน migration SQL แสดงใน Prisma ไม่ได้ |
| `export_xml` | text? | Export XML mapping สำหรับการ export CSV (§ 1.4); `NULL` = ไม่มี export Migration `20261019120000_report_template_export_xml` |
| `allow_run`, `allow_export` | bool (ค่าเริ่มต้น `true` / `false`) | สวิตช์ปุ่ม Run และ Export data Migration `20261019180000_report_template_allow_run_export` |
| `calculation_methods` | enum array | Costing method ที่ template รองรับ; ว่าง = ทั้งหมด Migration `20261008130000_report_template_calculation_methods` |
| `allow_business_unit` / `deny_business_unit` | JSONB? | BU scoping; allow เป็น null = ทุก BU |
| `is_active`, `doc_version`, คอลัมน์ audit | — | มาตรฐาน |

form ที่ seed ไว้ที่ HEAD รวมเอกสารแนวตั้ง + แนวนอนสำหรับ CN, GRN, IA, Invoice, PC, PO, PR, RFQ/RFP, SC, SI, SO, SR , form Vendor Detail กับ Product Category และ form Recipe Card Report Landscape / Portrait (`report_group` `Recipe`) รายงานแบบรายการที่ seed (`db/seed/report-templates/*.content.xml`): Inventory Balance, Stock Card Detailed, Monthly Inventory Movement, Slow Moving, Receiving Detail, Receiving Detail Summary by Product, Receiving List, Purchase Analysis by Item, Purchase Request Detail / List, Purchase Order Detail / List, Credit Note Detail, Stock In / Stock Out Detail, Store Requisition Detail, Deviation by Item, Material Consumption, Menu Engineering, Recipe Card, EOP Checklist / Adjustment, Landed Cost (เดิมคือ Extra Cost Report, `8196f53`), Product List, Vendor List และตั้งแต่ 2026-10-28 มี Requisition Cost Summary, Expired Items และ Price List Comparison by Product (§ 5.5; การเปลี่ยนพฤติกรรมจาก migration 171, 174 และ 175 อยู่ที่ § 5.6) การเปลี่ยนพฤติกรรมที่สำคัญ: Stock Card บน BU แบบ `average` แสดง `-` ใน Lot# และใส่ `*` ที่ Avg Cost จนกว่างวดจะปิด และ AVG Grand Total เป็นผลรวมของ Total Amount ของแต่ละกลุ่ม (`54d7e6c`, `f2c3db1`); seed ของ Stock Card ส่ง `@calculation_method` ของ BU เข้าฟังก์ชัน (`bffff67`); Monthly Inventory Movement แสดง Lot# บน BU แบบ FIFO และมีคอลัมน์ Diff Amount; Store Requisition Detail มีพารามิเตอร์ Movement Type (Issue/Transfer); ช่วงวันที่ของรายงานเทียบทั้งวันตามปฏิทิน Asia/Bangkok (`75b5fcd`); struct `ReportFilters` เพิ่ม `OrderBy`/`Sort`, `MovementType`, `DeliveryDateFrom/To`

### 5.4 การ resolve default ของ print form (มาแทน `tb_print_template_mapping`)

```
resolvePrintTemplate(documentType, templateId?):
  if templateId:
    row = tb_report_template where id = templateId and template_type = 'form'
          and report_group = documentType and deleted_at is null
    if none -> error "not a valid form for this type"
  else:
    row = tb_report_template where report_group = documentType
          and template_type = 'form' and is_default and deleted_at is null
    if none -> error "no default form for this type"
  return row
```

`templateId` คือตัวเลือกของ BU จากหน้าจอ Default Setting (ส่งเป็น `?template_id=` โดย `printDocument()`); `is_default` ของ form ใน group เป็น fallback

### 5.5 ฟังก์ชันรายงานจาก tenant migration 169–177

ทุกฟังก์ชันข้างล่างเป็น SQL function แบบ `STABLE` ที่มี `SET search_path FROM CURRENT` และใช้กติกาเดียวกันดังนี้

- ตัวกรองไม่บังคับ `""` หรือ `'ALL'` หมายถึงไม่ได้กรอง (dialog ส่ง `ALL` เมื่อไม่มีใครเลือก lookup)
- ช่วงรหัสเทียบและเรียงแบบไบต์ (`COLLATE "C"`)
- วันที่เทียบทั้งวันตามปฏิทิน Asia/Bangkok
- `row_key` เป็นข้อความเติมศูนย์ตามลำดับของรายงาน

| รายงาน (ชื่อ template) | `report_group` · ชนิด | ฟังก์ชัน (migration) | พารามิเตอร์ใน dialog | 1 แถวต่อ |
|---|---|---|---|---|
| Requisition Cost Summary Report | `SR` · list | `f_inventory_requisition_cost_summary` (169) | DateFrom/To, MovementType, ReqLocationFrom/To, RecLocationFrom/To, ItemGroupFrom/To, ProductFrom/To | movement type × คลังต้นทาง × คลังปลายทาง × สินค้า |
| Recipe Card Report (+ form Landscape / Portrait) | `Recipe` · list + form 2 ตัว | `f_recipe_card` (170 แทนที่ด้วย 176) | CategoryFrom/To (หมวดสูตร), RecipeFrom/To, Status (Active/Inactive) | บรรทัดส่วนผสม โดยข้อมูลสูตรซ้ำทุกแถว สูตรที่ไม่มีบรรทัดได้ 1 แถว (`line_no 0`) |
| Expired Items Report | `Inventory` · list | `f_inventory_expired_items` (172) | Date, LocationFrom/To, CategoryFrom/To | คลัง × สินค้า × lot |
| Material Consumption Report | `Recipe` · list | `f_inventory_material_consumption` (173) | DateFrom/To, LocationFrom/To | คลัง × สินค้าวัตถุดิบ × สูตรที่ขาย |
| Price List Comparison by Product | `PR` · list | `f_procurement_price_list_comparison` (177) | Date, ProductFrom/To, CategoryFrom/To | สินค้า × หน่วยสั่งซื้อ × ผู้ขายที่จัดอันดับ (ไม่เกิน 5) |

seed ของรายงานเหล่านี้ไม่ได้ตั้ง `calculation_methods` หรือ `allow_export` จึงรันได้ทุกวิธีคิดต้นทุน และยังไม่มี export CSV จนกว่าจะตั้งค่าใน Backstage

#### 5.5.1 Requisition Cost Summary (169)

| ประเด็น | พฤติกรรม |
|---|---|
| ใบเบิกที่นับ | เฉพาะ SR ที่ commit แล้ว คือมี `issue_at` (วันที่ที่ใช้ลงรายการเคลื่อนไหว) ใบ draft, in progress, ถูก reject → voided และข้อมูล completed เก่าที่ไม่เคยลงบัญชีไม่มี `issue_at` จึงไม่แสดง ไม่มีตัวกรองสถานะ |
| ตัวกรองวันที่ | `issue_at` ทั้งวันตามเวลาไทย |
| Movement type | `issue` (ไปคลัง direct ป้าย "Issue") หรือ `transfer` (ไปคลัง store ป้าย "Transfer") |
| จำนวน | `issued_qty` ในหน่วย inventory ของสินค้า |
| ต้นทุน | ผลรวม `total_cost` ของ cost layer ที่ `out_qty > 0` ที่คลัง**ต้นทาง**เท่านั้น เหมือน `v_procurement_store_requisition_detail` (148) ใบ Issue ลง `transfer_out` ที่ต้นทาง แล้ว `transfer_in` กับการจ่ายทันทีที่คลัง direct ถ้านับทั้งสองฝั่งต้นทุนจะเป็น 2 เท่า |
| บรรทัดที่ตัดทิ้ง | บรรทัดใบเบิกที่ไม่ได้จ่ายของและไม่มีต้นทุน |
| รหัสคลัง | จาก master ของคลัง ถ้าคลังถูกลบใช้ค่าที่ใบเบิกเก็บไว้ |

ตัวอย่าง: โอนแป้ง 10 กก. จาก Main Store ไป Kitchen ใน SR 2 ใบวันที่ 3 และ 5 พ.ย. ต้นทุน ฿250 และ ฿260 รันช่วง 1–30 พ.ย. ได้แถว Transfer 1 แถว 10 กก. ฿510

#### 5.5.2 Recipe Card (170 → 176)

| ประเด็น | พฤติกรรม |
|---|---|
| ค่าที่แสดง | ค่าที่หน้าจอสูตรเก็บไว้ตอนบันทึก ไม่คำนวณใหม่: ผลผลิต + หน่วย, ต้นทุนต่อที่, ต้นทุนต่อ batch (ส่วนผสม, ค่าแรง, overhead, รวม = ผลรวมสามตัว), ราคาขาย, food cost % (เฉพาะส่วนผสม, `actual_food_cost_percentage`), gross margin และ gross margin %, เวลาเตรียม / ปรุง / รวม (รวม = เตรียม + ปรุง ไม่บวกเวลาของขั้นตอน) |
| วิธีทำ | ขั้นตอนเรียงเลข 1..n (`title — instructions (n min)`) แล้วต่อด้วย `Plating:` / `Storage:` ถ้ามี; `remark` = Internal Note |
| บรรทัด | สินค้าหรือสูตรย่อย จำนวน + หน่วยของส่วนผสม Cost/Unit คือ `net_cost / qty` เพื่อให้ Qty × Cost/Unit เท่ากับ Net Cost (`cost_per_unit` ที่เก็บไว้เป็นต่อหน่วย inventory) และมี wastage %, net cost, wastage cost, line total = net + wastage |
| การปัดเศษ (176) | ทุกจำนวนเงินและเปอร์เซ็นต์ปัด 2 ตำแหน่งแบบปัดครึ่งออกจากศูนย์ใน SQL ตรงกับหน้าจอ ก่อน 176 รายงานปัดจากเลข double ค่าที่เก็บ `14.97500` จึงพิมพ์ `14.97` ทั้งที่หน้าจอแสดง `14.98` จำนวน (`yield_qty`, `qty`) ไม่ปัด Sub Total เป็นผลรวมของบรรทัดที่พิมพ์ |
| ข้อมูลที่ถูกลบ | ไม่รวมสูตร บรรทัด ขั้นตอน และรูปที่ถูก soft-delete บรรทัดที่สินค้าหรือสูตรย่อยถูกลบยังแสดงรหัสและชื่อ |
| รูป | รูปหลัก ถ้าไม่มีใช้รูปแรกตามลำดับ (`image_token`) |
| พิมพ์จากหน้าสูตร | `PrintDocumentButton` ที่ `documentType="RECIPE"` ใช้ template ที่ BU เลือกให้ Recipe ใน Default Setting → Print form หรือ `RECIPE_CARD_PORTRAIT_TEMPLATE_ID` (Recipe Card Report Portrait) ตัวกรอง: RecipeFrom = RecipeTo = รหัสสูตรนั้น, `PrintSingle: true` (ไม่พิมพ์บล็อกตัวกรองบนหัว), `RecordType: "recipe"` และ `RecordId` (QR, § 1.7) |

หมายเหตุสำหรับ QA: การ์ดพิมพ์ food cost % **ที่เก็บไว้** ส่วนรายการสูตรคำนวณ food cost ใหม่สดจากต้นทุนและราคาที่เก็บ ([recipe](/th/inventory/recipe)) สองค่านี้อาจต่างกันสำหรับสูตรที่ไม่ได้บันทึกใหม่หลังราคาหรือต้นทุนเปลี่ยน

#### 5.5.3 Expired Items (172)

| ประเด็น | พฤติกรรม |
|---|---|
| วันที่ดู | `p_date`: สต๊อก ณ สิ้นวันนั้นตามเวลาไทย `NULL` = วันนี้ |
| lot ที่แสดง | lot ที่คงเหลือ ณ เวลานั้น และวันหมดอายุไม่เกินวันนั้น |
| จำนวนต่อ lot | จากแถว lot แบบ FIFO ของ Inventory Balance (`f_inventory_balance` ณ วันเดียวกัน) ใน**ทุก** BU ไม่ว่าวิธีคิดต้นทุนแบบไหน การจ่ายตัด lot ที่ระบุไว้ ส่วนที่เหลือตัด lot เก่าก่อน lot ที่ใช้หมดแล้วจึงไม่แสดง |
| ที่มาของวันหมดอายุ | ไล่ห่วงโซ่ lot ย้อนผ่าน `parent_lot_no` (lot ที่เกิดจากการยกยอด `open_period` หรือ `transfer_in`) ไปจนถึงบรรทัดของใบรับ: `tb_good_received_note_detail_item.expired_at` (GRN) หรือ `tb_stock_in_detail.expired_at` (Stock In) |
| Received Date | วันที่เอกสารของใบรับ เหมือนกันทุกคลังที่ lot ถูกโอนไป |
| ไม่แสดง | lot ที่ไม่มีวันหมดอายุ: ไม่ได้กรอก หรือของเกินจากการนับสต๊อก |
| ตัวนับ | `location_product_count` = จำนวนสินค้าที่มี lot หมดอายุในคลังของแถว `product_count` = ผลรวมของทุกคลังในผลลัพธ์ |
| การเรียง | รหัสคลัง (แบบไบต์), ชื่อสินค้า, รหัสสินค้า, วันหมดอายุ, วันที่รับ, lot |

#### 5.5.4 Material Consumption (173)

| ประเด็น | พฤติกรรม |
|---|---|
| ที่มา | ใบตัดสต๊อกขายที่ [Sales Consumption](/th/inventory/recipe/sales-consumption) post: มี `sales_consumption_id`, completed, ไม่ถูกลบ `info.recipe_usage[]` ของแต่ละบรรทัด (เขียนตอน post) บอกว่าแบ่งให้สูตรไหน การแก้สูตรหรือ mapping POS ภายหลังจึงไม่เปลี่ยนรายงาน |
| คอลัมน์ | คลัง, สินค้าวัตถุดิบ, สูตรที่ขาย, จำนวนที่ขาย (หน่วยผลผลิตของสูตร), ปริมาณวัตถุดิบที่ตัด (หน่วย inventory), ต้นทุนต่อหน่วยที่ลงบัญชี, ต้นทุน |
| การรวม | คลัง × สินค้า × สูตรเดียวกันหลายวันรวมกัน ต้นทุนต่อหน่วย = ต้นทุน ÷ ปริมาณ (ถัวเฉลี่ยของวันเหล่านั้น) รหัส ชื่อ และหน่วยของสูตรใช้ของการ post ล่าสุด ต้นทุน = Σ ปริมาณ × ต้นทุนต่อหน่วยที่ลงบัญชี ปัด 2 ตำแหน่ง |
| บรรทัดที่ไม่มี `recipe_usage` | แสดงครั้งเดียวโดยไม่มีสูตรและใช้ยอดเต็มบรรทัด ยอดรวมจึงเท่ากับใบตัดสต๊อกเสมอ |
| Sales Consumption ที่ถูก void | การ void จะ void (soft-delete) ใบตัดสต๊อกของมันด้วย จึงหายจากรายงาน |
| ตัวกรองวันที่ | วันขาย (วันที่ Stock Out) ทั้งวันตามเวลาไทย |

#### 5.5.5 Price List Comparison by Product (177)

| ประเด็น | พฤติกรรม |
|---|---|
| ใบราคาที่อ่าน | `status = active` และช่วงมีผลครอบวันที่ดู (`p_date` ค่าเริ่มต้นวันนี้ เวลาไทย) |
| ผู้ขาย 1 ราย = 1 ขั้นราคา | ผู้ขายแต่ละรายใช้ขั้นราคาที่**ถูกที่สุด**ที่มีผลสำหรับสินค้า + หน่วยสั่งซื้อนั้น `qty_from` / `qty_to` บอกว่าเป็นขั้น MOQ ไหน (`and above` สำหรับขั้นสุดท้าย) `min_qty_price` คือราคาของผู้ขายรายเดียวกันที่ขั้นต่ำสุด ราคาแบบซื้อจำนวนมากจึงเห็นได้ชัด |
| การจัดอันดับ | ราคาก่อนภาษีจากน้อยไปมาก (`price_without_tax` ถ้า > 0 ไม่งั้นใช้ `price`) ตัวเดียวกับที่หน้าเทียบราคาใช้จัดอันดับ ถ้าเท่ากันให้บรรทัด preferred ก่อน แล้วตามรหัสผู้ขาย เก็บ 5 อันดับแรก `diff_pct` = % ที่แพงกว่าอันดับถูกสุด |
| สกุลเงิน | **ไม่แปลง** แต่ละแถวพิมพ์รหัสสกุลเงินของใบราคานั้น |
| ราคารับของ | ราคาต่อหน่วยล่าสุด / สูงสุด / ต่ำสุด / เฉลี่ย จากบรรทัด GRN ของสินค้าเดียวกันที่รับใน**หน่วยเดียวกัน** ใน GRN สถานะ `saved` หรือ `committed` ที่ลงวันที่ไม่เกินวันที่ดู เป็น**สกุลเงินหลัก** (`base_price` หรือ `received_price × exchange_rate` ถ้า base price เป็น 0) ถ้าไม่เคยรับแสดง `-` |
| ไม่แสดง | สินค้าที่ไม่มีใบราคา active ที่มีผลในวันนั้น |

ตัวอย่าง: วันที่ 1 ธ.ค. ผู้ขาย A เสนอ ฿100 (1–9 กก.) และ ฿92 (10 กก. ขึ้นไป) ผู้ขาย B เสนอ ฿95 ผู้ขาย A ได้อันดับ 1 ที่ ฿92 (qty_from 10, min_qty_price ฿100) ผู้ขาย B ได้อันดับ 2 ที่ diff_pct 3.26

### 5.6 การเปลี่ยนพฤติกรรมของรายงานเดิม (171, 174, 175)

| รายงาน | ก่อน | ตอนนี้ | Migration |
|---|---|---|---|
| Inventory Balance (คิดต้นทุนแบบ average) | ตีมูลค่าด้วย `average_cost_per_unit` ของ layer ใหม่สุดจาก**ทุก**งวด วันที่อยู่ในงวดที่ปิดแล้วจึงได้ราคาที่รวมใบรับหลังวันนั้น | ตีมูลค่าด้วยค่าเฉลี่ยของ**งวดที่อ่าน**: งวดที่ปิดแล้วใช้แถวปิดงวด (ประทับค่าเฉลี่ยสุดท้ายของงวด) งวดปัจจุบันใช้ค่าเฉลี่ยปัจจุบัน สินค้าที่ไม่มี layer ในงวดนั้นใช้งวดก่อนหน้าที่ใกล้ที่สุดที่มี จำนวนและฝั่ง FIFO ไม่เปลี่ยน | 171 (`09d5b2c53`) |
| Inventory Balance, Stock Card Detailed, Monthly Inventory Movement (`f_inventory_movement_detail`), Slow Moving (`f_inventory_last_movement`) | รายการกลับรายการของใบรับเข้าที่ถูก void (ลงใต้หัว `stock_out` ที่ถือ id ของใบรับเข้า และกลับกันสำหรับใบจ่ายออกที่ถูก void) หาเอกสารไม่เจอ จึงไปใช้เวลาที่ void และเลขเอกสารหาย ตัวอย่าง: Inventory Balance แสดง 17 แทน 7 และ Slow Moving ลงวันเคลื่อนไหวล่าสุดเป็นวันที่ void | รายการกลับรายการ join ได้ทั้งสองหัว ใบรับและรายการกลับรายการจึงอยู่ในวันของ**เอกสาร**และหักล้างกัน การเคลื่อนไหวล่าสุดข้ามเอกสารที่ถูก void และรายการกลับรายการของมัน join ของ GRN / CN / SR ยังแยกชนิดเหมือนเดิม Expired Items ไม่เปลี่ยน | 174 (`8658072e4`) |
| Stock Card Detailed (งวดที่ปิดแล้ว, average) | Avg Cost มาจาก layer | Avg Cost = ต้นทุนต่อหน่วยของแถวปิดงวด (`close_avg`) C/F × Avg Cost จึงเท่ากับยอดปลายงวดของ Monthly Inventory Movement รวมถึงบน `average_per_location` | 174 |
| Receiving Detail, PR Detail, PO Detail, Credit Note Detail (`v_procurement_receiving_detail`, `v_procurement_purchase_request_detail`, `v_procurement_po_detail_by_date`, `v_financial_credit_note_detail`) | ปนยอดสกุลหลักกับสกุลของเอกสาร GRN เป็น USD อัตรา 35 จึงพิมพ์ Price/Unit 105.00 ข้าง Net 30.00 และเอกสารต่างประเทศเข้ายอดรวมกลุ่มโดยไม่แปลง | ทุกจำนวนเงินเป็น**สกุลเงินหลัก**ของ BU: คอลัมน์ `base_*` ถ้าข้อมูลเก่าเหลือ `base_*` เป็น 0 ใช้ยอดเอกสาร × อัตรา (อัตรา ≤ 0 นับเป็น 1) Total = Net + Tax Receiving Detail เอา Cost/Unit จาก `base_sub_total_price`, คูณ Extra Cost ด้วยอัตรา และพิมพ์สกุลเงินกับอัตราของเอกสารในช่อง Currency (`USD 35`) PO Detail ยังใช้ชื่อคอลัมน์ `curr_*` แต่ตอนนี้เก็บยอดสกุลหลัก | 175 (`4557612c6`) |

## 6. กติกาทางธุรกิจ

- **Print form default หนึ่งตัวต่อประเภทเอกสาร** — บังคับโดย DB ด้วย partial unique index บน `tb_report_template` (2026-07-23); ตัวเลือกของ BU ไม่เคยเปลี่ยน `is_default` แค่ override ตอน print
- **BU scoping** กติกาที่ใช้: *อนุญาตถ้าอยู่ใน allow-list AND ไม่อยู่ใน deny-list*; allow-list ว่าง = ทุก BU
- **Type ของ template** `list` สำหรับรายการรายงานแบบ analytical; `form` สำหรับ pipeline print `GET /api/{bu}/reports/templates` คืนเฉพาะ `template_type = 'list'` (`template_controller.go` `listFlat`); `GET /api-system/report-templates/forms` คืน form
- **ความถูกต้องของ source binding** `source_type` ต้องตรงกับธรรมชาติของ DB object; positional args ประกาศใน `source_params`
- **การรัน on-demand และ Print ไม่เคย queue job** ทั้งคู่เรียก viewer endpoint แบบ synchronous — lifecycle ของ `tb_report_job` มีอยู่จริงแต่ไม่มี frontend code path ใดเข้าถึง
- **การเรียกภายในแนบ `x-internal-token`** micro-business → micro-report (print, PDF), gateway → micro-report (report, template), micro-report → micro-notification (`pkg/notify/client.go`, HTTP RPC `POST /rpc` พร้อม body `{pattern, data}`; แก้ pattern พหูพจน์ `0b364cd`)

## 7. ความเชื่อมโยงข้ามโมดูล

- โมดูลธุรกรรมทั้งหมด — ทุกปุ่ม "Print" เรียก endpoint `print-viewer` ของตัวเอง; form มาจากตัวเลือกใน Default Setting ของ BU หรือ default ของ group
- [reporting-audit/widget](/th/inventory/reporting-audit/widget) — tile ของ dashboard ดึงจากแคตตาล็อก [system-config/dashboard-dataset](/th/inventory/system-config/dashboard-dataset) ซึ่งเป็นคนละ mechanism กับแคตตาล็อก template นี้
- [reporting-audit/schedule](/th/inventory/reporting-audit/schedule) — การ fire แบบเกิดซ้ำ; ไม่ได้อยู่เบื้องหลังด้วยตาราง tenant
- [reporting-audit/history](/th/inventory/reporting-audit/history) — หน้าจออ่าน `tb_report_job`; ยืนยันแล้วว่าไม่มีข้อมูลในเชิงโครงสร้าง
- [reporting-audit/notification](/th/inventory/reporting-audit/notification) — การ fire ของ schedule dispatch notification แบบลิงก์ viewer ต่อผู้รับหนึ่งคน
- [reporting-audit/activity](/th/inventory/reporting-audit/activity) — `email_sent` เมื่อส่งอีเมล PO/RFP; `print` / `export` ยังไม่ยืนยันเทียบกับเส้นทาง viewer
- [system-config/inventory-period](/th/inventory/system-config/period) — lookup งวดอ่าน `tb_inventory_period`
- [master-data/business-unit](/th/inventory/master-data/business-unit) — BU scoping; tenant DB ผ่าน `tb_database_pool`
- [store-requisition](/th/inventory/store-requisition) — Requisition Cost Summary และ Store Requisition Detail อ่าน SR ที่ commit แล้ว (§ 5.5.1)
- [recipe](/th/inventory/recipe) และ [recipe/sales-consumption](/th/inventory/recipe/sales-consumption) — Recipe Card (รายงาน + print form) และ Material Consumption (§ 5.5.2, § 5.5.4)
- [vendor-pricelist](/th/inventory/vendor-pricelist) — Price List Comparison by Product อ่านใบราคาที่ active (§ 5.5.5)

## 8. แหล่งอ้างอิง

- **Prisma tenant:** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `tb_report_job`, `enum_report_job_status`, `enum_report_format`, `enum_report_category`; `tb_report_schedule` (ตายแล้ว)
- **Prisma Backstage:** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/prisma/schema.prisma` — `tb_report_template`; migration `20260429110000_add_print_template_mapping` (สร้างตาราง mapping), `20260723120000_print_form_default` (ย้าย default ไปบน template และลบมันทิ้ง), `20260813010000_database_pool_drop_db_connection`
- **Gateway:** `../carmen-turborepo-backend/apps/backend-gateway/src/application/reports/reports.controller.ts` (`POST generate`, `GET types`, `GET templates`, `GET templates/:id`, `POST viewer`, `POST data`, `GET lookups`, `POST generate-async`, `GET jobs/:job_id`, `GET history`, schedules), `src/backstage/backstage_report-templates/backstage_report-templates.controller.ts` (`GET forms`, CRUD, `GET db-objects`), route `print-viewer` ของ controller ต่อเอกสาร
- **micro-business:** `../carmen-turborepo-backend/apps/micro-business/src/common/print-report.helper.ts` (การ resolve template, payload, ลายเซ็น, การเรียก viewer + PDF), `procurement/purchase-order/purchase-order.service.ts` (`printToReport`, อีเมล + `email_sent`)
- **micro-report:** `../micro-report/controller/report_controller.go` (`viewReport`, `viewReportWithData`, `exportPdfWithData`, `reportData`, `lookups`, `dbObjects`, `dialogParams`, `generateAsync`, `jobStatus`, `history`; SQL `tb_inventory_period`), `controller/template_controller.go` (`listFlat`), `service/render/viewer_client.go` (`View`, `ExportPDF`), `service/report_service.go` (`ExportReportWithExternalData`), `service/dataset/client.go` (`/api/datasets/execute`), `db/db.go` (`resolveTenantDBURL`), `middleware/internal_auth.go`, `pkg/notify/client.go`, `db/seed/report-templates/` (+ `_metadata.json`)
- **SQL รายงานของ tenant:** `../carmen-turborepo-backend/packages/prisma-shared-schema-backstage/migrations/tenant/` — `169_f_inventory_requisition_cost_summary`, `170_f_recipe_card_report`, `171_f_inventory_balance_period_average`, `172_f_inventory_expired_items`, `173_f_inventory_material_consumption`, `174_reports_void_doc_dating`, `175_reports_base_currency`, `176_f_recipe_card_round2`, `177_f_procurement_price_list_comparison` (`.up.sql` / `.down.sql`)
- **ผลการพิมพ์ของ micro-report:** `service/template_qr_link.go`, `service/template_report_name.go`, `service/template_report_revision.go`, `service/report/registry.go`, `config/config.go` (`FRONTEND_BASE_URL`, `REPORT_REGISTRY_REFRESH_INTERVAL`); seed `db/seed/report-templates/{Requisition_Cost_Summary_Report,Expired_Items_Report,Price_List_Comparison_by_Product,Material_Consumption_Report,Recipe_Card_Report}.{content,dialog}.xml`, `Recipe_Card_Report_{Landscape,Portrait}.content.xml`
- **Frontend:** `../carmen-frontend/routes/report/` (`list/`, `schedules/`, `history/`, `shared/use-report.ts`), `lib/print-document.ts` (`DEDICATED_PRINT_ENDPOINTS`, `RECIPE_CARD_PORTRAIT_TEMPLATE_ID`), `routes/qr/` (redirect `/qr/:type/:id`), `routes/operation-plan/recipe/recipe-cook-view.tsx` (Print ของสูตร), `routes/system-admin/default-setting/use-report-form-templates.ts`
- **Bruno:** `../carmen-turborepo-backend-bruno/collections/carmen-inventory/documents-and-reports/report/*`, `platform/report-templates/GET-find-forms-…bru`, `platform/report-template/*`, `*/GET-print-to-report-*.bru`; ที่ archive แล้ว `_archived/2026-07-29/platform/print-template-mapping/*` และ `_archived/2026-07-29/documents-and-reports/report/GET-resolve-print-template-…bru`
