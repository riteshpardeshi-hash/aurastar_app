import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/core/services/screen_cache.dart';
import 'package:aura_app/features/challenges/screens/all_general_challenges_screen.dart';

// Challenge types (backend ADR 171): the 🕺 / 🎤 / 🎭 chips filter the
// challenges grid on the server (it's paged), and "All" brings everything back.
Map<String, dynamic> _challenge(String id, String type) => {
  '_id': id,
  'title': 'Challenge $id',
  'videoUrl': '',
  'creatorId': 'system',
  'challengeType': type,
};

void main() {
  final requestedTypes = <String?>[];

  setUp(() {
    requestedTypes.clear();
    ScreenCache.clear();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({
      'api_access_token': 'test-access-token',
      'api_refresh_token': 'test-refresh-token',
      'api_user_id': 'user-1',
    });
    ApiClient.httpClient = MockClient((request) async {
      if (!request.url.path.endsWith('/challenges')) {
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {'categories': []},
          }),
          200,
        );
      }
      final type = request.url.queryParameters['challengeType'];
      requestedTypes.add(type);
      final list = switch (type) {
        null => [_challenge('m1', 'moves'), _challenge('v1', 'voice')],
        'voice' => [_challenge('v1', 'voice')],
        _ => <Map<String, dynamic>>[],
      };
      return http.Response(
        jsonEncode({
          'status': 'success',
          'data': {'challenges': list},
        }),
        200,
      );
    });
  });

  tearDown(() => ApiClient.httpClient = http.Client());

  // The challenges grid (the categories teaser above it is a grid too).
  int gridCount(WidgetTester tester) => tester
      .widgetList<SliverGrid>(find.byType(SliverGrid))
      .map((g) => g.delegate)
      .whereType<SliverChildBuilderDelegate>()
      .single
      .childCount!;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('a type chip filters on the server, "All" clears it, and an '
      'empty type says so', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: AllGeneralChallengesScreen()),
    );
    await settle(tester);
    expect(requestedTypes.last, isNull);
    expect(gridCount(tester), 2);

    await tester.tap(find.byKey(const Key('type-chip-voice')));
    await settle(tester);
    expect(requestedTypes.last, 'voice');
    expect(gridCount(tester), 1);

    await tester.tap(find.byKey(const Key('type-chip-performance')));
    await settle(tester);
    expect(requestedTypes.last, 'performance');
    expect(find.byKey(const Key('challenges-empty')), findsOneWidget);
    expect(find.textContaining('Performance challenges yet'), findsOneWidget);

    await tester.tap(find.byKey(const Key('type-chip-all')));
    await settle(tester);
    expect(requestedTypes.last, isNull);
    expect(gridCount(tester), 2);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });
}
