import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/core/utils/deep_link_validation.dart';
import 'package:aura_app/features/explore/screens/brand_profile_screen.dart';

// Suhani, 14 Dec 2026: sharing a brand only sent "Check out FitNest on Aura Arena 🌟".
// The share now carries the brand page's link, and the app opens that link.
void main() {
  test('the brand share link points at that brand and the app accepts it', () {
    final url = brandShareUrl('6a3e84121d803ab4e7f5f401');
    expect(url, 'https://aura-app-efae1.web.app/brand/6a3e84121d803ab4e7f5f401');
    expect(deepLinkValidationError(Uri.parse(url)), isNull);
  });
}
