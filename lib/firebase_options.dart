import 'package:aura_app/core/config/api_config.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) throw UnsupportedError('Web platform not configured.');
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return ApiConfig.isProduction ? android : androidDev;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError('Unsupported platform: $defaultTargetPlatform');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyB-lb81HJelY2OgRuFkZzy4cU8WIl9t9BA',
    appId: '1:25395482877:android:e94031b57d65c8ff7cee94',
    messagingSenderId: '25395482877',
    projectId: 'aura-arena-81e92',
    storageBucket: 'aura-arena-81e92.firebasestorage.app',
  );

  /// Dev builds (any other API_BASE_URL) report to their own Firebase project, so their
  /// installs and events never mix with the live app's (ADR 050). Must match
  /// android/app/google-services.dev.json, which the Gradle build picks by the same rule.
  static const FirebaseOptions androidDev = FirebaseOptions(
    apiKey: 'AIzaSyDVmwdSSseDJmzzlByIkxoVU_ntDHtBqv4', // gitleaks:allow (a client id shipped in every app, not a secret)
    appId: '1:811866690532:android:5ed7e17592eecf47beadf1',
    messagingSenderId: '811866690532',
    projectId: 'aura-app-efae1',
    storageBucket: 'aura-app-efae1.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDL0vr8SykzlmwC3SWacPWnrORJ4bhH6FE',
    appId: '1:25395482877:ios:8eaa36c354cd511b7cee94',
    messagingSenderId: '25395482877',
    projectId: 'aura-arena-81e92',
    storageBucket: 'aura-arena-81e92.firebasestorage.app',
    iosBundleId: 'com.onadsgroup.auraapp',
  );
}
