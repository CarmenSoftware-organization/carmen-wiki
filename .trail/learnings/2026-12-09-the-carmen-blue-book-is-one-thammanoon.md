---
title: "The Carmen BLUE book is one application under /blue/, spelled Carmen BLUE, and its screenshots stay in the old inventory asset folder"
author: Thammanoon
date: 2026-12-09
branch: docs/carmen-blue-book
cost: { minutes: 5, tokens: 55843 }
id: l-48050564
scope: repo
status: active
src: agent
touches:
  - scripts/embed_screenshots.py
  - scripts/check_login_as.sh
  - scripts/diagram_catalog.py
  - scripts/nav-overrides.yaml
---

## Decided
- 2026-12-09: the owner asked to "turn carmen inventory into one application, Carmen BLUE". They chose reframe plus a slug move: the book moved from <loc>/inventory/ to <loc>/blue/ (all ~500 pages EN+TH, every link, the nav book key, and the book/inventory tag renamed to book/blue). Scope widens from "inventory ERP plus side modules" to the whole Carmen BLUE application (procurement, inventory, costing, recipes, GL/AP/AR, fixed asset).
- Brand spelling is "Carmen BLUE" everywhere, including "Carmen BLUE Backstage". Strings quoted verbatim from code keep their source spelling ("Carmen Blue Purchasing", "You already have a Carmen Blue account", the 160-pl-template.spec.ts wording note).
- Module slugs did not change. The inventory module is now /en/blue/inventory.

## Tried and ruled out
- Reframing wording only, with URLs unchanged: offered, and the owner wanted the slug moved too.
- Merging Backstage into the same book: offered and not chosen. Backstage stays its own book.
- Renaming assets/screenshots/inventory/ to blue/: dropped, because carmen-frontend-e2e's capture.spec.ts defaults WIKI_ASSETS_DIR to ../carmen-wiki/assets/screenshots/inventory, and the Wiki.js URLs (/screenshots/<module>/) never contained the book name anyway.

## Watch out
- Wiki.js has no redirects. Old /en|th/inventory/... URLs die once the old pages are deleted on the wiki.
- Older learnings, .specs progress logs and memory notes still say en/inventory/; read them as en/blue/.
- The rename branch is stacked on the 2026-12-09 re-sync PRs (both merged into it), so merge those first.

In the code:
- scripts/embed_screenshots.py PAGE_BOOK = {"inventory": "blue"}; scripts/check_login_as.sh and scripts/diagram_catalog.py now point at blue/; scripts/nav-overrides.yaml books: blue
- Wiki.js move: push every en|th/blue page with push_pages.py, then push_pages.py --delete the old inventory paths, then sync_nav.py --mode build
