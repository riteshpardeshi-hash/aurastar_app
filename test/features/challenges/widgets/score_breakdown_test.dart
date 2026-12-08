import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/challenges/widgets/score_breakdown.dart';

Widget _host(Map<String, dynamic> s) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(child: ScoreBreakdown(submission: s)),
  ),
);

void main() {
  final voice = {
    'aiScore': 77,
    'voiceScore': 81,
    'categoryScores': [
      {'key': 'pitch', 'name': 'Pitch', 'score': 24, 'maxScore': 30},
      {
        'key': 'rhythm',
        'name': 'Rhythm and timing',
        'score': 16,
        'maxScore': 20,
      },
    ],
    'audioAnalysis': {'snrDb': 18.2, 'noisePenalty': 3.5},
  };

  test('applies only to voice / performance submissions', () {
    expect(ScoreBreakdown.appliesTo(voice), isTrue);
    expect(
      ScoreBreakdown.appliesTo({'aiScore': 75, 'categoryScores': []}),
      isFalse,
    );
    expect(
      ScoreBreakdown.appliesTo({
        'aiScore': 75,
        'categoryScores': [
          {'name': 'x'},
        ],
      }),
      isFalse,
      reason: 'a Moves take has no audio analysis',
    );
    expect(ScoreBreakdown.appliesTo(null), isFalse);
  });

  testWidgets('a voice take: one bar per category and the noise deduction', (
    tester,
  ) async {
    await tester.pumpWidget(_host(voice));
    expect(find.text('Pitch'), findsOneWidget);
    expect(find.text('24 / 30'), findsOneWidget);
    expect(find.text('16 / 20'), findsOneWidget);
    expect(find.textContaining('Background noise (18 dB)'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('score-noise'))).data,
      '−3.5',
    );
    expect(find.text('MOVES · 75/100'), findsNothing);
  });

  testWidgets('a clean performance: grouped Moves / Voice, no deduction', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host({
        'aiScore': 78,
        'moveScore': 75,
        'voiceScore': 81,
        'categoryScores': [
          {
            'name': 'Moves match',
            'score': 30,
            'maxScore': 35,
            'group': 'moves',
          },
          {'name': 'Pitch', 'score': 24, 'maxScore': 30, 'group': 'voice'},
        ],
        'audioAnalysis': {'snrDb': 31, 'noisePenalty': 0},
      }),
    );
    expect(find.text('MOVES · 75/100'), findsOneWidget);
    expect(find.text('VOICE · 81/100'), findsOneWidget);
    expect(find.textContaining('Clean audio'), findsOneWidget);
    expect(find.byKey(const Key('score-noise')), findsNothing);
  });
}
