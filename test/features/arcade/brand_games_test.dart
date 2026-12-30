import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'package:aura_app/core/config/api_config.dart';
import 'package:aura_app/features/arcade/after_hours/after_hours.dart';
import 'package:aura_app/features/arcade/brand/brand_game_page.dart';
import 'package:aura_app/features/arcade/brand/brand_game_screen.dart';
import 'package:aura_app/features/arcade/pop/arcade_toast.dart';
import 'package:aura_app/features/arcade/screens/arcade_screen.dart';
import 'package:aura_app/features/arcade/services/arcade_progress_service.dart';
import 'package:aura_app/features/arcade/services/arcade_score_api.dart';
import 'package:aura_app/features/arcade/widgets/game_card.dart';
import 'package:aura_app/features/explore/screens/brand_profile_screen.dart';
import 'package:aura_app/features/squads/squad_screen.dart';

import '../ai_ads/ai_ads_fake_backend.dart';

// A brand's own game (ADR 051): listed by the server, played by our web page in a WebView, scored
// through the Arcade like any game.

const _hex = '0123456789abcdef01234567';
const _id = 'bg-$_hex';
const _card = {
  'gameId': _id,
  'title': 'Fizz Catch',
  'tagline': 'Grab every can',
  'image': null,
  'bestScore': 0,
  'plays': 0,
  'brand': {'id': 'b1', 'displayName': 'Fizz Co', 'avatar': null},
};

class _FakeWebPlatform extends WebViewPlatform {
  late _FakeController controller;
  late _FakeNavigation navigation;

  @override
  PlatformWebViewController createPlatformWebViewController(PlatformWebViewControllerCreationParams params) =>
      controller = _FakeController(params);
  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(PlatformNavigationDelegateCreationParams params) =>
      navigation = _FakeNavigation(params);
  @override
  PlatformWebViewWidget createPlatformWebViewWidget(PlatformWebViewWidgetCreationParams params) => _FakeView(params);
}

class _FakeController extends PlatformWebViewController {
  _FakeController(super.params) : super.implementation();

  final opened = <Uri>[];
  final scripts = <String>[];
  final channels = <String>[];
  late void Function(JavaScriptMessage) _channel;

  void say(String message) => _channel(JavaScriptMessage(message: message));

  @override
  Future<void> setJavaScriptMode(JavaScriptMode javaScriptMode) async {}
  @override
  Future<void> setBackgroundColor(Color color) async {}
  @override
  Future<void> enableZoom(bool enabled) async {}
  @override
  Future<void> setPlatformNavigationDelegate(PlatformNavigationDelegate handler) async {}
  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams params) async {
    channels.add(params.name);
    _channel = params.onMessageReceived;
  }

  @override
  Future<void> loadRequest(LoadRequestParams params) async => opened.add(params.uri);
  @override
  Future<void> runJavaScript(String javaScript) async => scripts.add(javaScript);
}

class _FakeNavigation extends PlatformNavigationDelegate {
  _FakeNavigation(super.params) : super.implementation();

  late NavigationRequestCallback onRequest;
  late WebResourceErrorCallback onError;

  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback onNavigationRequest) async => onRequest = onNavigationRequest;
  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback onWebResourceError) async => onError = onWebResourceError;
  @override
  Future<void> setOnHttpError(HttpResponseErrorCallback onHttpError) async {}
}

