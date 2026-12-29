import 'dart:io' show Platform;

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:facebook_app_events/facebook_app_events.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Meta (Facebook) App Events, used only to attribute installs and key
/// actions to Meta ad campaigns. See ADR 052.
///
/// The native SDK is held back entirely (`AutoInitEnabled`, auto-logging,
/// advertiser-ID collection and event metadata are all `false` in Info.plist
/// and AndroidManifest.xml), so nothing reaches Meta until [start] decides it
/// may:
/// - **iOS:** only once the user has allowed App Tracking Transparency. If
///   they deny it (or tracking is restricted), the SDK is never initialised
///   and every event is dropped: nothing is sent to Meta at all.
/// - **Android:** at [start] (after sign-in, from `Dashboard`).
///
/// Every method is fire-and-forget and never throws, like `AnalyticsService`:
/// ad attribution must not be able to break a screen. Only coarse values go
/// to Meta: never ids, phone numbers, names or other PII, and no user id.
class MetaAdsService {
  MetaAdsService._();

  static final MetaAdsService instance = MetaAdsService._();

  factory MetaAdsService() => instance;

  /// Test seam: replaces the native SDK + ATT when set.
  @visibleForTesting
  static MetaAdsBackend? backendOverride;

  /// Test seam: overrides `Platform.isIOS`.
  @visibleForTesting
  static bool? isIOSOverride;

  MetaAdsBackend get _backend => backendOverride ?? _NativeMetaAdsBackend();
  bool get _isIOS => isIOSOverride ?? (!kIsWeb && Platform.isIOS);

  Future<void>? _starting;
  bool _enabled = false;
  bool _decided = false;

  /// Events logged before [start] has settled (sign-up happens on the auth
  /// screen, before `Dashboard` calls [start]): sent once tracking is on,
  /// dropped if it never is.
  final List<Future<void> Function(MetaAdsBackend)> _pending = [];
  static const _maxPending = 20;

  /// Whether events are currently being sent to Meta.
  bool get isEnabled => _enabled;

  /// Asks for tracking consent where the OS requires it, then starts the SDK.
  /// Safe to call more than once; only the first call does anything.
  Future<void> start() => _starting ??= _start();

  Future<void> _start() async {
    final backend = _backend;
    try {
      if (_isIOS && !await backend.requestTrackingAuthorization()) return;
      await backend.initializeSdk();
      await backend.enableTracking();
      await backend.activateApp();
      _enabled = true;
    } catch (e) {
      debugPrint('Meta App Events start failed: $e');
    } finally {
      _decided = true;
      final queued = List.of(_pending);
      _pending.clear();
      if (_enabled) {
        for (final send in queued) {
          await _send(backend, send);
        }
      }
    }
  }

  /// Meta's standard "Complete Registration" event (new account created).
  Future<void> logCompletedRegistration(String method) =>
      _dispatch((b) => b.logCompletedRegistration(method));

  /// Meta's standard "Achieve Level" event.
  Future<void> logLevelAchieved(int? level) => _dispatch((b) => b.logEvent(
        'fb_mobile_level_achieved',
        {if (level != null) 'fb_level': level.toString()},
      ));

  /// Meta's standard "Complete Tutorial" event: onboarding finished.
  Future<void> logTutorialCompleted() => _dispatch((b) =>
      b.logEvent('fb_mobile_tutorial_completion', {'fb_success': '1'}));

  /// Meta's standard "View Content" event: a challenge was opened. No id.
  Future<void> logChallengeViewed() => _dispatch((b) =>
      b.logEvent('fb_mobile_content_view', {'fb_content_type': 'challenge'}));

  @visibleForTesting
  static const firstSubmissionKey = 'meta_first_challenge_submitted_sent';

  /// A challenge video was submitted: the custom `challenge_submitted` every
  /// time, for reporting, plus, the first time on this device, Meta's
  /// standard "Unlock Achievement" so campaigns can optimise for players who
  /// actually play (app campaigns can't optimise for custom events).
  Future<void> logChallengeSubmitted() async {
    await _dispatch((b) => b.logEvent('challenge_submitted', null));
    await _dispatch((b) async {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(firstSubmissionKey) == true) return;
      await b.logEvent('fb_mobile_achievement_unlocked',
          {'fb_description': 'first_challenge_submitted'});
      await prefs.setBool(firstSubmissionKey, true);
    });
  }

  Future<void> _dispatch(Future<void> Function(MetaAdsBackend) send) async {
    if (!_decided) {
      if (_pending.length < _maxPending) _pending.add(send);
      return;
    }
    if (_enabled) await _send(_backend, send);
  }

  Future<void> _send(
    MetaAdsBackend backend,
    Future<void> Function(MetaAdsBackend) send,
  ) async {
    try {
      await send(backend);
    } catch (e) {
      debugPrint('Meta App Events call failed: $e');
    }
  }

  @visibleForTesting
  void resetForTest() {
    _starting = null;
    _enabled = false;
    _decided = false;
    _pending.clear();
  }
}

/// The native calls [MetaAdsService] makes; faked in tests.
abstract class MetaAdsBackend {
  /// Shows the ATT prompt if the user hasn't answered it yet; true only when
  /// tracking is authorised.
  Future<bool> requestTrackingAuthorization();
  Future<void> initializeSdk();

  /// Turns on automatic install/launch logging and advertiser-ID collection.
  Future<void> enableTracking();
  Future<void> activateApp();
  Future<void> logCompletedRegistration(String method);
  Future<void> logEvent(String name, Map<String, Object>? params);
}

class _NativeMetaAdsBackend implements MetaAdsBackend {
  static final _fb = FacebookAppEvents();

  @override
  Future<bool> requestTrackingAuthorization() async {
    var status = await AppTrackingTransparency.trackingAuthorizationStatus;
    if (status == TrackingStatus.notDetermined) {
      status = await AppTrackingTransparency.requestTrackingAuthorization();
    }
    return status == TrackingStatus.authorized;
  }

  @override
  Future<void> initializeSdk() => _fb.initializeSdk();

  @override
  Future<void> enableTracking() async {
    await _fb.setAdvertiserIdCollectionEnabled(true);
    await _fb.setAutoLogAppEventsEnabled(true);
  }

  @override
  Future<void> activateApp() => _fb.activateApp();

  @override
  Future<void> logCompletedRegistration(String method) =>
      _fb.logCompletedRegistration(registrationMethod: method);

  @override
  Future<void> logEvent(String name, Map<String, Object>? params) =>
      _fb.logEvent(name: name, parameters: params);
}
