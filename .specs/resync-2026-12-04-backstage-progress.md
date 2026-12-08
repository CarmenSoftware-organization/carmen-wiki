# Re-sync 2026-12-04 — Backstage progress log

Baselines and round rules are in `.specs/resync-2026-12-04-progress.md` (Inventory branch). Backstage: carmen-backstage `d0ee59d1d..2b362c3f` (190 commits), micro-report `65fb790b3..b20f012` (24), carmen-turborepo-backend `0439c1646..142e9a387` (7). No screenshot recapture: the changed screens are inside the full-screen designer overlay, which the capture manifest does not cover.

## Change map

| Module | Source change | Wiki pages | Action |
|---|---|---|---|
| report-templates / designer | Text editor dialog + expression tree + function catalog, Check panel, band conditions UI, text/subreport/overlay settings, keyboard, page navigator, Excel/CSV export (carmen-backstage `701e370e`…`041c88bc`, `5a3d12d5`, `2e3ae6c2`, `ea681af3`, `c280ee45`, `2d0d9296`) | `report-templates/report-designer.md` §6 (new) | edit — done |
| report-templates / engine | B1–B14 (columns, table split, conditional formats, drawing, subreports, overlay, fonts), nested groups, multiple data bands, date functions + masks, number masks, RowNumber/AbsRowNumber, autoShrink, can shrink / print on bottom / keep group together | `report-designer.md` §7 (new), §5 renderer row | edit — done |
| report-templates / QR + revision | `Report.QrLink` / `Report.Revision` (carmen-backstage `6bdb47a6`, `b4e30c66`, `ad50cbfa`, `64027ad0`; micro-report `c798120`) | `report-designer.md` §5, §7.1; `ui-screens.md` §5.7 | edit — done |
| report-templates / FRX converter | AutoShrink, Count totals, ChildBand, HtmlTags, CheckBox, HideZeros, script flags, Row#, Currency/Percent/Custom, reviewNotes | `report-designer.md` §7.2; `ui-screens.md` §5.7 | edit — done |
| report-templates / xml-spec | cross-reference to new §6–7 | `xml-spec.md` §3.4 | edit — done |
| applications | API catalog +2 keys (`workflow.findAllAssetRegister`, `workflow.findAllAssetDisposal`) | `applications.md` references | edit — done |
| micro-report | `report-render` rebuilds (vendored) | covered by §7 | none |

Edge Cases / References on `report-designer.md` renumbered §6/§7 → §8/§9; nothing linked to the old numbers.

## Code findings
- micro-report `c798120` says its vendored `report-render` was built from `feature/report-qr-revision` (`64027ad0`). That commit is now on carmen-backstage main, so the two match.
- Gap matrix row 2.2 "Data band" still says one data band per page, although multiple data bands shipped (`32e6b9cb`, P1 #6 marked done in the same file). Recorded here only; `carmen-backstage/docs` is not edited from the wiki.
