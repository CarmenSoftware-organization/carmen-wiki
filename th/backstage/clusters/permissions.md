---
title: Cluster — สิทธิ์ (Permissions)
description: Route guard ด้วย permission key, ชั้น feature flag, gate <Can> ภายในหน้า, การ redirect ระหว่าง platform authority กับ cluster admin และสิ่งที่ key cluster.* แต่ละตัวเปิดให้ใช้
published: true
date: 2026-12-02T12:54:49.000Z
tags: book/backstage, clusters, permissions
editor: markdown
dateCreated: '2026-05-19T00:00:00.000Z'
---

# Cluster — Permissions

> **At a Glance**
> **Gate:** สาม route ของ cluster มี `requiredPermission="cluster.read"` / `"cluster.create"` / `"cluster.update"` **และ** `feature="clusters"` บน `PrivateRoute` &nbsp;·&nbsp; **Gate ภายในหน้า:** `<Can>`/`canEdit` ครอบ Add Cluster (`cluster.create`), Edit ของแถว (`cluster.update`), **View History** ของแถว/header (`activity_log.read` — ใหม่), Delete ของแถว (`cluster.delete`) และทุก field/action ของ plate/tab บนหน้า edit (`cluster.update` คำนวณครั้งเดียวเป็น `canEdit`) — gate ของแถวและหน้า edit เป็น **cluster-scoped** ผ่าน `clusterId` &nbsp;·&nbsp; **`cluster.delete` มีเฉพาะในหน้า** — ไม่มี route ใดต้องใช้ &nbsp;·&nbsp; **ข้อยกเว้น bootstrap:** `hasPermission` คืน `true` ทันทีโดยไม่มีเงื่อนไขเมื่อ `userCount !== null && userCount <= 1` (การตั้งค่า admin คนแรก) &nbsp;·&nbsp; **การตรวจ platform-authority ทำก่อนการตรวจ permission** — session ที่ไม่มี grant ระดับแพลตฟอร์มหรือระดับ cluster เลยจะถูก redirect ไป `/cluster-admin` (ถ้ามี scope นั้น) แทนที่จะเห็น 403 &nbsp;·&nbsp; **เมื่อ permission ไม่ผ่าน:** `<Forbidden>` (หน้า 403) render ภายใน `<Layout>` (sidebar ยังมองเห็น) &nbsp;·&nbsp; **เอกสารโมเดลหลัก:** [rbac permissions](/th/backstage/rbac/permissions) &nbsp;·&nbsp; **ใหม่ 2026-10:** แท็บ Notes ถูก gate ด้วย `cluster_note.view`/`cluster_note.manage`; การ release/restore ที่นั่งอนุญาตด้วยการเป็นสมาชิก cluster-admin หรือ super admin ไม่ใช่ด้วย RBAC key (§9)

## 1. Overview

การจัดการ cluster มีความรับผิดชอบระดับ admin: การสร้างหรือแก้ไข cluster กระทบความจุ licence, กำหนด container ระดับ tenant บนสุดที่ business unit และ user ทั้งหมดสังกัดอยู่ และอาจมีผลต่อข้อมูลข้าม tenant หากอนุญาต session ผิดตัว การเข้าถึงถูกควบคุมโดยโมเดล RBAC แบบ permission-based ของแพลตฟอร์ม ([rbac](/th/backstage/rbac)): catalog ฝั่ง backend กำหนด `cluster.read`, `cluster.create`, `cluster.update`, `cluster.delete` และ (cross-cutting, ใหม่ตั้งแต่ sync ครั้งก่อน) `activity_log.read`; role รวม key เหล่านั้นเป็นชุด; และ assignment ผูก role กับ user ทั้งแบบทั้งแพลตฟอร์มหรือแบบ scope ที่ cluster เดียว

