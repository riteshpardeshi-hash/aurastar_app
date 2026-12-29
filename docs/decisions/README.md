# Architecture Decision Records

This folder mirrors the backend's `docs/api/../decisions/` convention
(see the [backend engineering docs](http://144.91.79.237:5173/) — "ADRs" in
the nav). Each file documents one non-trivial decision made in the Flutter
client: the problem faced, the options considered, and why we picked what we
picked.

**When to write one.** Not every commit needs an ADR — a typo fix or a color
tweak doesn't. Write one when:
- The fix required understanding *why* something broke, not just patching
  the symptom (e.g. a race condition, a protocol mismatch, a lifecycle bug).
- You chose between two or more real approaches and future-you (or a
  teammate) would otherwise have to re-derive the reasoning from scratch.
- The decision affects more than one screen/service, or sets a pattern
  other code is expected to follow.

**Numbering**: sequential, three digits, never reused even if a decision is
later superseded (mark it `Superseded by NNN` in the status instead).

**Format**: copy `TEMPLATE.md`. Keep it short — a decision nobody will read
because it's three pages long isn't documented, it's buried.

## Index

| # | Title | Status |
|---|-------|--------|
| 001 | [Deduped concurrent token-refresh + global session-expiry redirect](001-auth-session-failure-handling.md) | Accepted |
| 002 | [Upgrade `camera` to the CameraX Android backend to fix sideways recordings](002-android-portrait-video-recorded-sideways.md) | Accepted |
| 003 | [Auto-stop a challenge recording 10s after the ghost clip ends](003-post-ghost-recording-auto-stop.md) | Accepted |
| 004 | [Auto-read the login OTP from SMS (Message Central), drop the response echo](004-otp-sms-autofill-message-central.md) | Accepted |
| 005 | [Streak lives only on My Account; foreground push shows in-app, taps go to the notification list](005-streak-surface-and-foreground-push.md) | Accepted |
| 006 | [Rewards screen: coupons/bonuses + leaderboard vouchers; level-unlocks deferred](006-rewards-and-leaderboard-vouchers.md) | Accepted |
| 007 | [Screen-level stale-while-revalidate cache for tab navigation](007-screen-level-stale-while-revalidate-cache.md) | Accepted |
| 008 | [Deleted-video Aura clawback via a persisted local offset](008-deleted-video-aura-clawback-local-offset.md) | Accepted |
| 009 | [Creator dashboard shows creator-scoped stats only, not the account's player figures](009-creator-dashboard-shows-creator-scoped-stats-only.md) | Accepted |
| 010 | [Tier badge falls back to the level when the backend `tier` string is missing](010-tier-badge-falls-back-to-level-when-backend-tier-is-missing.md) | Accepted |
| 011 | [Persistent tab shell (IndexedStack) so bottom-nav switches never load](011-persistent-tab-shell-indexed-stack.md) | Accepted |
| 012 | [Client-side reporting of challenge views, watch progress and shares](012-client-side-challenge-view-share-watch-reporting.md) | Accepted |
| 013 | [`correctedVideoAspectRatio` must not invert an already-portrait `size`](013-video-aspect-ratio-double-correction-on-rotated-portrait-size.md) | Accepted |
| 014 | [Cache thumbnails/videos on a stable (unsigned) URL key](014-stable-cache-key-for-presigned-asset-urls.md) | Accepted |
| 015 | [Creator profile grid shows the creator's authored challenges, not their attempt videos](015-creator-profile-shows-authored-challenges-not-attempt-videos.md) | Accepted |
| 016 | [Coupon integration: POOL vs CATALOG sourcing, one post-score sheet](016-catalog-vs-pool-coupon-sourcing.md) | Accepted |
| 017 | [Tab shell reveals the tapped tab immediately; drop the ready-gate](017-tab-shell-reveals-immediately-no-ready-gate.md) | Accepted (amends 011) |
| 018 | [Engagement reporting realigned to the backend's view/impression definitions](018-engagement-reporting-realigned-to-backend-adr-090.md) | Accepted (amends 012) |
| 019 | [Feed-card impressions via a shared `VisibilityDetector` wrapper](019-feed-impression-instrumentation-visibilitydetector.md) | Accepted (extends 012 / 018) |
| 020 | [Home is `dashboard.dart`: pull-to-refresh, Featured carousel, device on engagement pings](020-home-screen-is-dashboard-pull-to-refresh-featured-carousel-device-pings.md) | Accepted |
| 021 | [Challenge/submission reports must go through the REST backend, not Firestore](021-challenge-report-wired-to-backend-not-firestore.md) | Accepted |
| 022 | [Account deactivation, delayed-deletion grace period, and data export](022-account-deactivation-deletion-grace-period.md) | Accepted |
| 023 | [Skip frame extraction for a backend-orphaned video](023-orphaned-video-thumbnail-placeholder.md) | Accepted |
| 024 | [Bottom nav row can't overflow; full-slot hit targets; clamped text scale](024-bottom-nav-row-cannot-overflow-full-height-hit-targets.md) | Accepted |
| 025 | [Post-login navigation must land on MainShell, not a bare Dashboard](025-post-login-navigation-must-land-on-mainshell.md) | Accepted |
| 026 | [Mirror the front-camera review playback, not the recording or the file](026-front-camera-review-playback-mirrored-not-the-file.md) | Accepted |
| 027 | [Extend the front-camera mirror flag past the review screen to every own-video playback surface](027-mirror-own-video-playback-outside-review-too.md) | Accepted (amends 026) |
| 028 | [Firebase Analytics on the new Firebase project](028-firebase-analytics-on-new-firebase-project.md) | Accepted |
| 029 | [Firebase Crashlytics](029-firebase-crashlytics.md) | Accepted |
| 030 | [AI Ads UI wired to the backend's campaign model (not a per-brand mock)](030-ai-ads-ui-wired-to-backend-campaigns.md) | Accepted (amended by 031) |
| 031 | [AI Ads: evaluation is free, no credits kept back](031-ai-ads-free-evaluation.md) | Accepted (amends 030) |
| 032 | [Leaderboard consent, recorded Terms acceptance, support email](032-leaderboard-consent-terms-acceptance-support-email.md) | Accepted |
| 033 | [AI ad join requests are an application: pitch, links, demo video](033-ai-ad-join-application-form.md) | Accepted |
| 034 | [Pick up a role change immediately](034-refresh-token-on-role-change.md) | Accepted |
| 035 | [Retry-safe challenge creation](035-retry-safe-challenge-creation.md) | Accepted |
| 036 | [Shipped builds talk only to production](036-production-only-api-url.md) | Accepted |
| 037 | [Every share sheet is anchored for iPad; photo-library purpose strings](037-ipad-share-sheet-origin.md) | Accepted |
| 038 | [The iOS build uses Runner.entitlements (push + universal links)](038-ios-entitlements-linked.md) | Accepted |
| 039 | [Creators build the scoring criteria on the create page](039-creator-scoring-criteria-on-create-page.md) | Accepted |
| 040 | [Phone sign-in in two steps: number, then code](040-two-step-phone-sign-in.md) | Accepted |
| 041 | [One saved copy of the categories (CategoryStore)](041-category-store.md) | Accepted |
| 042 | [AI ad campaigns at the top of a creator's home](042-ai-campaign-spotlight-on-home.md) | Accepted |
| 050 | [Dev builds report to their own Firebase project](050-dev-builds-use-their-own-firebase-project.md) | Accepted |
| 051 | [Brand games are played by our own web page in a WebView](051-brand-games-in-a-webview.md) | Accepted |
| 052 | [Meta App Events for ad attribution, behind consent](052-meta-app-events-ad-attribution.md) | Accepted |
| 053 | [The After Hours look, and asking before a take is scored](053-after-hours-and-the-scoring-question.md) | Accepted (amended by 054) |
| 054 | [Every game but the Christmas ones wears After Hours](054-every-game-but-christmas-wears-after-hours.md) | Accepted (amends 053, amended by 055) |
| 055 | [The Arcade page is the client's After Hours picture](055-the-arcade-page-is-the-after-hours-picture.md) | Accepted (amends 054) |

For how a feature works *today* (as opposed to why a decision was made), see
[`docs/features/`](../features/).
