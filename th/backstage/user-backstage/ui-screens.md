---
title: ผู้ใช้แพลตฟอร์ม — หน้าจอ UI (UI Screens)
description: ทะเบียน UserBackstageManagement (BackstageAccessSummary, RoleChips, Grant Access) และแฟ้มรายคน UserBackstageEdit (AccessReachBand, RoleGrantList, MembershipCard) พร้อมสองจุดที่ e2e suite ไม่ตรง UI
published: true
date: 2026-12-02T12:10:00.000Z
tags: book/backstage, user-backstage, ui
editor: markdown
dateCreated: '2026-09-05T18:14:07.000Z'
---

# ผู้ใช้แพลตฟอร์ม — หน้าจอ UI (UI Screens)

> **At a Glance**
> **หน้าจอ:** `UserBackstageManagement` (`/backstage/user-backstage`) &nbsp;·&nbsp; `UserBackstageEdit` (`/backstage/user-backstage/:userId` ไม่มี `/edit` ต่อท้าย — ดู [Landing](/th/backstage/user-backstage) §1) &nbsp;·&nbsp; **เปลือกที่ใช้ร่วมกัน:** `Layout`, `PageHeader`, `DevDebugSheet` เฉพาะตอน dev บนทั้งสองหน้าจอ, `useGlobalShortcuts` &nbsp;·&nbsp; **e2e suite:** `user-platform` (2 specs, `../carmen-backstage-e2e`, HEAD `a8e3b31`, 2026-08-25) — **ทั้งสอง spec มีมาก่อนการเขียนใหม่เมื่อ 2026-09-02 และไม่ตรงกับ markup ปัจจุบันแล้ว** — ดู §4

![ผู้ใช้แพลตฟอร์ม — หน้าจอ UI (UI Screens) screen](/screenshots/backstage/user-backstage/ui-screens.png)

## 1. ภาพรวม

ทั้งสองหน้าจอตามรูปแบบ Management/Edit ที่หนังสือเล่มนี้ใช้ทั่วไป แต่ไม่มีหน้าไหนเป็นฟอร์มเลย: `UserBackstageManagement` เป็นรายการทะเบียนที่ไม่มี action สร้าง record ใหม่ (Grant Access มอบ role ให้ผู้ใช้ที่มีอยู่แล้ว ไม่ได้สร้างผู้ใช้ใหม่) และ `UserBackstageEdit` ไม่มีสวิตช์ edit-mode เลย — ทุก action บนหน้านี้ (เพิ่ม role, ลบ role) เขียนทันที ไม่มีอะไรให้ "Save" ทั้งสองหน้าจอใช้การแสดงผลตอนโหลดแบบ `TableSkeleton`/`Skeleton` ร่วมกัน ไม่ใช่ spinner, `DevDebugSheet` เฉพาะ dev ที่แสดง raw API response, และ `useGlobalShortcuts` สำหรับ focus ช่องค้นหา (รายการ) หรือ save/cancel (sheet ของ Add Role)

ทั้งสองหน้าจอใช้คำศัพท์เล็ก ๆ ชุดเดียวกันสำหรับ "สิทธิ์นี้ครอบคลุมแค่ไหน": `ScopeRail` (แท่งสีบาง ๆ ทึบเมื่อเป็นทั้งแพลตฟอร์ม เป็นเส้นขอบเมื่อเฉพาะ cluster) และการจับคู่ label "Platform-wide"/ชื่อ cluster นิยามไว้ที่เดียวใน `userBackstageManagement/roleChips.tsx` แล้ว import ไปใช้ทั้งใน `userBackstageEdit/AccessReachBand.tsx` และ `userBackstageEdit/RoleGrantList.tsx` ผู้ตรวจสอบที่ย้ายจากหน้ารายการไปหน้าของผู้ถือสิทธิ์คนหนึ่งจึงอ่านภาษาภาพเดียวกัน ไม่ใช่สองแบบที่ออกแบบแยกกัน

## 2. `UserBackstageManagement` — ทะเบียน (`/backstage/user-backstage`)

