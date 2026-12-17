import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/challenges/widgets/coupons_sheet.dart';

// A brand coupon (backend ADR 184) is a real code from the brand: its link goes
// through our /r/ tap counter, but it must not be mistaken for a partner deal.
void main() {
  test('a brand coupon is a code from the brand, not a partner deal', () {
    final brand = {
      'sourcing': 'BRAND_COUPON',
      'code': 'AURA30',
      'merchantName': 'Mango Drinks',
      'redeemUrl': 'https://api.example/api/v1/r/abc',
    };
    expect(couponIsCatalog(brand), isFalse);
    expect(couponIsFromBrand(brand), isTrue);

    final partner = {
      'sourcing': 'CATALOG',
      'redeemUrl': 'https://api.example/api/v1/r/x',
    };
    expect(couponIsCatalog(partner), isTrue);
    expect(couponIsFromBrand(partner), isFalse);

    // Older rows without `sourcing` still fall back to the /r/ tell.
    expect(
      couponIsCatalog({'redeemUrl': 'https://api.example/api/v1/r/y'}),
      isTrue,
    );
  });
}
