---
title: Report Template — ตัวออกแบบรายงาน (Report Designer)
description: Carmen Report Designer — template_format และการล็อก, overlay ของ designer, XML CarmenReport, ความสามารถในการแก้ไข (แผง Check, ค่าตั้ง band, การส่งออก), พฤติกรรมการพิมพ์ของ engine, QR ลิงก์และตราแก้ไข
published: true
date: 2026-12-04T02:30:00.000Z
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
| ข้อมูล | list template: แถวจาก query ไปที่ source `role="main"` พารามิเตอร์: `Param.<control ใน dialog>` บวก `Report.QrLink`, `Report.Revision` (§7.1) และคีย์ BU 13 ตัว — `BU.Code`, `BU.Name`, `BU.HotelName`, `BU.HotelAddress`, `BU.HotelTel`, `BU.HotelEmail`, `BU.CompanyName`, `BU.CompanyAddress`, `BU.CompanyTel`, `BU.CompanyEmail`, `BU.TaxNo`, `BU.BranchNo`, `BU.Logo` (data URI) |
| Renderer | Node CLI `report-render` (`REPORT_RENDER_BIN`) time zone ของ BU หรือ Asia/Bangkok, locale `th`, ฟอนต์จากแคตตาล็อก 9 family (§6.4) |
| ผลลัพธ์ | PDF เก็บบน micro-file ลิงก์ใช้ได้ 1 ชั่วโมง ไฟล์เก็บ 720 ชั่วโมง |
| ข้อมูลของ designer | `POST /api/:buCode/report/designer-sources` (gateway ของ Backstage เป็น proxy) คืน source ที่ designer ใช้ตอนเปิด |

| Error | HTTP | เมื่อไร |
|---|---|---|
| `REPORT_RENDER_UNAVAILABLE` | 503 | ไม่มี binary ของ renderer หรือรันไม่ได้ |
| `REPORT_TEMPLATE_INVALID` | 422 | parse เนื้อหาเป็นเนื้อหา designer ไม่ได้ |
| `REPORT_RENDER_FAILED` | 502 | renderer จบด้วย error |

## 6. ความสามารถในการแก้ไขของ designer (เพิ่ม 2026-12-02 → 2026-12-03)

### 6.1 ข้อความและ dialog Edit text

- element ข้อความแต่ละตัวมีช่อง **Text** ช่องเดียวพร้อมปุ่มเปิด editor เนื้อหาเก่าที่เก็บค่าไว้ใน `expression` หรือ `dataField` แยก จะถูกย้ายเข้า `content` ตอนโหลดรายงาน ข้อความที่ขึ้นต้นด้วย `=` คือสูตร
- ดับเบิลคลิกหรือคลิกขวาที่ element ข้อความบน canvas เพื่อเปิด dialog **Edit text** (carmen-backstage `041c88bc`) dialog นี้ mount อยู่นอก canvas เมนูคลิกขวาของเบราว์เซอร์จึงยังใช้ได้ข้างใน
- รายการแทรกใน dialog เป็น tree ที่พับ/กางได้: Data → source → field, Parameters, Business unit, ตัวแปรระบบ และ Functions แยกตามหมวด การค้นหาจะกางเฉพาะกิ่งที่ตรง คลิกรายการเพื่อแทรกตรงตำแหน่ง caret
- แคตตาล็อกฟังก์ชันมี 42 ฟังก์ชันและตัวระบุ แต่ละตัวมีคำอธิบายไทย/อังกฤษและตัวอย่าง (`utils/formulaCatalog.ts`; `bun run check:report-engine` จะไม่ผ่านถ้าแคตตาล็อกไม่ตรงกับ engine)
- บรรทัดแจ้งปัญหาใต้ editor อัปเดตตามที่พิมพ์ (`validateExpressionText`) dialog ไม่ตรวจชื่อ field งานนี้เป็นของแผง Check

### 6.2 แผง Check

