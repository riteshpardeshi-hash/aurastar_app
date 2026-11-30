import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/account/screens/my_account_screen.dart';
import 'package:aura_app/features/account/screens/saved_challenges_screen.dart';
import 'package:aura_app/features/creator/screens/create_creator_profile_screen.dart';
import 'package:aura_app/features/leaderboard/leaderboard_screen.dart';
import 'package:aura_app/features/leaderboard/screens/challenge_leaderboard_screen.dart';

import '../../ai_ads/ai_ads_fake_backend.dart';

// Client, 30 Nov 2026: the profile is "Your galaxy" (G1) — you at the core,
// each rank a planet (closer = better), then titled sections: level,
// badges, invite your squad, creator; Videos | Saved | Cards tabs.

Map<String, dynamic> get _ranks => {
  'global': {'rank': 2, 'total': 1240, 'score': 550},
  'country': {'_id': 'in', 'name': 'India', 'rank': 2, 'total': 900},
  'city': {'_id': 'amr', 'name': 'Amravati', 'rank': 1, 'total': 40},
  'challenges': [
    {
      'challengeId': 'ch1',
      'title': 'FitNest Jump Rope',
      'rank': 2,
      'total': 12,
      'bestScore': 88,
    },
  ],
};

void main() {
  late FakeAiAdsBackend backend;

  setUp(() {
    backend = FakeAiAdsBackend();
    backend.on('GET /profile', {
      'user': {
        '_id': 'creator-1',
        'displayName': 'Yash',
        'profileName': 'yash',
        'role': 'player',
        'auraPoints': 550,
        'level': 6,
        'tier': 'rising',
        'levelProgress': {'pct': 0.82, 'auraToNextLevel': 50},
        'city': {'name': 'Amravati'},
      },
    });
    backend.on('GET /referrals', {
      'referral': {'code': 'AURA42'},
    });
    backend.on('GET /leaderboard/me/ranks', _ranks);
    backend.on('GET /referrals/stats', {
      'stats': {
        'code': 'AURA42',
        'usedCount': 1,
        'auraPerReferral': 50,
        'totalAuraEarned': 50,
      },
    });
    backend.on('GET /aura/badges', {
      'badges': [
        {
          'type': 'first_challenge',
          'group': 'challenges',
          'title': 'First Challenge',
          'icon': 'trophy',
          'auraEarned': 50,
          'target': 1,
          'current': 1,
          'unlocked': true,
        },
        {
          'type': 'challenges_10',
          'group': 'challenges',
          'title': '10 Challenges',
          'icon': 'star',
          'auraEarned': 100,
          'target': 10,
          'current': 3,
          'unlocked': false,
        },
        {
          'type': 'referred_5',
          'group': 'squad',
          'title': '5 Referrals',
          'icon': 'users',
          'auraEarned': 200,
          'target': 5,
          'current': 1,
          'unlocked': false,
        },
      ],
      'unlockedCount': 1,
      'total': 3,
    });
  });
  tearDown(FakeAiAdsBackend.reset);

  Future<void> open(WidgetTester tester) async {
    await pumpAiScreen(tester, const MyAccountScreen());
  }

  testWidgets(
    'header: @handle, Share / Edit / Settings, name, city and the level card',
    (tester) async {
      await open(tester);
      expect(find.text('@yash'), findsOneWidget);
      expect(find.byKey(const Key('profile-share')), findsOneWidget);
      expect(find.byKey(const Key('profile-edit')), findsOneWidget);
      expect(find.byKey(const Key('profile-settings')), findsOneWidget);
      expect(find.text('Yash'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('profile-city')),
          matching: find.text('Amravati'),
        ),
        findsOneWidget,
      );
      final level = find.byKey(const Key('profile-level-card'));
      expect(
        find.descendant(of: level, matching: find.text('Level 6')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: level, matching: find.text('Rising')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: level, matching: find.text('550')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: level, matching: find.text('Level 7 at 600')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('profile-aura-to-next')), findsOneWidget);
      expect(find.text('50 Aura to go 🔥'), findsOneWidget);
    },
  );

  // Client, 30 Nov 2026 (G1 "Your galaxy"): each rank is a planet; better
  // rank = closer orbit.
  testWidgets('every rank is a planet in the galaxy, no explainer line', (
    tester,
  ) async {
    await open(tester);
    for (final k in [
      'region-global',
      'region-country',
      'region-city',
      'challenge-ch1',
    ]) {
      expect(find.byKey(Key('galaxy-planet-$k')), findsOneWidget, reason: k);
    }
    final city = find.byKey(const Key('galaxy-planet-region-city'));
    expect(
      find.descendant(of: city, matching: find.text('#1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: city, matching: find.text('Amravati')),
      findsOneWidget,
    );
    // Client, 30 Nov 2026: no explainer line under the galaxy.
    expect(
      find.textContaining('Each planet is one of your ranks'),
      findsNothing,
    );
    expect(find.byKey(const Key('profile-ranks-see-all')), findsOneWidget);
    // The city shows with a location icon, not the 📍 emoji.
    final city2 = find.byKey(const Key('profile-city'));
    expect(
      find.descendant(
        of: city2,
        matching: find.byIcon(Icons.location_on_rounded),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('📍'), findsNothing);
    // #1 orbits closer to you than #2.
    final core = tester.getCenter(find.byKey(const Key('profile-avatar')));
    double dist(String k) =>
        (tester.getCenter(find.byKey(Key('galaxy-planet-$k'))) - core).distance;
    expect(dist('region-city'), lessThan(dist('region-global')));
  });

  testWidgets(
    'a planet opens its board: a region one Aura Farmers, a challenge one its board',
    (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const Key('galaxy-planet-region-city')));
      await settle(tester);
      expect(
        tester
            .widget<LeaderboardScreen>(find.byType(LeaderboardScreen))
            .initialScope,
        'city',
      );
      // Filters pre-applied: the city board, all time, never Global first.
      final boards = backend.calls('GET', '/leaderboard');
      expect(boards, isNotEmpty);
      for (final r in boards) {
        expect(r.query['scope'], 'city');
        expect(r.query['period'] ?? 'all', 'all');
      }
      Navigator.of(tester.element(find.byType(LeaderboardScreen))).pop();
      await settle(tester);
      await tester.tap(find.byKey(const Key('galaxy-planet-challenge-ch1')));
      await settle(tester);
      final board = tester.widget<ChallengeLeaderboardScreen>(
        find.byType(ChallengeLeaderboardScreen),
      );
      expect(board.challengeId, 'ch1');
    },
  );

  testWidgets('See all opens every rank, best region first', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('profile-ranks-see-all')));
    await settle(tester);
    expect(find.text('Your ranks 🏆'), findsOneWidget);
    final cityY =
        tester.getTopLeft(find.byKey(const Key('rank-region-city'))).dy;
    final globalY =
        tester.getTopLeft(find.byKey(const Key('rank-region-global'))).dy;
    expect(cityY, lessThan(globalY));
  });

  testWidgets(
    'no ranks (or no endpoint): an empty galaxy that says how to start',
    (tester) async {
      backend.routes.remove('GET /leaderboard/me/ranks');
      await open(tester);
      expect(
        find.byKey(const Key('galaxy-planet-region-global')),
        findsNothing,
      );
      expect(
        find.text('Take a challenge to put your first planet in orbit ✦'),
        findsOneWidget,
      );
    },
  );

  testWidgets('the level card opens the full level card', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('profile-level-card')));
    await settle(tester);
    expect(find.byKey(const Key('levelProgressRing')), findsOneWidget);
    expect(find.text('YOUR AURA POINTS'), findsOneWidget);
  });

  testWidgets(
    'Badges: earned first, then the closest locked one; See all groups them',
    (tester) async {
      await open(tester);
      expect(find.text('1 of 3 · See all ›'), findsOneWidget);
      expect(find.byKey(const Key('badge-first_challenge')), findsOneWidget);
      expect(find.text('+50 ✓'), findsOneWidget);
      expect(find.text('3/10'), findsOneWidget);
      await tester.tap(find.byKey(const Key('profile-badges-see-all')));
      await settle(tester);
      expect(find.text('Your badges 🏅'), findsOneWidget);
      expect(find.text('CHALLENGES'), findsWidgets);
      expect(find.text('SQUAD'), findsOneWidget);
      expect(
        find.text('Next up: 10 Challenges — 7 to go · +100 Aura'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'no badges endpoint: the Badges section is hidden, nothing breaks',
    (tester) async {
      backend.routes.remove('GET /aura/badges');
      await open(tester);
      expect(find.text('Badges 🏅'), findsNothing);
      expect(find.byKey(const Key('profile-invite-card')), findsOneWidget);
    },
  );

  testWidgets(
    'Invite your squad explains the reward, copies the code and shows friends joined',
    (tester) async {
      await open(tester);
      final card = find.byKey(const Key('profile-invite-card'));
      expect(find.text('+50 Aura each'), findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('AURA42')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('Share your\ncode')),
        findsOneWidget,
      );
      // Client, 30 Nov 2026: a limited-time offer, and the reward is yours.
      expect(
        find.descendant(of: card, matching: find.text('⏳ LIMITED-TIME OFFER')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: card,
          matching: find.text('Invite friends, earn Aura'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('You get\n+50 Aura')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('1 joined')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('+50 earned ›')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('invite-copy-code')));
      await tester.pump();
      expect(find.text('Code copied — go share it 🤝'), findsOneWidget);
    },
  );

  testWidgets('Creator: "Go creator" starts the application for a player', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Go creator ›'), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile-creator')));
    await settle(tester);
    expect(find.byType(CreateCreatorProfileScreen), findsOneWidget);
  });

  testWidgets(
    'Saved is a tab: empty note, or your saved challenges with See all',
    (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const Key('profile-tab-saved')));
      await settle(tester);
      expect(find.text('Nothing saved yet'), findsOneWidget);
    },
  );

  testWidgets('Cards tab has an empty state until a challenge is scored', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('profile-tab-cards')));
    await settle(tester);
    expect(find.text('No cards yet'), findsOneWidget);
  });
}
