import 'package:aura_app/core/services/analytics_service.dart';
import 'package:aura_app/core/services/meta_ads_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records every native call instead of talking to Meta / ATT.
class _FakeBackend implements MetaAdsBackend {
  _FakeBackend({this.attAllowed = true, this.failInit = false});

  final bool attAllowed;
  final bool failInit;
  final calls = <String>[];

  @override
  Future<bool> requestTrackingAuthorization() async {
    calls.add('att');
    return attAllowed;
  }

  @override
  Future<void> initializeSdk() async {
    calls.add('init');
    if (failInit) throw Exception('no sdk');
  }

  @override
  Future<void> enableTracking() async => calls.add('enableTracking');

  @override
  Future<void> activateApp() async => calls.add('activateApp');

  @override
  Future<void> logCompletedRegistration(String method) async =>
      calls.add('registration:$method');

  @override
  Future<void> logEvent(String name, Map<String, Object>? params) async =>
      calls.add(params == null || params.isEmpty ? name : '$name$params');
}

void main() {
  late _FakeBackend backend;

  void useBackend(_FakeBackend b, {required bool iOS}) {
    backend = b;
    MetaAdsService.backendOverride = b;
    MetaAdsService.isIOSOverride = iOS;
  }

  setUp(() {
    MetaAdsService().resetForTest();
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() {
    MetaAdsService.backendOverride = null;
    MetaAdsService.isIOSOverride = null;
    AnalyticsService.sink = null;
  });

  group('iOS', () {
    test('ATT allowed: starts the SDK, then sends events', () async {
      useBackend(_FakeBackend(attAllowed: true), iOS: true);
      await MetaAdsService().start();
      await MetaAdsService().logChallengeSubmitted();

      expect(MetaAdsService().isEnabled, isTrue);
      expect(backend.calls, [
        'att',
        'init',
        'enableTracking',
        'activateApp',
        'challenge_submitted',
        'fb_mobile_achievement_unlocked{fb_description: first_challenge_submitted}',
      ]);
    });

    test('ATT denied: the SDK is never started and nothing is sent', () async {
      useBackend(_FakeBackend(attAllowed: false), iOS: true);
      await MetaAdsService().logCompletedRegistration('phone'); // queued
      await MetaAdsService().start();
      await MetaAdsService().logLevelAchieved(3);

      expect(MetaAdsService().isEnabled, isFalse);
      expect(backend.calls, ['att']);
    });
  });

  group('Android', () {
    test('no ATT prompt; starts the SDK', () async {
      useBackend(_FakeBackend(), iOS: false);
      await MetaAdsService().start();

      expect(backend.calls, ['init', 'enableTracking', 'activateApp']);
    });

    test('SDK failing to start leaves Meta off without throwing', () async {
      useBackend(_FakeBackend(failInit: true), iOS: false);
      await MetaAdsService().start();
      await MetaAdsService().logChallengeSubmitted();

      expect(MetaAdsService().isEnabled, isFalse);
      expect(backend.calls, ['init']);
    });
  });

  test('a sign-up logged before start() is sent once tracking is on', () async {
    useBackend(_FakeBackend(), iOS: true);
    await MetaAdsService().logCompletedRegistration('google');
    expect(backend.calls, isEmpty);

    await MetaAdsService().start();
    expect(backend.calls.last, 'registration:google');
  });

  test('start() runs only once', () async {
    useBackend(_FakeBackend(), iOS: true);
    await Future.wait([MetaAdsService().start(), MetaAdsService().start()]);
    await MetaAdsService().start();

    expect(backend.calls.where((c) => c == 'att'), hasLength(1));
    expect(backend.calls.where((c) => c == 'init'), hasLength(1));
  });

  group('first challenge submitted (Unlock Achievement)', () {
    test('sent once per device; challenge_submitted every time', () async {
      useBackend(_FakeBackend(), iOS: false);
      await MetaAdsService().start();
      await MetaAdsService().logChallengeSubmitted();
      await MetaAdsService().logChallengeSubmitted();

      expect(backend.calls.skip(3), [
        'challenge_submitted',
        'fb_mobile_achievement_unlocked{fb_description: first_challenge_submitted}',
        'challenge_submitted',
      ]);
    });

    test('not marked as sent while Meta is off, so it goes once allowed',
        () async {
      useBackend(_FakeBackend(attAllowed: false), iOS: true);
      await MetaAdsService().start();
      await MetaAdsService().logChallengeSubmitted();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(MetaAdsService.firstSubmissionKey), isNull);
    });

    test('a device that already sent it never sends it again', () async {
      SharedPreferences.setMockInitialValues(
          {MetaAdsService.firstSubmissionKey: true});
      useBackend(_FakeBackend(), iOS: false);
      await MetaAdsService().start();
      await MetaAdsService().logChallengeSubmitted();

      expect(backend.calls.skip(3), ['challenge_submitted']);
    });
  });

  test('AnalyticsService forwards exactly the ad events to Meta, without ids',
      () async {
    useBackend(_FakeBackend(), iOS: false);
    AnalyticsService.sink = (_, __) {};
    await MetaAdsService().start();

    await AnalyticsService().logSignUp('phone');
    await AnalyticsService().logOnboardingStep('profile', 1); // not forwarded
    await AnalyticsService().logOnboardingStep('interests', 3);
    await AnalyticsService().logChallengeView('challenge-123', source: 'home');
    await AnalyticsService().logLevelUp(toLevel: 4);
    await AnalyticsService().logSubmissionUploaded('challenge-123');
    await AnalyticsService().logLogin('phone'); // not forwarded
    await AnalyticsService().logSearch('dance', results: 3); // not forwarded
    // The forwarding is fire-and-forget: let it finish.
    await pumpEventQueue();

    expect(backend.calls.skip(3), [
      'registration:phone',
      'fb_mobile_tutorial_completion{fb_success: 1}',
      'fb_mobile_content_view{fb_content_type: challenge}',
      'fb_mobile_level_achieved{fb_level: 4}',
      'challenge_submitted',
      'fb_mobile_achievement_unlocked{fb_description: first_challenge_submitted}',
    ]);
    expect(backend.calls.join(), isNot(contains('challenge-123')));
  });
}
