import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:app_links/app_links.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'core/app_build.dart';
import 'core/globals.dart';
import 'shared/widgets/whats_new_sheet.dart';
import 'core/services/analytics_service.dart';
import 'core/services/api_client.dart';
import 'core/services/app_config_service.dart';
import 'core/services/auth_api_service.dart';
import 'core/services/boot_gate.dart';
import 'core/services/crash_reporter.dart';
import 'core/services/challenges_service.dart';
import 'core/services/creator_page_service.dart';
import 'core/services/founders_link.dart';
import 'features/season/season_service.dart';
import 'features/squads/squad_link.dart';
import 'features/squads/squad_sheets.dart';
import 'core/services/android_update.dart';
import 'features/creator/screens/create_creator_profile_screen.dart';
import 'features/creator/screens/founder_creator_screen.dart';
import 'core/utils/deep_link_validation.dart';
import 'core/utils/push_message_text.dart';
import 'firebase_options.dart';
import 'features/explore/screens/brand_profile_screen.dart';
import 'features/auth/screens/phone_auth_screen.dart';
import 'features/auth/screens/profile_setup_screen.dart';
import 'features/challenges/screens/challenge_detail.dart';
import 'features/notifications/notifications_screen.dart';
import 'features/shell/main_shell.dart';
import 'shared/theme/app_colors.dart';
import 'shared/theme/app_text_styles.dart';

// Must be a top-level (or static) function — the FCM plugin runs it in a
// separate background isolate that hasn't executed main(), so Firebase
// needs its own init call here. No work is done beyond that: the OS tray
// notification for a background/terminated push is rendered natively by
// the FCM plugin without any app code involved.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    // Bounded: on some devices/networks this call has been observed to
    // never resolve rather than throw, which — since nothing after it runs
    // until it settles — left the app stuck before runApp() ever fired
    // (device shows the native launch image forever, with no Flutter code
    // running yet to recover from it).
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)
        .timeout(const Duration(seconds: 10));
    await CrashReporter.init();
    await AnalyticsService().applyNoAdsConsent();
  } catch (e) {
    debugPrint('Firebase init failed: $e');
  }
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  try {
    cameras = await availableCameras().timeout(const Duration(seconds: 5));
  } catch (_) {
    cameras = [];
  }
  runApp(const MyApp());
}

