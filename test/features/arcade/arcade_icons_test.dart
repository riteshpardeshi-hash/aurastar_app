import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/arcade/widgets/game_card.dart';

// Suhani (11 Dec 2026): several games shared an icon (cricket, football, tennis, the two
// running games...), so they were hard to tell apart. Every game gets its own.
void main() {
  test('every arcade game has its own icon', () {
    final byIcon = <int, List<String>>{};
    for (final g in kArcadeGames) {
      byIcon.putIfAbsent(g.icon.codePoint, () => []).add(g.id);
    }
    final shared = byIcon.values.where((ids) => ids.length > 1).toList();
    expect(shared, isEmpty, reason: 'games sharing an icon: $shared');
  });
}
