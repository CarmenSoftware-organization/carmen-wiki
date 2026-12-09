---
title: Dashboard
description: หน้า home hub ของผู้ใช้ที่ signed-in (/dashboard) — แถบสิ่งที่ต้องดูแล (subscription หมดอายุ/ใกล้หมด, intake ที่รอ, โควตา BU), activity stream รวม 6 โดเมน และแถบจำนวน Fleet ไม่มี requiredPermission ของตัวเอง
published: true
date: 2026-12-09T13:00:00.000Z
tags: backstage/dashboard, carmen-software
editor: markdown
dateCreated: 2026-07-29T09:46:00.000Z
---

# Dashboard

> **At a Glance**
> **หน้าจอ:** `Dashboard` (`/dashboard`) &nbsp;·&nbsp; **การเข้าถึง:** authenticated เท่านั้น — route ไม่มี `requiredPermission` **และไม่มีคีย์ `feature`** (แถว nav เดียวใน `backstageNav.ts` ที่ไม่มีทั้งสอง) เหมือนกับ [Profile](/th/backstage/profile) จึงเห็นได้/เข้าถึงได้เสมอไม่ว่าจะมีสิทธิ์หรือสถานะ feature-flag อย่างไร &nbsp;·&nbsp; **Sidebar:** รายการ nav บนสุด ไม่ถูก gate อยู่เหนือทุกกลุ่ม `groupKey` (Organization, License Management, Content, Analytics, Scheduling, Backstage, AI, Database — ดู §4) &nbsp;·&nbsp; **เนื้อหา:** **แถบสิ่งที่ต้องดูแล (attention band)** (subscription ที่หมดอายุและใกล้หมด, license intake ที่รอ, cluster ที่โควตา BU ใกล้หมด — แต่ละตัวแสดงเฉพาะกับ session ที่เปิดหน้าปลายทางได้), activity stream รวมทั่ว 6 โดเมน และแถบจำนวน active/total ชื่อ **Fleet** แบบ sticky โดยมีเวลา "Updated" และปุ่ม Refresh ที่ header &nbsp;·&nbsp; **เข้าถึงจาก:** redirect หลัง login (จาก [Landing](/th/backstage/landing) หรือ Login), สัญลักษณ์แบรนด์ใน sidebar, หรือรายการ nav "Dashboard" เอง — แม้ว่า cluster admin แบบ membership-only ที่มาถึงหน้านี้จะถูกส่งต่อไปที่ `/cluster-admin` ทันที (§5)

![Dashboard screen](/screenshots/backstage/dashboard/index.png)

## 1. ภาพรวม

Dashboard คือหน้าจอแรกที่ session ที่มี platform authority และ signed-in ไปถึง: ทั้ง [Landing](/th/backstage/landing) และหน้า Login จะ redirect session ที่ authenticated อยู่แล้วไปยัง `/dashboard` แบบไม่มีเงื่อนไข และ — สำหรับ session ที่มี platform authority — สัญลักษณ์แบรนด์ของ sidebar (โลโก้ + wordmark "Carmen BLUE Backstage") ลิงก์กลับมาที่นี่จากทุกที่ในแอป สัญลักษณ์แบรนด์ของ cluster admin แบบ membership-only กลับชี้ไปที่หน้าคลัสเตอร์ของตัวเอง (`/cluster-admin/:clusterId/cluster`) แทน และ `PrivateRoute` จะส่ง session เดียวกันนั้นไปที่ `/cluster-admin` ทันทีถ้ามาถึง `/dashboard` ไม่ว่าจะมาทางไหน (§5) — การ redirect จาก Landing/Login ไม่มีเงื่อนไขก็จริง แต่การมาถึงที่นี่ไม่ใช่จุดจบของเรื่องสำหรับทุก session ต่างจากทุกหน้าจอโมดูลที่บันทึกไว้ในที่อื่นของ book นี้ Dashboard อ่านข้าม module แทนที่จะเป็นเจ้าของ module ใดโมดูลหนึ่ง — หน้าที่ทั้งหมดของมันคือตอบคำถาม "อะไรต้องดูแล อะไรเปลี่ยนไปบ้าง และ fleet ใหญ่แค่ไหน" โดยไม่ต้อง navigate ไปไหนเลย

