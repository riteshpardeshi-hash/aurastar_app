import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/core/services/connectivity_probe.dart';
import 'package:aura_app/features/dashboard/dashboard.dart';

// Ritesh, 11 Dec 2026: "When I close Aura Arena and come back", Home showed "Couldn't reach
// Aura's servers" with Retry. Home re-fetches the profile every 20 s; one failed re-fetch (the
// network still waking up) replaced the whole loaded screen with the error. It now keeps the
// profile it has.
void main() {
  var down = false;

  setUp(() {
    down = false;
    FlutterSecureStorage.setMockInitialValues({
      'api_access_token': 'token',
      'api_refresh_token': 'refresh',
      'api_user_id': 'user-1',
    });
    SharedPreferences.setMockInitialValues({});
    ConnectivityProbe.httpClient = MockClient((_) async => throw http.ClientException('Connection closed'));
    ApiClient.httpClient = MockClient((request) async {
      if (down) throw http.ClientException('Connection closed before full header was received');
      if (request.url.path.endsWith('/profile')) {
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'user': {'_id': 'user-1', 'displayName': 'Tushar', 'username': 'tushar', 'auraPoints': 1240, 'level': 3, 'isProfileComplete': true},
            },
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'status': 'fail'}), 404);
    });
  });

  tearDown(() {
    ApiClient.httpClient = http.Client();
    ConnectivityProbe.httpClient = http.Client();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('a failed background refresh keeps Home on screen', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Dashboard()));
    await settle(tester);
    expect(find.text('@tushar'), findsOneWidget);

    down = true;
    await tester.pump(const Duration(seconds: 21)); // the profile poll fires
    await settle(tester);
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    await settle(tester);

    expect(find.textContaining("Couldn't reach Aura's servers"), findsNothing);
    expect(find.text('@tushar'), findsOneWidget);
  });
}
