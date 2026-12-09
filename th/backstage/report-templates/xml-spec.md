---
title: Report Template — ข้อกำหนด XML (XML Spec)
description: โครงสร้าง XML ของ Dialog, Content และ Export (การ map เป็น CSV); element Label/Date/Lookup/Group, Cols/ColSpan และการจับคู่ช่วง From/To
published: true
date: 2026-12-09T12:00:00.000Z
tags: book/backstage, report-templates, xml
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# Report Template — XML Spec

> **At a Glance**
> **สาม payload:** Dialog XML (ฟอร์ม parameter) &nbsp;·&nbsp; Content XML (ผลลัพธ์รายงาน — XML ของ FastReport `.frx` หรือ XML ของ `<CarmenReport>` ตาม `template_format`) &nbsp;·&nbsp; Export XML (การ map คอลัมน์ CSV แบบ optional) &nbsp;·&nbsp; **การเก็บ:** คอลัมน์ `dialog` / `content` เป็น `String @db.Text` ที่ไม่ null, `export_xml` เป็น nullable (ดู [Data Model §5.1–5.2](./data-model.md)) &nbsp;·&nbsp; **Editor:** CodeMirror 6 (โหมด XML, การพับ, การค้นหา, เครื่องหมาย parse-error, จำนวนบรรทัด, ไม่ wrap บรรทัด) &nbsp;·&nbsp; **Upload:** Dialog และ Export `.xml`, `.txt`; Content `.frx`, `.xml`, `.txt` (การย้าย FastReport แบบเก่า) &nbsp;·&nbsp; **การตรวจสอบ:** `DOMParser` ของเบราว์เซอร์ — error parse ในบรรทัดพร้อมเครื่องหมายบรรทัด/คอลัมน์ บวก lint ของ Export XML ที่ไม่บล็อก &nbsp;·&nbsp; **Preview:** ภายในแท็บ Dialog XML — กลายเป็น layout editor แบบลากแล้ววางขณะแก้ไข; Content XML ของ FastReport ไม่มีตัว render preview ใน SPA (เนื้อหา designer ดู preview ใน designer) &nbsp;·&nbsp; **ตัวอ่าน Dialog:** สี่ codebase ต้องตรงกัน (§2.5) &nbsp;·&nbsp; **ตัวอย่างที่ทำจริง:** §7 มีคู่ที่สมบูรณ์ขั้นต่ำ

## 1. Overview

ทุกแถวใน `tb_report_template` มีคอลัมน์ payload XML ที่จำเป็นสองคอลัมน์ (บวกตัวที่สาม optional คือ Export XML, §4) คอลัมน์ `dialog` (`String @db.Text`, ไม่ nullable) เก็บ XML ที่ report runtime render เป็นฟอร์ม input parameter ที่แสดงแก่ผู้ใช้ก่อนรันรายงาน คอลัมน์ `content` (`String @db.Text`, ไม่ nullable) เก็บ XML ที่กำหนด layout ผลลัพธ์ของรายงาน — คอลัมน์ การจัดกลุ่ม ยอดรวม การจัดรูปแบบ และ (สำหรับการ upload `.frx`) นิยาม FastReport ที่สมบูรณ์ สตริงว่าง `""` เป็นค่าที่ถูกต้องของ "ไม่มี parameter" / "ยังไม่มีเนื้อหา" สำหรับทั้งสองคอลัมน์; ไม่มีคอลัมน์ใด optional จริง ๆ ที่ระดับฐานข้อมูล

สอง payload ทำหน้าที่ต่างกันโดยสิ้นเชิงและมีธรรมเนียมต่างกัน Dialog XML เป็นคำศัพท์ที่มีโครงสร้างแบบตื้น (`<Dialog>`, `<Label>`, `<Date>`, `<Lookup>`, `<Group>`) ที่ SPA เข้าใจ parse แก้ไขใน layout editor และ render เป็นฟอร์ม preview แบบสด Content XML เป็น opaque สำหรับ SPA — editor รับ XML string ที่ well-formed ใด ๆ และเก็บตามเดิม report runtime (Go microservice) รับผิดชอบการตีความ Content XML; SPA ไม่ตรวจสอบและไม่ preview เกินกว่าการยืนยันว่า well-formed แต่ละอันผ่าน component editor แบบ CodeMirror เดียวกัน (`XmlEditor`) แต่มีรายการ upload ที่รับต่างกันและผู้ใช้ปลายทางต่างกัน

## 2. Dialog XML

### 2.1 Root element

root element **ต้อง** เป็น `<Dialog>` component `DialogPreview` บังคับข้อกำหนดนี้: หาก `documentElement.tagName` ของเอกสารที่ parse เป็นอย่างอื่นนอกจาก `"Dialog"` แท็บ Preview แสดง error "Preview requires a `<Dialog>` root element" และปฏิเสธการ render

