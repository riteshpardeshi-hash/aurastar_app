import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';

/// The score's parts for a Voice or Performance take (backend ADR 171): one bar
/// per category (grouped Moves / Voice on a performance) and the noise
/// deduction. Shown on the result screen under the AI score; empty for a Moves
/// take, which keeps its sentence-style analysis only.
class ScoreBreakdown extends StatelessWidget {
  const ScoreBreakdown({super.key, required this.submission});

  final Map<String, dynamic> submission;

  /// Only voice / performance submissions carry an audio analysis.
  static bool appliesTo(Map<String, dynamic>? submission) =>
      submission != null &&
      submission['audioAnalysis'] is Map &&
      submission['categoryScores'] is List &&
      (submission['categoryScores'] as List).isNotEmpty;

  static const _moves = Color(0xFF48D7FF);
  static const _voice = Color(0xFFFF62B7);

  @override
  Widget build(BuildContext context) {
    final cats =
        (submission['categoryScores'] as List)
            .whereType<Map>()
            .map((c) => Map<String, dynamic>.from(c))
            .toList();
    final audio = Map<String, dynamic>.from(submission['audioAnalysis'] as Map);
    final noise = (audio['noisePenalty'] as num?)?.toDouble() ?? 0;
    final snr = (audio['snrDb'] as num?)?.toDouble();
    final grouped = cats.any((c) => c['group'] != null);

    final rows = <Widget>[];
    void group(String? key, String title, Color color, num? score) {
      final mine =
          cats.where((c) => grouped ? c['group'] == key : true).toList();
      if (mine.isEmpty) return;
      if (grouped) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Text(
              score == null ? title : '$title · ${score.round()}/100',
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        );
      }
      for (final c in mine) {
        rows.add(
          _Bar(
            name: c['name'] as String? ?? '',
            score: (c['score'] as num?)?.toDouble() ?? 0,
            max: (c['maxScore'] as num?)?.toDouble() ?? 1,
            color: color,
          ),
        );
      }
    }

    if (grouped) {
      group('moves', 'MOVES', _moves, submission['moveScore'] as num?);
      group('voice', 'VOICE', _voice, submission['voiceScore'] as num?);
    } else {
      group(null, 'VOICE', _voice, null);
    }

    return Container(
      key: const Key('score-breakdown'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ...rows,
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  noise > 0
                      ? '🔊 Background noise${snr != null ? ' (${snr.round()} dB)' : ''}'
                      : '🤫 Clean audio, no noise deduction',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12.5,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              if (noise > 0)
                Text(
                  '−${noise.toStringAsFixed(noise % 1 == 0 ? 0 : 1)}',
                  key: const Key('score-noise'),
                  style: const TextStyle(
                    color: Color(0xFFFF6B78),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    decoration: TextDecoration.none,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.name,
    required this.score,
    required this.max,
    required this.color,
  });

  final String name;
  final double score;
  final double max;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            Text(
              '${score.round()} / ${max.round()}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: max > 0 ? (score / max).clamp(0.0, 1.0) : 0,
            minHeight: 6,
            color: color,
            backgroundColor: Colors.white.withValues(alpha: 0.1),
          ),
        ),
      ],
    ),
  );
}
