import 'package:flutter/foundation.dart';
import 'api_client.dart';
import 'push_notification_service.dart';
import '../utils/legal_links.dart';
import 'leaderboard_consent_service.dart';

typedef AuthResult = ({
  String accessToken,
  String refreshToken,
  Map<String, dynamic> user,
  bool isNewUser,
  // True when this login just cancelled a pending self-service
  // deactivation/deletion request (ADR 022 on this repo, ADR 098 on the
  // backend) — the account is fully active again as of this login.
  bool deletionCancelled,
});

/// Outcome of a successful `/auth/otp/request`. The raw OTP is deliberately
/// absent — as of ADR 079/081 the backend never returns it in any environment;
/// Message Central delivers it by SMS and the client reads it via
/// [SmsOtpAutofill] or the user types it.
typedef OtpRequest = ({
  /// Lifetime of the code in seconds (`otp.validity_seconds`, admin-tunable,
  /// default 180). Used to bound the SMS-autofill wait / show an expiry hint.
  int validitySeconds,

  /// When the code stops being accepted, if the backend supplied it.
  DateTime? expiresAt,

  /// False when no new SMS went out because the code sent a moment ago is
  /// still live — Message Central refuses a second code until its own timer
  /// runs out (backend ADR 121). The user should enter the code they have.
  bool resent,

  /// The backend's user-facing message ("OTP sent successfully." /
  /// "We already sent a code to this number. Please enter that code.").
  String message,
});

class AuthApiService {
  final _client = ApiClient();

  /// Bumped after every successful save or unsave, so a screen that shows the
  /// saved list (the profile's Saved tab stays alive between visits) reloads it.
  static final ValueNotifier<int> savedChallengesVersion = ValueNotifier(0);

  /// Asks the backend to SMS a 6-digit OTP to [phone].
  ///
  /// Throws the backend's message on failure — notably a `429` when the resend
  /// cooldown (`otp.resend_cooldown_seconds`, default 60s) or the sliding
  /// request cap is hit; that message already reads as user-facing copy
  /// ("Please wait 58 seconds before requesting another OTP.").
  Future<OtpRequest> requestOtp({
    required String phone,
    required String countryCode,
  }) async {
    final res = await _client.post('/auth/otp/request', {
      'phone': phone,
      'countryCode': countryCode,
    });
    if (res['status'] != 'success') {
      throw res['message'] as String? ?? 'Failed to send OTP';
    }
    final data = res['data'] as Map<String, dynamic>? ?? const {};
    final expiresRaw = data['expiresAt'] as String?;
    return (
      validitySeconds: (data['validitySeconds'] as num?)?.toInt() ?? 180,
      expiresAt: expiresRaw == null ? null : DateTime.tryParse(expiresRaw),
      // Older backends omit `resent`; every send there was a fresh SMS.
      resent: data['resent'] as bool? ?? true,
      message: data['message'] as String? ?? 'OTP sent successfully',
    );
  }

  Future<AuthResult> verifyOtp({
    required String phone,
    required String countryCode,
    required String otp,
  }) async {
    final res = await _client.post('/auth/otp/verify', {
      'phone': phone,
      'countryCode': countryCode,
      'otp': otp,
    });
    if (res['status'] != 'success') {
      throw res['message'] as String? ?? 'Incorrect OTP. Please try again.';
    }
    final data = res['data'] as Map<String, dynamic>;
    final user = data['user'] as Map<String, dynamic>;
    await _client.saveSession(
      accessToken: data['accessToken'] as String,
      refreshToken: data['refreshToken'] as String,
      userId: user['id'] as String,
    );
    await _recordTermsAcceptance();
    return (
      accessToken: data['accessToken'] as String,
      refreshToken: data['refreshToken'] as String,
      user: user,
      isNewUser: data['isNewUser'] as bool,
      deletionCancelled: data['deletionCancelled'] as bool? ?? false,
    );
  }

