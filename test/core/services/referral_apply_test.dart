import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/core/services/auth_api_service.dart';

// Regression: the app sent {'referralCode': ...} but the backend reads `code`,
// so every invite was rejected with 422 and the error was swallowed. The code
// must go out as `code`, and the outcome must say what happened.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'api_access_token': 't',
      'api_refresh_token': 'r',
      'api_user_id': 'u1',
    });
  });
  tearDown(() => ApiClient.httpClient = http.Client());

  http.Response json(Map<String, dynamic> body, int status) =>
      http.Response(jsonEncode(body), status);

  test('sends the code as `code`, trimmed and upper-cased', () async {
    late http.Request seen;
    ApiClient.httpClient = MockClient((req) async {
      seen = req;
      return json({'status': 'success', 'data': {'applied': true}}, 200);
    });

    final result = await AuthApiService().applyReferralCode(' ab12cd34 ');

    expect(seen.url.path, endsWith('/referrals/apply'));
    expect(jsonDecode(seen.body), {'code': 'AB12CD34'});
    expect(result.outcome, ReferralApplyOutcome.applied);
    expect(result.done, isTrue);
  });

  test('a wrong code comes back rejected with the server reason', () async {
    ApiClient.httpClient = MockClient(
      (_) async => json({'status': 'fail', 'message': 'Referral code not found.'}, 404),
    );

    final result = await AuthApiService().applyReferralCode('NOPE1234');

    expect(result.outcome, ReferralApplyOutcome.rejected);
    expect(result.message, 'Referral code not found.');
    expect(result.done, isFalse);
  });

  test('409 (account already used an invite) counts as done', () async {
    ApiClient.httpClient = MockClient(
      (_) async => json({'status': 'fail', 'message': 'You have already used an invite code.'}, 409),
    );

    final result = await AuthApiService().applyReferralCode('AB12CD34');

    expect(result.outcome, ReferralApplyOutcome.alreadyLinked);
    expect(result.done, isTrue);
  });

  test('a server or network failure is failed, never thrown', () async {
    ApiClient.httpClient = MockClient((_) async => throw http.ClientException('offline'));

    final result = await AuthApiService().applyReferralCode('AB12CD34');

    expect(result.outcome, ReferralApplyOutcome.failed);
    expect(result.done, isFalse);
  });
}
