import 'dart:convert';

/// What our play page (`/play.html`, admin repo) tells the app on the `AuraGame` channel.
sealed class BrandGameMessage {
  const BrandGameMessage();

  /// Null for anything but the four documented messages, well formed.
  static BrandGameMessage? parse(String raw) {
    if (raw.length > 4096) return null;
    final Object? d;
    try {
      d = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    return switch (d) {
      {'type': 'ready'} => const BrandGameReady(),
      {'type': 'started'} => const BrandGameStarted(),
      {'type': 'finish', 'score': final int score, 'durationMs': final int ms} when score >= 0 && score <= 100 && ms >= 0 =>
        BrandGameFinished(score),
      {'type': 'error', 'message': final String message} => BrandGameError(message),
      _ => null,
    };
  }
}

class BrandGameReady extends BrandGameMessage {
  const BrandGameReady();
}

class BrandGameStarted extends BrandGameMessage {
  const BrandGameStarted();
}

class BrandGameFinished extends BrandGameMessage {
  /// Out of 100.
  final int score;
  const BrandGameFinished(this.score);
}

class BrandGameError extends BrandGameMessage {
  final String message;
  const BrandGameError(this.message);
}

/// The only address the WebView may open: [page] itself, over https.
bool isBrandGamePage(String url, Uri page) => page.isScheme('https') && Uri.tryParse(url) == page;

/// The script that hands a game to the page, from the server's `GET /games/brand/:id` data; null
/// when there is no game in it. Only the spec and the photos go in: never a token or anything
/// about the player.
String? brandGameLoadScript(Object? data) {
  if (data is! Map || data['spec'] is! Map) return null;
  final photos = data['photos'];
  final source = jsonEncode({
    'spec': data['spec'],
    // The spec names photos by position, so an unusable one stays, empty (the page shows its emoji).
    'photos': [
      for (final p in photos is List ? photos : const [])
        p is String && p.startsWith('https://') ? p : '',
    ],
  });
  // JSON allows these two line breaks inside text; JavaScript before 2019 doesn't.
  final script = source.replaceAll(String.fromCharCode(0x2028), r'\u2028').replaceAll(String.fromCharCode(0x2029), r'\u2029');
  return 'window.auraGame.load($script)';
}
