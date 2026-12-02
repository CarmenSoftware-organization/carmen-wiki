---
title: ประเภทอาหาร (Cuisine Type)
description: แคตตาล็อกประเภทอาหาร — label ตามภูมิภาค/สไตล์ที่ใช้กับสูตรอาหารสำหรับการแบ่งกลุ่มเมนู (ไทย อิตาเลียน ฝรั่งเศส ฟิวชัน ฯลฯ)
published: true
date: '2026-12-02T10:30:00.000Z'
tags: recipe, cuisine, taxonomy, carmen-software
editor: markdown
dateCreated: 2026-05-16T15:00:00.000Z
---

# ประเภทอาหาร (Cuisine Type)

> **At a Glance**
> **เจ้าของ:** Chef / Product Admin &nbsp;·&nbsp; **ตาราง:** `tb_recipe_cuisines` &nbsp;·&nbsp; **รูปทรง:** list แบน ผูกกับ enum `region` 6 ค่า &nbsp;·&nbsp; **ใช้โดย:** ส่วนหัวของ [recipe](/th/inventory/recipe), filter ของ library, menu engineering &nbsp;·&nbsp; **มี:** `popular_dishes` + `key_ingredients` ที่ดูแลคัดสรร

![ประเภทอาหาร (Cuisine Type) screen](/screenshots/recipe/cuisine.png)

![ประเภทอาหาร (Cuisine Type) detail screen](/screenshots/recipe/cuisine-detail.png)

**มุมมองของบัญชีทดสอบอื่น** — ดูอีเมลที่ใช้ login ได้ที่ [บัญชีทดสอบ](/th/inventory/test-accounts)

![Add Cuisine Type — Requestor](/screenshots/cuisine/new--Requestor.png)
*Requestor: เปิดฟอร์ม Add Cuisine Type ได้ แต่ปุ่ม **Create** ถูกปิดใช้งาน*

> **ตรวจสอบซ้ำ 2026-09-22** schema, enum และกฎของ service ด้านล่างไม่เปลี่ยน `GET /api/config/{bu}/recipe-cuisines` ตอนนี้ default เป็น `sort=name:asc` (`928f3b950`, 2026-09-13); คอลัมน์ Region ของ list เป็นข้อความธรรมดาแทน badge หกสี (`3174e9df`) E2E: `tests/111-cuisine.spec.ts` (17 test, 2026-09-20)

> **ตรวจสอบซ้ำ 2026-10-27** Backend: `GET .../recipe-cuisines` (เฉพาะ list) คืน **`recipe_count`** — จำนวนสูตรที่ยังไม่ถูกลบและใช้ cuisine นี้ Frontend (`a86eb398`, `a96f2cfe`): Region แสดงอีกครั้งเป็น **จุดสี + label** (`cuisine-region-label.tsx`; ค่า region ที่ไม่รู้จักแสดงดิบพร้อมจุดสีกลาง), อาหารยอดนิยม / วัตถุดิบหลักแสดงเป็น chip ในตาราง Info และหน้ารายละเอียดมี section **Recipes** ที่แสดงสูตรที่ใช้ cuisine นี้ไม่เกิน 8 สูตร (`filter=cuisine_id|string:<id>` เรียงตามชื่อ; ส่วนที่เหลือแสดงเป็นจำนวน; แต่ละรายการลิงก์ไปยัง cook view ของสูตร `/operation-plan/recipe/:id`) — มีประโยชน์ก่อน deactivate หรือลบ (การบล็อกการลบเมื่อถูกใช้ `RECIPE_CUISINE_IN_USE` ไม่เปลี่ยน) หมายเหตุ 2026-09-22 ที่ว่า Region เป็นข้อความธรรมดาถูกแทนที่แล้ว

## 1. คืออะไรและใครใช้

ประเภทอาหารคือ **แคตตาล็อกแบน** ที่ label สูตรแต่ละตัวด้วยต้นกำเนิดตามภูมิภาค / วัฒนธรรม (`Thai`, `Italian`, `Japanese`, `French` ฯลฯ) ขับเคลื่อน filter ของ menu engineering — outlet ที่มีธีมไทยดึงเฉพาะ `Thai` และรายการฟิวชันที่เลือกจาก library กลาง

