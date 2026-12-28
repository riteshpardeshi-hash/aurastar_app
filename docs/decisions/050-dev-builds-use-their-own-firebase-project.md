# 050 — Dev builds report to their own Firebase project

Status: Accepted

## Problem

The admin dashboard counts app installs from Firebase Analytics (backend ADR 197). Every build,
dev or live, reported to the live project (`aura-arena-81e92`), so a tester's install of a dev
build counted as a real install, and the dev dashboard could only have shown live installs
beside dev sign-ups. The user asked (28 Dec 2026) that dev shows dev data only.

## Options considered

1. **A product flavor or another package name for dev.** Rejected: it changes every build command
   and output path, and a second package name breaks share links and in-app updates on dev builds.
2. **One project, dev events marked with a user property.** Rejected: `first_open` is logged
   natively before any Dart code runs, so an install can't carry the mark.
3. **Choose the Firebase project from the API address the build already gets.** Chosen.

## Decision

An Android build with `--dart-define=API_BASE_URL=<not the live address>` uses the "Aura Arena dev"
app in `aura-app-efae1`; every other build uses `aura-arena-81e92`, as before. The rule is in two
places that must agree: `lib/firebase_options.dart` and `android/app/build.gradle.kts` (which
copies `google-services.dev.json` to the build type's folder, or removes it for a live build).

## Consequences

- Dev crashes go to the dev project too. Dev push stays off, as before (backend ADR 169).
- iOS dev builds aren't made today; an iOS build always uses the live project.
- The live address is written in both files: changing it means changing both, and
  `test/core/config/firebase_environment_test.dart` fails if they differ.