ใต้ header ของหน้า (ซึ่งมีเวลา **Updated `<time>`** บอกความสดของข้อมูล และปุ่ม **Refresh** ที่โหลดทั้งสามส่วนใหม่) หน้านี้มี **Attention band** อยู่บนสุด (§1.1) และสองส่วนใต้มัน: **Activity Stream** ทางซ้าย (timeline รวม, filter ได้, จัดกลุ่มตามวัน ของ event ล่าสุด create/update/publish ทั่ว 6 โดเมน) และ **Counts Rail** ทางขวา (การ์ดแบบ sticky ชื่อ **"Fleet"** — เปลี่ยนจาก "Estate" — แสดงจำนวน active/total ของแต่ละโดเมน แต่ละแถวลิงก์ตรงไปหน้ารายการของโดเมนนั้น) ทั้งสามส่วนโหลดอิสระและ fail อิสระต่อกัน: โดเมนที่ช้าหรือ error ไม่บล็อกส่วนอื่น และโดเมนที่ล้มเหลวตอนนี้จะถูก**ทำเครื่องหมาย**ไว้ในที่ แทนที่จะหายไปหรือทำให้ทั้งส่วนว่างเปล่า (§2, §3)

### 1.1 Attention band และความสดของข้อมูล (ใหม่ 2026-11)

`AttentionBand` (`src/pages/dashboard/AttentionBand.tsx`) ตอบคำถาม "วันนี้มีอะไรต้องมีคนดูแล" เหนือทุกอย่างในหน้า มีตัวนับได้สูงสุดสี่ตัว แต่ละตัวถูกสร้างเฉพาะเมื่อ session ถือ permission **และ** feature flag ของหน้าที่มันลิงก์ไป เพราะ request สรุปที่ยิงโดยไม่มี permission จะได้ 401 และ interceptor จะ sign ผู้ใช้ออก (คอมเมนต์ในซอร์ส `Dashboard.tsx`):

| ตัวนับ | แสดงเมื่อ | การเรียกที่ใช้ | ลิงก์ไป |
|---|---|---|---|
| N subscriptions expired | `subscription.read` และ flag `licenses` เป็น `active` | `subscriptionService.getSummary()` → `expired` | `/licenses?tab=subscription&filter=expired` |
| N subscriptions expiring soon | เหมือนข้างบน | เหมือนข้างบน → `expiring_soon` | `/licenses?tab=subscription&filter=expiring` |
| N license intakes pending | `subscription.read` และ flag `license_intakes` เป็น `active` | `licenseIntakeService.getSummary()` → `pending` | `/license-intakes?filter=pending` |
| N clusters with BU quota expiring | `cluster.read` และ flag `clusters` เป็น `active` | `clusterService.getFleetSummary()` → `expiring_soon` | `/clusters?filter=quota-expiring` |

พฤติกรรมที่ผู้ทดสอบตรวจได้:

- session ที่ไม่เข้าเงื่อนไขของตัวนับใดเลยจะไม่เห็นแถบนี้เลย
- วาดเฉพาะตัวนับที่ไม่เป็นศูนย์ เป็นกล่องที่กดลิงก์ได้: expired เป็นสีแดง, expiring และ quota เป็นสีเหลืองอำพัน, intakes เป็นสีน้ำเงิน สีอยู่ที่กล่อง ไม่ใช่ที่ตัวเลข
- เมื่อทุกการตรวจคืนค่าศูนย์ แถบจะยุบเหลือบรรทัดเดียว **"No license issues · checked subscriptions, license intakes, BU quotas"** ซึ่งระบุเฉพาะส่วนที่ session นี้ตรวจจริง
- การตรวจที่ล้มเหลว (หรือ summary ที่ไม่มีฟิลด์นั้น) แสดงเป็น **"couldn't check"** พร้อมไอคอนเตือน และทำให้บรรทัด all-clear ไม่แสดง เพราะความล้มเหลวไม่ใช่ศูนย์
- หน้ารายการปลายทางอ่าน filter ที่ส่งต่อมาจาก URL (`?filter=`) ดู [Licenses](/th/backstage/licenses/ui-screens), [License Intakes](/th/backstage/license-intakes) และ [Clusters](/th/backstage/clusters/ui-screens)

