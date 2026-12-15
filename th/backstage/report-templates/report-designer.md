---
title: Report Template — ตัวออกแบบรายงาน (Report Designer)
description: Carmen Report Designer — การล็อก template_format, overlay ของ designer, XML CarmenReport, การแก้ไข (แผง property ที่ขับด้วย schema, แผง Check, ค่าตั้ง band/element, การผูกข้อมูล chart), การพิมพ์ของ engine, PDF และ Excel ฝั่ง server, QR ลิงก์และตราแก้ไข
published: true
date: 2026-12-15T12:00:00.000Z
tags: book/backstage, report-templates, report-designer
editor: markdown
dateCreated: 2026-12-02T12:19:10.000Z
---

# Report Template — Report Designer

> **At a Glance**
> **รูปแบบ:** `fastreport` (XML `.frx`) · `carmen_report_designer` (XML `<CarmenReport>`) — คอลัมน์ `template_format` เลือกตอนสร้างแล้วล็อก &nbsp;·&nbsp; **Editor:** `CarmenReportDesignerOverlay` เต็มจอ โหลดแบบ lazy จาก `carmenReportDesigner/` (engine TypeScript ล้วน; อยู่ใน **plugin reporting** ตั้งแต่ 2026-12-04 คือ `../carmen-backstage-plugin-reporting/carmenReportDesigner/` mount ที่ `src/plugins/reporting/carmenReportDesigner/`; ก่อนหน้านั้นคือ `src/carmenReportDesigner/`) &nbsp;·&nbsp; **Data source:** `POST api-system/report-templates/designer-sources?bu_code=` (`report_template.read`) &nbsp;·&nbsp; **Render:** micro-report → Node CLI `report-render` → PDF บน micro-file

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
| ผลลัพธ์ | PDF เก็บบน micro-file ลิงก์ใช้ได้ 1 ชั่วโมง ไฟล์เก็บ 720 ชั่วโมง **Excel (เฉพาะเทมเพลต list ตั้งแต่ 2026-12-04):** CLI ตัวเดียวกันรันด้วย `--format xlsx` และคืนไบต์ของ workbook ใน response (ไม่ผ่าน micro-file) ดู §6.6 |
| ข้อมูลของ designer | `POST /api/:buCode/report/designer-sources` (gateway ของ Backstage เป็น proxy) คืน source ที่ designer ใช้ตอนเปิด |

| Error | HTTP | เมื่อไร |
|---|---|---|
| `REPORT_RENDER_UNAVAILABLE` | 503 | ไม่มี binary ของ renderer หรือรันไม่ได้ |
| `REPORT_TEMPLATE_INVALID` | 422 | parse เนื้อหาเป็นเนื้อหา designer ไม่ได้ |
| `REPORT_RENDER_FAILED` | 502 | renderer จบด้วย error |

## 6. ความสามารถในการแก้ไขของ designer (เพิ่ม 2026-12-02 → 2026-12-09)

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

**Excel ฝั่ง server (เพิ่ม 2026-12-04, carmen-backstage `d92e805a`, micro-report `2dda42e`, backend `d7fcd7893`)** `report-render <report> <data.json> -o out.xlsx --format xlsx` เขียน workbook สองชีต: layout ของรายงาน (`addLayoutSheet` ตาราง layout เดียวกับ Export Excel ในเบราว์เซอร์) และข้อมูล (`addDataSheet`) ไม่อ่านฟอนต์ และชื่อชีตมาจากข้อความ locale ของ CLI (`excelLayoutSheet`, `excelDataSheet`) `--format` รับแค่ `pdf` (ค่าเริ่มต้น) หรือ `xlsx`

| ชั้น | Endpoint | พฤติกรรม |
|---|---|---|
| Backstage gateway | `POST /api/:bu_code/reports/export-excel` body `{ template_id, filters }` | ส่งไบต์จาก micro-report ต่อโดยไม่แปลง ตั้ง `Content-Disposition`, `X-Row-Count` และ `Access-Control-Expose-Headers: Content-Disposition, X-Row-Count` เพื่อให้ SPA ข้าม origin อ่านได้ ชื่อไฟล์สำรอง `export.xlsx` 400 เมื่อ export เทมเพลตไม่ได้ |
| micro-report | `POST /api/:buCode/report/export-excel` | `ExportExcel`: โหลดเทมเพลต **เฉพาะเทมเพลต list ของ Carmen Report Designer** (`IsDesigner()` และ `template_type = list` ไม่เช่นนั้น `ErrExcelNotSupported` → 400) ต้องมี **`allow_run`** (ไม่ใช่ `allow_export` และไม่ต้องมี Export XML เทมเพลตที่ปิด run ตอบ `REPORT_TEMPLATE_UNAVAILABLE` `run_disabled` ตามปกติ) สร้างแถวและพารามิเตอร์เหมือนการพิมพ์ PDF แล้ว render ด้วย format `xlsx` และตรวจว่าผลลัพธ์ขึ้นต้นด้วย zip magic `PK\x03\x04` ชื่อไฟล์ `<slug>_<yyyyMMdd_HHmmss ICT>.xlsx` header `X-Row-Count` = จำนวนแถวหลัก |
| รายการเทมเพลต | `has_excel` ต่อเทมเพลต | `true` สำหรับเทมเพลต list แบบ designer ที่เปิด `allow_run` เพื่อให้ client แสดงปุ่มได้ |

