# 046 — The brand page gets Challenges / AI / Games tabs, in the Aura glow style

Status: Accepted

## Problem

The client asked for one page per brand with everything the brand runs (its challenges, AI
contests and games), with brand games in the arcade linking to it (11 Dec 2026). The brand page
showed only challenges; AI contests were behind a creators-only button, and arcade games had no
brand at all.

## Investigation

Four brand page layouts were mocked up (Storefront tabs, Feed of rows, Fan club, Profile grid);
the client chose the Storefront direction and asked that challenges, AI contests and games be
easy to reach. Five takes on it followed (shortcut tiles, sticky icon tabs, bento, thumb dock,
live carousel + chips), with games as the Arcade's tiles; the client picked **sticky icon tabs**,
then **Aura glow** of four colourings in the app's own palette.

## Options considered

1. **A section per kind on one long page** — everything visible, but games far down.
2. **Sticky tabs with counts** — one tap to any kind from anywhere on the page. Chosen.
3. **Hide AI contests from players** (joining is creator-only on the backend) — the user chose to
   show them to everyone, with "Creators only" on each and a note when a player taps one.

## Decision

- `BrandProfileScreen`: a violet glow behind the brand (logo with a violet ring, name, followers,
  Follow), then three tabs pinned under the status bar while the page scrolls: Challenges, AI,
  Games, each with its count. The page opens on the first tab that has something in it.
- Each tab has search (every word, any order; clear button; "Nothing matches" empty state) and
  sort (challenges: newest, oldest, most played, ending soon, A–Z, Z–A; AI: ending soon, newest,
  A–Z, Z–A; games: arcade order, your best, A–Z, Z–A), on the fully loaded lists
  (`brand_page_lists.dart`).
- AI contests come from `GET /creator/ai-campaigns?brandId=` (players may list them).
- Games come from `GET /brands/:id/games` (backend ADR 175: an admin sets each game's brand).
  They are Arcade tiles (the game's animated art, your best, a play button); a tap opens the
  arcade with that game's play sheet (`ArcadeScreen(initialGameId:)`), so scoring, quests and the
  chest stay in one place.
- The arcade's play sheet names a brand game's brand ("by X › more from them") and opens its page.

## Consequences

- The old "Ai Contests" button on the brand page is gone; the AI tab replaces it for everyone.
- Until an admin sets a game's brand, brand pages show no games.
- The page is dark only, like the rest of the app outside the arcade.
