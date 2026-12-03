import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/features/auth/screens/setup_screen.dart';

// The invite code from a link is shown on the permissions step, sent when the
// user continues, and a refused code is explained instead of silently dropped.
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
    // Camera and Microphone are the first two switches.
    final switches = find.byType(Switch);
    await tester.tap(switches.at(0));
    await tester.tap(switches.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
  }

  testWidgets('pre-fills the code saved from an invite link', (tester) async {
    SharedPreferences.setMockInitialValues({'pending_referral_code': 'ab12cd34'});

    await pumpSetup(tester);

    final field = tester.widget<TextField>(find.byKey(const Key('invite-code-field')));
    expect(field.controller!.text, 'AB12CD34');
  });

  testWidgets('a refused code is shown, sent as `code`, and the user stays', (tester) async {
    SharedPreferences.setMockInitialValues({'pending_referral_code': 'AB12CD34'});
    final bodies = <dynamic>[];
    ApiClient.httpClient = MockClient((req) async {
      bodies.add(jsonDecode(req.body));
      return http.Response(
        jsonEncode({'status': 'fail', 'message': 'This referral code has expired.'}),
        400,
      );
    });

    await pumpSetup(tester);
    await grantRequiredAndContinue(tester);

    expect(bodies, [
      {'code': 'AB12CD34'},
    ]);
    expect(find.byKey(const Key('invite-code-error')), findsOneWidget);
    expect(find.text('This referral code has expired.'), findsOneWidget);
    expect(find.byType(SetupScreen), findsOneWidget);
    // The code is kept so the user can fix it or clear it.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('pending_referral_code'), 'AB12CD34');
  });

  testWidgets('with the code cleared, nothing is sent', (tester) async {
    SharedPreferences.setMockInitialValues({'pending_referral_code': 'AB12CD34'});
    var calls = 0;
    ApiClient.httpClient = MockClient((_) async {
      calls++;
      return http.Response('{}', 500);
    });

    await pumpSetup(tester);
    await tester.tap(find.byTooltip('Clear invite code'));
    await tester.pump();

    final field = tester.widget<TextField>(find.byKey(const Key('invite-code-field')));
    expect(field.controller!.text, isEmpty);
    expect(calls, 0);
  });
}