Excel ของเทมเพลต **form**, เทมเพลต FastReport หรือเทมเพลตที่ปิด `allow_run` ไม่มีฝั่ง server การ deploy ต้อง build `report-render` ที่ vendor ใน micro-report ใหม่จาก `d92e805a` ขึ้นไป (micro-report `25f6c3c`) binary เก่าไม่รับ `--format`

### 6.7 ค่าตั้งของ element ที่เพิ่ม 2026-12-04

| ค่าตั้ง (แผง property) | ใช้กับ | พฤติกรรม |
|---|---|---|
| **Grow to band bottom** (`growToBottom`, `<Extra>`; FastReport `GrowToBottom`) | element ทุกชนิด | เมื่อ band ขยาย (ข้อความของข้างเคียงขึ้นบรรทัดใหม่) element จะถูกยืดลงถึงความสูงของ band ที่จัดวางแล้ว cell ในแถวเดียวกันจึงสูงเท่ากัน element ที่ถึงขอบล่างอยู่แล้วไม่เปลี่ยน เมื่อ band ถูกแบ่งข้ามหน้า แต่ละส่วนจะปรับ cell ที่ยืดให้พอดีความสูงของส่วนนั้น cell ที่เริ่มต่ำกว่าส่วนนั้นคงความสูงเดิม |
| **Move down when above grows** (`shiftMode`, `<Extra>`; FastReport `ShiftMode`) | element ทุกชนิด | `Always` (ค่าเริ่มต้น เมื่อไม่ตั้ง): เลื่อนลงตามการขยายของ element ที่อยู่เหนือ `Never`: อยู่ที่เดิมตามที่ออกแบบ `Only when directly below` (`whenOverlapped`): เลื่อนเฉพาะเมื่อซ้อนทับ element ที่ขยายในแนวนอน ใช้กับ element ที่เริ่มต่ำกว่าขอบล่างเดิมของ element ที่ขยาย |
| **ขอบของ conditional format** | element ข้อความและ rectangle | conditional format ตั้งขอบรายด้านได้ (บน / ล่าง / ซ้าย / ขวา, style, สี และตั้งแต่ reporting 1.1.0 ความหนา; "none" เอาขอบนั้นออกเพื่อให้เห็นขอบของ element เอง) ด้านที่ format ไม่ตั้งคงขอบของ element เอง format หลังชนะ เฉพาะข้อความและ rectangle ที่พิมพ์ขอบ จึงมีแถวนี้เฉพาะสองชนิดนี้ |
| **ตาราง cell** vertical align, ขอบ, word wrap | cell ของตาราง | PDF อ่านค่าเหล่านี้แล้ว vertical align `top` / `bottom` / กลาง (ค่าเริ่มต้น) ขอบของ cell วาดทับเส้น grid word wrap ค่าเริ่มต้น **เปิด** เมื่อไม่ตั้ง และมีแต่ `false` ที่ระบุชัดเท่านั้นที่ให้ข้อความอยู่บรรทัดเดียว preview และแผงตรงกัน (สวิตช์ค่าเริ่มต้นแสดงเปิด cell ใหม่สร้างด้วยค่าเปิด) |
| **การผูกข้อมูลของ chart** | chart | **Category field** แปลงแต่ละค่าที่ไม่ซ้ำของฟิลด์ (ตามลำดับที่ปรากฏครั้งแรก) เป็นหนึ่ง category ทุก series มี **Value field** และ **Aggregate** (Sum, Count, Average, Min, Max; ไม่ตั้ง = Sum) category field ว่าง = ข้อมูลคงที่แบบเดิม แก้เป็น **Categories** และ **Values** คั่นด้วยจุลภาค เพิ่มและลบ series ได้ (เหลืออย่างน้อยหนึ่ง) aggregate ตามความหมายของ Sum / Avg / Min / Max / Count ใน formula engine: `Count` ที่ไม่มี value field นับแถว ถ้ามีนับค่าที่ไม่ใช่ null ค่าที่ไม่ใช่ตัวเลขถูกข้าม bucket ว่างเป็น 0 |

