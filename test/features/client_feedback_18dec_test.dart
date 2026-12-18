import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/core/app_build.dart';
import 'package:aura_app/features/account/widgets/profile_badges.dart';
import 'package:aura_app/core/services/badges_service.dart';
import 'package:aura_app/features/arcade/games/sports/car_racing_game.dart';
import 'package:aura_app/features/arcade/pop/pop_palette.dart';
import 'package:aura_app/features/arcade/widgets/arcade_demo.dart';
import 'package:aura_app/features/arcade/widgets/arcade_game_shell.dart';
import 'package:aura_app/shared/widgets/photo_viewer.dart';
import 'package:aura_app/shared/widgets/whats_new_sheet.dart';

/// Jignesh's and Ritesh's feedback of 18 Dec 2026.
void main() {
  group('Car Racing: a tap goes to the lane under the finger', () {
    test('each lane owns the road up to halfway to its neighbour', () {
      const c = CarRacingLanes.centres;
      expect(carLaneAt(0), 0);
      expect(carLaneAt(c[0]), 0);
      expect(carLaneAt((c[0] + c[1]) / 2 - 1), 0);
      expect(carLaneAt((c[0] + c[1]) / 2 + 1), 1);
      expect(carLaneAt(c[1]), 1);
      expect(carLaneAt((c[1] + c[2]) / 2 + 1), 2);
      expect(carLaneAt(c[2] + 80), 2, reason: 'past the right edge is still the right lane');
    });

    test('from the left lane, one tap on the right lane gets there (it used to move one lane)', () {
      // The old rule moved one lane per tap; the client wants the tapped lane at once.
      expect(carLaneAt(CarRacingLanes.centres[2]), 2);
    });
  });

  group('Arcade colours: option B, candy gradients', () {
    test('every card\'s two ends hold white text at 4.5:1', () {
      double contrast(Color c) => 1.05 / (c.computeLuminance() + .05);
      for (final c in PopPalette.cards) {
        final ends = PopPalette.candyOf(c);
        expect(ends, hasLength(2));
        expect(ends[0], isNot(ends[1]), reason: 'a real gradient, not one colour');
        for (final e in ends) {
          expect(contrast(e), greaterThanOrEqualTo(4.5), reason: '$c → $e');
        }
      }
    });
  });

  group('App updates', () {
    test('the build number in the code matches pubspec.yaml', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final build = RegExp(r'^version:\s*[\d.]+\+(\d+)', multiLine: true).firstMatch(pubspec)!.group(1);
      expect(kAppBuildNumber, int.parse(build!), reason: 'bump lib/core/app_build.dart with pubspec.yaml');
    });

    test('below the minimum must update, below the recommended should, else fine', () {
      expect(appVersionStatus(16, minBuild: 17, recommendedBuild: 18), AppVersionStatus.forceUpdate);
      expect(appVersionStatus(16, minBuild: 10, recommendedBuild: 17), AppVersionStatus.softUpdate);
      expect(appVersionStatus(17, minBuild: 10, recommendedBuild: 17), AppVersionStatus.ok);
    });

    test('"What\'s new" shows once, after an update, with notes for this build', () {
      List<String> show({int? last, int? notesFor = 17, int build = 17}) =>
          whatsNewToShow(build: build, lastSeenBuild: last, notesBuild: notesFor, notes: const ['Games leaderboard', ' ']);
      expect(show(last: 16), ['Games leaderboard'], reason: 'just updated; blank notes dropped');
      expect(show(last: 17), isEmpty, reason: 'already seen on this build');
      expect(show(last: null), isEmpty, reason: 'a fresh install has nothing "new"');
      expect(show(last: 16, notesFor: 16), isEmpty, reason: 'notes written for another build');
    });

    testWidgets('the sheet lists the notes and closes', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showWhatsNewSheet(context, const ['Games on the leaderboard', 'Tap a photo to zoom']),
            child: const Text('open'),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('whats-new-title')), findsOneWidget);
      expect(find.text('Games on the leaderboard'), findsOneWidget);
      await tester.tap(find.byKey(const Key('whats-new-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('whats-new-title')), findsNothing);
    });
  });

  group('Photos open full screen', () {
    Widget host(String url) => MaterialApp(
          home: Scaffold(
            body: Center(
              child: PhotoViewerTap(
                url: url,
                heroTag: 'p',
                child: const SizedBox(key: Key('avatar'), width: 80, height: 80),
              ),
            ),
          ),
        );

    testWidgets('tapping a photo opens it, and ✕ closes it', (tester) async {
      await tester.pumpWidget(host('https://example.com/a.jpg'));
      await tester.tap(find.byKey(const Key('avatar')));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoViewerScreen), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget, reason: 'pinch to zoom');
      await tester.tap(find.byKey(const Key('photo-viewer-close')));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoViewerScreen), findsNothing);
    });

    testWidgets('a swipe down closes it', (tester) async {
      await tester.pumpWidget(host('https://example.com/a.jpg'));
      await tester.tap(find.byKey(const Key('avatar')));
      await tester.pumpAndSettle();
      await tester.drag(find.byKey(const Key('photo-viewer-drag')), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoViewerScreen), findsNothing);
    });

    testWidgets('no photo (a letter placeholder) opens nothing', (tester) async {
      await tester.pumpWidget(host(''));
      await tester.tap(find.byKey(const Key('avatar')));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoViewerScreen), findsNothing);
    });
  });

  group('How-to-play demo', () {
    Widget shell(ArcadePhase phase) => MaterialApp(
          home: ArcadeGameShell(
            title: 'Car Racing',
            eyebrow: 'DODGE',
            howTo: 'Tap a lane',
            accent: Colors.pink,
            bestScore: 0,
            phase: phase,
            status: '',
            message: '',
            board: const SizedBox(width: 300, height: 300),
            score: 0,
            resultLine: '',
            onBack: () {},
            onStart: () {},
            demo: const ArcadeDemo([
              ArcadeDemoStep.tap(Offset(.2, .5), 'Tap a lane to drive into it'),
              ArcadeDemoStep.swipe(Offset(.6, .5), Offset(.3, .5), 'Or swipe'),
            ]),
          ),
        );

    testWidgets('loops the steps before a run', (tester) async {
      await tester.pumpWidget(shell(ArcadePhase.intro));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Tap a lane to drive into it'), findsOneWidget);
      expect(find.byKey(const Key('arcade-demo-finger')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1600));
      expect(find.text('Or swipe'), findsOneWidget, reason: 'the next step');
      await tester.pump(const Duration(milliseconds: 1600));
      expect(find.text('Tap a lane to drive into it'), findsOneWidget, reason: 'and round again');
    });

    testWidgets('gone once the run starts', (tester) async {
      await tester.pumpWidget(shell(ArcadePhase.playing));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const Key('arcade-demo-caption')), findsNothing);
    });
  });

  group('Referral badges say what they pay', () {
    testWidgets('locked squad badges show their Aura, and the per-friend Aura is explained', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showAllBadgesSheet(
              context,
              const [
                ProfileBadge(type: 'referral_1', title: 'First Referral', icon: 'user-plus', group: 'squad', target: 1, auraEarned: 75),
                ProfileBadge(type: 'referral_5', title: '5 Referrals', icon: 'users', group: 'squad', target: 5, auraEarned: 200),
              ],
              auraPerFriend: 50,
            ),
            child: const Text('open'),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.textContaining('+50 Aura'), findsOneWidget);
      expect(find.text('+75 Aura'), findsOneWidget);
      expect(find.text('+200 Aura'), findsOneWidget);
    });
  });
}
