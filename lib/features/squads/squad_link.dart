import 'package:shared_preferences/shared_preferences.dart';

import 'squads_service.dart';

/// Squad invite links, `https://aura-app-efae1.web.app/s/CODE` (ADR 049). Opened with the app
/// signed in, they show the join sheet with the code filled in; signed out, the code waits
/// on the phone and the sheet opens on Home after sign-in.
class SquadLink {
  SquadLink._();

  static const _pendingKey = 'pending_squad_code';

  static bool isSquadLink(Uri uri) {
    final s = uri.pathSegments.where((p) => p.isNotEmpty).toList();
    return s.length >= 2 && s[0] == 's';
  }

  /// The code in [uri], normalised (`elf7k2q` → `ELF-7K2Q`), or null.
  static String? codeFrom(Uri uri) {
    final s = uri.pathSegments.where((p) => p.isNotEmpty).toList();
    if (s.length < 2 || s[0] != 's') return null;
    final code = SquadLimits.normaliseCode(Uri.decodeComponent(s[1]));
    return SquadLimits.codePattern.hasMatch(code) ? code : null;
  }

  static Future<void> remember(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pendingKey, code);
  }

  /// The code saved before sign-in, once (it is cleared).
  static Future<String?> takePending() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(_pendingKey);
      if (code != null) await prefs.remove(_pendingKey);
      return code;
    } catch (_) {
      return null;
    }
  }
}
