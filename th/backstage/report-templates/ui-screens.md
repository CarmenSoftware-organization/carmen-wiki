---
title: Report Template — หน้าจอ UI (UI Screens)
description: Editor XML แบบ CodeMirror, Preview และ Dialog layout editor, sheet เวอร์ชัน, backup/import, duplicate และแปลงเป็น Carmen Report, โหมดขอบเขต BU, เลือก revision Minor/Major ตอนบันทึก และ gate <Can> ของ report_template.*
published: true
date: 2026-12-09T12:00:00.000Z
tags: book/backstage, report-templates, ui
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# Report Template — UI Screens

> **At a Glance**
> **หน้าจอ:** `ReportTemplateManagement` (list, `/report-templates`) &nbsp;·&nbsp; `ReportTemplateEdit` โหมด create (`/report-templates/new`) &nbsp;·&nbsp; `ReportTemplateEdit` โหมด view/edit (`/report-templates/:id/edit`) &nbsp;·&nbsp; **Layout หน้า edit:** 2 pane — ซ้าย: การ์ดเดียวที่มี section Template Info · Business Unit Scope · Data Source; ขวา (sticky ใต้ top bar): pane แบบแท็บ — Dialog XML (พร้อม live preview ของมัน และ layout editor แบบลากแล้ววางขณะแก้ไข) · Carmen Report Designer (เฉพาะ template รูปแบบ designer) · Content XML · Export XML &nbsp;·&nbsp; **Dialog และ sheet:** ตัวเลือก BU สำหรับข้อมูลตัวอย่าง · ยืนยัน Soft Delete · sheet เวอร์ชัน XML (+ ยืนยัน restore) · dialog Import · dialog Duplicate · dialog Convert to Carmen Report &nbsp;·&nbsp; **การเข้าถึง:** route ถูก gate ด้วย `report_template.read` / `.create` / `.update`; gate `<Can>` ในหน้าบน Add Template, Import, Download backup, Edit ของแถว, Delete ของแถว, View History ของแถว/hero (`activity_log.read`), toggle Edit และ Restore (ดู [Permissions](/th/backstage/report-templates/permissions)) &nbsp;·&nbsp; **UI state ที่คงไว้:** `localStorage` 9 key บนหน้า list + 1 key บนหน้า edit &nbsp;·&nbsp; **ตั้งแต่ 2026-11:** คอลัมน์/filter Template format, action Duplicate และ Convert to Carmen Report (`report_template.create`), ขอบเขต BU เป็นโหมดเดียวพร้อม BU multiselect, group combobox ที่สร้างค่าใหม่ได้, revision ที่พิมพ์ (`Rev.`) พร้อมตัวเลือก Minor/Major ตอนบันทึก &nbsp;·&nbsp; **ตั้งแต่ 2026-07-23:** `template_type` (select List/Form, จำเป็น) ควบคุม field แบบมีเงื่อนไข; การ gate not-found และ optimistic locking ด้วย `doc_version` บนหน้า edit

![Report Template — UI Screens screen](/screenshots/backstage/report-templates/ui-screens.png)

![Report Template — UI Screens form screen](/screenshots/backstage/report-templates/ui-screens-form.png)

## 1. Overview

Backstage SPA ใช้รูปแบบสองหน้าจอมาตรฐานสำหรับการจัดการ report template: หน้า list (`ReportTemplateManagement`) ที่มี `DataTable` ฝั่ง server (เปิดการเลือกแถว), Filters Sheet แบบ slide-over และปุ่ม action ใน header สี่ปุ่ม; และหน้า edit (`ReportTemplateEdit`) ที่เริ่มในโหมด view แบบอ่านอย่างเดียวและเปลี่ยนเป็นฟอร์มที่แก้ไขได้ตามต้องการ ทั้งสองหน้าจอลงทะเบียนภายใต้ prefix route `/report-templates` และถูกป้องกันด้วย key `requiredPermission` ต่อ route — `report_template.read` บน list, `report_template.create` บน create, `report_template.update` บน edit (ดู [Permissions §2](/th/backstage/report-templates/permissions))

หน้า edit ใช้ layout 2 pane (`grid-cols-1 lg:grid-cols-[minmax(320px,380px)_1fr]`) คอลัมน์ซ้ายคือ **Card เดียวที่มีสาม section** คั่นด้วยเส้น — **Template Info**, **Business Unit Scope** (ซึ่งมี checkbox ของ costing-method สำหรับ list template ด้วย) และ **Data Source** มัน scroll ไปพร้อมหน้า: build ก่อนหน้าปักหมุดคอลัมน์นี้ แต่มันสูงกว่าหน้าจอและไม่เคย stick จริง จึงย้ายการปักหมุดไปอีกฝั่ง คอลัมน์ขวา (`lg:sticky lg:top-20`) มี Card เดียวที่ header เป็น `TabStrip` สามแท็บ — **Dialog XML** (ซึ่งมี Dialog preview ด้วย), **Content XML** และ **Export XML** — บวกแท็บ **Carmen Report Designer** ระหว่าง Dialog XML กับ Content XML สำหรับ template รูปแบบ designer (ไม่มีแท็บ Preview แยกอีกตั้งแต่ carmen-backstage `f42305e4`) และตัว editor XML ถูกกำหนดขนาดให้พอดี viewport (ความสูงสูงสุด `calc(100vh - 21rem)`) เพื่อให้โค้ดอยู่ในมุมมองขณะฟอร์มซ้าย scroll ใต้ชื่อหน้าโดยตรงมี **lineage strip** (`SourceLineage`) สรุปว่ารายงานถูกประกอบอย่างไร: `Dialog · N fields → View|Function|Procedure <source_name> → <builder_key>` (hop สุดท้ายเฉพาะเมื่อตั้ง builder key; จำนวน field คือจำนวน child ที่ไม่ใช่ `<Label>` ของ `<Dialog>` หรือแสดงเพียง "Dialog" เมื่อ XML parse ไม่ได้) โครงสร้าง XML ที่แต่ละแท็บรับอยู่ใน [XML Spec](/th/backstage/report-templates/xml-spec); รูปแบบ JSON ของ `source_params` และชนิดการเก็บของ `allow_business_unit` / `deny_business_unit` อยู่ใน [Data Model](/th/backstage/report-templates/data-model)

## 2. `ReportTemplateManagement` — หน้า list (`/report-templates`)

### 2.1 Layout

หน้า render ภายใน `Layout` พร้อม header สองแถว: แถว title ("Report Templates" / แถว subtitle) และแถว action ที่มีปุ่ม **Import**, **Backup all**, **Export** และ **Add Template** (§2.3) ใต้แถว action เป็นแถวค้นหาและ filter: `Input` ค้นหาแบบ debounce ทางซ้ายที่ไฮไลต์สีเหลืองเมื่อมีคำค้น active และตัว trigger ของ **Filters** Sheet ทางขวา (แสดง badge จำนวน filter ที่ active เมื่อมี filter ใดถูกตั้ง) chip ของ filter ที่ active ปรากฏเป็นแถบใต้แถวค้นหาเมื่อมี filter ใด active; แต่ละ chip มีปุ่มลบในตัวและลิงก์ข้อความ **Clear all** พื้นที่เนื้อหาหลักคือ `DataTable` ในโหมด server-side พร้อม pagination และรองรับการเรียงลำดับ

### 2.2 Filters (panel แบบ Sheet)

การคลิก **Filters** เปิด Sheet ด้านขวา (`SheetContent side="right"`, `w-full sm:max-w-sm`) มีห้ากลุ่ม filter เชื่อมไว้ (`ReportTemplateManagement.tsx`, เนื้อ Sheet):

- **Status** — ปุ่ม toggle สองปุ่ม: **Active** (`is_active = true`) และ **Inactive** (`is_active = false`) การ toggle ปุ่มเพิ่มหรือถอดค่าออกจาก `statusFilter` SPA serialise การเลือกเป็น `is_active: boolean` ภายในอ็อบเจ็กต์ query `advance` ที่ส่งไป `GET /api-system/report-templates`
- **Source Type** — ปุ่ม toggle สามปุ่ม: **view**, **function**, **procedure** SPA serialise การเลือกเป็น `source_type` (scalar เมื่อเลือกค่าเดียว, `{ in: [...] }` เมื่อมากกว่าหนึ่ง) ภายใน `advance` สลับหลายค่าพร้อมกันได้
- **Template Type** — ปุ่ม toggle สองปุ่ม: **form**, **list** (เพิ่ม 2026-07-23 พร้อมการเปลี่ยนชื่อคอลัมน์ `template_type`) serialise แบบเดียวกับ Source Type (`template_type` แบบ scalar หรือ `{ in: [...] }`)
- **Calculation Method** — ปุ่ม toggle สี่ปุ่ม: **FIFO**, **Average**, **Average per location**, **Restricted only** การเลือก method จะจับคู่ template ที่ถูกแท็กด้วย method ใดที่เลือก **หรือ** ไม่มีแท็ก (template ที่ไม่มีแท็กรองรับทุก method); **Restricted only** จับคู่ template ที่มีอย่างน้อยหนึ่งแท็ก; ทั้งสองรวมกันหมายถึง "มีแท็กและมี method ที่เลือก" (`buildCalculationMethodWhere`, `pages/reportTemplates/calculationMethods.tsx`) ค่าที่เก็บถูกตรวจกับชื่อ method ที่รู้จักตอนอ่าน เพราะค่า enum ที่ผิดเพียงค่าเดียวทำให้ Prisma ตอบ 500 ทั้ง list
- **Template format** — **เพิ่ม 2026-11** (carmen-backstage `97d1ecac`) ปุ่ม toggle สองปุ่ม: **FastReport** (`fastreport`) และ **Carmen Report Designer** (`carmen_report_designer`) serialise เป็น `template_format` (scalar หรือ `{ in: [...] }`) ภายใน `advance`; ค่าที่เก็บซึ่งไม่ใช่หนึ่งในสองรูปแบบจะถูกทิ้งตอนอ่าน ตัวรูปแบบเองบันทึกไว้กับ [Report Designer](/th/backstage/report-templates/report-designer)