`DataTable` แบบ server-side (`serverSide`, `tableLayout="auto"`) มีสี่คอลัมน์ตามลำดับ: **User** (ไม่มี avatar — บรรทัดชื่อ/username บวกบรรทัดอีเมลที่ตัดข้อมูลซ้ำออกแล้ว, badge `Inactive` เมื่อเข้าเงื่อนไข), **Roles & scope** (`RoleChips` — จัดกลุ่ม assignment ตาม scope กลุ่มทั้งแพลตฟอร์มขึ้นก่อน แต่ละกลุ่มเขียนชื่อ scope ครั้งเดียวข้าง badge ของ role ไม่เขียนซ้ำต่อ badge), **Granted** (เวลาสัมพัทธ์ + tooltip เวลาแน่นอนของ assignment ที่*สร้างล่าสุด* บวกผู้ให้ grant นั้น — การระบุผู้ให้รายตัวมีเฉพาะบนหน้า detail), และคอลัมน์ row-actions (เมนู kebab: **Manage roles** ไม่นำทางไปหน้า detail; **Revoke all access** กั้นด้วย `<Can permission="user_backstage.manage">` เฉพาะผู้ถือสิทธิ์ที่มี role ให้เพิกถอน)

เหนือตาราง **`BackstageAccessSummary`** แสดงค่าสรุปทั้งทะเบียน ([Landing](/th/backstage/user-backstage) §3.1): จำนวนผู้ถือสิทธิ์ตัวใหญ่, แท่งสัดส่วนทั้งแพลตฟอร์ม/เฉพาะ cluster (เป็นของตกแต่ง — ทุกตัวเลขที่มันสื่อยังเขียนไว้ใน legend ข้างใต้ด้วย) และคำเตือนผู้ถือสิทธิ์ที่ไม่ active ที่กดแล้วใส่ filter ให้ทันที ช่อง legend ของทั้งแพลตฟอร์มก็กดได้เช่นกัน (สลับ filter `cluster_id: null`) ส่วนช่อง cluster-scoped เป็นแค่ตัวเลขนิ่ง ๆ โดยตั้งใจ — คอมเมนต์ในโค้ดอธิบายว่าทำไม: filter แบบ "cluster ไหนก็ได้" ต้องใช้ query `{ not: null }` ที่ backend ไม่เคยรับมาก่อน จึงเลือกให้เป็นตัวเลขที่อ่านตรงไปตรงมา ดีกว่าตัวควบคุมที่อาจกรองไม่ได้อะไรเลยแบบเงียบ ๆ

chrome มาตรฐานด้านล่างนั้น: ช่องค้นหาแบบ debounce (username/email), Filters sheet (สถานะ, role — ปุ่ม multi-select ที่ป้อนจาก `roleService.getAll()` แบบ best-effort ถ้าดึงไม่สำเร็จก็ตกไปใช้ role id ดิบ ๆ — และ scope, `ClusterPicker` ที่ปัก "Any scope" และ "Platform-wide" ไว้เหนือผลค้นหา cluster ฝั่ง server เรียงตามชื่อ ตั้งแต่ 2026-11, carmen-backstage `df14694d` หน้านี้ไม่โหลดรายการ cluster ทั้งหมดแล้ว และ chip ของ scope ค้นชื่อ cluster ที่เลือกจาก id), chip ของ filter ที่ใช้งานอยู่พร้อมลบทีละอันหรือลบทั้งหมด และ CSV export export เป็น**รายแถวต่อ assignment ไม่ใช่ต่อผู้ถือสิทธิ์** — ผู้ใช้ที่มีสาม role จะได้สามแถวใน CSV หนึ่งแถวต่อคู่ role/scope เพราะ "spreadsheet cell กรองหลาย role พร้อมกันไม่ได้" (คอมเมนต์ในโค้ดเอง) คอลัมน์คือ username, email, สถานะ, role, scope, เวลาที่มอบ, ผู้มอบ

**Grant Access** (ปุ่มใน header และปุ่มเรียกร้องใน empty state ทั้งคู่ `<Can permission="user_backstage.manage">`) เปิด `GrantAccessDialog`: ช่องค้นหาแบบ typeahead `UserPicker` (ค้นหาผ่าน `GET /api-system/user` กั้นด้วย `user.read` ฝั่ง backend — ดู [Permissions](/th/backstage/user-backstage/permissions) §3), checkbox list ของ role แพลตฟอร์ม และ scope เดียวที่ใช้ร่วมกัน (ทั้งแพลตฟอร์มหรือ cluster ที่ระบุ ซึ่งเลือกด้วย `ClusterPicker`) ใช้กับทุก role ที่ติ๊กพร้อมกันผ่าน `POST .../roles/bulk` 409 จาก role ที่มอบไปแล้วจะถูกจับคู่กลับไปยัง checkbox ของมันด้วยการเทียบ substring ง่าย ๆ กับข้อความ error (`roleOptions.filter(r => message.includes(r.name))`) แล้วทำเป็นสีแดง — เป็นความสะดวกด้าน display ไม่ใช่การตรวจสอบที่ backend ทำทีละ role จริง ๆ

