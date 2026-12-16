import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/core/services/creator_economy_service.dart';
import 'package:aura_app/features/dashboard/widgets/founder_spotlight_row.dart';

// The Founder Spotlight row on Home (backend ADR 181). Names are made up.
void main() {
  Future<void> pump(WidgetTester tester, List<LiveSpotlight> items) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: FounderSpotlightRow(load: () async => items)),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('hides itself while no founder has a live Spotlight', (tester) async {
    await pump(tester, const []);
    expect(find.byKey(const Key('founder-spotlight-row')), findsNothing);
    expect(find.text('Founder Spotlight 👑'), findsNothing);
  });

  testWidgets('shows each spotlighted challenge with its founder', (tester) async {
    await pump(tester, const [
      LiveSpotlight(challengeId: 'c1', title: 'Moonwalk', creatorName: 'Riya'),
      LiveSpotlight(challengeId: 'c2', title: 'Kick flip', creatorName: 'Kabir'),
    ]);
    expect(find.text('Founder Spotlight 👑'), findsOneWidget);
    expect(find.byKey(const Key('founder-spotlight-c1')), findsOneWidget);
    expect(find.text('Moonwalk'), findsOneWidget);
    expect(find.text('👑 Kabir'), findsOneWidget);
  });
}
