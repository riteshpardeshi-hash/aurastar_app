import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/features/dashboard/dashboard.dart';

// Home's "Brands" strip (client, 14 Dec 2026): like Top Creators, but just "Brands" and the
// newest few. The API lists brands newest first; Home shows the first 5 in that order.
// Its own file: Dashboard leaks periodic timers across pumps (see dashboard_header_test).
void main() {
  final brandsAsked = <Uri>[];

  setUp(() {
    brandsAsked.clear();
    FlutterSecureStorage.setMockInitialValues({
      'api_access_token': 'token',
      'api_refresh_token': 'refresh',
      'api_user_id': 'user-1',
    });
    SharedPreferences.setMockInitialValues({});
    ApiClient.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/profile')) {
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'user': {
                '_id': 'user-1',
                'displayName': 'Test',
                'username': 'test',
                'isProfileComplete': true,
              },
            },
          }),
          200,
        );
      }
      if (path.endsWith('/brands')) {
        brandsAsked.add(request.url);
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'docs': [
                for (var i = 1; i <= 6; i++)
                  {'_id': 'b$i', 'displayName': 'Brand $i', 'avatar': null},
              ],
            },
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'status': 'fail'}), 404);
    });
  });

  tearDown(() => ApiClient.httpClient = http.Client());

  testWidgets('shows "Brands" with the 5 newest brands, in the order the API gives', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Dashboard()));
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    expect(brandsAsked, isNotEmpty);
    expect(brandsAsked.first.queryParameters['limit'], '5');
    final strip = find.byKey(const Key('home-brands'));
    expect(strip, findsOneWidget);
    expect(find.descendant(of: strip, matching: find.text('Brands')), findsOneWidget);
    for (var i = 1; i <= 5; i++) {
      expect(find.byKey(Key('home-brand-b$i')), findsOneWidget);
    }
    expect(find.byKey(const Key('home-brand-b6')), findsNothing);
    // Left to right in the API's (newest-first) order.
    final xs = [
      for (var i = 1; i <= 5; i++) tester.getCenter(find.byKey(Key('home-brand-b$i'))).dx,
    ];
    expect(xs, orderedEquals([...xs]..sort()));
    // No follower counts, unlike Top Creators.
    expect(find.descendant(of: strip, matching: find.textContaining('follower')), findsNothing);
  });
}
