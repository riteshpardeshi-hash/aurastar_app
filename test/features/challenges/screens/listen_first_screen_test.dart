import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/challenges/models/challenge_type.dart';
import 'package:aura_app/features/challenges/screens/listen_first_screen.dart';

// The listening step of a Voice / Performance challenge (backend ADR 171).
void main() {
  Future<void> pump(WidgetTester tester, ChallengeSpec spec) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // No reference URL: the screen says the song can't play and still lets
    // the player record, without touching the video platform.
    await tester.pumpWidget(
      MaterialApp(
        home: ListenFirstScreen(
          challengeTitle: 'Sing it',
          challengeId: 'c1',
          referenceVideoUrl: '',
          spec: spec,
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('the back button and Sound on chip sit at the top', (
    tester,
  ) async {
    await pump(tester, const ChallengeSpec(type: ChallengeType.voice));
    expect(
      tester.getCenter(find.byIcon(Icons.arrow_back_rounded)).dy,
      lessThan(200),
    );
    expect(tester.getCenter(find.text('🔊 Sound on')).dy, lessThan(200));
  });

  testWidgets('hides the words until recording, and still offers to record '
      'when the song cannot play', (tester) async {
    await pump(
      tester,
      const ChallengeSpec(type: ChallengeType.voice, isTongueTwister: true),
    );
    expect(find.byKey(const Key('listen-failed')), findsOneWidget);
    expect(find.textContaining('words show when you record'), findsOneWidget);
    expect(find.byKey(const Key('listen-record')), findsOneWidget);
  });

  testWidgets('a performance tells the player to learn the moves too', (
    tester,
  ) async {
    await pump(tester, const ChallengeSpec(type: ChallengeType.performance));
    expect(find.textContaining('Learn the moves too'), findsOneWidget);
  });
}