class _FakeView extends PlatformWebViewWidget {
  _FakeView(super.params) : super.implementation();
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

void main() {
  late FakeAiAdsBackend backend;
  late _FakeWebPlatform web;

  void serveArcade([List<Map<String, dynamic>> brandGames = const [_card]]) => backend.on('GET /arcade/scores', {
    'games': [
      {'gameId': 'glow-hunt', 'bestScore': 40},
      {'gameId': 'a-game-from-the-future', 'bestScore': 5, 'title': 'Later'},
      ...brandGames,
    ],
  });

  setUp(() {
    backend = FakeAiAdsBackend();
    serveArcade();
    backend.on('GET /games/brand/$_hex', {
      'id': _hex,
      'gameId': _id,
      'spec': {'template': 'catch', 'title': 'Fizz\u2028Catch'},
      'photos': ['https://media.example/can.png', null, 'http://plain.example/x.png'],
      'brand': _card['brand'],
    });
    backend.routes['POST /arcade/scores'] = (req) => FakeAiAdsBackend.ok({
      'gameId': req.body!['gameId'],
      'score': req.body!['score'],
      'bestScore': req.body!['score'],
      'previousBest': 0,
      'auraGained': req.body!['score'],
    });
    WebViewPlatform.instance = web = _FakeWebPlatform();
  });
  tearDown(() {
    ArcadeToast.dismiss();
    arcadeBrandGames.value = const [];
    FakeAiAdsBackend.reset();
  });

  group('messages from the page', () {
    test('the four documented kinds', () {
      expect(BrandGameMessage.parse('{"type":"ready"}'), isA<BrandGameReady>());
      expect(BrandGameMessage.parse('{"type":"started"}'), isA<BrandGameStarted>());
      final done = BrandGameMessage.parse('{"type":"finish","score":72,"durationMs":30000}');
      expect((done as BrandGameFinished).score, 72);
      expect((BrandGameMessage.parse('{"type":"error","message":"no"}') as BrandGameError).message, 'no');
    });

    test('anything else is refused', () {
      for (final raw in [
        '', 'ready', 'null', '[]', '"ready"', '{}', '{"type":"load"}', '{"type":1}',
        '{"type":"finish"}',
        '{"type":"finish","score":101,"durationMs":1}',
        '{"type":"finish","score":-1,"durationMs":1}',
        '{"type":"finish","score":7.5,"durationMs":1}',
        '{"type":"finish","score":"72","durationMs":1}',
        '{"type":"finish","score":72,"durationMs":-1}',
        '{"type":"finish","score":72}',
        '{"type":"error"}',
        '{"type":"error","message":"${'x' * 5000}"}',
      ]) {
        expect(BrandGameMessage.parse(raw), isNull, reason: raw);
      }
    });
  });

  test('only our play page, over https, may open', () {
    final page = Uri.parse('https://play.example/play.html');
    expect(isBrandGamePage('https://play.example/play.html', page), isTrue);
    for (final url in [
      'http://play.example/play.html',
      'https://play.example/',
      'https://play.example/play.html?next=1',
      'https://play.example.evil.example/play.html',
      'https://x@play.example/play.html',
      'https://play.example:8443/play.html',
      'javascript:alert(1)', 'data:text/html,hi', 'file:///play.html', 'about:blank', 'intent://x', '', '::',
    ]) {
      expect(isBrandGamePage(url, page), isFalse, reason: url);
    }
    final plain = Uri.parse('http://play.example/play.html');
    expect(isBrandGamePage('$plain', plain), isFalse, reason: 'a build set to http plays nothing');
    expect(isBrandGamePage('${ApiConfig.brandGamePage}', ApiConfig.brandGamePage), isTrue);
  });

  test('a listing is a card only when it is a well-formed brand game', () {
    final card = GameCardData.brandGame(_card)!;
    expect((card.title, card.description, card.eyebrow, card.image), ('Fizz Catch', 'Grab every can', 'Fizz Co', null));
    GameCard.accentOf(card);
    for (final bad in <Map<String, dynamic>>[
      {},
      {'gameId': 'glow-hunt', 'title': 'x'},
      {'gameId': 'bg-1', 'title': 'x'},
      {'gameId': 7, 'title': 'x'},
      {'gameId': _id},
      {'gameId': _id, 'title': ''},
    ]) {
      expect(GameCardData.brandGame(bad), isNull, reason: '$bad');
    }
    expect(GameCardData.brandGame({'gameId': _id, 'title': 'x', 'brand': 3, 'image': 4, 'tagline': 5}), isNotNull);
  });

  test('brand games join the lists and the search, but not the daily pick or squad matches', () {
    arcadeBrandGames.value = [GameCardData.brandGame(_card)!];
    expect(arcadeGamesFor(category: kBrandGamesCategory).map((g) => g.id), [_id]);
    expect(arcadeGamesFor(query: 'co fizz').map((g) => g.id), [_id]);
    expect(arcadeGamesFor(sort: ArcadeSort.nameAz), hasLength(41));
    expect(ArcadeScreenPick.of(arcadeBrandGames.value, DateTime(2026, 12, 28)), isNull);
    expect(arcadeNewestFirstListed().map((g) => g.id), isNot(contains(_id)));
  });

  test('a score for a game that is not live is dropped; an unreachable server or a proxy 404 keeps it', () async {
    backend.fail('POST /arcade/scores', 404, 'Game not found.');
    expect((await ArcadeScoreApi.submit(_id, 72))!.gone, isTrue);
    expect(await ArcadeScoreApi.pendingScores(), isEmpty);
    expect(await ArcadeScoreApi.submit('glow-hunt', 72), isNull, reason: 'our own games always wait');

    backend.routes['POST /arcade/scores'] = (_) => http.Response('<html>', 404);
    expect(await ArcadeScoreApi.submit(_id, 60), isNull);
    backend.routes['POST /arcade/scores'] = (_) => throw http.ClientException('offline');
    expect(await ArcadeScoreApi.submit(_id, 72), isNull);
    expect(await ArcadeScoreApi.pendingScores(), {'glow-hunt': 72, _id: 72});
  });

  group('the play screen', () {
    late List<int> scores;

    Future<void> open(WidgetTester tester) async {
      scores = [];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => BrandGameScreen(
                    game: GameCardData.brandGame(_card)!,
                    bestScore: 12,
                    onBack: () => Navigator.pop(context),
                    onFinish: scores.add,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await settle(tester);
    }

    Future<void> say(WidgetTester tester, String message) async {
      web.controller.say(message);
      await settle(tester);
    }

    testWidgets('waits for the page, then hands over the spec and photos and nothing else', (tester) async {
      await open(tester);
      expect(web.controller.opened, [ApiConfig.brandGamePage]);
      expect(web.controller.channels, ['AuraGame']);
      expect(find.byKey(const Key('brand-game-loading')), findsOneWidget);
      expect(web.controller.scripts, isEmpty);

      await say(tester, '{"type":"ready"}');
      expect(find.byKey(const Key('brand-game-loading')), findsNothing);
      final script = web.controller.scripts.single;
      expect(script, isNot(contains('\u2028')));
      final given = jsonDecode(script.substring('window.auraGame.load('.length, script.length - 1)) as Map;
      expect(given.keys, ['spec', 'photos']);
      expect(given['photos'], ['https://media.example/can.png', '', '']);
      expect(script, isNot(contains('token')));

      Future<NavigationDecision> go(String url) async =>
          await web.navigation.onRequest(NavigationRequest(url: url, isMainFrame: true));
      expect(await go('${ApiConfig.brandGamePage}'), NavigationDecision.navigate);
      expect(await go('https://elsewhere.example/'), NavigationDecision.prevent);
    });

    testWidgets('one run gives one score, and PLAY AGAIN gets the game afresh', (tester) async {
      await open(tester);
      expect(find.byType(AfterHoursBar), findsOneWidget, reason: 'the frame wears After Hours (ADR 054)');
      await say(tester, '{"type":"ready"}');
      await say(tester, '{"type":"finish","score":99,"durationMs":1}');
      expect(scores, isEmpty, reason: 'nothing was started');
      await say(tester, '{"type":"started"}');
      await say(tester, '{"type":"finish","score":72,"durationMs":30000}');
      await say(tester, '{"type":"finish","score":72,"durationMs":30000}');
      await say(tester, '{"type":"started"}');
      await say(tester, '{"type":"finish","score":90,"durationMs":30000}');
      expect(scores, [72]);

      await tester.tap(find.byKey(const Key('brand-game-again')));
      await settle(tester);
      expect(backend.calls('GET', '/games/brand/$_hex'), hasLength(2));
      expect(web.controller.opened, hasLength(1), reason: 'the page is already there');
      expect(web.controller.scripts, hasLength(2));
      await say(tester, '{"type":"started"}');
      await say(tester, '{"type":"finish","score":0,"durationMs":30000}');
      expect(scores, [72, 1], reason: 'no Arcade run is worth 0');

      // Paused by its brand meanwhile.
      backend.fail('GET /games/brand/$_hex', 404, 'Game not found.');
      await tester.tap(find.byKey(const Key('brand-game-again')));
      await settle(tester);
      expect(find.byKey(const Key('brand-game-gone')), findsOneWidget);
      await tester.tap(find.byKey(const Key('brand-game-leave')));
      await settle(tester);
      expect(find.byType(BrandGameScreen), findsNothing);
    });

    testWidgets('no connection says so, and TRY AGAIN starts over', (tester) async {
      final route = backend.routes['GET /games/brand/$_hex']!;
      backend.routes['GET /games/brand/$_hex'] = (_) => throw http.ClientException('offline');
      await open(tester);
      web.navigation.onError(const WebResourceError(errorCode: -1, description: '', isForMainFrame: true));
      await settle(tester);
      expect(find.byKey(const Key('brand-game-offline')), findsOneWidget);

      backend.routes['GET /games/brand/$_hex'] = route;
      await tester.tap(find.byKey(const Key('brand-game-retry')));
      await settle(tester);
      await say(tester, '{"type":"ready"}');
      expect(web.controller.opened, hasLength(2));
      expect(web.controller.scripts, hasLength(1));
    });

    testWidgets('a page that never answers, or breaks mid-run, ends in TRY AGAIN and no score', (tester) async {
      await open(tester);
      await tester.pump(const Duration(seconds: 25));
      expect(find.byKey(const Key('brand-game-page')), findsOneWidget);

      await tester.tap(find.byKey(const Key('brand-game-retry')));
      await settle(tester);
      await say(tester, '{"type":"ready"}');
      await say(tester, '{"type":"started"}');
      web.navigation.onError(const WebResourceError(errorCode: 102, description: '', isForMainFrame: true));
      await settle(tester);
      expect(find.byKey(const Key('brand-game-page')), findsNothing, reason: 'a blocked link does not stop a run');
      await say(tester, '{"type":"error","message":"boom"}');
      expect(find.byKey(const Key('brand-game-page')), findsOneWidget);
      await say(tester, '{"type":"finish","score":72,"durationMs":30000}');
      expect(scores, isEmpty);
    });

    testWidgets('a back swipe mid-run warns first; the second leaves without a score', (tester) async {
      await open(tester);
      await say(tester, '{"type":"ready"}');
      await say(tester, '{"type":"started"}');
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('brand-game-leaving')), findsOneWidget);
      expect(find.byType(BrandGameScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(BrandGameScreen), findsNothing);
      web.controller.say('{"type":"finish","score":72,"durationMs":30000}');
      expect(scores, isEmpty);
    });
  });

  group('in the Arcade', () {
    Future<void> pumpArcade(WidgetTester tester, {String? gameId}) async {
      tester.view.physicalSize = const Size(1080, 14000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
          home: ArcadeScreen(initialGameId: gameId),
        ),
      );
      await settle(tester);
    }

    Future<void> playOneRun(WidgetTester tester, int score) async {
      await tester.tap(find.byKey(const Key('arcade-insert-coin')));
      await settle(tester);
      for (final m in ['{"type":"ready"}', '{"type":"started"}', '{"type":"finish","score":$score,"durationMs":30000}']) {
        web.controller.say(m);
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('a brand game has its card, plays, and its score goes the way of every game', (tester) async {
      await pumpArcade(tester);
      expect(find.byKey(const Key('arcade-game-a-game-from-the-future')), findsNothing);
      await tester.tap(find.byKey(const Key('arcade-menu')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('arcade-filter-$kBrandGamesCategory')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('arcade-game-$_id')));
      await settle(tester);
      expect(find.text('by Fizz Co › more from them'), findsOneWidget);

      await playOneRun(tester, 40);
      expect(backend.calls('POST', '/arcade/scores').single.body, {'gameId': _id, 'score': 40});
      expect(find.byKey(const Key('arcade-aura-result')), findsOneWidget);
      expect(find.text('BEST 40'), findsOneWidget);
      final p = await ArcadeProgressService.load();
      expect(p.bestScores[_id], 40);
      expect([p.completedToday, p.firstPlaysToday], [[_id], [_id]], reason: 'it counts for the daily quests');
    });

    testWidgets('a run whose game ended meanwhile leaves no trace on the phone', (tester) async {
      await pumpArcade(tester, gameId: _id);
      backend.fail('POST /arcade/scores', 404, 'Game not found.');
      await playOneRun(tester, 72);
      expect(find.text('This run didn’t count'), findsOneWidget);
      expect(find.byKey(const Key('arcade-toast-flex')), findsNothing);
      expect((await ArcadeProgressService.load()).bestScores[_id], isNull);
      expect(await ArcadeScoreApi.pendingScores(), isEmpty);
    });

    testWidgets('opened for a game nobody knows, the Arcade says so and stays up', (tester) async {
      await pumpArcade(tester, gameId: 'bg-ffffffffffffffffffffffff');
      expect(find.byKey(const Key('arcade-game-missing')), findsOneWidget);
      expect(find.byKey(const Key('arcade-insert-coin')), findsNothing);
      expect(find.byKey(const Key('arcade-daily-pick')), findsOneWidget);
    });
  });

  testWidgets("a brand's page lists its own games and skips ids this app does not know", (tester) async {
    backend.on('GET /brands/b1', {
      'brand': {'_id': 'b1', 'displayName': 'Fizz Co', 'username': 'fizz'},
    });
    backend.on('GET /brands/b1/games', {
      'games': [
        {'gameId': 'a-game-from-the-future', 'bestScore': 0},
        {..._card, 'brand': null, 'bestScore': 72},
      ],
    });
    await pumpAiScreen(tester, const BrandProfileScreen(brandId: 'b1'));
    expect(tester.widget<Text>(find.byKey(const Key('brand-tab-games-count'))).data, '1');
    expect(tester.widget<Text>(find.byKey(const Key('brand-game-$_id-best'))).data, 'Best 72');
    await tester.tap(find.byKey(const Key('brand-game-$_id')));
    await settle(tester);
    expect(find.byKey(const Key('arcade-insert-coin')), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('aura_arcade_daily_progress'), isNotNull);
  });
}
