import 'package:flutter/material.dart';

import '../../shared/widgets/framed_avatar.dart';
import '../arcade/pop/pop_palette.dart';
import 'festive_ui.dart';
import 'frames_service.dart';
import 'season_service.dart';

/// The 12 Days of Aura card at the top of Home while the season is on (ADR 049): one gift a
/// day, opened once, in India time; the server decides what's inside. Hidden when there is
/// no calendar (before/after the run, or an older server).
class AdventCard extends StatefulWidget {
  const AdventCard({super.key});

  @override
  State<AdventCard> createState() => _AdventCardState();
}

class _AdventCardState extends State<AdventCard> {
  AdventCalendar? _cal;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await SeasonService.instance.fetchAdvent();
    if (mounted) {
      setState(() {
        _cal = c;
        _loaded = true;
      });
    }
  }

  Future<void> _open() async {
    final cal = _cal;
    if (cal == null) return;
    final updated = await showAdventSheet(context, cal);
    if (mounted && updated != null) setState(() => _cal = updated);
  }

  @override
  Widget build(BuildContext context) {
    final cal = _cal;
    if (!_loaded || cal == null || cal.days.isEmpty) return const SizedBox.shrink();
    const pal = PopPalette.dark;
    final today = cal.todayClosed;
    final allDone = cal.today == null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: GestureDetector(
        key: const Key('advent-card'),
        onTap: _open,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Xmas.pineDeep, Color(0xFF3A1866)],
            ),
            border: Border.all(color: Xmas.gold.withValues(alpha: .35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('🎁', style: TextStyle(fontSize: 26)),
                  const SizedBox(width: 10),
                  Expanded(child: Text('12 Days of Aura', style: xmasTitle(pal, size: 20).copyWith(color: Colors.white))),
                  Text('${cal.openedCount}/${cal.days.length}', style: xmasBody(pal, color: Xmas.gold, weight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                today != null
                    ? "One gift a day till Christmas Eve. Today's box is waiting 👀"
                    : allDone
                    ? 'The 12 Days are done. What a run 🎄'
                    : "Today's gift is opened. Fresh one tomorrow.",
                style: xmasBody(pal, size: 13.5, color: Colors.white70),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final d in cal.days)
                    Expanded(
                      child: Container(
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: switch (d.state) {
                            AdventDayState.opened => Xmas.gold,
                            AdventDayState.today => Colors.white,
                            AdventDayState.missed => Colors.white24,
                            AdventDayState.locked => Colors.white12,
                          },
                        ),
                      ),
                    ),
                ],
              ),
              if (today != null) ...[
                const SizedBox(height: 14),
                XmasButton(
                  key: const Key('advent-open-today'),
                  label: 'Open day ${today.day}',
                  color: Xmas.gold,
                  ink: Xmas.goldInk,
                  icon: Icons.card_giftcard_rounded,
                  onTap: _open,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The calendar sheet: 12 boxes (opened, missed, today, locked); today's opens with a reveal.
/// Returns the calendar as it is after the sheet (today opened or not).
Future<AdventCalendar?> showAdventSheet(BuildContext context, AdventCalendar cal) =>
    showXmasSheet<AdventCalendar>(context, builder: (_) => AdventSheet(calendar: cal));

class AdventSheet extends StatefulWidget {
  final AdventCalendar calendar;
  const AdventSheet({super.key, required this.calendar});

  @override
  State<AdventSheet> createState() => _AdventSheetState();
}

class _AdventSheetState extends State<AdventSheet> {
  late AdventCalendar _cal = widget.calendar;
  bool _opening = false;
  AdventOpenResult? _result;
  String? _error;
  bool _wearing = false;

  Future<void> _openDay(AdventDay d) async {
    if (_opening || d.state != AdventDayState.today) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    final r = await SeasonService.instance.openAdvent(d.day);
    if (!mounted) return;
    setState(() {
      _opening = false;
      if (r.ok) {
        _result = r;
        _cal = _cal.withOpened(d.day);
      } else {
        _error = r.error;
      }
    });
  }

  Future<void> _wear(String frame) async {
    setState(() => _wearing = true);
    final r = await FramesService.instance.equip(frame);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.pop(context, _cal);
    xmasSnack(messenger, r.ok ? '${AvatarFrames.nameOf(frame)} frame on. Main character energy ✦' : r.error!, key: const Key('advent-wear-result'));
  }

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    final result = _result;
    if (result != null) return _reveal(pal, result);
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('12 Days of Aura 🎁', style: xmasTitle(pal)),
          const SizedBox(height: 4),
          Text('One box a day, India time. Miss a day and it stays shut, so lock in daily.', style: xmasBody(pal, size: 13.5)),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [for (final d in _cal.days) _box(pal, d)],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, key: const Key('advent-error'), textAlign: TextAlign.center, style: xmasBody(pal, color: Xmas.berryText(pal))),
          ],
          const SizedBox(height: 12),
          XmasTextButton(label: 'Close', onTap: () => Navigator.pop(context, _cal)),
        ],
    );
  }

  Widget _box(PopPalette pal, AdventDay d) {
    final (bg, ink, label) = switch (d.state) {
      AdventDayState.opened => (Xmas.pine, Colors.white, '✓'),
      AdventDayState.today => (Xmas.gold, Xmas.goldInk, _opening ? '…' : 'Open'),
      AdventDayState.missed => (pal.raised, pal.mute, 'Missed'),
      AdventDayState.locked => (pal.raised, pal.mute, '🔒'),
    };
    return Semantics(
      button: d.state == AdventDayState.today,
      label: 'Day ${d.day}, ${d.state.name}',
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('advent-day-${d.day}'),
        onTap: () => _openDay(d),
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(18),
            border: d.state == AdventDayState.today ? Border.all(color: Xmas.berry, width: 2) : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('${d.day}', style: TextStyle(color: ink, fontSize: 20, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay')),
              Text(label, style: TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _reveal(PopPalette pal, AdventOpenResult r) {
    if (r.held) {
      // A rewards hold: plain words, no celebration.
      return Column(
        key: const Key('advent-reveal-held'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Day ${r.day} opened', style: xmasTitle(pal)),
          const SizedBox(height: 6),
          Text('Rewards are on hold for your account, so this gift gave 0 Aura.', style: xmasBody(pal)),
          const SizedBox(height: 18),
          XmasTextButton(label: 'OK', onTap: () => Navigator.pop(context, _cal)),
        ],
      );
    }
    final frame = AvatarFrames.known(r.frame);
    return Column(
      key: const Key('advent-reveal'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Day ${r.day}: +${r.aura} Aura 🎉', style: xmasTitle(pal)),
        const SizedBox(height: 6),
        Text(
          frame != null
              ? 'And the ${AvatarFrames.nameOf(frame)} frame for your profile. Come back tomorrow for day ${r.day + 1}.'
              : r.day >= _cal.days.length
              ? "That's all 12. You ate 🐐"
              : 'Come back tomorrow for day ${r.day + 1}.',
          style: xmasBody(pal),
        ),
        if (frame != null) ...[
          const SizedBox(height: 18),
          Center(
            child: FramedAvatar(
              size: 88,
              frame: frame,
              child: const CircleAvatar(radius: 44, backgroundColor: Color(0xFF3A1866), child: Text('✦', style: TextStyle(color: Colors.white, fontSize: 28))),
            ),
          ),
          const SizedBox(height: 22),
          XmasButton(
            key: const Key('advent-wear'),
            label: 'Wear it now',
            color: Xmas.gold,
            ink: Xmas.goldInk,
            busy: _wearing,
            onTap: () => _wear(frame),
          ),
        ] else
          const SizedBox(height: 18),
        XmasTextButton(label: 'Nice', onTap: () => Navigator.pop(context, _cal)),
      ],
    );
  }
}
