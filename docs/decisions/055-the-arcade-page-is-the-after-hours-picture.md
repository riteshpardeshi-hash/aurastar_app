# 055 — The Arcade Page Is the Client's After Hours Picture

**Status**: Accepted (amends 054)
**Date**: 2026-12-29

## Context

ADR 054 put one metal icon on the same purple card for every game and left the Arcade page in Playful
Pop. The client's answer: it looked different from the design they had shared, and too monotonous.
Their picture shows a page: the logo, "PLAY", "All games", two columns of full-picture cards, four tabs.

## Decision

- **The page follows the picture.** Its first screen is the picture's: the same six games, in its order.
  What it doesn't show but players need comes after them: the Aura, streak and games played today, the
  daily pick, the sticker card with its chest. Every other game follows.
- **One menu, "All games ⌄"**, holds the categories and the sort orders. A sort other than Featured is
  named under the header. A search button sits beside it (every list has search and sort). A quiet back
  arrow stays, as the page is pushed on top of the shell.
- **Every game has its own picture** (`assets/images/arcade/<game id>.webp`). They are drawn by our own
  code (`tool/arcade_art`): metal, rock, glass and light, in the picture's palette. A test fails
  when a game has none. A brand's AI-made game shows its product photo.
- **Always dark**, in both phone modes: the design exists only in dark.
- **The tab bar is the picture's** (Home, Play, Leaderboard, Profile, with names). Its other tabs go
  back to the shell on that tab, as `AppBottomNav` does. Everywhere else `AppBottomNav` stays.
- **Christmas games keep their Pop card** (ADR 054).
- Card titles are set in Barlow Condensed ExtraBold Italic (OFL, licence beside the font).
- "Swipe Direction Rush" is now "Swipe Direction", as in the picture. Ids are unchanged.

## Consequences

- A new game needs a picture: a function in `tool/arcade_art/games.py`, then `run.py`.
- The pictures add about 2 MB to the app. Cards build as they scroll in and decode at the size
  they show, so 40 pictures are not held at once.
- Cards no longer move on their own, and no longer say "NEW" (the picture has no badges).
