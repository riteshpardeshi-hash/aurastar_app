import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/features/arcade/services/arcade_progress_service.dart';
import 'package:aura_app/features/arcade/services/arcade_score_api.dart';

// Phone test, 14 Dec 2026: after logging out and in as another account, the Arcade showed the
// first account's best (Flash Tap "Best 71"). Progress and unsent runs were saved per phone.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('signing out forgets the arcade progress and unsent runs', () async {
    FlutterSecureStorage.setMockInitialValues({'api_access_token': 't', 'api_user_id': 'user-a'});
    SharedPreferences.setMockInitialValues({
      'aura_arcade_daily_progress': jsonEncode({
        'scale': 100,
        'streak': 3,
        'bestScores': {'aura-flash-tap': 71},
      }),
      kArcadePendingScoresKey: jsonEncode({'odd-shade': 40}),
    });
    expect((await ArcadeProgressService.load()).bestScores['aura-flash-tap'], 71);
    expect(await ArcadeScoreApi.pendingScores(), isNotEmpty);

    await ApiClient().clearSession();

    expect((await ArcadeProgressService.load()).bestScores, isEmpty);
    expect(await ArcadeScoreApi.pendingScores(), isEmpty);
  });
}
