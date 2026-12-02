---
title: Backstage screenshots live under /screenshots/backstage/ since 2026-12-02
author: Thammanoon
date: 2026-12-02
branch: docs/resync-backstage-2026-12-02
cost: { minutes: 2, tokens: 17301 }
id: l-fe018f70
scope: repo
status: active
replaces: l-2d4f3360
src: agent
touches:
  - scripts/upload_assets.py
  - scripts/embed_screenshots.py
---

## Decided
- 2026-12-02: the owner moved Backstage screenshot URLs from /screenshots/platform/ to /screenshots/backstage/. This reverses the 2026-10-29 call to keep the old URL. Module slugs still follow carmen-backstage, as before.

## Watch out
- The PNGs were already in assets/screenshots/backstage/ locally before this change. The old /platform/ URL came only from a folder mapping in the upload script, which sent the backstage book to the Wiki.js asset folder "platform". The mapping is now empty, so uploads go to screenshots/backstage/<module>/.
- Wiki.js dev keeps the old screenshots/platform assets until the owner asks to delete them. Pages using the new URLs show no images until the PNGs are uploaded to screenshots/backstage.
- Lowercase "platform" still stays where it means the shared platform DB/schema.

In the code:
- scripts/upload_assets.py ASSET_FOLDER = {} (used as ASSET_FOLDER.get(book, book)); scripts/embed_screenshots.py URL_PREFIX
- 88 EN+TH pages under en|th/backstage/ embed /screenshots/backstage/<module>/<file>.png
- carmen-backstage-e2e capture: WIKI_ASSETS_DIR=../carmen-wiki/assets/screenshots/backstage
