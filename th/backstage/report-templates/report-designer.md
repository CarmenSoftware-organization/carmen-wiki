---
title: Report Template — ตัวออกแบบรายงาน (Report Designer)
description: รูปแบบ Carmen Report Designer — template_format และการล็อก overlay ของ designer ในตัวแอปและ data source โครงสร้าง XML CarmenReport และวิธีที่ micro-report render เทมเพลต designer เป็น PDF
published: true
date: 2026-12-02T12:19:10.000Z
tags: book/backstage, report-templates, report-designer
editor: markdown
dateCreated: 2026-12-02T12:19:10.000Z
---

# Report Template — Report Designer

> **At a Glance**
> **รูปแบบ:** `fastreport` (XML `.frx`) · `carmen_report_designer` (XML `<CarmenReport>`) — คอลัมน์ `template_format` เลือกตอนสร้างแล้วล็อก &nbsp;·&nbsp; **Editor:** `CarmenReportDesignerOverlay` เต็มจอ โหลดแบบ lazy จาก `src/carmenReportDesigner/` (engine TypeScript ล้วน) &nbsp;·&nbsp; **Data source:** `POST api-system/report-templates/designer-sources?bu_code=` (`report_template.read`) &nbsp;·&nbsp; **Render:** micro-report → Node CLI `report-render` → PDF บน micro-file

## 1. ภาพรวม

`content` ของเทมเพลตรายงานเขียนได้สองรูปแบบ **FastReport** คือ XML `.frx` แบบเดิม **Carmen Report Designer** คือ layout แบบ band ของ Carmen เอง แก้ไขด้วยภาพในเบราว์เซอร์และเก็บเป็น XML `<CarmenReport>` ทั้งสองอยู่ในคอลัมน์ `content` เดียวกัน และ `template_format` บอกว่าเป็นแบบใด เทมเพลต FastReport ที่มีอยู่คัดลอกเป็นรูปแบบ designer ได้ด้วย **Duplicate** หรือ **Convert to Carmen Report** ([UI Screens §5.6–5.7](/th/backstage/report-templates/ui-screens))

## 2. `template_format` และการล็อก

| กฎ | รายละเอียด |
|---|---|
| ค่า | `fastreport` (ค่าเริ่มต้น), `carmen_report_designer` |
| เลือกเมื่อไร | select **Template format** ในฟอร์มสร้าง (บังคับ) หลังจากนั้นอ่านอย่างเดียว |
| การล็อก | update หรือ restore snapshot ที่รูปแบบต่างกัน → `400 REPORT_TEMPLATE_FORMAT_LOCKED` (8050005) |
| ตรวจเนื้อหา | เนื้อหาไม่ตรงกับรูปแบบ → `400 REPORT_TEMPLATE_CONTENT_FORMAT_MISMATCH` (8050006) |
| backend รุ่นเก่า | ถ้า response ไม่มี `template_format` SPA จะเดาจากเนื้อหา |

**เนื้อหาตรงกับรูปแบบ** (`contentMatchesFormat`):

```
เนื้อหาว่าง                                   → ตรงกับทั้งสองรูปแบบ
เนื้อหา designer = root element <CarmenReport>  (ข้าม BOM, <?xml?>, comment, DOCTYPE)
                   หรือ JSON แบบเดิมที่มี array "bands"
carmen_report_designer รับเฉพาะเนื้อหา designer
fastreport             รับทุกอย่างที่ไม่ใช่เนื้อหา designer
```

รูปแบบอยู่ใน snapshot ของทุกเวอร์ชัน การ restore เวอร์ชันเก่าจึงเปลี่ยนรูปแบบไม่ได้

## 3. แท็บและ overlay ของ designer

เทมเพลตรูปแบบ designer มีแท็บ **Carmen Report Designer** เพิ่มในคอลัมน์ขวาของหน้าแก้ไข อยู่ระหว่าง Dialog XML กับ Content XML แสดงว่ามีเนื้อหาหรือยัง ("This template was built with the Carmen Report Designer." / "No content yet…") และขณะแก้ไขมีปุ่ม **Open Carmen Report Designer** หรือ **Build with Carmen Report Designer** ในโหมดดูจะบอก "Press Edit to open the Carmen Report Designer."

| พฤติกรรม | รายละเอียด |
|---|---|
| การเปิด | parse เนื้อหาก่อน ถ้าอ่านไม่ได้จะ toast "Cannot open the Carmen Report Designer: …" แล้วไปแท็บ Content XML |
| Overlay | เต็มจอทับหน้า คำแนะนำ "Changes go into Content. Press Save on the page to keep them." shortcut ของหน้า (Ctrl/Cmd+S, Esc) ปิดระหว่างเปิด |
| Save & close | เขียนงานออกแบบลง `content` ของฟอร์ม เทมเพลตจะถูกบันทึกจริงด้วย **Save Changes** ของหน้าเท่านั้น |
| Cancel | คืนเนื้อหา ณ ตอนเปิด overlay หลังยืนยัน "Discard Carmen Report Designer changes?" เมื่อมีการเปลี่ยนแปลง |
| Data source | โหลดจาก BU ที่เลือกใน picker "browse in BU" ของส่วน Data Source ถ้าไม่มี BU ให้วาง JSON ตัวอย่างในแผง Data ของ designer (แถวเหล่านั้นถูกบันทึกไปกับเทมเพลต) |
| Dataset source | เลือก list template อื่นเป็น source แบบ `dataset` ได้ (ไม่เกิน 5) |
| พารามิเตอร์ของ Preview | ชื่อ control ใน Dialog กลายเป็น `Param.<name>` ค่าของ BU มาจาก BU ที่เลือก |
| บันทึกเนื้อหาที่ไม่ถูกต้อง | ถูกบล็อก: "Not saved. The Content is not valid: …" แล้วเปิดแท็บ Content XML พร้อมบรรทัดและคอลัมน์ |

