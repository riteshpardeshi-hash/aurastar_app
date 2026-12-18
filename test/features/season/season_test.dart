import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/android_update.dart';
import 'package:aura_app/features/account/screens/settings_screen.dart';
import 'package:aura_app/features/arcade/screens/arcade_screen.dart';
import 'package:aura_app/features/arcade/widgets/game_card.dart';
import 'package:aura_app/features/season/advent.dart';
import 'package:aura_app/features/season/festive_overlay.dart';
import 'package:aura_app/features/season/festive_ui.dart';
import 'package:aura_app/features/season/flex_card.dart';
import 'package:aura_app/features/season/frames_picker.dart';
import 'package:aura_app/features/season/frames_service.dart';
import 'package:aura_app/features/season/rating_ask.dart';
import 'package:aura_app/features/season/season_config.dart';
import 'package:aura_app/features/season/season_service.dart';
import 'package:aura_app/shared/widgets/framed_avatar.dart';

import '../ai_ads/ai_ads_fake_backend.dart';

// Christmas edition (18 Dec 2026, ADR 049): the season config, the festive layer, frames,
// the 12 Days, the rating ask, the flex card and Android's in-app update.

const _seasonJson = {
  'active': true,
  'key': 'christmas-2026', // gitleaks:allow (the season's name, not a secret)
  'startsAt': '2026-12-21T18:30:00.000Z',
  'endsAt': '2027-01-02T18:29:59.999Z',
  'festive': {'snow': true, 'sleigh': true, 'elf': true, 'hat': true},
  'games': ['gift-catch', 'snowball-smash', 'light-the-tree', 'sleigh-dash'],
  'advent': {'startsOn': '2026-12-22', 'days': 12},
  'ratingAsk': {'minAura': 70, 'minAccountAgeDays': 2},
  'squads': {'enabled': true},
};

final _on = SeasonConfig.fromJson(_seasonJson);

Widget _app(Widget child, {bool reduceMotion = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(size: const Size(400, 800), disableAnimations: reduceMotion),
    child: Scaffold(body: child),
  ),
);

