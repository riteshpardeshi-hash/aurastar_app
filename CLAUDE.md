# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

### Flutter app (`lib/`)

```bash
flutter run               # Run on iOS simulator or connected device
flutter build ios         # Build for iOS
flutter analyze           # Static analysis (lint rules in analysis_options.yaml)
flutter test              # Run all tests
flutter test test/widget_test.dart   # Run a single test file
flutter pub get           # Get dependencies
flutter clean             # Clean build artifacts
```

### Cloud Functions (`functions/`)

```bash
cd functions
npm run serve             # firebase emulators:start --only functions
npm run deploy            # firebase deploy --only functions
npm run logs              # firebase functions:log

# One-time backfill: generate AI scoring checklists for existing challenges
GEMINI_API_KEY=<key> SERVICE_ACCOUNT=../serviceAccount.json node backfill_rubrics.js [--force]
```

The functions need the `GEMINI_API_KEY` param set (via `firebase functions:config` / `.env` for params). Runtime is Node 20.

## Branches and environments (7 Dec 2026)

- **`prototype` is production**: Codemagic builds it for TestFlight / the stores, and those
  builds talk to `https://backend.auraarenaplay.com/api/v1` (`ApiConfig.production`).
- **`development` is dev**: feature PRs go here first; it is never built by Codemagic (no
  paid build). A dev build points at the dev backend at compile time:
  ```bash
  flutter build apk --release --target-platform android-arm64 \
    --dart-define=API_BASE_URL=https://api.dev.auraarenaplay.com/api/v1 \
    --dart-define=BRAND_GAME_PLAY_URL=https://admin.dev.auraarenaplay.com/play.html
  ```
  (until the dev DNS record exists: `https://api.65-0-48-211.sslip.io/api/v1`). The dev backend
  runs Mon–Sat 12 pm – 12 am IST on a copy of prod's data (backend ADR 169).
- A release: merge `development` into `prototype`.

### Base branch: a rule for every agent

- **`development` is the base branch.** Every branch starts from the latest `origin/development`
  (`git fetch && git switch -c <type>/<name> origin/development`) and every pull request targets
  `development`. Never branch from `prototype` or `main`, never open a feature PR into them.
- **Never push or commit to `prototype` or `main`.** `prototype` changes only through a release PR,
  `development` → `prototype`, merged with a **merge commit** (not squash or rebase, which would
  leave `prototype` with a commit `development` lacks), only when the user asks for that release.
  Every push or merge to `prototype` (or `main`) is a paid Codemagic iOS build: batch work into one
  release. `main` is no longer released to; leave it alone.
- Merges go through sangam (the user approves each one), never `gh pr merge`.
- After a release, fast-forward `development` to the merge commit
  (`git fetch origin && git push origin origin/prototype:refs/heads/development`), so both branches
  point at the same commit and new work forks from the latest stable code.
- `tool/git-hooks/pre-push` refuses any push to `prototype` or `main`, in any form (`HEAD:prototype`,
  `--force`, `--all`, deleting it). Install it once per clone (all its worktrees share it):
  `cp tool/git-hooks/pre-push "$(git rev-parse --git-common-dir)/hooks/pre-push"`. Don't set
  `core.hooksPath` for it: that would turn off the global hooks (secret-scan), which run the
  repo's own `.git/hooks/pre-push` after their scan. Never get around it (`--no-verify`, another remote,
  the GitHub API or web editor). If a push is refused, push your own branch and open a PR into
  `development`.

## Architecture

Two halves: a **Flutter client** (`lib/`) and a **Firebase backend** (Firestore + Storage + Cloud Functions in `functions/`). The client never scores submissions — it uploads videos and writes Firestore docs; Cloud Functions do all AI scoring asynchronously.

### Client structure (`lib/`)

Feature-first layout (this was previously one ~4100-line `main.dart`; it has been split):

