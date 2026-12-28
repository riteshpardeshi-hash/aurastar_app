import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/config/api_config.dart';
import '../../../core/services/api_client.dart';
import '../arcade_scoring.dart';
import '../pop/arcade_toast.dart';
import '../pop/pop_palette.dart';
import '../pop/pop_widgets.dart';
import '../widgets/game_card.dart';
import 'brand_game_page.dart';

enum _Phase { loading, playable, over, failed }

enum _Problem {
  offline('📡', 'No connection', 'Check your internet and run it back.'),
  page('🛠️', 'The game didn’t load', 'That’s on us. Give it another go.'),
  gone('👋', 'This game isn’t live', 'It ended or is on a break. Any Aura you earned stays yours.');

  final String emoji;
  final String title;
  final String detail;
  const _Problem(this.emoji, this.title, this.detail);
}

/// Plays a brand's own game (ADR 051): the game is data, played by our own web page in a WebView.
/// The page shows how to play, the pause card and the score; this screen fetches the game, hands it
/// over and passes each finished run's score to the Arcade once. Leaving mid-run scores nothing.
class BrandGameScreen extends StatefulWidget {
  final GameCardData game;
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;

  const BrandGameScreen({
    super.key,
    required this.game,
    required this.bestScore,
    required this.onBack,
    required this.onFinish,
  });

  @override
  State<BrandGameScreen> createState() => _BrandGameScreenState();
}

class _BrandGameScreenState extends State<BrandGameScreen> {
  static const _patience = Duration(seconds: 25);

  final _page = ApiConfig.brandGamePage;
  late final WebViewController _web;
  _Phase _phase = _Phase.loading;
  _Problem _problem = _Problem.page;

  /// The page has loaded and takes a game.
  bool _pageReady = false;
  String? _loadScript;

  /// A run is on: the page said it started and hasn't finished. Only such a run scores, once.
  bool _running = false;

  /// The player swiped back once during a run; the next one leaves.
  bool _leaving = false;