ไม่มีกลุ่ม filter Standard/Custom และไม่มี toggle แถวที่ถูก soft-delete (ต่างจาก clusters) เมื่อมี filter ใด active ปุ่ม **Clear All Filters** ปรากฏที่ท้าย Sheet badge จำนวน filter ที่ active (`activeFilterCount`) เพิ่มหนึ่งต่อหนึ่งกลุ่ม filter ที่มีค่า active ไม่ใช่ต่อค่า — ดังนั้นค่าสูงสุดที่แสดงคือ `5` (Status + Source Type + Template Type + Calculation Method + Template format)

### 2.3 Header actions

ปุ่มห้าปุ่มปรากฏในแถว action ของ header จากซ้ายไปขวา:

- **Import** (ไอคอน `Upload`) — เปิด dialog Import (§5.4) ครอบด้วย `<Can permission="report_template.create">`
- **Convert all to Carmen Report** (ไอคอน `Wand2`) — **เพิ่ม 2026-11** เปิด dialog Convert to Carmen Report (§5.7) สำหรับทุก template FastReport บน server ไม่ใช่เฉพาะหน้าหรือ filter ปัจจุบัน ครอบด้วย `<Can permission="report_template.create">`
- **Backup all** — ดาวน์โหลดทุก template ที่ตรงกับการค้นหา/filter ปัจจุบันเป็นไฟล์ JSON เดียว (§5.5): มันแบ่งหน้า list ทีละ 100 เพื่อรวบรวม id แล้ว fetch แต่ละ template แบบเต็ม (4 request พร้อมกัน) เพราะ endpoint ของ list ไม่คืน XML แสดง `Listing templates…` แล้ว `Backing up done/total` ครอบด้วย `<Can permission="report_template.read">`; ถูก disable ขณะโหลด ขณะ backup กำลังทำงาน หรือเมื่อตารางว่าง
- **Export** — export CSV ฝั่ง client ด้วยยูทิลิตี `generateCSV` / `downloadCSV` ที่ใช้ร่วมกัน (`handleExport`) export หน้าแถวที่โหลดอยู่ในปัจจุบันด้วย 13 คอลัมน์: `Name` (`name`), `Description`, `Name (TH)`, `Description (TH)`, `Report Group`, `Template format` (FastReport / Carmen Report Designer, เพิ่ม 2026-11), `Calculation Method` (ป้ายต่อกันด้วย ", " หรือ "All methods" เมื่อไม่มีแท็ก), `Standard`, `Status` แล้วสี่คอลัมน์ audit ที่สร้างผ่าน `auditCsvFields(normalizeAudit(t))` (§2.5) — เป็น timestamp ISO แบบ **สัมบูรณ์** เสมอ — **ไม่ใช่** `source_type`/`source_name` ชื่อไฟล์: `report-templates-<YYYY-MM-DD>.csv` ถูก disable ขณะโหลดหรือเมื่อตารางว่าง ไม่ gate ด้วย permission — ผู้ถือ `report_template.read` คนใดก็ export ได้
- **Add Template** — นำทางไป `/report-templates/new` ครอบด้วย `<Can permission="report_template.create">` — ซ่อนหากไม่มีสิทธิ์นั้น **ปุ่ม Add Template ใน empty-state มี gate เหมือนกันทุกประการ** (`addAction={<Can permission="report_template.create">...}`) — **ไม่ใช่** ไม่มี gate ซึ่งแก้ข้อผิดพลาดเดิมของ wiki; ดู [Permissions §7](/th/backstage/report-templates/permissions)

ไม่มีตัวเลือก Hard Delete ใน header ของ report-template การ export CSV เป็นฝั่ง client ล้วน — ทำงานบน array `templates` ในหน่วยความจำ ไม่ใช่ endpoint backend แยก

### 2.4 Row actions และการเลือกแถว

คอลัมน์แรกคือ checkbox เลือกแถว (`enableRowSelection`, id คือ id ของ template) การเลือกแถวแสดงแถบเหนือตาราง — `N selected`, **Download backup (N)** และ **Clear** การเลือกมีเฉพาะหน้าปัจจุบัน: ถูกทิ้งเมื่อหน้า ขนาดหน้า การค้นหา การเรียงลำดับ หรือ filter เปลี่ยน

แต่ละแถวมี `DropdownMenu` (ปุ่มไอคอน ⋯) ที่มีสูงสุด **หก** รายการ แต่ละรายการครอบด้วย gate `<Can>` ของตัวเอง:

- **Edit** — นำทางไป `/report-templates/:id/edit` ครอบด้วย `<Can permission="report_template.update">`
- **Duplicate** — **เพิ่ม 2026-11** เปิด dialog Duplicate (§5.6) สำหรับแถว ครอบด้วย `<Can permission="report_template.create">`
- **Convert to Carmen Report** — **เพิ่ม 2026-11** แสดงเฉพาะแถวที่ `template_format` เป็น `fastreport` เปิด dialog Convert to Carmen Report (§5.7) สำหรับ template เดียวนั้น ครอบด้วย `<Can permission="report_template.create">`
- **View History** (ฟีเจอร์ Activity Trail แบบ cross-cutting) — ครอบด้วย `<Can permission="activity_log.read" clusterId={BACKSTAGE_SCOPED_RECORD}>`; `onSelect` เปิด `ActivityTrailSheet` ที่ใช้ร่วมกันสำหรับแถวผ่าน `activityTrail.openFor(row.original.id)` การบันทึกเริ่ม 2026-08-31 — template ที่สร้างก่อนหน้านั้นแสดงประวัติว่าง ฟีเจอร์เดียวกับ [clusters](/th/backstage/clusters/ui-screens)/[business-units](/th/backstage/business-units/ui-screens)/[users](/th/backstage/users/ui-screens)/[applications](/th/backstage/applications/ui-screens) อย่าสับสนกับ sheet เวอร์ชัน XML (§5.3) ซึ่งบันทึก snapshot ของเนื้อหา ไม่ใช่เหตุการณ์ audit
- **Download backup** — `<Can permission="report_template.read">`; fetch template เดียวนั้นแบบเต็มและดาวน์โหลดเป็น backup JSON (§5.5)
- **Delete** — ตั้ง state `deleteId`; เปิด `ConfirmDialog` ยืนยัน Soft Delete (§5.2) เมื่อยืนยัน เรียก `DELETE /api-system/report-templates/:id` ครอบด้วย `<Can permission="report_template.delete">`

สำหรับ session ที่มีเพียง `report_template.read` Edit, Duplicate, Convert และ Delete ถูกซ่อน; เมนูยังมี **Download backup** (และ View History หากถือ `activity_log.read` ด้วย)

ไม่มี row action Hard Delete การลบแบบถาวรไม่ถูกเปิดจาก Backstage SPA สำหรับ report template

### 2.5 Audit columns

`DataTable` มีคอลัมน์ checkbox เลือกแถวนำหน้า แล้วคอลัมน์ต่อไปนี้ตามลำดับ (`ReportTemplateManagement.tsx`, array `columns`):

| ส่วนหัวคอลัมน์ | Accessor / field | หมายเหตุ |
|---|---|---|
| Name | `name` | ข้อความลิงก์ที่คลิกได้ในภาษาของ UI (`pickLocalized` บน `name_i18n` fallback เป็น `name`) โดยมีภาษาอื่นเป็น subtext จางและคำอธิบายด้านล่าง; นำทางไป `/report-templates/:id/edit` |
| Template Type | `template_type` | **เพิ่ม 2026-07-23** `Badge` แบบ outline ขึ้นต้นตัวพิมพ์ใหญ่ ค่าเริ่มต้น `list` เมื่อไม่มี |
| Template format | `template_format` | **เพิ่ม 2026-11** `Badge` แบบ outline: FastReport หรือ Carmen Report Designer backend รุ่นเก่าที่ไม่ส่ง `template_format` จะได้รูปแบบที่เดาจากเนื้อหา ในแบบเดียวกับหน้า edit |
| Report Group | `report_group` | `Badge` แบบ outline; เมื่อ `template_type = 'form'` และ `is_default` จะ render badge "Default" แบบเติมสีที่สองควบคู่ |
| Calculation Method | `calculation_methods` | **เพิ่ม 2026-10** badge แบบ outline สำหรับ method ที่แท็กไว้ หรือ "All methods" แบบจางเมื่อไม่มีแท็ก; เรียงลำดับไม่ได้ |
| Standard | `is_standard` | `Standard` (default badge) หรือ `Custom` (secondary badge) — แสดงไม่ว่า `template_type` ใด แม้ field จะแก้ไขได้เฉพาะ list template ในฟอร์ม edit |
| Status | `is_active` | `Active` (success badge) หรือ `Inactive` (secondary badge) |
| Created | ผ่าน `auditColumns<ReportTemplate>({ t })` | **แก้ไข — ไม่ใช่ตัว render รูปแบบคงที่แบบกำหนดเองอีกต่อไป** render `<AuditMeta variant="cell" actor={normalizeAudit(row).created} />`: เวลาสัมพัทธ์ (เช่น "5mo ago") ในบรรทัดแรก ชื่อ actor ในบรรทัดที่สอง timestamp สัมบูรณ์เต็มเป็น tooltip `title` เมื่อ hover |
| Updated | ผ่าน `auditColumns<ReportTemplate>({ t })` | render `AuditMeta variant="cell"` แบบเดียวกัน สำหรับ `normalizeAudit(row).updated` **แก้กฎการระงับ:** เซลล์ว่างเมื่อ record ไม่เคยถูกแก้ไข — ตัดสินโดย `everEdited` (มี **ชื่อ** actor หรือ timestamp ต่างจาก `created` โดยไม่มีชื่อ) ไม่ใช่การเปรียบเทียบ `updated_at === created_at` ธรรมดา |
| Actions | — | ปุ่มไอคอน `DropdownMenu`; ดู §2.4 |

