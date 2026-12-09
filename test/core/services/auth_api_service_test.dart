import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/core/services/auth_api_service.dart';

// Regression coverage for the "Refer a friend" card silently disappearing
// from MyAccountScreen: fetchReferralStats() was requesting the nonexistent
// path '/profile/referral' (per the live spec, the referral-code endpoint is
// GET /referrals — '/profile/referrals/list' is a different, paginated
// endpoint used by fetchReferralsList()). The bad path 404'd, the try/catch
// swallowed it into a null return, and _buildReferralCard responds to an
// empty referralCode by rendering SizedBox.shrink() with no visible error.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'api_access_token': 'token',
      'api_refresh_token': 'refresh',
      'api_user_id': 'user-1',
    });
  });

  tearDown(() {
    ApiClient.httpClient = http.Client();
  });

  test('fetchReferralStats hits GET /referrals and returns the referral map',
      () async {
    String? requestedPath;
    ApiClient.httpClient = MockClient((request) async {
      requestedPath = request.url.path;
      return http.Response(
        jsonEncode({
          'status': 'success',
          'data': {
            'referral': {'referralCode': 'SKW6GRR6', 'totalReferrals': 3},
          },
        }),
        200,
      );
    });

    final result = await AuthApiService().fetchReferralStats();

    expect(requestedPath!.endsWith('/referrals'), isTrue,
        reason: 'the referral-code endpoint per the live spec is GET '
            '/referrals, not /profile/referral (got $requestedPath)');
    expect(result?['referralCode'], 'SKW6GRR6');
    expect(result?['totalReferrals'], 3);
  });

  test('fetchReferralStats returns null when the backend 404s', () async {
    ApiClient.httpClient = MockClient((request) async {
      return http.Response(
        jsonEncode({'status': 'fail', 'message': 'Not found'}),
        404,
      );
    });

    expect(await AuthApiService().fetchReferralStats(), isNull);
  });

  // Regression coverage for referral deep links being a no-op end-to-end:
  // main.dart stashes the incoming code in 'pending_referral_code' prefs, but
  // nothing ever sent it to the backend — setup_screen.dart just deleted the
  // pref on onboarding completion. AuthApiService had no method to apply a
  // code at all, so the deep link's captured code was silently discarded.
  test(
      'applyReferralCode POSTs the code to /referrals/apply and reports it applied '
      'on success', () async {
    String? requestedPath;
    Map<String, dynamic>? requestedBody;
    ApiClient.httpClient = MockClient((request) async {
      requestedPath = request.url.path;
      requestedBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(jsonEncode({'status': 'success'}), 200);
    });

    final result = await AuthApiService().applyReferralCode('SKW6GRR6');

    expect(requestedPath!.endsWith('/referrals/apply'), isTrue,
        reason: 'expected POST /referrals/apply, got $requestedPath');
    // The backend takes the invite code as `code` (#90).
    expect(requestedBody?['code'], 'SKW6GRR6');
    expect(result.outcome, ReferralApplyOutcome.applied);
    expect(result.done, isTrue);
  });

  test(
      'applyReferralCode reports an account that already used a code (409) '
      'without throwing', () async {
    ApiClient.httpClient = MockClient((request) async {
      return http.Response(
        jsonEncode({'status': 'fail', 'message': 'Code already used'}),
        409,
      );
    });

    final result = await AuthApiService().applyReferralCode('SKW6GRR6');
    expect(result.outcome, ReferralApplyOutcome.alreadyLinked);
    expect(result.message, 'Code already used');
    expect(result.done, isTrue, reason: 'onboarding moves on: the account is already linked');
  });

  test('fetchReferralStatsDetail hits GET /referrals/stats and returns the stats map',
      () async {
    String? requestedPath;
    ApiClient.httpClient = MockClient((request) async {
      requestedPath = request.url.path;
      return http.Response(
        jsonEncode({
          'status': 'success',
          'data': {'totalReferrals': 4, 'auraEarned': 200, 'recentActivity': []},
        }),
        200,
      );
    });

    final result = await AuthApiService().fetchReferralStatsDetail();

    expect(requestedPath!.endsWith('/referrals/stats'), isTrue,
        reason: 'expected GET /referrals/stats, got $requestedPath');
    expect(result?['totalReferrals'], 4);
    expect(result?['auraEarned'], 200);
  });

  test('fetchReferralStatsDetail returns null when the backend errors', () async {
    ApiClient.httpClient = MockClient((request) async {
      return http.Response(jsonEncode({'status': 'fail'}), 500);
    });

    expect(await AuthApiService().fetchReferralStatsDetail(), isNull);
  });

  // Rewards / leaderboard-voucher coverage moved to
  // test/core/services/rewards_service_test.dart alongside RewardsService.

  // Regression coverage for the missing App Store / Play Store account-
  // deletion requirement (Apple Guideline 5.1.1(v)): there was no client
  // method at all for `DELETE /profile` even though the backend has
  // supported it since ADR 098.
  group('deleteAccount', () {
    test(
        'DELETEs /profile, clears the session, and returns '
        'the scheduled hard-delete date', () async {
      String? requestedMethod;
      String? requestedPath;
      ApiClient.httpClient = MockClient((request) async {
        requestedMethod = request.method;
        requestedPath = request.url.path;
        return http.Response(
          jsonEncode({
            'status': 'success',
            'deletionScheduledFor': '2026-10-07T00:00:00.000Z',
          }),
          200,
        );
      });

      final result = await AuthApiService().deleteAccount();

      expect(requestedMethod, 'DELETE');
      expect(requestedPath!.endsWith('/profile'), isTrue,
          reason: 'expected DELETE /profile, got $requestedPath');
      expect(result, DateTime.utc(2026, 10, 7));
      expect(await ApiClient().isLoggedIn(), isFalse,
          reason: 'a successful deletion request must clear the local '
              'session — the backend has already revoked every refresh '
              'token server-side');
    });

    test('omits the request body entirely when no reason is given', () async {
      String? sentBody;
      ApiClient.httpClient = MockClient((request) async {
        sentBody = request.body;
        return http.Response(jsonEncode({'status': 'success'}), 200);
      });

      final result = await AuthApiService().deleteAccount();

      expect(sentBody, isEmpty);
      expect(result, isNull);
    });

    test('throws the backend message and leaves the session intact on failure',
        () async {
      ApiClient.httpClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'status': 'fail', 'message': 'Cannot delete an admin account'}),
          403,
        );
      });

      await expectLater(
        () => AuthApiService().deleteAccount(),
        throwsA('Cannot delete an admin account'),
      );
      expect(await ApiClient().isLoggedIn(), isTrue,
          reason: 'a failed deletion request must not sign the user out');
    });
  });
}