ตอนนี้กลไก gate มีสี่ชั้น (เพิ่มจาก sync ครั้งก่อนหนึ่งชั้น) ทุกชั้นยัง resolve permission string ผ่านเส้นทางเดียวกัน `AuthContext.hasPermission` → `checkPermission` (อัลกอริทึมแบบทีละขั้นอยู่ใน [rbac permissions](/th/backstage/rbac/permissions) §4):

1. **Authentication + การ resolve platform-authority** (`PrivateRoute`, logic ใหม่ — §5) — ตัดสินว่า session นี้ควรอยู่ใน view ของ platform-admin หรือไม่ ก่อนจะมีการพิจารณา permission string ใด ๆ
2. **`requiredPermission` ระดับ route** — แสดง `<Forbidden>` ทันทีเมื่อไม่ผ่าน
3. **`feature` ระดับ route** — การตรวจ feature flag ซึ่งประเมิน *หลัง* การตรวจ permission (§2) เพื่อให้ session ที่ไม่มีสิทธิ์ยังเห็น 403 แทนที่จะเห็น 404 ที่ขับเคลื่อนด้วย flag
4. **`<Can permission="..." clusterId?>` ภายในหน้า** — ครอบปุ่มที่ทำการเปลี่ยนแปลงแต่ละปุ่ม; จุดเรียกที่เป็น cluster-scoped (Clusters และ Business Units เป็นเพียงสองที่เดียวใน SPA) resolve เทียบกับ grant ของ cluster เฉพาะตัว

จนถึง 2026-06 route เหล่านี้ถูก gate ด้วย array ของ role-enum ที่ hardcode ไว้แทน; โมเดลนั้นถูกถอดออกจาก SPA, login gate และ Prisma schema จนหมดแล้ว — ตารางการ map migration บันทึกไว้ใน [rbac](/th/backstage/rbac) §5 และไม่ทำซ้ำที่นี่

## 2. Route guards

| Route | Component ที่ render | `requiredPermission` | `feature` | Source |
|---|---|---|---|---|
| `/clusters` | `ClusterManagement` | `cluster.read` | `clusters` | `src/App.tsx` (บล็อก route ของ cluster) |
| `/clusters/new` | `ClusterEdit` | `cluster.create` | `clusters` | `src/App.tsx` |
| `/clusters/:id/edit` | `ClusterEdit` | `cluster.update` | `clusters` | `src/App.tsx` |

แต่ละ route มี permission key หนึ่งตัวบวก feature-flag key ตัวเดียวกัน **ใหม่ตั้งแต่ sync ครั้งก่อน:** ตอนนี้ `PrivateRoute` รับ prop `feature` แบบ optional (key ใน catalog ของ feature-flag, `src/constants/featureFlags.ts`) ซึ่งตรวจ *เป็นลำดับสุดท้าย* หลังการตรวจ permission และการตรวจ `requireSuperAdmin` ทั้งคู่:

```
if (requiredPermission && !hasPermission(requiredPermission)) return <Forbidden />;
if (requireSuperAdmin && !isSuperAdmin) return <Forbidden />;
if (feature) {
  if (!flagsReady) return <div className="loading">…</div>;
  const state = flagOf(feature);
  if (state === 'hide') return <NotFound />;
  if (state === 'inactive') return <ComingSoon />;
}
return <>{children}</>;
```

ลำดับนี้ตั้งใจให้เป็นเช่นนั้น (คอมเมนต์ใน source, `src/components/PrivateRoute.tsx`): "permission ตอบว่า *คุณเข้าถึงได้ไหม*, flag ตอบว่า *พร้อมใช้งานหรือยัง*" — คนที่ไม่มีสิทธิ์ `cluster.*` ต้องเห็น 403 ไม่ใช่ 404 ที่ซ่อนว่า route มีอยู่หรือไม่ session ที่ **มี** permission ที่ต้องการ แต่ feature flag `clusters` ตั้งเป็น `hide` จะได้ 404 แทนหน้าจอ cluster; ส่วน `inactive` จะได้ placeholder "Coming Soon" แทน นี่เป็นกลไก cross-cutting (บันทึกครบถ้วนใน [Feature Flags](/th/backstage/feature-flags) §3) ไม่ได้เฉพาะเจาะจงกับ cluster แต่ตอนนี้อยู่บนทุก route ของ cluster และเป็นสถานะจริงที่ QA ตั้งให้แอปเข้าไปอยู่ได้