**Revoke all access** ไม่มี bulk-revoke endpoint เฉพาะฝั่ง backend: มันคือ loop ฝั่ง client ที่เรียก `DELETE .../roles/:assignmentId` ทีละครั้ง แล้วรายงานตรง ๆ ว่า role ไหนล้มเหลวบ้าง ไม่ได้อ้างว่าสำเร็จทั้งหมด (`handleRevokeAll`, `UserBackstageManagement.tsx:244-258`) ความล้มเหลวบางส่วนจะเหลือให้ผู้ถือสิทธิ์มี role ที่ลบไม่สำเร็จติดอยู่ — หน้าจอแค่ดึงข้อมูลใหม่แล้วแสดงผลลัพธ์ ไม่ retry และไม่ rollback ตัวที่ลบสำเร็จไปแล้ว

## 3. `UserBackstageEdit` — แฟ้มรายบุคคล (`/backstage/user-backstage/:userId`)

เข้าถึงพร้อม `backTo="/backstage/user-backstage"` ใน header page header เองมีบรรทัด audit ของบัญชี (`normalizeAudit(userRecord)` — created/updated บน row `tb_user`) บวก badge `Inactive` เมื่อบัญชีถูกปิดใช้งาน และ badge "Email not verified" เมื่อ `email_verified_at` เป็น falsy ใน action slot ([Landing](/th/backstage/user-backstage) §3.3) — ทั้งสองเป็นข้อมูลอย่างเดียว ไม่ใช่ตัวควบคุม

ด้านล่าง header ตามลำดับ:

1. **แถบ error กลาง session** แสดงทุกครั้งที่การดึงข้อมูลบัญชี/role ล้มเหลว — ดู [Permissions](/th/backstage/user-backstage/permissions) §3 ว่าเกิดขึ้นเมื่อไหร่ ทำไม และหน้าที่เหลือหน้าตาเป็นอย่างไรเมื่อเกิดขึ้น
2. **คำเตือนผู้ถือสิทธิ์ที่ไม่ active** (`!isActive && roleAssignments.length > 0`) — เป็นคู่ระดับรายบุคคลของจำนวนที่ไม่ active ในหน้ารายการ มีไว้เฉพาะเพื่อให้ผู้ตรวจสอบที่เปิดหน้าคนนี้ตรง ๆ (ไม่ผ่านลิงก์คำเตือนของหน้ารายการ) ยังไม่พลาดมัน
3. **`AccessReachBand`** — พาดหัวของหน้า: "Reaches the entire platform" / "Reaches N cluster(s)" พร้อมชื่อ cluster / "No platform privilege" บวกจำนวน assignment รวม ใช้คำศัพท์ `ScopeRail` เดียวกับหน้ารายการ
4. **การ์ด "Roles & Scope"** — `RoleGrantList` จัดกลุ่ม assignment ตาม scope (ทั้งแพลตฟอร์มก่อน หัวข้อของกลุ่มทั้งแพลตฟอร์มเดี่ยว ๆ จะถูกซ่อนเพราะ reach band พูดไปแล้ว) แต่ละแถวแสดงชื่อ role, ใครมอบให้และเมื่อไหร่ในกรณีที่หาได้, badge เตือน "Self-granted" เมื่อผู้ให้ grant คือผู้ถือสิทธิ์เอง และปุ่ม **Remove** ต่อแถว (`<Can permission="user_backstage.manage">`) ตัวควบคุม **Add Role** บน header การ์ด (`AddRoleSheet` สิทธิ์เดียวกัน) เป็น side sheet ไม่ใช่แผงในหน้า — `<select>` ของ Role, `<select>` ของ Scope (Platform-wide / Specific cluster ตัวหลังจะเปิด `ClusterPicker` ที่ค้นหา cluster ฝั่ง server หน้ารายละเอียดแสดงชื่อ cluster ของผู้ถือสิทธิ์โดยค้นเฉพาะ id ที่ถูก assign ผ่าน `useHydratedOptions`) และปุ่ม Add/Cancel พร้อม `Ctrl/⌘+S`/`Escape` ผ่าน `useGlobalShortcuts` และตัวกันการนำทางออกทั้งที่ยังไม่บันทึก ที่คำนวณจาก "มีฟิลด์ไหนถูกแตะหรือยัง" (ไม่มี baseline ที่บันทึกไว้ให้เทียบ เพราะไม่มีอะไรกำลังถูกแก้ไข — มันคือฟอร์มสร้างครั้งเดียว)
5. **`MembershipCard`** — ผู้ถือสิทธิ์อยู่ตรงไหนใน tenant tree (cluster และ business unit พร้อม badge active/inactive) ระบุชัดเจนว่า "ไม่ใช่สิทธิ์ระดับแพลตฟอร์ม" — มีไว้ให้ผู้ตรวจสอบเช็คได้ว่า grant ที่ scope เป็น cluster ตรงกับที่คนนั้นทำงานจริงหรือไม่ ไม่ได้มีไว้ซ้ำกับ reach band

