import 'dart:convert';
import 'dart:io';

import 'package:aura_app/core/config/api_config.dart';
import 'package:aura_app/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter_test/flutter_test.dart';

// Dev and live builds report to different Firebase projects (ADR 050). The choice is made twice,
// in Dart and in Gradle, so these keep the two in step.
void main() {
  void expectMatches(FirebaseOptions options, String file) {
    final json = jsonDecode(File('android/app/$file').readAsStringSync()) as Map<String, dynamic>;
    final client = (json['client'] as List).single as Map<String, dynamic>;
    expect(options.projectId, json['project_info']['project_id']);
    expect(options.messagingSenderId, json['project_info']['project_number']);
    expect(options.storageBucket, json['project_info']['storage_bucket']);
    expect(options.appId, client['client_info']['mobilesdk_app_id']);
    expect(options.apiKey, (client['api_key'] as List).first['current_key']);
  }

  test('live options match google-services.json', () {
    expectMatches(DefaultFirebaseOptions.android, 'google-services.json');
  });

  test('dev options match google-services.dev.json, in another project', () {
    expectMatches(DefaultFirebaseOptions.androidDev, 'google-services.dev.json');
    expect(DefaultFirebaseOptions.androidDev.projectId,
        isNot(DefaultFirebaseOptions.android.projectId));
  });

  test('a build with no API override is a live build', () {
    expect(ApiConfig.isProduction, isTrue);
    expect(DefaultFirebaseOptions.currentPlatform.projectId, 'aura-arena-81e92');
  });

  test('Gradle compares with the same live address', () {
    expect(File('android/app/build.gradle.kts').readAsStringSync(),
        contains('apiBaseUrl != "${ApiConfig.production}"'));
  });
}
