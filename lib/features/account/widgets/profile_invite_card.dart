import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'profile_galaxy.dart';

/// "Invite your squad" (client, 30 Nov 2026): what you get, how it works in
/// three steps, your code to copy, one Invite button and what you've earned.
/// The reward is paid when a friend signs up with your code (backend
/// referral.service applyReferral), to both of you.
class InviteSquadCard extends StatelessWidget {
  final String code;
  final int perFriend;
  final int joined;
  final int earned;
  final VoidCallback onInvite;
  final VoidCallback? onViewFriends;

  const InviteSquadCard({
    super.key,
    required this.code,
    required this.perFriend,
    required this.joined,
    required this.earned,
    required this.onInvite,
    this.onViewFriends,
  });

  @override
  Widget build(BuildContext context) {
    Widget step(String n, String text, {bool last = false}) => Expanded(
      child: Column(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: last ? null : Colors.white.withValues(alpha: 0.14),
              gradient:
                  last
                      ? const LinearGradient(
                        colors: [galaxyMagenta, galaxyBlue],
                      )
                      : null,
            ),
            child: Text(
              n,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFE6DCFF),
              fontSize: 10,
              height: 1.25,
            ),
          ),
        ],
      ),
    );

    return Container(
      key: const Key('profile-invite-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: galaxyLilac.withValues(alpha: 0.4)),
        gradient: const LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [Color(0xFF3A1460), Color(0xFF140D2A), Color(0xFF15265C)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Client, 30 Nov 2026: the invite reward is a limited-time offer.
          Container(
            key: const Key('invite-limited-offer'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: const Color(0xFFF5C451),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFF5C451).withValues(alpha: 0.45),
                  blurRadius: 12,
                ),
              ],
            ),
            child: const Text(
              '⏳ LIMITED-TIME OFFER',
              style: TextStyle(
                color: Color(0xFF1A1200),
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const Text(
            'Invite friends, earn Aura',
            style: TextStyle(
              fontFamily: 'ClashDisplay',
              fontWeight: FontWeight.w600,
              fontSize: 18,
              wordSpacing: 4,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Get +$perFriend Aura for every friend who joins with your code.',
            style: const TextStyle(color: Color(0xFFE6DCFF), fontSize: 11.5),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              step('1', 'Share your\ncode'),
              step('2', 'Friend signs\nup with it'),
              step('✦', 'You get\n+$perFriend Aura', last: true),
            ],
          ),
          const SizedBox(height: 14),
          GestureDetector(
            key: const Key('invite-copy-code'),
            onTap: () {
              Clipboard.setData(ClipboardData(text: code));
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(
                    content: Text('Code copied — go share it 🤝'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: Colors.black.withValues(alpha: 0.35),
                border: Border.all(color: galaxyLilac.withValues(alpha: 0.55)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      code,
                      style: const TextStyle(
                        fontFamily: 'ClashDisplay',
                        fontWeight: FontWeight.w600,
                        fontSize: 18,
                        letterSpacing: 2.4,
                        wordSpacing: 4,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const Icon(Icons.copy_rounded, color: galaxyLilac, size: 16),
                  const SizedBox(width: 5),
                  const Text(
                    'Tap to copy',
                    style: TextStyle(color: galaxyLilac, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  key: const Key('invite-share'),
                  onTap: onInvite,
                  child: Container(
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: const LinearGradient(
                        colors: [galaxyMagenta, galaxyBlue],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: galaxyPurple.withValues(alpha: 0.5),
                          blurRadius: 18,
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.ios_share_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        SizedBox(width: 7),
                        Text(
                          'Invite friends',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                key: const Key('invite-friends-joined'),
                onTap: onViewFriends,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$joined joined',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '+$earned earned ›',
                      style: const TextStyle(
                        color: Color(0xFFE6DCFF),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
