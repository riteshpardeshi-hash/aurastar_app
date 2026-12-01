import 'package:flutter/material.dart';

import '../open_create_challenge.dart';

/// The one "create a challenge" button, the same everywhere (client, 30 Nov
/// 2026): a round purple → blue gradient + with a soft glow, first used on
/// Creator HQ. Opens the same create flow wherever it's tapped; [onCreated]
/// runs after a challenge was actually created (e.g. to refresh a list).
class CreateChallengeFab extends StatelessWidget {
  final VoidCallback? onCreated;

  const CreateChallengeFab({super.key, this.onCreated});

  static const _magenta = Color(0xFFB62FD6);
  static const _blue = Color(0xFF2F7BFF);
  static const _purple = Color(0xFF7B2CBF);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Create challenge',
      child: GestureDetector(
        key: const Key('create-challenge-fab'),
        onTap: () async {
          if (await openCreateChallenge(context)) onCreated?.call();
        },
        child: Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_magenta, _blue],
            ),
            boxShadow: [
              BoxShadow(
                color: _purple.withValues(alpha: 0.6),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Icon(Icons.add_rounded, color: Colors.white, size: 32),
        ),
      ),
    );
  }
}