**ที่มาของ grant เป็น best-effort และระบุไว้ชัดเจนเมื่อหาไม่ได้** endpoint role ต่อผู้ใช้ (`GET .../roles`) ไม่คืนผู้กระทำ/เวลาต่อ assignment เลย สิ่งนั้นมาจาก endpoint รายการทะเบียนที่มี audit enrichment เท่านั้น `UserBackstageEdit` จะ query ทะเบียนซ้ำด้วยอีเมล/username ของผู้ถือสิทธิ์เอง (`loadProvenance` จับคู่ด้วย `user_id` ไม่เคยใช้ตำแหน่งผลการค้นหา) เพื่อเติมข้อมูลนี้เท่านั้น ความล้มเหลวตรงนี้ไม่ร้ายแรงและทุกแถวจะตกไปใช้บรรทัด "Grant history unavailable" ตรง ๆ แทนที่จะเป็นช่องว่าง เพื่อไม่ให้ grant ที่ไม่มีข้อมูล enrichment ถูกเข้าใจผิดว่าระบุแล้วว่าไม่มีใครมอบ

## 4. e2e suite: แก้ให้ตรงกับ UI นี้แล้ว เหลือความคาดหวังที่ล้าสมัยหนึ่งจุด

`../carmen-backstage-e2e/tests/user-platform/` มีสอง spec คือ `user-platform-list.spec.ts` และ `user-platform-config.spec.ts` ขับด้วย page object `pages/UserPlatformManagementPage.ts` และ `pages/UserPlatformEditPage.ts` (ชื่อ `user-platform` คือชื่อไฟล์จริง ไม่มีไฟล์ใดใน suite ชื่อ `user-backstage-*`) ณ HEAD `3170834` (แก้ไฟล์เหล่านี้ล่าสุดที่ `b3d56a4`, 2026-11-05) suite ชี้ไปที่ path ปัจจุบันแล้ว: `/backstage/user-backstage` ชื่อหน้า "Backstage Users"

helper สองตัวที่เสียตามที่ revision ก่อนของหน้านี้บันทึกไว้ ถูกแก้แล้วใน e2e commit `6ee8567` (2026-09-18, "follow the user-platform page off its old markup"):

| Helper | ก่อน `6ee8567` | ตอนนี้ |
|---|---|---|
| `openUser` / `openFirstNonLoginUser` | คลิก `row.locator('button').first()` ซึ่งปัจจุบันจะเปิดเมนู row-actions | คลิกลิงก์ username `a[href*="/backstage/user-backstage/"]` |
| `addPanel` (Add Role) | แผงในหน้า `div.rounded-md.border.p-3.space-y-3` ที่ไม่มีอยู่แล้ว | `page.getByRole('dialog')` คือ `AddRoleSheet`; Role คือ `<select>` ตัวแรกในนั้น Scope คือตัวที่สอง |

สิ่งที่ยังล้าสมัย:

