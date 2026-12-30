import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/challenges_service.dart';

/// "4h 05m", "12m 30s": how long until [at]; never negative.
String timeUntil(DateTime at, {DateTime? now}) {
  final left = at.difference(now ?? DateTime.now());
  if (left.isNegative) return '0s';
  String two(int n) => n.toString().padLeft(2, '0');
  final h = left.inHours, m = left.inMinutes % 60, s = left.inSeconds % 60;
  return h > 0 ? '${h}h ${two(m)}m' : '${m}m ${two(s)}s';
}

/// Asks before a take is put up for scoring (client, 29 Dec 2026; backend ADR 201), saying how many
/// are left today and when they come back. With none left it only says so. True when the player
/// said yes. [allowance] is null when there is no limit, or the server couldn't say: the question
/// stays, and the server has the last word.
Future<bool> confirmScoring(BuildContext context, ScoringAllowance? allowance) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF14101F),
      barrierColor: Colors.black.withValues(alpha: .65),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _ScoringSheet(allowance),
    ) ??
    false;

class _ScoringSheet extends StatefulWidget {
  final ScoringAllowance? allowance;
  const _ScoringSheet(this.allowance);

  @override
  State<_ScoringSheet> createState() => _ScoringSheetState();
}

class _ScoringSheetState extends State<_ScoringSheet> {
  static const _purple = Color(0xFF7B2CBF);
  late final Timer _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _tick;
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.allowance;
    final none = a != null && a.left == 0;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              none ? "That's a wrap for today" : 'Is this the one? 👀',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.w700,
                fontFamily: 'ClashDisplay',
                wordSpacing: 4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              none
                  ? "You've put up all ${a.limit} videos for scoring today."
                  : a == null
                  ? 'Are you sure you want to put this up for scoring?'
                  : 'Are you sure you want to put this up for scoring? It uses 1 of your ${a.limit} for today.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.45),
            ),
            if (a != null) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .06),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Expanded(child: _fact('${a.left} of ${a.limit}', 'left today')),
                    Expanded(child: _fact(timeUntil(a.resetsAt), 'until ${a.limit} fresh ${a.limit == 1 ? 'try' : 'tries'}')),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('scoring-yes'),
              style: FilledButton.styleFrom(
                backgroundColor: _purple,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFamily: 'SpaceGrotesk'),
              ),
              onPressed: () => Navigator.pop(context, !none),
              child: Text(none ? 'Got it' : 'Yes, score it'),
            ),
            if (!none)
              TextButton(
                key: const Key('scoring-no'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white70,
                  minimumSize: const Size.fromHeight(48),
                  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk'),
                ),
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Not yet'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _fact(String value, String label) => Column(
    children: [
      Text(
        value,
        style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 3),
      ),
      const SizedBox(height: 2),
      Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 13)),
    ],
  );
}
