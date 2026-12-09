---
title: Carmen Blue
description: Carmen Blue ERP — module reference for developers and testers.
published: true
date: '2026-12-09T12:00:00.000Z'
tags: book/inventory, home
editor: markdown
dateCreated: 2026-05-19T00:00:00.000Z
---

# Carmen Blue

Reference manual for developers and QA engineers working on the Carmen Blue ERP — a hospitality supply chain product.

## 1. Overview

| Module | What it covers |
|---|---|
| [Dashboard](/en/inventory/dashboard) | Summary views and KPIs |
| [Test Accounts](/en/inventory/test-accounts) | Which E2E test account to log in as for each persona page; TEST business units |

## 2. Procurement

| Module | What it covers |
|---|---|
| [Purchase Request](/en/inventory/purchase-request) | PR approval flow |
| [Purchase Order](/en/inventory/purchase-order) | PO lifecycle |
| [Good Receive Note](/en/inventory/good-receive-note) | GRN flow, receiving, edge cases |
| [Credit Note](/en/inventory/purchase-order/credit-note) | Vendor credit against a prior GRN — return-to-stock or cost revaluation (AP posting unconfirmed) |
| [Vendor Pricelist](/en/inventory/vendor-pricelist) | Vendor catalog and pricing |

## 3. Inventory Operations

| Module | What it covers |
|---|---|
| [Inventory](/en/inventory/inventory) | Stock movements, valuation |
| [Inventory Adjustment](/en/inventory/inventory-adjustment) | Manual adjustments and reasons |
| [Physical Count](/en/inventory/physical-count) | Count cycles and reconciliation |
| [Spot Check](/en/inventory/spot-check) | Random count workflows |
| [Store Requisition](/en/inventory/store-requisition) | Inter-store transfers |

## 4. Product & Recipe

| Module | What it covers |
|---|---|
| [Product](/en/inventory/product) | Product catalog and attributes |
| [Master Data](/en/inventory/master-data) | Reference data and lookups |
| [Recipe](/en/inventory/recipe) | Recipe and BOM |

## 5. Costing & Reporting

| Module | What it covers |
|---|---|
| [Costing](/en/inventory/costing) | Calculation methods, FIFO, weighted average |
| [Reporting & Audit](/en/inventory/reporting-audit) | Reports and audit trail |
| [General Ledger](/en/inventory/general-ledger) | GL subsystem (backend only, no UI) — documented only where it touches inventory; no inventory→GL posting exists yet |
| [Fixed Asset](/en/inventory/fixed-asset) | Asset Category, Asset Register, monthly Depreciation Run — accounting beside inventory; posts JVs through the GL; Asset Disposal not built |

## 6. Administration

| Module | What it covers |
|---|---|
| [Access Control](/en/inventory/access-control) | Roles, permissions, gates |
| [System Config](/en/inventory/system-config) | Tenant-level settings |
| [Templates](/en/inventory/templates) | Document templates |

## 7. How to use this book

- Start with the module home page for an overview
- Drill into sub-pages for data models, UI flows, and edge cases
- See the [global wiki landing](/en/home) for the Backstage book
