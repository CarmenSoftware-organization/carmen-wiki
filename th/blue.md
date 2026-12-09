---
title: Carmen BLUE
description: Carmen BLUE — แอปเดียวครอบคลุมการจัดซื้อ คลังสินค้า ต้นทุน บัญชี และสินทรัพย์ถาวร; เอกสารอ้างอิงโมดูลสำหรับนักพัฒนาและทีมทดสอบ
published: true
date: 2026-12-09T13:00:00.000Z
tags: book/blue, home
editor: markdown
dateCreated: 2026-05-19T00:00:00.000Z
---

# Carmen BLUE

คู่มืออ้างอิงสำหรับนักพัฒนาและ QA ที่ทำงานกับ **Carmen BLUE** — แอปพลิเคชัน ERP สำหรับโรงแรมตัวเดียว (frontend เดียว backend เดียว) ที่ครอบคลุมการจัดซื้อ, คลังสินค้าและต้นทุน, สูตรอาหาร, บัญชีแยกประเภท / AP / AR และสินทรัพย์ถาวร โมดูลด้านล่างเป็นส่วนหนึ่งของแอปเดียวกัน ไม่ใช่ผลิตภัณฑ์แยก ส่วนการดูแล cluster, business unit และ licence อยู่ใน [Carmen BLUE Backstage](/th/backstage) book

## 1. ภาพรวม

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Dashboard](/th/blue/dashboard) | สรุปและ KPI |
| [บัญชีทดสอบ](/th/blue/test-accounts) | บัญชีทดสอบ E2E ที่ต้องใช้ login ในแต่ละหน้า persona และ TEST business unit |

## 2. การจัดซื้อ

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Purchase Request](/th/blue/purchase-request) | กระบวนการอนุมัติ PR |
| [Purchase Order](/th/blue/purchase-order) | วงจรชีวิตของ PO |
| [Good Receive Note](/th/blue/good-receive-note) | กระบวนการรับสินค้า |
| [Credit Note](/th/blue/purchase-order/credit-note) | ใบลดหนี้จากผู้ขายต่อ GRN ที่รับมาแล้ว — คืนของเข้าสต็อกหรือปรับมูลค่าต้นทุน (ยังไม่ยืนยันการลงบัญชี AP) |
| [Vendor Pricelist](/th/blue/vendor-pricelist) | แค็ตตาล็อกและราคาผู้ขาย |

## 3. การดำเนินงานคลัง

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Inventory](/th/blue/inventory) | การเคลื่อนไหวสต็อก การประเมินมูลค่า |
| [Inventory Adjustment](/th/blue/inventory-adjustment) | การปรับสต็อกและเหตุผล |
| [Physical Count](/th/blue/physical-count) | รอบนับสต็อกและการกระทบยอด |
| [Spot Check](/th/blue/spot-check) | การสุ่มนับ |
| [Store Requisition](/th/blue/store-requisition) | โอนสินค้าระหว่างคลัง |

## 4. สินค้าและสูตร

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Product](/th/blue/product) | แค็ตตาล็อกสินค้าและคุณสมบัติ |
| [Master Data](/th/blue/master-data) | ข้อมูลอ้างอิงและ lookups |
| [Recipe](/th/blue/recipe) | สูตรและ BOM |

## 5. ต้นทุนและรายงาน

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Costing](/th/blue/costing) | วิธีคิดต้นทุน FIFO Weighted Average |
| [Reporting & Audit](/th/blue/reporting-audit) | รายงานและ audit trail |
| [General Ledger](/th/blue/general-ledger) | ระบบย่อย GL (backend เท่านั้น ไม่มี UI) — เอกสารเฉพาะส่วนที่แตะ inventory; ยังไม่มีการ post จาก inventory→GL |
| [Fixed Asset](/th/blue/fixed-asset) | Asset Category, Asset Register, Depreciation Run รายเดือน — งานบัญชีที่อยู่ข้างงานคลัง โพสต์ JV ผ่าน GL; ยังไม่มี Asset Disposal |

## 6. การดูแลระบบ

| โมดูล | ครอบคลุมเรื่อง |
|---|---|
| [Access Control](/th/blue/access-control) | บทบาท สิทธิ์ การควบคุมการเข้าถึง |
| [System Config](/th/blue/system-config) | การตั้งค่าระดับ tenant |
| [Templates](/th/blue/templates) | เทมเพลตเอกสาร |

## 7. การใช้งาน book นี้

- เริ่มจากหน้า home ของแต่ละโมดูลเพื่อภาพรวม
- เจาะลึก sub-pages สำหรับ data model, UI flow, edge cases
- ดู [global wiki landing](/th/home) สำหรับ Backstage book