เวลา **Updated `<time>`** ที่ header ถูกตั้งทุกครั้งที่ count หรือ activity กลับมา **Refresh** โหลดแถบ, rail และ stream ใหม่พร้อมกัน และถูก disable พร้อม spinner ระหว่างที่ส่วนใดยังโหลดอยู่ การกลับมาที่แท็บหลังผ่านไปเกิน 60 วินาทีจะโหลดทุกอย่างใหม่ด้วย (`visibilitychange`, `STALE_MS = 60_000`) เพื่อไม่ให้ภาพเก่าถูกแสดงเหมือนเป็นปัจจุบัน

## 2. Activity Stream

หกโดเมนป้อนเข้า stream ตามลำดับตายตัวนี้: **Clusters, Business Units, Users, Applications, News, Report Templates** สำหรับแต่ละโดเมน หน้านี้ fetch 8 record ที่ update ล่าสุดที่ไม่ถูกลบ (`sort: 'updated_at:desc'`, `perpage: 8`) ผ่านการเรียก service `getAll` ของโดเมนนั้นเอง — การเรียกเดียวกับที่หน้ารายการของโดเมนนั้นใช้ ไม่ใช่ endpoint activity เฉพาะ ทั้งหกการเรียกทำงานพร้อมกันผ่าน `Promise.allSettled`; โดเมนที่ fetch ล้มเหลวจะถูกรายงานใน `failedDomains` และ stream จะแสดงข้อความเหนือ timeline — **"Couldn't load {domains}. The stream below is missing their changes."** — เพื่อไม่ให้ stream ที่ขาดบางส่วนถูกมองว่าครบ (เปลี่ยนเมื่อ 2026-11; ก่อนหน้านั้นโดเมนจะถูกตัดออกแบบเงียบ ๆ) ดู §5 ว่านี่หมายถึงอะไรสำหรับ session สิทธิ์ต่ำ ทุก record ที่ได้กลับมาจะถูก normalize (รองรับทั้งรูปแบบ flat `updated_at`/`updated_by_name` และรูปแบบ nested `audit.updated.{at,name}` ของ API), จัดประเภทเป็น **created** (`created_at` กับ timestamp "at" ที่ได้ผลเท่ากัน), **updated** (ต่างกัน), หรือ **published** (เฉพาะโดเมน News เมื่อ `status === 'published'` แทนที่การอนุมาน created/updated) — จากนั้น item ของทุกโดเมนจะถูก merge เรียงจากใหม่ไปเก่า และ cap ที่ 15 รายการรวม

Timeline ที่ render จัดกลุ่มตามวัน (แถว header วันแบบ sticky) และแต่ละแถวแสดงจุดสีตาม verb (เขียว = created, น้ำเงิน = updated, เหลือง = published), timestamp แบบสัมพัทธ์/นาฬิกา, ชื่อ record (บวก code ถ้าโดเมนมี), label โดเมน, และ — เมื่อทราบ — ใครเป็นคนแก้ไข ทั้งแถวลิงก์ไปหน้า edit ของ record นั้น แถวของ filter chip ("All" บวกหนึ่งอันต่อโดเมน แต่ละอันแสดงจำนวนของโดเมนนั้นภายในหน้าต่าง 15 รายการปัจจุบัน) ให้ผู้ดูจำกัด timeline ให้เหลือโดเมนเดียวได้ฝั่ง client

**รวบ bulk run (ใหม่ 2026-11)** `foldRuns()` ยุบแถวที่ติดกันตั้งแต่สามแถวขึ้นไปที่มีโดเมน, verb, ผู้ทำ และนาทีเดียวกัน ให้เหลือแถวเดียวที่กางออกได้ (`aria-expanded`) เพื่อไม่ให้งาน batch เช่น seed หรือการบันทึก template ซ้ำ เต็มหน้าจอแรก สองแถวที่ตรงกันยังแยกกันอยู่

