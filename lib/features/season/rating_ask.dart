import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/api_client.dart';
import '../../core/services/auth_api_service.dart';
import 'season_service.dart';

/// Whether to ask for a store rating now (Christmas edition, ADR 049): right after a run or a
/// challenge award worth at least [minAura] (a proud moment), from an account at least
/// [minAccountAgeDays] old, and only if it was never asked before ([ratingPromptAt] null, kept
/// on the server so a reinstall or another phone doesn't ask again).
///
/// Store rules (Google Play, Apple): we only open the store's own sheet. No question of ours in
/// front of it ("Enjoying the app?"), no reward, no asking for a number of stars.
bool shouldAskForRating({
  required int aura,
  required int minAura,
  required DateTime? accountCreatedAt,
  required int minAccountAgeDays,
  required DateTime? ratingPromptAt,
  required DateTime now,
}) {
  if (ratingPromptAt != null) return false;
  if (aura < minAura) return false;
  if (accountCreatedAt == null) return false;
  return now.difference(accountCreatedAt) >= Duration(days: minAccountAgeDays);
}

class RatingAsk {
  RatingAsk._();

  static const _askedPref = 'rating.asked.v1';

  /// The store's sheet; tests swap it.
  @visibleForTesting
  static Future<void> Function() requestReview = () async {
    final review = InAppReview.instance;
    if (await review.isAvailable()) await review.requestReview();
  };

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  static bool _busy = false;

  /// After a result worth [aura]: asks once, if [shouldAskForRating] says so. The server is
  /// told first (`POST /profile/rating-prompt`), so even if the sheet fails it is never asked
  /// again; if that call fails, nothing is shown (it will be tried at the next proud moment).
  /// Returns whether the sheet was requested.
  static Future<bool> maybeAsk(int aura) async {
    final season = SeasonService.instance.config.value;
    if (_busy || aura < season.ratingMinAura) return false;
    _busy = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_askedPref) ?? false) return false;
      final profile = await AuthApiService().getProfile();
      if (profile == null) return false;
      final ask = shouldAskForRating(
        aura: aura,
        minAura: season.ratingMinAura,
        accountCreatedAt: DateTime.tryParse(profile['createdAt'] as String? ?? ''),
        minAccountAgeDays: season.ratingMinAccountAgeDays,
        ratingPromptAt: DateTime.tryParse(profile['ratingPromptAt'] as String? ?? ''),
        now: clock(),
      );
      if (!ask) {
        if (profile['ratingPromptAt'] != null) await prefs.setBool(_askedPref, true);
        return false;
      }
      final res = await ApiClient().send('POST', '/profile/rating-prompt');
      if (!res.ok) return false;
      await prefs.setBool(_askedPref, true);
      await requestReview();
      return true;
    } catch (_) {
      return false;
    } finally {
      _busy = false;
    }
  }
}
