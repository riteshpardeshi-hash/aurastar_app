import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/app_config_service.dart';
import 'package:aura_app/core/utils/deep_link_validation.dart';
import 'package:aura_app/features/dashboard/widgets/christmas_home.dart';
import 'package:aura_app/features/leaderboard/leaderboard_screen.dart';
import 'package:aura_app/features/season/season_service.dart';
import 'package:aura_app/features/squads/squad_link.dart';
import 'package:aura_app/features/squads/squad_screen.dart';
import 'package:aura_app/features/squads/squad_sheets.dart';
import 'package:aura_app/features/squads/squads_service.dart';
import 'package:aura_app/features/squads/squads_tab.dart';

import '../ai_ads/ai_ads_fake_backend.dart';

// Squads (Christmas edition, ADR 049): a private room of 2–8 friends with its own board,
// matches and prizes. Contract: design/christmas/api-contract.md §7.

Map<String, dynamic> _member(String id, String name, {String? frame}) =>
    {'userId': id, 'displayName': name, 'profileName': name.toLowerCase(), 'avatar': '', 'frame': frame, 'joinedAt': '2026-12-18T10:00:00.000Z'};

Map<String, dynamic> _squad({bool owner = true, int members = 4}) => {
  'id': 'sq1',
  'name': 'Hostel 4B Elves',
  'code': 'ELF-7K2Q',
  'ownerId': owner ? 'creator-1' : 'u2',
  'isOwner': owner,
  'members': [
    _member('creator-1', 'Yashu', frame: 'wreath'),
    _member('u2', 'Riya', frame: 'gold'),
    _member('u3', 'Kabir'),
    _member('u4', 'Meera'),
  ].take(members).toList(),
  'maxMembers': 8,
  'season': {
    'key': 'christmas-2026', // gitleaks:allow (the season's name, not a secret)
    'name': 'Christmas season',
    'startsAt': '2026-12-18T00:00:00.000Z',
    'endsAt': DateTime.now().add(const Duration(days: 6, hours: 3)).toUtc().toIso8601String(),
    'prizes': [
      {'rank': 1, 'aura': 500, 'frame': 'gold'},
      {'rank': 2, 'aura': 250, 'frame': null},
      {'rank': 3, 'aura': 100, 'frame': null},
    ],
    'minActiveMembers': 3,
  },
  'inviteUrl': 'https://aura-app-efae1.web.app/s/ELF-7K2Q',
};

Map<String, dynamic> _row(int rank, String id, String name, int score, {String? frame}) =>
    {'rank': rank, 'userId': id, 'displayName': name, 'profileName': name.toLowerCase(), 'avatar': '', 'frame': frame, 'score': score};

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 3200);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
}

