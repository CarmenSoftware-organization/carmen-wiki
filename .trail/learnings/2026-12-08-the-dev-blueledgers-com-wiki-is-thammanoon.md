---
title: The dev.blueledgers.com wiki is the production wiki; there is no separate production host
author: Thammanoon
date: 2026-12-08
branch: main
cost: { minutes: 6, tokens: 213156 }
id: l-9d8bf1b0
scope: repo
status: active
src: agent
touches:
  - scripts/push_pages.py
---

## Decided
2026-12-08: the owner confirmed that the Wiki.js at dev.blueledgers.com:3987 is the production wiki, despite the "dev" in its name. "Push to production" means the normal page push the re-sync already does.

## Tried and ruled out
- Looking for a separate production host or token: none exists anywhere in the repo, .specs or the env files, and the owner confirmed there isn't one.
- Creating a separate prod env file: not needed; one was started with placeholder values and left unused.

## Watch out
Once re-sync pages have been pushed, they are already in production. Don't ask for a production URL or token.

In the code: scripts/push_pages.py reads WIKI_API_URL / WIKI_API_TOKEN from scripts/.env (http://dev.blueledgers.com:3987/graphql).
