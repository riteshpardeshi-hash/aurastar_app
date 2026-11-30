import 'package:flutter/material.dart';

import '../../../core/services/creator_economy_service.dart';
import '../open_create_challenge.dart';

// Founder Creator (client, 30 Nov 2026; backend ADR 158): the first creators
// to build a real audience — among the first N approved creators, with M
// challenges of P+ players each — get a gold badge and their creator Aura
// multiplied. This screen shows the badge, or the path to it.

const _bg = Color(0xFF080810);
const _card = Color(0xFF12101E);
const _muted = Color(0xFF9A94B8);
const _gold = Color(0xFFF5C451);
const _green = Color(0xFF4ADE80);
const _magenta = Color(0xFFB62FD6);
const _blue = Color(0xFF2F7BFF);

class FounderCreatorScreen extends StatefulWidget {
  const FounderCreatorScreen({super.key});

  @override
  State<FounderCreatorScreen> createState() => _FounderCreatorScreenState();
}

class _FounderCreatorScreenState extends State<FounderCreatorScreen> {
  FounderStatus? _status;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final s = await CreatorEconomyService().fetchFounder();
      if (mounted) setState(() => _status = s);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  static String _x(num m) => m % 1 == 0 ? '${m.toInt()}' : m.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final s = _status;
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const Text(
                    'Founder Creator',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'ClashDisplay',
                      wordSpacing: 5,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child:
                  _failed
                      ? Center(
                        child: TextButton(
                          key: const Key('founder-retry'),
                          onPressed: _load,
                          child: const Text(
                            "Couldn't load — tap to try again",
                            style: TextStyle(color: _muted),
                          ),
                        ),
                      )
                      : s == null
                      ? const Center(
                        child: CircularProgressIndicator(color: _gold),
                      )
                      : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                        children: _body(s),
                      ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(FounderStatus s) {
    if (!s.enabled) {
      return [
        _hero(
          title: 'Founder Creators is paused',
          line: 'Check back soon — the crown is coming back 👑',
        ),
      ];
    }
    if (s.isFounder) {
      return [
        _hero(
          key: const Key('founder-earned'),
          title: "You're a Founder Creator 👑",
          line:
              'Every Aura you earn as a creator counts ×${_x(s.multiplier)}. Main character energy.',
        ),
        const SizedBox(height: 16),
        _challengeProgress(s),
      ];
    }
    final steps = s.challengesToGo;
    return [
      _hero(
        title: 'Become a Founder Creator',
        line:
            'For the first ${s.maxCreators} creators. Founders earn ×${_x(s.multiplier)} Aura on every player ✦',
        pill: '${s.spotsLeft} of ${s.maxCreators} spots left',
      ),
      const SizedBox(height: 18),
      const Text(
        'Your path to the crown',
        style: TextStyle(
          color: Colors.white,
          fontFamily: 'ClashDisplay',
          fontWeight: FontWeight.w600,
          fontSize: 17,
          wordSpacing: 4,
        ),
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          children: [
            _check(
              key: 'founder-step-join',
              done: s.joinedInTime,
              text: 'Join in the first ${s.maxCreators} creators',
              trailing: s.joinRank == null ? '' : '#${s.joinRank}',
            ),
            const SizedBox(height: 10),
            _check(
              key: 'founder-step-challenges',
              done: s.qualifyingChallenges >= s.minChallenges,
              text:
                  'Get ${s.minPlayersPerChallenge}+ players in ${s.minChallenges} challenges',
              trailing: '${s.qualifyingChallenges} / ${s.minChallenges}',
              progress:
                  s.minChallenges == 0
                      ? 0
                      : s.qualifyingChallenges / s.minChallenges,
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      if (!s.joinedInTime)
        const Text(
          'All founder spots went to earlier creators — keep farming, the Top Creators board is still yours to win 🏆',
          style: TextStyle(color: _muted, fontSize: 12.5),
        )
      else
        Text(
          '$steps more challenge${steps == 1 ? '' : 's'} to bring to ${s.minPlayersPerChallenge}+ players. Then every Aura you earn as a creator counts double.',
          key: const Key('founder-to-go'),
          style: const TextStyle(color: Colors.white, fontSize: 12.5),
        ),
      const SizedBox(height: 16),
      _challengeProgress(s),
      const SizedBox(height: 16),
      GestureDetector(
        key: const Key('founder-create'),
        onTap: () => openCreateChallenge(context),
        child: Container(
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: const LinearGradient(colors: [_magenta, _blue]),
          ),
          child: const Text(
            'Drop a challenge ✦',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ),
      ),
    ];
  }

  Widget _hero({
    Key? key,
    required String title,
    required String line,
    String? pill,
  }) => Container(
    key: key,
    padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: _gold.withValues(alpha: 0.55)),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          _gold.withValues(alpha: 0.22),
          const Color(0xFF7B2CBF).withValues(alpha: 0.18),
          _card,
        ],
      ),
    ),
    child: Column(
      children: [
        const Text('👑', style: TextStyle(fontSize: 48)),
        const SizedBox(height: 8),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _gold,
            fontFamily: 'ClashDisplay',
            fontWeight: FontWeight.w600,
            fontSize: 20,
            wordSpacing: 4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          line,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFFF3E6C4), fontSize: 12.5),
        ),
        if (pill != null) ...[
          const SizedBox(height: 10),
          Container(
            key: const Key('founder-spots'),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: _gold.withValues(alpha: 0.2),
            ),
            child: Text(
              pill,
              style: const TextStyle(
                color: _gold,
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _check({
    required String key,
    required bool done,
    required String text,
    String trailing = '',
    double? progress,
  }) => Column(
    key: Key(key),
    children: [
      Row(
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  done
                      ? _green.withValues(alpha: 0.2)
                      : Colors.white.withValues(alpha: 0.08),
            ),
            child: Icon(
              done ? Icons.check_rounded : Icons.circle_outlined,
              size: 13,
              color: done ? _green : _muted,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
          Text(trailing, style: const TextStyle(color: _muted, fontSize: 12)),
        ],
      ),
      if (progress != null)
        Padding(
          padding: const EdgeInsets.only(left: 29, top: 7),
          child: _bar(progress),
        ),
    ],
  );

  Widget _bar(double v) => ClipRRect(
    borderRadius: BorderRadius.circular(999),
    child: SizedBox(
      height: 6,
      child: Stack(
        children: [
          Container(color: Colors.white.withValues(alpha: 0.08)),
          FractionallySizedBox(
            widthFactor: v.clamp(0.0, 1.0),
            child: Container(
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.all(Radius.circular(999)),
                gradient: LinearGradient(colors: [_magenta, _blue]),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _challengeProgress(FounderStatus s) {
    if (s.challenges.isEmpty) {
      return const Text(
        'Your challenges will show up here with their player counts ✦',
        style: TextStyle(color: _muted, fontSize: 12.5),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Players per challenge',
          style: TextStyle(color: _muted, fontSize: 12, letterSpacing: 0.4),
        ),
        const SizedBox(height: 8),
        for (final c in s.challenges)
          Padding(
            key: Key('founder-challenge-${c.challengeId}'),
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        c.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    Text(
                      c.qualifies
                          ? '${c.players} ✓'
                          : '${c.players} / ${s.minPlayersPerChallenge}',
                      style: TextStyle(
                        color: c.qualifies ? _green : _muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                _bar(
                  s.minPlayersPerChallenge == 0
                      ? 0
                      : c.players / s.minPlayersPerChallenge,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
