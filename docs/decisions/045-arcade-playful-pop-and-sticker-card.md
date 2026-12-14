# 045 — The arcade goes "Playful Pop", with the daily quests as a sticker card

Status: Accepted

## Problem

The client asked for an arcade screen that is "more modern and not retro": the Synthwave design
(9 Dec 2026, app 1.0.3) was drawn in pixels, with a pixel font, a pixel quest road and
arcade-cabinet cards. The daily quests also said too little: the quest road showed ticks and a
chest, but not what each quest was, how far "Play 3 games" had got, what to play next, or when
the quests reset.

## Investigation

Four modern directions were mocked up and animated (Aurora Glass, Game Store, Playful Pop,
Matchday); the client picked **Playful Pop** (solid colours, chunky buttons with a 3D bottom
edge, bouncy motion). Five ways to show the daily quests in that style were then mocked up
(Quest Road, Quest Cards, Chest + Checklist, Sticker Card, Chest Ring + Week); the client picked
the **Sticker Card**.

The chest has never given a reward: `arcadeQuestsFor` only ticks quests from the phone's own
progress, and the backend knows nothing of quests.

## Options considered

1. **Restyle the retro widgets** — keeps the pixel painters; doesn't meet "not pixels".
2. **Draw a bespoke picture per game (40)** — the nicest art, but 40 illustrations to draw and
   keep up as games are added.
3. **One vector art recipe for every game** — the game's colour, drifting soft circles, a motif
   per category and the game's icon moving the way that kind of game plays. Every game gets art
   the moment it is added to the catalogue.

## Decision

Option 3, under `lib/features/arcade/pop/`:

- `PopPalette`: one palette per mode, following the phone (true black dark mode, parchment
  light mode); card colours hold white text at 4.5:1 (brand colours are darkened until they do).
- `PopGameArt`, `PopButton`, `PopChip`, `PopCount`, `PopIn`: the art, the 3D buttons, the
  numbers that count up, and the screen popping in on open. All run off the one `ArcadeClock`
  ticker and stand still when the phone asks for reduced motion.
- `StickerCard`: four sticker spots (one per quest; a half-done quest shows its progress as a
  ring), the chest as the fifth spot (wobbles with one left, bursts open at four), the countdown
  to a fresh card, and the next quest with a GO that opens a game that can finish it
  (`arcadeQuestGame`).
- `Celebrate`: a sticker slaps on, or the chest opens, when the arcade shows again: a quest is
  usually finished inside a game, so the celebration waits until the game is closed.

The `retro/` folder (pixel font, pixel screens, quest road) is removed.

## Consequences

- The chest still gives nothing; a reward (e.g. bonus Aura) or a weekly chest streak is the
  client's call and needs the backend.
- The art is generic per category rather than a scene of each game; a game can later get its
  own painter without changing the cards.
- Search, sort and category filters are unchanged (the list-page rule).

## Verification

`test/features/arcade/arcade_pop_test.dart` (quests, the GO's game, the countdown, the sticker
card's states, the celebration waiting while covered, light mode, card contrast, art and chest
drawing) and the existing arcade screen tests in `arcade_games_test.dart`. Checked on the USB
phone in dark and light mode.