```xml
<Dialog Cols="2">
  <!-- child elements -->
</Dialog>
```

`Cols` คือจำนวนคอลัมน์ของ grid ของ dialog เป็นจำนวนเต็ม 1 ถึง 4: ไม่มีหรือไม่ถูกต้อง (ไม่ใช่จำนวนเต็ม, 0, ติดลบ) ถือเป็น 1 พร้อมคำเตือนใน preview และค่าที่สูงกว่า 4 ถูก clamp เป็น 4 พร้อมคำเตือน (`MAX_COLS = 4`, `src/utils/dialogXml.ts`) ต่ำกว่า 640px ทุกตัวอ่านแสดงคอลัมน์เดียวไม่ว่าค่าใด attribute อื่นบน root ถูกเพิกเฉย

### 2.2 Element catalogue

`src/utils/dialogXml.ts` (`parseDialogXml`) คือ parser ของ SPA ที่ render โดย `DialogPreview` / `DialogLayoutEditor` tag control ที่มันรู้จักคือ `Date` และ `Lookup` (`CONTROL_TAGS`); `Label` และ `Group` เป็นเชิงโครงสร้าง; tag ลูกอื่นใดถูกทิ้งพร้อมคำเตือน "unknown element" (dialog การรันของ inventory ก็ทิ้งเช่นกัน ดังนั้น preview ตรงกับที่ผู้ใช้เห็น)

| Element | Attribute | ความหมาย |
|---------|------------|---------|
| `<Label>` | `Text`; `Visible` (`"false"` ซ่อน); `ColSpan` ไม่มีความหมายที่นี่ (คำเตือน) | ป้ายสำหรับ control **ถัดไป** และยังเป็นครึ่ง "to" ของช่วงเมื่ออ่านว่า `to` หรือเป็น `Visible="false"` |
| `<Date>` | `Name` (จำเป็นในทางปฏิบัติ), `Value` (ค่าเริ่มต้น; property panel ใบ้ `@today` = วันนี้), `Label` optional, `ColSpan` optional | filter วันที่ |
| `<Lookup>` | `Name`, ใช้ `DataSource` (เช่น `@vendor_list`) **หรือ** `Items` + `Values` (รายการคงที่ รายการคั่นด้วย `~`), `Multi="true"` optional, `Value`, `Label`, `ColSpan` | dropdown ค่า `DataSource` ที่ dialog การรันของ inventory เข้าใจอยู่ใน `dataSourceMap` ของมัน; layout editor แนะนำรายการเดียวกันจาก `src/utils/dialogDataSources.ts` และเตือนเมื่อไม่รู้จัก (inventory ส่งค่าที่ไม่รู้จักผ่านโดยไม่เปลี่ยน) `~` ภายในค่ารายการคงที่ถูก editor ปฏิเสธเพราะเป็นตัวคั่น |
| `<Group>` | `Label` optional (หัวข้อเหนือ field ของมัน), `ColSpan` optional; `Cols` บน group สงวนไว้ | ห่อคู่ Label+control และวางเคียงข้างกันในเซลล์เดียว group ซ้อนถูกยกเข้า group ชั้นนอกพร้อมคำเตือน; group ว่างถูกข้ามพร้อมคำเตือน; การจับคู่ From/To อัตโนมัติ **ไม่** เกิดภายใน group |
| `<TextBox>` | `Name`, `Label` optional, `Items`/`Values` | อ่านโดย parser ของ filter-header ของ micro-report เท่านั้น (`parseDialogDefs` รับ `Date`, `Lookup` และ `TextBox`) เช่น Day ที่พิมพ์อิสระของ Slow Moving dialog การรันของ inventory และ preview ของ SPA **ไม่** render มัน ดังนั้น preview แสดงเป็น element ที่ไม่รู้จัก |

**รายละเอียด attribute:**

- `Text` บน `<Label>`: ป้ายกำกับ field ที่มนุษย์อ่านได้ซึ่งแสดงเหนือ control
- `Name` บน `<Date>` / `<Lookup>`: ชื่อ field ของ filter ที่ต้องตรงกับ key `filter` ใน `source_params.params[]` สำหรับการผูกตอนรัน (ดู §2.4) โดยทั่วไปเป็น PascalCase (`DateFrom`, `VendorCode`) layout editor ต้องการตัวอักษร ตัวเลข และ `_` ไม่ขึ้นต้นด้วยตัวเลข และไม่ซ้ำภายใน dialog
- `DataSource` บน `<Lookup>`: การอ้างอิงถึงแหล่งรายการ ตามธรรมเนียมขึ้นต้นด้วย `@` (เช่น `@vendor_list`) เมื่อไม่ตั้ง `DataSource` editor ใช้ **Fixed list** (`Items` = ข้อความที่แสดง, `Values` = ค่าที่ส่ง รายการคั่นด้วย `~` ที่ขนานกัน)
- `Label="…"` บน `<Date>` / `<Lookup>`: control เป็น field ของตัวเอง; มันไม่เคยรับ `<Label>` ก่อนหน้า (label นั้นถูกทิ้งพร้อมคำเตือน) และไม่เคยเป็นส่วนของช่วง From/To — ให้ห่อ From และ To ใน `<Group>` แทน ค่าถูก trim; ค่าว่าง fallback เป็น `Name` ของ control (พร้อมคำเตือน) filter header ของ micro-report ก็ให้ความสำคัญกับ `Label` ของ control เองมากกว่า `<Label>` ที่นำหน้า
- `ColSpan="n"`: จำนวนเต็ม ≥ 1, clamp เป็น `Cols` (พร้อมคำเตือน); บน control หรือ `<Group>` ไม่เคยบน `<Label>`

