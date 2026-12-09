/// What a challenge tests, and so how it's shown and recorded (backend ADR 171,
/// approved by the client on 8 Dec 2026):
///  - [moves]: video only. The ghost overlay, and the song plays out loud while
///    recording so people can dance on the beat (only the moves are scored).
///  - [voice]: audio only. Listen first; while recording nothing plays and the
///    lyrics scroll like a teleprompter, so the mic hears only the player.
///  - [performance]: both. Listen first; while recording nothing plays, with a
///    muted ghost, a lyrics strip and a beat light to keep time.
enum ChallengeType {
  moves('🕺', 'Moves'),
  voice('🎤', 'Voice'),
  performance('🎭', 'Performance');

  const ChallengeType(this.emoji, this.label);
  final String emoji;
  final String label;

  static ChallengeType fromApi(Object? value) => switch (value) {
    'voice' => ChallengeType.voice,
    'performance' => ChallengeType.performance,
    _ => ChallengeType.moves,
  };

  /// Voice and performance takes are recorded from the lyrics with nothing playing.
  bool get hasVoice => this != ChallengeType.moves;
}

/// Everything the listen and record screens need to know about a challenge's type.
class ChallengeSpec {
  const ChallengeSpec({
    this.type = ChallengeType.moves,
    this.isTongueTwister = false,
    this.lyrics = const [],
    this.voiceWeight = 50,
    this.beatBpm,
    this.referenceSeconds,
  });

  final ChallengeType type;
  final bool isTongueTwister;

  /// The words to sing or say, one entry per line on screen (blank lines dropped).
  final List<String> lyrics;

  /// Performance only: the voice's share of the score, in percent.
  final int voiceWeight;

  /// The reference song's tempo, for the beat light (null: no steady beat).
  final int? beatBpm;

  /// The reference's length, as the server measured it (null: not yet).
  final double? referenceSeconds;

  static const moves = ChallengeSpec();

  /// From a challenge normalised by `normaliseChallenge`.
  factory ChallengeSpec.fromChallenge(Map<String, dynamic> c) => ChallengeSpec(
    type: ChallengeType.fromApi(c['challengeType']),
    isTongueTwister: c['voiceKind'] == 'tongue_twister',
    lyrics: splitLyrics(c['lyrics'] as String? ?? ''),
    voiceWeight: (c['voiceWeight'] as num?)?.toInt() ?? 50,
    beatBpm: (c['beatBpm'] as num?)?.toInt(),
    referenceSeconds: (c['referenceSeconds'] as num?)?.toDouble(),
  );

  /// What the player is asked to do, for buttons and hints.
  String get verb => isTongueTwister ? 'say it' : 'sing';
  String get wordsLabel => isTongueTwister ? 'words' : 'lyrics';
}

/// One line per row, trimmed, blank rows dropped.
List<String> splitLyrics(String text) =>
    text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

/// Which lyrics line should be showing [elapsed] into a take of [total]: the
/// lines share the take evenly, and the last one stays up until the end.
int lyricsLineAt(Duration elapsed, Duration total, int lineCount) {
  if (lineCount <= 1 || total <= Duration.zero) return 0;
  final per = total.inMilliseconds / lineCount;
  final i = (elapsed.inMilliseconds / per).floor();
  return i.clamp(0, lineCount - 1);
}