`growToBottom` และ `shiftMode` เก็บเป็น key `<Extra>` `report-render` รุ่นเก่าจึงเพิกเฉยแทนที่จะล้มเหลว chart จะ "ผูก" เมื่อตั้ง `categoryField` และอย่างน้อยหนึ่ง series มี value field หรือเป็น count engine ผูกจากแถวของ data band ก่อนวาด ทั้งใน micro-report ด้วย (carmen-backstage `229021e2`, `fc5ac046`, `971e088d`)

### 6.8 แผง property ที่ขับด้วย schema (reporting 1.1.0–1.1.1, 2026-12-09)

**ทำไมถึงเปลี่ยน** ผู้ใช้ที่ทำงานกับ template ที่แปลงมาจาก FastReport รายงานว่าค่าบางค่า "หายไป" จากแผง property การตรวจเมื่อ 2026-12-09 พบว่าไม่มีข้อมูลหายตอน save/load: key ที่ไม่รู้จักวนกลับครบผ่าน `<Extra>` สิ่งที่ขาดคือ **ช่องควบคุม**: แผงของ element แต่ละชนิดเขียนด้วยมือ property ที่ตัวแปลงเขียนหรือ engine อ่านจึงอาจไม่มีแถวให้เห็น Reporting 1.1.0 (plugin PR #2–#4) แทนแผงที่เขียนด้วยมือด้วย **property schema** ที่ render ด้วย renderer ตัวเดียว ส่วน 1.1.1 แก้ป้ายด้านและปุ่ม segmented ที่ตัดคำ "Bottom" model ของรายงาน รูปแบบ XML, engine และตัวแปลง FRX ไม่เปลี่ยน template ที่เปิดแล้วบันทึกโดยไม่แก้จึงได้ไฟล์เหมือนเดิมทุกไบต์

#### 6.8.1 สิ่งที่ผู้ใช้เห็น

| ส่วน | พฤติกรรม |
|---|---|
| Section | ลำดับคงที่: **Basic**, **Layout**, **Text**, **Font**, **Appearance**, **Border**, **Padding**, **Data**, **Behavior** (ภาษาไทย: พื้นฐาน, เลย์เอาต์, ข้อความ, …) section ที่ไม่มีแถวสำหรับ element นั้นไม่แสดง ตามด้วย section เฉพาะ (chart, table และ cell, subreport) และ **Conditional Format** |
| แถวที่เพิ่มเพื่อปิดช่องว่างจาก FRX | **Print On** (`printOn` รายการ checkbox ของชนิด band: "Print only in these band types. Leave all unchecked to print everywhere."), **Auto Size** ของข้อความ (`autoSize`), **ความหนา** ขอบรายด้าน (ข้อความ, cell ของตาราง, conditional format), **Borders** รายด้านของ rectangle ("Per-side borders; overrides Border colour/width."), **Line Width** (`lineWidth`, px), ตัวเลือก data field ของ barcode และ QR code, **ขนาด** ของ QR |
| ค่าที่ไม่อยู่ในรายการ | ค่าที่บันทึกไว้แต่ไม่ใช่ตัวเลือกของ select (เช่นรูปแบบ barcode `QR` จาก FRX) แสดงเป็นตัวเลือกเพิ่ม การเปิดแผงจึงไม่เขียนทับค่า |
| หน่วย | ความยาว (ตำแหน่ง ขนาด padding) ใช้หน่วยของไม้บรรทัดและแสดงเป็นท้ายช่อง ตัวเลขอื่นแสดง `px`, `pt`, `°` หรือ `%` |
| คำอธิบาย | ป้ายของทุกแถวมีคำอธิบายหนึ่งบรรทัด (EN และ TH) เป็น tooltip ช่องค้นหาจับทั้งป้าย **และ** คำอธิบาย |
| การจัดวาง | คอลัมน์ป้าย 38% (อย่างน้อย 96 px) ป้ายยาวตัดขึ้นบรรทัดใหม่ แถวกว้าง (Text, Border, Padding, Print On) วางป้ายไว้บรรทัดของตัวเอง เมื่อแผงแคบกว่า 280 px ทุกแถวจะวางป้ายไว้เหนือช่องแก้ไข |
| Section ที่ย่อไว้ | จำแยกตาม section ตลอดเวลาที่ designer เปิดอยู่ แม้เปลี่ยน selection ไม่บันทึกลงรายงาน |
| เลือกหลาย element | แสดงเฉพาะแถวที่ element ทุกชนิดที่เลือกมีร่วมกัน ค่าที่ต่างกันแสดง `—` ("Mixed" / "หลายค่า") การแก้หนึ่งครั้งเขียนลงทุก element ที่เลือกเป็น undo **หนึ่ง** ขั้น และเปลี่ยนเฉพาะฟิลด์ที่แก้ เช่นเปลี่ยนขนาดฟอนต์ของข้อความสามตัวแล้วแต่ละตัวยังคง family, ตัวหนา และสีของตัวเอง ช่องแก้แบบรวม (borders, padding) แสดงค่าผสมแยกรายด้าน ปุ่ม ƒ (expression), dialog Edit text, section เฉพาะ และ Conditional Format ถูกซ่อน |
| แถวของ band | แสดงเฉพาะกับชนิด band ที่ใช้ได้: group expression ที่ group header และ group footer; data source, filter และ sort ที่ data band; Print on bottom ที่ report footer; Keep group together ที่ group header แถวอื่นของ band แสดงทุก band |
| ขอบ | เลือก style ให้ด้านที่ยังไม่มีขอบจะสร้างด้านนั้นด้วยความหนา 1 และสีดำ หลังจากนั้นการเปลี่ยน style ความหนา หรือสีจะเขียนเฉพาะฟิลด์นั้น (ก่อน 1.1.0 การเปลี่ยน style รีเซ็ตความหนาเป็น 1 และสีเป็นดำ) style `none` ลบด้านนั้น ช่องความหนาและสีปิดไว้เมื่อด้านนั้นไม่มีขอบ |
| ค่าเริ่มต้น | property ที่เป็น optional แสดงค่าเริ่มต้นเมื่อไม่มี key การเลือกค่าเริ่มต้นจะลบ key ออกอีกครั้ง และช่องตัวเลขที่ถูก focus แต่ไม่ได้แก้จะไม่เขียนอะไร |

**Undo** การแก้ element จะรวมกัน: snapshot ใหม่เริ่มเมื่อ selection เปลี่ยนหรือหยุดไป 1 วินาทีขึ้นไป การพิมพ์ตัวเลขจึงเป็นหนึ่งขั้น การเลือกจาก switch, select, segmented และ checkbox เป็นขั้นของตัวเองเสมอ การกระทำที่ไม่ได้เขียนอะไรไม่สร้างขั้น การแก้ band ใช้กฎ 1 วินาทีเดียวกันต่อ band และชุดฟิลด์ การเปลี่ยน data source ไม่อยู่ในประวัติ undo (เหมือนการเพิ่มและลบ)

**Data source (แท็บ Data)** source แบบ JSON, API และ database มีปุ่ม **Edit** หลังเพิ่มแล้ว ฟอร์มในบรรทัดแก้ชื่อได้ รวมถึง URL และ GET/POST ของ API หรือ connection string และ SQL query ของ database **Save** หรือ Enter ในช่องบรรทัดเดียวเพื่อบันทึก (Enter ไม่ทำงานระหว่างที่ IME ภาษาไทยหรือภาษาอื่นกำลังประกอบคำ) Escape เพื่อยกเลิก ชื่อว่างแสดง "Name is required" ("ต้องระบุชื่อ") ชื่อที่ source อื่นใช้อยู่แสดง "Another source already uses this name" การเปลี่ยนชื่อแสดง "Expressions that use the old name must be updated" ("นิพจน์ที่อ้างชื่อเดิมต้องแก้ตามด้วย"): expression **ไม่ถูก**เขียนใหม่ให้ การเปลี่ยน URL, method, connection string หรือ query จะดึงรายการฟิลด์ใหม่

**ข้อมูลคงที่ของ chart** ค่าที่คั่นด้วยจุลภาคแต่ไม่ใช่ตัวเลขแสดง "Not a number: …" ("ไม่ใช่ตัวเลข: …") ใต้ช่องและไม่ถูกบันทึก ก่อน 1.1.0 ค่าเหล่านี้ถูกบันทึกเป็น 0

#### 6.8.2 schema อยู่ที่ไหน (สำหรับนักพัฒนา)

```
carmen-backstage-plugin-reporting/carmenReportDesigner/lib/components/PropertyPanel/
  schema/types.ts          PropDef, EditorKind, SectionId, SECTION_ORDER, Coverage<T>, NotInPanel
  schema/common.ts         แถวที่ทุก element มี (name, x, y, width, height, rotation,
                           visible, locked, growToBottom, shiftMode, printOn)
  schema/<type>.ts         Coverage หนึ่งชุดต่อชนิด element: text, rectangle, line, image, barcode,
                           qrcode, crosstab, chart, table, subreport
  schema/index.ts          schemaFor(type) = แถว common + แถวของชนิด
  schema/editors.tsx       editor หนึ่งตัวต่อ EditorKind
  schema/SchemaSections.tsx  render แถวเป็น section และคำนวณค่าผสม
  schema/multi.ts          sharedDefs (หลาย element), valueOf (ตรวจค่าผสม)
  schema/borders.ts        bordersWrites (กฎของขอบข้างบน)
  bandApplies.ts           BAND_PROP_APPLIES (แถวของ band -> ชนิด band)
  ElementProperties.tsx    section จาก schema, ตามด้วย editor เฉพาะ, แล้ว Conditional Format
  PropertyPanel.tsx        snapshotForElements / editBand (การรวม undo)
carmenReportDesigner/store/designerState.ts   updateElements(ids, writes), propSectionOpen
carmenReportDesigner/utils/pathWrite.ts        getPath / setPath บน path แบบจุด
carmenReportDesigner/i18n/{en,th}.ts           ข้อความ props.<label> และ props.<help>
```

หนึ่งแถวคือหนึ่ง `PropDef`:

```
PropDef {
  key       path แบบจุดเข้าไปใน element เช่น "font.size", "padding.top"
            (เป็น key ของ expressions ด้วยเมื่อมี bind)
  label     key i18n ใต้ props         help   key i18n ใต้ props (tooltip)
  section   basic | layout | text | font | appearance | border | padding | data | behavior
  editor    text | textarea | number | length | color | switch | select | segmented
            | field | fontFamily | bandTypes | padding | borders
  unit?     ruler | px | pt | deg | pct
  options?  [{ value, label }]          bind?   แสดงปุ่ม ƒ ของ expression
  showIf?   (element) -> boolean        optional? + default?   ไม่มี key <-> ค่าเริ่มต้น
  min? max? step?                       wide?   ป้ายอยู่บรรทัดของตัวเอง
}
Coverage<T> = ทุก key ของชนิด element: PropDef[] หรือ { notInPanel: "เหตุผล" }
```

**การเพิ่ม property ให้ชนิด element:**

1. เพิ่มฟิลด์ใน interface ของ element แล้ว `bun run typecheck` จะ fail จนกว่า `Coverage` ของชนิดนั้นใน `schema/<type>.ts` จะระบุ key นั้น เพราะ `Coverage<T>` map ทุก key ของชนิด
2. ใน `schema/<type>.ts` ให้ key นั้นมี `PropDef` อย่างน้อยหนึ่งตัว หรือ `{ notInPanel: "เหตุผล" }` เมื่อแก้ที่อื่น (เช่น `zOrder` แก้ด้วยคำสั่ง arrange, `expressions` แก้ด้วยปุ่ม ƒ, `chartData` และ `tableData` แก้ด้วย editor เฉพาะ)
3. เพิ่มข้อความ `label` และ `help` ใน `carmenReportDesigner/i18n/en.ts` และ `th.ts` (catalog ของ designer เอง ไม่ใช่ `i18n/` ของ plugin)
4. ใช้ `optional: true` คู่กับ `default` เมื่อ key ที่ไม่มีต้องยังคงไม่มี template เดิมจะได้เหมือนเดิมทุกไบต์
5. ทางเขียนใหม่ต้องผ่าน `snapshotForElements` ใน `PropertyPanel.tsx` ห้ามเรียก `pushHistory` เอง การเขียนเป็นคู่ `{ path, value }` ที่ `updateElements` นำไปใช้กับแต่ละ element ห้ามส่ง sub-object ทั้งก้อนที่คัดลอกจาก element ตัวแรก

editor เฉพาะที่ยังอยู่นอก schema: ชนิดและ series ของ chart (`ChartProperties`), table และ cell (`TableProperties`, `CellProperties`), ตัวเลือกรายงาน, master/child field และพารามิเตอร์ของ subreport (`SubreportProperties`), Conditional Format (`ElementProperties`), เงื่อนไขของ band (`BandConditions`), การผูก detail band และ data source (`DataSourcePanel`) แถวของ band ก็ไม่อยู่ใน schema แต่กรองด้วย `BAND_PROP_APPLIES` การค้นหายังเป็นการกรอง DOM ใน `propGridFilter.ts` ซึ่งตอนนี้จับคำอธิบายของแต่ละแถวด้วย

**ไม่มีในแผงโดยตั้งใจ:** editor ของ `Report.parameters`, `styles` และ `variables` ตัวแปลงเขียนค่าว่างและ engine ไม่ได้อ่านตอนพิมพ์ (ค่าพารามิเตอร์มาจาก `Param.*` ของ Dialog XML และ `BU.*`)

## 7. พฤติกรรมของ engine และการพิมพ์ (เพิ่ม 2026-12-02 → 2026-12-04)

ทั้งหมดนี้อยู่ใน engine ที่ใช้ร่วมกัน จึงมีผลทั้งกับ preview ของ designer และกับการพิมพ์ผ่าน micro-report เมื่อ micro-report นำ `report-render` ที่ build ใหม่มาใช้แล้ว (micro-report `0d68f08`…`c798120`) (2026-12-15) reporting 1.1.0–1.2.0 ไม่ได้แก้ไฟล์ของ engine ตัวแปลง หรือ CLI เลย §7 จึงไม่เปลี่ยน และ micro-report ไม่ต้องใช้ `report-render` ใหม่สำหรับรุ่นเหล่านี้

| ความสามารถ | พฤติกรรม |
|---|---|
| หลาย data band | data band ทุกตัวพิมพ์ตามลำดับ band แต่ละตัววน source ของตัวเอง group header เป็นของ data band ตัวถัดลงไป ส่วน group footer และ detail band เป็นของ data band ก่อนหน้า `RowNumber` / `AbsRowNumber` นับในแถวของแต่ละ band report footer เห็นแถวของ data band แรก data band ที่ผูก source ที่ template ไม่ได้ประกาศจะถูกข้าม |
| group ซ้อนหลายชั้น | `groupExpression` ที่ไม่ซ้ำกันแต่ละตัวคือหนึ่งชั้น เรียงตามลำดับ band มี header และ footer ต่อชั้น คีย์ group และคีย์เรียงเป็นชื่อ field หรือ `=สูตร` ได้ |
| หลายคอลัมน์ | data, detail และ group band ไหลเป็นคอลัมน์ band อื่นเต็มความกว้าง |
| ตาราง | แตกข้ามหน้าที่ขอบแถวและพิมพ์แถวหัวซ้ำ cell พิมพ์ vertical align, กรอบ และการตัดคำ (ตั้งแต่ 2026-12-04, §6.7) |
| Conditional format | ใช้สีพื้น, สีฟอนต์, ตัวหนา, ตัวเอน, ขีดเส้นใต้ และตั้งแต่ 2026-12-04 รวมกรอบรายด้าน (element ข้อความและ rectangle; §6.7) |
| การวาด | vertical align, ขีดเส้นใต้ และกรอบของข้อความ; การหมุน; สี่เหลี่ยมมุมมน; เส้นประ/จุด; image fit (contain / cover / fill); ระดับแก้ผิดของ QR L/M/Q/H |
| Subreport | รายงานลูกพิมพ์หนึ่งครั้งต่อแถวของ parent และต่อหน้าถัดไปที่ขอบแถวของลูก ลึกได้ชั้นเดียว (subreport ซ้อนพิมพ์ว่าง) ไม่เกิน 5000 แถวต่อ instance ("N more rows not printed") micro-report ใส่ template และแถวของลูกไว้ใต้ `__subreports` ใน `data.json` |
| การปัดเศษ | `Round`, `Format` และ number mask ปัดครึ่ง **ออกจากศูนย์** หลังลดค่าเหลือ 15 หลักนัยสำคัญก่อน เหมือน .NET Framework และ Excel: `1.005` → `1.01`, `-2.5` → `-3` (แค่ `toFixed` พิมพ์ `1.00`) ค่าขนาด 1e15 ขึ้นไปและค่าที่ไม่ finite กลับไปใช้ `toFixed` (carmen-backstage `2b88cc36`) |
| ผลรวม | `Sum`, `Avg` และ `RunningSum` (formula engine, renderer, chart และ crosstab) บวกแบบ `decimal` ของ C#: ลดแต่ละค่าเหลือ 15 หลักนัยสำคัญแล้วบวกเป็นจำนวนเต็มของตำแหน่งทศนิยมที่เล็กที่สุด `0.1 + 0.2` จึงได้ `0.3` พอดี และ `5.10 + -5.10` ได้ `0` พอดี (เงื่อนไขอย่าง `Sum(...) == 0` เป็นจริง) ค่ารูปแบบ exponent, ทศนิยมเกิน 9 ตำแหน่ง หรือผลรวมเกิน 2^53 กลับไปบวกแบบ float (carmen-backstage `40d62eff`) |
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
| `DataHeaderBand` ที่ `KeepWithData="true"` | group header ได้ `keepTogether` จึงไม่ถูกทิ้งไว้โดดเดี่ยวที่ท้ายหน้า |
| `ShiftMode` (`Never`, `WhenOverlapped`) และ `GrowToBottom` | ค่าตั้งของ element ใน §6.7 |
| ฟิลด์ตัวเลขข้าง `+` (print service ส่ง NUMERIC ของ Postgres เป็นข้อความ) | ห่อด้วย `ToNumber` `[X.NetAmt] + [X.Discount]` จึงบวกกันแทนการต่อข้อความ เว้นแต่อีกข้างเป็นข้อความ |
| คอลัมน์จำนวนเต็ม, `[Row#]`, count และ Sum/Min/Max ของคอลัมน์จำนวนเต็ม | ถือเป็นจำนวนเต็ม: ต่อกับข้อความแล้วพิมพ์ไม่มีศูนย์ทศนิยม, `ToString()` เป็นข้อความธรรมดา และคอลัมน์จำนวนเต็มข้าง `+` ถูกห่อด้วย `ToNumber` |
| `<Total Name="Sum_X"` / `"Group_X"` ที่ `Expression="0"` ซึ่ง micro-report เขียนทับเป็นผลรวมของคอลัมน์ X | เชื่อเป็นผลรวมที่แน่นอนเมื่อ X เป็นคอลัมน์ของ main source, `Sum_` อยู่ใน report summary และ `Group_` อยู่ใน group footer เดียว ไม่เช่นนั้นยังเตือน |
| number mask บนฟิลด์ตัวเลข, `ToLower` / `ToUpper` / `Trim` บนข้อความ และคำแปลใดที่ผลต่างจาก C# ไม่ได้ | แปลเงียบ ๆ: เป็นบันทึก **info** ไม่ใช่บันทึก "Check it" (จัดประเภทตามชนิดของ operand ไม่ใช่ตามข้อความสูตร) |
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
| ต้องการ Excel จากการพิมพ์ฝั่ง server | ใช้ได้กับเทมเพลต **list** แบบ designer ที่เปิด `allow_run` (§6.6) เทมเพลต form, FastReport และเทมเพลตที่ปิด run ถูกปฏิเสธ (400 / `run_disabled`) |
| ต้องการ CSV จากเทมเพลต designer ฝั่ง server | designer ไม่มี: CSV คือเส้นทาง Export XML แยกต่างหาก (`allow_export` + Export XML) และการส่งออก CSV ในเบราว์เซอร์ |
| ส่งออก Excel บน server ที่ `report-render` เก่า | ยังไม่ได้ตรวจกับ binary เก่า: มันเก่ากว่า `--format` จึงคาดว่า run จะล้มเหลว (ข้อผิดพลาด render, §5 `REPORT_RENDER_FAILED`) ให้ deploy micro-report ใหม่พร้อม CLI ที่ vendor ใหม่ |
| ผลรวมที่เหลือเศษ float (เช่น `0.30000000000000004`) | ไม่เกิดกับ `Sum` / `Avg` / `RunningSum` อีก: บวกแบบทศนิยม (§7) |
| หลาย data band กับการส่งออกแบบ data only | คอลัมน์มาจาก data band แรก แถวของ band อื่นถูกจัดลงคอลัมน์เหล่านั้น |
| template ที่แปลงจาก FRX แล้วค่า "หายไป" ในแผง | ก่อน reporting 1.1.0 ค่ายังอยู่ในไฟล์แต่ไม่มีแถวให้เห็น (เช่น `lineWidth`, ความหนาขอบ, `borders` ของ rectangle, `printOn`, `autoSize`, data field ของ barcode/QR) ตั้งแต่ 1.1.0 ทุก key ของ element มีแถวหรือมีเหตุผล `notInPanel` ระบุไว้ (§6.8) |
| เปลี่ยนชื่อ data source ในแท็บ Data | expression ที่ใช้ชื่อเดิมไม่ถูกเขียนใหม่ ฟอร์มบอกไว้ ต้องแก้เองหรือใช้แผง Check (§6.2) |
| เลือก element ต่างชนิดพร้อมกัน | แก้ได้เฉพาะแถวที่ทุกตัวมีร่วมกัน section ของ chart, table, subreport และ Conditional Format รวมถึงปุ่ม ƒ ถูกซ่อนจนกว่าจะเลือก element ตัวเดียว |
| ค่าที่ไม่ใช่ตัวเลขใน Values คงที่ของ chart | แสดง "Not a number: …" และไม่บันทึก (ก่อน 1.1.0 บันทึกเป็น 0) |

## 9. แหล่งข้อมูลอ้างอิง

- **หมายเหตุ path (แยก plugin 2026-12-04):** path ใน bullet ถัดไปที่ขึ้นต้น `src/pages/`, `src/utils/` หรือ `src/carmenReportDesigner/` ตอนนี้คือ `pages/`, `utils/` และ `carmenReportDesigner/` ภายใน `../carmen-backstage-plugin-reporting/` ([Plugin Architecture](/th/backstage/plugins/architecture) §7) สคริปต์ของ host (`scripts/build-report-render.ts`, `scripts/check-report-engine.ts`) ยังอยู่ใน carmen-backstage path ของไฟล์ที่ไม่ได้ระบุที่นี่ยังไม่ได้ตรวจซ้ำหลังย้าย
- `../carmen-backstage/src/pages/ReportTemplateEdit.tsx`, `src/pages/reportTemplates/{CarmenReportDesignerOverlay,templateFormat}.tsx`, `src/utils/designerReport.ts`, `src/carmenReportDesigner/` (engine, `convert/frx`, `cli/report-render.ts`, `utils/{validateReport,formulaCatalog,exportGrid}.ts`, `engine/{params,subreports,fontFamilies,overlay}.ts`, `lib/components/PropertyPanel/{BandConditions,TextEditorDialog,SubreportProperties}.tsx`)
- `../carmen-backstage/docs/report-designer/fastreport-gap-matrix.md` (เทียบความสามารถกับ FastReport ทีละข้อ ตรวจซ้ำ 2026-12-03)
- `../carmen-backstage/docs/superpowers/specs/2026-11-30-report-designer-xml-format-design.md`, `2026-11-30-report-designer-in-tree-design.md`, `designer-preview-sample-data-design.md` และ spec ของ 2026-12-02 / 2026-12-03 (`report-qr-revision`, `report-excel-layout-csv`, `report-validate-panel`, `report-expression-tree`, `report-band-conditions-ui`, `report-shrink-bottom-keepgroup`, `report-text-auto-shrink`, `report-engine-date-functions`, `report-designer-honest-settings`)
- `../carmen-turborepo-backend/apps/micro-cluster/src/cluster/report-template/` (`contentMatchesFormat`, `SNAPSHOT_FIELDS`); migration `20261130100000_report_template_format`
- `../micro-report/` — การแยกเส้นทาง render ของ designer, `designer-sources`, `service/designer_params.go` (`reportParams`), `service/designer_render.go`, `service/template_report_revision.go` (`revisionStamp`), `report-render/` ที่ vendor ไว้
- [Report Templates](/th/backstage/report-templates), [Data Model](/th/backstage/report-templates/data-model), [XML Spec](/th/backstage/report-templates/xml-spec), [UI Screens](/th/backstage/report-templates/ui-screens)
- การเปลี่ยนแปลง Excel และการปัดเศษ/ผลรวม: carmen-backstage `d92e805a`, `2b88cc36`, `40d62eff`; ค่าตั้ง element `0b17e686`, `8350e44a`, `d99eb3b8`, `4fd072da`, `e4311588`, `ba016042`; ตัวแปลง FRX `e8a37418`, `e05dee86`, `028ce734`, `d982265e`, `4b7c1af8`, `42d199b3`, `4d8ff9a4`; gap matrix `docs/report-designer/fastreport-gap-matrix.md` (`95670030`)
- แผง property (2026-12-15): `../carmen-backstage-plugin-reporting/carmenReportDesigner/lib/components/PropertyPanel/` (`schema/`, `bandApplies.ts`, `ElementProperties.tsx`, `PropertyPanel.tsx`, `DataSourcePanel.tsx`, `ChartProperties.tsx`, `chartData.ts`, `PropertyPanel.css`), `store/designerState.ts`, `utils/pathWrite.ts`, `i18n/{en,th}.ts` อ่านที่ reporting `52aaa4a` (1.2.0; แผง property อยู่ใน 1.1.0 `6cf837c`, 1.1.1 `cdd84a8`) design และแผน: `../carmen-backstage/docs/superpowers/specs/2026-12-09-report-property-panel-schema-design.md`, `docs/superpowers/plans/2026-12-09-report-property-panel-schema-pr{1,2,3}.md` (carmen-backstage `65b0d9c2`, `28909f0e`, `8989ccd0`, `f4e59574`)
- micro-report `controller/report_controller.go` (`exportExcel`), `service/designer_render.go` (`ExportExcel`, `designerListInput`), `service/render/designer_renderer.go` (`FormatXLSX`); backend gateway `apps/backend-gateway/src/application/reports/reports.{controller,service}.ts` (`export-excel`, commit `d7fcd7893`)
