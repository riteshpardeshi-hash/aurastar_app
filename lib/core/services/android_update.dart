import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';

/// Android's own in-app update (Google Play's flexible flow, Christmas edition): when the
/// version check says an update is recommended, Play downloads it in the background while the
/// player keeps playing, then we offer a restart. Force updates and iPhones keep our dialog.
///
/// Only works for installs from Play (a sideloaded or dev APK has no Play update), so
/// [startFlexible] reports whether it started and the caller falls back to the dialog.
class AndroidInAppUpdate {
  AndroidInAppUpdate._();

  @visibleForTesting
  static bool Function() isAndroid = () => !kIsWeb && Platform.isAndroid;

  @visibleForTesting
  static Future<AppUpdateInfo> Function() checkForUpdate = InAppUpdate.checkForUpdate;

  @visibleForTesting
  static Future<AppUpdateResult> Function() startFlexibleUpdate = InAppUpdate.startFlexibleUpdate;

  @visibleForTesting
  static Stream<InstallStatus> Function() installStatus = () => InAppUpdate.installUpdateListener;

  static StreamSubscription<InstallStatus>? _sub;

  /// Starts Play's flexible update; [onDownloaded] runs once it is ready to install (offer a
  /// restart that calls [completeUpdate]). Returns false when Play has no update for us (not
  /// Android, not from Play, nothing newer, or flexible updates not allowed), so the caller
  /// shows its own prompt instead.
  static Future<bool> startFlexible({required VoidCallback onDownloaded}) async {
    if (!isAndroid()) return false;
    try {
      final info = await checkForUpdate().timeout(const Duration(seconds: 8));
      if (info.updateAvailability != UpdateAvailability.updateAvailable || !info.flexibleUpdateAllowed) return false;
      await _sub?.cancel();
      _sub = installStatus().listen((s) {
        if (s == InstallStatus.downloaded) onDownloaded();
      });
      final r = await startFlexibleUpdate();
      // Declined in Play's sheet: it was offered our way, don't show a second prompt.
      return r == AppUpdateResult.success || r == AppUpdateResult.userDeniedUpdate;
    } catch (_) {
      return false;
    }
  }

  static Future<void> completeUpdate() async {
    try {
      await InAppUpdate.completeFlexibleUpdate();
    } catch (_) {}
  }
}
