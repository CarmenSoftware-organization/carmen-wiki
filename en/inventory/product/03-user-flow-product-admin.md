---
title: Product — User Flow — Product Admin
description: Product Administrator's flow within the product module — full CRUD on master data, classification, units, conversions, location and vendor mapping, lifecycle, and bulk import/export.
published: true
date: '2026-12-02T07:45:02.000Z'
tags: product, user-flow, product-admin, carmen-software
editor: markdown
dateCreated: 2026-05-15T15:30:00.000Z
---

# Product — User Flow — Product Admin

> **At a Glance**
> **Persona:** Product Administrator &nbsp;·&nbsp; **Module:** [product](/en/inventory/product) &nbsp;·&nbsp; **Workflow stages:** Create / edit `tb_product` (`active`) &nbsp;·&nbsp; classification chain (category / sub-category / item-group) &nbsp;·&nbsp; units and conversions &nbsp;·&nbsp; location and vendor mappings &nbsp;·&nbsp; bulk import / export &nbsp;·&nbsp; deactivate / re-activate / soft-delete / restore &nbsp;·&nbsp; respond to inbound comments &nbsp;·&nbsp; **Key permissions:** full CRUD on master data (`PRD_AUTH_001` / `PRD_AUTH_003` / `PRD_AUTH_004`); SoD on `standard_cost` change above tenant threshold (`PRD_AUTH_012` — Cost Controller / Finance second signature)
> **What this persona does:** Owns the catalogue — creates / maintains products, classifications, units, mappings, and runs the product-record lifecycle.
>
> **Login as:** Admin — `carmensoftware.dev+admin@gmail.com` · [all test accounts](/en/inventory/test-accounts)

## 1. Role in This Module

The **Product Administrator** persona is the **owner of the catalogue**. Within the product module they hold **full CRUD authority** on every master-data surface: `tb_product` rows (create, edit, deactivate, soft-delete, restore), the classification chain (`tb_product_category → tb_product_sub_category → tb_product_item_group`), unit definitions (`tb_unit`), conversion factors (`tb_unit_conversion` for both `order_unit` and `ingredient_unit` scopes), per-location stock policy mappings (`tb_product_location`), and vendor mappings (`tb_product_tb_vendor`). They run bulk imports and exports for the products / categories / units / conversions surfaces, manage the product lifecycle (`active ↔ inactive ↔ soft-deleted`), and respond to inbound comments from Purchasers (stale catalogue feedback, new-product requests) and Store Keepers (barcode mismatches, handling-note updates). The Product Administrator does **not** approve transactional documents (PR / PO / GRN / SR) and does **not** participate in period close or financial reconciliation. They **do** edit per-location stock-policy values for replenishment (`tb_product_location.min_qty / max_qty / re_order_qty / par_qty`) directly on the same product edit form's Location Assignment tab — **corrected this pass:** earlier drafts described this as delegated to a separate "Inventory Controller" per `INV_AUTH_004`; no such edit surface was found anywhere in the codebase (the inventory module's own `INV_AUTH_004` is itself marked *(unconfirmed)* for the same reason), so location-policy editing is Product Administrator authority like every other product field, gated only by reaching the product edit screen. Segregation of duties (`PRD_AUTH_012`) restricts the Product Administrator from approving their own `standard_cost` changes above the tenant SoD threshold — Cost Controller / Finance is the second signature.

## 2. Entry Point and Primary Flow

**Entry points:** Five primary paths into the Product Administrator's daily work — one for each major surface they own.

- **Product Management → Products → New** — create a single new product (typical for a new SKU or menu launch).
- ~~**Product Management → Products → Import**~~ — **does not exist** (corrected 2026-09-22): the list toolbar offers **Export** only (`useExportProduct`); there is no import route in `config_products.controller.ts` or the Bruno collection.
- **Product Management → Category** (`/product-management/category`) — create or edit a classification node (category, sub-category, item-group) in the tree screen. Cascading-default changes propagate to children on next read per `PRD_CALC_002` / `PRD_CALC_003`.
- **Configuration → Unit** (`/config/unit`, not under Product Management) — create a unit. Per-product conversions are defined on the product form's **Unit** tab, not on the unit screen.
- **Comments queue (per-product or global)** — review and respond to inbound Purchaser / Store Keeper feedback on the catalogue.

