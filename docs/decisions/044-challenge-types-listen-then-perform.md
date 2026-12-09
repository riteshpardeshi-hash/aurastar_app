# 044 — Challenge types: Moves, Voice, Performance (listen, then perform)

**Status**: Accepted
**Date**: 2026-12-08

## Context

The client approved three challenge types (backend ADR 171): **Moves** (video only),
**Voice** (audio only: singing, tongue twisters) and **Performance** (both). A voice is scored
from the take's audio, so the reference song can't play while the phone records: the speaker
leaks into the microphone and the scorer can't tell the player from the original.

## Decision

The challenge's `challengeType` (plus `voiceKind`, `lyrics`, `voiceWeight` and the
reference's measured tempo) decides the flow, parsed into `ChallengeSpec`
(`lib/features/challenges/models/challenge_type.dart`):

- **Moves**: unchanged path (rules → camera), but the ghost's song now plays **out loud**
  while recording (`setVolume(1.0)` right before `play()`), with a mute toggle. Only the moves
  are scored, so music in the take does no harm and helps people dance on the beat.
- **Voice**: rules → `ListenFirstScreen` (the reference with sound, replayable, lyrics hidden)
  → "Let's record" stops it and opens the camera with no ghost and nothing playing; the lyrics
  scroll as a teleprompter over the dimmed camera (design option A), paced evenly over the
  reference's length, tap for the next line. A 3-2-1 always runs first.
- **Performance**: the same listen step, then a muted ghost, a lyrics strip (current + next
  line) and a 4-dot beat light at the measured BPM.
- Auto-stop for voice/performance uses the reference length measured while listening (the
  ghost's length when there is one), plus the usual 10 s.
- The result screen adds a `ScoreBreakdown` (category bars, grouped Moves / Voice on a
  performance, and the noise deduction) for submissions that carry `audioAnalysis`.
- The challenges grid gets All / 🕺 / 🎤 / 🎭 chips, filtered on the server (paged list).

## Rationale

Listening first and recording with nothing playing removes echo instead of fighting it: no
native echo cancellation (tuned for speech, flattens singing) and no required earphones.

## Consequences

- Moves takes now contain the reference's music; that is intended (audio isn't scored).
- A voice take's lyrics pace is an even split of the reference length, not per-line timings;
  the tap-for-next-line covers faster singers. Timed karaoke lines would need admin input.
