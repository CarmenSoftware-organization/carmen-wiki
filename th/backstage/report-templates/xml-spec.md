---
title: Report Template — XML Spec
description: โครงสร้าง XML ของ Dialog, Content และ Export (การ map เป็น CSV); element Label/Date/Lookup/Group, Cols/ColSpan และการจับคู่ช่วง From/To
published: true
date: 2026-12-02T12:19:10.000Z
tags: book/backstage, report-templates, xml
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# Report Template — XML Spec

## 1. At a Glance

- Dialog root element (`Cols` 1–4) and child structure (`Label`, `Date`, `Lookup`, `Group`, `ColSpan`)
- Content root element and child structure — มีสองรูปแบบตาม `template_format`: XML `.frx` ของ FastReport (SPA เก็บตามที่ได้รับ ไม่ตีความ) หรือ XML `<CarmenReport>` ของ Carmen Report Designer (SPA parse ด้วย parser ของ designer และไม่ยอมบันทึกเนื้อหาที่อ่านไม่ได้ backend ตรวจว่าเนื้อหาตรงกับรูปแบบด้วย `REPORT_TEMPLATE_CONTENT_FORMAT_MISMATCH`) โครงสร้าง `<CarmenReport>` อยู่ที่ [Report Designer](/th/backstage/report-templates/report-designer) §4
- ตัวอย่าง Dialog อยู่ในแท็บ Dialog XML (ไม่มีแท็บ Preview แยกตั้งแต่ 2026-11)
- Export XML (optional `export_xml`): `<Export>` root, `<Column>` (`Header` + one of `Field` / `Value` / `Expression`), `<Sort>` — the CSV column mapping (§4)
- <Label> + <Date> / <Lookup> pairing and From/To range pairing; a control's own `Label` attribute

## 2. References

- ../carmen-backstage/src/pages/ReportTemplateEdit.tsx

## 3. TODO

- [ ] Add a fully-valid example template
- [ ] List validation error categories
