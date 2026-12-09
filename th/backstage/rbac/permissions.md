---
title: Backstage Roles — สิทธิ์ (Permissions)
description: เมทริกซ์ route-guard ของทั้ง SPA, การประกอบกันของ gate ระดับ route/sidebar/ภายในหน้า และอัลกอริทึมการ resolve permission พร้อมกรณีพิเศษสำหรับผู้ทดสอบ
published: true
date: 2026-12-09T12:00:00.000Z
tags: book/backstage, rbac, permissions
editor: markdown
dateCreated: 2026-06-10T15:00:00.000Z
---

# Backstage Roles — สิทธิ์ (Permissions)

> **At a Glance**
> **Gate:** ทุก route ที่ถูก guard มี `requiredPermission="resource.action"` (หรือ `requireSuperAdmin`) บวก prop `feature="<key>"` แบบ optional บน `PrivateRoute` และ (ใหม่ 2026-11) flag `widePermission` แบบ optional ที่ไม่นับ grant ระดับ cluster (§3) &nbsp;·&nbsp; **ลำดับการ resolve (`hasPermission` ที่ gate ทุกตัวใช้):** bootstrap → super-admin → key ระดับแพลตฟอร์ม → key ระดับ cluster — ไม่เปลี่ยนแปลงตั้งแต่ sync ครั้งก่อน &nbsp;·&nbsp; **ข้อยกเว้น bootstrap:** จำนวนผู้ใช้รวม 0 หรือ 1 ⇒ login ข้าม gate ≥1-permission และ `hasPermission` คืน `true` &nbsp;·&nbsp; **login ยังรับ session แบบ cluster-admin เท่านั้นด้วย** (ไม่มี permission ระดับแพลตฟอร์มเลย) นอกกรณี bootstrap — เป็น OR-branch แยกต่างหากตอน `login()` ไม่ใช่ `hasPermission` (ดู §4) &nbsp;·&nbsp; **เมื่อไม่ผ่าน:** หน้า `Forbidden` (`src/pages/Forbidden.tsx`) render ในตำแหน่งเดิมภายใน `<Layout>` (sidebar ยังมองเห็นอยู่, URL ไม่เปลี่ยน); route `/403` โดยตรงก็ render หน้าเดียวกันนี้ &nbsp;·&nbsp; **Gate ภายในหน้า:** `<Can>` ห่อ Add/Edit/Delete บนหน้า list และ edit ของ management ส่วนใหญ่ (key `.create`/`.update`/`.delete` — เฉพาะ Clusters/Business Units เป็นแบบ cluster-scoped); list/edit ของ Roles gate Add/Edit/Delete ด้วย key `backstage_role.*` (เปลี่ยนชื่อจาก `role.*` เมื่อ 2026-08-20) และหน้า detail ของ Backstage Users ใช้ (`user_backstage.manage`) &nbsp;·&nbsp; **route ของ Permission Catalog ไม่มี key เลย** — ดู §2.1

## 1. ภาพรวม

หน้านี้คือแผนที่ canonical ว่า permission key gate Platform SPA อย่างไร authorization เกิดขึ้นที่สามชั้นซึ่งใช้ resolver เดียวกัน: **route guard** (prop `requiredPermission` / `requireSuperAdmin` ของ `PrivateRoute` บวก prop `feature` แบบ optional ที่ตรวจสอบเป็นลำดับสุดท้าย — ดู §3), **sidebar filter** (`buildBackstageNav()` ใน `src/components/nav/backstageNav.ts` ซ่อน nav item ที่ session ไม่มี `permission` ของมัน — `Layout.tsx` เองเรียกฟังก์ชันนี้อย่างเดียว ไม่ได้นิยาม array ของ nav เองอีกต่อไป) และ **gate ภายในหน้า** (`<Can permission="...">` ห่อปุ่มและฟอร์มรายตัว) ทั้งสามเรียก `AuthContext.hasPermission` ซึ่ง delegate ไปยังฟังก์ชัน pure `checkPermission` เหนือ snapshot `EffectivePermissions` ของ session

ไฟล์ `backstageNav.ts` เดียวกันนี้ยัง derive `NAV_RESOURCE_ORDER` (รายการ permission resource ตามลำดับที่ปรากฏใน menu ครั้งแรก) และ export `resourceRank()` ซึ่งจัดอันดับ resource ตามตำแหน่งในลำดับนั้น — resource ที่ไม่มีแถว menu เป็นของตัวเองจะเรียงหลังสุดตามลำดับ catalog ในกลุ่มของตัวเอง **comment ในซอร์สของ `resourceRank()` เองยังระบุ `rbac` และ `license` เป็นตัวอย่าง — `rbac` ล้าสมัยแล้ว**: resource นั้นถูกถอดออกพร้อมกับการเปลี่ยนชื่อ `role.*`→`platform_role.*` (§1) และ `platform_role` ตอนนี้มีแถว menu **Backstage Roles** เป็นของตัวเองแล้ว จึงไม่ได้อยู่ท้ายกลุ่มที่ไม่มี menu — มันเรียงตามตำแหน่งของแถวนั้น (ต่อจาก Applications ทันที) เมื่อตรวจสอบทุกจุดที่เรียก `permission`/`requiredPermission`/`hasPermission()` ในทั้ง SPA เทียบกับรายการของ nav เอง resource ที่ไม่มีแถว menu เป็นของตัวเองในปัจจุบันจริง ๆ คือ **`activity_log`** (gate "View History" แบบข้าม module บน Clusters/Business Units/Users) และ **`license`** (key ภายในหน้าของโมดูล Licenses แยกจาก key ระดับ nav `subscription.*` ของโมดูลนั้น) — ไม่มีตัวใดเป็นของโมดูลนี้ `RoleEdit`'s permission grid (§ [UI Screens](/th/backstage/rbac/ui-screens)) เรียงตามอันดับนี้ จึงเป็นเหตุผลที่ permission list ของ role อ่านจากบนลงล่างตามลำดับเดียวกับ sidebar ที่ผู้อ่านเพิ่งผ่านมา