/// The app's one ScaffoldMessenger (snackbars from anywhere, e.g. the Android update ready).
final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSub;
  StreamSubscription<void>? _sessionExpiredSub;
  StreamSubscription<RemoteMessage>? _notificationTapSub;
  StreamSubscription<RemoteMessage>? _foregroundMsgSub;
  // Guards against a burst of near-simultaneous 401s (e.g. Dashboard's
  // Future.wait of several authed calls) each firing onSessionExpired and
  // triggering a duplicate navigation reset.
  bool _handlingSessionExpiry = false;
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    // Cold start: a link beats a push, which beats a plain launch.
    Future.wait([_initDeepLinks(), _initPushTapHandling()]).then((r) {
      final source = r[0] ? 'deeplink' : (r[1] ? 'push' : 'organic');
      AnalyticsService().logAppOpen(source);
    }, onError: (_) => AnalyticsService().logAppOpen('organic'));
    _sessionExpiredSub =
        ApiClient.onSessionExpired.listen((_) => _handleSessionExpired());
    // Admin feature switches (coupons on/off, backend ADR 119): on launch, and again
    // whenever the app comes back to the foreground.
    AppConfigService.instance.init();
    // The season config (Christmas edition, ADR 049): festive layer, 12 Days, seasonal games.
    SeasonService.instance.init();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        AppConfigService.instance.refresh();
        SeasonService.instance.load();
      },
    );
  }

  // Two things handled here:
  //
  //  1. Foreground (onMessage): while the app is open the OS renders nothing
  //     of its own — iOS is told to defer to us, Android never shows a
  //     foreground heads-up — so the message is surfaced as an in-app
  //     snackbar with a "View" action.
  //  2. Taps: a foreground snackbar's "View", a background tap
  //     (onMessageOpenedApp), and a cold start from a notification
  //     (getInitialMessage) all open the in-app notification list.
  //
  // Every tap lands on the notification list rather than a specific screen:
  // the push payload carries no per-type deep-link target the client can
  // safely branch on (NudgeTemplate.deepLinkScreen is admin-editable copy,
  // not a client contract — see ADR 042 in the backend repo), so guessing a
  // destination would be fragile.
  // Returns whether the app was cold-started from a notification tap.
  Future<bool> _initPushTapHandling() async {
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openNotifications());
    }
    _notificationTapSub =
        FirebaseMessaging.onMessageOpenedApp.listen((_) {
      AnalyticsService().logAppOpen('push');
      _openNotifications();
    });
    _foregroundMsgSub =
        FirebaseMessaging.onMessage.listen(_showForegroundMessage);
    return initial != null;
  }

  void _showForegroundMessage(RemoteMessage message) {
    final notification = message.notification;
    final text = foregroundPushText(
      notification?.title ?? message.data['title'] as String?,
      notification?.body ?? message.data['body'] as String?,
    );
    if (text.isEmpty) return; // data-only message — nothing to display
    _scaffoldMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
          persist: false,
          action: SnackBarAction(
            label: 'View',
            onPressed: _openNotifications,
          ),
        ),
      );
  }

  void _openNotifications() {
    _navigatorKey.currentState
        ?.push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
  }

  void _handleSessionExpired() {
    if (_handlingSessionExpiry) return;
    _handlingSessionExpiry = true;
    _navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const PhoneAuthScreen()),
      (route) => false,
    );
    _scaffoldMessengerKey.currentState?.showSnackBar(
      const SnackBar(content: Text('Your session has expired. Please log in again.')),
    );
    Future.delayed(const Duration(seconds: 2), () {
      _handlingSessionExpiry = false;
    });
  }

  // Returns whether the app was cold-started from a link.
  Future<bool> _initDeepLinks() async {
    final initial = await _appLinks.getInitialLink();
    // The link that opened the app comes through the stream too, as its first one: handled here
    // as well, its screen opened twice.
    var cold = initial != null;
    _linkSub = _appLinks.uriLinkStream.listen((uri) {
      if (cold) {
        cold = false; // initState logs this open
        WidgetsBinding.instance.addPostFrameCallback((_) => _handleLink(uri));
        return;
      }
      AnalyticsService().logAppOpen('deeplink');
      _handleLink(uri);
    }, onError: (_) {});
    return initial != null;
  }

  Future<void> _handleLink(Uri uri) async {
    if (deepLinkValidationError(uri) != null) {
      _showLinkError();
      return;
    }
    if (FoundersLink.isFoundersLink(uri)) {
      await _openFoundersLink(uri);
      return;
    }
    if (SquadLink.isSquadLink(uri)) {
      await _openSquadLink(uri);
      return;
    }
    final segments = uri.pathSegments;
    AnalyticsService().logDeepLinkOpen(target: segments[0], id: segments[1]);

    if (segments[0] == 'challenge') {
      final challengeId = segments[1];
      final raw = await ChallengesService().fetchChallenge(challengeId);
      if (raw == null) {
        _showLinkError();
        return;
      }
      final data = normaliseChallenge(raw);
      await BootGate.done.timeout(const Duration(seconds: 20), onTimeout: () {});
      if (!mounted) return;
      _navigatorKey.currentState?.push(MaterialPageRoute(
        builder: (_) => ChallengeDetail(
          source: 'deep_link',
          challengeId: challengeId,
          title: data['title'] as String,
          instructions: data['instructions'] as String,
          videoUrl: data['videoUrl'] as String,
        ),
      ));
    } else if (segments[0] == 'brand') {
      final brandId = segments[1].trim();
      await BootGate.done.timeout(const Duration(seconds: 20), onTimeout: () {});
      if (!mounted) return;
      _navigatorKey.currentState?.push(MaterialPageRoute(
        builder: (_) => BrandProfileScreen(brandId: brandId, source: 'deep_link'),
      ));
    } else if (segments[0] == 'ref') {
      final code = segments[1].trim().toUpperCase();
      // Only save for new (not yet logged-in) users — existing users are ignored
      if (!await ApiClient().isLoggedIn()) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('pending_referral_code', code);
      }
    }
  }

  /// A Founding Creator link (ADR 182). Not signed in: keep the code and the source for
  /// sign-up. Signed in: a creator sees their Founding 1,000 progress, anyone else the
  /// Become a Creator form.
  Future<void> _openFoundersLink(Uri uri) async {
    final code = FoundersLink.codeFrom(uri);
    AnalyticsService().logDeepLinkOpen(target: 'founders', id: code ?? '');
    if (!await ApiClient().isLoggedIn()) {
      await FoundersLink.remember(code: code);
      return;
    }
    await BootGate.done.timeout(const Duration(seconds: 20), onTimeout: () {});
    if (!mounted) return;
    final isCreator = await CreatorPageService().isCreatorCached();
    if (!mounted) return;
    _navigatorKey.currentState?.push(MaterialPageRoute(
      builder: (_) => isCreator ? const FounderCreatorScreen() : const CreateCreatorProfileScreen(),
    ));
  }

  /// A squad invite (ADR 049). Signed in: the join sheet with the code filled in. Signed out:
  /// the code waits and Home opens the sheet after sign-in.
  Future<void> _openSquadLink(Uri uri) async {
    final code = SquadLink.codeFrom(uri);
    AnalyticsService().logDeepLinkOpen(target: 'squad', id: code ?? '');
    if (code == null) {
      _showLinkError();
      return;
    }
    if (!await ApiClient().isLoggedIn()) {
      await SquadLink.remember(code);
      return;
    }
    await BootGate.done.timeout(const Duration(seconds: 20), onTimeout: () {});
    if (!mounted) return;
    final overlayContext = _navigatorKey.currentState?.overlay?.context;
    if (overlayContext == null || !overlayContext.mounted) return;
    await joinSquadFromInvite(overlayContext, code);
  }

  void _showLinkError() {
    _scaffoldMessengerKey.currentState?.showSnackBar(
      const SnackBar(content: Text("That link couldn't be opened.")),
    );
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    _sessionExpiredSub?.cancel();
    _notificationTapSub?.cancel();
    _foregroundMsgSub?.cancel();
    _lifecycle?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      navigatorObservers: [AnalyticsRouteObserver()],
      scaffoldMessengerKey: _scaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: AppColors.background,
        fontFamily: 'SpaceGrotesk',
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          // One convention app-wide — screens used to leave this unset and
          // silently inherit the platform default (centered on iOS, left on
          // Android), so the same screen's title alignment differed by OS
          // with nobody having chosen that on purpose.
          centerTitle: false,
          titleTextStyle: AppTextStyles.screenTitle,
        ),
        textTheme: const TextTheme(
          displayLarge: AppTextStyles.heroTitle,
          displayMedium: TextStyle(fontFamily: 'ClashDisplay', wordSpacing: 4),
          displaySmall: TextStyle(fontFamily: 'ClashDisplay', wordSpacing: 4),
          headlineLarge: AppTextStyles.compactTitle,
          headlineMedium: TextStyle(fontFamily: 'ClashDisplay', wordSpacing: 4),
          headlineSmall: TextStyle(fontFamily: 'ClashDisplay', wordSpacing: 4),
          titleLarge: AppTextStyles.screenTitle,
          titleMedium: AppTextStyles.sectionHeader,
          titleSmall: TextStyle(fontFamily: 'SpaceGrotesk'),
          bodyLarge: AppTextStyles.body,
          bodyMedium: AppTextStyles.body,
          bodySmall: AppTextStyles.caption,
          labelLarge: TextStyle(fontFamily: 'SpaceGrotesk'),
          labelMedium: TextStyle(fontFamily: 'SpaceGrotesk'),
          labelSmall: AppTextStyles.eyebrow,
        ),
      ),
      home: const _BootScreen(),
    );
  }
}

