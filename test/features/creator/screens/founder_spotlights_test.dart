import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/core/services/creator_economy_service.dart';
import 'package:aura_app/features/creator/screens/founder_creator_screen.dart';

import '../../ai_ads/ai_ads_fake_backend.dart';

// Founder perks (backend ADR 181): a founder spends Spotlights on their live challenges from
// the Founding 1,000 screen, and the perk cards show the real numbers. Names are made up.
void main() {
  late FakeAiAdsBackend backend;

  Map<String, dynamic> row(String id, String title, String status) => {
    'challengeId': id,
    'title': title,
    'status': status,
    'thumbnailUrl': null,
    'players': 120,
    'qualifies': true,
  };

  Map<String, dynamic> founder({List<String> early = const ['duet_mode']}) => {
    'enabled': true,
    'isFounder': true,
    'founderNumber': 7,
    'multiplier': 2,
    'multiplierMonths': 12,
    'multiplierEndsAt': '2099-01-01T00:00:00Z',
    'maxCreators': 1000,
    'spotsLeft': 400,
    'joinedInTime': true,
    'minChallenges': 5,
    'minPlayersPerChallenge': 100,
    'qualifyingChallenges': 5,
    'approvedChallenges': 3,
    'inReviewChallenges': 0,
    'totalPlayers': 360,
    'challenges': [
      row('c1', 'Plank hold 60s', 'LIVE'),
      row('c2', 'Jump rope sprint', 'LIVE'),
      row('c3', 'Old one', 'ARCHIVED'),
    ],
    'perks': {
      'spotlights': {'total': 3, 'used': 1, 'left': 2, 'days': 7},
      'briefHeadStartHours': 48,
      'earlyAccess': early,
    },
  };

  Map<String, dynamic> spotlights(int left, List<Map<String, dynamic>> rows) => {
    'isFounder': true,
    'total': 3,
    'used': 3 - left,
    'left': left,
    'days': 7,
    'spotlights': rows,
  };

  setUp(() => backend = FakeAiAdsBackend());
  tearDown(FakeAiAdsBackend.reset);

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: FounderCreatorScreen()));
    await settle(tester);
  }

  testWidgets('a founder spotlights a live challenge; live ones and archived ones get no button', (tester) async {
    backend.on('GET /creator/founder', {'founder': founder()});
    backend.on('GET /creator/spotlights', spotlights(2, [
      {'_id': 's1', 'challengeId': 'c1', 'title': 'Plank hold 60s', 'status': 'LIVE', 'endsAt': '2099-01-01T00:00:00Z'},
    ]));
    backend.on('POST /creator/spotlights', spotlights(1, [
      {'_id': 's2', 'challengeId': 'c2', 'title': 'Jump rope sprint', 'status': 'LIVE', 'endsAt': '2099-01-01T00:00:00Z'},
      {'_id': 's1', 'challengeId': 'c1', 'title': 'Plank hold 60s', 'status': 'LIVE', 'endsAt': '2099-01-01T00:00:00Z'},
    ]), status: 201);
    await open(tester);

    expect(find.textContaining('2 SPOTLIGHTS LEFT'), findsOneWidget);
    expect(find.byKey(const Key('spotlight-live-c1')), findsOneWidget);
    expect(find.byKey(const Key('spotlight-start-c1')), findsNothing);
    expect(find.byKey(const Key('spotlight-start-c3')), findsNothing);
    expect(find.text('3 Spotlights'), findsOneWidget);
    expect(find.text('apply 48h before everyone'), findsOneWidget);

    await tester.tap(find.byKey(const Key('spotlight-start-c2')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('spotlight-confirm')));
    await settle(tester);

    expect(backend.calls('POST', '/creator/spotlights').single.body, {'challengeId': 'c2'});
    expect(find.byKey(const Key('spotlight-live-c2')), findsOneWidget);
    expect(find.textContaining('1 SPOTLIGHT LEFT'), findsOneWidget);
  });

  testWidgets('a refused Spotlight shows the reason and changes nothing', (tester) async {
    backend.on('GET /creator/founder', {'founder': founder()});
    backend.on('GET /creator/spotlights', spotlights(2, []));
    backend.fail('POST /creator/spotlights', 409, "You've used all your Spotlights.");
    await open(tester);

    await tester.tap(find.byKey(const Key('spotlight-start-c1')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('spotlight-confirm')));
    await settle(tester);
    expect(find.text("You've used all your Spotlights."), findsOneWidget);
    expect(find.byKey(const Key('spotlight-live-c1')), findsNothing);
  });

  testWidgets('loading the Founder status fills the early-access list', (tester) async {
    backend.on('GET /creator/founder', {'founder': founder(early: ['duet_mode', 'video_remix'])});
    backend.on('GET /creator/spotlights', spotlights(2, []));
    await open(tester);
    expect(EarlyAccess.has('video_remix'), isTrue);
    expect(EarlyAccess.has('beat_sync'), isFalse);
  });
}