- `main.dart` — bootstrap only: `Firebase.initializeApp`, `availableCameras()`, deep-link handling, shows `SplashScreen`.
- `core/globals.dart` — global `cameras` list, populated in `main()`, used by both camera screens.
- `core/models/aura_tier.dart` — 6 reward tiers keyed by level; `auraTierForLevel()` / `nextAuraTier()` helpers.
- `features/<name>/screens|widgets/` — each feature (auth, splash, dashboard, home, challenges, creator, admin, explore, search, account, leaderboard, notifications, video).
- `shared/widgets/` — cross-feature widgets (wallet, level-up sheet, level rewards, follow button, aura action sheet, video thumbnail).
- `core/utils/cdn_url.dart`, `core/services/video_cache_service.dart` — video-delivery scaffolding. CDN base is currently empty and 480p/thumbnail variants are commented out, so `toCdnUrl`/`toOptimizedVideoUrl` are pass-throughs today; `VideoCacheService` just tracks recently-viewed URLs in `SharedPreferences`.

### Auth & navigation flow

`SplashScreen` runs an animated intro, then `pushReplacement` to `Dashboard`/`ProfileSetupScreen` (if `AuthApiService().isLoggedIn()`, backed by the REST access token) or `PhoneAuthScreen`. Phone auth is REST-based (`POST /auth/otp/request` + `/auth/otp/verify`), not Firebase. `AuthChoiceScreen` (Phone / Google / Apple / Facebook) exists but isn't currently reached from Splash — Google and Apple sign-in there go through `AuthApiService.signInWithGoogle`/`signInWithApple`. There is no email/password login — the backend has no such endpoint for players (only phone OTP, Google, Apple, Facebook; email/password exists solely for the separate admin system).

All navigation is imperative `Navigator.push` / `pushReplacement` / `pushAndRemoveUntil` with `MaterialPageRoute` — no named routing or go_router. `Dashboard` is the hub and has a custom bottom nav (Home / Challenges / Leaderboard / Profile + center FAB to the community feed).

### Deep linking (`main.dart`)

Uses `app_links`. Inbound URLs of the form `/challenge/{challengeId}` (cold-start and warm) are looked up in Firestore and open `ChallengeDetail` via a top-level `navigatorKey`. `firebase.json` configures Firebase Hosting to rewrite `/challenge/**` and serve `apple-app-site-association` for iOS universal links.

### Role system

Roles are boolean flags on the Firestore `users` doc:
- `isAdmin: false, isCreator: false` → regular user
- `isCreator: true` → brand (sees Brand Tools, can create challenges)
- `isAdmin: true` → platform admin (sees everything)

`Dashboard` reads these via a real-time `StreamBuilder` on the user doc and conditionally renders sections. The local `isBrand` variable maps to `isCreator` in Firestore.

### Leveling & Aura

Points live in `totalRewards` on the user doc. Level = `totalRewards ~/ 1300 + 1` (`_xpPerLevel` in `dashboard.dart`). Crossing a tier boundary triggers `LevelUpSheet`. Tiers/unlocks defined in `core/models/aura_tier.dart`.

### Engagement reporting — no per-user de-dup (high-value rule)

`ChallengeAnalyticsService` reports challenge **impressions** and **views**. One
logged-in user produces **many** of each per session — revisit / replay /
re-scroll each counts again. The client never de-dupes engagement per user or
per app session: `recordImpression` fires on every on-screen sighting, and each
player mount mints a fresh `sessionId` so each play is its own candidate view.
The only collapse is the backend's, within one uninterrupted play. Full contract:
`docs/features/engagement-reporting.md` + ADR 012 → 018 → 019.

## Backend: AI scoring pipeline (`functions/index.js`)

Two Firestore `onDocumentCreated` triggers, both using **Gemini 2.5 Flash** with the video Files API:

1. **`generateScoringRubric`** (on `challenges/{id}` create): downloads the challenge's reference `videoUrl`, has Gemini watch it, and writes back `aiScoringChecklist` (strict YES/NO questions) and `aiScoringPrompt` to the challenge doc.

