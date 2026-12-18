import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/core/services/app_config_service.dart';
import 'package:aura_app/features/arcade/screens/arcade_screen.dart';
import 'package:aura_app/features/arcade/widgets/game_card.dart';
import 'package:aura_app/features/leaderboard/leaderboard_screen.dart';

import '../ai_ads/ai_ads_fake_backend.dart';

// Client, 18 Dec 2026: "we will have to add games also on leaderboard". Aura Farmers gets a
// Games tab: pick one of the Arcade's games and see who has the best score in it (backend
// ADR 185), with search and your own standing; no sort, like every Aura Farmers board.
void main() {
  late FakeAiAdsBackend backend;
  // The games listed now (the Christmas games only while their season is on, ADR 049).
  final games = arcadeListedGames;
  final today = ArcadeScreenPick.of(games, DateTime.now())!;

  Map<String, dynamic> row(String id, String name, int best, int rank) => {
        '_id': id,
        'userId': id,
        'displayName': name,
        'profileName': name.toLowerCase(),
        'score': best,
        'bestScore': best,
        'plays': 3,
        'rank': rank,
      };

  setUp(() {
    AppConfigService.instance.creatorLeaderboard.value = true;
    backend = FakeAiAdsBackend();
    backend.on('GET /profile', {
      'user': {'_id': 'me', 'displayName': 'Yash'},
    });
    backend.on('GET /leaderboard', {'responses': [], 'totalCount': 0});
    backend.on('GET /leaderboard/challenges', {'responses': [], 'totalCount': 0});
    backend.on('GET /leaderboard/creators', {'responses': [], 'totalCount': 0});
    backend.routes['GET /arcade/leaderboard'] = (req) {
      final search = req.query['search'] ?? '';
      final all = req.query['gameId'] == 'nobody-played'
          ? <Map<String, dynamic>>[]
          : [row('u1', 'Riya', 98, 1), row('u2', 'Kabir', 91, 2), row('u3', 'Meera', 77, 3), row('u4', 'Arjun', 60, 4)];
      final rows = search.isEmpty
          ? all
          : all.where((r) => (r['displayName'] as String).toLowerCase().contains(search.toLowerCase())).toList();
      return FakeAiAdsBackend.ok({
        'responses': rows,
        'totalCount': rows.length,
        'gameId': req.query['gameId'],
        'me': {...row('me', 'Yash', 48, 9), 'onBoard': true, 'gapToFirst': 50, 'gapToNext': 4},
      });
    };
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: LeaderboardScreen(initialTab: 2)));
    await settle(tester);
  }

  testWidgets('the Games tab sits after Challenges, with Creators last', (tester) async {
    await open(tester);
    final x = {
      for (final t in ['Region', 'Challenges', 'Games', 'Creators']) t: tester.getTopLeft(find.text(t)).dx,
    };
    expect(x['Region']! < x['Challenges']! && x['Challenges']! < x['Games']! && x['Games']! < x['Creators']!, isTrue);
  });

  testWidgets('opens on today\'s pick, ranks by best score and pins your standing', (tester) async {
    await open(tester);
    final call = backend.calls('GET', '/arcade/leaderboard').last;
    expect(call.query['gameId'], today.id);
    expect(call.query.containsKey('sort'), isFalse, reason: 'Aura Farmers boards have no sort');
    expect(find.text(today.title), findsWidgets, reason: 'the game picker names the game');
    expect(find.text('Riya'), findsWidgets);
    expect(find.text('Arjun'), findsOneWidget);
    expect(find.text('50 pts to #1 — lock in'), findsOneWidget);
  });

  testWidgets('picking another game loads its board', (tester) async {
    await open(tester);
    final other = games.firstWhere((g) => g.id != today.id);
    await tester.tap(find.byKey(const Key('games-game')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text(other.title).last, 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text(other.title).last);
    await settle(tester);
    expect(backend.calls('GET', '/arcade/leaderboard').last.query['gameId'], other.id);
  });

  testWidgets('search runs on the server and an empty result names it', (tester) async {
    await open(tester);
    await tester.enterText(find.byKey(const Key('games-search')), 'zzz');
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
    expect(backend.calls('GET', '/arcade/leaderboard').last.query['search'], 'zzz');
    expect(find.text('No players match "zzz"'), findsOneWidget);
  });
}