แตกต่างจาก [recipe/category](/th/inventory/recipe/category) ซึ่งเป็น *ตามฟังก์ชัน* และ *เชิงลำดับชั้น* ประเภทอาหารเป็น *ภูมิศาสตร์* และ *แบน* แต่ละแถวผูกกับ **region** ระดับสูง (`ASIA`, `EUROPE`, `AMERICAS`, `AFRICA`, `MIDDLE_EAST`, `OCEANIA`) สำหรับ rollup ระดับภูมิภาค **ดูแลโดย Chef** (หรือ **Product Admin**) ภายใต้ Operation Plan → Cuisine

## 2. งานที่พบบ่อย

| งาน | ที่ไหน | หมายเหตุ |
|---|---|---|
| เพิ่ม cuisine ใหม่ | Operation Plan → Cuisine → **+ Add** (ฟอร์มเต็มหน้าที่ `/operation-plan/cuisine/new`) | จำเป็นต้องมี Name + region (dropdown 6 ค่า) |
| ดูแล popular dishes / key ingredients | หน้า edit → tag editor | string อิสระ ไม่มีการ validate FK ไปยัง product/recipe |
| เปลี่ยนชื่อ cuisine | หน้า edit (`/operation-plan/cuisine/:id`) → `name` | สูตรเก็บ ID ดังนั้นการแสดงผลรีเฟรชอัตโนมัติ |
| ปลดประจำการ cuisine | หน้า edit → `is_active = false` | สูตรในประวัติยังแสดง ซ่อนจาก picker |
| ย้าย cuisine ไปยัง region อื่น | หน้า edit → `region` | region อยู่บนแถว cuisine เท่านั้น — ไม่ cascade |

วงจรชีวิต active/inactive ของ cuisine:

```mermaid
stateDiagram-v2
    [*] --> Active: สร้าง cuisine
    Active --> Inactive: ปิดใช้งาน
    Inactive --> Active: เปิดใช้งานอีกครั้ง
    Active --> [*]: ลบ (ถ้าไม่มีสูตรอ้างอิง)
    Inactive --> [*]: ลบ (ถ้าไม่มีสูตรอ้างอิง)
```

> Diagram adapted from `carmen/docs/app/operational-planning/recipe-management/cuisine-types/FD-cuisine-types.md` · verified against `carmen-turborepo-backend/apps/micro-business/src/master/recipe-cuisine/recipe-cuisine.service.ts:150-171,280-300` (2026-09-28) · Changes: dropped the source's `Draft` state — its own note says cuisines start `Active` in the current implementation; `update()` (deactivate) has no recipe-reference check at all (unguarded), and `delete()`'s `RECIPE_CUISINE_IN_USE` counts any non-deleted recipe, not specifically "active" ones, and applies whether the cuisine is `Active` or `Inactive`, so `Active --> [*]` was added.

## 3. การตรวจสอบและ Error

| อาการ / ข้อความ | สาเหตุ | การแก้ไข |
|---|---|---|
| "Recipe cuisine already exists" (`RECIPE_CUISINE_ALREADY_EXISTS`) | การตรวจชื่อซ้ำระดับ app บวก `@@unique([name, deleted_at])` | เลือกชื่ออื่น (หรือ restore แถวที่ลบ) |
| "Region is required" | `region` เว้นว่าง — ไม่มี fallback NULL | เลือกหนึ่งใน 6 ค่า enum |
| "Region value not allowed" | พยายามตั้ง region ที่ไม่รู้จัก | region ใหม่ต้องมีการ migrate schema |
| "Recipe cuisine is in use by recipes" (`RECIPE_CUISINE_IN_USE`) | การนับการอ้างอิง `tb_recipe.cuisine_id` ที่ไม่ถูกลบที่ระดับ app บล็อกการลบ (`recipe-cuisine.service.ts`) FK `Restrict` เป็น backstop | reassign สูตรแล้ว soft-delete |
| Recipe library แสดง cuisine ว่างบนสูตรเก่า | cuisine ถูก soft-delete แต่แถวยังถูกเก็บ | การอ่านยังทำงาน — restore หรือ reassign ตามต้องการ |

## 4. Edge Cases

- **ไม่มี region `OTHER`** ทุก cuisine ต้อง map กับหนึ่งใน 6 ค่า enum — การเพิ่ม region ใหม่ต้องมีการ migrate Prisma
- **Soft-delete รักษาประวัติ** สูตรที่อ้างอิง cuisine ที่ปลดประจำการยังแสดงถูกต้อง เฉพาะ picker ใหม่ที่ซ่อน
- **`popular_dishes` / `key_ingredients`** เป็น array อิสระ — ไม่ join กับ `tb_product` หรือ `tb_recipe` ดังนั้นการเปลี่ยนชื่อไม่กระจาย
- **region ของสูตร** derive ผ่าน FK ของ cuisine ไม่มีลิงก์ตรงสูตร-ภูมิภาค