**Primary flow (create a single new product, 10 steps — illustrative of the full-CRUD pattern):**

1. **Verify prerequisites.** Before creating the product, confirm the classification chain (target item-group, its parent sub-category, and the top-level category) exists and is `active`. If not, create the category nodes first. Confirm the inventory base unit (`tb_unit`) exists and the order-unit / recipe-unit conversion factors will be definable. Confirm a tax profile is set on at least one level of the classification chain (per `PRD_CALC_002` inheritance) — otherwise the product will inherit an effective tax rate of 0%.
2. **Open Products → New.** Product Management → Products → New. The form opens at `tb_product` create mode with empty fields and inheritance previews disabled.
3. **Enter name (and local name); `code` is auto-generated.** **Corrected this pass** — as of a 2026-07-14 frontend change the `code` field is locked (rendered disabled with an "auto-generated" placeholder) and is stripped from the create payload, so the Product Administrator no longer types a code through this form; the backend assigns a running-number code, and uniqueness within `(code, name, deleted_at)` per `PRD_VAL_001` is still enforced server-side but is no longer a scenario the form's own blur-time check needs to guard against for the code field. `name` is the English / primary display name; `local_name` is the localised display (Thai, etc.). Description is free-text.
4. **Pick base inventory unit.** `inventory_unit_id` references an active `tb_unit`. This drives every downstream calculation (balances, costs, valuation) and is **immutable once the product has inventory history** per `PRD_VAL_003` (design intent — no server check found), so the choice is consequential.
5. **Assign classification.** On the **General** tab pick Category → Sub Category → Item Group in that order — the sub-category select is disabled until a category is chosen and the item-group select until a sub-category is chosen (`pd-tab-general.tsx:288`, `:309`); all three are required by the form's Zod schema (`types/product.ts`, `createProductSchema`) even though only `product_item_group_id` is sent to the API. The form shows the inherited tax profile and deviation tolerances per `PRD_CALC_002` / `PRD_CALC_003`; the Product Administrator may override them at the product level.
6. **Set product flags.** `is_used_in_recipe` and `is_sold_directly` default per the classification inheritance (`PRD_CALC_004`); override if the specific product diverges from category convention. `barcode` and `sku` are optional; if set, `barcode` uniqueness is enforced per `PRD_VAL_005`.
7. **Set cost reference fields.** `standard_cost` is the reference / standard cost in the base inventory unit (per `PRD_VAL_007`, must be ≥ 0). Used by the `standard` count-costing method and by recipe baselining. `price_deviation_limit` and `qty_deviation_limit` are bounded `[0, 100]` percentage tolerances (per `PRD_VAL_006`) and inherit from the classification chain if zero; override if needed. **Above-threshold standard-cost values may route to Cost Controller for approval per `PRD_AUTH_012`** — the form indicates this with a notice.
8. **Define unit conversions.** On the **Unit** tab (`pd-tab-unit-conversion.tsx`) add a row for each order-unit (`unit_type = order_unit`, e.g. `1 CASE = 12 EACH`) and each recipe-unit (`unit_type = ingredient_unit`, e.g. `1 TBSP = 15 ML`) the product needs; rows are sent as `order_units` / `ingredient_units` `{ add, update, remove }`. Per `PRD_VAL_010` each row has positive qty on both sides and distinct from/to units; per `PRD_VAL_011` bidirectional consistency is validated across the set. The "default" flag (`is_default`) picks the conversion surfaced first on PR/PO/recipe pickers.
9. **Configure location and vendor mapping.**
   - **Location assignment (`tb_product_location`):** On the **Location Assignment** tab (`pd-tab-locations.tsx`; the tab is labelled *Location Assignment*, not *Locations*, and carries a row-count badge) add a location and set `min_qty` / `max_qty` / `par_qty` and, optionally, a **Shelf** from the shelf master (`LookupShelf`, active shelves only; the picker resets when the location is changed). The grid has no Reorder column any more — `re_order_qty` is derived by the API from on-hand vs. `max_qty` / `par_qty` ([01-data-model](/en/inventory/product/01-data-model) § 2.7). The Product Administrator both creates the row and sets the values here — there is no separate "Inventory Controller" surface. Each `shelf_id` is validated server-side (`SHELF_NOT_FOUND`). Zero values mean "not configured".
   - **Vendor mapping (`tb_product_tb_vendor`):** **Not on the product form** — the tabs are General / Unit / Location Assignment / Eco Labels (`pd-form.tsx:422-478`). The junction exists in the schema and has its own API (Bruno `master-data/vendor-product/*`, five requests), so per `PRD_VAL_013` each (`vendor_id`, `product_id`) pair is unique, but the vendor-side mapping UI is documented under [master-data/vendor](/en/inventory/master-data/vendor) / [vendor-pricelist](/en/inventory/vendor-pricelist), not here.