**กฎการ rollout (จาก `docs/dialog-xml/README.md`):** อย่าใส่ `<Group>` หรือ attribute `Label=` บน control ลงใน template ที่ใช้งานจริงจนกว่า release ของ inventory ที่รองรับจะอยู่บน production ของ inventory — build เก่ากว่าทิ้ง field ที่จัดกลุ่มและ control ที่มี `Label` ของตัวเองแบบเงียบ ๆ (`Label` บน `<Group>` ปลอดภัย: แค่ขาดหัวข้อ) preview แสดงประกาศทุกครั้งที่ XML ใช้ฟีเจอร์ใดฟีเจอร์หนึ่ง field ที่เพิ่มโดยเมนู **Add field** ของ layout editor ใช้คู่ `<Label/>` + control แบบคลาสสิกเสมอ ไม่ใช่ `Label=` เพื่อให้ปลอดภัยบน build เก่า

### 2.3 การจับคู่ `<Label>` / control

การจับคู่เป็นแบบ **ตามตำแหน่ง** — ลำดับ sibling ใน XML กำหนดว่า label ใดเป็นของ control ใด ฟังก์ชัน `parseDialogXml` เดิน `root.children` ตามลำดับ (กลุ่ม child ที่ไม่ใช่ `<Group>` ต่อเนื่องกันจับคู่ด้วยกัน และแต่ละ `<Group>` จับคู่ภายในตัวเอง) เมื่อพบ element `<Label>`:

1. มันดู node ถัดไปหลังทิ้ง element ที่ dialog ของ inventory ไม่รู้จัก
2. หาก node นั้นเป็น control (`Date` / `Lookup`) ที่ไม่มี `Label=` ของตัวเอง คู่นั้นกลายเป็นเซลล์ field หนึ่ง: ข้อความ label + element control ทั้งสอง sibling ถูกใช้ไป
3. หาก node ถัดไปไม่มีหรือไม่ใช่ control เช่นนั้น `<Label>` ปัจจุบันไม่วาดอะไรและ preview แสดงคำเตือน "label without control"

**ไม่มี** attribute `for` หรือการจับคู่ตามชื่อ `<Label>` ที่ตามด้วย element ที่ไม่ใช่ Label ทันทีจับคู่กับ element นั้นเสมอ ไม่ว่าค่า `Name` จะตรงกันหรือไม่ การสลับลำดับ sibling เปลี่ยนการกำหนด label

**ช่วง** นอก group `<Label>` + control ที่ตามด้วย label ที่สองที่อ่านว่า `to` (หรือเป็น `Visible="false"`) และ control ที่สองของ tag เดียวกัน จะยุบเป็นเซลล์ **ช่วง** เดียว (From … To) คู่ control tag เดียวกันที่ชื่อ `XFrom` / `XTo` ก็จับคู่เช่นกันเมื่อมี `<Label>` ที่สอง ช่วงใช้ `ColSpan` ของ control From

control ที่ปรากฏ **โดยไม่มี** `<Label>` ที่มองเห็นนำหน้าและไม่มี `Label=` ของตัวเอง (`<Date>` หรือ `<Lookup>` เป็น element แรก หรือตามหลัง control อื่น) จะ **ไม่ถูกวาด** — dialog การรันของ inventory ทิ้งมัน — และ preview แสดงคำเตือน "control without label" แทน `<Label>` ที่ไม่มี control ตามหลังก็ไม่วาดอะไรและเกิดคำเตือน "label without control" (หน้าฉบับก่อนระบุว่า control เช่นนั้น render ด้วยป้ายว่าง; parser ที่ใช้ร่วมกัน ซึ่งคงให้ตรงกับ inventory ด้วย fixture ร่วม ไม่ทำเช่นนั้นอีก)

### 2.4 การ map ไป `source_params`

ตอนรันรายงาน field `<Date Name="X"/>` และ `<Lookup Name="X" .../>` ของ Dialog XML ถูกผูกกับ argument ตามตำแหน่งโดยจับคู่ค่า attribute `Name` กับ key `filter` ในแต่ละรายการของ `source_params.params[]` การผูกใช้เฉพาะเมื่อ `source_type` เป็น `"function"` หรือ `"procedure"` — สำหรับ template แบบ `"view"` runtime ใช้ filter ผ่านเงื่อนไข WHERE และ `source_params` ไม่ถูกใช้