2. **`scoreSubmission`** (on `submissions/{id}` create): scores the user's video against the challenge. Three paths, in priority order:
   - **Manual prompt** — if `challenge.aiScoringPrompt` exists, send it as-is with reference + user video; flexibly extract `score`/`total_score` and `short_feedback`.
   - **Checklist** — if `challenge.aiScoringChecklist` exists, Gemini answers YES/NO per question; **score is computed in code** (`yesCount / total * 100`) so the AI cannot inflate it.
   - **Fallback** — direct reference-vs-submission comparison.

   Score is clamped 0–100; `approved = score >= 10`; `auraPoints = score` when approved. Results (`status`, `aiScore`, `aiReason`, `auraPoints`, etc.) are written back to the submission doc.

3. **Daily valid score limit** (`applyDailyScoreLimit`): only the top N approved scores per day count toward Auras (N = `user.dailyValidScoreLimit`, default 3). A better score replaces the day's lowest counted score (with a negative `auraTransactions` entry); `totalRewards` is incremented by the net. Requires a composite index on `submissions`: `userId ASC, isCountedForDailyAuras ASC, createdAt ASC`.

`auraTransactions` is an append-only ledger of every Aura change (`challenge_score`, `daily_score_replacement`).

### Firestore collections

| Collection | Purpose |
|---|---|
| `users` | Profile, role flags (`isAdmin`, `isCreator`), `totalRewards` points, `dailyValidScoreLimit` |
| `challenges` | Approved challenges in the feed; `creatorId: 'system'` = platform, else brand UID. Holds AI rubric fields (`aiScoringChecklist`, `aiScoringPrompt`) |
| `submissions` | User videos; AI-scored (`status: approved/rejected/ai_error`, `aiScore`, `auraPoints`, `isCountedForDailyAuras`) |
| `creator_requests` | Brand challenge proposals awaiting admin approval; on approve a `challenges` doc is created (which triggers `generateScoringRubric`) |
| `auraTransactions` | Append-only Aura ledger |
| `achievement_cards` | Achievement card definitions |

### Video flows (two near-identical pipelines)

- **User submission**: `CameraScreen` → `PreviewScreen` → uploads to Storage `submissions/`, creates a `submissions` doc (which fires `scoreSubmission`).
- **Brand challenge creation**: `BrandCameraScreen` → `BrandPreviewScreen` → uploads to Storage `creator_videos/`, creates a `creator_requests` doc.

`VideoPlayerWidget` plays remote URLs (network); the preview screens use `VideoPlayerController.file` for local playback.

## Firebase setup

Uses `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_storage`. Client config is generated in `lib/firebase_options.dart`; iOS config in `ios/GoogleService-Info.plist`. There is no `google-services.json` in the Android tree — Android Firebase setup may be incomplete. Hosting/functions config is in `firebase.json`.

## Audience: Gen Z (a rule)

Aura Arena's core audience is **Gen Z**. Every screen, label, empty state,
toast, notification and push copy must feel made for them — not like a
corporate or banking app:

- **Voice:** short, playful, confident, a little cheeky. Use Gen Z words
  where they fit naturally: *aura, farm(ing) aura, lock in, GOAT, W / L,
  slay, cooking / let him cook, no cap, lowkey / highkey, main character,
  vibe, it's giving, fr, bet, era*. One or two per screen, never a pile-up
  (cringe is worse than plain). Emojis are welcome in moderation (🔥 🐐 ✦ 😤 👀).
- **Examples:** "Aura Farmers" (not "Leaderboard"), "No scores yet — be the
  first to farm aura here" (not "No data available"), "1,495 Aura to #1 —
  lock in", "#1 GOAT 🐐", "You're cooking 🔥".
- **Look:** bold Clash Display headings, glow, gradients in the logo's purple
  → blue, sticker/badge accents, everything rounded. Avoid plain grey forms,
  tables and stock "trophy" iconography where something with more personality
  fits.
- **Still clear:** errors, payments, safety, consent and legal text stay plain
  and unambiguous; slang never replaces information the user needs.
- Brand-portal/admin screens (separate repo) are for brands and staff — this
  rule is for the player app.

## Design conventions