มีสามสถานะนอกเหนือจาก timeline ที่มีข้อมูล: skeleton 5 แถวระหว่างโหลด; ข้อความ empty-state ("Nothing changed here yet" / "When you create or edit anything, it shows up in this stream.") เมื่อทุกโดเมนโหลดสำเร็จแต่ merge ว่าง; และ `FetchErrorState` พร้อมปุ่ม Retry **ตอนนี้สถานะ error ไปถึงได้แล้ว:** `fetchActivity()` throw error แรกซ้ำเมื่อ**ทั้งหก**โดเมนล้มเหลว ความล้มเหลวทั้งหมดจึงไม่ดูเหมือนวันที่เงียบอีกต่อไป ความล้มเหลวบางส่วนจะเก็บโดเมนที่โหลดได้ไว้และแสดงข้อความข้างต้น การ retry ที่สำเร็จหลัง error จะแสดง toast "reloaded"

## 3. Counts Rail

หกโดเมนเดียวกัน (ลำดับเดียวกัน) แต่ละอันมีส่วนร่วมด้วยจำนวน **active** และจำนวน **total** คำนวณจากการเรียก `getAll` สองครั้งต่อโดเมน (`perpage: 1`) พร้อม filter `advance` — หนึ่งแบบไม่ filter (แต่ไม่รวมที่ถูกลบ) หนึ่งแบบ filter เพิ่มด้วย predicate "active" ของโดเมนนั้นเอง: `is_active: true` สำหรับ Clusters/Business Units/Users/Applications/Report Templates, `status: 'published'` สำหรับ News หัวของ rail คือ **"Fleet"** (เปลี่ยนจาก "Estate" เมื่อ 2026-11) และ**ไม่มียอดรวมใหญ่อีกต่อไป**: ผลรวม "Estate … records governed" เดิมถูกเอาออก เพราะผลรวมของ cluster, ผู้ใช้ และข่าว ไม่ใช่ตัวเลขที่ใครเอาไปทำอะไรต่อได้ (doc comment ของ `CountsRail.tsx`) มีแถว legend เล็ก ๆ ("Domain" / "Active / total") อยู่เหนือแถวข้อมูล และแถว News มีคำว่า "published" กำกับเพราะตัวเลขแรกนับข่าวที่ publish ไม่ใช่ที่ active แต่ละแถวแสดง `active / total` แบบ monospace และลิงก์ไปหน้ารายการของโดเมนนั้น

**ความล้มเหลวเป็นรายแถวแล้ว** โดเมนที่คู่การเรียกนับจำนวนล้มเหลวจะถูกทำเครื่องหมาย **"unavailable"** พร้อมไอคอนเตือนในแถวของตัวเอง โดเมนที่โหลดได้ยังคงแสดงตัวเลข และมีบรรทัดท้ายการ์ด "Couldn't load {domains}." พร้อมลิงก์ "Try again" เฉพาะเมื่อ**ทั้งหก**โดเมนล้มเหลวเท่านั้น rail ทั้งการ์ดจึงเปลี่ยนเป็น `FetchErrorState` ("Couldn't load fleet counts.") พร้อมปุ่ม Retry (ก่อน 2026-11 โดเมนใดโดเมนหนึ่งล้มเหลวก็ทำให้ทั้ง rail เป็นสถานะ error)

## 4. สิ่งที่ไม่มีบน Dashboard

`ACTIVITY_SOURCES` (หกโดเมนที่ระบุใน §2) ไม่ได้เพิ่มขึ้นเลยตั้งแต่โมดูลนี้ถูกสร้าง — ทุกแถวอื่นในรายการ navigation จริงของ sidebar คือ `ALL_BACKSTAGE_NAV_ITEMS` ใน `backstageNav.ts` ขาดหายจาก stream และ rail ข้อยกเว้นเดียวคือ attention band (§1.1) ซึ่งแสดง**เฉพาะจำนวน**ของ subscription (จาก Licenses), license intake ที่รอ และ cluster ที่โควตา BU ใกล้หมด — ไม่เคยแสดง activity ของส่วนเหล่านั้น รายการนั้นเติบโตขึ้นมากตั้งแต่หน้านี้ sync ครั้งล่าสุด (หลายแถวด้านล่างเป็นโมดูลที่เพิ่มหลัง 2026-07-29) ช่องว่างจึงกว้างกว่าที่อ่านจากหน้านี้ครั้งแรก:

