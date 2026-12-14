import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/leaderboard/widgets/leaderboard_widgets.dart';

// Suhani, 14 Dec 2026: players with 0 Aura all showed "4" beside "0 Aura" and the board
// looked broken. A player with no Aura has no place yet: "–".
void main() {
  Future<String> rankText(WidgetTester tester, Map<String, dynamic> entry, int rank) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: LbPlayerRow(entry: entry, rank: rank, isMe: false)),
    ));
    return tester.widget<Text>(find.byKey(Key('lb-rank-${entry['id']}'))).data!;
  }

  testWidgets('a player with 0 Aura shows "–", not a shared rank', (tester) async {
    expect(await rankText(tester, {'id': 'a', 'displayName': 'Smit', 'score': 0}, 4), '–');
  });

  testWidgets('a player with Aura keeps their rank', (tester) async {
    expect(await rankText(tester, {'id': 'b', 'displayName': 'Yash', 'score': 762}, 3), '3');
  });
}