## 4. XML ของ CarmenReport

```
<CarmenReport ...>
  <Page .../>            กระดาษ ระยะขอบ แนวกระดาษ
  <DataSources>          json | api | database | host | dataset; role="main" ได้ไม่เกินหนึ่ง
  <Parameters>
  <Styles>
  <Variables>
  <Overlay>              element ที่วาดทุกหน้า
  <Band ...>             หนึ่งตัวต่อ band ตามลำดับ แต่ละตัวระบุ element ของตน
  <Pages>                หน้าออกแบบ
  <Unplaced>             element ที่ไม่อยู่ใน band ใด
</CarmenReport>
```

- ชนิด element: `text`, `rectangle`, `line`, `image`, `barcode`, `qrcode`, `chart`, `table`, `subreport`, `crosstab`
- element ถูกเขียนเต็มที่ band แรกที่อ้างถึง band ถัดไปอ้างด้วย `<Ref id="…"/>`
- attribute ที่เท่ากับค่าเริ่มต้นจะไม่ถูกเขียน ตัวอักษรที่ XML ไม่รองรับถูกตัดทิ้ง
- JSON แบบเดิม (`{"bands": [...]}`) จากก่อนมีรูปแบบ XML ยังถูกรับเป็นเนื้อหา designer

ดู [XML Spec](/th/backstage/report-templates/xml-spec) สำหรับตำแหน่งของรูปแบบนี้เทียบกับเนื้อหา FastReport

## 5. การ render ใน micro-report

| ขั้น | รายละเอียด |
|---|---|
| แยกเส้นทาง | `IsDesigner()` ของเทมเพลตส่งไป renderer ของ designer แทน FastReport |
| ข้อมูล | list template: แถวจาก query ไปที่ source `role="main"` พารามิเตอร์: `Param.<control ใน dialog>` บวกคีย์ BU 13 ตัว — `BU.Code`, `BU.Name`, `BU.HotelName`, `BU.HotelAddress`, `BU.HotelTel`, `BU.HotelEmail`, `BU.CompanyName`, `BU.CompanyAddress`, `BU.CompanyTel`, `BU.CompanyEmail`, `BU.TaxNo`, `BU.BranchNo`, `BU.Logo` (data URI) |
| Renderer | Node CLI `report-render` (`REPORT_RENDER_BIN`) time zone ของ BU หรือ Asia/Bangkok, locale `th`, ฟอนต์ Sarabun |
| ผลลัพธ์ | PDF เก็บบน micro-file ลิงก์ใช้ได้ 1 ชั่วโมง ไฟล์เก็บ 720 ชั่วโมง |
| ข้อมูลของ designer | `POST /api/:buCode/report/designer-sources` (gateway ของ Backstage เป็น proxy) คืน source ที่ designer ใช้ตอนเปิด |

| Error | HTTP | เมื่อไร |
|---|---|---|
| `REPORT_RENDER_UNAVAILABLE` | 503 | ไม่มี binary ของ renderer หรือรันไม่ได้ |
| `REPORT_TEMPLATE_INVALID` | 422 | parse เนื้อหาเป็นเนื้อหา designer ไม่ได้ |
| `REPORT_RENDER_FAILED` | 502 | renderer จบด้วย error |

## 6. Edge Cases

| กรณี | พฤติกรรม |
|---|---|
| เปลี่ยนรูปแบบของเทมเพลตที่บันทึกแล้ว | ทำไม่ได้ใน UI และ API ตอบ `REPORT_TEMPLATE_FORMAT_LOCKED` ให้ใช้ Duplicate / Convert แทน |
| วาง `.frx` ลงในเทมเพลต designer | บันทึกไม่ได้ด้วย `REPORT_TEMPLATE_CONTENT_FORMAT_MISMATCH` |
| ไม่ได้เลือก BU ตัวอย่าง | designer เปิดโดยไม่มี source จริง ใช้และบันทึก JSON ตัวอย่างที่วางในแผง Data |
| โหลด data source ไม่สำเร็จ | designer ยังเปิดได้ พร้อม "Could not load data sources: …" |

## 7. แหล่งข้อมูลอ้างอิง

- `../carmen-backstage/src/pages/ReportTemplateEdit.tsx`, `src/pages/reportTemplates/{CarmenReportDesignerOverlay,templateFormat}.tsx`, `src/utils/designerReport.ts`, `src/carmenReportDesigner/` (engine, `convert/frx`, `cli/report-render.ts`)
- `../carmen-backstage/docs/superpowers/specs/2026-11-30-report-designer-xml-format-design.md`, `2026-11-30-report-designer-in-tree-design.md`, `designer-preview-sample-data-design.md`
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/report-template/` (`contentMatchesFormat`, `SNAPSHOT_FIELDS`); migration `20261130100000_report_template_format`
- `../micro-report/` — การแยกเส้นทาง render ของ designer และ `designer-sources`
- [Report Templates](/th/backstage/report-templates), [Data Model](/th/backstage/report-templates/data-model), [XML Spec](/th/backstage/report-templates/xml-spec), [UI Screens](/th/backstage/report-templates/ui-screens)
