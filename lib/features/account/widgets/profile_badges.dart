import 'package:flutter/material.dart';

import '../../../core/services/badges_service.dart';
import '../../../shared/theme/app_colors.dart';
import 'profile_galaxy.dart';

/// A hexagon badge: glowing purple → blue when earned, grey with a progress
/// bar when still locked.
class BadgeHex extends StatelessWidget {
  final ProfileBadge badge;
  final double size;
  final bool showProgress;

  const BadgeHex({
    super.key,
    required this.badge,
    this.size = 54,
    this.showProgress = true,
  });

  @override
  Widget build(BuildContext context) {
    final on = badge.unlocked;
    return Column(
      key: Key('badge-${badge.type}'),
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipPath(
          clipper: _HexClipper(),
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient:
                  on
                      ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [galaxyLilac, Color(0xFF9B4DCA), galaxyBlue],
                      )
                      : const LinearGradient(
                        colors: [Color(0xFF2A2440), Color(0xFF16131F)],
                      ),
            ),
            child: Opacity(
              opacity: on ? 1 : 0.45,
              child: Text(badge.emoji, style: TextStyle(fontSize: size * 0.4)),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          badge.title,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: on ? Colors.white : AppColors.textMuted,
            fontSize: 10,
            height: 1.2,
            fontWeight: on ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        const SizedBox(height: 3),
        if (on)
          Text(
            '+${badge.auraEarned} ✓',
            style: const TextStyle(
              color: galaxyLilac,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          )
        else if (showProgress) ...[
          Container(
            width: size - 12,
            height: 3,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(3),
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: badge.progress,
              child: Container(
                decoration: BoxDecoration(
                  color: galaxyLilac,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${badge.current}/${badge.target}',
            style: const TextStyle(color: AppColors.textFaint, fontSize: 9),
          ),
          // What the badge pays, so a locked badge shows what's at stake.
          if (badge.auraEarned > 0)
            Text(
              '+${badge.auraEarned} Aura',
              key: Key('badge-reward-${badge.title}'),
              style: TextStyle(
                color: galaxyLilac.withValues(alpha: 0.85),
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ],
    );
  }
}

class _HexClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) =>
      Path()
        ..moveTo(s.width * 0.5, 0)
        ..lineTo(s.width * 0.93, s.height * 0.25)
        ..lineTo(s.width * 0.93, s.height * 0.75)
        ..lineTo(s.width * 0.5, s.height)
        ..lineTo(s.width * 0.07, s.height * 0.75)
        ..lineTo(s.width * 0.07, s.height * 0.25)
        ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> old) => false;
}

/// The four badges the profile shows: earned ones first (newest goal first),
/// then the locked ones you're closest to.
List<ProfileBadge> previewBadges(List<ProfileBadge> all) {
  final earned = all.where((b) => b.unlocked).toList();
  final locked =
      all.where((b) => !b.unlocked).toList()
        ..sort((a, b) => b.progress.compareTo(a.progress));
  return [...earned, ...locked].take(4).toList();
}

/// The next badge to aim for: the locked one you're closest to.
ProfileBadge? nextBadge(List<ProfileBadge> all) {
  final locked =
      all.where((b) => !b.unlocked).toList()
        ..sort((a, b) => b.progress.compareTo(a.progress));
  return locked.isEmpty ? null : locked.first;
}

/// Every badge, grouped (opened from "See all").
Future<void> showAllBadgesSheet(
  BuildContext context,
  List<ProfileBadge> badges, {
  int? auraPerFriend,
}) {
  Widget group(String title, String hint, String key) {
    final list = badges.where((b) => b.group == key).toList();
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Text(
          title,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 11,
            letterSpacing: 1.6,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          hint,
          style: const TextStyle(color: AppColors.textFaint, fontSize: 11),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 12,
          children: [
            for (final b in list)
              SizedBox(width: 72, child: BadgeHex(badge: b)),
          ],
        ),
      ],
    );
  }

  final next = nextBadge(badges);
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF110D22),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder:
        (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Your badges 🏅',
                    style: TextStyle(
                      fontFamily: 'ClashDisplay',
                      fontWeight: FontWeight.w600,
                      fontSize: 22,
                      wordSpacing: 4.8,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Hit a goal, earn a badge — each one drops bonus Aura on you.',
                    style: TextStyle(
                      color: AppColors.textMuted.withValues(alpha: 0.9),
                      fontSize: 12.5,
                    ),
                  ),
                  group(
                    'CHALLENGES',
                    'Post challenge videos to unlock these.',
                    'challenges',
                  ),
                  // How much a referral is worth (client, 18 Dec 2026: "how many bonus auras
                  // for referrals that are accepted?"): the per-friend Aura, then each badge's.
                  group(
                    'SQUAD',
                    auraPerFriend != null && auraPerFriend > 0
                        ? 'Every friend who joins with your invite code gets you +$auraPerFriend Aura, and these badges add more.'
                        : 'Friends who join with your invite code count here.',
                    'squad',
                  ),
                  if (next != null) ...[
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: galaxyPurple.withValues(alpha: 0.18),
                        border: Border.all(
                          color: galaxyLilac.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        'Next up: ${next.title} — ${next.target - next.current} to go · +${next.auraEarned} Aura',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
  );
}