กฎการผูก:

- field ของ Dialog ที่ `Name` ตรงกับรายการ `source_params` ถูกส่งเป็น argument ตามตำแหน่งตามลำดับที่ประกาศใน array params ไม่ใช่ลำดับที่ field ปรากฏใน Dialog XML
- field ของ Dialog ที่ `Name` **ไม่** ปรากฏใน `source_params` ถูก render ในฟอร์ม Preview แต่ถูกเพิกเฉยเงียบ ๆ ตอนรัน — ไม่มี argument ส่งให้มัน
- รายการ `source_params` ที่ `filter` ไม่ตรงกับ field ของ Dialog ใดจะถูกส่ง `NULL` ให้ function/procedure (หรือทำให้เกิด error ตอนรันหาก `nullable: false`)

ซึ่งหมายความว่า Dialog XML และ `source_params` ต้องถูกรักษาให้ sync กันโดยผู้เขียน template: ทุกรายการ `source_params` ที่ไม่ nullable ต้องมี `<Date>` หรือ `<Lookup>` (หรือ input อื่น) ที่ตรงกันใน Dialog XML และในทางกลับกัน

Cross-reference: รูปแบบคอลัมน์ `source_params` บันทึกไว้ใน [Data Model §5.3](./data-model.md)

### 2.5 สี่ตัวอ่านของ Dialog XML

Dialog XML ถูกอ่านโดยสี่ codebase ซึ่งต้องตีความตรงกัน (`../carmen-backstage/docs/dialog-xml/README.md`): preview ของ Backstage (`src/utils/dialogXml.ts` → `DialogPreview`), dialog การรันของ inventory (`carmen-frontend/routes/report/list/parse-report-dialog.ts`), ฟอร์ม schedule ของ inventory (`parse-schedule-dialog.ts`) และตัวฉีด filter-header ของ micro-report (`service/template_filter_inject.go`, `parseDialogDefs`) ไฟล์ fixture เดียวกัน (`docs/dialog-xml/fixtures/<name>.xml` + `<name>.expected.json`) รันเป็นการทดสอบในทั้งสอง frontend; สำเนาของ inventory ถูกคัดลอกใหม่ด้วยมือเมื่อชุดเปลี่ยน ให้เปลี่ยนไวยากรณ์ในทั้งสี่ที่พร้อมกัน

## 3. Content XML

### 3.1 การเก็บและความเป็น opaque

คอลัมน์ `content` เก็บ XML ที่ report runtime ของ Go (ดู `micro-report`) ใช้ render ผลลัพธ์รายงาน — แถว คอลัมน์ การจัดกลุ่ม ยอดย่อย layout หน้า และรูปภาพที่ฝัง SPA ถือคอลัมน์นี้เป็น **XML string แบบ opaque**: รับเนื้อหาใดที่ parse เป็น XML ที่ well-formed ได้ (หรือสตริงว่าง) เก็บตามเดิม และแสดงใน editor CodeMirror SPA ไม่ parse ไม่ตีความ และไม่ preview Content XML

เนื่องจาก SPA ไม่กำหนดข้อจำกัดเชิงโครงสร้างเกินกว่า well-formedness จึงไม่มี element catalogue ที่นิยามที่ชั้น SPA report runtime เป็นเจ้าของ schema ของ Content XML element และ attribute ที่ใช้จริงขึ้นกับรุ่นของ runtime และว่า template มาจาก Go builder หรือย้ายมาจาก FastReport

### 3.2 การ upload ไฟล์ `.frx`

รายการ upload ที่รับของแท็บ Content คือ `.frx,.xml,.txt` นามสกุล `.frx` คือรูปแบบดั้งเดิมของ FastReport — นิยาม template แบบ XML ที่ใช้ใน Carmen Blue รุ่นก่อนหน้าก่อน report runtime แบบ Go SPA **ไม่แปลงอะไร** ตอน upload: อ่านไฟล์เป็นข้อความ UTF-8 (`FileReader.readAsText`) ส่งเนื้อหาผ่าน `formatXml()` เพื่อเยื้อง และเก็บผลลัพธ์ลง field `content` โดยตรง Go runtime รับผิดชอบการตีความเนื้อหา `.frx`

รายการ upload ที่รับของแท็บ Dialog และ Export คือ `.xml,.txt` เท่านั้น — ไม่รับ `.frx` ที่นั่น เพราะ Dialog XML ต้องเป็นไปตามโครงสร้าง root `<Dialog>` และนิยาม FastReport ไม่เป็นเช่นนั้น

### 3.3 เนื้อหาว่าง

