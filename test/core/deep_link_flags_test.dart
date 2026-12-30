import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// app_links opens our links. With Flutter's own link handling on (its default), Flutter also pushed
// the link as a named route we don't have: "Null check operator used on a null value" in
// _onUnknownRoute, reported as a crash for every link opened (Firebase, 29 Dec 2026).
void main() {
  test("Flutter's own link handling is off on Android and iOS", () {
    // Read from the activity only: outside it the setting does nothing.
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(
      manifest.substring(manifest.indexOf('<activity'), manifest.indexOf('</activity>')),
      matches(RegExp(r'android:name="flutter_deeplinking_enabled"\s+android:value="false"')),
    );
    expect(
      File('ios/Runner/Info.plist').readAsStringSync(),
      matches(RegExp(r'<key>FlutterDeepLinkingEnabled</key>\s*<false/>')),
    );
  });
}
