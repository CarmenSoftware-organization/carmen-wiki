---
title: "Backstage screenshot capture needs a manual folder fix-up, and new modules aren't in the capture list yet"
author: Thammanoon
date: 2026-12-02
branch: docs/resync-inventory-2026-12-02
cost: { minutes: 96, tokens: 765880 }
id: l-86b67560
scope: repo
status: active
src: agent
touches:
  - ".specs/2026-12-02-resync-design.md"
  - ".specs/2026-12-02-resync-plan.md"
  - ".specs/resync-2026-12-02-progress.md"
  - ".specs/verify_frontmatter.py"
  - en/inventory/master-data/location.md
  - en/inventory/master-data/shelf.md
  - en/inventory/master-data/tax-profile.md
  - en/inventory/master-data/unit.md
  - en/inventory/master-data/vendor.md
  - en/inventory/recipe/category.md
---

## Decided
- 2026-12-02 Backstage recapture: 38 manifest screens, 55 PNGs, 0 rejected. The e2e repo was not edited, by owner decision, so its gaps are logged in the progress log for the e2e owner to fix.
- Embed URLs for screenshots are written in lowercase, even when the PNG in the repo has capitals (role variants like `index--Requestor.png`). The scripts now emit and verify lowercase URLs.

## Watch out
- The carmen-backstage-e2e .env has no base URL. Pass E2E_BASE_URL=https://carmen-inventory-platform.vercel.app with E2E_NO_WEBSERVER=1. The app footer shows the deployed SHA, which lets you confirm the capture matches the commit you documented.
- The e2e manifest still writes to the old platform-config / platform-migrations / user-platform folders. After each capture, move those images into backstage-config / backstage-migrations / user-backstage, or the wiki embeds point at stale files.
- customers, license-intakes, storage-usage, db-objects (all with their own routes) and ai-credits / report-designer (no route of their own) have no manifest entry, so they have no screenshots until the e2e manifest adds them.
- Dev-site captures show real-looking user emails (cluster-admin form, user lists). Check with the owner before publishing.
- .specs/verify_frontmatter.py crashes when given a directory, so run it once per file. A byte-length awk check on description falsely flags Thai; count characters with Python instead.

In the code:
- ../carmen-backstage-e2e/tests/wiki-screenshots/manifest.ts, capture.spec.ts (WIKI_ASSETS_DIR)
- assets/screenshots/backstage/<module>/
- An upload that returns 200 does not mean the embed works. Fetch the exact embed URL afterwards; upload_assets.py does this and reports CONTENT DIFFERS / 404 when the case differs.
- Several role variants (`new--Requestor` etc.) had never been uploaded at all; after a capture run, upload every `--<Role>.png`, not only the files the diff touched.

- scripts/upload_assets.py (url built from `png.name.lower()`), scripts/embed_screenshots.py (url from `png.name.lower()`)
- 11 embeds across en|th/inventory master-data, recipe, templates/price-list, vendor-pricelist pages

## Tried and ruled out
- Keeping mixed-case embed URLs: Wiki.js stores the upload as `index--requestor.png` and serves 404 for `index--Requestor.png`, so the 11 role-variant images from PR #36 never loaded on the wiki even though upload returned 200.