สตริงว่าง `""` ใช้ได้กับคอลัมน์ `content` (template ใหม่ก่อนเพิ่มเนื้อหา) SPA ไม่บล็อกการบันทึก template ที่มีเนื้อหาว่าง; การตรวจสอบเป็นความรับผิดชอบของ runtime

### 3.4 เนื้อหา Carmen Report Designer (เพิ่ม 2026-11)

§3.1–3.3 อธิบายเนื้อหา **FastReport** (`template_format = "fastreport"`) template ที่สร้างเป็น **Carmen Report Designer** (`template_format = "carmen_report_designer"`) เก็บเนื้อหารูปแบบที่สองในคอลัมน์เดียวกัน: XML `<CarmenReport>` (หรือ JSON ของ designer แบบเก่าที่มี array `bands`) ที่สร้างโดย designer แบบภาพ ไม่ใช่พิมพ์ด้วยมือ ต่างจากเนื้อหา FastReport SPA parse มัน — ด้วย parser ของ designer เอง — และปฏิเสธการบันทึกเนื้อหาที่อ่านไม่ได้ โดยรายงานบรรทัดและคอลัมน์ backend ตรวจว่าเนื้อหาตรงกับรูปแบบของ template (`REPORT_TEMPLATE_CONTENT_FORMAT_MISMATCH`) Layout ชนิด element และการ render อยู่ที่ [Report Designer](/th/backstage/report-templates/report-designer) §4–5 ส่วนความสามารถของ designer และพฤติกรรมการพิมพ์อยู่ที่ §6–7 ค่าตั้งรายอย่างของ element ที่เพิ่ม 2026-12-04 เก็บเป็น key `<Extra>` (`growToBottom`, `shiftMode`) และสำหรับ chart เก็บ `categoryField` กับ `valueField` / `aggregate` ต่อ series ในข้อมูลของ chart renderer รุ่นเก่าเพิกเฉยต่อค่าเหล่านี้ ([Report Designer](/th/backstage/report-templates/report-designer) §6.7)

## 4. Export XML

payload ที่สามแบบ optional เก็บใน `tb_report_template.export_xml` (null เมื่อไม่มี; editor ว่างถูกบันทึกเป็น `null`) มันบอก report service ว่าจะแปลง dataset ของรายงานเป็น **ไฟล์ CSV** แบบแบนสำหรับปุ่ม "Export data" อย่างไร ใช้เฉพาะเมื่อ template มี `allow_export = true` และ Export XML ที่ไม่ว่าง (`has_export` ใน template list ของ micro-report) SPA แก้ไขในแท็บ **Export XML** และตรวจเฉพาะ well-formedness บวก lint ด้านล่าง; รูปแบบถูกนิยามและบังคับใช้โดย micro-report (`service/export_xml.go`, `ParseExportXML`) ซึ่งปฏิเสธเอกสารที่ไม่ถูกต้องเมื่อมีการร้องขอ export

```xml
<Export FileName="purchase_order_list" GroupBy="poNo">
  <Sort Field="RowKey"/>
  <Column Header="Date" Field="PoDate" Format="dd/MM/yyyy"/>
  <Column Header="PO.No" Field="PoNo"/>
  <Column Header="Total Amount" Field="TotalAmount" Format="0.00"/>
  <Column Header="Source" Value="PO"/>
  <Column Header="Vendor" Expression="[VendorCode] - [VendorName]"/>
</Export>
```

| Element / attribute | กฎ |
|---|---|
| root | ต้องเป็น `<Export>` ยอมรับ BOM นำหน้า |
| `FileName` (root, optional) | ชื่อฐานสำหรับการดาวน์โหลด |
| `GroupBy` (root, optional) | กำหนด Group By ของรายงานสำหรับการ export ไม่ว่าผู้ใช้เลือกอะไรบนหน้าจอ — เช่น Purchase Order List export หนึ่งแถวต่อ PO แม้หน้าจอจะจัดกลุ่มต่อ PO และสถานที่ |
| `<Sort Field Desc>` (optional, ซ้ำได้) | `Field` จำเป็น; `Desc` ต้องเป็น `true` หรือ `false` เมื่อมี; `Sort` แรกคือ key หลัก ตัวเลขเปรียบเทียบเชิงตัวเลข (รวมคอลัมน์ NUMERIC ที่ส่งเป็นสตริงทศนิยมธรรมดา), สตริงที่ดูเหมือนวันที่เปรียบเทียบเป็นวันที่, null เรียงท้ายเสมอ |
| `<Column>` (อย่างน้อยหนึ่ง) | `Header` จำเป็น; **หนึ่งเดียวพอดี** ของ `Field`, `Value` หรือ `Expression` ลำดับคอลัมน์ CSV คือลำดับของ element |
| `Field` | key แถวของ dataset prefix ของ data source ที่ Content XML ใช้ถูกตัดออก (`CreditNoteDetail.CnNo` → `CnNo`, ทุกอย่างถึง `.` สุดท้าย) และ `ADMIN_Bu.Name` resolve เป็น `BuName` |
| `Format` (บน `Field` เท่านั้น) | วันที่: รูปแบบใดที่มี `dd`, `MM`, `yyyy`, `HH`, `mm`, `ss` (ค่าเริ่มต้น `dd/MM/yyyy`, render ในเวลา Asia/Bangkok) ตัวเลข: `0`, `0.00`, `0.0000…` โดยมีการจัดกลุ่มหลักพันได้ `#,##0.00` |
| `Value` | สตริงตัวอักษร (ว่างได้) |
| `Expression` | ข้อความที่มี placeholder `[Field]` แทนค่าจากแถว; expression ที่เป็น placeholder ตัวเลขเดียวพอดีจะถูกส่งออกเป็นตัวเลข |