มีสอง route ที่เป็น authenticated-only โดยไม่ต้องการ key: `/dashboard` และ `/profile` session ใดที่ผ่าน login เข้าถึงได้ ส่วนที่เหลือทั้งหมดมี key กำกับ — และเนื่องจาก gate ตอน login เองก็กำหนดว่าบัญชีต้องถืออย่างน้อยหนึ่ง permission (หรือ flag super-admin หรือข้อยกเว้น bootstrap) session ที่มี permission เป็นศูนย์จึงเข้าระบบไม่ได้ ณ เวลา login นอกกรณี bootstrap อย่างไรก็ตาม gate ≥1-permission ทำงานเฉพาะภายใน `login()` เท่านั้น: session ที่ถูกถอนสิทธิ์กลางคันยังคง sign in อยู่แม้หลัง refetch snapshot — เพียงแค่จะไม่ผ่านการตรวจสอบ permission ใด ๆ หลังจากนั้น

## 2. เมทริกซ์ของ gate

### 2.1 หน้าจอของโมดูล RBAC

| Route | Component | Guard | Gate ภายในหน้า |
|---|---|---|---|
| `/backstage/roles` | `RoleManagement` | `backstage_role.read` (`feature="backstage_roles"`) | Edit ของแถว gate ด้วย `<Can permission="backstage_role.update">`, Delete ของแถว gate ด้วย `<Can permission="backstage_role.delete">` **Add Role** (ปุ่ม header และ CTA ของ empty-state) gate ด้วย `<Can permission="backstage_role.create">` Export ยังไม่ถูก gate |
| `/backstage/roles/new` | `RoleEdit` | `backstage_role.create` (`feature="backstage_roles"`) | ไม่มี |
| `/backstage/roles/:id/edit` | `RoleEdit` | `backstage_role.update` (`feature="backstage_roles"`) | ปุ่ม header **Edit** คือ `<Can permission="backstage_role.update">` |
| `/backstage/category-permissions` | `PermissionCatalog` | **ไม่มี** — `<PrivateRoute>` เปล่า ๆ ไม่มี `requiredPermission`/`feature`; ผู้ใช้ backstage ที่ login แล้วคนใดก็เปิด route นี้ได้ การเรียก `GET /api-system/backstage/permissions` ของหน้าเองถูกบังคับที่ฝั่ง backend ด้วย `backstage_role.read` (`RequireBackstagePermission`) ดังนั้น session ที่ไม่มี key นี้จะเข้าถึงหน้าได้แต่การ fetch catalog จะ 403 | ไม่มี (หน้าจอ read-only) |
| `/backstage/super-admins` | `SuperAdminManagement` | `requireSuperAdmin` (`feature="super_admins"`) | ไม่มี — มีเพียง super admin เท่านั้นที่เข้าถึงหน้านี้ได้ |
| `/backstage/plugins` | `PluginManagement` | `requireSuperAdmin` **ไม่มี key `feature`** และไม่มี permission key (เป็นหน้าของ core ไม่อยู่ใน plugin ใด) | ไม่มี — มีเพียง super admin ที่เข้าได้; ดู [Plugins](/th/backstage/plugins) |
| `/backstage/user-backstage` | `UserBackstageManagement` | `user_backstage.read` (`feature="user_backstage"`) | ไม่มี |
| `/backstage/user-backstage/:userId` | `UserBackstageEdit` | `user_backstage.read` | `<Can permission="user_backstage.manage">` บน Add Role, ฟอร์ม add-role และปุ่ม Remove ของแต่ละ row |

**เปลี่ยนชื่อเมื่อ 2026-08-20** (`carmen-backstage` commit `8df0b10`): key ของ Roles ทุกตัวเปลี่ยนจาก `role.*` เป็น `platform_role.*` — และเมื่อ 2026-10-26 (`318949a3`) เปลี่ยนจาก `platform_role.*` เป็น `backstage_role.*` (เช่นเดียวกับ `user_platform.*` → `user_backstage.*`, `platform_config.*` → `backstage_config.*`; feature key `platform_roles`/`user_platform`/`platform_config`/`platform_migrations` → `backstage_roles`/`user_backstage`/`backstage_config`/`backstage_migrations`) — และ route ของ Permission Catalog ย้ายจาก `/backstage/permissions` (ไม่มีอยู่แล้ว) ไปเป็น `/backstage/category-permissions` Edit/Delete ของแถวและ Add Role ในหน้า list ของ Roles ถูก gate ด้วย `<Can>` มาตั้งแต่ 2026-06-10 (เดิมเป็น `role.*` ตอนนี้เป็น `backstage_role.*`) — *รูปแบบ* การ gate เองไม่เปลี่ยน เปลี่ยนแค่ string ของ key การลบ role จะสำเร็จหรือไม่ยังคงขึ้นกับการบังคับใช้ `backstage_role.delete` ของ backend เอง (ดู §5) — gate ภายในหน้าเป็นเพียงคำแนะนำ เหมือนที่อื่นทุกแห่ง

### 2.2 ส่วนที่เหลือของ SPA

