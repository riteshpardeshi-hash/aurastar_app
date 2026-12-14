import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/arcade/games/aura_flash_tap_game.dart';

// Ritesh, 11 Dec 2026: Aura Flash Tap ended at 0 with "9802 ms average reaction". Only the orb
// took taps (a tap beside it did nothing while the clock ran), a missed flash had no limit, and
// a second tap on the same flash was timed again.
void main() {
  Future<List<int>> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scores = <int>[];
    await tester.pumpWidget(MaterialApp(home: AuraFlashTapGame(bestScore: 0, onBack: () {}, onFinish: scores.add)));
    await tester.tap(find.text('START RUN'));
    await tester.pump();
    return scores;
  }

  Future<void> untilFlash(WidgetTester tester) async {
    for (var i = 0; i < 60 && find.text('TAP!').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('TAP!'), findsOneWidget);
  }

  testWidgets('a tap beside the orb counts, once per flash', (tester) async {
    await open(tester);
    await untilFlash(tester);
    final area = tester.getRect(find.byKey(const Key('flash-area')));
    await tester.tapAt(Offset(area.left + 20, area.bottom - 20)); // far from the orb
    await tester.pump();
    expect(find.textContaining(' ms'), findsOneWidget, reason: 'the reaction was timed');
    expect(find.text('ROUND 1 / 5'), findsOneWidget);
    await tester.tapAt(Offset(area.left + 20, area.bottom - 20)); // again, same flash
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Too soon'), findsNothing, reason: 'nothing counts between flashes');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('ROUND 2 / 5'), findsOneWidget);
  });

  // Phone test, 14 Dec 2026: a tap near the screen's edge still did nothing. The tap area was
  // only as wide as its column (the orb, ~300 px), so the test above, which taps inside that
  // area, passed while most of the screen was dead.
  testWidgets('a tap near the edge of the screen counts', (tester) async {
    await open(tester);
    await untilFlash(tester);
    final area = tester.getRect(find.byKey(const Key('flash-area')));
    expect(area.width, greaterThan(1000), reason: 'the tap area spans the screen');
    await tester.tapAt(Offset(40, area.center.dy));
    await tester.pump();
    expect(find.textContaining(' ms'), findsOneWidget, reason: 'the reaction was timed');
  });

  testWidgets('a missed flash counts as 1 s, not as long as you wait', (tester) async {
    final scores = await open(tester);
    for (var round = 0; round < 5; round++) {
      await untilFlash(tester);
      await tester.pump(const Duration(milliseconds: 1100));
      if (round < 4) expect(find.text('Too slow'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 800));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1000 ms average reaction'), findsOneWidget);
    expect(scores, hasLength(1));
  });
}