void main() {
  late FakeAiAdsBackend backend;

  setUp(() {
    backend = FakeAiAdsBackend();
    SeasonService.instance.debugReset();
  });

  tearDown(FakeAiAdsBackend.reset);

  group('codes, links and helpers', () {
    test('codes: normalised from what people type; the format has no 0/O/1/I', () {
      expect(SquadLimits.normaliseCode('elf7k2q'), 'ELF-7K2Q');
      expect(SquadLimits.normaliseCode(' elf-7k2q '), 'ELF-7K2Q');
      expect(SquadLimits.codePattern.hasMatch('ELF-7K2Q'), isTrue);
      expect(SquadLimits.codePattern.hasMatch('EL0-7K2Q'), isFalse);
      expect(SquadLimits.codePattern.hasMatch('ELF-7K2'), isFalse);
      expect(SquadLimits.nameError(' a '), isNotNull);
      expect(SquadLimits.nameError('x' * 31), isNotNull);
      expect(SquadLimits.nameError('Hostel 4B Elves'), isNull);
    });

    test('/s/CODE is a squad link the app opens', () {
      final uri = Uri.parse('https://aura-app-efae1.web.app/s/elf-7k2q');
      expect(deepLinkValidationError(uri), isNull);
      expect(SquadLink.isSquadLink(uri), isTrue);
      expect(SquadLink.codeFrom(uri), 'ELF-7K2Q');
      expect(SquadLink.codeFrom(Uri.parse('https://aura-app-efae1.web.app/s/nope')), isNull);
      expect(deepLinkValidationError(Uri.parse('https://aura-app-efae1.web.app/s/')), isNotNull);
      expect(SquadLink.isSquadLink(Uri.parse('https://aura-app-efae1.web.app/ref/ABC')), isFalse);
    });

    test('an invite opened signed out waits for sign-in, once', () async {
      SharedPreferences.setMockInitialValues({});
      await SquadLink.remember('ELF-7K2Q');
      expect(await SquadLink.takePending(), 'ELF-7K2Q');
      expect(await SquadLink.takePending(), isNull);
    });

    test('countdowns and season time left', () {
      final now = DateTime(2026, 12, 20, 10);
      expect(squadCountdown(now.add(const Duration(minutes: 8, seconds: 42)), now: now), '08:42');
      expect(squadCountdown(now.add(const Duration(hours: 2, minutes: 14)), now: now), '2h 14m');
      expect(squadCountdown(now.subtract(const Duration(seconds: 1)), now: now), 'ended');
      expect(squadSeasonLeft(now.add(const Duration(days: 6, hours: 2)), now: now), '6 days left');
      expect(squadSeasonLeft(now.add(const Duration(hours: 5)), now: now), 'ends today');
    });

    test('squad board search: any case, words in any order, name or handle', () {
      final rows = [
        const SquadRow(rank: 1, userId: 'a', displayName: 'Riya Sharma', profileName: 'riya_s'),
        const SquadRow(rank: 2, userId: 'b', displayName: 'Kabir', profileName: 'kab'),
      ];
      expect(searchSquadRows(rows, 'SHARMA riya').map((r) => r.userId), ['a']);
      expect(searchSquadRows(rows, 'kab').map((r) => r.userId), ['b']);
      expect(searchSquadRows(rows, '  '), rows);
      expect(searchSquadRows(rows, 'zzz'), isEmpty);
    });
  });

  group('join and create sheets', () {
    Future<void> openJoin(WidgetTester tester, {String? code}) async {
      _tall(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(builder: (c) => TextButton(onPressed: () => showJoinSquadSheet(c, code: code), child: const Text('open'))),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await _settle(tester);
    }

    testWidgets('a code that doesn\'t look right is caught before asking the server', (tester) async {
      await openJoin(tester);
      await tester.enterText(find.byKey(const Key('squad-code-field')), 'abc');
      await tester.tap(find.byKey(const Key('squad-join')));
      await tester.pump();
      expect(find.text('That code looks off. It goes like ELF-7K2Q.'), findsOneWidget);
      expect(backend.calls('POST', '/squads/join'), isEmpty);
    });

    testWidgets('404: no squad with that code', (tester) async {
      backend.fail('POST /squads/join', 404, 'Squad not found');
      await openJoin(tester);
      await tester.enterText(find.byKey(const Key('squad-code-field')), 'elf7k2q');
      await tester.tap(find.byKey(const Key('squad-join')));
      await _settle(tester);
      expect(backend.calls('POST', '/squads/join').single.body, {'code': 'ELF-7K2Q'});
      expect(find.text('No squad with that code. Check it and try again.'), findsOneWidget);
    });

    testWidgets('409: the server\'s plain reason (full, already in, 3 squads) shows as-is', (tester) async {
      backend.fail('POST /squads/join', 409, 'This squad is full (8/8).');
      await openJoin(tester);
      await tester.enterText(find.byKey(const Key('squad-code-field')), 'ELF-7K2Q');
      await tester.tap(find.byKey(const Key('squad-join')));
      await _settle(tester);
      expect(find.text('This squad is full (8/8).'), findsOneWidget);
    });

    testWidgets('from an invite link: code filled in, preview shown, joins', (tester) async {
      backend.on('GET /squads/by-code/ELF-7K2Q', {'name': 'Hostel 4B Elves', 'code': 'ELF-7K2Q', 'members': 6, 'maxMembers': 8, 'ownerName': 'Riya'});
      backend.on('POST /squads/join', _squad(owner: false));
      await openJoin(tester, code: 'elf7k2q');
      expect(find.text('ELF-7K2Q'), findsWidgets);
      expect(find.text('Riya invited you to Hostel 4B Elves · 6 of 8 in it'), findsOneWidget);
      await tester.tap(find.byKey(const Key('squad-join')));
      await _settle(tester);
      expect(find.byKey(const Key('squad-joined')), findsOneWidget);
      expect(find.byKey(const Key('squad-code-field')), findsNothing, reason: 'the sheet closes');
    });

    // 18 Dec e2e: joining from an invite link left the player where they were.
    testWidgets('from an invite link: after joining, the squad opens', (tester) async {
      _tall(tester);
      backend.on('GET /squads/by-code/ELF-7K2Q', {'name': 'Hostel 4B Elves', 'code': 'ELF-7K2Q', 'members': 6, 'maxMembers': 8, 'ownerName': 'Riya'});
      backend.on('POST /squads/join', _squad(owner: false));
      backend.on('GET /squads/sq1', _squad(owner: false));
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => joinSquadFromInvite(c, 'ELF-7K2Q'), child: const Text('open')))),
      ));
      await tester.tap(find.text('open'));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('squad-join')));
      await _settle(tester);
      expect(find.byType(SquadScreen), findsOneWidget);
    });

    testWidgets('create: a name, then the code to share; 409 at three squads', (tester) async {
      _tall(tester);
      backend.on('POST /squads', _squad(), status: 201);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => showCreateSquadSheet(c), child: const Text('open')))),
        ),
      );
      await tester.tap(find.text('open'));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('squad-create')));
      await tester.pump();
      expect(find.text('Give it at least 2 characters.'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('squad-name-field')), '  Hostel 4B Elves ');
      await tester.tap(find.byKey(const Key('squad-create')));
      await _settle(tester);
      expect(backend.calls('POST', '/squads').single.body, {'name': 'Hostel 4B Elves'});
      expect(find.byKey(const Key('squad-created')), findsOneWidget);
      expect(find.byKey(const Key('squad-code')), findsOneWidget);
      expect(find.text('ELF-7K2Q'), findsOneWidget);
    });

    testWidgets('create at the limit says so plainly', (tester) async {
      _tall(tester);
      backend.fail('POST /squads', 409, 'Limit reached');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => showCreateSquadSheet(c), child: const Text('open')))),
        ),
      );
      await tester.tap(find.text('open'));
      await _settle(tester);
      await tester.enterText(find.byKey(const Key('squad-name-field')), 'Fourth one');
      await tester.tap(find.byKey(const Key('squad-create')));
      await _settle(tester);
      expect(find.text('Limit reached'), findsOneWidget);
    });
  });

  group('squad page', () {
    void routes({bool owner = true, Map<String, dynamic>? match}) {
      backend.on('GET /squads/sq1', _squad(owner: owner));
      backend.routes['GET /squads/sq1/board'] = (req) {
        final w = req.query['window'];
        final rows = w == 'today'
            ? [_row(1, 'u3', 'Kabir', 12)]
            : [_row(1, 'u2', 'Riya', 346, frame: 'gold'), _row(2, 'creator-1', 'Yashu', 300, frame: 'wreath'), _row(3, 'u3', 'Kabir', 120), _row(4, 'u4', 'Meera', 40)];
        final me = w == 'today' ? null : _row(2, 'creator-1', 'Yashu', 300, frame: 'wreath');
        return FakeAiAdsBackend.ok({'rows': rows, 'me': me, 'season': _squad()['season'], 'window': w});
      };
      backend.on('GET /squads/sq1/matches/active', match);
      backend.on('GET /squads/sq1/feed', {
        'events': [
          {'type': 'new_best', 'userName': 'Riya', 'text': 'Riya scored 91 in Snowball Smash', 'at': '2026-12-18T10:00:00.000Z'},
          {'type': 'joined', 'userName': 'Kabir', 'text': 'Kabir joined the squad', 'at': '2026-12-18T09:00:00.000Z'},
        ],
      });
    }

    Future<void> open(WidgetTester tester) async {
      // Tall enough that the whole page (down to the members) is built.
      tester.view.physicalSize = const Size(1080, 8000);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: SquadScreen(squadId: 'sq1')));
      await _settle(tester);
    }

    testWidgets('season, prizes, board with frames and your gap, feed and members', (tester) async {
      routes();
      await open(tester);
      expect(find.byKey(const Key('squad-name')), findsOneWidget);
      expect(find.textContaining('6 days left'), findsOneWidget);
      expect(find.text('#1  500 Aura + Gold frame'), findsOneWidget);
      expect(find.text('Riya'), findsWidgets);
      expect(find.text('Yashu · You'), findsOneWidget);
      expect(find.byKey(const Key('avatar-frame-gold')), findsWidgets);
      expect(find.text("You're #2, 46 Aura behind Riya"), findsOneWidget);
      expect(find.text('Riya scored 91 in Snowball Smash'), findsOneWidget);
      expect(find.byKey(const Key('squad-match-none')), findsOneWidget);
      expect(find.byKey(const Key('squad-kick-u2')), findsOneWidget, reason: 'the owner can remove others');
      expect(find.byKey(const Key('squad-kick-creator-1')), findsNothing, reason: 'not themselves');
      expect(backend.calls('GET', '/squads/sq1/board').single.query.containsKey('sort'), isFalse, reason: 'no sort, like every Aura Farmers board');
    });

    testWidgets('search narrows the board, names an empty result, and clears', (tester) async {
      routes();
      await open(tester);
      await tester.enterText(find.byKey(const Key('squad-board-search')), 'KAB');
      await tester.pump();
      expect(find.byKey(const Key('squad-row-u3')), findsOneWidget);
      expect(find.byKey(const Key('squad-row-u2')), findsNothing);
      await tester.enterText(find.byKey(const Key('squad-board-search')), 'nobody here');
      await tester.pump();
      expect(find.text('No one in the squad matches "nobody here"'), findsOneWidget);
      await tester.tap(find.byKey(const Key('squad-board-search-clear')));
      await tester.pump();
      expect(find.byKey(const Key('squad-row-u4')), findsOneWidget);
    });

    testWidgets('week and today windows load their own board; search stays applied', (tester) async {
      routes();
      await open(tester);
      await tester.enterText(find.byKey(const Key('squad-board-search')), 'riya');
      await tester.pump();
      await tester.tap(find.byKey(const Key('squad-window-today')));
      await _settle(tester);
      expect(backend.calls('GET', '/squads/sq1/board').last.query['window'], 'today');
      expect(find.text('No one in the squad matches "riya"'), findsOneWidget, reason: 'search combines with the window');
    });

    testWidgets('a live match: countdown, who played, and Play your run', (tester) async {
      routes(
        match: {
          'id': 'm1',
          'gameId': 'gift-catch',
          'startedBy': {'userId': 'u2', 'displayName': 'Riya'},
          'startsAt': DateTime.now().toUtc().toIso8601String(),
          'endsAt': DateTime.now().add(const Duration(minutes: 8, seconds: 42)).toUtc().toIso8601String(),
          'status': 'live',
          'runs': [],
          'played': 4,
          'members': 6,
          'myRun': null,
          'winner': null,
        },
      );
      await open(tester);
      expect(find.text('Squad match: Gift Catch'), findsOneWidget);
      expect(find.textContaining('4 of 6 played · ends in 08:'), findsOneWidget);
      expect(find.byKey(const Key('squad-match-play')), findsOneWidget);
    });

    testWidgets('starting a match: pick a game, 409 when one is already live', (tester) async {
      routes();
      backend.fail('POST /squads/sq1/matches', 409, 'Live match');
      await open(tester);
      await tester.tap(find.byKey(const Key('squad-match-start')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('squad-match-game-glow-hunt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('squad-match-game-glow-hunt')));
      await _settle(tester);
      expect(backend.calls('POST', '/squads/sq1/matches').single.body, {'gameId': 'glow-hunt', 'durationMinutes': 120});
      expect(find.text('A match is already live. Play your run there first.'), findsOneWidget);
    });

    testWidgets('a started match (201) shows live; the 4th of the day (429) says so plainly', (tester) async {
      routes();
      backend.on('POST /squads/sq1/matches', {
        'id': 'm2',
        'gameId': 'glow-hunt',
        'startedBy': {'userId': 'creator-1', 'displayName': 'Yashu'},
        'startsAt': DateTime.now().toUtc().toIso8601String(),
        'endsAt': DateTime.now().add(const Duration(hours: 2)).toUtc().toIso8601String(),
        'status': 'live',
        'runs': [],
        'played': 0,
        'members': 4,
        'myRun': null,
        'winner': null,
      }, status: 201);
      await open(tester);
      await tester.tap(find.byKey(const Key('squad-match-start')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('squad-match-game-glow-hunt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('squad-match-game-glow-hunt')));
      await _settle(tester);
      expect(find.byKey(const Key('squad-match-live')), findsOneWidget);
      expect(find.textContaining('0 of 4 played'), findsOneWidget);

      backend.fail('POST /squads/sq1/matches', 429, 'Too many matches today');
      final r = await tester.runAsync(() => SquadsService.instance.startMatch('sq1', 'darts'));
      expect(r!.error, 'Your squad has started 3 matches today. Start the next one tomorrow.');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a closed match names its winner (the backend\'s winner shape)', (tester) async {
      routes(
        match: {
          'id': 'm0',
          'gameId': 'gift-catch',
          'startedBy': {'userId': 'u2', 'displayName': 'Riya'},
          'status': 'closed',
          'runs': [],
          'played': 3,
          'members': 4,
          'myRun': {'score': 60},
          'winner': {'userId': 'u2', 'displayName': 'Riya', 'score': 88, 'aura': 50},
        },
      );
      await open(tester);
      expect(find.text('Last match: Riya took the W.'), findsOneWidget);
    });

    testWidgets('the owner removes a member after confirming', (tester) async {
      routes();
      backend.on('DELETE /squads/sq1/members/u3', {'removed': true});
      await open(tester);
      await tester.tap(find.byKey(const Key('squad-kick-u3')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('squad-kick-confirm')));
      await _settle(tester);
      expect(backend.calls('DELETE', '/squads/sq1/members/u3'), hasLength(1));
      expect(find.text('Kabir was removed.'), findsOneWidget);
    });

    testWidgets('a member can leave; no remove buttons for them', (tester) async {
      routes(owner: false);
      backend.on('POST /squads/sq1/leave', {'left': true});
      await open(tester);
      expect(find.byKey(const Key('squad-kick-u3')), findsNothing);
      await tester.tap(find.byKey(const Key('squad-leave')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('squad-leave-confirm')));
      await _settle(tester);
      expect(backend.calls('POST', '/squads/sq1/leave'), hasLength(1));
    });

    testWidgets('not a member (404): a plain message, not a crash', (tester) async {
      backend.fail('GET /squads/sq1', 404, 'Not found');
      await open(tester);
      expect(find.text("This squad isn't there anymore, or you're not in it."), findsOneWidget);
    });
  });

  group('Aura Farmers: Squads tab', () {
    void routes() {
      AppConfigService.instance.creatorLeaderboard.value = true;
      backend.on('GET /profile', {
        'user': {'_id': 'creator-1', 'displayName': 'Yashu'},
      });
      backend.on('GET /leaderboard', {'responses': [], 'totalCount': 0});
      backend.on('GET /leaderboard/challenges', {'responses': [], 'totalCount': 0});
      backend.on('GET /leaderboard/creators', {'responses': [], 'totalCount': 0});
      backend.on('GET /arcade/leaderboard', {'responses': [], 'totalCount': 0});
      backend.on('GET /squads', {
        'squads': [
          {'id': 'sq1', 'name': 'Hostel 4B Elves', 'code': 'ELF-7K2Q', 'members': 6, 'myRank': 2, 'season': _squad()['season']},
        ],
      });
      backend.routes['GET /squads/leaderboard'] = (req) {
        final all = [
          {'rank': 1, 'squadId': 'x1', 'name': 'Night Owls', 'members': 8, 'score': 5400},
          {'rank': 2, 'squadId': 'sq1', 'name': 'Hostel 4B Elves', 'members': 6, 'score': 4100},
          {'rank': 3, 'squadId': 'x3', 'name': 'Dance Floor', 'members': 4, 'score': 900},
        ];
        final q = (req.query['search'] ?? '').toLowerCase();
        final rows = all.where((r) => (r['name'] as String).toLowerCase().contains(q)).toList();
        return FakeAiAdsBackend.ok({'responses': rows, 'totalCount': rows.length, 'me': all[1]});
      };
    }

    testWidgets('tabs read Region | Challenges | Games | Squads | Creators', (tester) async {
      routes();
      _tall(tester);
      await tester.pumpWidget(const MaterialApp(home: LeaderboardScreen(initialTab: LeaderboardScreen.squadsTab)));
      await _settle(tester);
      final x = {for (final t in ['Region', 'Challenges', 'Games', 'Squads', 'Creators']) t: tester.getTopLeft(find.text(t)).dx};
      expect(x['Region']! < x['Challenges']! && x['Challenges']! < x['Games']! && x['Games']! < x['Squads']! && x['Squads']! < x['Creators']!, isTrue);
      expect(LeaderboardScreen.creatorsTab, 4);
      expect(find.byType(SquadsTab), findsOneWidget, reason: 'squadsTab opens on Squads');
      expect(find.byKey(const Key('squads-mine-sq1')), findsOneWidget);
      expect(find.text('#2'), findsOneWidget);
      expect(find.text('Night Owls'), findsOneWidget);
      expect(find.text('Hostel 4B Elves · yours'), findsOneWidget);
    });

    testWidgets('the squad board searches on the server (no sort) and names an empty result', (tester) async {
      routes();
      _tall(tester);
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SquadsTab())));
      await _settle(tester);
      await tester.enterText(find.descendant(of: find.byKey(const Key('squads-board-search')), matching: find.byType(TextField)), 'owls');
      await tester.pump(const Duration(milliseconds: 400));
      await _settle(tester);
      final call = backend.calls('GET', '/squads/leaderboard').last;
      expect(call.query['search'], 'owls');
      expect(call.query.containsKey('sort'), isFalse);
      expect(find.text('Night Owls'), findsOneWidget);
      expect(find.text('Dance Floor'), findsNothing);

      await tester.enterText(find.descendant(of: find.byKey(const Key('squads-board-search')), matching: find.byType(TextField)), 'zebra');
      await tester.pump(const Duration(milliseconds: 400));
      await _settle(tester);
      expect(find.text('No squads match "zebra"'), findsOneWidget);
    });

    testWidgets('no squads yet: a nudge to start or join', (tester) async {
      routes();
      backend.on('GET /squads', {'squads': []});
      _tall(tester);
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SquadsTab())));
      await _settle(tester);
      expect(find.byKey(const Key('squads-mine-empty')), findsOneWidget);
      expect(find.byKey(const Key('squads-new')), findsOneWidget);
    });
  });

  group('Home', () {
    testWidgets('"Your squad": rank and the gap to #1 with its prize', (tester) async {
      backend.on('GET /squads', {
        'squads': [
          {'id': 'sq1', 'name': 'Hostel 4B Elves', 'code': 'ELF-7K2Q', 'members': 6, 'myRank': 2, 'season': _squad()['season']},
        ],
      });
      backend.on('GET /squads/sq1/board', {
        'rows': [_row(1, 'u2', 'Riya', 346), _row(2, 'creator-1', 'Yashu', 300)],
        'me': _row(2, 'creator-1', 'Yashu', 300),
        'season': _squad()['season'],
      });
      _tall(tester);
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: HomeSquadCard()))));
      await _settle(tester);
      expect(find.text("You're #2, 46 Aura behind Riya"), findsOneWidget);
      expect(find.text('#1 → 500 Aura + Gold frame'), findsOneWidget);
    });

    testWidgets('no squad: New squad and Join', (tester) async {
      backend.on('GET /squads', {'squads': []});
      _tall(tester);
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: HomeSquadCard()))));
      await _settle(tester);
      expect(find.byKey(const Key('home-squad-empty')), findsOneWidget);
      expect(find.byKey(const Key('home-squad-join')), findsOneWidget);
    });

    test('the Christmas challenges row finds the "Christmas" category by name', () {
      expect(christmasCategoryId([{'_id': 'a', 'name': 'Dance'}, {'_id': 'b', 'name': ' christmas '}]), 'b');
      expect(christmasCategoryId([{'_id': 'a', 'name': 'Dance'}]), isNull);
    });
  });
}
