import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/features/account/screens/rewards_screen.dart';

// A brand coupon (backend ADR 184) in the player's vouchers shows its own
// title, its code and the brand it came from.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'api_access_token': 'token',
      'api_refresh_token': 'refresh',
      'api_user_id': 'user-1',
    });
  });

  tearDown(() {
    ApiClient.httpClient = http.Client();
  });

  // The real backend serves UTF-8 JSON; http.Response defaults to latin1 for
  // a bare string body, which throws on non-Latin1 chars (e.g. ₹ in a
  // voucher value). Mirror the real content-type so the decode path matches.
  http.Response json(Object body) => http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  // A tall surface so the whole scroll view is on-stage — otherwise a card in
  // the second section renders but sits below the fold and `find.text`
  // (which skips off-stage widgets) misses it.
  Future<void> useTallSurface(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  testWidgets('a brand coupon shows its title, code and the brand', (
    tester,
  ) async {
    await useTallSurface(tester);
    ApiClient.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/profile/offer-vouchers')) {
        return json({
          'status': 'success',
          'data': {
            'responses': [
              {
                'sourcing': 'BRAND_COUPON',
                'code': 'AURA30',
                'status': 'GRANTED',
                'levelAtGrant': 6,
                'offerName': '30% off summer drinks',
                'voucherValue': '30% off',
                'merchantName': 'Mango Drinks',
                'redeemUrl': 'https://api.example/api/v1/r/g1',
                'claimExpiresAt': '2099-01-01T00:00:00.000Z',
              },
            ],
          },
        });
      }
      return json({
        'status': 'success',
        'data': {'responses': []},
      });
    });

    await tester.pumpWidget(const MaterialApp(home: RewardsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('30% off summer drinks'), findsWidgets);
    expect(find.text('AURA30'), findsWidgets);
    expect(find.text('Mango Drinks'), findsOneWidget);
  });
}
