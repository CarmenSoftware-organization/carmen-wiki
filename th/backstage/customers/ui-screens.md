---
title: Customers — หน้าจอ UI (UI Screens)
description: หน้ารายการ Customers (แถบสรุป ค้นหา CSV เมนูของแถว) และหน้าแก้ไขลูกค้า (ฟอร์ม การ์ดผูก/เลิกผูก Business units การ์ด Licenses แบบอ่านอย่างเดียว) พร้อมคีย์ localStorage ที่หน้ารายการเขียน
published: true
date: 2026-12-02T12:03:41.000Z
tags: book/backstage, customers, ui-screens
editor: markdown
dateCreated: 2026-12-02T12:03:41.000Z
---

# Customers — UI Screens

> **At a Glance**
> **หน้าจอ:** `CustomerManagement` (`/customers`) · `CustomerEdit` (`/customers/new`, `/customers/:id/edit`) &nbsp;·&nbsp; **โครงหน้าแก้ไข:** การ์ดฟอร์ม + การ์ด Business units + การ์ด Licenses &nbsp;·&nbsp; **Dialog:** Delete customer · Unlink business unit &nbsp;·&nbsp; **สิทธิ์:** `customer.read` ดู, `customer.manage` เขียน &nbsp;·&nbsp; **สถานะที่จำไว้:** 5 คีย์ของหน้ารายการ

## 1. ภาพรวม

สองหน้าจอตามแบบมาตรฐานของ Backstage: รายการฝั่ง server และหน้าแก้ไขหน้าเดียวที่ใช้ทั้งสร้างและดู/แก้ไข หน้าแก้ไขของลูกค้าที่มีอยู่แล้วเปิดแบบอ่านอย่างเดียว กด **Edit** เพื่อเข้าโหมดแก้ไข มีการกันการออกจากหน้าเมื่อยังไม่บันทึก (`useUnsavedChanges`) `Ctrl/⌘+S` บันทึก และ `Esc` ยกเลิกโหมดแก้ไข การบันทึกและการผูกต้องมี `customer.manage` และ shortcut บันทึกก็ถูกปฏิเสธถ้าไม่มีสิทธิ์นี้

## 2. `CustomerManagement` — รายการ (`/customers`)

### 2.1 โครงหน้า

หัวหน้า "Customers" / "Accounting AR customers and the business units linked to them" ตามด้วยแถบสรุป และการ์ดที่มีช่องค้นหากับตาราง

### 2.2 แถบสรุป

สามช่องที่กดได้ มาจาก object `summary` ใน response นับจากทั้งทะเบียน (ไม่ตามตัวกรองปัจจุบัน): **All**, **Active**, **Inactive** การกดช่องจะกรองรายการตาม `status` (ส่งเป็น `advance.where.status`) ถ้า server สร้างค่าสรุปไม่ได้ แถบจะไม่แสดงแต่ตารางยังใช้งานได้

### 2.3 ปุ่มบนหัวหน้า

| ปุ่ม | Gate | พฤติกรรม |
|---|---|---|
| **Export CSV** | ไม่มี | ส่งออกแถวของ**หน้าที่โหลดอยู่**: AR number, Company, Tax no., Status, Business units, Note และคอลัมน์ audit สี่คอลัมน์ ชื่อไฟล์ `customers-YYYY-MM-DD.csv` |
| **Add Customer** | `customer.manage` | เปิด `/customers/new` |

การค้นหา ("Search by AR number, company or tax no...") หน่วง 400 ms และกลับไปหน้า 1 ฟิลด์ค้นหาเริ่มต้นของ server คือ `ar_number`, `company_name`, `tax_no`

### 2.4 คอลัมน์และ action ของแถว

| คอลัมน์ | หมายเหตุ |
|---|---|
| AR number | ลิงก์ตัวอักษร monospace ไป `/customers/:id/edit` |
| Company | ตัดท้ายพร้อม tooltip ชื่อเต็ม `-` เมื่อว่าง |
| Tax no. | monospace `-` เมื่อว่าง |
| Status | badge Active (success) / Inactive (secondary) |
| Business units | จำนวน BU ที่ผูกอยู่และยังไม่ถูกลบ (`bu_count`) เรียงไม่ได้ |
| Created, Updated | คอลัมน์ audit ที่ใช้ร่วมกัน |
| ⋯ | Edit, Delete — ทั้งเมนูอยู่ใน `<Can permission="customer.manage">` |

**Delete** เปิด dialog ยืนยัน: "Delete this customer? A customer that is still linked to business units cannot be deleted — unlink them first." ถ้าได้ `409 BACKSTAGE_CUSTOMER_IN_USE` จะแสดง "This customer is still linked to N business unit(s); unlink them first." โดยใช้ `bu_count` ของแถว

## 3. `CustomerEdit` — โหมดสร้าง (`/customers/new`)

หัวเรื่อง "New Customer" ฟิลด์:

| ฟิลด์ | กฎ |
|---|---|
| AR number | บังคับ ไม่เกิน 30 ตัว บันทึกเป็นตัวพิมพ์ใหญ่ ("Saved in upper case. Must be unique.") กรอกไว้ให้จาก `?ar_number=` เมื่อเปิดจากลิงก์ **Create customer** ของ License Intakes |
| Company name | ไม่บังคับ ไม่เกิน 255 |
| Tax no. | ไม่บังคับ ไม่เกิน 30 |
| Status | สวิตช์ ค่าเริ่มต้น Active |
| Billing address | หกบรรทัด ไม่บังคับ: Address line 1, Address line 2, City, Province, Postal code, Country (เก็บเป็น JSON object เดียว) |
| Note | ไม่บังคับ |

**Create Customer** ส่ง POST แล้วแทน URL ด้วย `/customers/:id/edit` ก่อนหน้านั้นการ์ด Business units จะแสดง "Save the customer first, then link business units."

## 4. `CustomerEdit` — โหมดดู/แก้ไข (`/customers/:id/edit`)

### 4.1 การ์ดฟอร์ม

ฟิลด์ชุดเดียวกัน อ่านอย่างเดียวจนกว่าจะกด **Edit** (แสดงเฉพาะ `customer.manage`) การบันทึกส่งฟิลด์ที่เปลี่ยนพร้อม `doc_version` ถ้า `doc_version` เก่าจะแสดง toast version conflict ที่ใช้ร่วมกัน ถ้า AR ซ้ำจะแสดง error ในช่อง AR ลูกค้าที่ไม่มีหรือถูกลบแล้วแสดง "Customer not found" พร้อม **Back to customers**

### 4.2 การ์ด Business units

"Business units billed to this customer. A business unit belongs to at most one customer." แสดง BU ที่ผูกอยู่และยังไม่ถูกลบ (code, ชื่อ, cluster, สถานะ active) เรียงตาม code แต่ละแถวมี **Unlink** (`customer.manage`) การเลิกผูกถาม "Unlink "<name>" from this customer? The business unit itself is not changed."

**Link a business unit** คือ `BusinessUnitPicker` (ค้นหาฝั่ง server โหลดทีละ 20) ตัวเลือกที่ผูกที่นี่แล้วถูกปิดพร้อมข้อความ "already linked" ตัวเลือกที่ผูกกับลูกค้ารายอื่นถูกปิดพร้อม "linked to <AR>" ถ้าไม่มี `customer.manage` จะไม่แสดง picker จึงไม่มีการค้นหา BU ถูกส่งออกไป

### 4.3 การ์ด Licenses

อ่านอย่างเดียว: "Seats, subscriptions and interface licences of the linked business units." สำหรับ BU ที่ผูกแต่ละแห่ง การ์ดเรียก endpoint ไลเซนส์ของ BU ที่มีอยู่แล้ว (ไม่มี endpoint ระดับลูกค้า): seat แสดงเป็น "N active seats from M licence(s)" subscription แสดงเลขที่ลิงก์ไป `/licenses/subscriptions/:id/edit` และ interface licence มีเครื่องหมาย "in force" badge มาจาก `state` และ `in_force` ของ backend ยกเว้น seat ซึ่งไม่มีสถานะจาก server การ์ดจะไม่ถูกแสดงเลยถ้าไม่มี `subscription.read` เพราะการเรียก endpoint เหล่านั้นโดยไม่มีสิทธิ์จะได้ 401 และทำให้ผู้ใช้ถูก sign out

## 5. Dialog

| Dialog | ตัวเปิด | Endpoint |
|---|---|---|
| Delete Customer | เมนูของแถวในรายการ | `DELETE api-system/backstage/customers/:id` |
| Unlink Business Unit | การ์ด Business units | `DELETE api-system/backstage/customers/:id/business-units/:buId` |
| (ไม่มี dialog) Link | picker + **Link** | `PUT api-system/backstage/customers/:id/business-units/:buId` |

## 6. สถานะ UI ที่จำไว้

| คีย์ | ชนิดที่เก็บ | เก็บอะไร |
|---|---|---|
| `search_customers` | string | ข้อความค้นหา |
| `status_customers` | `all` / `active` / `inactive` | ตัวกรองจากแถบสรุป |
| `page_customers` | number | หน้าปัจจุบัน |
| `perpage_customer` | number | จำนวนแถวต่อหน้า (สังเกต: `customer` เป็นเอกพจน์) |
| `sort_customers` | `field:dir` | การเรียง ค่าเริ่มต้นฝั่ง client คือ `created_at:desc` |

หน้าแก้ไขไม่จำค่าใด ๆ

## 7. ภาพหน้าจอ

ถ่ายใหม่ในรอบถ่ายภาพหน้าจอของ Backstage

## 8. แหล่งข้อมูลอ้างอิง

- `../carmen-backstage/src/pages/CustomerManagement.tsx`, `src/pages/CustomerEdit.tsx`
- `../carmen-backstage/src/pages/customerEdit/CustomerBusinessUnitsCard.tsx`, `CustomerLicensesCard.tsx`, `customerErrors.ts`
- `../carmen-backstage/src/components/BusinessUnitPicker.tsx`, `src/services/customerService.ts`
- `../carmen-backstage/src/i18n/en.ts` — `pages.customers.*`
- [Customers](/th/backstage/customers) (หน้าหลักของโมดูล), [Data Model](/th/backstage/customers/data-model)