สามข้อที่ควรสังเกต ไม่เปลี่ยนจาก sync ครั้งก่อน:

- **Route guard ตรวจโดยไม่มี `clusterId`** `PrivateRoute` เรียก `hasPermission(requiredPermission)` โดยไม่มี options จึงเข้า branch กว้างแบบ "cluster ใดก็ได้ที่ให้สิทธิ์นี้" — role assignment ที่ scope ที่ cluster เดียวยังเปิด `/clusters` และ `/clusters/:id/edit` ให้ *ทุก* cluster การจำกัดแบบ scoped เกิดที่ gate `<Can clusterId>` ภายในหน้า (§3) และการบังคับใช้ที่ backend
- **ไม่มี route ใดต้องใช้ `cluster.delete`** การลบเข้าถึงได้ทาง row action ของหน้า list เท่านั้น ซึ่ง gate ภายในหน้า (§7)
- **ข้อควรระวังเรื่องการใช้ key ซ้ำ:** route `/business-units*` ใช้ key `cluster.read`/`cluster.create`/`cluster.update` ชุดเดียวกัน — ไม่มี key `business_unit.*` การใช้ซ้ำนี้ขยายไปถึง gate `cluster.delete` ภายในหน้าด้วย: list ของ Business Units ครอบ Delete ของแถวด้วย `<Can permission="cluster.delete" clusterId={row.original.cluster_id}>`

## 3. Effective access matrix

อ่านตารางนี้เป็น "session ที่ถือ grant นี้พอดีทำอะไรได้บนหน้าจอ cluster" โดย **สมมติว่า feature flag `clusters` ไม่ใช่ `hide`/`inactive`** (§2) Grant รวมกันแบบบวกสะสม; session ของ **super-admin** ข้ามทุกแถว

| Grant ที่ถือ | list `/clusters` | Add Cluster | Edit ของแถว / หน้า edit | Delete ของแถว | View History | หมายเหตุ |
|---|---|---|---|---|---|---|
| ไม่มี `cluster.*` เลย | `Forbidden` (403); รายการใน sidebar ถูกซ่อน | — | — | — | — | ยังพิมพ์ URL ได้; route guard ดักไว้ |
| `cluster.read` (scope แพลตฟอร์ม) | list เต็ม, ค้นหา, filter, CSV export | ซ่อน — ทั้งปุ่มใน header และปุ่มใน empty-state ถูก gate ด้วย `<Can permission="cluster.create">` จึงไม่ render ทั้งคู่ | Edit ของแถวซ่อน; route edit ถูกบล็อก | ซ่อน | ซ่อน | persona แบบอ่านอย่างเดียว; เมนู row-action ว่างหรือเกือบว่าง |
| + `cluster.create` (scope แพลตฟอร์ม) | — | มองเห็นและใช้งานได้ | — | — | — | ฟอร์มสร้างเท่านั้น |
| + `cluster.update` (scope แพลตฟอร์ม) | — | — | Edit ทุกแถว; `canEdit` ของหน้า edit resolve เป็น `true` | — | — | ปลดล็อก plate เต็มและทั้งสามแท็บ รวมการอัปโหลด Branding และการจัดการแท็บ Users |
| + `cluster.update` scope ที่ cluster A | — | — | route edit เปิดได้สำหรับ cluster *ใดก็ได้* (การตรวจ route แบบกว้าง) แต่ Edit ของแถว render และ `canEdit` resolve เป็น `true` เฉพาะ cluster A | — | — | ความไม่สมมาตรระหว่าง scoped กับ broad ที่ tester ควรเจาะ |
| + `cluster.delete` (แพลตฟอร์มหรือ scoped) | — | — | — | Delete ของแถว render (ต่อ cluster ที่ตรงกันเมื่อ scoped) | — | ยัง gate Delete ของแถวใน Business Units ด้วยเพราะข้อควรระวังเรื่องใช้ key ซ้ำ (§2) |
| + `activity_log.read` (แพลตฟอร์มหรือ scoped) | — | — | — | — | View History render (แถวใน list + header ของหน้า edit, ต่อ cluster ที่ตรงกันเมื่อ scoped) | อิสระจาก key cluster อื่นทั้งหมด — session ถือ key นี้ได้โดยไม่มี grant `cluster.*` เลย แม้ว่าถ้าไม่มี `cluster.read` ก็จะไม่มีวันเข้าถึงแถว cluster ให้คลิกได้ |

