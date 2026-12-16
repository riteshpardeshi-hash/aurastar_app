import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../shared/theme/app_colors.dart';

/// Home's jump buttons (client, 7 Dec 2026, design H2): a grid of shortcuts at the top of
/// Home, one per section; tapping one scrolls Home straight to that section. Once the grid
/// has scrolled away, the same shortcuts ride along as a slim pill bar pinned under the
/// status bar, with the section on screen highlighted.
class HomeSection {
  final String id;
  final String label;
  final String emoji;
  final Color color;

  const HomeSection(this.id, this.label, this.emoji, this.color);
}

/// Home's sections in the client's order. A section with nothing to show hides its button.
const kHomeSections = <HomeSection>[
  HomeSection('ai', 'Ai Contests', '🤖', Color(0xFF8C6CFF)),
  HomeSection('challenges', 'Challenges', '🏆', Color(0xFFF5C451)),
  HomeSection('arcade', 'Arcade', '🎮', Color(0xFF48D7FF)),
  HomeSection('creators', 'Top Creators', '⭐', Color(0xFFFF62B7)),
  HomeSection('trending', 'Trending', '🔥', Color(0xFFFF6577)),
  HomeSection('more', 'More', '✨', Color(0xFF36DCA2)),
];

/// Not a section of Home: a shortcut tile that opens the Offers screen (backend ADR 180).
const kOffersShortcut = HomeSection('offers', 'Offers', '🎁', Color(0xFFF2C14E));

/// The 3-across grid of big shortcut tiles at the top of Home.
class HomeShortcutGrid extends StatelessWidget {
  final List<HomeSection> sections;
  final ValueChanged<HomeSection> onTap;

  const HomeShortcutGrid({super.key, required this.sections, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: LayoutBuilder(
          builder: (context, box) {
            const gap = 8.0;
            final width = (box.maxWidth - gap * 2) / 3;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final s in sections)
                  SizedBox(width: width, child: _ShortcutTile(section: s, onTap: () => onTap(s))),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  final HomeSection section;
  final VoidCallback onTap;

  const _ShortcutTile({required this.section, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Go to ${section.label}',
      excludeSemantics: true,
      child: Material(
        color: const Color(0xFF0F0D19),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          key: Key('home-shortcut-${section.id}'),
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
            ),
            child: Column(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: section.color.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Text(section.emoji, style: const TextStyle(fontSize: 18)),
                ),
                const SizedBox(height: 7),
                Text(
                  section.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'SpaceGrotesk',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The slim pill bar pinned at the top once the grid has scrolled away. The pill for the
/// section on screen ([activeId]) is solid; the bar slides itself so that pill is visible.
class HomeJumpBar extends StatefulWidget {
  final List<HomeSection> sections;
  final String? activeId;
  final ValueChanged<HomeSection> onTap;

  static const height = 52.0;

  const HomeJumpBar({super.key, required this.sections, required this.activeId, required this.onTap});

  @override
  State<HomeJumpBar> createState() => _HomeJumpBarState();
}

class _HomeJumpBarState extends State<HomeJumpBar> {
  final _keys = <String, GlobalKey>{};

  GlobalKey _keyFor(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  @override
  void didUpdateWidget(HomeJumpBar old) {
    super.didUpdateWidget(old);
    final id = widget.activeId;
    if (id == null || id == old.activeId) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[id]?.currentContext;
      if (ctx == null || !ctx.mounted) return;
      Scrollable.ensureVisible(ctx, alignment: 0.5, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: HomeJumpBar.height,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        children: [
          for (final s in widget.sections)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _JumpPill(
                key: _keyFor(s.id),
                section: s,
                active: s.id == widget.activeId,
                onTap: () => widget.onTap(s),
              ),
            ),
        ],
      ),
    );
  }
}

class _JumpPill extends StatelessWidget {
  final HomeSection section;
  final bool active;
  final VoidCallback onTap;

  const _JumpPill({super.key, required this.section, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: 'Go to ${section.label}',
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('home-jump-${section.id}'),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? const Color(0xFFF4F1FF) : const Color(0xFF0F0D19),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: active ? Colors.transparent : Colors.white.withValues(alpha: 0.09)),
          ),
          child: Text(
            '${section.emoji} ${section.label}',
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
            style: TextStyle(
              color: active ? const Color(0xFF120C22) : AppColors.textMuted,
              fontSize: 12,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              fontFamily: 'SpaceGrotesk',
            ),
          ),
        ),
      ),
    );
  }
}

/// Reports its child's size after every layout in which it changed, so Home knows which
/// sections ended up empty (they shrink to nothing) without each section having to say so.
class MeasureSize extends SingleChildRenderObjectWidget {
  final ValueChanged<Size> onChange;

  const MeasureSize({super.key, required this.onChange, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => RenderMeasureSize(onChange);

  @override
  void updateRenderObject(BuildContext context, RenderMeasureSize renderObject) {
    renderObject.onChange = onChange;
  }
}

class RenderMeasureSize extends RenderProxyBox {
  ValueChanged<Size> onChange;
  Size? _last;

  RenderMeasureSize(this.onChange);

  @override
  void performLayout() {
    super.performLayout();
    final now = size;
    if (now == _last) return;
    _last = now;
    WidgetsBinding.instance.addPostFrameCallback((_) => onChange(now));
  }
}
