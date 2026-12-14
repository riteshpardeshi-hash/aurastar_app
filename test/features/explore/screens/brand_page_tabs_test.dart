import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/features/ai_ads/screens/ai_campaign_screen.dart';
import 'package:aura_app/features/arcade/screens/arcade_screen.dart';
import 'package:aura_app/features/explore/screens/brand_profile_screen.dart';

import '../../ai_ads/ai_ads_fake_backend.dart';

// The brand page (ADR 046): sticky Challenges / AI / Games tabs with counts, search and sort in
// each. Players see a brand's AI contests too, but joining is for creators (backend
// requireRole("creator")); games open their play sheet in the arcade.
void main() {
  late FakeAiAdsBackend backend;

  Map<String, dynamic> challenge(String id, String title, String createdAt, int played) => {
    '_id': id,
    'title': title,
    'createdAt': createdAt,
    'submissionsCount': played,
    'videoUrl': '',
    'thumbnailUrl': '',
  };

  void serveBrand({required String role, bool withChallenges = true}) {
    backend.on('GET /brands/b1', {
      'brand': {'_id': 'b1', 'displayName': 'Fizz Co', 'username': 'fizz', 'bio': '', 'website': ''},
      'isFollowing': false,
    });
    backend.on('GET /brands/b1/challenges', {
      'challenges': withChallenges
          ? [
              challenge('ch1', 'Crunch Dance Off', '2026-12-10T10:00:00Z', 4),
              challenge('ch2', 'Sing the Jingle', '2026-12-08T10:00:00Z', 9),
              challenge('ch3', 'Act It Out', '2026-12-09T10:00:00Z', 1),
            ]
          : [],
    });
    backend.on('GET /brands/b1/followers', {'totalCount': 1200});
    backend.on('GET /profile', {'user': {'_id': 'u1', 'role': role}});
    backend.on('GET /creator/ai-campaigns', {
      'responses': [
        {'_id': 'ai1', 'title': 'Snack Dragon', 'deadline': '2027-01-20T00:00:00Z', 'brand': {'_id': 'b1', 'displayName': 'Fizz Co'}},
        {'_id': 'ai2', 'title': 'Chips in Space', 'deadline': '2026-12-20T00:00:00Z', 'brand': {'_id': 'b1', 'displayName': 'Fizz Co'}},
      ],
    });
    backend.on('GET /brands/b1/games', {
      'games': [
        {'gameId': 'weme-flavour-catch', 'bestScore': 72, 'plays': 3},
        {'gameId': 'weme-half-half', 'bestScore': 0, 'plays': 0},
      ],
      'maxScore': 100,
    });
  }

  setUp(() => backend = FakeAiAdsBackend());
  tearDown(FakeAiAdsBackend.reset);

  Iterable<String> titles(WidgetTester tester, List<String> of) =>
      of.where((t) => find.text(t).evaluate().isNotEmpty);

  double y(WidgetTester tester, String text) => tester.getTopLeft(find.text(text)).dy;

  testWidgets('the tabs show their counts; challenges search and sort', (tester) async {
    serveBrand(role: 'player');
    await pumpAiScreen(tester, const BrandProfileScreen(brandId: 'b1'));

    expect(find.text('Fizz Co'), findsWidgets);
    expect(find.text('1.2k followers · @fizz'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('brand-tab-challenges-count'))).data, '3');
    expect(tester.widget<Text>(find.byKey(const Key('brand-tab-ai-count'))).data, '2');
    expect(tester.widget<Text>(find.byKey(const Key('brand-tab-games-count'))).data, '2');

    // Newest first by default.
    expect(y(tester, 'Crunch Dance Off') <= y(tester, 'Act It Out'), isTrue);

    await tester.tap(find.byKey(const Key('brand-sort')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('brand-sort-popular')).last);
    await settle(tester);
    expect(y(tester, 'Sing the Jingle') <= y(tester, 'Crunch Dance Off'), isTrue);

    await tester.enterText(find.byKey(const Key('brand-search')), 'JINGLE sing');
    await settle(tester);
    expect(titles(tester, ['Crunch Dance Off', 'Sing the Jingle', 'Act It Out']), ['Sing the Jingle']);

    await tester.enterText(find.byKey(const Key('brand-search')), 'chess');
    await settle(tester);
    expect(find.text('Nothing matches "chess"'), findsOneWidget);
    await tester.tap(find.byKey(const Key('brand-search-clear')));
    await settle(tester);
    expect(titles(tester, ['Crunch Dance Off', 'Sing the Jingle', 'Act It Out']).length, 3);
  });

  testWidgets('a player sees the AI contests, ending soonest first, and is told joining is for creators', (tester) async {
    serveBrand(role: 'player');
    await pumpAiScreen(tester, const BrandProfileScreen(brandId: 'b1'));

    await tester.tap(find.byKey(const Key('brand-tab-ai')));
    await settle(tester);
    expect(backend.calls('GET', '/creator/ai-campaigns').single.query['brandId'], 'b1');
    expect(y(tester, 'Chips in Space') < y(tester, 'Snack Dragon'), isTrue);
    expect(find.text('Creators only ✦'), findsNWidgets(2));

    await tester.tap(find.text('Snack Dragon'));
    await settle(tester);
    expect(find.byKey(const Key('brand-ai-creators-only')), findsOneWidget);
    expect(find.byType(AiCampaignScreen), findsNothing);
  });

  testWidgets('a creator opens an AI contest from the brand page', (tester) async {
    serveBrand(role: 'creator');
    await pumpAiScreen(tester, const BrandProfileScreen(brandId: 'b1'));

    await tester.tap(find.byKey(const Key('brand-tab-ai')));
    await settle(tester);
    expect(find.text('Join ›'), findsNWidgets(2));
    await tester.tap(find.text('Snack Dragon'));
    await settle(tester);
    expect(find.byType(AiCampaignScreen), findsOneWidget);
  });

  testWidgets("games show as tiles with my best, and a tile opens that game's sheet in the arcade", (tester) async {
    serveBrand(role: 'player', withChallenges: false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('aura_arcade_daily_progress', '{"scale":100,"bestScores":{"weme-half-half":31,"weme-flavour-catch":5}}');
    await pumpAiScreen(tester, const BrandProfileScreen(brandId: 'b1'));

    // No challenges: the page opens on the first tab with something in it.
    // (Half for You's best of 31 is on the phone only; the page shows the higher, like the arcade.)
    expect(find.text('Snack Dragon'), findsOneWidget);
    await tester.tap(find.byKey(const Key('brand-tab-games')));
    await settle(tester);
    expect(tester.widget<Text>(find.byKey(const Key('brand-game-weme-flavour-catch-best'))).data, 'Best 72');
    expect(tester.widget<Text>(find.byKey(const Key('brand-game-weme-half-half-best'))).data, 'Best 31');

    await tester.tap(find.byKey(const Key('brand-game-weme-half-half')));
    await settle(tester);
    expect(find.byType(ArcadeScreen), findsOneWidget);
    expect(find.byKey(const Key('arcade-insert-coin')), findsOneWidget);
  });
}