| Route prefix | Guard (list / new / edit) | Gotcha |
|---|---|---|
| `/dashboard`, `/profile` | authenticated เท่านั้น — ไม่มี key | |
| `/clusters` | `cluster.read` / `cluster.create` / `cluster.update` | |
| `/business-units` | `cluster.read` / `cluster.create` / `cluster.update` | **Reuse key `cluster.*`** — ไม่มี key `business_unit.*`; การมอบสิทธิ์เข้าถึง cluster มอบ Business Units ไปด้วย และแยกทั้งสองออกจากกันไม่ได้ |
| `/tenant-migrations` | `tenant_migration.read` (`feature="tenant_migrations"`) | หน้าภาพรวม migration ของทั้งฟลีทแบบ standalone เป็นโมดูลระดับบนสุดของตัวเอง มี resource `tenant_migration` ของตัวเอง (ไม่ reuse `cluster.*` แล้ว) — บันทึกไว้เต็มรูปแบบที่ [Tenant Migrations](/th/backstage/tenant-migrations) |
| `/tenant-seeds` | `tenant_seed.read` (`feature="tenant_seeds"`) | ใหม่ตั้งแต่ sync ครั้งก่อน; เป็น nav sub-row ใต้ Business Units (`parentPath: '/business-units'`) ถูก gate ด้วย resource `tenant_seed` ของตัวเองแทน `cluster.*` (`App.tsx:280-282`, `backstageNav.ts:18`) |
| `/dashboard-templates` | `dashboard_template.read` (`feature="dashboard_templates"`) | ใหม่ตั้งแต่ sync ครั้งก่อน; กลุ่ม Content (`App.tsx:384-386`, `backstageNav.ts:30`) |
| `/ai-purchase-request-price-finder` | `ai_purchase_request_price_finder.read` (`feature="ai_purchase_request_price_finder"`) | เปลี่ยนชื่อเมื่อ 2026-12-07 จาก `/purchase-request-ai-providers` และ `ai_provider.read`; route เก่าทั้งสอง (รวม `/ai-providers`) redirect มาที่นี่ ประกาศใน `plugin.ts` ของ plugin role ยังได้สิทธิ์เดิมเพราะ role→permission ผูกด้วย UUID |
| `/users` | `user.read` / `user.create` / `user.update` | ต่างจาก `user_backstage.*` ซึ่ง gate การ assign role ไม่ใช่ CRUD ของผู้ใช้ |
| `/customers` | `customer.read` / `customer.manage` / `customer.read` (`feature="customers"`) | ใหม่ 2026-11; กลุ่ม Organization route แก้ไขเปิดได้ด้วย `.read` ส่วนการบันทึกต้องมี `customer.manage` ฝั่ง gateway ตรวจทั้งสอง key แบบระดับ backstage ทั้งระบบ ดู [Customers](/th/backstage/customers) |
| `/licenses/storage/new`, `/licenses/storage/:id/edit` | `subscription.manage` / `subscription.read` (`feature="licenses"`) | ใหม่ 2026-11; ฟอร์ม storage licence ภายในโมดูล Licenses route แก้ไขเปิดได้ด้วย `.read` ส่วนการเขียนต้องมี `subscription.manage` |
| `/license-intakes`, `/license-intakes/:id` | `subscription.read` (`feature="license_intakes"`) | ใหม่ 2026-11; กลุ่ม License Management มี badge จำนวนที่รออยู่บนแถว nav ปุ่ม confirm และ reject เรียก endpoint ที่ต้องมี **`subscription.approve`** (key ใหม่) ดู [License Intakes](/th/backstage/license-intakes) |
| `/storage-usage` | `storage_quota.read` **พร้อม `widePermission`** ไม่มี `feature` | ใหม่ 2026-11; กลุ่ม License Management เป็น route เดียวที่ตั้ง `widePermission` ดังนั้น grant `storage_quota.read` ระดับ cluster **เปิดไม่ได้** (§3) ดู [Storage Usage](/th/backstage/storage-usage) |
| `/applications` | `application.read` / `application.create` / `application.update` | |
| `/report-templates` | `report_template.read` / `report_template.create` / `report_template.update` | |
| `/report-form-groups` | `report_template.read` (mutation ผ่าน `report_template.update`/`.create`) | ใหม่เมื่อ 2026-07-23; reuse key ของ Report Templates ไม่มี key ใหม่; โมดูลระดับบนสุด standalone document ไว้ที่ [กลุ่มฟอร์ม (Form Groups)](/th/backstage/report-form-groups) |
| `/news` | `news.read` / `news.create` / `news.update` | |
| `/broadcasts/new` | `broadcast.send` | Route เดียว; ไม่มีหน้า list |
| `/sql-workbench` | `sql_workbench.read` | บันทึกไว้ที่ [SQL Workbench](/th/backstage/sql-workbench) หนึ่งในหน้า standalone ของ book นี้ (ไม่ใช่หน้าย่อยของโมดูลอื่น) |
| `/db-objects` | `sql_workbench.read` (`feature="sql_workbench"`) | ใหม่ 2026-11; กลุ่ม Database ("DB Objects (all BUs)") **gate ไม่ตรงกัน:** route และ nav ใช้ `sql_workbench.read` แต่การเรียกรายการของหน้า `GET api-system/db-objects` ต้องมี `db_object.read` การเขียน definition ต้องมี `db_object.manage` การอนุมัติต้องมี `db_object.approve` และการ apply กับ BU ต้องมี `sql_workbench.manage` role ที่ seed ไว้ไม่มีตัวไหนเจอปัญหานี้ เพราะมีเพียง Backstage Admin ที่ถือ `sql_workbench.*` และถือ `db_object.*` ด้วย ดู [DB Objects](/th/backstage/db-objects) |