| `groupKey` | รายการ sidebar ที่ไม่มีบน Dashboard |
|---|---|
| `navGroup.organization` | Tenant Migrations, Tenant Seed Data, Data Import, Customers (อีกสามแถวในกลุ่มนี้ — Clusters, Business Units, Users — *มี* ครอบคลุมแล้ว) |
| `navGroup.licenseManagement` | License Modules, License Features, Storage Usage — และ Licenses กับ License Intakes ยกเว้นจำนวนใน attention band (§1.1) |
| `navGroup.content` | Form Groups, Dashboard Templates, Broadcasts (Report Templates และ News อีกสองแถวของกลุ่ม *มี* ครอบคลุมแล้ว) |
| `navGroup.analytics` | Usage Analytics, Activity Events — ทั้งกลุ่ม |
| `navGroup.scheduling` | Scheduled Jobs — ทั้งกลุ่ม |
| `navGroup.backstage` | Backstage Config, Email Settings, Backstage Roles, Backstage Users, Super Admins, Feature Flags (Applications อีกแถวของกลุ่ม *มี* ครอบคลุมแล้ว) |
| `navGroup.ai` | Purchase Request AI Providers — ทั้งกลุ่ม |
| `navGroup.database` | Backstage Migrations, SQL Workbench, DB Objects (all BUs), Database Pools — ทั้งกลุ่ม |

นอกเหนือจากนี้ยังมี persona **cluster-admin** (`/cluster-admin/...`) ที่ Dashboard เข้าไม่ถึงเลย เพราะไม่ได้อยู่ใน `ALL_BACKSTAGE_NAV_ITEMS` เลยด้วยซ้ำ และไม่มีหน้า landing แบบ Dashboard เป็นของตัวเอง

Broadcasts ควรได้รับการแก้ไขเฉพาะ: หน้านี้เคยบอกว่า "ไม่มี endpoint list เลย" ซึ่งเป็นจริงตอนที่ Broadcasts ยังเป็นหน้าจอ compose แบบ fire-and-forget อย่างเดียว แต่ไม่จริงอีกต่อไปแล้ว — `broadcastService.getAll()` (`GET /api/notifications/broadcasts`) มีอยู่มาตั้งแต่การออกแบบ notification ใหม่เมื่อ 2026-08-10/11 ที่ให้ Broadcasts มีพื้นผิว list/edit สำหรับแอดมินเป็นของตัวเอง (ดู [Broadcasts](/th/backstage/broadcasts)) `ACTIVITY_SOURCES` ของ Dashboard เพียงแต่ยังไม่ถูกอัปเดตให้เพิ่มมันเป็นโดเมนที่เจ็ด — เป็นช่องว่างจริงตอนนี้ ไม่ใช่ข้อจำกัดเชิงสถาปัตยกรรมอีกต่อไป Form Groups เป็นมุมมองหนึ่งของทรัพยากร Report Templates มาตั้งแต่แรก ไม่ใช่โดเมนของตัวเอง การขาดหายจึงเป็นการออกแบบ ไม่ใช่ช่องว่าง ไม่มีข้อใดในรายการเหล่านี้ปรากฏที่ Activity Stream หรือ Counts Rail เลย — การเปลี่ยน role, การให้สิทธิ์ super-admin, tenant migration, cronjob หรือ default ของ form-group จะไม่ปรากฏบนหน้านี้ไม่ว่าจะเพิ่งเกิดขึ้นแค่ไหนก็ตาม

## 5. บทบาทและ Persona

