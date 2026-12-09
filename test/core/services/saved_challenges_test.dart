import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/core/services/auth_api_service.dart';
import 'package:aura_app/core/services/challenges_service.dart';

// Tester report, 8 Dec 2026: the profile had a Saved tab but no way to save,
// and the list read `challenges` while the API sends `responses`, so the tab
// stayed empty even with saved challenges.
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

  http.Response json(Map<String, dynamic> body, [int status = 200]) =>
      http.Response(jsonEncode(body), status);

  test('the saved list is read from `responses`', () async {
    ApiClient.httpClient = MockClient((req) async {
      expect(req.url.path, endsWith('/profile/saved-challenges'));
      return json({
        'status': 'success',
        'data': {
          'responses': [
            {'_id': 'c1', 'title': 'Floss'},
          ],
          'totalCount': 1,
        },
      });
    });

    final saved = await AuthApiService().fetchSavedChallenges();

    expect(saved.map((c) => c['_id']), ['c1']);
  });

  test('saving PUTs and unsaving DELETEs the challenge', () async {
    final seen = <String>[];
    ApiClient.httpClient = MockClient((req) async {
      seen.add('${req.method} ${req.url.path}');
      final saved = req.method == 'PUT';
      return json({
        'status': 'success',
        'data': {'challengeId': 'c1', 'saved': saved},
      });
    });

    expect(await AuthApiService().setChallengeSaved('c1', true), isTrue);
    expect(await AuthApiService().setChallengeSaved('c1', false), isFalse);
    expect(seen, [
      'PUT /api/v1/profile/saved-challenges/c1',
      'DELETE /api/v1/profile/saved-challenges/c1',
    ]);
  });

  test('a failed save returns null so the screen keeps the old state', () async {
    ApiClient.httpClient = MockClient(
      (_) async => json({'status': 'fail', 'message': 'Challenge not found.'}, 404),
    );
    expect(await AuthApiService().setChallengeSaved('gone', true), isNull);
  });

  // Phone test, 9 Dec 2026: the Saved tab said "Nothing saved yet" right after a
  // save, because the profile stays alive between visits and never refetched.
  test('a save or unsave tells listeners to reload; a failure does not', () async {
    var reloads = 0;
    void listener() => reloads++;
    AuthApiService.savedChallengesVersion.addListener(listener);
    addTearDown(
        () => AuthApiService.savedChallengesVersion.removeListener(listener));

    ApiClient.httpClient = MockClient((req) async => json({
          'status': 'success',
          'data': {'challengeId': 'c1', 'saved': req.method == 'PUT'},
        }));
    await AuthApiService().setChallengeSaved('c1', true);
    await AuthApiService().setChallengeSaved('c1', false);
    expect(reloads, 2);

    ApiClient.httpClient = MockClient(
      (_) async => json({'status': 'fail', 'message': 'Challenge not found.'}, 404),
    );
    await AuthApiService().setChallengeSaved('gone', true);
    expect(reloads, 2);
  });

  test('isSaved survives normaliseChallenge', () {
    expect(normaliseChallenge({'_id': 'c1', 'isSaved': true})['isSaved'], isTrue);
    expect(normaliseChallenge({'_id': 'c1'})['isSaved'], isFalse);
  });
}