void main() {
  late FakeAiAdsBackend backend;

  setUp(() {
    backend = FakeAiAdsBackend();
    SeasonService.instance.debugReset();
    FramesService.instance.myFrame.value = null;
  });

  tearDown(() {
    SeasonService.instance.debugReset();
    FakeAiAdsBackend.reset();
  });

  group('season config', () {
    test('reads the contract shape, and anything missing reads as off', () {
      expect(_on.active, isTrue);
      expect(_on.snow && _on.sleigh && _on.elf && _on.hat, isTrue);
      expect(_on.listedGames, containsAll(['gift-catch', 'sleigh-dash']));
      expect(_on.ratingMinAura, 70);
      expect(_on.adventStartsOn, '2026-12-22');
      final off = SeasonConfig.fromJson(const {'garbage': 1});
      expect(off.active, isFalse);
      expect(off.listedGames, isEmpty);
      expect(off.squadsEnabled, isTrue, reason: 'Squads are year-round');
      expect(SeasonConfig.fromJson({..._seasonJson, 'active': false}).listedGames, isEmpty);
    });

    test('festive flags: off with the season off, the switch off or reduced motion', () {
      expect(festiveFlags(season: _on, switchOn: true, reduceMotion: false), const FestiveFlags(snow: true, sleigh: true, elf: true, hat: true));
      expect(festiveFlags(season: SeasonConfig.off, switchOn: true, reduceMotion: false), FestiveFlags.none);
      expect(festiveFlags(season: _on, switchOn: false, reduceMotion: false), FestiveFlags.none);
      expect(festiveFlags(season: _on, switchOn: true, reduceMotion: true), FestiveFlags.none);
      final noSleigh = SeasonConfig.fromJson({
        ..._seasonJson,
        'festive': {'snow': true, 'sleigh': false, 'elf': true, 'hat': true},
      });
      expect(festiveFlags(season: noSleigh, switchOn: true, reduceMotion: false).sleigh, isFalse);
    });

    test('GET /season (public) lists the Christmas games; off hides them again', () async {
      backend.on('GET /season', _seasonJson);
      await SeasonService.instance.load(force: true);
      expect(SeasonService.instance.config.value.active, isTrue);
      expect(backend.calls('GET', '/season'), hasLength(1));
      expect(arcadeGamesFor(category: kChristmasCategory).map((g) => g.id), ['gift-catch', 'snowball-smash', 'light-the-tree', 'sleigh-dash']);
      expect(arcadeListedGames, hasLength(44));

      // Within a minute it isn't fetched again.
      await SeasonService.instance.load();
      expect(backend.calls('GET', '/season'), hasLength(1));

      backend.on('GET /season', {..._seasonJson, 'active': false});
      await SeasonService.instance.load(force: true);
      expect(arcadeGamesFor(category: kChristmasCategory), isEmpty);
      expect(arcadeGamesFor(), hasLength(40));
    });

    test('a failed load keeps the season shown, and the last config is kept on the phone', () async {
      backend.on('GET /season', _seasonJson);
      await SeasonService.instance.load(force: true);
      backend.fail('GET /season', 500, 'boom');
      await SeasonService.instance.load(force: true);
      expect(SeasonService.instance.config.value.active, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('season.config.v1'), contains('christmas-2026'));
    });
  });

  group('festive overlay', () {
    testWidgets('snow and sleigh draw over the page, which still takes every tap', (tester) async {
      SeasonService.instance.debugSet(_on);
      var taps = 0;
      await tester.pumpWidget(
        _app(
          FestiveOverlay(
            homeVisible: true,
            child: Center(child: ElevatedButton(key: const Key('under'), onPressed: () => taps++, child: const Text('Tap'))),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('festive-snow')), findsOneWidget);
      await tester.tap(find.byKey(const Key('under')));
      expect(taps, 1, reason: 'snow never takes a tap');

      // The sleigh crosses a few seconds after Home shows.
      await tester.pump(const Duration(seconds: 5));
      expect(find.byKey(const Key('festive-sleigh')), findsOneWidget);
      await tester.tap(find.byKey(const Key('under')));
      expect(taps, 2, reason: 'nor does the sleigh');
      await tester.pump(const Duration(seconds: 8));
      expect(find.byKey(const Key('festive-sleigh')), findsNothing, reason: 'it flies off');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('no sleigh off Home', (tester) async {
      SeasonService.instance.debugSet(_on);
      await tester.pumpWidget(_app(const FestiveOverlay(homeVisible: false, child: SizedBox.expand())));
      await tester.pump(const Duration(seconds: 6));
      expect(find.byKey(const Key('festive-sleigh')), findsNothing);
      expect(find.byKey(const Key('festive-snow')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('nothing festive with reduced motion, the switch off, or no season', (tester) async {
      SeasonService.instance.debugSet(_on);
      await tester.pumpWidget(_app(const FestiveOverlay(homeVisible: true, child: SizedBox.expand()), reduceMotion: true));
      expect(find.byKey(const Key('festive-snow')), findsNothing);

      SeasonService.instance.debugSet(_on, festive: false);
      await tester.pumpWidget(_app(const FestiveOverlay(homeVisible: true, child: SizedBox.expand())));
      expect(find.byKey(const Key('festive-snow')), findsNothing);

      SeasonService.instance.debugSet(SeasonConfig.off);
      await tester.pumpWidget(_app(const FestiveOverlay(homeVisible: true, child: SizedBox.expand())));
      expect(find.byKey(const Key('festive-snow')), findsNothing);
    });

    testWidgets('the elf peeks out; catching it pays +5 Aura through the server', (tester) async {
      SeasonService.instance.debugSet(_on);
      backend.on('POST /season/elf', {'aura': 5, 'foundToday': 2, 'max': 3, 'auraBalance': 1245});
      await tester.pumpWidget(
        _app(const FestiveOverlay(homeVisible: false, elfMinGap: Duration(seconds: 1), elfMaxGap: Duration(seconds: 1), child: SizedBox.expand())),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const Key('festive-elf')), findsOneWidget);
      await tester.tap(find.byKey(const Key('festive-elf')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(backend.calls('POST', '/season/elf'), hasLength(1));
      expect(find.text('+5 Aura, elf caught 🧝 (2/3 today)'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    test('the elf on a rewards hold: caught, but plain words and no Aura', () async {
      backend.on('POST /season/elf', {'aura': 0, 'foundToday': 1, 'max': 3, 'auraBalance': 10, 'held': true});
      final r = await SeasonService.instance.catchElf();
      expect(r.caught, isTrue);
      expect(r.text, 'Elf caught 🧝 Aura from extras is on hold for your account.');
    });

    test('the elf: 429 means all three found today', () async {
      backend.fail('POST /season/elf', 429, 'Too many');
      final r = await SeasonService.instance.catchElf();
      expect(r.caught, isFalse);
      expect(r.maxedOut, isTrue);
      expect(r.text, contains('all 3 elves'));
    });

    testWidgets('Settings: the "Festive effects" switch turns the layer off and is remembered', (tester) async {
      SeasonService.instance.debugSet(_on);
      await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
      expect(find.text('Festive effects'), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings-festive-effects')));
      await tester.pump();
      expect(SeasonService.instance.festiveEffects.value, isFalse);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('season.festiveEffects'), isFalse);
    });
  });

  group('frames', () {
    testWidgets('a framed avatar keeps the avatar\'s size; no frame or an unknown one draws nothing', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FramedAvatar(key: Key('a'), size: 40, frame: 'wreath', child: CircleAvatar(radius: 20)),
                FramedAvatar(key: Key('b'), size: 40, frame: null, child: CircleAvatar(radius: 20)),
                FramedAvatar(key: Key('c'), size: 40, frame: 'tinsel-from-the-future', child: CircleAvatar(radius: 20)),
              ],
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byKey(const Key('a'))), const Size(40, 40));
      expect(find.byKey(const Key('avatar-frame-wreath')), findsOneWidget);
      expect(find.byType(CustomPaint).evaluate().where((e) => e.widget.key.toString().contains('avatar-frame')), hasLength(1));
      for (final k in AvatarFrames.all) {
        await tester.pumpWidget(MaterialApp(home: Center(child: FramedAvatar(size: 60, frame: k, child: const CircleAvatar(radius: 30)))));
        expect(find.byKey(Key('avatar-frame-$k')), findsOneWidget, reason: k);
      }
    });

    Map<String, dynamic> catalogue(String? equipped) => {
      'frames': [
        {'key': 'wreath', 'name': 'Wreath', 'unlock': 'free', 'owned': true, 'equipped': equipped == 'wreath'},
        {'key': 'hat', 'name': 'Santa Hat', 'unlock': 'free', 'owned': true, 'equipped': equipped == 'hat'},
        {'key': 'cane', 'name': 'Candy Cane', 'unlock': 'advent', 'owned': false, 'equipped': false},
        {'key': 'globe', 'name': 'Snow Globe', 'unlock': 'advent', 'owned': true, 'equipped': false},
        {'key': 'lights', 'name': 'Fairy Lights', 'unlock': 'advent', 'owned': false, 'equipped': false},
        {'key': 'gold', 'name': 'Gold', 'unlock': 'squad_winner', 'owned': false, 'equipped': false},
      ],
      'equipped': equipped,
    };

    testWidgets('the picker: owned frames wear on tap, locked ones say how to win them', (tester) async {
      backend.on('GET /cosmetics/frames', catalogue('wreath'));
      backend.routes['POST /cosmetics/frames/globe/equip'] = (_) => FakeAiAdsBackend.ok({'equipped': 'globe'});
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: FramesPicker()))));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(FramesService.instance.myFrame.value, 'wreath');
      expect(find.text('Wearing'), findsOneWidget);
      expect(find.text('🔒 From the 12 Days'), findsNWidgets(2));
      expect(find.text('🔒 Win a squad season'), findsOneWidget);

      await tester.tap(find.byKey(const Key('frame-option-gold')));
      await tester.pump();
      expect(find.byKey(const Key('frame-locked')), findsOneWidget);
      expect(backend.sent.where((r) => r.method == 'POST'), isEmpty, reason: 'a locked frame is never equipped');

      await tester.tap(find.byKey(const Key('frame-option-globe')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(FramesService.instance.myFrame.value, 'globe');
      expect(find.text('Snow Globe frame on. It\'s giving festive ✦'), findsOneWidget);
    });

    testWidgets('tapping the frame you wear takes it off; a 409 says it isn\'t yours', (tester) async {
      backend.on('GET /cosmetics/frames', catalogue('hat'));
      backend.routes['POST /cosmetics/frames/none/equip'] = (_) => FakeAiAdsBackend.ok({'equipped': null});
      backend.fail('POST /cosmetics/frames/wreath/equip', 409, 'Not owned');
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: FramesPicker()))));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.tap(find.byKey(const Key('frame-option-hat')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(FramesService.instance.myFrame.value, isNull);
      expect(find.text('Frame off.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('frame-option-wreath')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(find.text("You don't own that frame yet."), findsOneWidget);
    });

    testWidgets('frames load failing shows a plain retry', (tester) async {
      backend.fail('GET /cosmetics/frames', 500, 'boom');
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: FramesPicker())));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(find.byKey(const Key('frames-retry')), findsOneWidget);
    });
  });

  group('12 Days of Aura', () {
    Map<String, dynamic> calendar({String today = 'today'}) => {
      'startsOn': '2026-12-22',
      'today': 3,
      'days': [
        {'day': 1, 'date': '2026-12-22', 'reward': {'aura': 25, 'frame': null}, 'state': 'opened'},
        {'day': 2, 'date': '2026-12-23', 'reward': {'aura': 25, 'frame': null}, 'state': 'missed'},
        {'day': 3, 'date': '2026-12-24', 'reward': {'aura': 30, 'frame': 'cane'}, 'state': today},
        for (var d = 4; d <= 12; d++) {'day': d, 'date': '', 'reward': null, 'state': 'locked'},
      ],
    };

    Future<void> pumpCard(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: AdventCard()))));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }

    testWidgets('today\'s box opens with a reveal, and a frame can be worn at once', (tester) async {
      backend.on('GET /season/advent', calendar());
      backend.on('POST /season/advent/3/open', {'day': 3, 'aura': 30, 'frame': 'cane', 'auraBalance': 1300});
      backend.on('POST /cosmetics/frames/cane/equip', {'equipped': 'cane'});
      await pumpCard(tester);
      expect(find.text('Open day 3'), findsOneWidget);
      expect(find.text('1/12'), findsOneWidget);

      await tester.tap(find.byKey(const Key('advent-open-today')));
      await tester.pumpAndSettle();
      expect(find.text('Missed'), findsOneWidget);
      expect(find.text('🔒'), findsNWidgets(9));
      // A locked box does nothing.
      await tester.tap(find.byKey(const Key('advent-day-5')));
      await tester.pump();
      expect(backend.sent.where((r) => r.method == 'POST'), isEmpty);

      await tester.tap(find.byKey(const Key('advent-day-3')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('advent-reveal')), findsOneWidget);
      expect(find.text('Day 3: +30 Aura 🎉'), findsOneWidget);
      expect(find.byKey(const Key('avatar-frame-cane')), findsOneWidget);

      await tester.tap(find.byKey(const Key('advent-wear')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(FramesService.instance.myFrame.value, 'cane');
      expect(find.byKey(const Key('advent-reveal')), findsNothing);
      expect(find.text('2/12'), findsOneWidget, reason: 'the card shows the day opened');
      expect(find.text('Open day 3'), findsNothing);
    });

    testWidgets('opened already (409) says so plainly', (tester) async {
      backend.on('GET /season/advent', calendar());
      backend.fail('POST /season/advent/3/open', 409, 'Already opened');
      await pumpCard(tester);
      await tester.tap(find.byKey(const Key('advent-open-today')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('advent-day-3')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('advent-error')), findsOneWidget);
      expect(find.textContaining('already opened day 3'), findsOneWidget);
    });

    testWidgets('a rewards hold: the day opens with plain words and no celebration', (tester) async {
      backend.on('GET /season/advent', calendar());
      backend.on('POST /season/advent/3/open', {'day': 3, 'aura': 0, 'frame': null, 'auraBalance': 10, 'held': true});
      await pumpCard(tester);
      await tester.tap(find.byKey(const Key('advent-open-today')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('advent-day-3')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('advent-reveal-held')), findsOneWidget);
      expect(find.textContaining('🎉'), findsNothing);
      expect(find.byKey(const Key('advent-wear')), findsNothing);
    });

    test('opening with the season off (409) says the 12 Days are over', () async {
      backend.fail('POST /season/advent/3/open', 409, 'The season is not active');
      final r = await SeasonService.instance.openAdvent(3);
      expect(r.error, 'The 12 Days are over for this season.');
    });

    testWidgets('no calendar (season over, old server): no card', (tester) async {
      backend.fail('GET /season/advent', 404, 'Not found');
      await pumpCard(tester);
      expect(find.byKey(const Key('advent-card')), findsNothing);
    });
  });

  group('rating ask', () {
    final now = DateTime(2026, 12, 24, 12);
    bool ask({int aura = 82, DateTime? created, DateTime? asked}) => shouldAskForRating(
      aura: aura,
      minAura: 70,
      accountCreatedAt: created ?? DateTime(2026, 12, 1),
      minAccountAgeDays: 2,
      ratingPromptAt: asked,
      now: now,
    );

    test('only a 70+ moment, from an account 2+ days old, never asked before', () {
      expect(ask(), isTrue);
      expect(ask(aura: 70), isTrue);
      expect(ask(aura: 69), isFalse);
      expect(ask(created: now.subtract(const Duration(days: 1))), isFalse);
      expect(ask(created: now.subtract(const Duration(days: 2))), isTrue);
      expect(ask(asked: DateTime(2026, 12, 20)), isFalse, reason: 'once per user, ever');
      expect(
        shouldAskForRating(aura: 90, minAura: 70, accountCreatedAt: null, minAccountAgeDays: 2, ratingPromptAt: null, now: now),
        isFalse,
      );
    });

    test('tells the server first, then opens only the store\'s sheet; never twice', () async {
      var sheets = 0;
      RatingAsk.requestReview = () async => sheets++;
      RatingAsk.clock = () => now;
      backend.on('GET /profile', {
        'user': {'_id': 'me', 'createdAt': '2026-11-01T00:00:00.000Z', 'ratingPromptAt': null},
      });
      backend.on('POST /profile/rating-prompt', {'ratingPromptAt': now.toIso8601String()});

      expect(await RatingAsk.maybeAsk(40), isFalse);
      expect(backend.calls('POST', '/profile/rating-prompt'), isEmpty);

      expect(await RatingAsk.maybeAsk(82), isTrue);
      expect(sheets, 1);
      expect(backend.calls('POST', '/profile/rating-prompt'), hasLength(1));
      expect(
        backend.sent.indexWhere((r) => r.path == '/profile/rating-prompt'),
        greaterThan(backend.sent.indexWhere((r) => r.path == '/profile')),
      );

      expect(await RatingAsk.maybeAsk(95), isFalse, reason: 'asked once on this phone');
      expect(sheets, 1);
    });

    test('if the server can\'t record it, no sheet', () async {
      var sheets = 0;
      RatingAsk.requestReview = () async => sheets++;
      RatingAsk.clock = () => now;
      backend.on('GET /profile', {
        'user': {'_id': 'me', 'createdAt': '2026-11-01T00:00:00.000Z', 'ratingPromptAt': null},
      });
      backend.fail('POST /profile/rating-prompt', 500, 'boom');
      expect(await RatingAsk.maybeAsk(90), isFalse);
      expect(sheets, 0);
    });
  });

  group('flex card', () {
    test('the share text carries the referral link and code', () {
      const d = FlexCardData(kind: FlexKind.run, headline: '82 in Gift Catch', name: 'Yashu');
      final text = flexShareText(d, 'YASH50');
      expect(text, contains('82 in Gift Catch'));
      expect(text, contains('YASH50'));
      expect(text, endsWith('https://aura-app-efae1.web.app/ref/YASH50'));
      expect(flexLink(''), 'https://aura-app-efae1.web.app');
    });

    testWidgets('the card shows the Christmas badge while the season is on, and the link', (tester) async {
      backend.on('GET /referrals', {'referral': {'code': 'YASH50'}});
      SeasonService.instance.debugSet(_on);
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showFlexCard(
                context,
                const FlexCardData(kind: FlexKind.squadRank, headline: '#2 in Hostel 4B Elves', name: 'Yashu', frame: 'hat'),
              ),
              child: const Text('go'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.text('🎄 CHRISTMAS 2026'), findsOneWidget);
      expect(find.text('#2 in Hostel 4B Elves'), findsOneWidget);
      expect(find.text('aura-app-efae1.web.app/ref/YASH50'), findsOneWidget);
      expect(find.byKey(const Key('avatar-frame-hat')), findsOneWidget);
      expect(find.byKey(const Key('flex-share')), findsOneWidget);
    });
  });

  group('Android in-app update', () {
    tearDown(() {
      AndroidInAppUpdate.isAndroid = () => false;
    });

    AppUpdateInfo info(UpdateAvailability a, {bool flexible = true}) => AppUpdateInfo(
      updateAvailability: a,
      immediateUpdateAllowed: true,
      immediateAllowedPreconditions: null,
      flexibleUpdateAllowed: flexible,
      flexibleAllowedPreconditions: null,
      availableVersionCode: 17,
      installStatus: InstallStatus.unknown,
      packageName: 'com.onadsgroup.auraapp',
      clientVersionStalenessDays: null,
      updatePriority: 0,
    );

    test('iPhone (not Android): falls back to our prompt', () async {
      AndroidInAppUpdate.isAndroid = () => false;
      expect(await AndroidInAppUpdate.startFlexible(onDownloaded: () {}), isFalse);
    });

    test('Play has an update: starts the flexible flow and offers a restart once downloaded', () async {
      AndroidInAppUpdate.isAndroid = () => true;
      AndroidInAppUpdate.checkForUpdate = () async => info(UpdateAvailability.updateAvailable);
      AndroidInAppUpdate.startFlexibleUpdate = () async => AppUpdateResult.success;
      AndroidInAppUpdate.installStatus = () => Stream.fromIterable([InstallStatus.downloading, InstallStatus.downloaded]);
      var ready = 0;
      expect(await AndroidInAppUpdate.startFlexible(onDownloaded: () => ready++), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(ready, 1);
    });

    test('no Play update (sideloaded, or flexible not allowed): our prompt instead', () async {
      AndroidInAppUpdate.isAndroid = () => true;
      AndroidInAppUpdate.checkForUpdate = () async => info(UpdateAvailability.updateNotAvailable);
      expect(await AndroidInAppUpdate.startFlexible(onDownloaded: () {}), isFalse);
      AndroidInAppUpdate.checkForUpdate = () async => info(UpdateAvailability.updateAvailable, flexible: false);
      expect(await AndroidInAppUpdate.startFlexible(onDownloaded: () {}), isFalse);
      AndroidInAppUpdate.checkForUpdate = () async => throw Exception('no Play');
      expect(await AndroidInAppUpdate.startFlexible(onDownloaded: () {}), isFalse);
    });
  });

  test('the Santa hat and elf painters paint without errors', () {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    const SantaHatPainter().paint(canvas, const Size(18, 13));
    const ElfPainter().paint(canvas, const Size(64, 64));
    const SleighPainter().paint(canvas, const Size(180, 52));
    recorder.endRecording();
  });

  // 18 Dec e2e: XmasButton was a bare InkWell, so TalkBack read its label as part of the card
  // around it and couldn't find "Play your run" / "Open day 3" as buttons.
  testWidgets('Christmas buttons are their own accessible buttons', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Column(children: [const Text('Squad match'), XmasButton(label: 'Play your run', onTap: () => taps++)])),
    ));
    final node = tester.getSemantics(find.byType(XmasButton));
    expect(node.label, 'Play your run');
    expect(node.hasFlag(SemanticsFlag.isButton), isTrue);
    expect(node.hasFlag(SemanticsFlag.isEnabled), isTrue);
    tester.semantics.tap(find.semantics.byLabel('Play your run'));
    expect(taps, 1);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: XmasButton(label: 'Join squad', onTap: null))));
    expect(tester.getSemantics(find.byType(XmasButton)).hasFlag(SemanticsFlag.isEnabled), isFalse);
    handle.dispose();
  });
}
