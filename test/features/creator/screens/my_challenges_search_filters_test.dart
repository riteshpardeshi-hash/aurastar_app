import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/core/services/category_store.dart';
import 'package:aura_app/features/creator/screens/creator_challenges_screen.dart';

// My Challenges (client, 30 Nov + 1 Dec 2026): search, status, category and
// sort combine on the server; an empty result names the search; archived
// challenges can be unarchived.
void main() {
  late List<Map<String, String>> listQueries;
  late List<String> unarchived;
  late List<Map<String, dynamic>> rows;

  setUp(() {
    CategoryStore.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({
      'api_access_token': 'creator-token',
      'api_refresh_token': 'refresh',
      'api_user_id': 'user-1',
    });
    listQueries = [];
    unarchived = [];
    rows = [
      {'_id': 'c1', 'title': 'Plank hold', 'submissionStatus': 'LIVE', 'players': 12, 'views': 340},
      {'_id': 'c2', 'title': 'Face dance', 'submissionStatus': 'ARCHIVED', 'players': 3, 'views': 40},
    ];
    ApiClient.httpClient = MockClient((req) async {
      final path = req.url.path;
      Object data;
      if (path.endsWith('/creator/challenges/status-summary')) {
        data = {'total': 2, 'byStatus': {'LIVE': 1, 'ARCHIVED': 1}};
      } else if (path.endsWith('/creator/challenges/filters')) {
        data = {
          'statuses': [
            {'value': 'LIVE', 'label': 'Live'},
            {'value': 'ARCHIVED', 'label': 'Archived'},
          ],
        };
      } else if (path.endsWith('/creator/challenges/submissions')) {
        final q = req.url.queryParameters;
        listQueries.add(q);
        final search = (q['search'] ?? '').toLowerCase();
        final matches = rows.where((r) {
          final words = search.split(' ').where((w) => w.isNotEmpty);
          final title = (r['title'] as String).toLowerCase();
          return words.every(title.contains) &&
              (q['status'] == null || r['submissionStatus'] == q['status']);
        }).toList();
        data = {'responses': matches, 'totalCount': matches.length};
      } else if (path.endsWith('/unarchive')) {
        unarchived.add(path.split('/')[path.split('/').length - 2]);
        data = {'unarchived': true, 'status': 'PAUSED'};
      } else if (path.endsWith('/categories')) {
        data = {
          'categories': [
            {'_id': 'cat-fit', 'name': 'Fitness'},
          ],
        };
      } else {
        data = <String, dynamic>{};
      }
      return http.Response(jsonEncode({'status': 'success', 'data': data}), 200);
    });
  });
  tearDown(() => ApiClient.httpClient = http.Client());

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CreatorChallengesScreen()));
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(
      find.descendant(of: find.byKey(const Key('my-challenges-search')), matching: find.byType(TextField)),
      text,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  testWidgets('search, sort and category go to the server together', (tester) async {
    await open(tester);
    expect(find.byKey(const Key('my-challenge-c1')), findsOneWidget);

    await search(tester, 'HOLD plank');
    expect(listQueries.last['search'], 'HOLD plank');
    expect(find.byKey(const Key('my-challenge-c1')), findsOneWidget);
    expect(find.byKey(const Key('my-challenge-c2')), findsNothing);

    await tester.tap(find.byKey(const Key('my-challenges-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lb-option-most_players')));
    await tester.pumpAndSettle();
    expect(listQueries.last, containsPair('sort', 'most_players'));
    expect(listQueries.last, containsPair('search', 'HOLD plank'));
    expect(find.text('Most players'), findsWidgets);

    await tester.tap(find.byKey(const Key('my-challenges-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lb-option-cat-fit')));
    await tester.pumpAndSettle();
    expect(listQueries.last, containsPair('category', 'cat-fit'));
    expect(listQueries.last, containsPair('sort', 'most_players'));
    expect(listQueries.last, containsPair('search', 'HOLD plank'));
  });

  testWidgets('a status chip filters on the server and keeps the search', (tester) async {
    await open(tester);
    await search(tester, 'face');
    await tester.tap(find.byKey(const Key('my-challenges-status-ARCHIVED')));
    await tester.pumpAndSettle();
    expect(listQueries.last, containsPair('status', 'ARCHIVED'));
    expect(listQueries.last, containsPair('search', 'face'));
    expect(find.byKey(const Key('my-challenge-c2')), findsOneWidget);
  });

  testWidgets('no match names the search, and Clear filters brings everything back', (tester) async {
    await open(tester);
    await search(tester, 'zumba');
    expect(find.text('No challenges match "zumba"'), findsOneWidget);

    await tester.tap(find.byKey(const Key('my-challenges-clear')));
    await tester.pumpAndSettle();
    expect(listQueries.last.containsKey('search'), isFalse);
    expect(find.byKey(const Key('my-challenge-c1')), findsOneWidget);
    expect(find.byKey(const Key('my-challenge-c2')), findsOneWidget);
  });

  testWidgets('an archived challenge offers Unarchive; a live one does not', (tester) async {
    await open(tester);

    Future<void> openMenu(String id) async {
      await tester.tap(find.descendant(
        of: find.byKey(Key('my-challenge-$id')),
        matching: find.byIcon(Icons.more_vert_rounded),
      ));
      await tester.pumpAndSettle();
    }

    await openMenu('c1');
    expect(find.byKey(const Key('my-challenge-unarchive')), findsNothing);
    expect(find.text('Archive'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await openMenu('c2');
    expect(find.text('Archive'), findsNothing);
    await tester.tap(find.byKey(const Key('my-challenge-unarchive')));
    await tester.pumpAndSettle();
    expect(unarchived, ['c2']);
    expect(find.textContaining('resume it to go live'), findsOneWidget);
  });
}
