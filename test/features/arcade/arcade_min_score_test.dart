import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/arcade/arcade_scoring.dart';

// Ritesh, 11 Dec 2026: "Score should not be 0". Every run shows, and earns, at least 1.
void main() {
  test('no game scores 0, however badly it went', () {
    for (final id in arcadeScaledGames) {
      expect(arcadeAura(id, 0), greaterThanOrEqualTo(1), reason: id);
      expect(arcadeAura(id, -500), 1, reason: id);
      expect(arcadeAura(id, 1 << 20), 100, reason: id);
    }
    expect(arcadeAura('unknown-game', 0), 1);
  });
}
