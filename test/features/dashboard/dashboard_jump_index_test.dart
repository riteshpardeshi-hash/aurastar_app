import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/features/arcade/screens/arcade_screen.dart';
import 'package:aura_app/features/dashboard/dashboard.dart';
import 'package:aura_app/features/dashboard/widgets/home_arcade_grid.dart';
import 'package:aura_app/features/dashboard/widgets/home_jump_index.dart';
import 'package:aura_app/features/arcade/widgets/game_card.dart';

// Client, 7 Dec 2026 (design H2): Home opens with a grid of shortcuts, one per section, in the
// order AI Contests, Challenges, Arcade, Top Creators, Trending, More. Tapping one scrolls to
// its section; once the grid is gone a slim bar pins at the top and highlights the section on
// screen. A section with nothing in it has no button.
void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'api_access_token': 'test-access-token',
      'api_refresh_token': 'test-refresh-token',
      'api_user_id': 'user-1',
    });
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => ApiClient.httpClient = http.Client());

  final someChallenges = [
    for (var i = 0; i < 8; i++)
      {'_id': 'c$i', 'title': 'Challenge $i', 'sourceType': 'Aura Original', 'starsCount': i, 'submissionsCount': i},
    {
      '_id': 'b1',
      'title': 'Sip Challenge',
      'sourceType': 'Brand',
      'starsCount': 5,
      'submissionsCount': 1,
      'creatorId': {'_id': 'brand-1', 'displayName': 'Zesto', 'role': 'brand'},
    },
  ];

  void mockBackend({required List<Map<String, dynamic>> challenges, bool creators = true}) {
    ApiClient.httpClient = MockClient((request) async {
      final path = request.url.path;
      Map<String, dynamic>? data;
      if (path.endsWith('/profile')) {
        data = {
          'user': {
            '_id': 'user-1',
            'displayName': 'QA',
            'avatar': '',
            'auraPoints': 0,
            'level': 1,
            'tier': 'rookie',
            'isProfileComplete': true,
          },
        };
      } else if (path.endsWith('/home/trending')) {
        data = {'responses': challenges, 'totalCount': challenges.length};
      } else if (path.endsWith('/home/trending-creators') && creators) {
        data = {
          'creators': [
            for (var i = 0; i < 5; i++)
              {'_id': 'cr$i', 'displayName': 'Creator $i', 'avatar': '', 'followersCount': 10 - i},
          ],
        };
      } else if (path.endsWith('/challenges')) {
        final brandOnly = request.url.queryParameters['sourceType'] == 'Brand';
        data = {'challenges': brandOnly ? challenges.where((c) => c['sourceType'] == 'Brand').toList() : challenges};
      }
      // Anything else (no AI contests live, etc.) isn't there.
      return data == null
          ? http.Response(jsonEncode({'status': 'fail'}), 404)
          : http.Response(jsonEncode({'status': 'success', 'data': data}), 200);
    });
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.pump();
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpHome(WidgetTester tester) async {
    // Wide like the other Home tests (the test font draws every letter as a wide square), but
    // short, so Home really scrolls.
    tester.view.physicalSize = const Size(1080, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Dashboard()));
    await settle(tester);
  }

  List<String> shortcutIds(WidgetTester tester) {
    final tiles = find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('home-shortcut-'),
    );
    final byPosition =
        tiles.evaluate().toList()..sort((a, b) {
          final pa = tester.getTopLeft(find.byWidget(a.widget));
          final pb = tester.getTopLeft(find.byWidget(b.widget));
          return pa.dy != pb.dy ? pa.dy.compareTo(pb.dy) : pa.dx.compareTo(pb.dx);
        });
    return byPosition.map((e) => (e.widget.key! as ValueKey<String>).value.replaceFirst('home-shortcut-', '')).toList();
  }

  HomeJumpBar jumpBar(WidgetTester tester) => tester.widget<HomeJumpBar>(find.byType(HomeJumpBar));

  bool barShown(WidgetTester tester) =>
      !tester
          .widget<IgnorePointer>(
            find.ancestor(of: find.byType(HomeJumpBar), matching: find.byType(IgnorePointer)).first,
          )
          .ignoring;

  testWidgets('one shortcut per section with something in it, in the client\'s order', (tester) async {
    mockBackend(challenges: someChallenges);
    await pumpHome(tester);
    // No AI contest is live, so no "AI Contests" button (Featured fills that slot).
    // The Offers tile (backend ADR 180) is always last: it opens the Offers screen, not a section.
    expect(shortcutIds(tester), ['challenges', 'arcade', 'creators', 'trending', 'more', 'offers']);
    expect(barShown(tester), isFalse, reason: 'the slim bar waits until the grid scrolls away');
  });

  testWidgets('no brand challenges and no creators: those buttons are gone', (tester) async {
    mockBackend(challenges: someChallenges.where((c) => c['sourceType'] != 'Brand').toList(), creators: false);
    await pumpHome(tester);
    expect(shortcutIds(tester), ['arcade', 'trending', 'more', 'offers']);
  });

  testWidgets('a shortcut scrolls to its section; the pinned bar then highlights it', (tester) async {
    mockBackend(challenges: someChallenges);
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('home-shortcut-trending')));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));

    final headingTop = tester.getTopLeft(find.text('Trending Challenges')).dy;
    expect(
      headingTop,
      inInclusiveRange(HomeJumpBar.height, HomeJumpBar.height + 80),
      reason: 'Trending sits right under the pinned bar',
    );
    expect(barShown(tester), isTrue);
    expect(jumpBar(tester).activeId, 'trending');

    // From the pinned bar, back up to Challenges.
    await tester.tap(find.byKey(const Key('home-jump-challenges')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 100));
    final brandTop = tester.getTopLeft(find.text('Brand Challenges')).dy;
    expect(brandTop, inInclusiveRange(HomeJumpBar.height, HomeJumpBar.height + 80));
    expect(jumpBar(tester).activeId, 'challenges');
  });

  testWidgets('the Arcade section opens the games', (tester) async {
    mockBackend(challenges: someChallenges);
    await pumpHome(tester);
    expect(find.text('Aura Arcade'), findsOneWidget);
    expect(find.text('0 / ${arcadeListedGames.length} today'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-shortcut-arcade')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.byKey(const Key('home-arcade-card')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ArcadeScreen), findsOneWidget);
  });

  // Client via Ritesh, 18 Dec 2026: under the buttons (which stay as they are) the page goes
  // Aura Arcade, the banner, Trending, Top Creators, Brands, then the rest, More last.
  testWidgets('Home\'s sections run in Ritesh\'s 18 Dec order', (tester) async {
    mockBackend(challenges: someChallenges);
    await pumpHome(tester);
    expect(shortcutIds(tester), ['challenges', 'arcade', 'creators', 'trending', 'more', 'offers'],
        reason: 'the buttons keep their order');
    // Where each button scrolls Home to: the page order, even for sections not built yet.
    final scroll = tester.widget<CustomScrollView>(find.byType(CustomScrollView).first).controller!;
    Future<double> offsetOf(String id) async {
      // From the top each time, with the grid's shortcut.
      scroll.jumpTo(0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(Key('home-shortcut-$id')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 100));
      return scroll.offset;
    }

    final arcade = await offsetOf('arcade');
    final trending = await offsetOf('trending');
    final creators = await offsetOf('creators');
    final challenges = await offsetOf('challenges');
    expect(arcade, lessThan(trending), reason: 'the Arcade leads');
    expect(trending, lessThan(creators), reason: 'then Trending, then Top Creators');
    expect(creators, lessThan(challenges), reason: 'Brands and Challenges come after');
  });

  testWidgets('the pinned bar highlights the section on screen, whatever the page order', (tester) async {
    mockBackend(challenges: someChallenges);
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('home-shortcut-trending')));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(jumpBar(tester).activeId, 'trending');

    // Arcade is now above Trending on the page but after it in the buttons: jumping back up to it
    // must light Arcade, not stay on the last button passed.
    await tester.tap(find.byKey(const Key('home-jump-arcade')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 100));
    expect(jumpBar(tester).activeId, 'arcade');
  });

  testWidgets('Home shows the Arcade\'s own game cards, and one opens that game', (tester) async {
    mockBackend(challenges: someChallenges);
    await pumpHome(tester);
    final first = homeArcadeGames(kArcadeGames).first;
    final card = find.byKey(Key('home-arcade-game-${first.id}'));
    expect(card, findsOneWidget);
    expect(tester.widget(card), isA<GameCard>());

    await tester.tap(card);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final arcade = tester.widget<ArcadeScreen>(find.byType(ArcadeScreen));
    expect(arcade.initialGameId, first.id);
  });
}