แท็บใน dock ชื่อ **Check** พร้อม badge จำนวน (`utils/validateReport.ts`, `ValidatePanel.tsx`)

| กลุ่ม | เนื้อหา |
|---|---|
| ปัญหาของ expression | ตรวจแบบ static: `syntax`, `unknownFunction`, `unknownField`, `unknownParam`, `unknownName` |
| Converter notes | คำเตือนที่ตัวแปลง FRX เขียนไว้ใน `report.reviewNotes` ติ๊กว่าตรวจแล้วได้ทีละข้อ |
| Attach notes | สำหรับ template ที่แปลงไว้ก่อนมีการเก็บบันทึก: โหลด FRX ต้นฉบับผ่าน host (`loadFrxSourceOptions` / `loadFrxSource`) แล้วแนบบันทึกของตัวแปลง |

เมื่อ dock แคบกว่า 280 px ป้ายแท็บจะเหลือแค่ไอคอน เพื่อให้ยังกด Check ได้

### 6.3 ค่าตั้งของ band (แผง property)

| ค่าตั้ง | ใช้กับ | พฤติกรรม |
|---|---|---|
| Print if | ทุก band | สูตร เช่น `={Amount} > 0` เก็บเป็น `expressions.visible` |
| Filter rows | data band เท่านั้น | engine กรองและเรียงเฉพาะ data band ไม่เคยกรอง detail band |
| Sort list | data band เท่านั้น | field หรือ `=สูตร` น้อยไปมาก/มากไปน้อย ย้ายขึ้น/ลง เพิ่ม ลบ |
| Keep together | ทุก band | ให้ band อยู่หน้าเดียวกับ band ถัดไปแค่ตัวเดียว |
| Keep group together | group header | ขึ้นหน้าใหม่ก่อน group ที่จะถูกตัดแต่ใส่ในหน้าเดียวได้ group ที่ยาวกว่าหนึ่งหน้ายังถูกตัดตามปกติ |
| Can shrink | band | band หดเหลือถึง element ล่างสุดที่เหลือ หรือเป็น 0 ถ้าไม่เหลือ |
| Print on bottom | report summary เท่านั้น | ปักชิดล่างของหน้าสุดท้ายเหนือ page footer ถ้าไม่พอจะย้ายไปหน้าใหม่ |

การแก้ band ในแผงนี้ undo ได้ ค่าตั้งใหม่เก็บเป็นคีย์ `<Extra>` ทำให้ `report-render` รุ่นเก่าเมินค่าเหล่านี้แทนที่จะล้ม

### 6.4 ค่าตั้งของข้อความ subreport และ overlay

| ค่าตั้ง | พฤติกรรม |
|---|---|
| Shrink to Fit (`autoShrink`, `autoShrinkMinSize`) | ย่อฟอนต์จนข้อความพอดีกล่อง ทั้งใน PDF และ preview คำที่ยาวกว่ากล่องยังถูกหักกลางคำ |
| Can shrink (ข้อความ) | ข้อความว่างถูกถอดออกและไม่วาดอะไร |
| Hide zeros (`hideZeros`) | ค่าศูนย์พิมพ์เป็นช่องว่าง |
| Font family | เลือกได้ 9 family: Sarabun, Noto Sans Thai, Noto Serif Thai, Prompt, Kanit, IBM Plex Sans Thai และ Liberation สาม family ชื่อที่ไม่รู้จักและชื่อเก่าเปิดเป็น Sarabun glyph ที่ family ไม่มีจะถอยไปใช้ Sarabun |
| Subreport → Report | เฉพาะ template รูปแบบ designer โหลดรายการผ่าน host ("Available when opened from Backstage") |
| Subreport → master / child field | ต้องเลือกทั้งคู่: "Pick both a master field and a child field, or this subreport prints nothing." |
| Subreport → parameters | แถว Name / Expression ที่ส่งลงไปให้รายงานลูก |
| Overlay / Watermark | Show overlay, Image, Opacity และ **Show in PDF only** (ซ่อนสำเนาบน canvas แต่ PDF พิมพ์เสมอ) |

