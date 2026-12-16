import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/core/services/ai_votes_service.dart';
import 'package:aura_app/features/dashboard/widgets/ai_vote_row.dart';

void main() {
  testWidgets('hidden with no open vote; lists open contests and whether you voted', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: AiVoteRow(load: () async => const []))));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ai-vote-row')), findsNothing);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AiVoteRow(
          key: const ValueKey('b'),
          load: () async => const [
            VotingContest(id: 'c1', title: 'Mango ad', brandName: 'Juicy', entries: 7),
            VotingContest(id: 'c2', title: 'Shoe drop', entries: 3, voted: true),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Vote for Most Liked 💜'), findsOneWidget);
    expect(find.text('Juicy · 7 ads'), findsOneWidget);
    expect(find.text('Voted ✓'), findsOneWidget);
    expect(find.text('Vote ›'), findsOneWidget);
  });
}
