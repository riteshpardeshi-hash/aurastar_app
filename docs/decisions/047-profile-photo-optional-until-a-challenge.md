# 047 — Profile Photo Optional Until a Challenge

**Status**: Accepted
**Date**: 2026-12-14

## Context

Profile setup refused to go on without a photo. The client (12 Dec 2026) wants players to be
able to skip it and still play arcade games and make AI videos, to be told why the photo is
needed and that it must be their own, and to be asked for it when they try a challenge. The
backend made the photo optional for onboarding and refuses a challenge entry without one
(backend ADR 176).

## Decision

- Profile setup explains the photo under the avatar ("needed for challenges", a clear photo of
  your own face). Continuing without one asks "Continue without a photo?" with **Add photo**
  (opens the picker) and **Continue anyway**.
- `ensureProfilePhoto` (`lib/shared/widgets/profile_photo_prompt.dart`) runs before a
  challenge's rules sheet: with no photo it asks "Add your profile photo first", and **Add
  photo** opens Edit profile and checks again when the player comes back. If the profile can't
  be loaded the challenge goes ahead and the server's 403 message covers it.

## Consequences

- Nothing else checks the photo: games, AI videos and browsing work without one.
