import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/core/services/challenges_service.dart';
import 'package:aura_app/features/challenges/models/challenge_type.dart';

void main() {
  group('ChallengeType', () {
    test('reads the API value, treating missing or unknown as Moves', () {
      expect(ChallengeType.fromApi('voice'), ChallengeType.voice);
      expect(ChallengeType.fromApi('performance'), ChallengeType.performance);
      expect(ChallengeType.fromApi('moves'), ChallengeType.moves);
      expect(ChallengeType.fromApi(null), ChallengeType.moves);
      expect(ChallengeType.fromApi('dance'), ChallengeType.moves);
      expect(ChallengeType.moves.hasVoice, isFalse);
      expect(ChallengeType.voice.hasVoice, isTrue);
      expect(ChallengeType.performance.hasVoice, isTrue);
    });
  });

  group('ChallengeSpec.fromChallenge', () {
    test('a performance challenge from the API', () {
      final spec = ChallengeSpec.fromChallenge(
        normaliseChallenge({
          '_id': 'c1',
          'challengeType': 'performance',
          'voiceKind': 'song',
          'lyrics': 'Line one\n\n  Line two  \r\nLine three',
          'voiceWeight': 60,
          'referenceAudio': {'bpm': 118, 'durationSeconds': 31.5},
        }),
      );
      expect(spec.type, ChallengeType.performance);
      expect(spec.lyrics, ['Line one', 'Line two', 'Line three']);
      expect(spec.voiceWeight, 60);
      expect(spec.beatBpm, 118);
      expect(spec.referenceSeconds, 31.5);
      expect(spec.verb, 'sing');
    });

    test('a tongue twister', () {
      final spec = ChallengeSpec.fromChallenge(
        normaliseChallenge({
          'challengeType': 'voice',
          'voiceKind': 'tongue_twister',
          'lyrics': 'She sells sea shells',
        }),
      );
      expect(spec.isTongueTwister, isTrue);
      expect(spec.wordsLabel, 'words');
      expect(spec.verb, 'say it');
    });

    test('an old challenge with no type is Moves with no lyrics', () {
      final spec = ChallengeSpec.fromChallenge(
        normaliseChallenge({'_id': 'old'}),
      );
      expect(spec.type, ChallengeType.moves);
      expect(spec.lyrics, isEmpty);
      expect(spec.beatBpm, isNull);
      expect(spec.voiceWeight, 50);
    });
  });

  group('lyricsLineAt', () {
    const total = Duration(seconds: 30);
    test('shares the take evenly between the lines', () {
      expect(lyricsLineAt(Duration.zero, total, 3), 0);
      expect(lyricsLineAt(const Duration(seconds: 9), total, 3), 0);
      expect(lyricsLineAt(const Duration(seconds: 10), total, 3), 1);
      expect(lyricsLineAt(const Duration(seconds: 25), total, 3), 2);
    });
    test('keeps the last line up past the end, and copes with odd input', () {
      expect(lyricsLineAt(const Duration(seconds: 45), total, 3), 2);
      expect(lyricsLineAt(const Duration(seconds: 5), Duration.zero, 3), 0);
      expect(lyricsLineAt(const Duration(seconds: 5), total, 1), 0);
    });
  });
}