route `/dashboard` ถูกห่อด้วย `<PrivateRoute>` เปล่า ๆ ไม่มี prop `requiredPermission` และไม่มี prop `feature` — การห่อแบบเปล่า ๆ เดียวกับที่ route `/profile` ฝั่ง platform ของ [Profile](/th/backstage/profile) ได้รับ "การ authenticate เป็น gate เดียว" ไม่ใช่เรื่องทั้งหมด: `PrivateRoute` (`src/components/PrivateRoute.tsx`) มี branch การตัดสินใจ Backstage-authority/cluster-admin ที่ทำงานทุก route ที่มันคุม ไม่ว่าจะ gate หรือไม่ก็ตาม เมื่อ `effectivePermissions` resolve แล้ว session ที่ไม่มี platform authority จะไม่ถูก render ที่นี่เลย — ถ้ามี cluster-admin scope อย่างน้อยหนึ่งคลัสเตอร์ (`hasClusterAdminScope`) จะถูก redirect ไป `/cluster-admin` แทน (`PrivateRoute.tsx:74-75`); session ที่ไม่มีทั้ง platform authority และ cluster-admin scope จะ fall through และยัง render หน้านี้อยู่ดี ซึ่งเป็นข้อยกเว้นที่ตั้งใจไว้เพื่อไม่ให้แอดมินคนแรก (bootstrap) ของการติดตั้งใหม่ถูกล็อกออกจาก `/dashboard` ระหว่างที่การตรวจนับ super-admin ของตัวเองยังทำงานไม่เสร็จ กล่าวอีกอย่างคือ: การมาถึง `/dashboard` ได้เลยก็หมายความแล้วว่ามี platform authority (หรืออยู่ในช่วง bootstrap แคบ ๆ นั้น) — cluster admin แบบ membership-only จะไม่มีวันเห็นหน้านี้เลย เพราะถูก guard ส่งออกไปเอง ไม่ใช่เพราะ Dashboard เช็คอะไร ไม่มี gate `<Can>` ใด ๆ ภายในหน้านี้เลย นอกเหนือจาก guard นั้น การเข้าถึงเนื้อหาของแต่ละส่วนเป็นแบบทางอ้อม: การเรียก `getAll` ทั้งหกครั้งข้างต้นยังผ่านการตรวจสอบ permission ฝั่ง backend ของโดเมนนั้นเองอยู่ ดังนั้น session ที่ขาด (ตัวอย่างเช่น) `report_template.read` จะทำให้การ fetch Report Templates ล้มเหลวที่ API แล้วโดเมนนั้นจะถูกระบุในข้อความ "Couldn't load …" ของ stream และถูกทำเครื่องหมาย "unavailable" ใน rail (§2/§3) แทนที่จะหายไปเหมือนก่อน 2026-11 สำหรับหกโดเมนนี้ Dashboard ไม่ได้เช็ค `hasPermission` เอง มันสืบทอดสิ่งที่ endpoint list ของแต่ละโดเมนบังคับใช้ attention band ต่างออกไป: มัน**เช็ค** `hasPermission` (และ feature flag) ก่อนยิง request สรุปแต่ละตัว (§1.1) ดังนั้น session ที่ไม่มี `subscription.read` หรือ `cluster.read` จะได้ตัวนับน้อยลงเท่านั้น ไม่ใช่ตัวนับที่ล้มเหลว

**กลับไปหน้าเดิมหลัง sign-in (ตั้งแต่ 2026-10-26, `254a5121`)** การเข้าชม route ที่ถูก guard ตอนยังไม่ได้ sign-in ไม่ได้แค่ตกไปที่ `/login` อีกแล้ว: `PrivateRoute` ส่งเบราว์เซอร์ไป `/login?next=<path+query+hash>` (`loginPathFor()` ใน `src/utils/resolveNextPath.ts`, `PrivateRoute.tsx:59`) และ Login ส่งผู้ใช้กลับไปที่นั่นหลัง sign-in แทนที่จะไป `/dashboard` เสมอ `/dashboard` เป็นเพียง fallback เมื่อไม่มี `next` หรือไม่ผ่านตัวป้องกัน open-redirect (`resolveNextPath` รับเฉพาะ path แบบ relative ที่ same-origin) หน้า public (`/`, `/login`, `/login/callback`, `/changelog`) ไม่เคยได้ `next` การขาด permission ยัง render `<Forbidden />` ในที่เดิม และ session ที่ไม่มี Backstage authority ยังไป `/cluster-admin`

## 6. โมดูลที่เกี่ยวข้อง

