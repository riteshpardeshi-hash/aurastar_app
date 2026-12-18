import 'package:flutter/material.dart';

/// "What's new" after the app updates, shown once (the notes come from Firestore
/// `appConfig/version` → `whatsNew`, written for one build in `whatsNewBuild`).
Future<void> showWhatsNewSheet(BuildContext context, List<String> notes) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF100A20),
    barrierColor: Colors.black.withValues(alpha: .6),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => WhatsNewSheet(notes: notes),
  );
}

class WhatsNewSheet extends StatelessWidget {
  final List<String> notes;
  const WhatsNewSheet({super.key, required this.notes});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'You\'re on the new update ✦',
              key: Key('whats-new-title'),
              style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 4),
            ),
            const SizedBox(height: 4),
            const Text(
              'Here\'s what just dropped:',
              style: TextStyle(color: Color(0xFFB9B2D0), fontSize: 14, fontFamily: 'SpaceGrotesk'),
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .45),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final n in notes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Text('✦', style: TextStyle(color: Color(0xFFA78BFA), fontSize: 14)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                n,
                                style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.35, fontFamily: 'SpaceGrotesk'),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                key: const Key('whats-new-close'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF7B2CBF),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Bet, let\'s go',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700, fontFamily: 'SpaceGrotesk')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
