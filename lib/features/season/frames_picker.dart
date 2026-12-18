import 'package:flutter/material.dart';

import '../../shared/widgets/framed_avatar.dart';
import '../arcade/pop/pop_palette.dart';
import 'festive_ui.dart';
import 'frames_service.dart';

/// The Christmas frames picker (ADR 049): every frame, owned ones tappable to wear (tap the one
/// you wear to take it off), locked ones saying how to win them. On the profile and in a sheet
/// from Home's "Xmas frame" tile.
class FramesPicker extends StatefulWidget {
  /// The picker's own surface; null follows the phone's mode.
  final PopPalette? palette;
  const FramesPicker({super.key, this.palette});

  @override
  State<FramesPicker> createState() => _FramesPickerState();
}

class _FramesPickerState extends State<FramesPicker> {
  FramesCatalogue? _cat;
  bool _failed = false;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await FramesService.instance.fetch();
    if (!mounted) return;
    setState(() {
      _cat = c;
      _failed = c == null;
    });
  }

  Future<void> _tap(FrameItem f) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (!f.owned) {
      xmasSnack(messenger, '${f.name}: ${f.howToUnlock.toLowerCase()} to unlock it.', key: const Key('frame-locked'));
      return;
    }
    if (_busy != null) return;
    final wearing = FramesService.instance.myFrame.value == f.key;
    setState(() => _busy = f.key);
    final r = await FramesService.instance.equip(wearing ? null : f.key);
    if (!mounted) return;
    setState(() => _busy = null);
    xmasSnack(
      messenger,
      r.ok ? (wearing ? 'Frame off.' : '${f.name} frame on. It\'s giving festive ✦') : r.error!,
      key: const Key('frame-equip-result'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = widget.palette ?? PopPalette.of(context);
    final cat = _cat;
    if (cat == null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: _failed
              ? TextButton(
                  key: const Key('frames-retry'),
                  onPressed: () {
                    setState(() => _failed = false);
                    _load();
                  },
                  child: Text("Couldn't load the frames. Tap to try again.", style: xmasBody(pal, color: pal.ink)),
                )
              : const CircularProgressIndicator(color: PopPalette.purple),
        ),
      );
    }
    final frames = cat.drawable;
    return ValueListenableBuilder<String?>(
      valueListenable: FramesService.instance.myFrame,
      builder: (context, wearing, _) => GridView.count(
        key: const Key('frames-grid'),
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: .82,
        children: [
          for (final f in frames)
            Semantics(
              button: true,
              selected: wearing == f.key,
              label: '${f.name}, ${f.owned ? (wearing == f.key ? 'wearing' : 'owned') : 'locked, ${f.howToUnlock}'}',
              excludeSemantics: true,
              child: GestureDetector(
                key: Key('frame-option-${f.key}'),
                onTap: () => _tap(f),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                  decoration: BoxDecoration(
                    color: wearing == f.key ? pal.raised : pal.panel,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: wearing == f.key ? Xmas.lilac : pal.ink.withValues(alpha: .08), width: 2),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: Opacity(
                            opacity: f.owned ? 1 : .4,
                            child: FramedAvatar(
                              size: 44,
                              frame: f.key,
                              child: const CircleAvatar(radius: 22, backgroundColor: Color(0xFF3A1866)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        f.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: pal.ink, fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        _busy == f.key
                            ? '…'
                            : wearing == f.key
                            ? 'Wearing'
                            : f.owned
                            ? 'Tap to wear'
                            : '🔒 ${f.howToUnlock}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: wearing == f.key ? Xmas.pineText(pal) : pal.mute, fontSize: 10.5, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> showFramesSheet(BuildContext context) => showXmasSheet<void>(
  context,
  builder: (ctx) {
    final pal = PopPalette.of(ctx);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Christmas frames', style: xmasTitle(pal)),
        const SizedBox(height: 4),
        Text('Wreath and Santa Hat are free. The rest come from the 12 Days, and Gold from winning a squad season.', style: xmasBody(pal, size: 13)),
        const SizedBox(height: 14),
        const FramesPicker(),
      ],
    );
  },
);