**ถูกลบเมื่อ 2026-07-23/24:** `/print-template-mapping*` และ key `print_template_mapping.*` ไม่มีอยู่แล้ว — โมดูลถูกลบออกจาก carmen-backstage เมื่อ 2026-07-24 (commit `de11377`) และแถว permission catalog ที่มันใช้ถูกลบออกจาก seed ของ carmen-turborepo-backend ก่อนหน้าหนึ่งวัน (commit `c135bb21e`, 2026-07-23); ตอนนี้ `template_type` บวกโมดูล [กลุ่มฟอร์ม (Form Groups)](/th/backstage/report-form-groups) แบบ standalone ทำหน้าที่แทน

มีสาม route ที่เป็น public เต็มรูปแบบ (ไม่มี `PrivateRoute` เลย): `/` (landing), `/login` และ `/changelog` แหล่งที่มา: `../carmen-backstage/src/App.tsx` (block `<Routes>` ฉบับเต็ม) ไม่มี route ใดใน SPA ที่ส่ง key `.delete` เป็น `requiredPermission` — action ของการลบอยู่ภายในหน้า list ซึ่ง management list ทุกหน้า gate ภายในหน้าด้วย `<Can permission="*.delete">` (§3) **รวมถึง Roles ด้วยแล้วตอนนี้** (§2.1) — ข้อความเดิมที่ว่า "มีเพียงหน้า list ของ Roles ที่ยังเปิดเผย Delete" ล้าสมัยแล้ว

## 3. การประกอบกันของ guard

เส้นทางของผู้ใช้ไปสู่ action ใด ๆ ผ่าน gate ได้สูงสุดสามตัว เรียงจากชั้นนอกสุด:

1. **Route guard** — `PrivateRoute` (`src/components/PrivateRoute.tsx`) ถ้า session ไม่ authenticated จะ redirect ไปที่ path ของ login (พก URL ที่ขอไว้เป็น next path) ถ้าตั้ง `requiredPermission` และ `hasPermission(requiredPermission)` เป็น false (เมื่อตั้ง `widePermission` การตรวจจะเป็น `hasPermission(requiredPermission, { clusterId: BACKSTAGE_SCOPED_RECORD })` ดูด้านล่าง) — หรือตั้ง `requireSuperAdmin` และ `isSuperAdmin` เป็น false — จะ render `<Forbidden />` **ในตำแหน่งเดิม** (หน้าเฉพาะ, `src/pages/Forbidden.tsx` — เปลี่ยนชื่อจาก component `AccessDenied` แบบ inline ที่เคยอยู่ในไฟล์เดียวกันนี้) คง URL ไว้เพื่อให้ action "Go Back" ของหน้าไม่เด้งกลับผ่าน guard `Forbidden` render ภายใน shell `<Layout>` ปกติ: ไอคอน `ShieldX`, code "403", หัวข้อ "Access Denied", ข้อความทั่วไป "You don't have permission to access this page." และสอง action — "Go Back" (รู้บริบท fallback ไป `/dashboard` เมื่อไม่มีปลายทางย้อนกลับที่เหมาะสม) และ "Go to Dashboard" route `/403` โดยตรงก็ render หน้าเดียวกันนี้ sidebar ยังมองเห็นอยู่และ session ยังใช้ได้
2. **Sidebar filter** — `ALL_BACKSTAGE_NAV_ITEMS` ใน `src/components/nav/backstageNav.ts` (`Layout.tsx` เรียกแค่ `buildBackstageNav()` ไม่ได้ประกาศ array เองอีกต่อไป) ระบุ `permission: '<key>'` หรือ `superAdminOnly: true` ของแต่ละรายการ แล้ว `buildBackstageNav()` filter: item รอดเฉพาะเมื่อ `(!item.permission || hasPermission(item.permission, item.widePermission ? { clusterId: BACKSTAGE_SCOPED_RECORD } : undefined)) && (!item.superAdminOnly || isSuperAdmin)` และ flag `feature` ของมันไม่ใช่ `hide` item ที่ถูกซ่อนยังเข้าถึงได้โดยตรงผ่าน URL — route guard คือกำแพงจริง sidebar เป็นเพียง UX key ของ sidebar ตรงกับ key ของ route หนึ่งต่อหนึ่งสำหรับ route แบบ list (`backstage_role.read`, `user_backstage.read`, `cluster.read` ฯลฯ) จึงไม่มีจุดที่รายการที่มองเห็นนำไปสู่ `Forbidden` Permission Catalog ไม่มีรายการ sidebar เลย
3. **Gate ภายในหน้า** — `<Can permission="..." clusterId?>` (`src/components/Can.tsx`) render children ของมันเฉพาะเมื่อ `hasPermission` ผ่าน พร้อม `fallback` แบบ optional (ค่าเริ่มต้น: ไม่มีอะไรเลย) `<Can>` gate Add/Edit/Delete ทั่วหน้า management ส่วนใหญ่ของ SPA: หน้า list (Clusters, Business Units, Users, Applications, Report Templates, News) ห่อปุ่ม Add ด้วย key `.create`, Edit ของ row ด้วย `.update` และ Delete ของ row ด้วย `.delete`; หน้า edit ที่คู่กันห่อ toggle Edit ด้วย `.update` (ถ้าไม่มี มุมมอง detail จะคง read-only ทำให้ไปถึง Save ไม่ได้ — Save เองไม่ถูกห่อ และหน้า edit ไม่มี delete ที่ gate ด้วย `<Can>`); และ BroadcastCompose ห่อ Send ด้วย `broadcast.send` gate ของ Clusters และ Business Units ส่ง `clusterId` (เช่น `<Can permission="cluster.update" clusterId={row.original.id}>`) จึงเข้า branch การ resolve แบบ cluster-specific (§4) เรคอร์ดที่ไม่สังกัด cluster ใด cluster หนึ่ง (news, report template, application, user, dashboard template, AI provider, การ apply ของ tenant migration/seed, การ์ดพื้นที่จัดเก็บของ BU) ส่ง `clusterId={BACKSTAGE_SCOPED_RECORD}` แทน ทำให้เหลือทางผ่านเดียวคือ grant ระดับ backstage ทั้งระบบ (ดู "การตรวจระดับ backstage ทั้งระบบ" ด้านล่าง) ภายในหน้าจอของโมดูล RBAC เอง หน้า list และ editor ของ Roles gate Add/Edit/Delete และ toggle Edit ด้วย key `backstage_role.*` (เปลี่ยนชื่อจาก `role.*` เมื่อ 2026-08-20 — รูปแบบการ gate เองไม่เปลี่ยน); หน้า detail ของ Backstage Users ใช้ `<Can>` สำหรับ `user_backstage.manage` (Add Role, ฟอร์ม add-role, Remove ของแต่ละ row); Permission Catalog, Super Admins และหน้า list ของ Backstage Users ยังคงไม่ถูก gate ภายในหน้า (route guard เป็นกำแพงเดียว — และ route guard ของ Permission Catalog เองก็ไม่มีด้วยซ้ำ ดู §2.1)

