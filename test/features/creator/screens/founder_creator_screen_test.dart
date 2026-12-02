import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/creator/screens/founder_creator_screen.dart';

import '../../ai_ads/ai_ads_fake_backend.dart';

// Founding 1,000 (client brief, 2 Dec 2026; backend ADR 158 + 162; design K1):
// what's done, which challenges still need players, what's left to add, and
// the rewards. Names and numbers are made up.
void main() {
  late FakeAiAdsBackend backend;

  Map<String, dynamic> row(String id, String title, int players) => {
    'challengeId': id,
    'title': title,
    'status': 'LIVE',
    'thumbnailUrl': null,
    'players': players,
    'qualifies': players >= 100,
  };

  Map<String, dynamic> status({
    bool founder = false,
    bool enabled = true,
    bool open = true,
    int inReview = 1,
    String? endsAt,
  }) => {
    'enabled': enabled,
    'isFounder': founder,
    'founderNumber': founder ? 42 : null,
    'multiplier': 2,
    'multiplierMonths': 12,
    'multiplierEndsAt': endsAt,
    'maxCreators': 1000,
    'spotsLeft': open ? 412 : 0,
    'joinedInTime': founder || open,
    'minChallenges': 5,
    'minPlayersPerChallenge': 100,
    'qualifyingChallenges': 2,
    'approvedChallenges': 4,
    'inReviewChallenges': inReview,
    'totalPlayers': 312,
    'challenges': [
      row('c1', 'Plank hold 60s', 132),
      row('c2', 'Jump rope sprint', 104),
      row('c4', 'Eyebrow wave', 12),
      row('c3', 'Face dance', 64),
    ],
  };

  setUp(() => backend = FakeAiAdsBackend());
  tearDown(FakeAiAdsBackend.reset);

  Future<void> open(WidgetTester tester, Map<String, dynamic> s) async {
    backend.on('GET /creator/founder', {'founder': s});
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: FounderCreatorScreen()));
    await settle(tester);
  }

  testWidgets('progress: complete count, uploads, participants, spots left', (
    tester,
  ) async {
    await open(tester, status());
    expect(find.text('Founding 1,000'), findsOneWidget);
    expect(find.text('2 of 5 complete'), findsOneWidget);
    expect(find.text('412 spots left'), findsOneWidget);
    expect(find.text('4 uploaded · 312 participants'), findsOneWidget);
    expect(find.byKey(const Key('founder-in-review')), findsOneWidget);
    // The shared create button, bottom right.
    expect(find.byKey(const Key('create-challenge-fab')), findsOneWidget);
  });

  testWidgets('challenges under 100 come first, closest first, with what they need', (
    tester,
  ) async {
    await open(tester, status());
    final faceDance = find.byKey(const Key('founder-focus-c3'));
    final eyebrow = find.byKey(const Key('founder-focus-c4'));
    expect(faceDance, findsOneWidget);
    expect(eyebrow, findsOneWidget);
    expect(
      tester.getTopLeft(faceDance).dy,
      lessThan(tester.getTopLeft(eyebrow).dy),
    );
    expect(
      find.descendant(of: faceDance, matching: find.textContaining('36 more')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('founder-share-c3')), findsOneWidget);
    // One more to add to reach five.
    expect(find.text('Add 1 more challenge'), findsOneWidget);
    // Completed ones are chips, not focus rows.
    expect(find.byKey(const Key('founder-focus-c1')), findsNothing);
    expect(find.byKey(const Key('founder-done-c1')), findsOneWidget);
    expect(find.byKey(const Key('founder-done-c2')), findsOneWidget);
  });

  testWidgets('the rewards are on the screen, with the multiplier and its months', (
    tester,
  ) async {
    await open(tester, status());
    await tester.scrollUntilVisible(
      find.byKey(const Key('founder-perks')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('3 Spotlights'), findsOneWidget);
    expect(find.text('Numbered badge'), findsOneWidget);
    await tester.drag(find.byKey(const Key('founder-perks')), const Offset(-400, 0));
    await settle(tester);
    expect(find.text('2× Auras'), findsOneWidget);
    expect(find.text('for 12 months'), findsOneWidget);
  });

  testWidgets('earned: the badge number and the multiplier end date', (
    tester,
  ) async {
    await open(tester, status(founder: true, endsAt: '2099-03-01T00:00:00Z'));
    expect(find.byKey(const Key('founder-earned')), findsOneWidget);
    expect(find.textContaining('Founding Creator #42'), findsOneWidget);
    expect(find.textContaining('until 1 Mar 2099'), findsOneWidget);
    expect(find.byKey(const Key('create-challenge-fab')), findsNothing);
  });

  testWidgets('all spots taken: says so instead of a false promise', (
    tester,
  ) async {
    await open(tester, status(open: false));
    expect(find.byKey(const Key('founder-full')), findsOneWidget);
    expect(find.byKey(const Key('founder-progress')), findsNothing);
    expect(find.byKey(const Key('create-challenge-fab')), findsNothing);
  });

  testWidgets('program paused by an admin', (tester) async {
    await open(tester, status(enabled: false));
    expect(find.text('Founding 1,000 is paused'), findsOneWidget);
  });
}
