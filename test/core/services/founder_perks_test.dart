import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/core/services/creator_economy_service.dart';
import 'package:aura_app/features/ai_ads/widgets/ai_campaign_bits.dart';

void main() {
  test('perks parse from the Founder status, with safe defaults for an older backend', () {
    final p = FounderPerks.fromJson({
      'spotlights': {'total': 5, 'used': 2, 'left': 3, 'days': 10},
      'briefHeadStartHours': 24,
      'earlyAccess': ['duet_mode'],
    });
    expect([p.spotlightsTotal, p.spotlightsUsed, p.spotlightsLeft, p.spotlightDays], [5, 2, 3, 10]);
    expect(p.briefHeadStartHours, 24);
    expect(p.earlyAccess, ['duet_mode']);
    final old = FounderPerks.fromJson(null);
    expect([old.spotlightsTotal, old.spotlightsLeft, old.briefHeadStartHours], [3, 0, 48]);
  });

  test('the Founders-only label counts the hours left and disappears after', () {
    final now = DateTime.utc(2026, 12, 16, 10);
    expect(AiCampaignBits.foundersOnlyLabel(now.add(const Duration(hours: 30, minutes: 10)), now: now),
        '👑 Founders only · 31h left');
    expect(AiCampaignBits.foundersOnlyLabel(now.subtract(const Duration(minutes: 1)), now: now), isNull);
    expect(AiCampaignBits.foundersOnlyLabel(null, now: now), isNull);
  });
}