**ถอดออก 2026-07-23:** คอลัมน์ "Source" เดิม (เซลล์สองบรรทัด `source_type` + `source_name`) ไม่มีใน list อีกแล้ว — `source_type`/`source_name` เป็น field เฉพาะหน้า edit ตอนนี้; คอลัมน์ Template Type เข้ามาแทนที่ ไม่มีคอลัมน์ `deleted_at` / `deleted_by_name` — list ไม่รองรับ filter แสดง soft-deleted (ต่างจาก list ของ clusters) การเรียงลำดับเริ่มต้นคือ `name:asc` (เดิมคือ `created_at:desc` ก่อน 2026-07-23 — ดู §6 สำหรับการย้าย key ที่คงไว้ซึ่งเกิดจากสิ่งนี้) ขนาดต่อหน้าที่เก็บอ่านผ่าน `readStoredPerpage('perpage_report_templates', 10)` — จำนวนเต็ม 1 ถึง 100 เท่านั้น เพราะ gateway ตอบ `400 INVALID_PERPAGE` กับค่าอื่น

`normalizeAudit()` (`../carmen-backstage/src/utils/audit.ts`) อ่าน shape **nested** ก่อนแล้ว fallback ไป shape **flat**: `fromNested(nested?.created) ?? fromFlat(record.created_at, record.created_by_name, record.created_by)` ลำดับเดียวกันสำหรับ `updated` ทำให้นิยามคอลัมน์เดียวกันใช้ได้ไม่ว่า route backend ใดจะย้ายไปใช้ shape response nested `audit.{created,updated}` แล้วหรือยัง

## 3. `ReportTemplateEdit` — โหมด create (`/report-templates/new`)

ในโหมด create (`isNew = true`) title ของหน้าคือ "New Report Template" และ subtitle คือ "Create a new report template" ฟอร์มแก้ไขได้ทันที — ไม่มีปุ่ม Edit ใน header, ไม่มี lineage strip, ไม่มีบรรทัด audit และไม่มี header action (Versions, backup และ View History ล้วนต้องมี record ที่บันทึกแล้ว) layout 2 pane เดียวกัน render เหมือนในโหมด edit

Field ที่จำเป็นตอน submit (`handleSubmit`):

| Field | จำเป็น | การตรวจสอบ |
|---|---|---|
| `template_type` | ใช่ | **เพิ่ม 2026-07-23** ต้องเป็น `list` หรือ `form`; แสดง error ในบรรทัดหากปล่อยไว้ที่ตัวเลือก placeholder ว่าง |
| `template_format` | ใช่ (เฉพาะ create) | **เพิ่ม 2026-11** FastReport หรือ Carmen Report Designer; เลือกตอนสร้าง template และอ่านอย่างเดียวหลังจากนั้น (ดู [Report Designer](/th/backstage/report-templates/report-designer)) |
| `name` (EN) | ใช่ | ไม่ว่างหลัง trim; แสดง error ในบรรทัดตอน blur และตอน submit |
| `report_group` | ใช่ | ไม่ว่าง; แสดง error ในบรรทัดตอน blur และตอน submit สำหรับ `template_type = 'form'` นี่คือ `<select>` ที่จำกัดด้วย `FORM_REPORT_GROUPS`; สำหรับ `list` คือ group combobox ที่สร้างค่าใหม่ได้ (§4.1) |
| รหัส BU scope | มีเงื่อนไข | **เพิ่ม 2026-11** list template ในโหมด **Only selected** หรือ **All except selected** ต้องมี BU อย่างน้อยหนึ่ง ("Select at least one business unit") รายการว่างจะหมายถึงทุก BU ที่ backend ดังนั้นหน้าจะไม่บันทึก |
| `source_name` | มีเงื่อนไข | จำเป็นเมื่อ `source_type` เป็น `function` หรือ `procedure`; optional สำหรับ `view` นอกจากนี้ backend ปฏิเสธ (`COMMON_VALIDATION_FAILED`) สิ่งที่ไม่ใช่ identifier เปล่า (`^[A-Za-z_][A-Za-z0-9_]*$`, ยาวไม่เกิน 63 ตัวอักษร) |

Field อื่นทั้งหมด (`name` TH, `description` EN/TH, `builder_key`, `is_standard`, `is_default`, `is_active`, `allow_run`, `allow_export`, BU scope, `calculation_methods`, `dialog`, `content`, `export_xml`, `source_params`) เป็น optional ตอนสร้าง ค่าเริ่มต้นจาก `initialFormData`: `template_type = ''` (placeholder ว่าง เว้นแต่ถูกเติมไว้ก่อน — ดูด้านล่าง), `is_standard = true`, `is_default = false`, `is_active = true`, `allow_run = true`, `allow_export = false`, `source_type = 'view'`

**create ที่เติมค่าไว้ก่อน (เพิ่ม 2026-07-23):** การนำทางจาก action "+ Add" ของหน้าจอ Form Groups ส่ง `{ template_type: 'form', report_group: <group code> }` ผ่าน router state เพื่อเติมค่าให้ฟอร์ม create (`seedInitialFormData`) ผู้เขียนจึงไม่ต้องเลือก type/group ใหม่ การเข้า `/report-templates/new` โดยตรง (ไม่มี state) ได้ค่าเริ่มต้นว่างธรรมดาข้างต้น

แถบ action แบบ sticky (§4.9) แสดงป้าย **Create Template** เมื่อ submit เรียก `POST /api-system/report-templates` เมื่อสำเร็จ หาก response มี `id` จะนำทางไป `/report-templates/:id/edit` ด้วย `{ replace: true }` เพื่อให้ Back กลับไป list ไม่ใช่ฟอร์ม create หากไม่มี `id` กลับมาจะนำทางไป `/report-templates` backend ตอบ `REPORT_TEMPLATE_NAME_ALREADY_EXISTS` สำหรับชื่อ (EN) ที่ template ที่ยังไม่ถูกลบใช้อยู่แล้ว

## 4. `ReportTemplateEdit` — โหมด view/edit (`/report-templates/:id/edit`)

หน้าเริ่มใน **โหมด view** (`editing = false`) แถว `actions` ของ `PageHeader` (render เมื่อ record โหลดแล้ว ไม่ขึ้นกับ `editing`) มี จากซ้ายไปขวา: ปุ่ม **View History** ที่ gate ด้วย `<Can permission="activity_log.read" clusterId={BACKSTAGE_SCOPED_RECORD}>` (Activity Trail ดู [Permissions §7](/th/backstage/report-templates/permissions)); ปุ่ม **XML versions** (§5.3, `<Can permission="report_template.read">`, ซ่อนทั้งหมดเมื่อ endpoint versions ตอบ 404); **Download backup** (§5.5, `<Can permission="report_template.read">`); **Duplicate** (§5.6, `<Can permission="report_template.create">`, เฉพาะโหมด view — เพิ่ม 2026-11); จากนั้นเป็น **Cancel** (ขณะแก้ไข) หรือ **Edit** (ไอคอน `<Pencil>`, ครอบด้วย `<Can permission="report_template.update">` — session ที่ไม่มีสิทธิ์นั้นเห็นหน้าอ่านอย่างเดียวถาวร; ในทางปฏิบัติ guard `report_template.update` ของ route edit เองบล็อก session เช่นนั้นอยู่แล้ว ดังนั้น gate ในหน้าจึงตรวจ key เดิมซ้ำ) การคลิก **Edit** บันทึก `formData` ปัจจุบันลง `savedFormData` และตั้ง `editing = true` ข้างชื่อ badge `v<doc_version>` แสดงเวอร์ชัน optimistic-lock ซึ่งก็เป็นหมายเลขเวอร์ชันของแถวล่าสุดใน sheet เวอร์ชัน **ตั้งแต่ 2026-11-24** badge outline `Rev. <major>.<minor>` อยู่ก่อนหน้า (tooltip "Revision printed on the report footer"): revision ที่บันทึกซึ่ง micro-report พิมพ์ใน footer ของรายงาน ([Data Model §2.3](/th/backstage/report-templates/data-model)) badge ถูกซ่อนบน backend ที่ไม่คืน revision

**บรรทัด audit:** `PageHeader` ยังรับ prop `audit={normalizeAudit(templateRecord)}` (เฉพาะเมื่อ `!isNew && !loading`) ซึ่ง render หนึ่งบรรทัดใต้ subtitle ("Created `<relative>` by `<name>` · Updated `<relative>` by `<name>`") ผ่าน component `AuditMeta variant="header"` ที่ใช้ร่วมกัน แต่ละครึ่งละออกหากไม่เกี่ยวข้อง timestamp สัมบูรณ์เต็มเป็น tooltip เมื่อ hover ในโหมด edit ช่อง subtitle เป็น lineage strip (§1) แทนข้อความธรรมดา

### 4.0 การ gate not-found และ doc_version (เพิ่มทั้งคู่ 2026-07-23)

`id` ที่ผิดหรือถูกลบ render shell not-found เฉพาะแทนฟอร์ม edit: `PageHeader` ที่มีเพียงลิงก์กลับ, `EmptyState` ไอคอน `SearchX` ชื่อ "Report template not found" และปุ่ม "Back to report templates" — เลียนแบบ pattern เดียวกันที่เพิ่มให้ clusters/business-units/users/applications `docVersion` ถูกจับจาก record ที่โหลด (`getDocVersion`) และส่งกลับทุก `PUT`; ความขัดแย้งของเวอร์ชันแสดง toast `notifyVersionConflict()` ที่ใช้ร่วมกันและ re-fetch แทนการเขียนทับเงียบ ๆ

ใต้ header แถว badge แสดง: Active/Inactive แล้วเป็น badge Standard/Custom (list template) หรือ badge Default (form template แสดงเฉพาะเมื่อ `is_default`) แล้วค่า `report_group` เป็น badge outline เฉพาะการโหลดครั้งแรก หาก Dialog XML ว่างแต่ Content XML ไม่ว่าง (ปกติของ Form template) หน้าจะเปิดที่แท็บ Content แทน editor Dialog ว่าง; การโหลดซ้ำภายหลัง (หลังบันทึกหรือ restore) ไม่เคยย้ายแท็บที่ active

