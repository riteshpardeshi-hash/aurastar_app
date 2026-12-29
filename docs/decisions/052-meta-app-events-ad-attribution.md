# 052 — Meta App Events for ad attribution, behind consent

Status: Accepted

## Problem

We're running Meta (Facebook / Instagram) ad campaigns for the app and can't see which
of them bring installs or active players. Meta needs its App Events SDK in the app to
attribute installs and in-app actions to campaigns. Until now the app deliberately
sent nothing to ad networks: Android stripped the advertising ID (`AD_ID`), Firebase
was told to deny every ad signal (`AnalyticsService.applyNoAdsConsent`), and the
October App Store resubmission told Apple the app does **not track** (5.1.2(i),
`docs/app-store-rejection-2026-10-07-tasks.md`).

## Investigation

- Apple counts sending app events to an ad network for ad measurement as "tracking". It
  needs App Tracking Transparency (ATT) permission, an `NSUserTrackingUsageDescription`,
  and App Store privacy labels that say "used for tracking". Leaving any of these out
  is the usual 5.1.2(i) rejection.
- `facebook_app_events` 0.35 (Meta SDK v19) starts the native SDK, and contacts Meta,
  before Dart runs unless `AutoInitEnabled` is off. The auto-log flags alone don't stop
  that. Since v19 every event also carries the screen title and the last URL that
  opened the app, query string included. In our app that's referral, squad and founder
  codes, so we turn it off (`AutoLogMetaDataEnabled` / `FBSDKAutoLogMetaDataEnabled`).
- Without the advertising ID, Android attribution falls back to the install referrer
  only, so the `AD_ID` permission has to come back.

## Options considered

1. **Let the SDK start on its own at launch** (the plugin's default). This sends data
   before any consent and breaks the "not tracking" answer we gave Apple. Rejected.
2. **iOS: send events even when ATT is denied** (Meta's Aggregated Event Measurement,
   which Meta describes as ATT-compliant). This gives more attribution, but sending
   anything to an ad network after the user said no is the riskiest position with App
   Review, and we were just rejected under 5.1.2(i). Rejected for now.
3. **Hold the SDK back until consent** (chosen). On iOS it starts only after the user
   allows ATT. On Android it starts after sign-in.

## Decision

- `MetaAdsService` (`lib/core/services/meta_ads_service.dart`) owns the SDK. Native
  config turns off auto-init, auto-logging, advertiser-ID collection and event metadata.
  `start()` asks for ATT on iOS (only once the user is answering it; the OS remembers
  the answer). It then initialises the SDK, turns on advertiser ID and auto-logging,
  and logs `activateApp`. If ATT is denied, the SDK is never initialised and every event
  is dropped.
- `Dashboard` calls `start()` after the push-permission prompt settles, so the OS shows
  one prompt at a time and only to signed-in users.
- Events sent to Meta, each forwarded from the matching `AnalyticsService` helper:

  | Meta event | App moment | Params |
  |---|---|---|
  | App Install / Activate App | SDK, on start and each foreground | none |
  | Complete Registration (standard) | `sign_up` | method |
  | Complete Tutorial (standard) | last onboarding step (`interests`) | `fb_success` |
  | View Content (standard) | `challenge_view` | `fb_content_type: challenge` |
  | Achieve Level (standard) | `level_up` | `fb_level` |
  | Unlock Achievement (standard) | the **first** `submission_uploaded` on the device | `fb_description: first_challenge_submitted` |
  | `challenge_submitted` (custom) | every `submission_uploaded` | none |

  App campaigns can only optimise for standard events, so the first submission (the
  best "real player" signal) also goes out as Unlock Achievement. A SharedPreferences
  flag records that it was sent. It is set only after a real send, so a device where
  Meta is off can still send it later. Spend Credits isn't used: Aura is never spent
  in the app (coupons are rewards). Purchase isn't used: there are no real-money
  purchases.

  Sign-up happens before
  `Dashboard`, so events logged before `start()` settles are queued (up to 20), then
  sent or dropped. Meta gets no user id, no challenge id and no PII.
- Firebase stays "no ads": its ad-ID collection and ad consents are still denied. Only
  Meta gets the advertising ID.
- The client token is in Info.plist / `strings.xml`. Meta designs it to ship inside
  the app; it isn't a secret.

## Consequences

- **Store paperwork must change before this ships to `prototype`:**
  - App Store Connect privacy labels: Device ID, Product Interaction and Advertising
    Data, marked **used for tracking**. Review notes should say the ATT prompt appears
    after sign-in.
  - Play Console data safety: Device or other IDs plus App interactions, **shared**
    with a third party for **advertising or marketing** and analytics. Also set the
    Advertising ID declaration to "yes".
- Meta Events Manager won't see iOS users who decline ATT, or anyone who installs but
  never signs in. That's the price of option 3. Option 2 can be revisited in a new ADR.
- Android has no opt-in. If DPDP or GDPR consent becomes required for our audience,
  `start()` is the single place to put a consent gate on Android.
- Meta app setup: both platforms need registering on Meta app 1848777889506666:
  iOS `com.onadsgroup.auraapp` (plus `com.onadsgroup.auraapp.prototype` if that
  Codemagic workflow's builds should report), Android `com.onadsgroup.auraapp` with
  the Play App Signing key hash.
- Building iOS needs Xcode 26.4+ (Codemagic uses `xcode: latest`) and iOS 15
  (already the minimum).

## Verification

- `test/core/services/meta_ads_service_test.dart`:
  - ATT allowed: the SDK starts. ATT denied: nothing is sent.
  - Android: the SDK starts with no prompt.
  - An SDK start failure is swallowed.
  - A queued sign-up is flushed after consent.
  - `start()` runs only once.
  - `AnalyticsService` forwards exactly the three events, with no challenge id.
- Manual, once built: Meta Events Manager → Test Events shows `Install` /
  `Activate App` and `Complete Registration` from a device. On iOS, allow then deny ATT
  (Settings → Privacy → Tracking) and check that a denied device sends nothing.
