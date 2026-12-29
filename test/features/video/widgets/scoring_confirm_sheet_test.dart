import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/core/services/challenges_service.dart';
import 'package:aura_app/features/video/widgets/scoring_confirm_sheet.dart';

// Client, 29 Dec 2026: "are you sure you want to put this up for scoring", with a countdown.
void main() {
  Future<List<bool>> open(WidgetTester tester, ScoringAllowance? allowance) async {
    final answers = <bool>[];
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => answers.add(await confirmScoring(context, allowance)),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return answers;
  }

  ScoringAllowance allow(int left) => ScoringAllowance(
        limit: 5,
        left: left,
        resetsAt: DateTime.now().add(const Duration(hours: 4, minutes: 5, seconds: 30)),
      );

  testWidgets('says what is left and when it starts again; only "yes" is a yes', (tester) async {
    final answers = await open(tester, allow(2));
    expect(find.text('2 of 5'), findsOneWidget);
    expect(find.text('4h 05m'), findsOneWidget);
    await tester.tap(find.byKey(const Key('scoring-no')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20)); // beside the sheet
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('scoring-yes')));
    await tester.pumpAndSettle();
    expect(answers, [false, false, true]);
  });

  testWidgets('with none left there is nothing to say yes to', (tester) async {
    final answers = await open(tester, allow(0));
    expect(find.text("You've put up all 5 videos for scoring today."), findsOneWidget);
    expect(find.byKey(const Key('scoring-no')), findsNothing);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(answers, [false]);
  });

  testWidgets('without a limit it still asks', (tester) async {
    final answers = await open(tester, null);
    expect(find.textContaining('left today'), findsNothing);
    await tester.tap(find.text('Yes, score it'));
    await tester.pumpAndSettle();
    expect(answers, [true]);
  });

  test('time left, and what the server sends', () {
    final now = DateTime(2026, 12, 29, 23, 47, 30);
    expect(timeUntil(DateTime(2026, 12, 30), now: now), '12m 30s');
    expect(timeUntil(DateTime(2026, 12, 29), now: now), '0s');
    expect(ScoringAllowance.fromJson({'limit': null, 'left': null, 'resetsAt': '2026-12-29T18:30:00.000Z'}), isNull);
    expect(ScoringAllowance.fromJson({'limit': 5, 'left': 2, 'resetsAt': '2026-12-29T18:30:00.000Z'})?.left, 2);
  });
}