### 4.1 การ์ดซ้าย — section Template Info

ชื่อ section: "Template Info"

| Field | ชนิด input | จำเป็น | หมายเหตุโหมด edit |
|---|---|---|---|
| `template_type` | `<select>` (List / Form) | ใช่ | ในโหมด view แสดงเป็น `Badge` แบบ outline เปลี่ยนว่า switch `is_standard`/`is_default`/run-export ตัวใดและตัวควบคุม `report_group` แบบใด (select หรือข้อความอิสระ) render ด้านล่าง |
| `name` (EN) | `Input` ข้อความ | ใช่ | ป้าย "Name (EN)"; `required`, error destructive ในบรรทัดตอน blur และ submit โหลดจากคอลัมน์ `name` ธรรมดาก่อน (ผู้เขียนภายนอกอัปเดตเฉพาะ `name`/`description`) fallback เป็น `name_i18n.en` |
| `name_th` | `Input` ข้อความ, สูงสุด 255 | ไม่ | **เพิ่ม 2026-10** เก็บเป็น `name_i18n.th` |
| `description` (EN) | `<textarea>` | ไม่ | 3 แถว |
| `description_th` | `<textarea>` | ไม่ | **เพิ่ม 2026-10** เก็บเป็น `description_i18n.th` |
| `report_group` | `<select>` (form template) หรือ `Input` ข้อความ (list template) | ใช่ | เฉพาะโหมด edit (โหมด view แสดงเป็น badge ใต้ header) สำหรับ `template_type = 'form'`: จำกัดด้วย `FORM_REPORT_GROUPS` โดยคงค่าปัจจุบันไว้เป็นตัวเลือกพิเศษหากเป็นรหัสเก่าที่อยู่นอกรายการนั้น สำหรับ `list` (**เปลี่ยน 2026-11**): `ReportGroupCombobox` combobox ที่สร้างค่าใหม่ได้ ซึ่งแสดงกลุ่มที่ list template ที่ใช้งานอยู่ใช้อยู่แล้ว แต่ละกลุ่มพร้อมจำนวน template (`useReportGroups` แบ่งหน้า `GET /api-system/report-templates` ทีละ 100 แถว สูงสุด 20 หน้า กรองเป็น `template_type = 'list'` เพราะ backend ไม่มี endpoint distinct-groups) ข้อความที่พิมพ์คือค่า; ชื่อใหม่แสดงแถว "add" ค่าที่ตรงกับกลุ่มที่มีอยู่แบบไม่สนตัวพิมพ์จะ snap ไปที่การสะกดของกลุ่มนั้นตอน blur และอีกครั้งตอน submit ดังนั้น `inventory` ไม่เคยอยู่ข้าง `Inventory` |
| `is_standard` | checkbox | — | เฉพาะโหมด edit, **เฉพาะเมื่อ `template_type ≠ 'form'`** ค่าเริ่มต้น `true` **ยังถูกบังคับเป็น `true` ตอน submit สำหรับ form template ไม่ใช่แค่ซ่อน:** `is_standard: isForm ? true : formData.is_standard` |
| `is_default` | checkbox ("Default for this report group") | — | เฉพาะโหมด edit, **เฉพาะเมื่อ `template_type = 'form'`** หมายเหตุเตือนว่าการบันทึก default ที่สองในกลุ่มเดียวกันล้มเหลวฝั่ง server (partial unique index) — ให้ยกเลิกตัวอื่นก่อน ส่งเฉพาะ form template (ละไว้สำหรับ list เพื่อคงค่าที่เก็บ) |
| `is_active` | checkbox | — | เฉพาะโหมด edit ค่าเริ่มต้น `true` |
| `allow_run` | checkbox ("Run report") | — | **เพิ่ม 2026-10** โหมด edit, **เฉพาะ list template** คำใบ้: "Show the Run Report button in Report List." |
| `allow_export` | checkbox ("Export data") | — | **เพิ่ม 2026-10** โหมด edit, **เฉพาะ list template** คำใบ้: "Show the Export data button. Needs an Export XML." แสดงคำเตือนเมื่อเปิดแต่ Export XML ว่าง ("the button stays hidden"); เมื่อปิดทั้งสอง switch หมายเหตุระบุว่า template ถูกซ่อนจาก Report List |

สำหรับ form template `allow_run`/`allow_export` ไม่ถูกส่งเลย; switch แบบ list-type ถูกบังคับใช้โดย micro-report ดู [Report Templates](/th/backstage/report-templates) §3 ในโหมด view flag วงจรชีวิตไม่ใช่ field ของฟอร์ม — เป็น badge ในแถว header

### 4.2 การ์ดซ้าย — section Business Unit Scope

ชื่อ section: "Business Unit Scope"

**เปลี่ยน 2026-11** (carmen-backstage `333f59b9`, `8cf9fe73`, `1b264933`) input chip Allow/Deny สองตัวหายไป `BuScopeField` แสดงขอบเขตเป็น **หนึ่งโหมด** บวกรายการ BU เดียว:

| โหมด (radio) | ความหมาย | บันทึกเป็น |
|---|---|---|
| **All business units** | ทุก BU เห็น template | `allow_business_unit = ''`, `deny_business_unit = ''` |
| **Only selected** | เฉพาะ BU ที่ระบุ | `allow_business_unit = <codes CSV>`, `deny_business_unit = ''` |
| **All except selected** | ทุก BU ยกเว้นที่ระบุ | `allow_business_unit = ''`, `deny_business_unit = <codes CSV>` |

รายการ BU คือ `BusinessUnitMultiSelect` (ใช้รหัส BU เป็น key) ที่ค้นหา business unit ฝั่ง server ผู้เขียนจึงเลือก BU ด้วยชื่อหรือรหัสแทนการพิมพ์รหัส รหัสถูก trim ลดความซ้ำแบบไม่สนตัวพิมพ์ และเรียงลำดับ ตอนโหลด `deriveBuScope` map คู่ที่เก็บเป็นโหมด: allow list ที่ไม่ว่างกลายเป็น **Only selected** (allow ลบ deny) มิฉะนั้น deny list ที่ไม่ว่างกลายเป็น **All except selected** มิฉะนั้น **All business units** แถวที่มีทั้งสองรายการแสดงหมายเหตุ "This template had both Allow and Deny lists. It is shown here as one list with the same effect and will be saved this way." การบันทึก **Only selected** หรือ **All except selected** โดยไม่มี BU ถูกบล็อก (§3)

ในโหมด view field แสดง "All business units" หรือชื่อโหมดพร้อมรายการ BU ที่ disable สำหรับ form template แสดง "All business units (form template)" และ `handleSubmit` ส่ง `''` ทั้งสองคอลัมน์ คอลัมน์ที่เก็บยังคงเป็น `allow_business_unit` / `deny_business_unit` ([Data Model](/th/backstage/report-templates/data-model) §6 ข้อ 4)

**Calculation method** (ใหม่, **เฉพาะ list template**): ใต้ chip เป็นแถว checkbox สามตัว — FIFO, Average, Average per location — พร้อมคำใบ้ "Leave all unchecked if the report works with every costing method. Business units using an unchecked method will not see or run it." โหมด view แสดง method ที่แท็กไว้เป็น badge หรือ \"All methods\" array ถูกคงในลำดับ canonical (`fifo`, `average`, `average_per_location`) เสมอ ดังนั้นการติ๊กออกแล้วติ๊กกลับไม่นับเป็นการเปลี่ยนแปลง สำหรับ form template field ถูกซ่อนและส่ง `calculation_methods: []`

**หมายเหตุการเก็บ:** คอลัมน์ Prisma `allow_business_unit` และ `deny_business_unit` เป็น `Json @db.JsonB` (ดู [Data Model §2.1](/th/backstage/report-templates/data-model)) SPA อ่านค่า API เป็นได้ทั้งสอง shape (`parseBuList`) และ map เป็นโหมดด้วย `deriveBuScope` ตอนบันทึก `buScopePayload` ส่งสตริง CSV ใน payload (อ็อบเจ็กต์ `bu_scope` เฉพาะหน้าไม่เคยถูกส่ง) และ service เก็บตามที่ได้รับ ดังนั้นแถวที่บันทึกจากหน้านี้เก็บสตริง JSON ขณะที่แถวที่ seed อาจเก็บ array; micro-report parse ได้ทั้งสอง ผู้ทดสอบที่ตรวจ API round-trip ควรอ่านหน้า data-model เพื่อดูรูปแบบที่เก็บที่แน่นอน

### 4.3 การ์ด Metadata — ถอดออก 2026-08-22

**แก้ไข:** ไม่มีการ์ด "Metadata" แยกบนหน้านี้ Commit `682652d94c3ee5e243f22459d13ee410bb92f804` (2026-08-22, `refactor(audit): หน้า Edit และ Hero ที่คู่กันใช้ AuditMeta`) ลบการ์ดแบบกำหนดเอง — ทั้งสี่ field อ่านอย่างเดียวและการตรวจการมีอยู่ที่ gate มันหายไปทั้งคู่ ข้อมูลเทียบเท่าตอนนี้ render เป็นบรรทัด audit เดียวใน `PageHeader` ของหน้าเอง ซึ่งบันทึกใน §4 ข้างต้น — ข้อมูลพื้นฐานเดียวกัน (`normalizeAudit(templateRecord)`) พฤติกรรม "ซ่อนในโหมด create" เดียวกัน แต่ใช้การจัดรูปแบบเวลาสัมพัทธ์แทนแบบสัมบูรณ์ นี่คือ pattern "hero ดูดซับ metadata ของโหมดอ่าน" เดียวกันที่บันทึกบน [users](/th/backstage/users/ui-screens), [rbac](/th/backstage/rbac/ui-screens) และ [news](/th/backstage/news/ui-screens)

### 4.4 การ์ดซ้าย — section Data Source

ชื่อ section: "Data Source"