### 6.5 แป้นพิมพ์

Ctrl/⌘+X ตัด, Ctrl/⌘+A เลือกทุก element ในหน้าที่เปิด และปุ่มลูกศรขยับทีละ 1 px (Shift: 10 px; ตามระยะ grid เมื่อ snap) การกดขยับต่อเนื่องนับเป็น undo ครั้งเดียว และการลบหลาย element ก็เป็น undo ครั้งเดียว shortcut ไม่ทำงานในช่องกรอก, dialog, preview และขณะเมนู popup เปิดอยู่

### 6.6 Preview, viewer และการส่งออก

- **ตัวเลื่อนหน้า** (หน้าแรก / ก่อนหน้า / ช่องเลขหน้าจาก M / ถัดไป / สุดท้าย) ใน preview ของ designer และใน `CarmenReportViewer` ซ่อนเมื่อมีหน้าเดียว
- Viewer รับ prop `parameters` และเทียบตามค่า ยังไม่มีหน้าจอใดเรียกใช้ Viewer
- **การส่งออก** ใน designer และ viewer:

| ส่งออก | ผลลัพธ์ |
|---|---|
| PDF | engine เดียวกับที่ server ใช้ render |
| Export Excel (layout) | ชีต "Report": คอลัมน์จากขอบ element, merge cell, style, ตัวเลขเป็นตัวเลข และมีชีตข้อมูลดิบหนึ่งชีตต่อ data source |
| Export Excel (data only) | ชีต "Data": แถวของ data band โดยหัวคอลัมน์มาจาก header band ที่ตรงคอลัมน์ที่สุด ตัวเลขยาว ๆ ยังเป็นข้อความ ข้อความเงินอย่าง `฿1,234.50` หรือ `1,234.50 บาท` อ่านเป็นตัวเลข |
| Export CSV | แถวของ data band, UTF-8 มี BOM, ขึ้นบรรทัดแบบ CRLF ช่องที่ขึ้นต้นด้วย `=`, `+`, `-` หรือ `@` ถูกกันไม่ให้กลายเป็นสูตร |

Excel และ CSV มีเฉพาะในเบราว์เซอร์ micro-report และ CLI `report-render` ยังส่งออกได้แค่ PDF

## 7. พฤติกรรมของ engine และการพิมพ์ (เพิ่ม 2026-12-02 → 2026-12-03)

ทั้งหมดนี้อยู่ใน engine ที่ใช้ร่วมกัน จึงมีผลทั้งกับ preview ของ designer และกับการพิมพ์ผ่าน micro-report เมื่อ micro-report นำ `report-render` ที่ build ใหม่มาใช้แล้ว (micro-report `0d68f08`…`c798120`)

