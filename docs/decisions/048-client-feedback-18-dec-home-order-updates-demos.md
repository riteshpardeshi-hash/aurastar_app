# 048 — Client feedback of 18 Dec: Home order, game leaderboards, update notes, game demos

Status: Accepted

## Problem

On 18 Dec 2026 the client (Jignesh, and Ritesh for the Home order) asked for:

1. Car Racing: a tap anywhere on a lane should move the car there, not just one lane over.
2. Profile photos should open full size when tapped.
3. The invite message should mention the games.
4. Home order: the shortcut buttons stay, then Aura Arcade, the banner, Trending, Top Creators,
   Brands, More Challenges (Ritesh's list, the newer and fuller of the two given).
5. "How many bonus Aura for an accepted referral?": the app never said.
6. A short demo in each game showing how to play.
7. Games on the leaderboard.
8. A notice, on opening the app, when it has been updated.

Plus two picks from 17 Dec: arcade colours option B ("candy gradients"), and Home's Arcade card
looking the same as the Arcade inside.

## Investigation

- Car Racing moved one lane per tap (`_lane + step`), so the far lane took two taps.
- The update check compared Firestore `appConfig/version` with a hard-coded `_currentBuild = 12`
  while pubspec was at build 16: the "update available" prompt could not be trusted.
- The pinned jump bar picked the active section as "the last button whose section has passed",
  which assumes the buttons and the page are in the same order. The new page order breaks that.
- The backend already stored each player's best per game (`ArcadeScore`), with no route to rank
  them (now backend ADR 185, `GET /arcade/leaderboard`).

## Options considered

1. **Demos as recorded videos per game** — 40 clips to make and keep in step with every rule
   change, and a heavy download. Rejected.
2. **A finger animation drawn over the real board** (chosen) — one widget in the shared game
   shell, a few lines per game, always matches the game. Built for Car Racing, Odd Shade and
   Basketball first, for the client to approve before the other games get theirs.
3. **Update notice by push** — needs a send step per release and reaches people who haven't
   opened the app. Rejected for an in-app check on open, which is what was asked.

## Decision

- Car Racing: `carLaneAt(x)` maps a tap to the lane under it; a swipe still moves one lane.
- `PhotoViewerTap` / `showPhotoViewer`: tap a creator's photo or a brand's logo to open it full
  screen (pinch or double-tap to zoom, swipe down or ✕ to close).
- Invite text names the number of Arcade games.
- Home follows Ritesh's order; the Challenges and AI sections he didn't list sit after Brands
  (Jignesh's relative order), so their buttons still have somewhere to go. The pinned bar now
  picks the section starting nearest above it, whatever the order.
- Badges sheet: each locked badge shows its Aura, and Squad explains the per-friend Aura.
- `ArcadeDemo` in `ArcadeGameShell`: a looping finger with a caption over the board before a run.
- Aura Farmers gets a Games tab (Region | Challenges | Games | Creators): pick a game (today's
  daily pick first), search players, your standing pinned; no sort, like every board there.
- `kAppBuildNumber` (lib/core/app_build.dart) replaces the stale constant, kept equal to pubspec by
  a test. On opening, a build below `recommendedBuildNumber` gets "New update dropped"; after an
  update, `whatsNew` notes written for this build (`whatsNewBuild`) show once.
- Arcade cards use option B, a two-colour gradient per card (`PopPalette.candyOf`, both ends
  4.5:1 for white text), with the small best-score line on a darker pill. Home shows the same
  `GameCard`s in a row, each opening its game.

## Consequences

- Every release must raise `recommendedBuildNumber` (and write `whatsNew` / `whatsNewBuild`) in
  Firestore `appConfig/version` for the notice to appear; that is a release step now.
- The Creators tab moved from index 2 to 3 (`LeaderboardScreen.creatorsTab`).
- 37 games still need their demo steps once the client approves the first three.
- The Games tab needs backend ADR 185 deployed (and its `bestScoreAt` backfill run).
