import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/features/auth/screens/setup_screen.dart';

// Founding Creator links (backend ADR 182): a sign-up that started from /founders or
// /founders/CODE tells the backend so, with the invite code or on its own. Codes are made up.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'api_access_token': 't',
      'api_refresh_token': 'r',
      'api_user_id': 'u1',
    });
  });
  tearDown(() => ApiClient.httpClient = http.Client());

  Future<void> pumpSetup(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: SetupScreen()));
    await tester.pumpAndSettle();
  }

  Future<void> grantRequiredAndContinue(WidgetTester tester) async {
    final switches = find.byType(Switch);
    await tester.tap(switches.at(0));
    await tester.tap(switches.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('the invite code from a Founders link is sent with its source', (tester) async {
    SharedPreferences.setMockInitialValues({
      'pending_referral_code': 'AURA42',
      'pending_signup_source': 'founders_link',
      'install_referrer_checked_v1': true,
    });
    final sent = <String, dynamic>{};
    ApiClient.httpClient = MockClient((req) async {
      sent[req.url.path] = jsonDecode(req.body);
      // Refused, so the screen stays and the test needn't build the home shell.
      return http.Response(jsonEncode({'status': 'fail', 'message': 'This referral code has expired.'}), 400);
    });

    await pumpSetup(tester);
    await grantRequiredAndContinue(tester);

    expect(sent.keys.single, endsWith('/referrals/apply'));
    expect(sent.values.single, {'code': 'AURA42', 'source': 'founders_link'});
    // Nothing is lost while the code is being fixed.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('pending_signup_source'), 'founders_link');
  });

  testWidgets('a normal invite link sends no source', (tester) async {
    SharedPreferences.setMockInitialValues({
      'pending_referral_code': 'AURA42',
      'install_referrer_checked_v1': true,
    });
    final bodies = <dynamic>[];
    ApiClient.httpClient = MockClient((req) async {
      bodies.add(jsonDecode(req.body));
      return http.Response(jsonEncode({'status': 'fail', 'message': 'This referral code has expired.'}), 400);
    });

    await pumpSetup(tester);
    await grantRequiredAndContinue(tester);
    expect(bodies, [
      {'code': 'AURA42'},
    ]);
  });
}