**Source Type** (`source_type`): `<select>` ที่มีสามตัวเลือกในโหมด edit: `View`, `Function`, `Procedure` (ค่า: `view`, `function`, `procedure`) ในโหมด view render เป็น `Badge` แบบ outline การเปลี่ยน `source_type` อัปเดต placeholder ของ Source Name และกำหนดว่า `source_name` จะจำเป็นหรือไม่

**Source Name** (`source_name`): `Input` ข้อความในโหมด edit จำเป็นเมื่อ `source_type` เป็น `function` หรือ `procedure`; optional สำหรับ `view` ข้อความ placeholder เปลี่ยนตามชนิด: `e.g. v_pr_summary` (view), `e.g. fn_pr_report` (function), `e.g. sp_pr_report` (procedure) ข้อความช่วยด้านล่าง: "Plain identifier only — no schema prefix, no quotes. Resolved against each tenant's schema at runtime." ในโหมด view render เป็น `ReadOnlyField` ตอนบันทึก ค่าว่างถูกส่งเป็น `null` (เพื่อให้ล้าง `source_name` ที่มีอยู่ได้; `undefined` จะปล่อยไว้ไม่แตะ)

**Sample data from** (แผง probe ในบรรทัด, เฉพาะโหมด edit; เรียกว่า **Browse in BU** ก่อน 2026-11-30): แผงขอบเส้นประใต้ input Source Name ผู้เขียนเลือก business unit ด้วย `BusinessUnitCodePicker` (`probe_bu`, ค้นหาฝั่ง server ด้วยชื่อหรือรหัส แสดงชื่อ BU) การเลือก BU โหลดอ็อบเจ็กต์ของมันทันที (ไม่มีปุ่ม **Load** อีกแล้ว carmen-backstage `bcf71db8`) และ SPA เรียก `reportTemplateService.listDbObjects(buCode)` → `GET /api-system/report-templates/db-objects?bu_code=<buCode>` ซึ่ง gateway ป้องกันด้วย `sql_workbench.read` (§5.1) response (`{ views, functions, procedures }` แต่ละตัวเป็น `Array<{ name, kind }>`) ถูกเก็บใน state `dbObjects` dropdown `<select>` ปรากฏแสดงอ็อบเจ็กต์ทั้งหมดที่ตรงกับ `source_type` ปัจจุบัน; การเลือกหนึ่งตัวเติม `source_name` BU code ที่ใช้ล่าสุดถูกคงไว้ใน key `localStorage` `report_template_probe_bu` เพื่อรอดการโหลดหน้าใหม่; การล้าง picker ล้างรายการอ็อบเจ็กต์และลบ key หาก `source_type` ที่เลือกไม่มีอ็อบเจ็กต์ใน BU นั้น จะแสดงข้อความตัวเอียง "No `<type>`s found in `<BU>`" แทน select การโหลดล้มเหลวแสดง `FetchErrorState` พร้อมปุ่ม Retry

**Source Parameters** (`source_params`): ตารางแก้ไขได้ของรายการ `SourceParamRow` คอลัมน์: `Filter Field (ReportFilters)`, `PG Type` (สตริงชนิด PostgreSQL เช่น `date`, `uuid`, `text`), `Nullable` (checkbox) ปุ่ม **+ Add Param** ต่อแถวว่าง (ซ่อนสำหรับ view); แต่ละแถวมีปุ่มลบ `×` ในโหมด view ตาราง render แบบอ่านอย่างเดียวด้วยข้อความ monospace และทั้ง section ถูกซ่อนสำหรับ source แบบ `view` (view ไม่รับ parameter — filter ใช้ผ่านเงื่อนไข WHERE) สำหรับ `source_type = 'procedure'` หมายเหตุตัวเอียงอธิบายว่า: "Procedure must accept these positional args plus an INOUT refcursor at the end (default name `rs`). Filters are applied inside the procedure — executor will not add a WHERE clause."

**Builder Key** (`builder_key`): `Input` ข้อความ optional; placeholder `e.g. pr-summary` ในโหมด view render เป็น `ReadOnlyField`

### 4.5 Pane ขวา — แท็บ Dialog XML

ป้ายแท็บ "Dialog XML" พร้อม badge จำนวนบรรทัดและจุดแดง (`aria-label="Has errors"`) เมื่อ XML parse ไม่ได้ **ตั้งแต่ 2026-11 (`f42305e4`) แท็บมีทั้ง editor และ Dialog preview (§4.8)**: เคียงข้างกันตั้งแต่ความกว้าง 1536px ซ้อนกันเมื่อแคบกว่านั้น (editor ถูกจำกัดที่ 240px เพื่อให้ preview อยู่ในมุมมอง) แถบแท็บคือ component `TabStrip` ที่ใช้ร่วมกัน (prop `count`/`hasError`) โฮสต์ `XmlEditor` (CodeMirror) ด้วย `uploadAccept=".xml,.txt"`, `readOnly={!editing}`, `minHeight={360}`, `maxHeight="calc(100vh - 21rem)"` (editor scroll ภายในกล่องนั้นทั้งสองแกน — บรรทัดยาวไม่ wrap อีกตั้งแต่ 2026-10 ดังนั้น XML แสดงตรงตามที่เก็บ), `onParseChange={setDialogValidation}` editor ว่างแสดงสถานะ "empty XML" แบบเป็นกลางแทนเครื่องหมายถูกเขียว "Valid XML" Dialog XML กำหนดกล่องโต้ตอบ filter ที่แสดงแก่ผู้ใช้ปลายทางตอนรันรายงาน; ดู [XML Spec §2](/th/backstage/report-templates/xml-spec)

### 4.6 Pane ขวา — แท็บ Carmen Report Designer และแท็บ Content XML

**แท็บ Carmen Report Designer** (เฉพาะ template รูปแบบ designer ระหว่าง Dialog XML กับ Content XML): บรรทัดสถานะ, **Open Carmen Report Designer** / **Build with Carmen Report Designer** ขณะแก้ไข ("Press Edit to open the Carmen Report Designer." ในโหมด view) และหมายเหตุว่า data source มาจากไหน overlay เต็มจอ, data source และกฎการบันทึกบันทึกไว้ที่ [Report Designer](/th/backstage/report-templates/report-designer) §3

**แท็บ Content XML:** ป้ายแท็บ "Content XML" พร้อม badge จำนวนบรรทัดและจุดแดงเมื่อไม่ถูกต้อง (สำหรับ template รูปแบบ designer จุดตาม parser ของ designer และ error บรรทัด/คอลัมน์แสดงใต้ editor) การตั้งค่า `XmlEditor` เดียวกัน ยกเว้น `uploadAccept=".frx,.xml,.txt"` (นามสกุล `.frx` รองรับการย้าย template FastReport ที่มีอยู่) และ `onParseChange={setContentValidation}` ดู [XML Spec §3](/th/backstage/report-templates/xml-spec)

### 4.7 Pane ขวา — แท็บ Export XML

**เพิ่ม 2026-10** ป้ายแท็บ "Export XML" พร้อมจำนวนบรรทัดและจุด error `XmlEditor` ผูกกับ `export_xml` (`uploadAccept=".xml,.txt"`, ชื่อดาวน์โหลด `export.xml`) ใต้ editor คำเตือนแบบไม่บล็อกจาก `lintExportXml(export_xml, content)` ปรากฏเป็นรายการสีอำพัน: element root ต้องเป็น `<Export>`, อย่างน้อยหนึ่ง `<Column>`, แต่ละคอลัมน์ต้องมี `Header` และมี `Field`/`Value`/`Expression` เพียงหนึ่งตัวพอดี, `Sort` ต้องมี `Field` และ `Desc` เป็น `true`/`false` และการอ้างอิง `Field`, `Sort Field` หรือ expression ที่มี `[bracketed]` ใดที่ไม่ใช่คอลัมน์ที่ประกาศใน `<TableDataSource>` ของ Content XML (field ที่คำนวณ `GroupBy`, `BuName`, `CalculationMethod` ได้รับยกเว้น) ทำให้เกิด "… is not a column in Content XML — the cell will be empty" การบันทึกไม่เคยถูกบล็อกด้วยคำเตือนเหล่านี้ editor ว่างถูกบันทึกเป็น `null` ดู [XML Spec §4](/th/backstage/report-templates/xml-spec)

### 4.8 Dialog preview และ Dialog layout editor (ภายในแท็บ Dialog XML)

ไม่มีแท็บ Preview อีกแล้ว (ถอดออก 2026-11, carmen-backstage `f42305e4`); preview render ข้างหรือใต้ editor Dialog XML และ scroll ด้วยตัวเอง