---

## 5. โมเดลข้อมูล (Dev)

แหล่ง: tenant schema

### 5.1 `tb_recipe_cuisines`

| ฟิลด์ | Prisma Type | Nullable | คำอธิบาย |
| --- | --- | --- | --- |
| `id` | `String @db.Uuid` | No | Primary key |
| `name` | `String @db.VarChar` | No | ชื่อแสดงผล (เช่น `Thai`, `Northern Italian`) |
| `description`, `note` | `String? @db.VarChar` | Yes | ข้อความอิสระ / โน้ตภายใน |
| `is_active` | `Boolean?` | Yes | flag active, default `true` |
| `region` | `enum_cuisine_region` | No | `ASIA` / `EUROPE` / `AMERICAS` / `AFRICA` / `MIDDLE_EAST` / `OCEANIA` |
| `popular_dishes` | `Json @db.JsonB` | No | เมนูคลาสสิกที่คัดสรร (default `[]`) |
| `key_ingredients` | `Json @db.JsonB` | No | วัตถุดิบเอกลักษณ์ที่คัดสรร (default `[]`) |
| `image_file_token` | `String? @db.VarChar` | Yes | รูปของ cuisine ตั้งค่าผ่าน flow multipart `recipe-cuisines.set-image` |
| `info`, `dimension` | `Json?` | Yes | metadata มาตรฐาน |
| `doc_version` | `Int` | No | เวอร์ชัน optimistic-lock |
| Audit columns | — | Yes | `created_*`, `updated_*`, `deleted_*` |

**Constraints:** `@@unique([name, deleted_at])` map `recipe_cuisines_name_u` index บน `region` และ `name` reverse relation ไปยัง `tb_recipe.cuisine_id` พร้อม `onDelete: Restrict`

### 5.2 Enum `enum_cuisine_region`

ค่า: `ASIA`, `EUROPE`, `AMERICAS`, `AFRICA`, `MIDDLE_EAST`, `OCEANIA`

## 6. กติกาทางธุรกิจ

- **ความไม่ซ้ำ** `name` ไม่ซ้ำในแถวที่ไม่ถูกลบ (บังคับใช้ที่ DB)
- **region จำเป็น** ไม่มี `NULL` / `OTHER` fallback region ใหม่ต้องมีการ migrate schema
- **Deletion guards** endpoint การลบตรวจนับสูตรที่อ้างอิงที่ไม่ถูกลบก่อนและคืน `RECIPE_CUISINE_IN_USE` (`recipe-cuisine.service.ts`) FK `onDelete: Restrict` บน `tb_recipe.cuisine_id` เป็น backstop ระดับ DB ป้องกัน hard delete soft-delete + inactive คือการปลดประจำการที่รองรับ
- **การ validate** `name` และ `region` จำเป็น `popular_dishes` / `key_ingredients` เป็น array string อิสระ (ไม่มีการ validate FK)
- **การกระจายการเปลี่ยนชื่อ** สูตรเก็บ ID ดังนั้นการเปลี่ยนชื่อรีเฟรชอัตโนมัติบนการแสดงผล

## 7. Cross-References

- [recipe](/th/inventory/recipe) — สูตรทุกตัวมี `cuisine_id` (จำเป็น) แสดงบนส่วนหัวและขับเคลื่อน filter ของ library
- [recipe/category](/th/inventory/recipe/category) — taxonomy พี่น้องบนแกน (ตามฟังก์ชัน) ที่ต่างกัน
- [recipe/01-data-model](/th/inventory/recipe/01-data-model) — ฟิลด์ส่วนหัวของสูตรรวมถึง FK ของ cuisine
- [recipe/03-user-flow-chef](/th/inventory/recipe/03-user-flow-chef), [recipe/03-user-flow-procurement-fb-ops](/th/inventory/recipe/03-user-flow-procurement-fb-ops) — Chef หยิบ F&B Ops ใช้ cuisine + rollup ภูมิภาค

## 8. แหล่งอ้างอิง

- **Prisma:** `../carmen-turborepo-backend/packages/prisma-shared-schema-tenant/prisma/schema.prisma` — `tb_recipe_cuisines` (lines ~5192-5224), enum `enum_cuisine_region` (lines ~5157-5164)
- **Frontend route:** `../carmen-frontend/routes/operation-plan/cuisine/`
- **Concept docs:** `../carmen/docs/recipe/setup-pages-spec.md`
