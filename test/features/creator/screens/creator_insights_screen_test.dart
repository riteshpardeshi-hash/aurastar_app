import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/core/services/app_config_service.dart';
import 'package:aura_app/features/creator/screens/creator_insights_screen.dart';
import 'package:aura_app/features/creator/screens/founder_creator_screen.dart';
import 'package:aura_app/features/leaderboard/leaderboard_screen.dart';

// Creator Insights, round two (client, 30 Nov 2026): participants first,
// every statistic from the old three-tab screen kept, the date as ONE filter.
void main() {
  late List<Uri> requests;
  late bool failPlayers;
  late bool noPlayers;

  Map<String, dynamic> players() => {
    'dateRange': '7d',
    'totals': {
      'players': 146,
      'playerChallenges': 160,
      'entries': 318,
      'entriesPerPlayer': 2.2,
      'auraFromPlayers': 292,
      'newFollowers': 46,
    },
    'series': noPlayers
        ? []
        : [
            {'date': '2026-11-28', 'players': 10},
            {'date': '2026-11-29', 'players': 38},
          ],
    'bestDay': {'date': '2026-11-29', 'players': 38},
    'challenges': [
      {
        'challengeId': 'c1',
        'title': 'Cross-eyed focus',
        'players': 64,
        'entries': 141,
      },
    ],
    'topFans': [
      {'userId': 'u1', 'displayName': 'Riya', 'challenges': 12},
      {'userId': 'u2', 'displayName': 'Kabir', 'challenges': 9},
    ],
    'rank': {'rank': 14, 'score': 146, 'gapToNext': 23},
    'founder': {
      'enabled': true,
      'isFounder': true,
      'multiplier': 2,
      'joinedInTime': true,
      'minChallenges': 5,
      'minPlayersPerChallenge': 10,
      'qualifyingChallenges': 5,
    },
  };

  setUp(() {
    requests = [];
    failPlayers = false;
    noPlayers = false;
    AppConfigService.instance.creatorLeaderboard.value = true;
    AppConfigService.instance.founderCreators.value = true;
    FlutterSecureStorage.setMockInitialValues({
      'api_access_token': 'token',
      'api_refresh_token': 'refresh',
      'api_user_id': 'creator-1',
    });
    SharedPreferences.setMockInitialValues({});
    ApiClient.httpClient = MockClient((req) async {
      requests.add(req.url);
      final path = req.url.path;
      Object data = {};
      if (path.endsWith('/creator/insights/players')) {
        if (failPlayers) {
          return http.Response(
            jsonEncode({'status': 'error', 'message': 'x'}),
            500,
          );
        }
        data = {'insights': players()};
      } else if (path.endsWith('/creator/insights')) {
        data = {
          'summary': {
            'totalViews': 12400,
            'participants': 146,
            'totalChallenges': 7,
            'activeChallenges': 3,
            'completedChallenges': 4,
            'totalLikes': 1200,
            'shares': 214,
            'followers': 1904,
            'rewardEarned': 40,
          },
          'growth': {
            'totalGateRewardEarned': 1200,
            'totalCompletedGates': 4,
            'challengesWithGateProgress': 3,
            'completedAllGates': 1,
          },
        };
      } else if (path.endsWith('/creator/insights/top-challenges')) {
        data = {
          'responses': [
            {
              'challengeId': 'c1',
              'title': 'Cross-eyed focus',
              'status': 'LIVE',
              'views': 3100,
              'participants': 50,
              'likes': 410,
              'shares': 62,
              'auraEarned': 128,
            },
            {
              'challengeId': 'c2',
              'title': 'Jump rope 60s',
              'status': 'EXPIRED',
              'views': 2400,
              'participants': 41,
              'likes': 302,
              'shares': 48,
              'auraEarned': 82,
            },
          ],
          'totalCount': 2,
        };
      } else if (path.endsWith('/creator/insights/chart')) {
        data = {
          'data': [
            {'date': '2026-11-29', 'value': 900},
          ],
        };
      }
      return http.Response(
        jsonEncode({'status': 'success', 'data': data}),
        200,
      );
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
    await tester.pumpWidget(const MaterialApp(home: CreatorInsightsScreen()));
    await settle(tester);
  }

  // Scroll a target fully on screen before tapping it — scrollUntilVisible
  // alone can leave it at the edge where the tap misses.
  Future<void> scrollTo(WidgetTester tester, Finder f) async {
    await tester.scrollUntilVisible(
      f,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, Key pill, String option) async {
    await scrollTo(tester, find.byKey(pill));
    await tester.tap(find.byKey(pill));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await settle(tester);
  }

  Iterable<Uri> calls(String suffix) =>
      requests.where((u) => u.path.endsWith(suffix));

  String stat(WidgetTester tester, String k) =>
      tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(Key('insights-stat-$k')),
              matching: find.byType(Text),
            ),
          )
          .first
          .data!;

  testWidgets('players lead, and every statistic from the old screen is shown', (
    tester,
  ) async {
    await open(tester);
    expect(find.byKey(const Key('insights-players')), findsOneWidget);
    expect(
      find.textContaining('Best day: 2026-11-29 · 38 new players'),
      findsOneWidget,
    );
    expect(stat(tester, 'players'), '146');
    expect(stat(tester, 'entries'), '318');
    expect(stat(tester, 'per-player'), '2.2');
    expect(stat(tester, 'aura'), '292 ✦');
    expect(stat(tester, 'reward'), '40');
    expect(stat(tester, 'new-followers'), '+46');
    expect(stat(tester, 'followers'), '1.9K');
    expect(stat(tester, 'views'), '12.4K');
    expect(stat(tester, 'likes'), '1.2K');
    expect(stat(tester, 'shares'), '214');
    expect(stat(tester, 'challenges'), '7');
    expect(stat(tester, 'status'), '3 · 4');

    await scrollTo(tester, find.byKey(const Key('insights-stat-gates-all-done')));
    expect(stat(tester, 'gate-reward'), '1.2K');
    expect(stat(tester, 'gates-completed'), '4');
    expect(stat(tester, 'gates-challenges'), '3');
    expect(stat(tester, 'gates-all-done'), '1');
  });

  testWidgets('Founder, rank, challenges (players from the ledger) and top fans', (
    tester,
  ) async {
    await open(tester);
    await scrollTo(tester, find.byKey(const Key('insights-founder')));
    expect(find.text('Founder Creator'), findsOneWidget);
    await scrollTo(tester, find.byKey(const Key('insights-rank')));
    expect(find.text('#14 on Top Creators'), findsOneWidget);
    expect(find.text('23 more players to pass #13 — lock in'), findsOneWidget);
    await scrollTo(tester, find.byKey(const Key('insights-challenge-c1')));
    expect(find.text('64 players · 141 entries · 3.1K views'), findsOneWidget);
    await scrollTo(tester, find.byKey(const Key('insights-fan-0')));
    expect(find.text('#1 fan · 12 taken'), findsOneWidget);
  });

  testWidgets('the date is one filter; All time asks the old endpoints for all-time', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('📅 Last 7 days'), findsOneWidget);
    // No row of date buttons.
    expect(find.text('30D'), findsNothing);
    await pick(tester, const Key('insights-range'), 'Last 30 days');
    expect(
      calls('/creator/insights/players').last.queryParameters['dateRange'],
      '30d',
    );
    expect(calls('/creator/insights').last.queryParameters['dateRange'], '30d');

    await pick(tester, const Key('insights-range'), 'All time');
    expect(
      calls('/creator/insights/players').last.queryParameters['dateRange'],
      'lifetime',
    );
    expect(
      calls('/creator/insights').last.queryParameters.containsKey('dateRange'),
      isFalse,
    );
    expect(
      calls('/top-challenges').last.queryParameters.containsKey('dateRange'),
      isFalse,
    );
  });

  testWidgets('the chart switches metric and the list re-sorts on the server', (
    tester,
  ) async {
    await open(tester);
    await pick(tester, const Key('insights-metric'), 'Views');
    expect(
      calls('/creator/insights/chart').last.queryParameters['metric'],
      'views',
    );
    await pick(tester, const Key('insights-sort'), 'Most liked');
    expect(calls('/top-challenges').last.queryParameters['sort'], 'most_liked');
  });

  testWidgets('Live / Completed chips filter the list', (tester) async {
    await open(tester);
    await scrollTo(tester, find.byKey(const Key('insights-status-live')));
    expect(find.text('Live 1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('insights-status-live')));
    await tester.pump();
    expect(find.byKey(const Key('insights-challenge-c2')), findsNothing);
    await tester.tap(find.byKey(const Key('insights-status-completed')));
    await tester.pump();
    expect(find.byKey(const Key('insights-challenge-c1')), findsNothing);
    expect(find.byKey(const Key('insights-challenge-c2')), findsOneWidget);
  });

  testWidgets('switched-off features hide their cards', (tester) async {
    AppConfigService.instance.creatorLeaderboard.value = false;
    AppConfigService.instance.founderCreators.value = false;
    await open(tester);
    expect(find.byKey(const Key('insights-founder')), findsNothing);
    expect(find.byKey(const Key('insights-rank')), findsNothing);
  });

  testWidgets('the cards open the Founder screen and Aura Farmers → Creators', (
    tester,
  ) async {
    await open(tester);
    await scrollTo(tester, find.byKey(const Key('insights-founder')));
    await tester.tap(find.byKey(const Key('insights-founder')));
    await settle(tester);
    expect(find.byType(FounderCreatorScreen), findsOneWidget);
    Navigator.of(tester.element(find.byType(FounderCreatorScreen))).pop();
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('insights-rank')));
    await tester.tap(find.byKey(const Key('insights-rank')));
    await settle(tester);
    expect(
      tester.widget<LeaderboardScreen>(find.byType(LeaderboardScreen)).initialTab,
      LeaderboardScreen.creatorsTab,
    );
  });

  // Suhani, 14 Dec 2026: with no players yet the card kept an empty 150 px chart box.
  testWidgets('with nothing to chart the Players card stays compact', (tester) async {
    noPlayers = true;
    await open(tester);
    expect(find.byKey(const Key('insights-chart-empty')), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('insights-hero'))).height, lessThan(260));
  });

  testWidgets('a failed load offers a retry', (tester) async {
    failPlayers = true;
    await open(tester);
    expect(find.byKey(const Key('insights-retry')), findsOneWidget);
    failPlayers = false;
    await tester.tap(find.byKey(const Key('insights-retry')));
    await settle(tester);
    expect(find.byKey(const Key('insights-players')), findsOneWidget);
  });
}