## 4. Bootstrap exception

ไม่เปลี่ยนจาก sync ครั้งก่อน `hasPermission()` ใน `AuthContext.tsx` ยังคงมีทางลัดของ admin คนแรกต่อไป:

```
const hasPermission = (key: string, opts?: { clusterId?: string }): boolean => {
  if (userCount !== null && userCount <= 1) return true;
  return checkPermission(effectivePermissions, key, opts);
};
```

เมื่อ `userCount !== null && userCount <= 1` ทุก route guard, sidebar filter และ gate `<Can>` จะผ่านหมด รวมทุก gate ของ cluster และ `activity_log.read` ค่า `userCount` ถูก refresh ตอน mount `AuthProvider` และทุกครั้งที่ login สำเร็จ (`fetchUserCount()`) และจะเป็น `null` (การตรวจทำงานเข้มงวด) ขณะที่ fetch ยังค้างหรือล้มเหลว ดูขั้นตอนเต็มใน [rbac permissions](/th/backstage/rbac/permissions) §4

## 5. การ resolve Platform-authority (ชั้นใหม่ ก่อนการตรวจ permission)

ตอนนี้ `PrivateRoute` resolve ว่า **session นี้คือใคร** ก่อนจะมองไปที่ `requiredPermission` สิ่งนี้ไม่มีตอน sync ครั้งก่อนและเปลี่ยนสิ่งที่ session ที่ไม่มี permission ประสบจริงบน `/clusters*`:

```
if (effectivePermissions !== null && !hasBackstageAuthority) {
  if (adminScope === null) return <div className="loading">…</div>;
  if (hasClusterAdminScope) return <Navigate to="/cluster-admin" replace />;
  // else: falls through to the requiredPermission check below
}
```

`hasBackstageAuthority` (`../carmen-backstage/src/utils/permissions.ts`, `checkBackstageAuthority`) เป็น `true` สำหรับ super-admin, สำหรับ grant permission ระดับแพลตฟอร์มใด ๆ หรือสำหรับ grant ระดับ cluster-scoped **ใด ๆ** — และตั้งใจ **ไม่เป็น** true สำหรับ user ที่มีสถานะเพียงการเป็นสมาชิก `tb_cluster_user.role = 'admin'` (role นั้น ตาม §4 ของ [Data Model](/th/backstage/clusters/data-model) เป็นคุณสมบัติ tenant-membership ไม่ใช่ platform authority) session ที่มี permission payload ที่ resolve แล้วแต่ไม่มี platform authority เลยจะถูก redirect ไป `/cluster-admin` หากมี scope นั้น (persona และ route tree คนละชุด — ดู [business-units](/th/backstage/business-units) และแถว `cluster-admin` ของ source map); ถ้าไม่มีทั้งสอง authority การตรวจจะตกลงไปที่ gate `requiredPermission` ปกติด้านล่าง ซึ่งจะตอบ 403 เหมือนเดิมทุกประการ branch นี้มีขึ้นเพื่อให้สมาชิก cluster-admin ล้วน ๆ ถูกนำไปยังหน้าจอที่สร้างไว้สำหรับเขา แทนที่จะชน 403 ที่สับสนบน list ของ platform-admin และเพื่อไม่ให้เปลี่ยน *ผลลัพธ์* สำหรับ session ที่ไม่มี permission จริง ๆ — เปลี่ยนเฉพาะสำหรับ session ที่มีสถานะ cluster-admin-only ที่ชอบธรรมเท่านั้น