ทั้งสามชั้นเรียก `hasPermission(key, opts?)` เดียวกันจาก `AuthContext` — มีอัลกอริทึมการ resolve เพียงหนึ่งเดียว (§4) ดังนั้นผลลัพธ์ของ route, sidebar และภายในหน้าจะไม่มีวันขัดแย้งกันสำหรับ key เดียวกัน สังเกตว่า route guard ไม่เคยส่ง `clusterId` จึงเข้า branch แบบกว้าง "cluster ใดก็ได้ที่มอบ key นี้ผ่าน": role ที่ scope ไว้กับ cluster เดียวยังคงเปิดหน้าจอที่เกี่ยวข้องได้ทั้งแพลตฟอร์มใน SPA ปัจจุบัน และการจำกัด scope ระดับ cluster มีผลกับ call site ของ `<Can clusterId>` และการบังคับใช้ฝั่ง backend ข้อยกเว้นเดียวคือ route หรือรายการ nav ที่ตั้ง `widePermission` (ด้านล่าง)

**การตรวจระดับ backstage ทั้งระบบ (`widePermission`, ใหม่ 2026-11)** `PrivateRoute` และชนิดของรายการ nav (`NavItem` ใน `src/components/Sidebar.tsx`) รับ flag `widePermission` เมื่อตั้งไว้ route guard และ `buildBackstageNav()` จะส่ง `{ clusterId: BACKSTAGE_SCOPED_RECORD }` ให้ `hasPermission` ค่า `BACKSTAGE_SCOPED_RECORD` (`src/utils/permissions.ts`) เป็น sentinel ที่ไม่ตรงกับ cluster จริงใดเลย `checkPermission` จึงผ่านเฉพาะ super admin หรือ key ที่อยู่ใน `eff.backstage` grant ที่ได้มาผ่านการ assign role แบบ scope ระดับ cluster ไม่นับอีกต่อไป พฤติกรรมนี้ตรงกับ `BackstageWidePermissionGuard` ฝั่ง gateway (`apps/backend-gateway/src/auth/guards/backstage-wide-permission.guard.ts`) ซึ่งรับเฉพาะ `is_super_admin` หรือ key ใน scope ระดับ backstage ทั้งระบบ นอกนั้นโยน `403 Missing backstage-wide permission: <key>` จุดที่ใช้ในปัจจุบัน:

| จุดที่ใช้ | Key | ผลเมื่อมีเพียง grant ระดับ cluster |
|---|---|---|
| route และแถว nav `/storage-usage` | `storage_quota.read` | แถว nav ถูกซ่อน; เข้า URL ตรงจะ render `Forbidden` |
| การ์ดโควตาพื้นที่จัดเก็บในหน้า BU Edit (`BusinessUnitEdit.tsx`, `canReadStorage`) | `storage_quota.read` | การ์ดไม่ render (`carmen-backstage` `2eb941eb`, 2026-11-03) |

ฝั่ง backend ใช้ `BackstageWidePermissionGuard` กับ controller มากกว่าที่ SPA ทำเครื่องหมายไว้ เช่น customers, storage licence, AI credit และ AI provider สำหรับกลุ่มนี้ grant ระดับ cluster อาจเปิดหน้าจอได้ แต่การเรียก API ของหน้านั้นจะได้ 403

## 4. การไล่ลำดับการ resolve permission

เส้นทางการ resolve ฉบับเต็ม ตั้งแต่ login จนถึงการตรวจสอบครั้งเดียว (แหล่งที่มา: `AuthContext.tsx` `login`/`hasPermission`, `utils/permissions.ts` `checkPermission`):