| ความสามารถ | พฤติกรรม |
|---|---|
| หลาย data band | data band ทุกตัวพิมพ์ตามลำดับ band แต่ละตัววน source ของตัวเอง group header เป็นของ data band ตัวถัดลงไป ส่วน group footer และ detail band เป็นของ data band ก่อนหน้า `RowNumber` / `AbsRowNumber` นับในแถวของแต่ละ band report footer เห็นแถวของ data band แรก data band ที่ผูก source ที่ template ไม่ได้ประกาศจะถูกข้าม |
| group ซ้อนหลายชั้น | `groupExpression` ที่ไม่ซ้ำกันแต่ละตัวคือหนึ่งชั้น เรียงตามลำดับ band มี header และ footer ต่อชั้น คีย์ group และคีย์เรียงเป็นชื่อ field หรือ `=สูตร` ได้ |
| หลายคอลัมน์ | data, detail และ group band ไหลเป็นคอลัมน์ band อื่นเต็มความกว้าง |
| ตาราง | แตกข้ามหน้าที่ขอบแถวและพิมพ์แถวหัวซ้ำ cell ยังไม่อ่าน vertical align, กรอบ และการตัดคำ |
| Conditional format | ใช้สีพื้น, สีฟอนต์, ตัวหนา, ตัวเอน และขีดเส้นใต้ กรอบเก็บไว้แต่ไม่วาด |
| การวาด | vertical align, ขีดเส้นใต้ และกรอบของข้อความ; การหมุน; สี่เหลี่ยมมุมมน; เส้นประ/จุด; image fit (contain / cover / fill); ระดับแก้ผิดของ QR L/M/Q/H |
| Subreport | รายงานลูกพิมพ์หนึ่งครั้งต่อแถวของ parent และต่อหน้าถัดไปที่ขอบแถวของลูก ลึกได้ชั้นเดียว (subreport ซ้อนพิมพ์ว่าง) ไม่เกิน 5000 แถวต่อ instance ("N more rows not printed") micro-report ใส่ template และแถวของลูกไว้ใต้ `__subreports` ใน `data.json` |
| Overlay | วาดทุกหน้า กึ่งกลาง ย่อให้พอดี ตามค่า opacity ที่ตั้ง |
| ฟังก์ชันวันที่ | `Now`, `Today`, `Date(y,m,d)`, `ToDate(text, mask?)`, `Year` / `Month` / `Day` / `Hour` / `Minute` / `Second` / `DayOfWeek`, `AddDays` / `AddMonths` / `AddYears`, `DateDiff` วันที่ในฟังก์ชันข้อความพิมพ์เป็นข้อความวันที่ การ `+` / `-` กับวันที่ได้ค่าว่าง (ใช้ `AddDays` / `DateDiff` แทน) |
| Mask วันที่ | `yyyy yy bbbb bb` (`bbbb` = ปีพุทธศักราช), `MMMM MMM MM M dddd ddd dd d HH H hh h mm ss tt`; `[th]` / `[en]` เลือกภาษาของชื่อเดือน ชื่อวัน และ AM/PM; `'…'` เป็นข้อความตรงตัว; วันที่เกินช่วงถูกปฏิเสธ |
| Mask ตัวเลข | แบ่งส่วน `บวก;ลบ;ศูนย์` เช่น `#,##0.00;(#,##0.00)` พิมพ์ `(5.00)` `%` คูณ 100 (`0.0%`) ข้อความรอบตัวเลขพิมพ์ตามที่เขียน (`฿#,##0.00`, `#,##0.00 บาท`) ค่าติดลบใส่ `-` หน้าทั้งก้อน (`-฿5.00`) ตัวคั่นเป็น `,` และ `.` เสมอ |
| ตัวแปรระบบ | `PageNumber`, `TotalPages`, `RowIndex`, `RowNumber` (นับใหม่ทุก group ชั้นในสุด เท่ากับ `Row#` ของ FastReport), `AbsRowNumber` (`AbsRow#`) `[PageNumber]` ในข้อความธรรมดาพิมพ์ออกมาตรงตัว ต้องใช้ในสูตร `=` |

### 7.1 QR ลิงก์และตราแก้ไข

งานพิมพ์ FastReport ได้ QR ของเอกสารและตราแก้ไขที่ micro-report แทรกให้ตอนพิมพ์ ตอนนี้ template ของ designer ได้แบบเดียวกันผ่านพารามิเตอร์สองตัว (carmen-backstage `6bdb47a6`, `b4e30c66`, `ad50cbfa`; micro-report `c798120`)