- [Landing](/th/backstage/landing) — หน้าสาธารณะที่ redirect session ที่ authenticated แล้วมาที่นี่ทันที; ยังเป็นหน้าที่ดัชนี "Inside the console" แบบ hardcode ของตัวเองควรจะแสดงโมดูลเดียวกับที่ sidebar แสดง (ดู Overview ของหน้านั้นสำหรับความคลาดเคลื่อนที่ยืนยันแล้วระหว่างสองสิ่งนี้)
- [Profile](/th/backstage/profile) — อีก route หนึ่งที่ gate ด้วย `<PrivateRoute>` เปล่า ๆ ไม่มีข้อกำหนด permission และ component เดียวที่เข้าถึงได้ทั้งจากฝั่ง platform และ persona cluster-admin แยกต่างหากที่อธิบายด้านล่าง
- [Clusters](/th/backstage/clusters), [Business Units](/th/backstage/business-units), [Users](/th/backstage/users), [Applications](/th/backstage/applications), [News](/th/backstage/news), [Report Templates](/th/backstage/report-templates) — หกโดเมนที่ Activity Stream และ Counts Rail อ่านข้อมูลมา
- [ผู้ดูแลคลัสเตอร์ (Cluster Admin)](/th/backstage/cluster-admin) — persona แยกต่างหากที่ไม่มี dashboard ของตัวเอง ซึ่ง cluster admin แบบ membership-only ถูก redirect เข้าไปแทนหน้านี้ (§5) [Permissions](/th/backstage/cluster-admin/permissions) §4 กรณีพิเศษที่ 9 ของโมดูลนั้นบันทึกกลไก redirect เดียวกันนี้ไว้จากอีกฝั่งหนึ่งแล้ว

## 7. แหล่งข้อมูลอ้างอิง

- `../carmen-backstage/src/pages/Dashboard.tsx` — หน้า: การโหลด count และ activity แบบขนาน, layout
- `../carmen-backstage/src/pages/dashboard/activity.ts` — `ACTIVITY_SOURCES` (หกโดเมนตามลำดับที่แสดง), `fetchActivity`, `toActivityItem`, `deriveVerb`, `mergeAndSort`, `foldRuns`
- `../carmen-backstage/src/pages/dashboard/ActivityStream.tsx` — filter chip, การจัดกลุ่มตามวัน, การ render timeline, state loading/error/empty
- `../carmen-backstage/src/pages/dashboard/CountsRail.tsx` — rail "Fleet", แถว active/total ต่อโดเมน และความล้มเหลวรายแถว
- `../carmen-backstage/src/pages/dashboard/AttentionBand.tsx` — attention band, บรรทัด all-clear และสถานะ "couldn't check" (§1.1)
- `../carmen-backstage/src/pages/dashboard/activity.ts` `foldRuns()` และ `failedDomains` ของ `fetchActivity()` — การรวบ bulk run และการรายงานความล้มเหลวบางส่วน (§2)
- ตรวจซ้ำกับ `carmen-backstage` `d0ee59d1` (2026-12-02)
- `../carmen-backstage/src/App.tsx:107-114` — `<PrivateRoute>` เปล่า ๆ (ไม่มี `requiredPermission`, ไม่มี `feature`) บน `/dashboard`
- `../carmen-backstage/src/components/PrivateRoute.tsx:62-83` — branch การตัดสินใจ Backstage-authority/cluster-admin ที่อธิบายใน §5 (`effectivePermissions`, `hasClusterAdminScope`, การ redirect ไป `/cluster-admin`, และ fall-through ของแอดมิน bootstrap)
- `../carmen-backstage/src/components/nav/backstageNav.ts` — `ALL_BACKSTAGE_NAV_ITEMS` รายการ sidebar จริงที่ §4 ใช้เทียบ แถว `/dashboard` ที่ไม่ถูก gate และไม่มี feature อยู่นอกทุกกลุ่ม `groupKey` `Layout.tsx` เองไม่ได้กำหนดแถว nav แล้ว — มันแค่เรียก `buildBackstageNav()` (`Layout.tsx:105`) และคำนวณปลายทางของสัญลักษณ์แบรนด์ (`Layout.tsx:109`, `hasBackstageAuthority ? '/dashboard' : '/cluster-admin'` — ดังนั้นกรอบ "เข้าถึงได้จากทุกที่" ใน §1 จะเป็นจริงเฉพาะ session ที่มี platform authority)

## 8. หน้าในโมดูลนี้

โมดูลนี้เป็นหน้าเดียว ดู [ดัชนี Backstage book](/th/backstage)