- **"No Add button by design"** annotation และคอมเมนต์ของ list spec รวมถึง doc-comment หัวไฟล์ของ page object ยังบอกว่าหน้านี้ไม่มีปุ่ม Add แต่ source ปัจจุบันมีปุ่ม **Grant Access** (§2) ที่กั้นด้วย `<Can permission="user_backstage.manage">` และ suite ล็อกอินเป็น super admin ซึ่งผ่าน `<Can>` ทุกตัว เทสไม่ได้ assert ว่าปุ่มไม่มี จึงไม่ตก มีแค่ความคาดหวังที่เขียนไว้ที่ผิด
- **doc-comment หัวไฟล์** `UserPlatformManagementPage.ts` ยังบอกว่าแถวนำทาง "via a BUTTON" และ `UserPlatformEditPage.ts` ยังอธิบายแผงในหน้า โค้ดใต้คอมเมนต์ถูกแก้แล้ว แต่คอมเมนต์ไม่ได้แก้
- **ไม่ได้ทดสอบ scope แบบ cluster** `assignFirstAvailableRole()` ปล่อย Scope เป็นค่าเริ่มต้น (platform-wide) จึงไม่มีอะไรใน suite แตะ `ClusterPicker` ที่การให้สิทธิ์ระดับ cluster ใช้ (§3)

ภายใต้ข้อแม้เหล่านี้ suite ใช้เป็นหลักฐานได้สำหรับส่วนประกอบของหน้ารายการ การนำทางจากแถว และการเพิ่ม/ลบ role แบบ platform-wide ในหน้ารายละเอียด ข้อความในหน้านี้และ [Permissions](/th/backstage/user-backstage/permissions) ยังอ้างจาก implementation ของ `../carmen-backstage`/`../carmen-turborepo-backend` โดยตรง

## 5. แหล่งอ้างอิง

path ทั้งหมดด้านล่างคือ `../carmen-backstage` (HEAD `157a65e`) ยกเว้นที่ขึ้นต้นด้วย `../carmen-turborepo-backend` (HEAD `937cf5ac4`) หรือ `../carmen-backstage-e2e` (HEAD `a8e3b31`) §2-§4 ตรวจซ้ำเมื่อ 2026-12-02 กับ carmen-backstage `d0ee59d1` และ carmen-backstage-e2e `3170834`

- `src/pages/UserBackstageManagement.tsx` (commit `fc690cb`) — หน้ารายการ คอลัมน์ filter export loop revoke-all (บรรทัด 244-258)
- `src/pages/userBackstageManagement/{BackstageAccessSummary,roleChips,GrantAccessDialog}.tsx` — แถบสรุป, `ScopeRail`/`RoleChips`, dialog มอบสิทธิ์
- `src/pages/UserBackstageEdit.tsx` (commit `f6e91c9`) — หน้า detail, badge ใน header, แถบ error/คำเตือน
- `src/pages/userBackstageEdit/{AccessReachBand,RoleGrantList,MembershipCard,AddRoleSheet}.tsx` — reach band, รายการ grant พร้อมที่มา, การ์ด membership, sheet เพิ่ม role
- `src/components/ui/data-table.tsx:181-230,325-395` — โครงสร้างแถว/คอลัมน์ที่ใช้อ้างอิงใน §4 เพื่อยืนยันว่า element ไหนเป็น `<button>` จริง
- `src/components/Can.tsx`, `src/context/AuthContext.tsx:354-358`, `src/utils/permissions.ts:56` — พฤติกรรม render-nothing-on-false ของ `<Can>` และทางลัด super-admin ที่อ้างใน §4
- `../carmen-turborepo-backend/apps/micro-business/src/authen/user_backstage_role/user_backstage_role.service.ts` — `assign`/`assignBulk`/`remove` ที่หนุนหลังทุกการเขียนบนทั้งสองหน้าจอ
- `../carmen-backstage-e2e/tests/user-platform/{user-platform-list,user-platform-config}.spec.ts`, `pages/UserPlatform{ManagementPage,EditPage}.ts` — suite ที่กล่าวใน §4 (แก้แล้วใน `6ee8567`); `src/components/ClusterPicker.tsx`, `src/hooks/{useClusterSearch,useHydratedOptions}.ts` — ตัวเลือก cluster (§2, §3)

**Cross-links:** [ผู้ใช้แพลตฟอร์ม (landing)](/th/backstage/user-backstage) &nbsp;·&nbsp; [Permissions](/th/backstage/user-backstage/permissions) &nbsp;·&nbsp; [Users](/th/backstage/users) &nbsp;·&nbsp; [Backstage Roles](/th/backstage/rbac)