```
on login(credentials):
    token = POST /api/auth/login                       # unwrap { data: { access_token } }
    store token; set Authorization header

    # ดึงพร้อมกัน (Promise.all)
    eff   = GET /api/user/permission/backstage          # EffectivePermissions
    count = GET /api-system/user?page=1&perpage=1      # อ่าน paginate.total
    scope = fetchAdminScope()                          # membership แบบ cluster-admin (ถ้ามี)

    hasAnyPermission = eff exists and (
        eff.is_super_admin
        or eff.backstage is non-empty
        or eff.clusters has any key
    )
    # membership แบบ cluster-admin คือสิทธิ์ในตัวเอง แยกจากการตรวจสอบ permission ระดับ
    # แพลตฟอร์มทั้งหมดข้างบน — เพิ่มเข้ามาหลังจาก persona cluster-admin เปิดตัว ถ้าไม่มี
    # branch นี้ ผู้ใช้ที่มีเพียงสิทธิ์นี้จะ login ไม่ได้เลย
    hasClusterAdmin = scope exists and (scope.all or scope.clusters is non-empty)
    isBootstrap = count is not null and count <= 1     # ทางหนีสำหรับ admin คนแรก

    if not hasAnyPermission and not hasClusterAdmin and not isBootstrap:
        tear down the partial session (drop token, permissions, header)
        return "Access Denied. You are not authorized to access this platform."

    persist session; cache eff in localStorage["effectivePermissions"]


function hasPermission(key, opts?):                    # AuthContext — ใช้โดย gate ทุกตัว
    # 1. ทางหนี bootstrap: ผู้ใช้ 0-1 คน => อนุญาตทุกอย่าง
    if userCount is not null and userCount <= 1:
        return true
    return checkPermission(effectivePermissions, key, opts)


function checkPermission(eff, key, opts?):             # pure function, utils/permissions.ts
    if eff is null:
        return false
    # 2. Super-admin bypass — ตรวจสอบก่อน key list ใด ๆ
    if eff.is_super_admin:
        return true
    # 3. สิทธิ์ระดับแพลตฟอร์มใช้ได้ทุกที่
    if key in eff.backstage:
        return true
    # 4a. การตรวจสอบแบบ cluster-specific: นับเฉพาะสิทธิ์ของ cluster นั้น
    if opts.clusterId is set:
        return key in eff.clusters[opts.clusterId]
    # 4b. การตรวจสอบแบบกว้าง (ไม่มี clusterId): cluster ใดก็ได้ที่มอบ key นี้ผ่าน
    return any cluster_keys in eff.clusters where key in cluster_keys
```

snapshot `EffectivePermissions` ถูก fetch ตอน login และอีกครั้งทุกครั้งที่ `AuthProvider` mount (refresh หน้า) โดยใช้สำเนาใน `localStorage` เป็นค่าเริ่มต้นระหว่างที่ refetch กำลังทำงาน `userCount` เป็น `null` จนกว่าการ fetch ของมันจะ resolve; branch ของ bootstrap ต้องการ count ที่ไม่เป็น null ดังนั้นในช่วงหน้าต่างการโหลด การตรวจสอบจะถูกบังคับใช้อย่างเข้มงวด

**branch `hasClusterAdmin` มีผลแค่ว่า `login()` จะรับ session หรือไม่ — ไม่เปลี่ยนแปลงอะไรใน `hasPermission`/`checkPermission` ด้านบนเลย** ซึ่งเป็นสิ่งที่ gate ของ route/sidebar/`<Can>` ทุกตัวเรียกจริง ๆ session แบบ cluster-admin เท่านั้นที่ login ด้วยวิธีนี้จะถือ permission ระดับแพลตฟอร์มเป็นศูนย์ ดังนั้น `hasPermission(key)` ทุกครั้งยังคืน `false` สำหรับ session นั้น (นอกกรณี bootstrap) `PrivateRoute` แยกต่างหาก resolve กรณีนี้*ก่อน*การตรวจสอบ permission ของมันเอง แล้ว redirect session แบบนี้ไปที่ `/cluster-admin` แทนที่จะ render `Forbidden` บนทุก route ของ platform (`src/components/PrivateRoute.tsx`: ถ้า `hasBackstageAuthority` เป็น false และ `hasClusterAdminScope` เป็น true จะ `<Navigate to="/cluster-admin" replace />`) หน้าจอของโมดูลนี้เองไม่ได้รับผลกระทบในทางปฏิบัติ — ไม่มีหน้าไหนของโมดูลนี้เข้าถึงได้ผ่านสิทธิ์ admin แบบ cluster-scoped เลย เข้าถึงได้เฉพาะผ่าน grant ของ `backstage_role.*`/`user_backstage.*`/super-admin เท่านั้น

## 5. กรณีพิเศษ

