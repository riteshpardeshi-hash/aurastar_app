# 049 — Christmas edition: a server-switched season layer, and Squads in the app

Status: Accepted

## Problem

The Christmas edition (product plan `design/christmas/plan.html`, prototype
`design/christmas/index.html`, shared contract `design/christmas/api-contract.md`, 18 Dec 2026)
adds a lot that is seasonal: snow, a sleigh, an elf, a Santa hat, Christmas frames, a 12 Days
advent, four Christmas Arcade games, Christmas challenges, plus year-round pieces: Squads, a
store rating ask, flex cards and Android's in-app update. Everything ships in **one** store
build, which must look right before, during and after the season, because a store review
takes days and a second build costs Codemagic minutes we don't have.

## Investigation

- The app had no notion of "a season". Feature switches came from `AppConfigService`
  (Firestore/REST flags), one boolean each.
- The arcade catalogue `kArcadeGames` is a `const` list read in seven places (Arcade screen,
  Home row and count, quests, Games board, brand pages, share text). Seasonal games must leave
  all of those when the season ends, but their best scores must stay valid.
- The shell (`MainShell`) is the single most re-broken part of the app (see CLAUDE.md); any
  overlay must not take taps meant for the tabs or the nav.
- Store policy (Google Play, Apple) forbids asking an opinion question before the review sheet,
  rewarding a rating, or asking for a star count.
- Aura Farmers already has Region | Challenges | Games | Creators tabs; `creatorsTab` is
  opened by Creator Insights.

## Options considered

1. **Hard-code Christmas dates in the app.** Simple, but nothing can be turned off without a
   release and the dates can't move. Rejected.
2. **A season config from the server (`GET /season`, public, cached), read by one
   `SeasonService`.** The admin sets dates, the master switch, each festive part, the season's
   games and the rating thresholds. Chosen.
3. **Squads as a fifth bottom-nav tab.** Rejected by the user (18 Dec): the nav is not changed;
   Squads live as a Home tile + card and a "Squads" tab in Aura Farmers.

## Decision

- `SeasonService` (lib/features/season) loads `GET /season` on launch and on resume (at most
  once a minute), keeps the last copy on the phone, and treats anything missing or malformed as
  "off". It also holds the Settings switch "Festive effects".
- `festiveFlags()` decides the festive layer: all off when the season is off, the switch is
  off, or `MediaQuery.disableAnimations` is on; otherwise each part follows the admin.
- `FestiveOverlay` lives inside `MainShell`'s body, over the `IndexedStack` only: pushed
  screens (games, the camera, detail pages) cover it, and their routes mute its tickers. Snow
  is one `CustomPainter` with 35 flakes on one ticker that stops in the background; the sleigh
  crosses Home at most every 40 s; snow and sleigh sit under `IgnorePointer`; only the elf
  itself is hit-testable. The Home tab's Santa hat is painted over the icon under
  `IgnorePointer`, so the nav's structure and tap targets are unchanged.
- Seasonal games stay in `kArcadeGames` (category `Christmas`), gated by
  `arcadeSeasonGames`/`arcadeGameListed()`; every listing goes through it, so they appear and
  leave everywhere at once, and their scores keep working.
- Frames: `FramedAvatar` paints the six frames *around* an avatar without changing its size,
  so no row, podium or header changes layout. Every user object's `frame` key is drawn; an
  unknown key draws nothing (a newer server can add frames safely).
- Squads: `SquadsService` + screens under lib/features/squads. Aura Farmers tabs are now
  Region | Challenges | Games | Squads | Creators (`squadsTab = 3`, `creatorsTab = 4`). The
  squad board is searchable, not sortable (the Aura Farmers rule). Invite links are
  `/s/CODE` (App Links, Universal Links, and a web page in `public/s/`); signed-out opens keep
  the code until Home after sign-in.
- Rating ask: `shouldAskForRating()` (≥ `minAura` from one run or award, account ≥
  `minAccountAgeDays`, never asked) → `POST /profile/rating-prompt` first, then only
  `InAppReview.requestReview()`. The run's score (the Aura it is worth) is the measure.
- Android in-app update: on a soft update, Play's flexible update is tried first; when Play has
  none (iPhone, sideloaded/dev APK, not allowed) the existing dialog shows. Force updates keep
  the blocking dialog.

## Consequences

- One build covers the whole season; the admin can turn any part off without a release.
- Squads are year-round and survive the season's end; the Squads tab stays put even if the
  admin disables Squads (it says so) so tab indexes never shift.
- The flex card is drawn in the app (`RepaintBoundary` → PNG); its look is fixed in code.
- Home is dark-only, so its Christmas cards use the dark palette; new full screens and sheets
  (squad page, sheets, advent, frames, flex) follow the phone's mode with `PopPalette`.
- Contract additions this needed are recorded in api-contract.md's "Changes" section.

## Verification

- `test/features/season/season_test.dart` — config parsing, `festiveFlags`, overlay taps pass
  through, sleigh only on Home, reduced motion/switch/off, elf +5 and 429, Settings switch,
  frames (size kept, picker owned/locked/equip/409), 12 Days (open, reveal, wear, 409, none),
  rating decision + once-only flow, flex card, Android flexible update fallbacks.
- `test/features/squads/squads_test.dart` — codes/links, join/create sheets with 404/409/422,
  squad page (board, search, windows, match, kick, leave, 404), Squads tab order and search,
  Home squad card.
- `test/features/shell/festive_shell_test.dart` — nav regression with the festive layer on.
- `test/features/arcade/christmas_games_test.dart` — the four games play to a score and
  mashing doesn't pay.
- Live check still required on a device (CLAUDE.md nav rule): tap all tabs from a drill-down
  with the season on.
