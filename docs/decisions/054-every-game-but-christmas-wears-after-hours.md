# 054 — Every Game but the Christmas Ones Wears After Hours

**Status**: Accepted (amends 053; the card pictures and the Arcade page amended by 055)
**Date**: 2026-12-29

## Context

ADR 053 gave the "After Hours" look to two games first. On 29 Dec 2026 the client's wish was made
clear: all games follow it, except the Christmas ones, which keep their own look.

## Decision

- **`wearsAfterHours(game)`** says who wears it: every category but Christmas. A new game gets it
  without being listed.
- **The frame is shared** (`ArcadeGameShell`, `AfterHoursPage`). Games no longer pick a frame colour.
- **Christmas games have their own frame**, `XmasGameShell`: the arcade's frame as it was.
- **Boards are repainted, not redesigned**: a dark floor, metal balls and figures, violet, magenta and
  blue. No rule, size, speed or touch area changed. Green and red still mean good and bad.
- **What a player aims by is light.** A ball's shadow (`AfterHours.shadow`) and a burnt chip's edge
  glow, because dark ones are lost on these floors.
- **Card pictures are the game's own icon cut from metal** (`paintIcon`). A brand's AI-made game
  shows its product photo. WeMe keeps its packets and flavour colours.

## Consequences

- The Arcade's own page (lobby, stickers, game sheet) keeps Playful Pop and follows the phone's mode.
- A brand's AI-made game is drawn by our web page in the brand's colours; its card and the frame
  round it change.
- A sports or WeMe game's board repaints alone (`WemeTicker.refresh`, `frame`); the words round it follow
  ten times a second (30 Dec 2026). A frame rebuilt 42 widgets before, 6 now.
