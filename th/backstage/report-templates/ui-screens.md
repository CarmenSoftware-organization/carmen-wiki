---
title: Report Template — UI Screens
description: Editor XML แบบ CodeMirror, Preview และ Dialog layout editor, sheet เวอร์ชัน, backup/import, duplicate และแปลงเป็น Carmen Report, โหมดขอบเขต BU, เลือก revision Minor/Major ตอนบันทึก และ gate <Can> ของ report_template.*
published: true
date: 2026-12-02T12:19:10.000Z
tags: book/backstage, report-templates, ui
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# Report Template — UI Screens

![Report Template — UI Screens screen](/screenshots/backstage/report-templates/ui-screens.png)

![Report Template — UI Screens form screen](/screenshots/backstage/report-templates/ui-screens-form.png)

## 1. At a Glance

- Editor CodeMirror สามตัว (Dialog, Content, Export XML) พร้อม syntax highlighting + folding + search
- Validate แบบ live พร้อม marker บรรทัด/คอลัมน์
- **แท็บของคอลัมน์ขวา (เปลี่ยนเมื่อ 2026-11, `f42305e4`):** Dialog XML (มีตัวอย่าง Dialog อยู่ในแท็บเดียวกัน ข้างกันตั้งแต่ 1536px ซ้อนบน-ล่างเมื่อแคบกว่า) · Carmen Report Designer (เฉพาะเทมเพลตรูปแบบ designer) · Content XML · Export XML ไม่มีแท็บ Preview แยกแล้ว ตัวอย่าง Dialog กลายเป็น Dialog layout editor แบบลากวาง (ต้องมี viewport อย่างน้อย 768px) ระหว่างแก้ไข
- **แท็บ Carmen Report Designer (เพิ่มเมื่อ 2026-11):** แสดงสถานะ ปุ่ม **Open Carmen Report Designer** / **Build with Carmen Report Designer** ขณะแก้ไข (โหมดดูแสดง "Press Edit to open the Carmen Report Designer.") และที่มาของ data source รายละเอียดที่ [Report Designer](/th/backstage/report-templates/report-designer) §3
- **Template format ตอนสร้าง (เพิ่มเมื่อ 2026-11):** เลือก FastReport หรือ Carmen Report Designer (บังคับ) แล้วเปลี่ยนไม่ได้หลังบันทึก
- แถบ data-lineage ใต้ชื่อหน้า; sheet **Versions** (ประวัติ, diff, Restore); dialog **Import** และ backup แบบ JSON
- **ขอบเขต BU (เปลี่ยนเมื่อ 2026-11):** chip input Allow/Deny สองช่องถูกแทนด้วย `BuScopeField` — เลือกโหมดเดียว **All business units** / **Only selected** / **All except selected** แล้วเลือก BU จาก `BusinessUnitMultiSelect` ที่ค้นหาฝั่ง server (ค้นด้วยชื่อหรือรหัส) ยังเก็บเป็น `allow_business_unit` / `deny_business_unit` (`buScopePayload`: only → allow, except → deny, all → ว่างทั้งคู่) เทมเพลตที่เดิมมีทั้งสองรายการจะแสดงหมายเหตุและถูกบันทึกเป็นรายการเดียวที่ให้ผลเท่าเดิม โหมด only/except ที่ไม่เลือก BU เลยบันทึกไม่ได้ เพราะรายการว่างแปลว่าทุก BU ที่ backend
- **กลุ่มรายงานของ list template (เปลี่ยนเมื่อ 2026-11):** `ReportGroupCombobox` เลือกกลุ่มที่ list template ใช้อยู่ (พร้อมจำนวนเทมเพลต) หรือพิมพ์ชื่อใหม่ ชื่อที่ตรงกับกลุ่มเดิมแบบไม่สนตัวพิมพ์จะถูกปรับเป็นตัวสะกดของกลุ่มเดิมตอน blur และตอน submit
- **ข้อมูลตัวอย่างจาก BU (เปลี่ยนเมื่อ 2026-11-30):** ช่อง "Browse in BU" ที่พิมพ์รหัสเอง + ปุ่ม Load ถูกแทนด้วย **Sample data from** (`BusinessUnitCodePicker` ค้นหาด้วยชื่อหรือรหัส) เลือกแล้วโหลด view/function/procedure ของ BU ทันที ล้างค่าแล้วจะล้างรายการและลบคีย์ `report_template_probe_bu`
- **หน้ารายการ (เพิ่มเมื่อ 2026-11):** คอลัมน์และ filter **Template format** (FastReport / Carmen Report Designer, คีย์ `filters_report_templates_template_format` รวมเป็น 9 คีย์ใน `localStorage`) และคอลัมน์ Template format ใน CSV (13 คอลัมน์); action ของแถว **Duplicate** และ **Convert to Carmen Report** (เฉพาะแถว `fastreport`); ปุ่ม header **Convert all to Carmen Report** ทั้งหมด gate ด้วย `report_template.create`
- **Dialog Duplicate (เพิ่มเมื่อ 2026-11):** เปิดจากแถวหรือปุ่ม Duplicate บนหน้า edit (โหมดดู) ชื่อเริ่มต้น `<ชื่อ> (Copy)` สำเนาถูกสร้างเป็น Inactive, `is_default = false`, `is_standard = true` เฉพาะ form template; ต้นฉบับ FastReport มี checkbox แปลงเป็น Carmen Report Designer (ติ๊กไว้ก่อน) ที่แสดงสรุปคำเตือนการแปลงก่อนกด **Create copy**
- **Dialog Convert to Carmen Report (เพิ่มเมื่อ 2026-11):** สร้างสำเนา Carmen Report Designer ชื่อ `<ชื่อ> v2` แบบ Inactive ให้เทมเพลต FastReport ทุกตัวบน server (หรือตัวเดียวจากแถว) ทำพร้อมกันทีละ 4 ต้นฉบับไม่ถูกแตะ ผลต่อตัว: Created / Skipped (มี v2 ที่เป็นสำเนา designer อยู่แล้ว) / Name taken (ชื่อ v2 ถูกเทมเพลตอื่นใช้ หรือสองต้นฉบับได้ชื่อ v2 ซ้ำกัน) / Not convertible / Error พร้อมปุ่ม **Download issues CSV**
- **Import (เปลี่ยนเมื่อ 2026-11):** ตอน create ส่ง `template_format` ที่เดาจากไฟล์ ตอน overwrite ไม่ส่งเลย (backend ไม่ยอมให้เปลี่ยนรูปแบบตอน update) แถวที่ชื่อชนและรูปแบบต่างจากของเดิมแสดงคำเตือนว่าเขียนทับจะไม่สำเร็จ
- **เลข revision ที่พิมพ์ (เพิ่มเมื่อ 2026-11-24):** ป้าย `Rev. <major>.<minor>` ข้างป้าย `v<doc_version>` ที่หัวหน้า edit; บนแถบบันทึกมีตัวเลือก **Minor 1.3** (ค่าเริ่มต้นทุกครั้งที่กด Edit) / **Major 2.0** ส่งเป็น `revision_bump`; sheet เวอร์ชันแสดง `Rev.` ของแต่ละเวอร์ชัน และ confirm การกู้คืนบอกว่า revision จะเลื่อนแบบ minor ซ่อนทั้งหมดเมื่อ backend ไม่คืนค่า revision (ดู [Data Model](/th/backstage/report-templates/data-model) §2.3)
- แถบ action ติดล่างพร้อมตัวบ่งชี้การเปลี่ยนแปลงที่ยังไม่ได้บันทึก
- Gate: route guard `report_template.read` / `.create` / `.update` (**และ** `feature="report_templates"`); Add Template (ทั้ง header **และ** empty-state — ไม่มีตัวใดที่ไม่ถูก gate), Edit/Delete ของ row และ toggle Edit ห่อด้วย `<Can>` (session ที่ถือแค่ `report_template.read` เห็น dropdown ของ row เสนอเฉพาะ **Download backup**); Import ต้องมี `report_template.create`, Restore ของเวอร์ชันต้องมี `report_template.update`
- Endpoint แบบพหูพจน์: `/api-system/report-templates` (รวม `/db-objects?bu_code=<buCode>`)
- Keyboard shortcut: Ctrl/Cmd+S บันทึก, Escape เปล่า ๆ (ไม่มี modifier) ยกเลิกการแก้ไข
- **เพิ่มเมื่อ 2026-07-23 (เดิมชื่อ `kind`):** field `Template Type` (List/Form, จำเป็น) เป็น field แรกของการ์ด Template Info; เมื่อเป็น Form จะโชว์ checkbox `is_default` และ `report_group` แบบ select จากรายการคงที่ `FORM_REPORT_GROUPS` แทน input อิสระ (และบังคับ `is_standard = true` ตอน submit); chip input ของ BU ถูก disable และล้างค่าสำหรับเทมเพลตแบบ Form; หน้ารายการมีคอลัมน์ Template Type ใหม่และ filter ตัวที่สาม (Template Type) และตั้งแต่รอบ 2026-10 มี filter ที่สี่ Calculation Method; default sort เปลี่ยนเป็น `name:asc`
- Not-found gating และ `doc_version` optimistic lock เพิ่มมาที่หน้า edit
- **เพิ่มเมื่อ 2026-08-22:** การ์ด "Metadata" เดิมถูกลบออก — audit ("Created/Updated ... by ...") ย้ายไปแสดงเป็นบรรทัดเดียวใน `PageHeader` แทน (`normalizeAudit()` + `AuditMeta variant="header"`); คอลัมน์ Created/Updated ของหน้ารายการก็เปลี่ยนไปใช้ `auditColumns()`/`AuditMeta` ร่วมกันแบบเดียวกัน (relative time + tooltip แบบ absolute)
- **เพิ่มเมื่อ 2026-08-31 เป็นต้นไป (ข้ามโมดูล):** action **View History** ปรากฏทั้งใน dropdown ของแถวใน list และในแถว `actions` ของ header หน้า edit gate ด้วย `activity_log.read` พร้อม `clusterId={BACKSTAGE_SCOPED_RECORD}`

## 2. References

- ../carmen-backstage/src/pages/ReportTemplateEdit.tsx
- ../carmen-backstage/src/pages/ReportTemplateManagement.tsx
- ../carmen-backstage/src/pages/reportTemplates/{DuplicateTemplateDialog,BulkConvertDialog,BuScopeField,buScope,ReportGroupCombobox,useReportGroups,RevisionBumpToggle,ReportTemplateImportDialog,ReportTemplateVersionsSheet}.ts(x)
- ../carmen-backstage/src/utils/{reportTemplatePayload,reportTemplateBulkConvert,reportRevision}.ts
- ../carmen-backstage/src/components/nav/backstageNav.ts (รายการ sidebar — ไม่ใช่ Layout.tsx)

## 3. TODO

- [ ] เขียนเนื้อหาฉบับเต็มตาม en/backstage/report-templates/ui-screens
- [ ] Screenshot แต่ละแท็บ
