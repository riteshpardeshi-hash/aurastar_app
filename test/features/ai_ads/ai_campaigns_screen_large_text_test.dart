import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/ai_ads/screens/ai_campaigns_screen.dart';

import 'ai_ads_fake_backend.dart';

// Jiggy, 11 Dec 2026 ("the tabs are not coming proper"): on an iPhone with larger text the
// filter chips (sort, All, Joined) were cut off at the bottom: the row had a fixed height of 34.
// Growing that height with the text scaler wasn't enough: Android 14 scales small text much more
// than big (a 34 px row grows ~20 %, 12 px text 80 %), so the row now takes its chips' height.
void main() {
  tearDown(FakeAiAdsBackend.reset);

  testWidgets('with large text the filter chips are drawn whole', (tester) async {
    final backend = FakeAiAdsBackend();
    backend.on('GET /creator/ai-campaigns', {
      'responses': [
        {'_id': 'a', 'title': 'Summer splash', 'deadline': DateTime.now().add(const Duration(days: 2)).toIso8601String(), 'brand': {'_id': 'b1', 'name': 'Fizzy Co'}},
      ],
    });
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: const _AndroidLikeScaler()),
          child: child!,
        ),
        home: const AiCampaignsScreen(),
      ),
    );
    await settle(tester);

    final row = tester.getRect(find.ancestor(of: find.text('All'), matching: find.byType(Scrollable)).first);
    for (final label in ['All', 'Joined']) {
      // The chip text is 12 px; at 1.8× it needs 21.6 px. Squeezed into a fixed-height row it
      // gets less, and its bottom is cut off.
      final text = tester.getRect(find.text(label));
      final chip = tester.getRect(find.ancestor(of: find.text(label), matching: find.byType(Container)).first);
      expect(text.height, greaterThanOrEqualTo(12 * 1.8 - 0.5), reason: '"$label" is squeezed and cut off');
      expect(chip.bottom, lessThanOrEqualTo(row.bottom + 0.5));
    }
  });
}

/// Like Android 14's non-linear font scaling, pushed to the limit: small text grows a lot, big
/// sizes (like a fixed 34 px row scaled with the text) not at all.
class _AndroidLikeScaler extends TextScaler {
  const _AndroidLikeScaler();
  @override
  double scale(double fontSize) => fontSize <= 14 ? fontSize * 1.8 : fontSize;
  @override
  double get textScaleFactor => 1.8;
  @override
  bool operator ==(Object other) => other is _AndroidLikeScaler;
  @override
  int get hashCode => 7;
}