| พารามิเตอร์ | ค่า | ส่งเมื่อ |
|---|---|---|
| `Report.QrLink` | `<FRONTEND_BASE_URL>/qr/<type>/<id>?bu=<bu_code>` | การพิมพ์ list ของเอกสารใบเดียว (`filters.PrintSingle`) และการพิมพ์เอกสารที่มีลิงก์ PDF ที่ส่งออกและส่งทางอีเมล (`ExportReportWithExternalData`) ได้ `""` |
| `Report.Revision` | `Rev. <revision> (dd/MM/yyyy)` โดยวันที่คือวันที่บันทึก template ล่าสุดตามเวลา ICT ไม่มีส่วนวันที่ถ้าไม่รู้ | ทุกการพิมพ์ของ designer ได้ `""` ถ้า template ไม่มี revision |

- micro-report ส่งทั้งสองคีย์เสมอ (`reportParams`, `service/designer_params.go`) engine อ่านคีย์ที่ไม่มีเป็น `""` ไม่ใช่ข้อความ `[Report.QrLink]`
- element `qrcode` ที่ค่าว่างไม่วาดอะไรทั้งใน PDF และ preview มุมมองออกแบบยังแสดงตัวแทนให้วางตำแหน่งได้
- พารามิเตอร์ทั้งสองอยู่ใน tree แทรกของ designer พร้อมคำอธิบาย preview เติมค่าตัวอย่างให้เห็นว่าไปอยู่ตรงไหน
- **ตัวแปลง FRX ใส่ให้** เป็น element ธรรมดาที่แก้ได้:
  - element `qrcode` ชื่อ `QrLink` (ค่า `[Report.QrLink]`, ระดับ `L`, ประมาณ 44 หน่วย FastReport) ในที่ว่างมุมขวาบนของ band แรกที่พิมพ์บนหน้าแรก (report title ถ้าไม่มีก็ page header) ถ้าไม่มีที่ว่างจะไม่ใส่ QR และทิ้งบันทึก info
  - ข้อความสีเทา `[Report.Revision]` แยกอีกตัว วางทางขวาของข้อความ `Print On [Date]` ทุกตัว ใน band เดียวกัน ถ้าไม่มีที่จะข้ามและทิ้งบันทึก info ข้อความ Print On เองไม่ถูกแก้
- **ลำดับ deploy:** micro-report ก่อน แล้วค่อย Backstage `report-render` รุ่นเก่าพิมพ์ข้อความ `[Report.QrLink]` ออกมาตรงตัวเมื่อไม่มีพารามิเตอร์

### 7.2 ส่วนที่ตัวแปลง FRX เพิ่ม

| ข้อมูลใน FRX | แปลงเป็น |
|---|---|
| `AutoShrink="FontSize"` | `autoShrink` ของข้อความ |
| Total แบบ `[x] != "" ? 1 : 0` (FastReport นับข้อความว่างด้วย) | `Sum('=If(({x} ?? "") != "", 1, 0)')` |
| `ChildBand` ใต้ group header | group header ตัวถัดไปของ group เดียวกัน |
| `TextRenderType="HtmlTags"` | `<br>` → ขึ้นบรรทัดใหม่; `<b>` / `<i>` / `<u>` ถูกถอดพร้อมบันทึก info; แท็กอื่นเตือน |
| CheckBox ที่ `HideIfUnchecked="true"` | ข้อความ ✓ ฟอนต์ IBM Plex Sans Thai แสดงเมื่อ expression เป็นจริง |
| `HideZeros` | `hideZeros` ของข้อความ |
| flag `bool` ใน script ที่กำหนดค่าครั้งเดียวแบบไม่มีเงื่อนไข | แทนค่าลงในสูตร |
| `[Row#]` / `[AbsRow#]` | `RowNumber` / `AbsRowNumber` |
| Format แบบ Currency / Percent / Custom | mask ตัวเลข (th-TH เมื่อ `UseLocale`) |
| Mask วันที่ | คงแบบ th-TH (`yyyy` → `bbbb`, ชื่อเดือนและวันภาษาไทย) |
| `KeepTogether` ของ GroupHeader, `CanShrink`, `PrintOnBottom` ของ ReportSummary | ค่าตั้งใน §6.3 |
| คำเตือนของตัวแปลง | เขียนลง `report.reviewNotes` และแสดงในแผง Check |