ผลลัพธ์เป็น UTF-8 **พร้อม BOM**, ท้ายบรรทัด CRLF, แถว header (export ที่มีศูนย์แถวยังได้ header) เซลล์ข้อความใดที่ขึ้นต้นด้วย `=`, `+`, `-`, `@`, tab หรือ carriage return จะได้ `'` นำหน้าเพื่อป้องกัน spreadsheet formula injection; ตัวเลขที่จัดรูปแบบแล้วได้รับยกเว้น lint ของ SPA (`src/utils/exportXml.ts` กฎ normalisation ของชื่อ field เหมือนกับ engine ของ Go) ไม่เคยบล็อกการบันทึก; มันเตือนเมื่อ root ไม่ใช่ `<Export>`, ไม่มี `<Column>`, คอลัมน์ขาด `Header` หรือมี `Field`/`Value`/`Expression` เป็นศูนย์/หลายตัว, `Field` ว่าง, `Sort` ขาด `Field` หรือมี `Desc` ผิด หรือ field ที่อ้างอิง (`Field`, `Sort Field` หรือ `[placeholder]` ใน `Expression`) ไม่ใช่คอลัมน์ที่ประกาศใน `<TableDataSource>` ของ Content XML (`GroupBy`, `BuName`, `CalculationMethod` ที่คำนวณได้รับยกเว้น) — ซึ่งในกรณีนั้น "the cell will be empty"

## 5. Editor surface

Dialog XML, Content XML และ Export XML ถูกแก้ไขใน component `XmlEditor` เดียวกัน (`src/components/XmlEditor.tsx`) ซึ่งเป็น wrapper ของ CodeMirror 6 component รับ prop `readOnly` — ในโหมด view ปุ่ม toolbar ทั้งหมดยกเว้น Copy และ Download ถูกซ่อนและ editor เป็นแบบอ่านอย่างเดียว

| ฟีเจอร์ | รายละเอียด |
|---------|--------|
| โหมดภาษา | `@codemirror/lang-xml` — syntax highlighting สำหรับ tag, attribute และ text node |
| หมายเลขบรรทัด | extension `lineNumbers()` — มองเห็นเสมอ |
| การพับโค้ด | `foldGutter()` + `foldKeymap` — พับ/ขยายที่ขอบ tag ใดก็ได้ด้วยไอคอน gutter หรือคีย์บอร์ด |
| การจับคู่วงเล็บ | `bracketMatching()` — ไฮไลต์คู่ tag ที่ตรงกัน |
| ปิดอัตโนมัติ | `closeBrackets()` — ปิด `>` อัตโนมัติ |
| Auto-complete | `autocompletion()` + `completionKeymap` — การเติม XML พื้นฐาน |
| ค้นหา | `search({ top: true })` + `searchKeymap` — Ctrl/Cmd+F เปิด panel ที่ด้านบนของ editor |
| ประวัติ (undo) | `history()` + `historyKeymap` — Ctrl/Cmd+Z / Ctrl/Cmd+Shift+Z |
| การเยื้องด้วย Tab | `indentWithTab` — ปุ่ม Tab แทรกการเยื้อง (ไม่ล็อก focus ถาวร) |
| การ wrap บรรทัด | **ไม่มี** (ตั้งแต่ 2026-10) — บรรทัดยาว (`ReportInfo`, `Expression=…`) เลื่อนแนวนอนเพื่อให้ XML ตรงกับโครงสร้างบรรทัดจริง; editor ยังเลื่อนแนวตั้งภายในกล่องของมัน |
| ความสูง | `minHeight: 360px`, `maxHeight: calc(100vh - 21rem)` บนหน้า edit (prop รับความยาว CSS ใดก็ได้แล้ว; ค่าเริ่มต้น 320 / 560 ที่อื่น) ค่าสูงสุดใช้กับ scroller ของ CodeMirror เอง ดังนั้นเอกสารยาวเลื่อนแทนการถูกตัด |
| ฟอนต์ | `ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace` ที่ `12px` |
| Toolbar (โหมด edit) | Upload · Format · Copy · Download · Clear |
| Toolbar (โหมด view) | Copy · Download เท่านั้น |
| Upload (แท็บ Dialog) | `.xml`, `.txt` |
| Upload (แท็บ Content) | `.frx`, `.xml`, `.txt` |
| Upload (แท็บ Export) | `.xml`, `.txt` |
| ปุ่ม Format | รัน `formatXml()` (DOMParser serialise ใหม่ + เยื้อง) — ไม่ทำอะไรหากเนื้อหาจัดรูปแบบแล้วหรือไม่ถูกต้อง |
| ปุ่ม Download | ดาวน์โหลด blob เป็น `dialog.xml`, `content.xml` หรือ `export.xml` |
| ปุ่ม Clear | ล้าง editor หลังยืนยันด้วย `ConfirmDialog`; Ctrl/Cmd+Z คืนค่า |
| การแสดงบรรทัด/ไบต์ | ใต้ editor: badge `{n} lines` + badge `{size}` (B / KB / MB) |
| สถานะ parse | ใต้ editor: "Valid XML" สีเขียวพร้อมไอคอนเครื่องหมายถูก, หมายเหตุ "empty XML" แบบเป็นกลางเมื่อว่าง หรือข้อความ error สีแดงพร้อมบรรทัด/คอลัมน์ |