| # | สถานการณ์ | พฤติกรรม | หมายเหตุสำหรับผู้ทดสอบ |
|---|---|---|---|
| 1 | Login ตอน bootstrap — แพลตฟอร์มมีผู้ใช้รวม 0 หรือ 1 คน | `login()` รับ session ที่มี permission เป็นศูนย์; ทุก `hasPermission` คืน `true` ดังนั้นทุก route, รายการ sidebar และ block `<Can>` เปิดหมด | เส้นทางที่ตั้งใจไว้สำหรับ admin คนแรก: sign in, สร้าง role แล้ว assign ให้ผู้ใช้ — ข้อยกเว้นนี้หยุดมีผลทันทีที่มี row ผู้ใช้คนที่สอง; session ที่ค้างอยู่จะไม่ตรวจสอบ count ซ้ำจนกว่าจะ refresh/login |
| 2 | `userCount` ยังเป็น `null` (การ fetch count ค้างอยู่หรือล้มเหลว) | branch ของ bootstrap ไม่ทำงาน; การตรวจสอบทำงานเข้มงวดกับ snapshot ของ permission | การ fetch count ที่ล้มเหลว fail closed ไม่ใช่ open |
| 3 | session ของ super admin | `is_super_admin` short-circuit ก่อน key list ใด ๆ — แม้ `backstage`/`clusters` ว่างเปล่าทุกอย่างก็ผ่าน | อย่า QA ความครอบคลุมของ key จาก session ของ super-admin; มันเผยให้เห็น grant ที่ขาดหายไม่ได้ ทดสอบด้วย session ที่สร้างจาก role แทน |
| 4 | `user_backstage.read` โดยไม่มี `user_backstage.manage` | หน้า list และ detail โหลดได้; การ์ด Roles & Scope เป็น read-only — Add Role, ฟอร์ม add-role และปุ่ม Remove ไม่ render | test case ของ `<Can>` แบบ canonical; ตรวจสอบว่าปุ่มหายไป ไม่ใช่แค่ถูก disable |
| 5 | `backstage_role.read` โดยไม่มี `backstage_role.delete` | item Delete ใน dropdown ของหน้า list ของ Roles gate ด้วย `<Can permission="backstage_role.delete">` (เปลี่ยนชื่อจาก `role.delete` เมื่อ 2026-08-20) และไม่ render สำหรับ session ที่ไม่มี key นี้ | ตรวจสอบว่า item Delete หายไป ไม่ใช่แค่ถูก disable — เหมือน test pattern ของกรณีพิเศษข้อ 4 การบังคับใช้ `backstage_role.delete` ฝั่ง backend ยังคงเป็นขอบเขตจริงไม่ว่ากรณีใด |
| 6 | Permission ถูกถอนกลาง session | snapshot `effectivePermissions` ที่ cache ไว้ยังคงมอบสิทธิ์จนกว่า login ครั้งถัดไปหรือ `AuthProvider` mount จะ refetch | การบังคับใช้ฝั่ง backend คือขอบเขตจริง; snapshot ของ SPA เป็นเพียงคำแนะนำระหว่าง refresh |
| 7 | ต้องการ permission key ใหม่ | catalog เป็น read-only ใน SPA — row `resource.action` ใหม่มาจาก seed/migration ฝั่ง backend และการ redeploy เท่านั้น | feature branch ที่เพิ่ม route ที่ถูก guard ต้องประสานงานการเปลี่ยน catalog ฝั่ง backend; key จะไม่มีอยู่จนกว่าจะถึงตอนนั้น |
| 8 | role ที่ scope ระดับ cluster กับ route ระดับแพลตฟอร์ม | route guard ตรวจสอบโดยไม่มี `clusterId` ดังนั้น grant ของ cluster เดียวใดก็ได้เปิดหน้าจอที่เกี่ยวข้องแบบ global | การจำกัด scope มีผลกับ call site ของ `<Can clusterId>` และการกรองข้อมูลฝั่ง backend ไม่ใช่การเข้าถึง route ของ SPA |
| 9 | **ถูกลบเมื่อ 2026-08-06** (`carmen-backstage` commit `19d90c4`) — dev build ไม่มี mock permission set อีกต่อไป | `DEV_MOCK_EFFECTIVE_PERMISSIONS` (key ของ platform ทั้ง 31 ตัว ถูกนำมาใช้แทนเมื่อ backend คืนค่าว่างเปล่าใน `import.meta.env.DEV`) ถูกลบออกทั้งหมด — มันบังเอิญมี shape ตรงกับ permission ของ cluster-admin ที่มีแค่ membership ทุกประการ ขอบเขตนั้นจึงมองไม่เห็นใน dev local และตรวจสอบในเบราว์เซอร์ไม่ได้ dev instance ที่ชี้ไปที่ backend ที่ยังไม่ seed จะ sign in ไม่ได้เลย; DEV ถูก seed ด้วย permission 31 ตัวและ role 5 ตัวมาสักพักแล้ว | อย่าเขียน test plan หรือเอกสาร setup ที่อ้างถึง dev-mode permission mock — ไม่มีอยู่แล้ว ทางหนี bootstrap (`userCount <= 1`) เป็นทางเดียวสำหรับการติดตั้งใหม่ที่ยังไม่มีข้อมูลจริง |
| 10 | การมอบสิทธิ์เข้าถึง cluster | key `cluster.*` เปิด `/business-units*` ด้วย — ไม่มี key `business_unit.*` แยกต่างหาก | รวมหน้าจอ Business Units ไว้ใน test plan ของ cluster-permission ทุกชุด |
| 11 | ถือ `storage_quota.read` ผ่านการ assign role แบบ scope ระดับ cluster เท่านั้น | `widePermission` ไม่นับ grant นี้: แถว nav ของ Storage Usage ถูกซ่อน, `/storage-usage` render `Forbidden` และการ์ดพื้นที่จัดเก็บในหน้า BU Edit ไม่ render ถ้าถือ key เดียวกันในระดับ backstage ทั้งระบบจะเปิดได้ทั้งสามจุด | ทดสอบทั้งสอง scope จุดนี้เป็นจุดเดียวที่กรณีพิเศษข้อ 8 ไม่เป็นจริง |
| 12 | ถือ `customer.read` ผ่านการ assign role แบบ scope ระดับ cluster เท่านั้น | route `/customers` ไม่มี `widePermission` หน้าจึงเปิดได้ แต่การเรียก `api-system/backstage/customers` ทุกครั้งอยู่หลัง `BackstageWidePermissionGuard` และได้ 403 | คาดว่าจะเห็นสถานะ error ไม่ใช่ `Forbidden` ถ้าต้องการให้ Customers ใช้งานได้ ให้ assign role แบบไม่ระบุ cluster (ทั้งแพลตฟอร์ม) |
| 13 | `sql_workbench.read` โดยไม่มี `db_object.read` (role ที่สร้างเอง) | `/db-objects` เปิดได้ แต่การเรียกรายการ `GET api-system/db-objects` ได้ 403 | role ที่ seed ไว้ไม่เจอกรณีนี้ ดูแถว `/db-objects` ใน §2.2 |

