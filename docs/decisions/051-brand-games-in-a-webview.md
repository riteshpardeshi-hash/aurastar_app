# 051 — Brand games are played by our own web page in a WebView

Status: Accepted

## Problem

Brands get their own AI-made games (backend ADR 199). They come and go daily, so the app can't ship a
screen for each one as it does for its built-in Arcade games.

## Investigation

A game is data (`spec` and photos), never code. One engine in the admin repo plays it, in both portals
and at `/play.html` (admin ADR 031). The backend lists live games in `GET /arcade/scores` and
`GET /brands/:id/games` as `bg-<id>` with a title, tagline and image, serves one at
`GET /games/brand/:id`, and takes scores through `POST /arcade/scores`, with a 404 once a game isn't live.
Squad matches refuse brand games.

## Options considered

1. **The engine again in Flutter**: two games to keep the same, and a new kind of game needs a release.
2. **Our page in a WebView**: one engine; the app gains `webview_flutter`, which uses the phone's own
   browser engine.

## Decision

Option 2. `BrandGameScreen` fetches the game and hands it to the page when the page says `ready`. A
finished run goes through the Arcade's own score path, so Aura, quests, birthday double, retry and the
result card are the same as for any game.

- The WebView opens one address, `ApiConfig.brandGamePage` (`--dart-define=BRAND_GAME_PLAY_URL`, https
  only), and blocks every other navigation. The page gets the spec and the photos, nothing else.
- Only the four documented messages are read, and a score counts once, after a `started`.
- The game is fetched again on PLAY AGAIN: it may have been paused, and photo links expire in an hour.
- A run the server refuses because the game isn't live is dropped, not retried, and the card says so.
- Brand games are never the daily pick, which is the same for everyone all day, and aren't offered for
  squad matches.

## Consequences

- A fix to the engine reaches players with an admin deploy. `play.html` and its messages must not change
  under released apps.
- A brand game needs a connection to start.
- A run finished while its game is paused earns nothing, even if the game comes back.

## Verification

`test/features/arcade/brand_games_test.dart`, with a fake WebView. Pausing in the background, touch and
speed need a real phone.
