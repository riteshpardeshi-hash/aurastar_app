import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';

/// Feature switches an admin controls (backend `GET /app/config`).
///
/// [couponsEnabled] is the coupons on/off switch (backend ADR 119). When it's false the
/// backend gives out, lists and accepts claims for no coupons, and the app hides every
/// coupon screen and entry point — listen to it with a `ValueListenableBuilder`.
///
/// The last value is remembered across launches so a cold start while coupons are off
/// doesn't flash coupon UI before the first fetch returns. If the fetch fails the last
/// known value stays. A fresh install starts with coupons OFF until the server says
/// they're on, so no coupon UI can appear before the setting is known (App Review 3.1.1).
class AppConfigService {
  AppConfigService._();
  static final AppConfigService instance = AppConfigService._();

  static const _prefsKey = 'app_config.coupons_enabled';

  final ValueNotifier<bool> couponsEnabled = ValueNotifier<bool>(false);

  // Creator economy (backend ADR 158). The Creators tab of Aura Farmers and the
  // Founder Creator badge show unless an admin switched them off.
  static const _creatorsKey = 'app_config.creator_leaderboard';
  static const _foundersKey = 'app_config.founder_creators';
  final ValueNotifier<bool> creatorLeaderboard = ValueNotifier<bool>(true);
  final ValueNotifier<bool> founderCreators = ValueNotifier<bool>(true);

  /// Aura a creator earns per new player in each challenge (0 when off), and
  /// the Founder multiplier — for "how you earn Aura" copy.
  int auraPerPlayer = 1;
  num founderMultiplier = 2;

  /// Restores the remembered value, then fetches the current one.
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_prefsKey);
      if (saved != null) couponsEnabled.value = saved;
      creatorLeaderboard.value = prefs.getBool(_creatorsKey) ?? true;
      founderCreators.value = prefs.getBool(_foundersKey) ?? true;
    } catch (_) {}
    await refresh();
  }

  /// Fetches the current switches. Never throws.
  Future<void> refresh() async {
    try {
      final res = await ApiClient().get('/app/config');
      final data = res['data'];
      final features = data is Map ? data['features'] : null;
      final coupons = features is Map ? features['coupons'] : null;
      if (res['status'] != 'success' || coupons is! bool) return;
      couponsEnabled.value = coupons;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, coupons);

      final creators = features is Map ? features['creatorLeaderboard'] : null;
      final founders = features is Map ? features['founderCreators'] : null;
      if (creators is bool) {
        creatorLeaderboard.value = creators;
        await prefs.setBool(_creatorsKey, creators);
      }
      if (founders is bool) {
        founderCreators.value = founders;
        await prefs.setBool(_foundersKey, founders);
      }
      final economy = data is Map ? data['creatorEconomy'] : null;
      if (economy is Map) {
        auraPerPlayer =
            (economy['auraPerPlayer'] as num?)?.toInt() ?? auraPerPlayer;
        founderMultiplier =
            (economy['founderMultiplier'] as num?) ?? founderMultiplier;
      }
    } catch (_) {}
  }
}