## 6. พฤติกรรม Forbidden (403)

`PrivateRoute` ยังคงมีเส้นทางปฏิเสธสองแบบที่แยกกัน ไม่เปลี่ยนจาก sync ครั้งก่อน:

**Auth-fail (ไม่มี session):** render `<Navigate to="/login" replace />`

**Permission-fail (authenticated, resolve เป็นฝั่ง platform แล้ว แต่ไม่มี key):** render `<Forbidden />` **ทันที** — `src/pages/Forbidden.tsx` ครอบด้วย `<Layout>` เพื่อให้ sidebar และ header ยังมองเห็น `StatusPage` แสดงไอคอน shield-X, "403", "Access Denied" และสอง action: **Go Back** (`useBackOrFallback` ถอยไป `/dashboard`) และ **Go to Dashboard** `NotFound.tsx` (404) แยกต่างหากทำหน้าที่ catch-all route และตั้งแต่ §2 ยังทำหน้าที่แทน route ใด ๆ ที่ `feature` flag resolve เป็น `hide` — รวมถึง `/clusters*` ถ้า flag นั้นเคยถูกตั้งเช่นนั้น

## 7. Sidebar filter

`backstageNav.ts` กำหนดรายการ Clusters (ในกลุ่ม `navGroup.organization`) ดังนี้:

```
{ path: '/clusters', labelKey: 'nav.clusters', icon: Network, permission: 'cluster.read', groupKey: 'navGroup.organization', feature: 'clusters' }
```

**นิยาม nav item ย้ายจาก `src/components/Layout.tsx` ไปอยู่ที่ `src/components/nav/backstageNav.ts` โดยเฉพาะตั้งแต่ sync ครั้งก่อน** (เป็นส่วนของการปรับ i18n — label ตอนนี้เป็น translation key ไม่ใช่สตริงอังกฤษตรง ๆ) และตอนนี้รายการยังมี key `feature` ด้วย เพื่อให้ sidebar ซ่อน/ทำให้เทารายการได้สอดคล้องกับ route guard array ยังถูก filter ก่อน render (`(!item.permission || hasPermission(item.permission)) && (!item.superAdminOnly || isSuperAdmin)` บวกรอบ feature-flag) จึงไม่มีกรณีที่รายการที่มองเห็นนำไปสู่ `Forbidden`

รายการข้างเคียงหนึ่งในกลุ่ม nav เดียวกันใช้ `cluster.read` ซ้ำ: **Business Units** (`feature: 'business_units'`) ส่วน **Tenant Migrations** เคยเป็นรายการที่สอง; ตั้งแต่รอบ 2026-10 มี key `tenant_migration.read` ของตัวเอง (`feature: 'tenant_migrations'`, `parentPath: '/business-units'` เช่นเดียวกับ Tenant Seeds `tenant_seed.read` และ Data Import `data_import.manage`) — เป็นโมดูลนอกขอบเขตของหน้านี้ การเปลี่ยนแปลง key ที่ gate Clusters ในอนาคตต้องแก้ใน `src/App.tsx` (route) และ `src/components/nav/backstageNav.ts` (sidebar) พร้อมกัน

user ที่ไม่มี `cluster.read` จะไม่เห็นรายการ Clusters และ (ตาม §5) user ที่ไม่มี platform authority เลยจะถูก redirect ออกจาก platform shell ก่อนที่ sidebar จะ render รายการนั้นด้วยซ้ำ

## 8. ภายในหน้าจอ cluster

