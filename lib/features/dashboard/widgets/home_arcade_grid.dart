/// How many arcade icons per row on Home's Arcade card: the most of 10, 8, 5 or 4 that still
/// leaves each icon at least [minTile] wide, so the 40 games make full rows that fill the card
/// (Ritesh, 11 Dec 2026: a fixed 32 px icon gave 7 a row, a short last row and an empty strip).
int homeArcadeColumns(double width, int count, {double minTile = 30, double gap = 6}) {
  for (final cols in const [10, 8, 5, 4]) {
    final tile = (width - gap * (cols - 1)) / cols;
    if (tile >= minTile && count % cols == 0) return cols;
  }
  for (final cols in const [10, 8, 5, 4]) {
    if ((width - gap * (cols - 1)) / cols >= minTile) return cols;
  }
  return 4;
}