10. **Save.** Submit. If any required field is missing (name, local name, category, sub-category, item group, inventory unit, price ≥ 0), the form shows a **warning** toast "Some details are missing — jumped to the field to fix.", puts a red dot on the offending tab, and switches to the first tab that has an error (`pd-form.tsx` `onInvalid`, frontend `2026-07-30` save-validation change). On a valid submit the payload writes `tb_product` with `product_status_type = active`, `is_active = true`, plus the associated `tb_unit_conversion` and `tb_product_location` rows, then navigates to `/product-management/product/:id`. The product is immediately visible on every downstream picker (per `PRD_AUTH_009`); no notification is emitted.

Step 10 (Save) resolves through two validation layers before the product is written:

```mermaid
flowchart TD
    Submit["User clicks Save"] --> ClientValidate{"Zod schema valid?<br/>(createProductSchema)"}
    ClientValidate -->|"No"| Toast["Toast: 'Some details are missing —<br/>jumped to the field to fix.'<br/>red dot on offending tab"]
    Toast --> JumpTab["Switch to first tab with an error"]
    JumpTab --> Submit

    ClientValidate -->|"Yes"| SendRequest["POST / PATCH request"]
    SendRequest --> ServerValidate{"Server validation<br/>(PRD_VAL_001 .. PRD_VAL_018)"}
    ServerValidate -->|"duplicate code/name"| Err409["409 Conflict:<br/>Product code already exists"]
    ServerValidate -->|"other rule failed"| Err400["400 Bad Request"]
    Err409 --> Submit
    Err400 --> Submit

    ServerValidate -->|"all pass"| Save["Write tb_product + child rows"]
    Save --> End(["Navigate to product detail"])
```

> Diagram adapted from `carmen/docs/app/product-management/products/FD-products.md` · verified against `carmen-frontend/routes/product-management/product/pd-form.tsx` (2026-09-28) · Changes: replaced the generic "inline errors" step with the real toast + red-dot-tab-switch behaviour (`pd-form.tsx` `onInvalid`, 2026-07-30 change — see step 10 above); replaced the generic server-error messages with the real `PRD_VAL_001` duplicate-code 409 example; dropped the transaction-rollback framing (not evidenced in the product service).

There is **no bulk-import flow** (corrected 2026-09-22 — see [02-business-rules](/en/inventory/product/02-business-rules) § 5.1); the earlier dry-run / strict-commit description on this page had no code behind it.

The **classification-change** flow (create or edit a category / sub-category / item-group) follows steps 2–10 but at the relevant tree level. The cascading-default impact is previewed before save: changing a category's `tax_profile_id`, for example, shows how many sub-categories / item-groups / products will inherit the new value. Per `PRD_LIFE_010` the change is **prospective** — open documents that snapshotted the old tax-profile keep their snapshot.

The **lifecycle-transition** flow (activate, deactivate, soft-delete, restore) follows the state diagram in [03-user-flow.md](./03-user-flow.md) Section 2. The dominant guard is **in-use checks**:

- **Deactivate** (`active → inactive`) — soft-block if referenced by a published recipe (override with reason text). Hard-block if any open PR / PO / SR line references the product.
- **Soft-delete** (`active | inactive → soft-deleted`) — **no guard is implemented today** (`products.service.ts` `delete()`); the on-hand / document / recipe blocks are design intent. Draining inventory before delete is operational discipline, not something the system enforces.
- **Restore** (`soft-deleted → active`) — rejected if the `(code, name)` has been re-used by a live product in the interim.