การผ่าน route guard ไม่ได้ปลดล็อกทุกปุ่ม — action ที่ทำการเปลี่ยนแปลงมี gate `<Can>` ของตัวเอง โดยเป็น cluster-scoped ตามที่ระบุ (grant ระดับแพลตฟอร์มผ่านทุกที่; grant ที่ scope ที่ cluster ผ่านเฉพาะ cluster ของตัวเอง):

| Action | Gate ภายในหน้า | Cluster-scoped? |
|---|---|---|
| ดู list (pagination, ค้นหา, filter) | ไม่มี — route key (`cluster.read`) พอ | — |
| Export list ของ cluster เป็น CSV | ไม่มี — ผู้ถือ `cluster.read` คนใดก็ export ได้ | — |
| Add Cluster (ปุ่มใน header) | `<Can permission="cluster.create">` | No |
| Add Cluster (ปุ่มใน empty-state) | `<Can permission="cluster.create">` (`ClusterManagement.tsx` บรรทัด 742) — หน้านี้ฉบับก่อนเคยบอกว่าปุ่มนี้ไม่มี gate; ที่จริงมี route guard `cluster.create` บน `/clusters/new` ยังเป็นชั้นที่สองที่ใช้งานจริงหากมีการเข้าถึงปุ่มโดยไม่มี permission | No |
| Edit ของแถว (dropdown ของ list) | `<Can permission="cluster.update" clusterId={row.original.id}>` | Yes |
| **View History** ของแถว/header | `<Can permission="activity_log.read" clusterId={...}>` — **ใหม่** | Yes |
| Delete ของแถว (dropdown ของ list) | `<Can permission="cluster.delete" clusterId={row.original.id}>` — บวก guard ฝั่ง client "มี business unit" ไม่ว่า permission จะเป็นอย่างไร | Yes |
| คอลัมน์ checkbox เลือกหลายแถว + ปุ่ม **Delete** ในแถบที่เลือก (ใหม่ 2026-11) | `canBulkDelete = hasPermission('cluster.delete')` — ตรวจ**โดยไม่ส่ง** `clusterId` ดังนั้น grant `cluster.delete` ที่ผูกกับ cluster ใดก็ได้หนึ่งตัวจะเห็น checkbox ทุกแถว แถวที่ยังมี business unit หรือถูก soft-delete แล้วจะถูกข้าม ([UI Screens](/th/backstage/clusters/ui-screens) §2.6) | No — ต่างจาก Delete ของแถว; `DELETE /api-system/clusters/:id` (`cluster.delete`) คือด่านจริงของแต่ละแถว |
| field identity ของ plate (name/status/code/alias), การอัปโหลด Branding | `disabled={!canEdit}`, `canEdit = hasPermission('cluster.update', { clusterId: id })` คำนวณครั้งเดียวต่อหน้า | Yes |
| Save Changes / Cancel (แถบ sticky) | ไม่มีของตัวเอง — แถบปรากฏเมื่อ field identity ของ plate ต่างจากเดิมเท่านั้น และ field เหล่านั้นถูก gate ด้วย `canEdit` อยู่แล้ว | โดยทางอ้อม |
| แท็บ Licensing: เนื้อหา subscription | `subscription.read` ภายใน (ใน `SubscriptionCard` ซึ่งอยู่นอกขอบเขตโมดูลนี้) — ไม่ render อะไรหากไม่มี | Yes, ตาม cluster |
| ปุ่ม Add User, action Remove แบบ bulk, แก้ Role รายแถว, Remove รายแถว (แท็บ Users) | `canEdit` (boolean ตัวเดียวกับ plate) | Yes |
| ปุ่ม **Release** / **Restore** ในคอลัมน์ Seat (แท็บ Users, ใหม่) | `canEdit` ใน UI — แต่ backend ต้องการ cluster admin หรือ super admin (§9) | Yes |
| แท็บ Notes (ใหม่) | แท็บแสดงเมื่อ `hasPermission('cluster_note.view', { clusterId })`; composer/edit/delete/restore เมื่อมี `cluster_note.manage` ด้วย (§9) | Yes |
| Add BU (navigate-to-new, แท็บ Business Units) | `<Can permission="cluster.create">` (unscoped) | No |
| Edit ของแถว BU (Pencil, navigate-to-edit) | ไม่มีในหน้า — route เป้าหมาย `/business-units/:id/edit` ใช้ `cluster.update` ซ้ำ | — |

