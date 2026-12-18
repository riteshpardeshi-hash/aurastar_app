import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/core/services/screen_cache.dart';
import 'package:aura_app/features/account/screens/my_account_screen.dart';
import 'package:aura_app/features/dashboard/dashboard.dart';
import 'package:aura_app/features/leaderboard/leaderboard_screen.dart';
import 'package:aura_app/features/season/season_config.dart';
import 'package:aura_app/features/season/season_service.dart';
import 'package:aura_app/features/shell/main_shell.dart';
import 'package:aura_app/shared/widgets/app_bottom_nav.dart';

// Christmas edition (ADR 049): the festive layer sits in MainShell over the tabs. The bottom
// nav is the app's most re-broken piece, so: with snow, sleigh and elf on, every tab still
// switches from the nav, and the Santa hat on Home's icon takes no taps of its own.
void main() {
  http.Response ok(Object body) => http.Response(jsonEncode({'status': 'success', 'data': body}), 200);

  const season = SeasonConfig(active: true, snow: true, sleigh: true, elf: true, hat: true, games: ['gift-catch']);

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'api_access_token': 'token',
      'api_refresh_token': 'refresh',
      'api_user_id': 'user-1',
    });
    SharedPreferences.setMockInitialValues({});
    ScreenCache.clear();
    SeasonService.instance.debugSet(season);
    ApiClient.httpClient = MockClient((request) async {
      final p = request.url.path;
      if (p.endsWith('/profile')) {
        return ok({
          'user': {'_id': 'user-1', 'displayName': 'Test User', 'auraPoints': 300, 'level': 3, 'tier': 'rookie', 'frame': 'wreath'},
        });
      }
      return ok({
        'challenges': [],
        'categories': [],
        'leaderboard': [],
        'responses': [],
        'items': [],
        'squads': [],
        'user': {'_id': 'user-1', 'displayName': 'Test User'},
      });
    });
  });

  tearDown(() {
    ApiClient.httpClient = http.Client();
    ScreenCache.clear();
    SeasonService.instance.debugReset();
  });

  Future<void> pumpShell(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: MainShell()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('with the festive layer on, every tab still switches from the nav', (tester) async {
    await pumpShell(tester);
    expect(find.byKey(const Key('festive-snow')), findsOneWidget);
    expect(find.byKey(const Key('nav-home-santa-hat')), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav-aura-farmers')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(LeaderboardScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(MyAccountScreen), findsOneWidget);

    // The hat sits on Home's icon: tapping there still goes Home.
    await tester.tap(find.byKey(const Key('nav-home-santa-hat')), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(MyAccountScreen), findsNothing);
    final nav = tester.widget<AppBottomNav>(find.byType(AppBottomNav));
    expect(nav.activeTab, AppNavTab.home);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the season off: no snow, no hat, the shell as before', (tester) async {
    SeasonService.instance.debugSet(SeasonConfig.off);
    await pumpShell(tester);
    expect(find.byKey(const Key('festive-snow')), findsNothing);
    expect(find.byKey(const Key('nav-home-santa-hat')), findsNothing);
  });

  testWidgets('the season switching on after launch keeps the tabs (no rebuild, no re-fetch)', (tester) async {
    SeasonService.instance.debugSet(SeasonConfig.off);
    await pumpShell(tester);
    final home = tester.state(find.byType(Dashboard));
    final board = tester.state(find.byType(LeaderboardScreen, skipOffstage: false));
    SeasonService.instance.debugSet(season);
    await tester.pump();
    expect(find.byKey(const Key('festive-snow')), findsOneWidget);
    expect(identical(tester.state(find.byType(Dashboard)), home), isTrue, reason: 'Home kept its state');
    expect(identical(tester.state(find.byType(LeaderboardScreen, skipOffstage: false)), board), isTrue);
    SeasonService.instance.debugSet(SeasonConfig.off);
    await tester.pump();
    expect(identical(tester.state(find.byType(Dashboard)), home), isTrue, reason: 'and when it ends');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the wearer\'s frame shows on the nav\'s profile avatar', (tester) async {
    await pumpShell(tester);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(find.descendant(of: find.byType(AppBottomNav), matching: find.byKey(const Key('avatar-frame-wreath'))), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
