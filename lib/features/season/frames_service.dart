import 'package:flutter/foundation.dart';

import '../../core/services/api_client.dart';
import '../../shared/widgets/framed_avatar.dart';

/// One frame in the catalogue, for the player (`GET /cosmetics/frames`).
@immutable
class FrameItem {
  final String key;
  final String name;

  /// `free`, `advent` or `squad_winner`.
  final String unlock;
  final bool owned;
  final bool equipped;
  const FrameItem({required this.key, required this.name, required this.unlock, required this.owned, required this.equipped});

  factory FrameItem.fromJson(Map<String, dynamic> j) => FrameItem(
    key: j['key'] as String? ?? '',
    name: j['name'] as String? ?? AvatarFrames.nameOf(j['key'] as String? ?? ''),
    unlock: j['unlock'] as String? ?? 'free',
    owned: j['owned'] == true || j['unlock'] == 'free',
    equipped: j['equipped'] == true,
  );

  /// How a locked frame is won, in a few words.
  String get howToUnlock => switch (unlock) {
    'advent' => 'From the 12 Days',
    'squad_winner' => 'Win a squad season',
    _ => 'Free',
  };
}

@immutable
class FramesCatalogue {
  final List<FrameItem> frames;
  final String? equipped;
  const FramesCatalogue({this.frames = const [], this.equipped});

  /// The frames the app can draw, in the picker's order.
  List<FrameItem> get drawable {
    final byKey = {for (final f in frames) f.key: f};
    return [for (final k in AvatarFrames.all) if (byKey[k] != null) byKey[k]!];
  }
}

/// Equip / take off result: the frame now worn, or a plain error.
@immutable
class EquipResult {
  final bool ok;
  final String? equipped;
  final String? error;
  const EquipResult.ok(this.equipped) : ok = true, error = null;
  const EquipResult.failed(String this.error) : ok = false, equipped = null;
}

class FramesService {
  FramesService._();
  static final FramesService instance = FramesService._();

  /// The frame the signed-in player wears (from `GET /profile`'s `frame`, then every equip),
  /// so the profile header and the bottom bar's avatar follow a change at once.
  final ValueNotifier<String?> myFrame = ValueNotifier<String?>(null);

  void rememberFromProfile(Map<String, dynamic>? profile) {
    if (profile == null || !profile.containsKey('frame')) return;
    myFrame.value = AvatarFrames.known(profile['frame'] as String?);
  }

  Future<FramesCatalogue?> fetch() async {
    try {
      final res = await ApiClient().send('GET', '/cosmetics/frames');
      if (!res.ok || res.data is! Map) return null;
      final d = res.data as Map<String, dynamic>;
      final cat = FramesCatalogue(
        frames: [for (final f in (d['frames'] as List?) ?? const []) if (f is Map<String, dynamic>) FrameItem.fromJson(f)],
        equipped: d['equipped'] as String?,
      );
      if (d.containsKey('equipped')) myFrame.value = AvatarFrames.known(cat.equipped);
      return cat;
    } catch (_) {
      return null;
    }
  }

  /// Puts on [key], or takes the frame off when [key] is null.
  Future<EquipResult> equip(String? key) async {
    try {
      final res = await ApiClient().send('POST', '/cosmetics/frames/${key ?? 'none'}/equip');
      if (res.ok) {
        final eq = res.data is Map ? (res.data as Map)['equipped'] as String? : key;
        myFrame.value = AvatarFrames.known(eq);
        return EquipResult.ok(eq);
      }
      if (res.statusCode == 409) return const EquipResult.failed("You don't own that frame yet.");
      return EquipResult.failed(res.message);
    } catch (_) {
      return const EquipResult.failed("Couldn't reach the server. Try again in a sec.");
    }
  }
}