## 6. คำแนะนำ

- **ทดสอบต่อ key ไม่ใช่ต่อ persona** สร้าง QA role หนึ่งตัวต่อ permission key (หรือชุด key เล็ก ๆ) และตรวจสอบว่า route, รายการ sidebar และ affordance ภายในหน้า toggle ไปด้วยกัน — พวกมันใช้ resolver เดียวกัน ดังนั้นความแตกต่างบ่งชี้ว่ามี gate ที่ hardcode ไว้
- **เก็บบัญชี QA ที่ไม่ใช่ super-admin ไว้** กรณีพิเศษข้อ 3 ทำให้ session ของ super-admin ไร้ประโยชน์สำหรับการตรวจสอบ grant; สงวน flag ไว้สำหรับทดสอบตัว bypass เองและหน้าจอ `/backstage/super-admins`
- **ปฏิบัติกับ gate ของ SPA เป็นเพียงคำแนะนำ** ทุก mutation ที่ SPA ซ่อนไว้หลัง key (`user_backstage.manage`, `backstage_role.update`/`.delete` และที่เหลือ) ต้องตรวจสอบซ้ำกับ backend ด้วย token ที่ไม่มี key นั้น — การ gate ฝั่ง client อย่างเดียวไม่ใช่ security boundary
- **เมื่อเพิ่ม feature ที่ถูก guard** ให้ลงทะเบียนทั้งสามชั้นพร้อมกัน: row ใน catalog (backend), `requiredPermission` บน route และ field `permission` ของ sidebar — บวก `<Can>` สำหรับ action ใดที่แคบกว่า key ของ route ปฏิบัติตามการตั้งชื่อ `resource.action` ของ catalog ที่มีอยู่
- **ตัดสินใจเรื่อง `business_unit.*` อย่างจงใจ** ถ้า Business Units ต้องการ gate อิสระเมื่อใด ต้องมี key ใหม่บวกการอัพเดท route/sidebar; จนกว่าจะถึงตอนนั้น ให้ document การ reuse `cluster.*` ใน test plan แทนที่จะปฏิบัติกับมันเหมือน bug

**e2e ล้าสมัย ไม่ใช่หลักฐาน:** `../carmen-backstage-e2e/tests/permission-catalog/permission-catalog.spec.ts` ไปที่ route `/backstage/permissions` ซึ่งไม่มีอยู่แล้ว (ย้ายเป็น `/backstage/category-permissions` เมื่อ 2026-08-20) — ทุกเทสต์ในสเปกนี้พังกับซอร์สปัจจุบัน `../carmen-backstage-e2e/tests/roles/role-crud.spec.ts` (และ page object `pages/RoleEditPage.ts`) ควบคุมตัวเลือก permission เป็น **checkbox** ("toggle the `cluster.read` permission checkbox") — `PermissionGrid` ปัจจุบัน (2026-08-20, `carmen-backstage` commit `42eeafe`) ใช้ปุ่ม toggle `aria-pressed` ไม่ใช่ checkbox แล้ว selector เดิมจึงไม่ match `pages/RoleManagementPage.ts` เองมี comment ระบุว่า "Name cell เป็น `<button>`... ไม่ใช่ link" ซึ่งขัดกับซอร์สปัจจุบันที่ Name cell เป็น `<Link>` ทั้งสามไฟล์นี้ลงวันที่ `bb8f671` (2026-06-11) ก่อนการเปลี่ยนแปลงทุกอย่างในหน้านี้ ตามหลักการของ resync นี้ implementation ชนะ; สเปกทั้งสามต้องการการดูแลรักษาซึ่งอยู่นอกขอบเขตของ sync ครั้งนี้

**แหล่งข้อมูลอ้างอิง:** `../carmen-backstage/src/App.tsx` (route guard) · `src/components/PrivateRoute.tsx` (guard) · `src/pages/Forbidden.tsx` (หน้า 403) · `src/components/nav/backstageNav.ts` (array ของ sidebar, `buildBackstageNav()`, `NAV_RESOURCE_ORDER`/`resourceRank()`) · `src/components/Can.tsx` · `src/context/AuthContext.tsx` (`login`, `hasPermission`, `hasBackstageAuthority`, `hasClusterAdminScope`) · `src/utils/permissions.ts` (`checkPermission`, `checkBackstageAuthority`, `BACKSTAGE_SCOPED_RECORD`) · `src/components/Sidebar.tsx` (`NavItem.widePermission`) · `src/pages/BusinessUnitEdit.tsx` (`canReadStorage`) · `../carmen-turborepo-backend/apps/backend-gateway/src/backstage/backstage-permissions/backstage-permissions.controller.ts` (การบังคับ `backstage_role.read` บน endpoint ของ catalog) · `../carmen-turborepo-backend/apps/backend-gateway/src/auth/guards/backstage-wide-permission.guard.ts` (`BackstageWidePermissionGuard`) · `apps/backend-gateway/src/config/config_sql-query/db-object-registry.controller.ts` (`db_object.*` บน `api-system/db-objects`) ตรวจซ้ำกับ `carmen-backstage` `d0ee59d1` และ `carmen-turborepo-backend` `0439c1646` (2026-12-02)
**Cross-link:** [หน้า landing ของ Backstage Roles](/th/backstage/rbac) &nbsp;·&nbsp; [Data Model](/th/backstage/rbac/data-model) &nbsp;·&nbsp; [UI Screens](/th/backstage/rbac/ui-screens)