- **โหมด view** (หรือ viewport แคบกว่า 768px): `<DialogPreview xml={formData.dialog} />` render Dialog XML เป็นฟอร์มที่ disable บน grid กว้างตาม `Cols` (1 ถึง 4 คอลัมน์ พร้อม badge แสดงจำนวนที่มีผลจริง) พร้อม header ที่แสดงจำนวน field จำนวนต่อ tag และจำนวนคำเตือน คำเตือนของ parser (`Cols`/`ColSpan` ที่ไม่ถูกต้องหรือถูก clamp, group ซ้อนที่ถูกทำให้แบน, group ว่าง, `ColSpan` บน `<Label>`, element ที่ไม่รู้จัก, label ที่ไม่มี control หรือ control ที่ไม่มี label) ถูกแสดงเหนือ grid Dialog ว่างแสดง empty state ไม่ใช่ error; ไม่มี root `<Dialog>` หรือ XML ที่ parse ไม่ได้แสดงกล่องแดง "Preview unavailable" ประกาศพิเศษสองข้อปรากฏเมื่อ XML ใช้ `<Group>` หรือ attribute `Label=` บน control เตือนผู้เขียนว่า build ของ inventory ต้องรองรับอยู่แล้ว (ดู [XML Spec](/th/backstage/report-templates/xml-spec) §2) บนหน้าจอแคบในโหมด edit มีบรรทัดบอกให้เปิดแท็บบนหน้าจอที่กว้างกว่าเพื่อจัด layout
- **โหมด edit บนหน้าจอกว้าง:** preview กลายเป็น **Dialog layout editor** (`DialogLayoutEditor`, `@dnd-kit`) ผู้เขียนทำได้: เลือก **Columns** 1 ถึง 4; ขยาย/ลดเซลล์ด้วย stepper ColSpan; ลากเซลล์ด้วย handle เพื่อเรียงใหม่หรือย้ายเข้า/ออกจาก `<Group>` (เป้าหมายการวางแบบ pointer-first, โซนวาง \"end of dialog\", การลากด้วยคีย์บอร์ดด้วย Space/Enter และปุ่มลูกศร, ประกาศสำหรับ screen reader แบบแปลภาษา; การวางที่ถูกปฏิเสธแสดง toast เช่น group ใส่ใน group อื่นไม่ได้ และช่วงที่ใช้ label \"to\" ที่ซ่อนอยู่ใส่ใน group ไม่ได้); ติ๊กเซลล์และ **Group N cells** / **Ungroup**; **Add field** ด้วย Date, Lookup, Date range (From / To) หรือ Lookup range (From / To) — แทรกหลังเซลล์ที่ focus หรือภายใน group ที่ focus โดยใช้หมายเลข `Name` ที่น้อยที่สุดที่ทำให้ทุกชื่อไม่ซ้ำ; และลบเซลล์หรือ group พร้อม toast **Undo** (undo ปฏิเสธด้วย \"the dialog changed since\" หาก XML เปลี่ยนไปแล้ว) การคลิกเซลล์ focus มันและเปิด **property panel** ข้าง canvas (หรือใต้มันบน editor ที่แคบกว่า): Label, Name (ตัวอักษร ตัวเลข และ `_` ไม่ขึ้นต้นด้วยตัวเลข ไม่ซ้ำ), ค่าเริ่มต้น (Date รับ `@today`), data source (พร้อมรายการแนะนำ source ที่รู้จัก) หรือ **Fixed list** ของแถวข้อความที่แสดง/ค่า (`~` ในค่าถูกปฏิเสธเพราะเป็นตัวคั่นรายการ), Multi-select, ColSpan, ป้าย From/To ของช่วง และ Heading ของ group input ของ panel ที่ไม่ถูกต้องบล็อกการย้ายไปเซลล์อื่นจนกว่าจะแก้หรือ Esc คืนค่าก่อนหน้า ทุกการเปลี่ยนแปลงถูกเขียนตรงเข้า `formData.dialog` จึงไหลผ่านเส้นทาง unsaved-changes และบันทึกปกติ; แท็บ Dialog XML แสดง XML ที่ได้ ขณะกำลังลาก Esc ยกเลิกการลากและไม่ trigger shortcut Cancel ของหน้า

### 4.9 แถบ action แบบ sticky

render เมื่อ `editing = true` เป็นแถบ `fixed bottom-0 ... z-40` พร้อมฉากหลังโปร่งแสง เลื่อนเข้าตามความกว้าง sidebar (`md:left-16 lg:left-60`)

ด้านซ้าย: ตัวบ่งชี้ unsaved-changes เมื่อ `hasChanges = true` (คือ `editing` เป็น true และ `formData !== savedFormData` ปัจจุบัน) แสดงจุดสีอำพันกะพริบ + ข้อความ "Unsaved changes" เมื่อยังไม่มีการเปลี่ยนแปลง แสดง "No changes" ด้วยสี muted foreground

**ตัวเลือก revision** (โหมด edit, **เพิ่ม 2026-11-24**, `RevisionBumpToggle`): ข้างตัวบ่งชี้ `Rev. 1.2 →` และกลุ่ม radio สองปุ่ม ("Revision of this save") — **Minor 1.3** (เลือกไว้เป็นค่าเริ่มต้นทุกครั้งที่กด Edit; คำใบ้ "Small fix — moves the number after the dot") และ **Major 2.0** (คำใบ้ "Big change — moves the number before the dot, resets the one after") แต่ละปุ่มระบุ revision ที่การบันทึกนั้นจะสร้าง ตัวเลือกถูกส่งเป็น `revision_bump: 'minor' | 'major'` บน `PUT` ซ่อนในโหมด create และบน backend ที่ไม่คืน revision ดู [Data Model §2.3](/th/backstage/report-templates/data-model)

ด้านขวา จากซ้ายไปขวา:
- **Cancel** (ปุ่ม outline แสดงเฉพาะเมื่อ `!isNew`) — เรียก `handleCancelEdit()`: คืน `formData` จาก `savedFormData` ตั้ง `editing = false` ล้าง `fieldErrors` และ `error` ไม่เรียก API
- **Create Template** / **Save Changes** (ปุ่ม primary) — เรียก `formRef.current?.requestSubmit()` ป้ายคือ "Create Template" ในโหมด create, "Save Changes" ในโหมด edit ถูก disable เมื่อกำลังบันทึกหรือ (ในโหมด edit) เมื่อ `!hasChanges` แสดง spinner `Loader2` ขณะ `saving = true`

**Keyboard shortcut**: hook `useGlobalShortcuts` ผูก Ctrl/Cmd+S กับ `formRef.current?.requestSubmit()` และ Escape ธรรมดา (ไม่มี modifier) กับ `handleCancelEdit()` (ถูกเพิกเฉยขณะการลากของ layout-editor active)

**Unsaved-changes guard**: `useUnsavedChanges(hasChanges)` ยิงคำเตือน `beforeunload` ของเบราว์เซอร์เมื่อผู้ใช้พยายามนำทางออกหรือปิดแท็บขณะ `hasChanges = true`

## 5. Dialogs และ sheets

### 5.1 ตัวเลือก BU สำหรับข้อมูลตัวอย่าง (เดิมคือ Browse in BU)

นี่ไม่ใช่ dialog แบบ modal — เป็น **แผงในบรรทัด** ภายในบล็อก Source Name ของ section Data Source มองเห็นเฉพาะโหมด edit (§4.4) แผงใช้ขอบเส้นประเพื่อแยกจากพื้นที่ฟอร์มหลัก

ขั้นตอน:
1. ผู้เขียนเลือก BU ใน picker **Sample data from** (`BusinessUnitCodePicker`) รหัสถูกคงไว้ทันทีที่ `localStorage.setItem('report_template_probe_bu', code)`; การล้าง picker ลบ key
2. การโหลดเริ่มทันที (spinner แสดงขณะ `loadingDbObjects = true`) ทำงานเฉพาะเมื่อรหัสเปลี่ยนจริง เพราะ picker รายงานรหัสเดิมซ้ำหลังโหลดชื่อ BU
3. SPA เรียก `reportTemplateService.listDbObjects(buCode)` → `GET /api-system/report-templates/db-objects?bu_code=<buCode>` **ฝั่ง server route นี้ถูกป้องกันด้วย `sql_workbench.read`** (`@RequireBackstagePermission('sql_workbench.read')`, `backstage_report-templates.controller.ts:130`) ไม่ใช่ key `report_template.*`: ผู้เขียนที่มี `report_template.update` แต่ไม่มีสิทธิ์ SQL Workbench ได้ toast error และสถานะ retry และต้องพิมพ์ `source_name` เอง
4. เมื่อสำเร็จ `<select>` render อ็อบเจ็กต์ของชนิดที่ตรงกัน (`views` / `functions` / `procedures` ตาม `source_type` ปัจจุบัน) ตัวเลือก placeholder แสดงจำนวน: "— pick from N `<type>`s in `<BU>` —"
5. การเลือกอ็อบเจ็กต์ตั้ง `formData.source_name` เป็นค่า `name` ของอ็อบเจ็กต์นั้น
6. เมื่อ error แสดง `toast.error` รีเซ็ต `dbObjects` เป็น `null` และ `FetchErrorState` พร้อมปุ่ม retry ปรากฏในแผง

หากรหัส probe BU ถูกคืนจาก `localStorage` ตอน mount `loadDbObjects` จะถูกเรียกอัตโนมัติ

### 5.2 ยืนยัน Soft Delete

ถูก trigger โดย row action **Delete** ใน `ReportTemplateManagement` ใช้ component `ConfirmDialog` ที่ใช้ร่วมกัน — การยืนยัน Yes/No แบบง่าย ไม่ต้องพิมพ์ยืนยัน คุณสมบัติ:
- **Title:** "Delete Report Template"
- **Description:** "Are you sure you want to delete this report template? This action cannot be undone."
- **ป้ายปุ่มยืนยัน:** "Delete" (variant destructive)

เมื่อยืนยัน เรียก `reportTemplateService.delete(id)` → `DELETE /api-system/report-templates/:id` เมื่อสำเร็จ `fetchTemplates()` re-fetch list การลบเป็น soft delete และไม่เขียนแถวเวอร์ชัน; ไม่มี dialog hard-delete

### 5.3 Sheet เวอร์ชัน XML

**เพิ่ม 2026-10** (commit backend `0aba9ec75`, `3468a5bc7`; SPA `ReportTemplateVersionsSheet`) ปุ่ม **XML versions** บน header ของหน้า edit (`<Can permission="report_template.read">`) เปิด sheet ด้านขวาชื่อ "Version history" ("Every save creates a version. Expand one to compare it with the current template.") hook probe `GET /api-system/report-templates/:id/versions` ครั้งเดียวตอน mount และซ่อนปุ่มทั้งหมดหาก backend ตอบ 404; มันโหลดรายการใหม่ทุกครั้งที่ sheet เปิด

- **รายการ:** หนึ่งแถวต่อเวอร์ชัน ใหม่สุดก่อน: `v<n>`, revision ที่พิมพ์ของเวอร์ชัน `Rev. <x.y>` ด้วยข้อความ mono จาง (เพิ่ม 2026-11-24; ไม่มีในเวอร์ชันที่เขียนก่อนมี revision), badge การเปลี่ยนแปลง (Created / Updated / Imported / `Restored from v<m>`), badge `Current` บนแถวที่เท่ากับ `doc_version` ของหน้า และบรรทัด actor แบบกะทัดรัด (เวลาสัมพัทธ์ · ชื่อ) Empty state: "No versions yet — versions are recorded from the next save."
- **แถวที่ขยาย** (โหลด `GET .../versions/:version_no` ตอนขยายครั้งแรก แคชต่อเวอร์ชัน): รายการ **Changed fields** ของ `field: old → new` สำหรับ field scalar ที่ต่างจาก record ที่ *บันทึกปัจจุบัน* (name, name.th, description, description.th, report_group, template_type, is_active, is_standard, builder_key, source_type, source_name, source_params, orientation, allow/deny BU และ — เฉพาะเมื่อ snapshot เก่ามี — calculation_methods, allow_run, allow_export) หรือ "Same metadata as current"; แล้ว `TabStrip` สำหรับ Dialog / Content / Export XML (จำนวนแสดงผลต่างของจำนวนบรรทัดเมื่อ XML นั้นเปลี่ยน) เหนือมุมมอง XML diff ของเวอร์ชันเทียบกับ record ปัจจุบัน
- **Download this version** — บันทึก snapshot นั้นเป็น backup JSON ของหนึ่ง template (§5.5) **Restore this version** — `<Can permission="report_template.update">`, ซ่อนบนเวอร์ชันปัจจุบันและเมื่อหน้าไม่มี `doc_version`; ถูก disable พร้อม tooltip "Save or cancel your edits first" ขณะหน้าอยู่ในโหมด edit มันเปิดการยืนยัน ("This creates v`<next>` from the content of v`<n>`. The default-form flag is not changed." บวก "The revision moves to Rev. `<next minor>`." เมื่อ template มี revision) และเรียก `POST .../versions/:version_no/restore` ด้วย `{ doc_version }` `doc_version` ที่เก่าแสดง toast ความขัดแย้งของเวอร์ชันที่ใช้ร่วมกันและโหลดใหม่; เมื่อสำเร็จ toast "Restored v`<n>`" re-fetch template และโหลดรายการใหม่

ทุกการบันทึกจากฟอร์ม ทุก restore และทุก import เพิ่มหนึ่งเวอร์ชัน และ `PUT` บางส่วนแต่ละครั้งจาก flow "set default" ของ Form Groups ก็เช่นกัน

### 5.4 Dialog Import

**เพิ่ม 2026-10** (`ReportTemplateImportDialog`) เปิดจากปุ่ม **Import** ใน header ของ list (`report_template.create`) เลือก backup `.json` (จำกัด 10 MB) ไฟล์ถูก parse ในเครื่อง (`parseBackup`): ต้องมี `format = "carmen.report-template-backup"`, `format_version` ไม่ใหม่กว่า 1 และอย่างน้อยหนึ่ง template; มิฉะนั้น toast ระบุปัญหา (not valid JSON / not a backup file / from a newer version / empty) จากนั้น dialog โหลดชื่อ template ที่มีอยู่ทั้งหมด (ทีละ 100) และแสดงตาราง preview — Name (EN พร้อม TH ด้านล่าง), Group, Type, Status, Action:

- **New** (ไม่พบชื่อ) — action Create
- **Name exists** (template ที่ยังไม่ถูกลบมีชื่อ EN เดียวกัน) — action Skip เป็นค่าเริ่มต้น; เมื่อมี `report_template.update` ผู้เขียนสลับแถวเป็น Overwrite หรือกด **Overwrite all** ได้ หากไม่มี `.update` แถวคง Skip
- **Invalid** — บรรทัดปัญหาสีแดง: ไม่มีชื่อ, ไม่มี report group, ไม่มี dialog/content XML, dialog หรือ content XML ไม่ well-formed, template type ไม่รู้จัก, ชื่อซ้ำในไฟล์เดียวกัน แถว Invalid ถูกข้าม

**Import N** รันแถวทีละแถว (เพื่อให้หมายเลขเวอร์ชันอ่านตามลำดับและไม่ชน unique index ของ default-form) แสดง `Importing done/total` Create ส่ง `POST` ด้วย `is_default: false` (form ที่ import ไม่เคยแย่ง default ของ group); Overwrite อ่านแถวปัจจุบันซ้ำและส่ง `PUT` พร้อม `is_default` และ `doc_version` ปัจจุบันของแถว payload ถูกสร้างจาก field backup ที่รู้จักเท่านั้น — `id`, `version`, `doc_version`, audit และ field การลบในไฟล์ถูกเพิกเฉย — `view_name` ถูกทิ้ง, `change_type: "import"` ถูกเพิ่ม (แถวเวอร์ชันใหม่จึงมีป้าย Imported), `name_i18n.en` ถูกบังคับให้เท่ากับ `name` และ `source_params` / `signature_config` ที่ micro-report seeder เก็บเป็น `{}` ถูก normalise เป็น `{ params: [] }` / `{ blocks: [] }` **Template format (เพิ่ม 2026-11, carmen-backstage `f1bf985d`):** Create ส่ง `template_format` ที่อนุมานจากไฟล์ (ค่าที่เก็บ หรือเดาจากเนื้อหาเมื่อ backup เก่าไม่มี) เพราะมิฉะนั้น backend จะใช้ค่าเริ่มต้นเป็น `fastreport` และปฏิเสธเนื้อหา designer Overwrite ไม่เคยส่ง `template_format` เพราะ backend ปฏิเสธการเปลี่ยนรูปแบบตอน update แถว **Name exists** ที่รูปแบบในไฟล์ต่างจาก template ที่มีอยู่แสดงคำเตือน "Format differs from the existing template (…); overwrite will fail because the format cannot change." dialog ปิดไม่ได้ขณะการตรวจหรือ import กำลังทำงาน; toast สุดท้ายอ่านว่า "Created … · overwritten … · skipped … · failed …" และ list refresh หากมีสิ่งใดสำเร็จ

### 5.5 ไฟล์ backup JSON

Backup ถูกเขียนโดย `buildBackup` (`utils/reportTemplateBackup.ts`): `{ format: "carmen.report-template-backup", format_version: 1, exported_at, source: { api_base_url, app_version }, templates: [...] }` แต่ละ template มี `id`, `version` (`doc_version` ของมัน) และ field เหล่านี้: `name`, `name_i18n`, `description`, `description_i18n`, `report_group`, `template_type`, `dialog`, `content`, `export_xml`, `builder_key`, `view_name`, `source_type`, `source_name`, `source_params`, `orientation`, `signature_config`, `is_standard`, `is_default`, `allow_run`, `allow_export`, `is_active`, `allow_business_unit`, `deny_business_unit`, `calculation_methods` (รายการเดียวกับ snapshot เวอร์ชันของ backend) ชื่อไฟล์: `report-template_<slug>_v<version>_<date>.json` สำหรับหนึ่ง template, `report-templates_<count>_<date>.json` สำหรับหลาย template ปุ่มของหน้า edit export record ที่ **บันทึกแล้ว** ไม่ใช่การแก้ไขในฟอร์มที่ยังไม่บันทึก

### 5.6 Dialog Duplicate

**เพิ่ม 2026-11** (`DuplicateTemplateDialog`, carmen-backstage `d79897a2`, `d76f8bc9`, `7fe433c0`) เปิดจาก row action **Duplicate** หรือปุ่ม **Duplicate** บนหน้า edit ทั้งคู่ gate ด้วย `report_template.create` Title "Duplicate template"; คำอธิบาย "The copy is created Inactive. Activate it when it is ready."

- field **Name (EN)** เริ่มเป็น `<source name> (Copy)` dialog โหลด template ต้นทางแบบเต็มก่อน เพราะ list ไม่มี XML
- หากต้นทางเป็น FastReport จะมี checkbox **Convert to Carmen Report Designer** (ติ๊กไว้เป็นค่าเริ่มต้น) เมื่อติ๊ก การกด **Duplicate** ครั้งแรกแปลงเนื้อหา FRX ในเบราว์เซอร์และแสดงสรุป ("Converted: N · Need fixing: N") พร้อมคำเตือนและหมายเหตุของการแปลง (band, element, markup ต้นฉบับ) จากนั้น **Create copy** บันทึก; **Back** กลับไปที่ฟอร์ม ไฟล์ที่แปลงไม่ได้แสดง "This FastReport file could not be converted: …" และไม่มีอะไรถูกสร้าง
- สำเนาถูกสร้างโดย `duplicatePayload` (`utils/reportTemplatePayload.ts`) จากรายการ field เดียวกับ backup: ชื่อใหม่ (และ `name_i18n.en`), `is_active = false`, `is_default = false` และ `is_standard = true` เฉพาะ form template (list template ที่ทำสำเนาเป็น Custom) สำเนาที่แปลงแล้วยังได้ `template_format = 'carmen_report_designer'` และเนื้อหาที่แปลง แถวต้นทางไม่เปลี่ยน
- ชื่อที่ใช้อยู่แล้วแสดง "A template with this name already exists" บน field (`REPORT_TEMPLATE_NAME_ALREADY_EXISTS`) เมื่อสำเร็จ toast อ่านว่า "Copied as `<name>`" และหน้าเปิดหน้า edit ของ template ใหม่

### 5.7 Dialog Convert to Carmen Report

**เพิ่ม 2026-11** (`BulkConvertDialog`, `utils/reportTemplateBulkConvert.ts`, carmen-backstage `3a9ac090`…`b0b80252`) เปิดจากปุ่ม **Convert all to Carmen Report** ใน header หรือ row action **Convert to Carmen Report** ทั้งคู่ gate ด้วย `report_template.create`

1. **Listing** (เฉพาะปุ่ม header): `listFastReportTemplates` แบ่งหน้า endpoint ของ list ด้วย `where: { template_format: 'fastreport' }` โดยเพิกเฉยการค้นหาและ filter ของหน้าเอง หากไม่เหลือ: "There are no FastReport templates left to convert."
2. **ยืนยัน:** "N FastReport templates will each get an Inactive “`<name>` v2” Carmen Report Designer copy. The originals are not changed. Templates that already have a v2 are skipped."
3. **กำลังรัน:** ทีละสี่ template; dialog ปิดไม่ได้ แต่ละตัวถูก fetch แปลงด้วยตัวแปลงเดียวกับ Duplicate และสร้างผ่าน `convertedDuplicatePayload` ภายใต้ชื่อ `<name> v2`
4. **สรุป:** "Created N (N need fixing) · Skipped N · Name taken N · Not convertible N · Errors N", ตารางต่อสำเนา (Result, Warnings, Detail) และ **Download issues CSV** (`fastreport-v2-conversion-<date>.csv`, หนึ่งแถวต่อประเด็น)

| ผลลัพธ์ | เมื่อใด |
|---|---|
| Created | สำเนาถูกบันทึก (คำเตือนอาจยังต้องแก้ใน designer) |
| Skipped | `<name> v2` มีอยู่แล้ว **และ** template นั้นเป็นสำเนา Carmen Report Designer (v2 จากการรันก่อนหน้า) |
| Name taken | `<name> v2` ถูกใช้โดย template ที่ไม่ใช่สำเนาที่แปลง หรือสองต้นทางในการรันเดียวกัน map ไปชื่อ v2 เดียวกัน (ไม่สนตัวพิมพ์) "Rename one and run again" |
| Not convertible | เนื้อหา FastReport แปลงไม่ได้ (`FrxConvertError`) |
| Error | ความล้มเหลวอื่นใด |

การย้ายผู้ใช้จากต้นฉบับไปสำเนา v2 เป็นขั้นตอนมือที่ทำทีละ template; การรันไม่เคยเปลี่ยนหรือปิดใช้งานต้นฉบับ

ตั้งแต่ 2026-12-03 ตัวแปลงใส่ QR ของเอกสารและตราแก้ไขลงในสำเนาแต่ละตัวด้วย และเก็บคำเตือนไว้ให้แผง Check ของ designer ([Report Designer](/th/backstage/report-templates/report-designer) §6.2, §7.1–7.2) ตั้งแต่ 2026-12-04 ตัวแปลงยังแปลง `ShiftMode` และ `GrowToBottom`, เก็บ data header ไว้กับแถวแรก (`KeepWithData`), บวกฟิลด์ตัวเลขด้วย `+` แทนการต่อข้อความ, ถือคอลัมน์จำนวนเต็มเป็นจำนวนเต็ม, เชื่อผลรวมศูนย์ `Sum_` / `Group_` ที่ print service เขียนทับ และบันทึกคำแปลที่ผลต่างจาก C# ไม่ได้ (number mask บนฟิลด์ตัวเลข, `ToLower` / `ToUpper` / `Trim` บนข้อความ) เป็นบันทึก **info** แทนบันทึกที่ต้องตรวจ **Download issues CSV** และแผง Check จึงมีแถว "Check it" น้อยลงสำหรับ FRX เดิม (carmen-backstage `e8a37418`, `e05dee86`, `028ce734`, `d982265e`, `4b7c1af8`, `42d199b3`, `4d8ff9a4`; [Report Designer](/th/backstage/report-templates/report-designer) §7.2) สำเนาที่ทำก่อนหน้านั้นไม่มีทั้งสองอย่าง ต้องแปลงใหม่หรือใส่เอง

## 6. UI state ที่คงไว้

หน้า list เขียน 9 key ลง `localStorage` หน้า edit เขียน 1 key (รหัส BU ของ probe แบบ Browse-in-BU)

| Key | ชนิดที่เก็บ | สิ่งที่คงไว้ |
|---|---|---|
| `search_report_templates` | string | คำค้นแบบ debounce ปัจจุบัน |
| `page_report_templates` | number (string) | หมายเลขหน้าปัจจุบัน; รีเซ็ตเป็น `1` เมื่อค้นหาหรือ filter เปลี่ยน |
| `perpage_report_templates` | number (string) | จำนวนแถวต่อหน้า; อ่านกลับผ่าน `readStoredPerpage` (จำนวนเต็ม 1 ถึง 100 มิฉะนั้น 10) |
| `sort_report_templates_v2` | string | คอลัมน์/ทิศทางการเรียงปัจจุบัน (ค่าเริ่มต้น `name:asc`) **เปลี่ยนชื่อจาก `sort_report_templates` เมื่อ 2026-07-23** — คอมเมนต์ในโค้ดอธิบายว่านี่ตั้งใจรีเซ็ตผู้ใช้ที่เคยคงค่าเริ่มต้นเดิม `created_at:desc` เพราะค่าเริ่มต้นใหม่คือ `name:asc` |
| `filters_report_templates` | JSON array | ค่า filter Status ที่ active (เช่น `["true"]`, `["false"]`, `[]`) |
| `filters_report_templates_source_type` | JSON array | ค่า filter Source Type ที่ active (เช่น `["view","function"]`, `[]`) |
| `filters_report_templates_template_type` | JSON array | ค่า filter Template Type ที่ active (เช่น `["form"]`, `["form","list"]`, `[]`) |
| `filters_report_templates_calculation_method` | JSON array | **เพิ่ม 2026-10** ค่า filter Calculation Method ที่ active (`fifo`, `average`, `average_per_location`, `restricted`); ค่าที่ไม่รู้จักถูกทิ้งตอนอ่าน |
| `filters_report_templates_template_format` | JSON array | **เพิ่ม 2026-11** ค่า filter Template format ที่ active (`fastreport`, `carmen_report_designer`); ค่าที่ไม่รู้จักถูกทิ้งตอนอ่าน |
| `report_template_probe_bu` | string | รหัส BU ที่ใช้ล่าสุดสำหรับตัวเลือก BU ข้อมูลตัวอย่างในหน้า edit |

หมายเหตุ: `filters_report_templates` เก็บบูลีน `is_active` เป็น **ค่าสตริง** `"true"` / `"false"` (ไม่ใช่บูลีน JSON ดั้งเดิม) เพราะมาจากค่าของการคลิกปุ่ม ผู้ที่ query key นี้โดยตรงควร parse สตริง ไม่ใช่บูลีน

ไม่มี filter Standard/Custom จึงไม่มี key `filters_report_templates_standard` หน้า `ReportTemplateEdit` ไม่คงสถานะใดนอกจาก `report_template_probe_bu`

## 7. Screenshots

จับภาพไว้ใต้ `assets/screenshots/backstage/report-templates/` (`ui-screens.png` สำหรับ list, `ui-screens-form.png` สำหรับฟอร์ม edit ฝังไว้ด้านบนของหน้านี้); จับภาพใหม่เมื่อ 2026-12-02 กับ carmen-backstage d0ee59d1

## 8. References

- `../carmen-backstage/SITEMAP.md` — ตาราง route สำหรับสาม route ของ report-template; หมายเหตุว่ายังแสดงรายการ `allowedRoles` แบบเก่า — `src/App.tsx` เป็นแหล่งอ้างอิงที่เชื่อถือได้สำหรับ key `requiredPermission`
- `../carmen-backstage/src/pages/ReportTemplateManagement.tsx` — หน้า list: filter (Status + Source Type + Template Type + Calculation Method + Template format), header action (Import, Convert all to Carmen Report, Backup all, Export, Add Template), การเลือกแถวและ action (Edit / Duplicate / Convert to Carmen Report / View History / Download backup / Delete หลัง gate `<Can>`), คอลัมน์ DataTable แบบ `auditColumns()`, `localStorage` 9 key
- `../carmen-backstage/src/pages/ReportTemplateEdit.tsx` — หน้า create/view/edit: layout 2 pane (การ์ดซ้ายเดียวที่มี section Template Info / Business Unit Scope / Data Source), lineage strip, header action (View History, XML versions, Download backup, Edit), การ gate not-found, `doc_version`, pane ขวา `TabStrip` 4 แท็บ, แถบ action แบบ sticky, `useUnsavedChanges`
- `../carmen-backstage/src/pages/reportTemplates/{ReportTemplateVersionsSheet,ReportTemplateImportDialog,SourceLineage,calculationMethods,useReportTemplateVersions,DuplicateTemplateDialog,BulkConvertDialog,BuScopeField,buScope,ReportGroupCombobox,useReportGroups,RevisionBumpToggle}.ts(x)`; `../carmen-backstage/src/utils/{reportTemplateBackup,reportTemplatePayload,reportTemplateBulkConvert,reportRevision,exportXml,dialogXml}.ts`; `../carmen-backstage/src/components/{BusinessUnitCodePicker,BusinessUnitMultiSelect}.tsx`; `../carmen-backstage/src/components/DialogPreview.tsx` และ `src/components/dialogPreview/{DialogLayoutEditor,PropertyPanel,SortableCell,CellView,CellToolbar,panelInputs,warningText}.ts(x)`
- `../carmen-backstage/src/pages/ReportFormGroupManagement.tsx` / `../carmen-backstage/src/constants/reportGroups.ts` — หน้าจอ Form Groups และรายการ `report_group` ที่คงที่ของมัน (ดู [report-templates landing](/th/backstage/report-templates) §1)
- `../carmen-backstage/src/services/reportTemplateService.ts` — พื้นผิว API: `GET /api-system/report-templates`, `GET .../:id`, `POST`, `PUT .../:id`, `DELETE .../:id`, `GET .../db-objects?bu_code=<buCode>` (`listDbObjects`), `GET .../:id/versions`, `GET .../:id/versions/:version_no`, `POST .../:id/versions/:version_no/restore`
- Cross-links: [report-templates](/th/backstage/report-templates) (landing ของโมดูล), [business-units](/th/backstage/business-units) (บริบท chip ของ BU), [Data Model](/th/backstage/report-templates/data-model) (ชนิดการเก็บของ `allow_business_unit`, `deny_business_unit`, `source_params`; field `template_type`/`is_default`; ตารางเวอร์ชัน), [Permissions](/th/backstage/report-templates/permissions), [XML Spec](/th/backstage/report-templates/xml-spec) (Dialog XML §2, Content XML §3, Export XML §4), print-template-mapping — ถอดออกจากผลิตภัณฑ์ 2026-07-24 (carmen-backstage commit `de11377`) โมดูลที่หน้าจอ Form Groups มาแทนที่รายการแบบการ์ดจัดกลุ่มของมัน
