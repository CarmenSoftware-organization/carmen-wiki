---
title: Business Units — Tenant Migrations
description: The fleet-wide /tenant-migrations screen now has its own top-level module — this page covers only what remains specific to Business Units, the embedded per-BU TenantMigrationCard on the edit page's Technical tab.
published: true
date: 2026-10-29T03:30:00.000Z
tags: book/backstage, business-units, tenant-migrations
editor: markdown
dateCreated: 2026-07-29T09:46:00.000Z
---

# Business Units — Tenant Migrations

> **Moved:** the fleet-wide `/tenant-migrations` screen (`TenantMigrationManagement`, its own route, nav entry, and `tenant_migrations` feature key) is documented in full at **[Tenant Migrations](/en/backstage/tenant-migrations)** and its [Data Model](/en/backstage/tenant-migrations/data-model) sub-page. This page now covers only the one piece of that screen that is genuinely Business-Units-specific: the embedded per-BU `TenantMigrationCard`.

![Business Units — Tenant Migrations screen](/screenshots/backstage/business-units/tenant-migrations.png)

## 1. The per-BU card

The Business Units edit page's Technical tab embeds `TenantMigrationCard` (existing BUs only), a scaled-down version of the fleet screen scoped to the one BU currently open: it checks that BU's own tenant-database migration status, applies pending migrations via the same streamed-progress mechanism behind the same confirm dialog, and — since `../carmen-backstage` PR #297 (2026-09-16) — can **resolve** a stuck migration through the same `TenantMigrationResolveDialog` the fleet table uses. A failed status check is now kept on the card (`role="alert"`, raw message) instead of being swallowed into a four-second toast, so the Resolve button has an error to attach to and a migration name to pre-fill. Full screen-tour detail — layout, disabled states, the raw-output toggle — is documented in [Business Units — UI Screens](/en/backstage/business-units/ui-screens) §4.5, where it lives alongside its one remaining sibling advanced card (Tenant Seed; the former third card, Interface Entitlement, was removed in PR #286 when interface entitlement became a licence — see [Licenses](/en/backstage/licenses) §3.6).

The card and the fleet-wide screen call the exact same `tenantMigrationService` (`getStatus`, `deployStream`, `resolve`) and the same backend controller — there is one implementation of "check status," "apply migrations," and "resolve," surfaced from two screens. See [Tenant Migrations](/en/backstage/tenant-migrations) §3.5 for the full comparison, including a re-verified correction: as of the 2026-10 round both surfaces gate on `tenant_migration.*` keys rather than `isSuperAdmin`: the card renders only with `tenant_migration.read`, its Apply/Resolve actions need `tenant_migration.apply` (`canApply` prop), and the status check needs no apply key — see the standalone module for the fleet table's own gating. The one real difference is that the card additionally disables its buttons when the BU has no database pool/schema configured yet (`hasDbConnection`), a pre-check the fleet table does not perform.

There is no in-app link between this card and the fleet-wide screen in either direction; the fleet screen's own "Code" column links back to this BU's edit page, not to a filtered version of itself.

## 2. References

- `../carmen-backstage/src/components/TenantMigrationCard.tsx` — the embedded card.
- `../carmen-backstage/src/components/TenantMigrationResolveDialog.tsx`, `src/utils/migrationError.ts` — the shared Resolve dialog and its name parser.
- [Business Units — UI Screens](/en/backstage/business-units/ui-screens) §4.5 — full screen-tour detail for this card, alongside Tenant Seed.
- [Tenant Migrations](/en/backstage/tenant-migrations) — the fleet-wide screen's full account: layout, actions and gating, migration states, known gaps, and data model.
