import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/core/services/app_config_service.dart';
import 'package:aura_app/features/leaderboard/leaderboard_screen.dart';

import '../ai_ads/ai_ads_fake_backend.dart';

// Top Creators (client, 30 Nov 2026; backend ADR 158): a third Aura Farmers
// tab ranking creators by players, with Founder crowns, the same region and
// time filters, and the viewer's standing — shown only while the admin has it
// switched on.
void main() {
  late FakeAiAdsBackend backend;

  Map<String, dynamic> creator(
    String id,
    String name,
    int players,
    int rank, {
    bool founder = false,
  }) => {
    '_id': id,
    'displayName': name,
    'profileName': name.toLowerCase(),
    'score': players,
    'rank': rank,
    'isFounder': founder,
  };

  setUp(() {
    AppConfigService.instance.creatorLeaderboard.value = true;
    backend = FakeAiAdsBackend();
    backend.on('GET /profile', {
      'user': {'_id': 'creator-1', 'displayName': 'Yash'},
    });
    backend.on('GET /leaderboard', {'responses': [], 'totalCount': 0});
    backend.on('GET /leaderboard/challenges', {
      'responses': [],
      'totalCount': 0,
    });
    backend.routes['GET /leaderboard/creators'] =
        (req) => FakeAiAdsBackend.ok({
          'enabled': true,
          'responses': [
            creator('c1', 'Riya', 2340, 1, founder: true),
            creator('c2', 'Kabir', 1904, 2),
            creator('c3', 'Meera', 1512, 3),
            creator('c4', 'Arjun', 1288, 4, founder: true),
          ],
          'totalCount': 4,
          'me': {'rank': 14, 'score': 146, 'gapToFirst': 2194, 'gapToNext': 23},
          'region': {
            'country': {'_id': 'in', 'name': 'India'},
            'city': {'_id': 'amr', 'name': 'Amravati'},
          },
        });
  });
  tearDown(FakeAiAdsBackend.reset);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> open(WidgetTester tester, {int tab = LeaderboardScreen.creatorsTab}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: LeaderboardScreen(initialTab: tab)),
    );
    await settle(tester);
  }

  testWidgets(
    'Creators ranks by players, crowns Founders, pins your standing',
    (tester) async {
      await open(tester);
      expect(find.text('Creators'), findsOneWidget);
      expect(find.text('Riya 👑'), findsWidgets);
      expect(find.text('Arjun 👑'), findsOneWidget);
      expect(find.text('Kabir'), findsWidgets);
      expect(find.text('2,194 players to #1 — lock in'), findsOneWidget);
      final calls = backend.calls('GET', '/leaderboard/creators');
      expect(calls.last.query['period'], 'all');
      expect(calls.last.query['scope'], 'global');
    },
  );

  testWidgets('switched off by an admin: no Creators tab', (tester) async {
    AppConfigService.instance.creatorLeaderboard.value = false;
    await open(tester, tab: 0);
    expect(find.text('Creators'), findsNothing);
    expect(find.text('Region'), findsOneWidget);
    expect(backend.calls('GET', '/leaderboard/creators'), isEmpty);
  });

  testWidgets('switching it on later adds the tab without a restart', (
    tester,
  ) async {
    AppConfigService.instance.creatorLeaderboard.value = false;
    await open(tester, tab: 0);
    AppConfigService.instance.creatorLeaderboard.value = true;
    await tester.pump();
    expect(find.text('Creators'), findsOneWidget);
  });
}
