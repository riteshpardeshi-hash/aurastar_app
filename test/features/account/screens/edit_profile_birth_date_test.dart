import 'dart:convert';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/features/account/screens/edit_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The birth date can be changed in Edit Profile (birthday double Aura, backend ADR 198).
void main() {
  Map<String, dynamic>? sent;

  Future<void> open(WidgetTester tester, {String? dob}) async {
    SharedPreferences.setMockInitialValues({});
    sent = null;
    ApiClient.httpClient = MockClient((request) async {
      if (request.method == 'PATCH') sent = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'status': 'success',
          'data': {
            'user': {
              'displayName': 'Asha',
              'profileName': 'asha',
              'gender': 'female',
              if (dob != null) 'dateOfBirth': dob,
            },
          },
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    await tester.pumpWidget(const MaterialApp(home: EditProfileScreen()));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the saved date, and sends the new one', (tester) async {
    await open(tester, dob: '2001-07-31T00:00:00.000Z');
    expect(find.text('31 / 07 / 2001'), findsOneWidget);
    await tester.tap(find.text('31 / 07 / 2001'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('15 / 07 / 2001'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(sent?['dateOfBirth'], '2001-07-15');
  });

  testWidgets('leaves the date out when it was not changed', (tester) async {
    await open(tester, dob: '2001-07-31T00:00:00.000Z');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(sent, isNotNull);
    expect(sent!.containsKey('dateOfBirth'), isFalse);
  });

  testWidgets('a missing or very old date still opens the picker', (tester) async {
    await open(tester);
    await tester.tap(find.text('DD / MM / YYYY'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await open(tester, dob: '1940-02-03T00:00:00.000Z');
    await tester.pumpWidget(const SizedBox());
    await open(tester, dob: '1940-02-03T00:00:00.000Z');
    await tester.tap(find.text('03 / 02 / 1940'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