ผลที่ tester ควรรู้สองข้อ ซึ่งยกมาโดยไม่เปลี่ยน: action จัดการ cluster-user ทั้งหมดยังใช้ boolean `canEdit` ระดับหน้าตัวเดียวร่วมกัน แทนที่จะมีการเรียก `<Can>` ของตัวเอง; และ cap โควตา BU ที่ disable ปุ่ม Add BU ตอนนี้เป็นข้อเท็จจริงของ licence-ledger (`bu_cap`, ดู [Data Model](/th/backstage/clusters/data-model) §2.4) ไม่ใช่ permission gate — ทุก session ที่ได้รับอนุญาตเห็นสถานะ enabled/disabled เหมือนกัน **action bulk "Move to BU" ที่บันทึกไว้ใน sync ครั้งก่อนไม่มีอยู่อีกแล้ว** — มันพึ่ง `parent_bu_id` ซึ่งถูกถอดออก (§ Data Model §2.2) แผนทดสอบควรครอบคลุม gate แบบ scoped (§3) ต่อ cluster ไม่ใช่ต่อ persona และตอนนี้ควรทดสอบสถานะ `hide`/`inactive` ของ feature flag `clusters` (§2) ควบคู่กับ permission matrix ด้วย

## 9. Permission ของ Notes และ Seat (ใหม่ในรอบ 2026-10)

**Notes (`cluster_note.view`, `cluster_note.manage`)** key ใหม่สองตัวใน catalog (`seed.backstage-permission.data.ts`: "View internal staff notes and files on a cluster" / "Add, edit and delete internal staff notes and files on a cluster") ไม่ใช่ route key — gate แท็บ Notes ภายใน `/clusters/:id/edit` ใน `ClusterEdit.tsx`: `canViewNotes = !isNew && hasPermission('cluster_note.view', { clusterId: id })`; `?tab=notes` โดยไม่มี key จะ degrade เงียบ ๆ ไปที่ Licensing; แท็บนี้ไม่มีบน `/clusters/new` ใน `NotesSection.tsx`: `canManage` ต้องมี **ทั้ง** `cluster_note.view` และ `cluster_note.manage` สำหรับ cluster นั้น จึงจะ render composer, inline edit, delete และ restore Role ที่ seed ไว้: Backstage Admin `cluster_note.*`; Support Manager view + manage; Support Staff view อย่างเดียว

| Endpoint (`backstage_cluster-notes.controller.ts`, `@Controller('api-system/clusters/:clusterId/notes')`) | Key | บรรทัด |
|---|---|---|
| `GET` list (`?page`, `?perpage`, `?deleted=true`), `GET files`, `POST files/url`, `GET :noteId/history` | `cluster_note.view` | 180-182, 227-229, 260-262, 490-492 |
| `POST` create, `PATCH :noteId`, `DELETE :noteId`, `POST :noteId/restore` | `cluster_note.manage` | 302-304, 346-348, 410-412, 449-451 |

Create/update รับไฟล์ได้สูงสุด 5 ไฟล์ ไฟล์ละ 10 MB (`FilesInterceptor('files', 5, { limits: { fileSize: 10 * 1024 * 1024 } })`)

