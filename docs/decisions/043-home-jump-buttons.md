# 043 — Home jump buttons (shortcut grid + pinned bar) and the Arcade on Home

Status: Accepted

## Problem

Home is one long scroll (AI contests, brand challenges, creators, trending, more challenges),
and the client wanted people to reach any part of it in one tap: "buttons at the top, kind of
indexes, that scroll straight to their place on Home" (client, 7 Dec 2026). He also set the
order: AI Contests, Challenges, Arcade, Top Creators, Trending, More. The Aura Arcade (then six
games under `lib/features/arcade`) had no way in since the June dashboard redesign.

## Investigation

Four designs were shown (sticky pills, a shortcut grid that shrinks to a bar, underline tabs,
a floating dock); the client's team picked **H2: a grid of shortcuts that becomes a slim
pinned bar**. Home is a `CustomScrollView` of `SliverToBoxAdapter` sections; each section hides
itself (shrinks to nothing) when its data is empty, and the AI contests slot shows the Featured
carousel when no contest is live.

## Options considered

1. **A `SliverPersistentHeader` for the bar** — pins natively, but the grid and the bar are
   different shapes, and the header would have to animate between them; more code and a
   jumpier transition.
2. **Each section reports "I'm empty" to Home** — accurate, but threads a callback through
   five builders and their `FutureBuilder`s.
3. **Grid in the scroll + bar overlaid in a `Stack`, sections measured** (chosen).

## Decision

- `widgets/home_jump_index.dart`: `kHomeSections` (order, label, emoji, colour),
  `HomeShortcutGrid` (3 across), `HomeJumpBar` (pills, the active one solid and kept in view),
  `MeasureSize` (reports a section's height after layout).
- Every section is wrapped in an anchor (`GlobalKey` + `MeasureSize`). A section whose height is
  0 has no button. "AI Contests" shows only while contests are live:
  `AiCampaignSpotlight.onHasCampaigns` tells Home after each load.
- Tapping a button animates Home's `ScrollController` to the section's offset (from
  `RenderAbstractViewport.getOffsetToReveal`) minus the pinned bar. A scroll spy, run once per
  frame **after** layout (scroll notifications can arrive mid-layout, when sizes can't be
  read), shows the bar once the grid is gone and highlights the last section whose top passed
  under it (the last one at the very bottom).
- An **Aura Arcade** section (between Challenges and Top Creators) opens `ArcadeScreen`, with
  today's progress from `ArcadeProgressService`.
- **Ten more games** (user, 7 Dec 2026), 16 in all: five reflex (Glow Hunt, Perfect Stop, Odd
  Shade, Number Hunt, Colour Clash) and five brain (True or False, Echo Sequence, Unscramble, Dot
  Count, Target Sum). The new ones share one screen, `ArcadeGameShell` (bar, title, how to play,
  score, start button) and the `ArcadeClock` countdown, so each holds only its own rules; the
  six older games keep their own screens. `kArcadeGameScreens` maps an id to its game, and each
  `GameCardData` carries its icon (Home's tiles use it). With 16 games the Arcade screen gained
  Reflex / Brain chips, a search (title, kind, description; any words, any order) and a sort
  (featured, name A–Z / Z–A, best score, not played today), per the list-page rule.

## Consequences

- New Home sections need an entry in `kHomeSections` and an `_anchor(...)` wrap.
- Arcade scores are Aura (client, 7 Dec 2026): every game scores out of 100
  (`arcade_scoring.dart` turns each game's points into 0–100), each run goes to
  `POST /arcade/scores`, and only the best score per game counts, so a new best earns the gain
  (backend ADR 170). Today's progress and the streak stay on the phone.
- Home is still dark only, like the rest of the app; the light mode the house rules ask for is
  app-wide work, not this change.
