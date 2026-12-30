# 053 — The After Hours Look, and Asking Before a Take Is Scored

**Status**: Accepted (who wears the look is amended by 054)
**Date**: 2026-12-29

## Context

On 29 Dec 2026 the client picked the "After Hours" design for the games (brushed metal lit violet
and blue on black) and asked to see two games in it first. The same day he asked for a daily limit
on videos put up for scoring, with an "are you sure?" and a countdown (backend ADR 201).

## Decision

- **Two games wear After Hours**: Aura Flash Tap and Catch the Aura, on their cards, sheets and
  boards. `AfterHours.games` lists them; the other games keep Playful Pop until the client approves.
- **The art is drawn in code** (`after_hours.dart`), not shipped as pictures: sharp at any size, no
  added download, and the bolt and target on the card are the ones you play with.
- **It is dark in both phone modes.** The design exists only in dark.
- **Rules and scoring are unchanged**, except that Flash Tap now times the touch, not the release.
  Its bolt goes to full light in one frame, and no shine crosses it while the player waits.
- **Submit asks first**, with what is left today and the time to midnight in India. The number is
  fetched while the player reviews the take. The camera says it before recording when none is left.
  If the number can't be fetched the question stays, and the server decides.
- **A take whose answer never came is sent again as the same upload**, not as a new one: the server
  scores a video once, so a slow answer never uses a second of the day's scorings. The upload's id
  is kept with the saved take, so this holds after leaving the screen or closing the app.
- **A take stopped by the limit is kept** and offered on the home screen, like a failed upload.

## Consequences

- Flash Tap scores rise a little, by the time a finger rests on the glass.
- Moving another game to After Hours means drawing its art and adding its id to the list.
- After any answer to the scoring request but "invalid video", a retry sends the same upload (30 Dec
  2026): a server error can come after the take was scored.
