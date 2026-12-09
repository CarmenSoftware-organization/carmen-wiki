---
title: Carmen BLUE
description: Carmen BLUE — one application covering procurement, inventory, costing, accounting and fixed assets; module reference for developers and testers.
published: true
date: 2026-12-09T13:00:00.000Z
tags: book/blue, home
editor: markdown
dateCreated: 2026-05-19T00:00:00.000Z
---

# Carmen BLUE

Reference manual for developers and QA engineers working on **Carmen BLUE** — a single hospitality ERP application (one frontend, one backend) that covers procurement, inventory and costing, recipes, general ledger / AP / AR and fixed assets. The modules below are areas of that one application, not separate products. Cluster, business-unit and licence administration lives in the separate [Carmen BLUE Backstage](/en/backstage) book.

## 1. Overview

| Module | What it covers |
|---|---|
| [Dashboard](/en/blue/dashboard) | Summary views and KPIs |
| [Test Accounts](/en/blue/test-accounts) | Which E2E test account to log in as for each persona page; TEST business units |

## 2. Procurement

| Module | What it covers |
|---|---|
| [Purchase Request](/en/blue/purchase-request) | PR approval flow |
| [Purchase Order](/en/blue/purchase-order) | PO lifecycle |
| [Good Receive Note](/en/blue/good-receive-note) | GRN flow, receiving, edge cases |
| [Credit Note](/en/blue/purchase-order/credit-note) | Vendor credit against a prior GRN — return-to-stock or cost revaluation (AP posting unconfirmed) |
| [Vendor Pricelist](/en/blue/vendor-pricelist) | Vendor catalog and pricing |

## 3. Inventory Operations

| Module | What it covers |
|---|---|
| [Inventory](/en/blue/inventory) | Stock movements, valuation |
| [Inventory Adjustment](/en/blue/inventory-adjustment) | Manual adjustments and reasons |
| [Physical Count](/en/blue/physical-count) | Count cycles and reconciliation |
| [Spot Check](/en/blue/spot-check) | Random count workflows |
| [Store Requisition](/en/blue/store-requisition) | Inter-store transfers |

## 4. Product & Recipe

| Module | What it covers |
|---|---|
| [Product](/en/blue/product) | Product catalog and attributes |
| [Master Data](/en/blue/master-data) | Reference data and lookups |
| [Recipe](/en/blue/recipe) | Recipe and BOM |

## 5. Costing & Reporting

| Module | What it covers |
|---|---|
| [Costing](/en/blue/costing) | Calculation methods, FIFO, weighted average |
| [Reporting & Audit](/en/blue/reporting-audit) | Reports and audit trail |
| [General Ledger](/en/blue/general-ledger) | GL subsystem (backend only, no UI) — documented only where it touches inventory; no inventory→GL posting exists yet |
| [Fixed Asset](/en/blue/fixed-asset) | Asset Category, Asset Register, monthly Depreciation Run — accounting beside inventory; posts JVs through the GL; Asset Disposal not built |

## 6. Administration

| Module | What it covers |
|---|---|
| [Access Control](/en/blue/access-control) | Roles, permissions, gates |
| [System Config](/en/blue/system-config) | Tenant-level settings |
| [Templates](/en/blue/templates) | Document templates |

## 7. How to use this book

- Start with the module home page for an overview
- Drill into sub-pages for data models, UI flows, and edge cases
- See the [global wiki landing](/en/home) for the Backstage book
