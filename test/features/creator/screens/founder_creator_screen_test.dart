import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/creator/screens/founder_creator_screen.dart';

import '../../ai_ads/ai_ads_fake_backend.dart';

// Founder Creator (client, 30 Nov 2026; backend ADR 158): the gold badge, or
// the path to it — spots left, joined in time, challenges with enough players.
void main() {
  late FakeAiAdsBackend backend;

  Map<String, dynamic> status({
    bool founder = false,
    bool enabled = true,
    bool inTime = true,
  }) => {
    'enabled': enabled,
    'isFounder': founder,
    'multiplier': 2,
    'joinRank': inTime ? 588 : 1204,
    'maxCreators': 1000,
    'spotsLeft': 412,
    'joinedInTime': inTime,
    'minChallenges': 5,
    'minPlayersPerChallenge': 10,
    'qualifyingChallenges': 3,
    'challenges': [
      {
        'challengeId': 'c1',
        'title': 'Cross-eyed focus',
        'players': 14,
        'qualifies': true,
      },
      {
        'challengeId': 'c2',
        'title': 'Tongue roll test',
        'players': 7,
        'qualifies': false,
      },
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

  testWidgets('the path: spots left, both steps with progress, what is left', (
    tester,
  ) async {
    await open(tester, status());
    expect(find.text('Become a Founder Creator'), findsOneWidget);
    expect(find.text('412 of 1000 spots left'), findsOneWidget);
    expect(find.text('#588'), findsOneWidget);
    expect(find.text('3 / 5'), findsOneWidget);
    expect(find.byKey(const Key('founder-to-go')), findsOneWidget);
    expect(
      find.textContaining('2 more challenges to bring to 10+ players'),
      findsOneWidget,
    );
    expect(find.text('14 ✓'), findsOneWidget);
    expect(find.text('7 / 10'), findsOneWidget);
    // The shared create button, same as on every creator screen.
    expect(find.byKey(const Key('create-challenge-fab')), findsOneWidget);
  });

  testWidgets('earned: the crown and the multiplier', (tester) async {
    await open(tester, status(founder: true));
    expect(find.byKey(const Key('founder-earned')), findsOneWidget);
    expect(find.textContaining('counts ×2'), findsOneWidget);
    expect(find.byKey(const Key('create-challenge-fab')), findsNothing);
  });

  testWidgets('too late to join: says so instead of a false promise', (
    tester,
  ) async {
    await open(tester, status(inTime: false));
    expect(find.byKey(const Key('founder-to-go')), findsNothing);
    expect(
      find.textContaining('All founder spots went to earlier creators'),
      findsOneWidget,
    );
  });

  testWidgets('program paused by an admin', (tester) async {
    await open(tester, status(enabled: false));
    expect(find.text('Founder Creators is paused'), findsOneWidget);
  });
}
