import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/dashboard/widgets/home_arcade_grid.dart';

// Ritesh, 11 Dec 2026: Home's arcade icons came 7 a row on his phone with a short last row and
// an empty strip on the right. The count per row now divides the games and fills the width.
void main() {
  test('full rows of 40 games on narrow and wide phones', () {
    for (final width in [260.0, 296.0, 330.0, 360.0, 420.0, 560.0]) {
      final cols = homeArcadeColumns(width, 40);
      expect(40 % cols, 0, reason: 'at $width px: $cols a row leaves a short last row');
      expect((width - 6 * (cols - 1)) / cols, greaterThanOrEqualTo(30));
    }
    expect(homeArcadeColumns(400, 40), 10);
    expect(homeArcadeColumns(296, 40), 8);
  });
}
