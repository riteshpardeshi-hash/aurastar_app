import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/features/creator/screens/creator_activity_screen.dart';
import 'package:aura_app/features/creator/screens/creator_challenge_status_screen.dart';
import 'package:aura_app/features/creator/screens/creator_challenges_screen.dart';
import 'package:aura_app/features/creator/screens/creator_insights_screen.dart';
import 'package:aura_app/features/creator/screens/creator_settings_screen.dart';

// Creator HQ (client's pick P1, 30 Nov 2026): this week's numbers, live
// challenges with progress to their player target, tool tiles, floating +.
void main() {
  late bool fail;
  late Map<String, dynamic> hq;

  setUp(() {
    fail = false;
    hq = {
      'week': {'views': 12400, 'entries': 318, 'newFollowers': 46},
      'live': [
        {
          'challengeId': 'ch1',
          'title': 'Cross-eyed focus',
          'thumbnailUrl': null,
          'participants': 14,
          'target': 20,
          'toGo': 6,
          'targetHit': false,
        },
        {
          'challengeId': 'ch2',
          'title': 'Jump rope 60s',
          'participants': 20,
          'target': 20,
          'toGo': 0,
          'targetHit': true,
        },
      ],
      'liveCount': 2,
      'totalChallenges': 7,
      'targetRewardAura': 200,
    };
    FlutterSecureStorage.setMockInitialValues({
      'api_access_token': 'token',
      'api_refresh_token': 'refresh',
      'api_user_id': 'creator-1',
    });
    SharedPreferences.setMockInitialValues({});
    ApiClient.httpClient = MockClient((req) async {
      if (req.url.path.endsWith('/creator/hq')) {
        if (fail) {
          return http.Response(
            jsonEncode({'status': 'error', 'message': 'boom'}),
            500,
          );
        }
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {'hq': hq},
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'status': 'success', 'data': {}}), 200);
    });
  });
  tearDown(() => ApiClient.httpClient = http.Client());

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CreatorActivityScreen()));
    await settle(tester);
  }

  testWidgets('shows this week, live challenges with target progress, tools', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Creator HQ ✦'), findsOneWidget);
    expect(find.text('12.4K'), findsOneWidget);
    expect(find.text('318'), findsOneWidget);
    expect(find.text('+46'), findsOneWidget);
    expect(find.text('Cross-eyed focus'), findsOneWidget);
    expect(find.text('14 / 20 players · 6 more for +200 Aura'), findsOneWidget);
    expect(find.text('20 / 20 · target hit, W 🏆'), findsOneWidget);
    expect(find.text('7 total · 2 live'), findsOneWidget);
    expect(find.byKey(const Key('create-challenge-fab')), findsOneWidget);
  });

  testWidgets('a live challenge opens its status; tiles and cog open theirs', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('creator-hq-live-ch1')));
    await settle(tester);
    expect(
      tester
          .widget<CreatorChallengeStatusScreen>(
            find.byType(CreatorChallengeStatusScreen),
          )
          .challengeId,
      'ch1',
    );

    for (final (key, type) in [
      ('creator-hq-challenges', CreatorChallengesScreen),
      ('creator-hq-insights', CreatorInsightsScreen),
      ('creator-hq-settings', CreatorSettingsScreen),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await open(tester);
      await tester.tap(find.byKey(Key(key)));
      await settle(tester);
      expect(find.byType(type), findsOneWidget, reason: key);
    }
  });

  testWidgets(
    'per-player Aura (ADR 158): no target-bonus promise, Founder chip',
    (tester) async {
      hq['targetRewardAura'] = 0;
      hq['auraPerPlayer'] = 2;
      hq['founder'] = {'isFounder': true, 'multiplier': 2};
      await open(tester);
      expect(find.text('14 / 20 players · 6 to go'), findsOneWidget);
      expect(find.textContaining('+200 Aura'), findsNothing);
      expect(
        find.text('+2 Aura for every new player in each challenge ✦'),
        findsOneWidget,
      );
      expect(find.text('👑 FOUNDER ×2'), findsOneWidget);
    },
  );

  testWidgets('no live challenges: a nudge to tap +', (tester) async {
    hq['live'] = [];
    hq['liveCount'] = 0;
    await open(tester);
    expect(find.byKey(const Key('creator-hq-empty')), findsOneWidget);
  });

  testWidgets('a failed load offers a retry and keeps the tools', (
    tester,
  ) async {
    fail = true;
    await open(tester);
    expect(find.byKey(const Key('creator-hq-retry')), findsOneWidget);
    expect(find.byKey(const Key('creator-hq-challenges')), findsOneWidget);
    fail = false;
    await tester.tap(find.byKey(const Key('creator-hq-retry')));
    await settle(tester);
    expect(find.text('Cross-eyed focus'), findsOneWidget);
  });
}