  /// Goes up with every (re)load, so a slow answer to an earlier one is ignored.
  int _attempt = 0;
  Timer? _slow;
  Timer? _leavingEnds;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (r) =>
              isBrandGamePage(r.url, _page) ? NavigationDecision.navigate : NavigationDecision.prevent,
          onWebResourceError: _onWebError,
          onHttpError: (e) {
            // iOS names no address: there it is always the page itself.
            final uri = e.request?.uri;
            if (_phase == _Phase.loading && (uri == null || uri == _page)) _fail(_Problem.page);
          },
        ),
      )
      ..addJavaScriptChannel('AuraGame', onMessageReceived: (m) => _onMessage(m.message));
    _start();
  }

  @override
  void dispose() {
    _slow?.cancel();
    _leavingEnds?.cancel();
    super.dispose();
  }

  /// Gets the game, fresh each time (it may have been paused, and its photo links expire), and
  /// opens the page unless it is already there.
  void _start() {
    final attempt = ++_attempt;
    setState(() {
      _phase = _Phase.loading;
      _running = false;
      _loadScript = null;
    });
    _slow?.cancel();
    _slow = Timer(_patience, () => _fail(_Problem.page));
    if (!_pageReady) {
      if (!isBrandGamePage('$_page', _page)) return _fail(_Problem.page);
      _web.loadRequest(_page).catchError((Object _) => _fail(_Problem.page));
    }
    _fetch(attempt);
  }

  Future<void> _fetch(int attempt) async {
    _Problem? problem;
    String? script;
    try {
      final res = await ApiClient().send('GET', '/games/brand/${widget.game.id.substring(3)}');
      script = res.ok ? brandGameLoadScript(res.data) : null;
      if (script == null) problem = res.statusCode == 404 ? _Problem.gone : _Problem.page;
    } catch (_) {
      problem = _Problem.offline;
    }
    if (!mounted || attempt != _attempt) return;
    if (problem != null) return _fail(problem);
    _loadScript = script;
    _show();
  }

  /// Hands the game to the page once both are there.
  void _show() {
    final script = _loadScript;
    if (_phase != _Phase.loading || !_pageReady || script == null) return;
    _slow?.cancel();
    setState(() => _phase = _Phase.playable);
    _web.runJavaScript(script).catchError((Object _) => _fail(_Problem.page));
  }

  void _fail(_Problem problem) {
    // A finished run keeps its score on screen.
    if (!mounted || _phase == _Phase.over) return;
    // Offline, the page fails as well as the game: keep the reason that helps.
    if (_phase == _Phase.failed && problem == _Problem.page) return;
    _slow?.cancel();
    setState(() {
      _phase = _Phase.failed;
      _problem = problem;
      _running = false;
      _pageReady = false;
    });
  }

  void _onWebError(WebResourceError e) {
    if (e.errorType == WebResourceErrorType.webContentProcessTerminated) {
      _pageReady = false;
      return _fail(_Problem.page);
    }
    // While playing, a missing photo or a blocked link is no reason to stop the run.
    // -999: iOS saying our own reload replaced the last one.
    if (e.isForMainFrame != true || _phase != _Phase.loading || e.errorCode == -999) return;
    _fail(switch (e.errorType) {
      WebResourceErrorType.hostLookup || WebResourceErrorType.connect || WebResourceErrorType.timeout => _Problem.offline,
      _ => _Problem.page,
    });
  }

  void _onMessage(String raw) {
    if (!mounted) return;
    switch (BrandGameMessage.parse(raw)) {
      case BrandGameReady():
        _pageReady = true;
        _show();
      case BrandGameStarted():
        if (_phase == _Phase.playable) setState(() => _running = true);
      case BrandGameFinished(:final score):
        if (!_running) return;
        setState(() {
          _running = false;
          _phase = _Phase.over;
        });
        widget.onFinish(arcadeAura(widget.game.id, score));
      case BrandGameError(:final message):
        debugPrint('[BrandGame] page error: $message');
        _fail(_Problem.page);
      case null:
        debugPrint('[BrandGame] message ignored');
    }
  }

  /// A back swipe during a run is often a slip of the finger that plays: the first one only warns.
  void _warnBeforeLeaving() {
    setState(() => _leaving = true);
    _leavingEnds?.cancel();
    _leavingEnds = Timer(ArcadeToast.stay, () => setState(() => _leaving = false));
    ArcadeToast.show(
      Navigator.of(context).overlay!,
      const ArcadeToastText('Mid-run fr? 👀', 'Go back again to leave. This run won’t count.'),
      key: const Key('brand-game-leaving'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    final label = TextStyle(
      color: pal.mute,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.4,
      fontFamily: 'SpaceGrotesk',
    );
    final covered = _phase == _Phase.loading || _phase == _Phase.failed;
    return PopScope(
      canPop: !_running || _leaving,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _warnBeforeLeaving();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: pal.overlay,
        child: Scaffold(
          backgroundColor: pal.page,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      children: [
                        Semantics(
                          button: true,
                          child: GestureDetector(
                            key: const Key('arcade-back'),
                            behavior: HitTestBehavior.opaque,
                            onTap: widget.onBack,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Text('BACK', style: label),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            widget.game.eyebrow,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: label.copyWith(color: pal.ink, letterSpacing: .4),
                          ),
                        ),
                        Text('BEST ${widget.bestScore}', style: label),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ExcludeSemantics(excluding: covered, child: WebViewWidget(controller: _web)),
                          if (covered) ColoredBox(color: pal.panel, child: _cover(pal)),
                          if (_phase == _Phase.over)
                            Positioned(
                              left: 20,
                              right: 20,
                              bottom: 20,
                              child: _button('brand-game-again', 'PLAY AGAIN', _start),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _button(String key, String text, VoidCallback onTap) => PopButton(
    key: Key(key),
    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 15),
    radius: 18,
    onTap: onTap,
    child: Text(text, style: const TextStyle(color: PopPalette.yellowInk, fontSize: 16)),
  );

  Widget _cover(PopPalette pal) {
    final failed = _phase == _Phase.failed;
    final gone = _problem == _Problem.gone;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            if (failed)
              ExcludeSemantics(child: Text(_problem.emoji, style: const TextStyle(fontSize: 52)))
            else
              const CircularProgressIndicator(color: PopPalette.purple),
            const SizedBox(height: 18),
            Text(
              failed ? _problem.title : widget.game.title,
              key: Key(failed ? 'brand-game-${_problem.name}' : 'brand-game-loading'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: pal.ink,
                fontSize: 24,
                height: 1.1,
                fontWeight: FontWeight.w700,
                fontFamily: 'ClashDisplay',
                wordSpacing: 5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              failed ? _problem.detail : 'Loading your game…',
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.mute, fontSize: 14.5, height: 1.4, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk'),
            ),
            if (failed) ...[
              const SizedBox(height: 22),
              gone
                  ? _button('brand-game-leave', 'BACK TO THE ARCADE', widget.onBack)
                  : _button('brand-game-retry', 'TRY AGAIN', _start),
            ],
          ],
        ),
      ),
    );
  }
}
