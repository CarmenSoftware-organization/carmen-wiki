---
title: Carmen Blue
description: Carmen Blue ERP — เอกสารอ้างอิงโมดูลสำหรับนักพัฒนาและทีมทดสอบ
published: true
date: '2026-12-09T12:00:00.000Z'
tags: book/inventory, home
editor: markdown
dateCreated: 2026-05-19T00:00:00.000Z
---

# Carmen Blue

คู่มืออ้างอิงสำหรับนักพัฒนาและ QA ที่ทำงานกับ Carmen Blue ERP — ระบบ supply chain สำหรับโรงแรม

## 1. ภาพรวม

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Dashboard](/th/inventory/dashboard) | สรุปและ KPI |
| [บัญชีทดสอบ](/th/inventory/test-accounts) | บัญชีทดสอบ E2E ที่ต้องใช้ login ในแต่ละหน้า persona และ TEST business unit |

## 2. การจัดซื้อ

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Purchase Request](/th/inventory/purchase-request) | กระบวนการอนุมัติ PR |
| [Purchase Order](/th/inventory/purchase-order) | วงจรชีวิตของ PO |
| [Good Receive Note](/th/inventory/good-receive-note) | กระบวนการรับสินค้า |
| [Credit Note](/th/inventory/purchase-order/credit-note) | ใบลดหนี้จากผู้ขายต่อ GRN ที่รับมาแล้ว — คืนของเข้าสต็อกหรือปรับมูลค่าต้นทุน (ยังไม่ยืนยันการลงบัญชี AP) |
| [Vendor Pricelist](/th/inventory/vendor-pricelist) | แค็ตตาล็อกและราคาผู้ขาย |

## 3. การดำเนินงานคลัง

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Inventory](/th/inventory/inventory) | การเคลื่อนไหวสต็อก การประเมินมูลค่า |
| [Inventory Adjustment](/th/inventory/inventory-adjustment) | การปรับสต็อกและเหตุผล |
| [Physical Count](/th/inventory/physical-count) | รอบนับสต็อกและการกระทบยอด |
| [Spot Check](/th/inventory/spot-check) | การสุ่มนับ |
| [Store Requisition](/th/inventory/store-requisition) | โอนสินค้าระหว่างคลัง |

## 4. สินค้าและสูตร

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Product](/th/inventory/product) | แค็ตตาล็อกสินค้าและคุณสมบัติ |
| [Master Data](/th/inventory/master-data) | ข้อมูลอ้างอิงและ lookups |
| [Recipe](/th/inventory/recipe) | สูตรและ BOM |

## 5. ต้นทุนและรายงาน

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Costing](/th/inventory/costing) | วิธีคิดต้นทุน FIFO Weighted Average |
| [Reporting & Audit](/th/inventory/reporting-audit) | รายงานและ audit trail |
| [General Ledger](/th/inventory/general-ledger) | ระบบย่อย GL (backend เท่านั้น ไม่มี UI) — เอกสารเฉพาะส่วนที่แตะ inventory; ยังไม่มีการ post จาก inventory→GL |
| [Fixed Asset](/th/inventory/fixed-asset) | Asset Category, Asset Register, Depreciation Run รายเดือน — งานบัญชีที่อยู่ข้างงานคลัง โพสต์ JV ผ่าน GL; ยังไม่มี Asset Disposal |

## 6. การดูแลระบบ

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Access Control](/th/inventory/access-control) | บทบาท สิทธิ์ การควบคุมการเข้าถึง |
| [System Config](/th/inventory/system-config) | การตั้งค่าระดับ tenant |
| [Templates](/th/inventory/templates) | เทมเพลตเอกสาร |

## 7. การใช้งาน book นี้

- เริ่มจากหน้า home ของแต่ละโมดูลเพื่อภาพรวม
- เจาะลึก sub-pages สำหรับ data model, UI flow, edge cases
- ดู [global wiki landing](/th/home) สำหรับ Backstage book
