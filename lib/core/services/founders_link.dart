// Founding Creator links (backend ADR 182): `aura-app-efae1.web.app/founders` and
// `/founders/CODE`. When the app is opened through one (or was installed from the page's Play
// Store button, which carries the code and source in the install referrer), the invite code and
// the source are kept until sign-up finishes, then sent with the invite code
// (`POST /referrals/apply` with `source`) or on their own (`POST /referrals/source`).
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';

class FoundersLink {
  FoundersLink._();

  static const sourceValue = 'founders_link';
  static const pendingCodeKey = 'pending_referral_code';
  static const pendingSourceKey = 'pending_signup_source';
  static const _referrerCheckedKey = 'install_referrer_checked_v1';
  static const _channel = MethodChannel('aura/install_referrer');

  static final _code = RegExp(r'^[A-Z0-9]{3,20}$');

  /// The invite code in `/founders/CODE`, upper-cased, or null for `/founders` or a bad code.
  static String? codeFrom(Uri uri) {
    final s = uri.pathSegments.where((p) => p.isNotEmpty).toList();
    if (s.isEmpty || s.first != 'founders' || s.length < 2) return null;
    final code = s[1].trim().toUpperCase();
    return _code.hasMatch(code) ? code : null;
  }

  static bool isFoundersLink(Uri uri) {
    final s = uri.pathSegments.where((p) => p.isNotEmpty).toList();
    return s.isNotEmpty && s.first == 'founders';
  }

  /// Keep the code (if any) and the source for a sign-up that hasn't finished yet.
  static Future<void> remember({String? code}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(pendingSourceKey, sourceValue);
    if (code != null && code.isNotEmpty) await prefs.setString(pendingCodeKey, code);
  }

  /// "utm_source=founders_link&code=AURA42" → ("founders_link", "AURA42").
  static ({String? source, String? code}) parseReferrer(String? referrer) {
    if (referrer == null || referrer.isEmpty) return (source: null, code: null);
    Map<String, String> q;
    try {
      q = Uri.splitQueryString(referrer);
    } catch (_) {
      return (source: null, code: null);
    }
    final source = q['utm_source'] == sourceValue ? sourceValue : null;
    final raw = (q['code'] ?? '').trim().toUpperCase();
    return (source: source, code: _code.hasMatch(raw) ? raw : null);
  }

  /// Once per install, on Android: read the Play install referrer and remember a Founders
  /// link's source and code. Does nothing elsewhere or on any failure.
  static Future<void> readInstallReferrerOnce({
    @visibleForTesting Future<String?> Function()? read,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_referrerCheckedKey) == true) return;
    await prefs.setBool(_referrerCheckedKey, true);
    if (read == null && (kIsWeb || defaultTargetPlatform != TargetPlatform.android)) return;
    String? referrer;
    try {
      // MainActivity always answers (null on any failure), so there is no timeout here.
      referrer = await (read ?? () => _channel.invokeMethod<String>('get'))();
    } catch (_) {
      return;
    }
    final r = parseReferrer(referrer);
    if (r.source == null) return;
    if (r.code != null && (prefs.getString(pendingCodeKey) ?? '').isEmpty) {
      await prefs.setString(pendingCodeKey, r.code!);
    }
    await prefs.setString(pendingSourceKey, r.source!);
  }

  /// The source waiting for sign-up, if any.
  static Future<String?> pendingSource() async =>
      (await SharedPreferences.getInstance()).getString(pendingSourceKey);

  static Future<void> clearPendingSource() async =>
      (await SharedPreferences.getInstance()).remove(pendingSourceKey);

  /// `POST /referrals/source` — fire-and-forget; true when the backend took it.
  static Future<bool> recordSource(String source) async {
    try {
      final res = await ApiClient().send('POST', '/referrals/source', body: {'source': source});
      return res.ok;
    } catch (_) {
      return false;
    }
  }
}