## 6. Validation

การตรวจสอบทำงานใน `src/utils/xml.ts:validateXml()` โดยใช้ `DOMParser` ดั้งเดิมของเบราว์เซอร์ ถูก trigger ตอน mount และ debounce 300 ms หลังการแก้ไขแต่ละครั้ง ผลลัพธ์แสดงสองที่: แถวสถานะใต้ editor และจุดแดงบน badge ส่วนหัวแท็บของแท็บที่ได้รับผล

| เงื่อนไข | การแสดงแถวสถานะ | ตัวบ่งชี้แท็บ |
|-----------|--------------------|---------------|
| สตริงว่าง | ถือว่าถูกต้อง — ไม่แสดง error | ไม่มีจุดแดง |
| XML ที่ well-formed | "Valid XML" สีเขียวพร้อมไอคอนเครื่องหมายถูก | ไม่มีจุดแดง |
| XML ที่ malformed | ข้อความ error สีแดง: `Line {n}, col {m}: {browser message}` (ตัดที่ 240 ตัวอักษร) | จุดแดง |
| tag ที่ไม่ปิด | Malformed — เหมือนข้างต้น | จุดแดง |
| tag ปิดที่ไม่ตรงกัน | Malformed — เหมือนข้างต้น | จุดแดง |

**ข้อควรระวังสำคัญ:**

- validator ใช้ `DOMParser` เท่านั้น — ตรวจ **well-formedness** ไม่ใช่ความถูกต้องเทียบกับ schema หรือ XSD ใด
- ชื่อ element ที่ไม่รู้จักใน Dialog XML (เช่น `<TextBox>` หรือ `<Numeric>`) **ไม่ใช่** error ของการตรวจสอบ พวกมัน parse เป็น XML ที่ well-formed; Preview แสดงคำเตือน "unknown element" และไม่วาดเป็น field (inventory ก็ทิ้งเช่นกัน) แม้ micro-report ยังอ่าน `<TextBox>` สำหรับ filter header (§2.2)
- เอกสาร Dialog XML ที่มี root element ผิด (อย่างอื่นนอกจาก `<Dialog>`) **ไม่ใช่** error ของการตรวจสอบ — เป็น XML ที่ well-formed เฉพาะตัว render ของ Preview ที่ปฏิเสธการ render และแสดงข้อความ error "Preview requires a `<Dialog>` root element" ของตัวเอง
- ปุ่ม `format` ข้าม XML ที่ malformed แบบเงียบ ๆ (คืน input ไม่เปลี่ยน) แทนการสร้าง error เพิ่ม

## 7. Worked example

ต่อไปนี้คือคู่ Dialog + Content ที่สมบูรณ์ขั้นต่ำสำหรับรายงานช่วงวันที่และ lookup ผู้ขาย โดยใช้ฟังก์ชัน PostgreSQL เป็น data source Dialog XML สร้างจาก element catalogue ใน §2.2; template จริง (ณ 2026-10-08) เก็บเป็น fixture `real-*` ใน `../carmen-backstage/docs/dialog-xml/fixtures/` ชื่อ field (`DateFrom`, `DateTo`, `VendorCode`) สอดคล้องกับการตั้งค่า `source_params` ที่ตรงกันซึ่งแสดงด้านล่าง

```xml
<!-- Dialog XML — stored in tb_report_template.dialog -->
<Dialog>
  <Label Text="Date From"/>
  <Date Name="DateFrom"/>
  <Label Text="Date To"/>
  <Date Name="DateTo"/>
  <Label Text="Vendor"/>
  <Lookup Name="VendorCode" DataSource="@vendor_list"/>
</Dialog>
```