**Seats (release / restore)** `POST /api-system/clusters/:cluster_id/users/:user_id/seat/release` และ `.../restore` (`backstage_cluster-seats.controller.ts:54-55,90-91`) มี **เพียง `AppIdGuard`** — ไม่มี `@RequireBackstagePermission` โดยออกแบบ (คอมเมนต์ใน controller: "so customer cluster admins can use it") การอนุญาตทำภายใน `micro-cluster` (`ClusterSeatService`): ผู้เรียกต้องผ่าน `ClusterAdminAuthzService.isClusterAdmin(actorId, clusterId)` — คือ **backstage super admin** หรือแถว `tb_cluster_user` ที่ active ที่มี `role = 'admin'` สำหรับ cluster นั้น — มิฉะนั้นได้ `CLUSTER_USER_NOT_CLUSTER_ADMIN` (403) ผู้ถือ role ของ backstage ที่มี `cluster.update` แต่ไม่เข้าเงื่อนไขทั้งสองข้อจะได้ปุ่มใน UI (`canEdit`) และได้ 403 เมื่อคลิก นอกจากนี้ Restore ยังตอบ 403 `SEAT_LIMIT_REACHED` (body `{ used, cap, adding }`) เมื่อ pool ที่ใช้ร่วมกันเต็ม

## 10. References

**แหล่งหลัก (อ่านก่อนอัปเดตหน้านี้):**
- `../carmen-backstage/src/App.tsx` — สาม route ของ cluster พร้อม prop `requiredPermission` + `feature`
- `../carmen-backstage/src/components/PrivateRoute.tsx` — redirect เมื่อ auth-fail, การ resolve platform-authority/cluster-admin (§5, ใหม่), `<Forbidden />` เมื่อ permission-fail, `requireSuperAdmin` และการตรวจ feature-flag (§2) ตามลำดับนั้น
- `../carmen-backstage/src/context/AuthContext.tsx` — `hasPermission`, `hasBackstageAuthority`, state `userCount`, `fetchUserCount`, login permission gate
- `../carmen-backstage/src/utils/permissions.ts` — การ resolve `checkPermission` แบบ pure, `checkBackstageAuthority` และ sentinel `UNRESOLVED_CLUSTER_ID`/`BACKSTAGE_SCOPED_RECORD` ที่จุดเรียก `activity_log.read` ของโมดูลอื่นใช้ (ไม่จำเป็นสำหรับ cluster เอง เพราะแถว cluster มี id ที่ resolve ได้เสมอ)
- `../carmen-backstage/src/context/FeatureFlagContext.tsx` — `flagOf`/`isReady` ที่การตรวจ `feature` ของ `PrivateRoute` ใช้
- `../carmen-backstage/src/components/PrivateRoute.tsx`, `src/pages/Forbidden.tsx`, `src/pages/NotFound.tsx`, `src/pages/ComingSoon.tsx` — ผลลัพธ์ที่เป็นไปได้สามแบบของ route guard
- `../carmen-backstage/src/components/Can.tsx` — component gate ภายในหน้า (`permission`, `clusterId` optional, `fallback` optional) — ไม่เปลี่ยน
- `../carmen-backstage/src/components/nav/backstageNav.ts` — นิยาม nav item (Clusters บรรทัด 15, Business Units บรรทัด 16 และรายการลูก Tenant Migrations/Seeds/Data Import) รวม `permission`/`feature`/`groupKey`/`superAdminOnly`
- `../carmen-backstage/src/pages/ClusterManagement.tsx` / `ClusterEdit.tsx` และ `clusterEdit/sections/*.tsx` — จุดเรียก `<Can>`/`canEdit` ที่ระบุใน §8 รวมจุด `activity_log.read` ใหม่

**Cross-links:**
- [rbac](/th/backstage/rbac) — โมเดล permission: catalog, role, scoped assignment, flag super-admin และตาราง migration ของโมเดลเก่า (§5)
- [rbac permissions](/th/backstage/rbac/permissions) — gate matrix ทั่ว SPA และอัลกอริทึม resolve permission แบบเต็ม
- [users](/th/backstage/users) — แถว identity ของ user ที่ role assignment ชี้ไป
- [clusters](/th/backstage/clusters) — หน้า landing ของโมดูล Clusters
- [Data Model](/th/backstage/clusters/data-model) &nbsp;·&nbsp; [UI Screens](/th/backstage/clusters/ui-screens) — หน้าย่อยพี่น้อง