- Primary accent: `Color(0xFF7B2CBF)` (purple); dark background `Color(0xFF080810)`.
- Use `Colors.x.withValues(alpha: ...)` — **not** the deprecated `withOpacity`.
- Auth screens share a full-bleed background image with a dark gradient overlay.
- `InputDecoration` helpers named `input(String hint)` are defined locally per stateful screen (a duplicated pattern).

## Engineering standards

These apply to every change, not just ones Claude Code makes:

- **Every list or search screen gets search + sort (a rule).** Any screen that
  lists things (campaigns, challenges, brands, creators, videos, users…) ships with:
  1. A **search bar** that is case-insensitive; several words match in any order;
     it has a clear (✕) button and an empty state that names the search
     (*No … match "x"*). It searches the fields agreed for that page (ask when
     unsure); by default the item's name and its owner's name (e.g. campaign name +
     brand name on the AI campaigns list).
  2. **Sorting** with the usual options: newest, oldest, name A–Z / Z–A, plus what
     fits the data (ending soon / last, most credits, highest prize, most popular…),
     with the current sort visible and a stable tie-break.
  3. Filters (e.g. All / Joined) that combine with search and sort, not replace them.
  Search and sort on the server when the list is paginated or can exceed one page;
  in the app only when the whole list is already loaded. Cover search, sort and
  their combination with widget tests. Reference: `AiCampaignsScreen`.
  **Exception — Aura Farmers (the leaderboard), client's call, 26 Nov 2026:**
  no sort control at all. Boards are always ranked by Aura (or a challenge's
  score), highest first; users only pick the region (Global / country / city),
  the time window (All time / month / week) and search.

- **Root cause over symptom patch.** A retry/try-catch that silences a
  failure is not a fix until you can state *why* the failure happens. If you
  can't explain it in one sentence, keep digging before shipping.
- **Every bug fix ships with a regression test.** The test should fail
  against the pre-fix code and pass against the post-fix code — verify this
  by temporarily reverting the fix and confirming the test actually catches
  it, not just that it's green.
- **Non-trivial decisions get an ADR** in `docs/decisions/` — see that
  folder's `README.md` for when one is warranted and the template to use.
  This mirrors the backend team's own ADR convention.
- **Ground claims in the spec, not assumption.** When behavior depends on
  the backend (status codes, token lifetimes, response shapes), check the
  live OpenAPI spec (`http://144.91.79.237:3786/docs/openapi.yaml`, or the
  Scalar UI at `/docs`) rather than guessing from client-side symptoms
  alone. It lives in the separate backend repo (`docs/api/openapi.yaml`
  there), not this one.
- **PRs explain "why," not "what."** The diff already shows what changed —
  see `.github/pull_request_template.md`.
- **The bottom nav / tab shell must work after every change, no exceptions.**
  This has broken (or been reported broken) multiple times — it's the single
  most frequently recurring regression in this app. Before marking ANY
  mobileApp task complete, whether or not the change looks nav-related:
  1. Run `flutter test test/shared/widgets/app_bottom_nav_test.dart
     test/features/shell/main_shell_test.dart` — both must pass.
  2. If the change touches the shell, a tab screen, or anything pushed on
     top of the shell (a drill-down screen, a dialog, a new route), also do
     a live tap check on a running instance (simulator/device) — tap
     through all four tabs (Home, Search, Leaderboard, Profile) from at
     least one drill-down screen, not just from the shell's own tabs
     directly. The widget tests have passed while a live device still
     failed to navigate before; treat a live check as required
     confirmation, not optional extra diligence, whenever the change is
     anywhere near navigation.
  3. When diagnosing a live "nav isn't responding" report (from a user or
     from testing), do not trust blind `adb shell input tap` coordinates
     against a screenshot — the screen can scroll or change state between
     the screenshot and the tap, and a tap landing on the wrong element
     easily looks identical to "nav is broken" when it isn't. Get the exact
     repro from whoever hit it (which screen, which tab, what happened —
     no visual feedback at all vs. it visually responds but doesn't
     navigate vs. a delay) before concluding it's a real bug, and prefer
     reading `AppBottomNav`/`MainShellController`/`MainShell` and the
     existing regression tests over more blind taps.