ที่ยังไม่แปลง: object Table, Barcode, Matrix และ Subreport, `StartNewPage` ของ data band และ method วันที่ของ C#

## 8. Edge Cases

| กรณี | พฤติกรรม |
|---|---|
| เปลี่ยนรูปแบบของเทมเพลตที่บันทึกแล้ว | ทำไม่ได้ใน UI และ API ตอบ `REPORT_TEMPLATE_FORMAT_LOCKED` ให้ใช้ Duplicate / Convert แทน |
| วาง `.frx` ลงในเทมเพลต designer | บันทึกไม่ได้ด้วย `REPORT_TEMPLATE_CONTENT_FORMAT_MISMATCH` |
| ไม่ได้เลือก BU ตัวอย่าง | designer เปิดโดยไม่มี source จริง ใช้และบันทึก JSON ตัวอย่างที่วางในแผง Data |
| โหลด data source ไม่สำเร็จ | designer ยังเปิดได้ พร้อม "Could not load data sources: …" |
| สำเนา v2 ที่แปลงก่อน 2026-12-03 | ไม่มี QR และตราแก้ไข และไม่มี Shrink to Fit, Can shrink หรือ Keep group together จาก FRX ต้องแปลงใหม่หรือตั้งค่าเอง |
| Subreport ที่เลือกแค่ report | ไม่พิมพ์อะไรจนกว่าจะตั้งทั้ง master field และ child field |
| Subreport ซ้อนใน subreport | ตัวในพิมพ์ว่าง |
| ต้องการ Excel หรือ CSV จากการพิมพ์ฝั่ง server | ยังไม่มี micro-report render ได้แค่ PDF |
| หลาย data band กับการส่งออกแบบ data only | คอลัมน์มาจาก data band แรก แถวของ band อื่นถูกจัดลงคอลัมน์เหล่านั้น |

## 9. แหล่งข้อมูลอ้างอิง

- `../carmen-backstage/src/pages/ReportTemplateEdit.tsx`, `src/pages/reportTemplates/{CarmenReportDesignerOverlay,templateFormat}.tsx`, `src/utils/designerReport.ts`, `src/carmenReportDesigner/` (engine, `convert/frx`, `cli/report-render.ts`, `utils/{validateReport,formulaCatalog,exportGrid}.ts`, `engine/{params,subreports,fontFamilies,overlay}.ts`, `lib/components/PropertyPanel/{BandConditions,TextEditorDialog,SubreportProperties}.tsx`)
- `../carmen-backstage/docs/report-designer/fastreport-gap-matrix.md` (เทียบความสามารถกับ FastReport ทีละข้อ ตรวจซ้ำ 2026-12-03)
- `../carmen-backstage/docs/superpowers/specs/2026-11-30-report-designer-xml-format-design.md`, `2026-11-30-report-designer-in-tree-design.md`, `designer-preview-sample-data-design.md` และ spec ของ 2026-12-02 / 2026-12-03 (`report-qr-revision`, `report-excel-layout-csv`, `report-validate-panel`, `report-expression-tree`, `report-band-conditions-ui`, `report-shrink-bottom-keepgroup`, `report-text-auto-shrink`, `report-engine-date-functions`, `report-designer-honest-settings`)
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/report-template/` (`contentMatchesFormat`, `SNAPSHOT_FIELDS`); migration `20261130100000_report_template_format`
- `../micro-report/` — การแยกเส้นทาง render ของ designer, `designer-sources`, `service/designer_params.go` (`reportParams`), `service/designer_render.go`, `service/template_report_revision.go` (`revisionStamp`), `report-render/` ที่ vendor ไว้
- [Report Templates](/th/backstage/report-templates), [Data Model](/th/backstage/report-templates/data-model), [XML Spec](/th/backstage/report-templates/xml-spec), [UI Screens](/th/backstage/report-templates/ui-screens)