  Future<Map<String, dynamic>?> getProfile() async {
    try {
      final res = await _client.get('/profile', auth: true);
      if (res['status'] == 'success') {
        final data = res['data'] as Map<String, dynamic>;
        return data['user'] as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  // Like [getProfile], but lets failures propagate instead of swallowing
  // them to `null`. Most callers just want "no profile, move on" and
  // already tolerate a null return, so this is additive rather than a
  // change to getProfile()'s contract. Callers that need to show the user
  // *why* the load failed (e.g. Dashboard's error screen, which used to
  // always claim "no internet" even for unrelated backend errors) should
  // use this and inspect the thrown error via humanizeError().
  Future<Map<String, dynamic>> getProfileOrThrow() async {
    final res = await _client.get('/profile', auth: true);
    if (res['status'] == 'success') {
      final data = res['data'] as Map<String, dynamic>;
      return data['user'] as Map<String, dynamic>;
    }
    throw Exception(res['message'] as String? ?? 'Failed to load profile');
  }

  Future<AuthResult> signInWithGoogle(String idToken) async {
    final res = await _client.post('/auth/google', {'idToken': idToken});
    if (res['status'] != 'success') {
      throw res['message'] as String? ?? 'Google sign-in failed';
    }
    return _saveAndReturn(res['data'] as Map<String, dynamic>);
  }

  Future<AuthResult> signInWithApple({
    required String idToken,
    required String authorizationCode,
  }) async {
    final res = await _client.post('/auth/apple', {
      'idToken': idToken,
      'authorizationCode': authorizationCode,
    });
    if (res['status'] != 'success') {
      throw res['message'] as String? ?? 'Apple sign-in failed';
    }
    return _saveAndReturn(res['data'] as Map<String, dynamic>);
  }

  Future<AuthResult> _saveAndReturn(Map<String, dynamic> data) async {
    final user = data['user'] as Map<String, dynamic>;
    final userId = (user['id'] ?? user['_id']) as String;
    await _client.saveSession(
      accessToken: data['accessToken'] as String,
      refreshToken: data['refreshToken'] as String,
      userId: userId,
    );
    await _recordTermsAcceptance();
    return (
      accessToken: data['accessToken'] as String,
      refreshToken: data['refreshToken'] as String,
      user: user,
      isNewUser: data['isNewUser'] as bool? ?? false,
      deletionCancelled: data['deletionCancelled'] as bool? ?? false,
    );
  }

  // Every sign-in path is gated on the required "I agree to the Terms" box (Apple 1.2), so a
  // successful sign-in IS the acceptance — record it (backend ADR 129). Best effort: a failed
  // record must never block sign-in; the next sign-in records it again.
  Future<void> _recordTermsAcceptance() async {
    // A new sign-in may be a different account — drop the cached consent.
    LeaderboardConsentService.instance.reset();
    try {
      await acceptTerms();
    } catch (_) {}
  }

  /// POST /profile/terms-acceptance — stamps when and which Terms version was accepted.
  Future<void> acceptTerms({String version = LegalLinks.termsVersion}) async {
    final res = await _client.post(
      '/profile/terms-acceptance',
      {'version': version},
      auth: true,
    );
    if (res['status'] != 'success') {
      throw res['message'] as String? ?? 'Could not record Terms acceptance';
    }
  }

  /// PUT /profile/leaderboard-consent — show me on public leaderboards, or not (Apple 5.1.2,
  /// backend ADR 129). Returns the stored status ('granted' | 'declined').
  Future<String> setLeaderboardConsent(bool granted) async {
    final res = await _client.put(
      '/profile/leaderboard-consent',
      {'granted': granted},
    );
    if (res['status'] != 'success') {
      throw res['message'] as String? ?? 'Could not save your leaderboard choice';
    }
    final data = res['data'] as Map<String, dynamic>;
    final consent = data['leaderboardConsent'] as Map<String, dynamic>?;
    return consent?['status'] as String? ?? (granted ? 'granted' : 'declined');
  }

  Future<void> logout() async {
    // Must run before clearSession() — deregistering needs the still-valid
    // access token, and the DeviceToken row would otherwise keep receiving
    // pushes for an account this device is no longer signed into.
    await PushNotificationService().deregisterCurrentDevice();
    final rt = await _client.refreshToken;
    if (rt != null) {
      try {
        await _client.post('/auth/logout', {'refreshToken': rt}, auth: true);
      } catch (_) {}
    }
    await _client.clearSession();
    LeaderboardConsentService.instance.reset();
  }

  /// Revokes every refresh token for this user (all devices), then clears
  /// the local session. Access tokens on other devices stay valid until they
  /// naturally expire (max 15 minutes).
  Future<void> logoutAll() async {
    await PushNotificationService().deregisterCurrentDevice();
    try {
      await _client.post('/auth/logout-all', {}, auth: true);
    } catch (_) {}
    await _client.clearSession();
    LeaderboardConsentService.instance.reset();
  }

  /// Requests deletion of the signed-in user's account (ADR 098 on the
  /// backend, superseding ADR 095 — no longer an instant erasure). The
  /// account is deactivated immediately and permanently hard-deleted after
  /// an admin-configured grace period (the returned [DateTime]) unless the
  /// user logs back in before then, which auto-cancels it, or calls
  /// [cancelPendingDeletion] explicitly. Revokes every refresh token
  /// server-side and clears the local session either way — the caller
  /// should navigate to [PhoneAuthScreen] immediately after this returns.
  ///
  /// Required by App Store Guideline 5.1.1(v) and Google Play's account
  /// deletion policy: in-app self-service deletion, no support ticket.
  Future<DateTime?> deleteAccount() async {
    await PushNotificationService().deregisterCurrentDevice();
    final res = await _client.delete('/profile', auth: true);
    if (res['status'] != 'success') {
      throw res['message'] as String? ?? 'Failed to delete account';
    }
    final raw = res['deletionScheduledFor'] as String?;
    await _client.clearSession();
    LeaderboardConsentService.instance.reset();
    return raw == null ? null : DateTime.tryParse(raw);
  }

  /// Deactivates the signed-in user's account with no deletion scheduled
  /// (ADR 022/098) — reversible any time by simply logging back in, which
  /// auto-reactivates it. Revokes every refresh token server-side and
  /// clears the local session — the caller should navigate to
  /// [PhoneAuthScreen] immediately after this returns.
  Future<void> deactivateAccount() async {
    await PushNotificationService().deregisterCurrentDevice();
    final res = await _client.post('/profile/deactivate', {}, auth: true);
    if (res['status'] != 'success') {
      throw res['message'] as String? ?? 'Failed to deactivate account';
    }
    await _client.clearSession();
    LeaderboardConsentService.instance.reset();
  }

  /// Cancels a pending deactivation/deletion request without requiring a
  /// fresh login — only meaningful while the caller's current access token
  /// is still valid (i.e. called right after [deleteAccount]/
  /// [deactivateAccount], before the app navigates away and the token
  /// naturally expires).
  Future<void> cancelPendingDeletion() async {
    final res = await _client.post('/profile/deletion/cancel', {}, auth: true);
    if (res['status'] != 'success') {
      throw res['message'] as String? ?? 'Failed to cancel account deletion';
    }
  }

  /// Downloads the signed-in user's data as an `.xlsx` workbook (profile,
  /// submissions, challenges authored, Aura transactions, follows).
  Future<Uint8List> exportMyData() {
    return _client.getBytes('/profile/export', auth: true);
  }

  Future<void> updateProfile({
    required String gender,
    String? displayName,
    String? username,
    DateTime? dateOfBirth,
  }) async {
    final res = await _client.patch('/profile', {
      'gender': gender,
      if (displayName != null) 'displayName': displayName,
      // Backend field is `profileName`, not `username` (per Joi schema shared
      // by backend team) — Dart-side param name kept as `username` since that's
      // the UI concept everywhere else in the client.
      if (username != null) 'profileName': username,
      // Backend expects ISO 8601 `YYYY-MM-DD`.
      if (dateOfBirth != null)
        'dateOfBirth':
            '${dateOfBirth.year.toString().padLeft(4, '0')}-'
            '${dateOfBirth.month.toString().padLeft(2, '0')}-'
            '${dateOfBirth.day.toString().padLeft(2, '0')}',
    });
    if (res['status'] != 'success') {
      throw res['message'] as String? ?? 'Failed to update profile';
    }
  }

  Future<Map<String, dynamic>> getAvatarUploadUrl(String contentType) async {
    final res = await _client.get(
        '/profile/avatar/upload-url?contentType=$contentType',
        auth: true);
    if (res['status'] != 'success') {
      throw res['message'] as String? ?? 'Failed to get upload URL';
    }
    return res['data'] as Map<String, dynamic>;
  }

  Future<void> updateAvatar(String avatarUrl) async {
    final res = await _client.patch('/profile/avatar', {'avatarUrl': avatarUrl});
    if (res['status'] != 'success') {
      throw res['message'] as String? ?? 'Failed to update avatar';
    }
  }

  Future<List<Map<String, dynamic>>> fetchMyVideos({
    int page = 1,
    int limit = 10,
  }) async {
    try {
      final res = await _client.get(
          '/profile/videos?page=$page&limit=$limit',
          auth: true);
      if (res['status'] == 'success') {
        final data = res['data'] as Map<String, dynamic>;
        // Same paginated-list envelope as /profile/aura/history — the array
        // is wrapped under `responses`, not `videos` (verified live via
        // GET /profile/videos on 2026-07-31).
        return (data['responses'] as List? ??
                data['videos'] as List? ??
                [])
            .cast<Map<String, dynamic>>();
      }
    } catch (_) {}
    return [];
  }

  Future<List<Map<String, dynamic>>> fetchSavedChallenges({
    int page = 1,
    int limit = 10,
  }) async {
    try {
      final res = await _client.get(
          '/profile/saved-challenges?page=$page&limit=$limit',
          auth: true);
      if (res['status'] == 'success') {
        final data = res['data'] as Map<String, dynamic>;
        // The paginated envelope wraps the list under `responses`, like
        // /profile/videos; it never sent `challenges`, so the tab stayed empty.
        return (data['responses'] as List? ??
                data['challenges'] as List? ??
                data['savedChallenges'] as List? ??
                [])
            .cast<Map<String, dynamic>>();
      }
    } catch (_) {}
    return [];
  }

  /// Saves (`saved: true`) or unsaves a challenge. Returns whether it is saved
  /// afterwards, or null when the call failed (the caller keeps the old state).
  Future<bool?> setChallengeSaved(String challengeId, bool saved) async {
    try {
      final path = '/profile/saved-challenges/$challengeId';
      final res = saved
          ? await _client.put(path, const {})
          : await _client.delete(path, auth: true);
      if (res['status'] == 'success') {
        final data = res['data'];
        savedChallengesVersion.value++;
        return data is Map && data['saved'] is bool
            ? data['saved'] as bool
            : saved;
      }
    } catch (_) {}
    return null;
  }

Future<List<Map<String, dynamic>>> fetchAuraHistory({
    int page = 1,
    int limit = 10,
  }) async {
    try {
      final res = await _client.get(
          '/profile/aura/history?page=$page&limit=$limit',
          auth: true);
      if (res['status'] == 'success') {
        final data = res['data'] as Map<String, dynamic>;
        // Live response wraps the list as `responses` (verified via
        // GET /profile/aura/history on 2026-07-31); `transactions`/`history`
        // kept as fallbacks in case the backend's field name changes again.
        return (data['responses'] as List? ??
                data['transactions'] as List? ??
                data['history'] as List? ??
                [])
            .cast<Map<String, dynamic>>();
      }
    } catch (_) {}
    return [];
  }

  Future<Map<String, dynamic>?> fetchReferralStats() async {
    try {
      final res = await _client.get('/referrals', auth: true);
      if (res['status'] == 'success') {
        final data = res['data'] as Map<String, dynamic>;
        return data['referral'] as Map<String, dynamic>?;
      }
    } catch (_) {}
    return null;
  }

  // GET /referrals/stats has no per-item schema in Swagger beyond "total
  // referrals made, aura earned from referrals, and recent activity" — field
  // names are guessed defensively, same pattern as elsewhere in this file.
  // Distinct from fetchReferralStats() (GET /referrals), which only returns
  // the code + a bare count.
  Future<Map<String, dynamic>?> fetchReferralStatsDetail() async {
    try {
      final res = await _client.get('/referrals/stats', auth: true);
      if (res['status'] == 'success') {
        final data = res['data'] as Map<String, dynamic>;
        return (data['stats'] as Map<String, dynamic>?) ?? data;
      }
    } catch (_) {}
    return null;
  }

  Future<int> fetchAuraBalance() async {
    try {
      final res = await _client.get('/aura/balance', auth: true);
      if (res['status'] == 'success') {
        final data = res['data'] as Map<String, dynamic>;
        return (data['auraPoints'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {}
    return 0;
  }

  Future<Map<String, dynamic>?> fetchStreak() async {
    try {
      final res = await _client.get('/profile/streak', auth: true);
      if (res['status'] == 'success') {
        final data = res['data'] as Map<String, dynamic>;
        return data['streak'] as Map<String, dynamic>?;
      }
    } catch (_) {}
    return null;
  }

  Future<List<Map<String, dynamic>>> fetchReferralsList({
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final res = await _client.get(
          '/profile/referrals/list?page=$page&limit=$limit',
          auth: true);
      if (res['status'] == 'success') {
        final data = res['data'] as Map<String, dynamic>;
        return (data['referrals'] as List? ??
                data['docs'] as List? ??
                data['items'] as List? ??
                [])
            .cast<Map<String, dynamic>>();
      }
    } catch (_) {}
    return [];
  }

  /// Applies a friend's invite code to the signed-in account.
  ///
  /// The backend reads the code from `code` (it also accepts the old
  /// `referralCode`, which this app sent before 3 Dec 2026 and which the
  /// backend rejected with 422 until then — no invite was ever applied).
  /// Never throws: the outcome says what happened, so onboarding can show
  /// the server's reason instead of silently dropping the code.
  Future<ReferralApplyResult> applyReferralCode(String code, {String? source}) async {
    final normalized = code.trim().toUpperCase();
    try {
      final res = await _client.send(
        'POST',
        '/referrals/apply',
        // `source`: the code came from a Founding Creator link (backend ADR 182).
        body: {'code': normalized, if (source != null) 'source': source},
      );
      if (res.ok) return const ReferralApplyResult(ReferralApplyOutcome.applied);
      // 409: this account already used an invite code (or this one).
      if (res.statusCode == 409) {
        return ReferralApplyResult(ReferralApplyOutcome.alreadyLinked, res.message);
      }
      // 400/404/422: the code itself is wrong, used up, expired or the user's own.
      if (res.statusCode >= 400 && res.statusCode < 500) {
        return ReferralApplyResult(ReferralApplyOutcome.rejected, res.message);
      }
      return ReferralApplyResult(ReferralApplyOutcome.failed, res.message);
    } catch (_) {
      return const ReferralApplyResult(
        ReferralApplyOutcome.failed,
        "Couldn't reach the server.",
      );
    }
  }

  // Rewards (`/profile/rewards`) and leaderboard vouchers
  // (`/profile/offer-vouchers`) moved to RewardsService — see
  // core/services/rewards_service.dart.

  Future<bool> isLoggedIn() => _client.isLoggedIn();

  Future<String?> get currentUserId => _client.userId;
}

/// What applying an invite code did (see [AuthApiService.applyReferralCode]).
enum ReferralApplyOutcome {
  /// Linked to the friend; invite Aura paid if the offer is live.
  applied,

  /// The account already used an invite code: nothing more to do.
  alreadyLinked,

  /// The code is wrong, expired, used up, or the user's own.
  rejected,

  /// The server couldn't be reached or failed: worth trying again.
  failed,
}

class ReferralApplyResult {
  final ReferralApplyOutcome outcome;

  /// The server's reason, when there is one.
  final String? message;

  const ReferralApplyResult(this.outcome, [this.message]);

  /// Onboarding can move on (the code is applied, or was already).
  bool get done =>
      outcome == ReferralApplyOutcome.applied ||
      outcome == ReferralApplyOutcome.alreadyLinked;
}