## 3. Decision Branches

- **Inherit vs override at the classification level.** The default convention is to set tax profile and deviation tolerances at the **category** level and let item-group / product inherit. Overriding at the product level is reserved for true exceptions (e.g. a specific product carries a different tax rate due to local regulation, or has a tighter price tolerance because of vendor-quality issues). The form shows the inherited values in greyed-out form; tapping override turns them editable.
- **New unit vs existing unit.** When a new product needs a unit that doesn't exist in `tb_unit` (e.g. `PUNNET` for a new produce SKU), create the unit first (Units → New) and then create the conversion factor to the base inventory unit. Avoid one-off units that won't be reused — convention is to keep `tb_unit` lean and reuse standard units (KG, LITRE, EACH, CASE, DOZEN, BOTTLE, BAG).
- **Order-unit vs ingredient-unit conversion.** Both scopes share the `tb_unit_conversion` table; differentiate via `enum_unit_type`. Order-unit conversions are read by procurement / receiving / pricelist (PR / PO / GRN line qty → base unit translation); ingredient-unit conversions are read by recipe (recipe ingredient qty → base unit for theoretical consumption). The same physical conversion (`1 CASE = 12 EACH`) may exist as **both** an `order_unit` row and an `ingredient_unit` row if the same unit is used in both contexts — that's deliberate to keep the two namespaces independent.
- **Soft-delete vs hard-disable.** Two flags accomplish similar but distinct outcomes (per `PRD_LIFE_005`):
  - `product_status_type = inactive` — product removed from new-transaction pickers; still admin-visible; **reversible** via re-activation. Use this for "temporary out of use" (seasonal items off-menu, recall pending re-introduction).
  - `is_active = false` — product hidden everywhere including admin views; reversible by re-setting the flag. Use this for "should be invisible to everyone" without yet soft-deleting (e.g. compliance hold).
  - `soft-delete` (`deleted_at` set) — terminal in normal use; only Auditor sees soft-deleted rows. Use this when the product is truly retired and the `(code, name)` should become re-usable.
- **Standard-cost edit routes for approval above threshold.** Per `PRD_AUTH_012`, a `standard_cost` change exceeding the tenant SoD threshold (typically 10–20% movement, configurable) routes the update to Cost Controller / Finance review. Below threshold, the edit is immediate. The form surfaces the threshold and the routing decision before submit.
- **No bulk import.** Large catalogue loads are done by direct API calls today (`POST /api/config/:bu_code/products` per row) — there is no importer to dry-run.
- **Classification re-organisation impact.** Moving a product between item-groups (changing `product_item_group_id`) updates the inherited defaults prospectively (`PRD_LIFE_010`). Open documents keep their snapshotted values. The Product Administrator reviews the impact preview before committing — for a product on many active documents this is rare and disruptive.
- **In-use guard escalation.** When a delete is hard-blocked by an in-use guard, the Product Administrator coordinates with the document owner (Purchaser for PR / PO; Store Keeper for SR / count; Chef for recipe) to either cancel / void the document, drain the inventory, or accept that the product cannot be deleted yet. No override path — the guard is absolute (`PRD_LIFE_004`).

## 4. Exit Point / Handoffs

The Product Administrator's involvement on a given catalogue surface ends at one of these boundaries:

- **Product created and active — handed off to consumers.** The new product appears on every downstream picker; Purchasers and Store Keepers see it immediately. No notification is emitted; pickers read on demand. The Product Administrator may post a "new product available" comment on the product or via a tenant-level communication channel to flag the consumers if the launch is operationally significant.
- **Standard-cost change routed for Cost Controller / Finance approval.** Above-threshold edits stage in the activity log per `PRD_AUTH_012`; the Product Administrator waits for the second signature. On approval, the change is final; on rejection, the original `standard_cost` is restored and the Administrator iterates.
- **Classification change committed — prospective propagation.** Cascading-default propagation happens at next-read time on each downstream consumer (PR line save reads the new effective tax profile per `PRD_CALC_002`); the Product Administrator's work is done at commit. Open documents that snapshotted the old values are not retroactively edited.
- **Soft-delete committed — terminal.** Once `deleted_at` is set, the product is removed from all live views. The audit log retains the delete event; restore is possible but typically not used. The Product Administrator's involvement ends.
- **Inbound comment resolved.** When a Purchaser or Store Keeper comment is received, the Product Administrator investigates, takes the appropriate action (update the master, create a new product, fix a barcode, adjust location-mapping), and replies on the comment thread. Resolution closes the thread.
- **Export downloaded.** The list export (`useExportProduct`) is the only bulk surface; there is no import job to close out.
- **Location policy stays with Product Administrator** — both enabling a product at a location and setting its min / max / par / reorder values happen on the same Location Assignment tab of the product edit form; there is no handoff to a separate Inventory Controller screen (corrected this pass — see Section 1).

## 5. References

- Parent overview: [03-user-flow.md](./03-user-flow.md) — the canonical product-record state machine (Section 2) that this persona's path traverses, and the cross-persona handoff table that anchors the Product Administrator → Cost Controller / Finance boundary (`PRD_AUTH_012`, standard-cost SoD).
- Sibling: [03-user-flow-purchaser.md](./03-user-flow-purchaser.md) — downstream consumer persona that reads the catalogue for PR / PO composition.
- Sibling: [03-user-flow-store-keeper.md](./03-user-flow-store-keeper.md) — downstream consumer persona that reads the catalogue (barcode scan, location-policy reference) during receiving / picking / counting.
- Sibling: [01-data-model.md](./01-data-model.md) — canonical `tb_product` shape (steps 3–7 of the primary flow), classification chain (`tb_product_category` / `tb_product_sub_category` / `tb_product_item_group`, step 5), `tb_unit` and `tb_unit_conversion` shape (steps 4 and 8), `tb_product_location` / `tb_product_tb_vendor` (step 9), and `enum_product_status_type` (lifecycle transitions).
- Sibling: [02-business-rules.md](./02-business-rules.md) — validation rules (`PRD_VAL_001`–`PRD_VAL_018`) referenced in steps 3–10 of the primary flow; calculation / inheritance rules (`PRD_CALC_001`–`PRD_CALC_010`) referenced in step 1 (prerequisite check) and step 5 (classification inheritance); authorization rules (`PRD_AUTH_001`–`PRD_AUTH_004`, `PRD_AUTH_012`) gating the Product Administrator's authority; lifecycle rules (`PRD_LIFE_001`–`PRD_LIFE_010`) governing the state transitions Section 1 of this page describes; cross-module rules (`PRD_XMOD_001`–`PRD_XMOD_012`) defining how the catalogue connects to consumers.
- Related modules: [inventory](/en/inventory/inventory) — `tb_product_location` mapping enables the product at a location; replenishment-policy numbers are set on this same module's Location Assignment tab (Product Administrator authority — see Section 1). On-hand qty is derived from the cost-layer ledger (`PRD_CALC_009`) and surfaced on the product detail view's location tab.
- Related: [costing](/en/inventory/costing) — `tb_product.standard_cost` is the reference-cost source; the FIFO / WA cost-pick method lives at `tb_business_unit.calculation_method`, not on the product (per [product/01-data-model](/en/inventory/product/01-data-model) § 5 item 7). Standard-cost changes above SoD threshold route for Cost Controller / Finance approval (`PRD_AUTH_012`).
- Related: [vendor-pricelist](/en/inventory/vendor-pricelist) — `tb_product_tb_vendor` mapping makes the product appear on vendor pricelists; pricelist lines reference `tb_product` via `product_id`.
- Related: [recipe](/en/inventory/recipe) — published recipes referencing a product block deactivation per `PRD_LIFE_002` (soft-block, override available) and block soft-delete per `PRD_LIFE_004` (hard-block, no override).
- Related: [purchase-request](/en/inventory/purchase-request) / [purchase-order](/en/inventory/purchase-order) / [good-receive-note](/en/inventory/good-receive-note) / [store-requisition](/en/inventory/store-requisition) — open documents referencing the product block deactivation / delete per the in-use guards.