ในแท็บ Preview นี้ render เป็น grid คอลัมน์เดียว (ไม่มี attribute `Cols` จึง 1 คอลัมน์) สามแถว:

| Label | Control |
|-------|---------|
| Date From | input วันที่ที่ disable |
| Date To | input วันที่ที่ disable |
| Vendor | select ที่ disable — "Select Vendor…" |

ค่า `DataSource="@vendor_list"` ถูกทำความสะอาดโดยตัว render ของ Preview: ตัด `@` → `vendor_list` → ถอด `_list` → `vendor` → ทำให้ขึ้นต้นตัวพิมพ์ใหญ่ → "Vendor" placeholder อ่านว่า "Select Vendor…"

`source_params` ที่ตรงกันสำหรับ template ชนิด function:

```
{
  "params": [
    { "filter": "DateFrom",  "type": "date", "nullable": false },
    { "filter": "DateTo",    "type": "date", "nullable": false },
    { "filter": "VendorCode","type": "text", "nullable": true  }
  ]
}
```

ตอนรัน executor เรียก `SELECT * FROM fn_receiving_report($1, $2, $3)` ด้วยสามค่าที่ผู้ใช้ให้ตามลำดับ array param

คอลัมน์ Content XML สำหรับ template นี้จะมีนิยาม layout ของ report runtime แบบ Go (ความกว้างคอลัมน์ field จัดกลุ่ม ยอดรวม) SPA เก็บแบบ opaque; placeholder ตัวแทนแสดงด้านล่างเพื่อแสดง payload ที่แยกกัน:

```xml
<!-- Content XML — stored in tb_report_template.content -->
<!-- Actual structure is defined by the Go report runtime, not the SPA.
     This placeholder represents a report with three output columns. -->
<Content>
  <Columns>
    <Column Name="grn_no"       Label="GRN No"      Width="120"/>
    <Column Name="vendor_name"  Label="Vendor"       Width="200"/>
    <Column Name="total_amount" Label="Total (฿)"    Width="100" Align="right"/>
  </Columns>
</Content>
```

**หมายเหตุ:** โครงสร้าง `<Content>` ข้างต้นเป็นเพียงภาพประกอบ ชื่อ element และ attribute จริงของ Go runtime ถูกนิยามในบริการ `micro-report` ไม่ใช่ใน SPA ของ carmen-backstage

## 8. References

- `../carmen-backstage/src/utils/dialogXml.ts` (`parseDialogXml`, `parseDialogDocument`) — parser Dialog XML ของ SPA: กฎ `Cols`/`ColSpan`, `<Group>`, `Label` ของ control, การจับคู่ช่วง, คำเตือน render โดย `src/components/DialogPreview.tsx` และ `src/components/dialogPreview/{CellView,DialogLayoutEditor,PropertyPanel}.tsx`
- `../carmen-backstage/docs/dialog-xml/README.md` และ `docs/dialog-xml/fixtures/` — ไวยากรณ์ Dialog XML ข้าม repo, กฎ rollout และ fixture ที่ใช้ร่วมกัน
- `../carmen-backstage/src/utils/exportXml.ts` (`lintExportXml`, `normalizeExportField`) — lint ของ Export XML; `../micro-report/service/export_xml.go` (`ParseExportXML`, `WriteExportCSV`) — parser Export XML และตัวเขียน CSV ที่เป็นแหล่งอ้างอิงที่เชื่อถือได้; `../micro-report/db/seed/report-templates/*.export.xml` — ตัวอย่างจริง
- `../micro-report/service/template_filter_inject.go` (`parseDialogDefs`) — ตัวอ่าน Dialog ที่ใช้สำหรับ filter header ของรายงาน
- `../carmen-backstage/src/components/XmlEditor.tsx` — editor CodeMirror 6 (รายการ extension, การจัดการ upload, ชื่อดาวน์โหลด, หมายเหตุ empty-XML)
- `../carmen-backstage/src/utils/xml.ts` (`validateXml`) — การตรวจ well-formedness แบบ `DOMParser`; การดึงบรรทัด/คอลัมน์จาก text node `parsererror`
- `../carmen-backstage/src/pages/ReportTemplateEdit.tsx` — การใช้ `XmlEditor` สำหรับแท็บ Dialog, Content และ Export (`uploadAccept`, `filename`, `maxHeight`)
- Sibling [Data Model §5.1–5.3](./data-model.md) — ชนิดคอลัมน์ รูปแบบ JSON ของ `source_params` และพฤติกรรมการผูกตามตำแหน่งตาม `source_type`
- Sibling [UI Screens §4.5–4.8](./ui-screens.md) — แท็บ Dialog XML, Content XML, Export XML และ Preview/layout-editor ภายใน Card คอลัมน์ขวา