class _BootScreen extends StatefulWidget {
  const _BootScreen();

  @override
  State<_BootScreen> createState() => _BootScreenState();
}

class _BootScreenState extends State<_BootScreen> {
  final _bootStopwatch = Stopwatch()..start();
  String _bootStep = 'starting';
  Timer? _diagTicker;
  bool _showDiag = false;

  void _setStep(String step) {
    _bootStep = step;
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _diagTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!_showDiag && _bootStopwatch.elapsed.inSeconds >= 3) {
        setState(() => _showDiag = true);
      } else if (_showDiag) {
        setState(() {}); // just refresh the displayed elapsed time
      }
    });
    _boot();
  }

  @override
  void dispose() {
    _diagTicker?.cancel();
    super.dispose();
  }

  Future<void> _boot() async {
    _setStep('checking app version');
    final version = await _checkVersion();
    if (!mounted) return;

    if (version.status == AppVersionStatus.forceUpdate) {
      _setStep('force update required');
      _showForceUpdateDialog(version.storeUrl);
      return; // Stay put — the force-update dialog blocks further progress.
    }
    if (version.status == AppVersionStatus.softUpdate) {
      _setStep('showing update prompt');
      // Android from Play: Play's own flexible update downloads in the background while they
      // play, then offers a restart. iPhone, or no Play update: our prompt as before.
      final flexible = await AndroidInAppUpdate.startFlexible(onDownloaded: _offerRestartForUpdate);
      if (!mounted) return;
      if (!flexible) {
        await _showSoftUpdateDialog(version.storeUrl);
        if (!mounted) return;
      }
    } else if (version.whatsNew.isNotEmpty) {
      _setStep('showing what\'s new');
      await showWhatsNewSheet(context, version.whatsNew);
      if (!mounted) return;
    }

    _setStep('computing destination');
    Widget destination;
    try {
      // Safety net #1: a native platform-channel call (SharedPreferences) or
      // any other unbounded read in here must never leave the app stuck with
      // no usable screen — fall back to the recoverable login screen instead.
      destination = await _computeDestination().timeout(
        const Duration(seconds: 20),
        onTimeout: () {
          _setStep('destination timed out — falling back to login');
          return const PhoneAuthScreen();
        },
      );
    } catch (e, st) {
      CrashReporter.recordError(e, st, reason: 'boot destination failed');
      // Safety net #2: .timeout() only guards against slowness — it does
      // nothing if a call throws outright instead of hanging (e.g. a
      // corrupted-Keystore PlatformException from secure storage on some
      // devices). Any such error must land the user on the recoverable
      // login screen too, never leave the boot sequence dead in the water.
      _setStep('destination computation failed — falling back to login');
      debugPrint('Boot destination computation failed: $e');
      destination = const PhoneAuthScreen();
    }
    if (!mounted) return;

    _setStep('navigating');
    Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (_, __, ___) => destination,
      transitionsBuilder: (_, anim, __, child) =>
          FadeTransition(opacity: anim, child: child),
    ));
    BootGate.complete();
  }

  Future<Widget> _computeDestination() async {
    final authService = AuthApiService();
    _setStep('checking login status');
    await ApiClient().clearStaleSessionOnFreshInstall();
    final loggedIn = await authService.isLoggedIn();
    if (!loggedIn) return const PhoneAuthScreen();

    _setStep('reading local user id');
    final uid = await ApiClient().userId;
    AnalyticsService().setUserId(uid);
    _setStep('loading local preferences');
    final prefs = await SharedPreferences.getInstance();

    _setStep('validating session');
    final profile = await authService.getProfile();
    if (!await authService.isLoggedIn()) return const PhoneAuthScreen();

    // Fast path - local flag set when this user finished onboarding.
    final localComplete =
        uid != null && (prefs.getBool('setup_complete_$uid') ?? false);
    if (localComplete) return const MainShell();

    final apiSaysComplete = profile?['isProfileComplete'] as bool? ?? false;
    final hasUsername = (profile?['profileName'] as String? ??
            profile?['username'] as String? ??
            '')
        .isNotEmpty;
    final hasName = (profile?['displayName'] as String? ?? '').isNotEmpty;
    final apiUnavailable = profile == null;

    final isComplete =
        apiSaysComplete || hasUsername || hasName || apiUnavailable;

    if (isComplete) {
      if (uid != null) await prefs.setBool('setup_complete_$uid', true);
      return const MainShell();
    }
    return const ProfileSetupScreen();
  }

  Future<({AppVersionStatus status, String storeUrl, List<String> whatsNew})> _checkVersion() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('appConfig')
          .doc('version')
          .get()
          .timeout(const Duration(seconds: 3));
      if (!doc.exists) return (status: AppVersionStatus.ok, storeUrl: '', whatsNew: const <String>[]);
      final data = doc.data()!;
      final storeUrl = Platform.isIOS
          ? (data['iosStoreUrl'] as String? ?? 'https://apps.apple.com/')
          : (data['androidStoreUrl'] as String? ?? 'https://play.google.com/');
      final status = appVersionStatus(
        kAppBuildNumber,
        minBuild: (data['minBuildNumber'] as num?)?.toInt() ?? 0,
        recommendedBuild: (data['recommendedBuildNumber'] as num?)?.toInt() ?? 0,
      );
      // "What's new" once after an update: the notes in appConfig/version are written for
      // one build (whatsNewBuild); the last build opened on this phone is kept locally.
      final prefs = await SharedPreferences.getInstance();
      final lastSeen = prefs.getInt(_lastSeenBuildKey);
      final whatsNew = whatsNewToShow(
        build: kAppBuildNumber,
        lastSeenBuild: lastSeen,
        notesBuild: (data['whatsNewBuild'] as num?)?.toInt(),
        notes: [for (final n in (data['whatsNew'] as List?) ?? const []) '$n'],
      );
      if (lastSeen != kAppBuildNumber) await prefs.setInt(_lastSeenBuildKey, kAppBuildNumber);
      return (status: status, storeUrl: storeUrl, whatsNew: whatsNew);
    } catch (_) {
      return (status: AppVersionStatus.ok, storeUrl: '', whatsNew: const <String>[]);
    }
  }

  static const _lastSeenBuildKey = 'app.lastSeenBuild';

  /// Play finished downloading the flexible update: offer the restart that installs it.
  static void _offerRestartForUpdate() {
    _scaffoldMessengerKey.currentState?.showSnackBar(
      const SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: Duration(days: 1),
        content: Text('Update downloaded 🔥 Restart to get it.'),
        action: SnackBarAction(label: 'Restart', onPressed: AndroidInAppUpdate.completeUpdate),
      ),
    );
  }

  void _showForceUpdateDialog(String storeUrl) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: const Color(0xFF100A20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Update Required',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
          ),
          content: const Text(
            'A critical update is required to continue using Aura Arena. Please update to the latest version.',
            style: TextStyle(color: AppColors.textMuted, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => _launchStoreUrl(storeUrl),
              child: const Text(
                'Update Now',
                style: TextStyle(
                    color: Color(0xFF7B2CBF),
                    fontWeight: FontWeight.w700,
                    fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSoftUpdateDialog(String storeUrl) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF100A20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'New update dropped 🔥',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'A fresh version of Aura Arena is out, with new stuff and fixes. Update to get it.',
          style: TextStyle(color: AppColors.textMuted, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Later',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _launchStoreUrl(storeUrl);
            },
            child: const Text(
              'Update',
              style: TextStyle(
                  color: Color(0xFF7B2CBF),
                  fontWeight: FontWeight.w700,
                  fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _launchStoreUrl(String storeUrl) async {
    final uri = Uri.tryParse(storeUrl);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/Splash screen/Aura arena.png',
              width: width * 0.55,
              fit: BoxFit.contain,
            ),
            if (_showDiag) ...[
              const SizedBox(height: 28),
              Text(
                '$_bootStep · ${_bootStopwatch.elapsed.inSeconds}s',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white30, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
