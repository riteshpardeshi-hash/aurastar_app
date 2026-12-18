import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/services/analytics_service.dart';
import '../../core/utils/share_origin.dart';
import '../arcade/pop/pop_palette.dart';
import '../season/festive_ui.dart';
import 'squad_screen.dart';
import 'squads_service.dart';

/// "New squad": a name, then the squad's code and link to share. Returns the squad made.
Future<Squad?> showCreateSquadSheet(BuildContext context) =>
    showXmasSheet<Squad>(context, builder: (_) => const _CreateSquadBody());

/// "Join a squad": type or paste a code (filled in when opened from an invite link).
/// Returns the squad joined.
Future<Squad?> showJoinSquadSheet(BuildContext context, {String? code}) =>
    showXmasSheet<Squad>(context, builder: (_) => _JoinSquadBody(initialCode: code));

/// An invite link's join (`/s/CODE`, opened signed in or right after sign-in): the join sheet
/// with the code filled in, then the squad itself, as Home's Join button does (18 Dec e2e: the
/// link path used to drop the player back where they were).
Future<void> joinSquadFromInvite(BuildContext context, String code) async {
  final squad = await showJoinSquadSheet(context, code: code);
  if (squad == null || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SquadScreen(squadId: squad.id)));
}

/// Shares [squad]'s invite: its link (opens the join sheet in the app, or the store page with
/// the code for someone without it).
Future<void> shareSquadInvite(BuildContext context, {required String name, required String code, String? url}) async {
  AnalyticsService().logShare(contentType: 'squad_invite');
  final link = url ?? SquadLimits.inviteUrl(code);
  await Share.share(
    'Join my squad "$name" on Aura Arena 🎄 We farm aura together and the top 3 win prizes. '
    'Code: $code\n\n👉 $link',
    sharePositionOrigin: shareOrigin(context),
  );
}

InputDecoration _field(PopPalette pal, String hint, {String? error, Widget? suffix}) => InputDecoration(
  hintText: hint,
  hintStyle: TextStyle(color: pal.mute),
  errorText: error,
  filled: true,
  fillColor: pal.raised,
  suffixIcon: suffix,
  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: const BorderSide(color: PopPalette.purple, width: 1.5),
  ),
);

class _CreateSquadBody extends StatefulWidget {
  const _CreateSquadBody();

  @override
  State<_CreateSquadBody> createState() => _CreateSquadBodyState();
}

class _CreateSquadBodyState extends State<_CreateSquadBody> {
  final _name = TextEditingController();
  String? _error;
  bool _busy = false;
  Squad? _made;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final err = SquadLimits.nameError(_name.text);
    if (err != null) return setState(() => _error = err);
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await SquadsService.instance.create(_name.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = r.error;
      _made = r.value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    final made = _made;
    if (made != null) {
      return Column(
        key: const Key('squad-created'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${made.name} is live 🎄', style: xmasTitle(pal)),
          const SizedBox(height: 6),
          Text('Send the code to your people. Up to ${SquadLimits.maxMembers} in a squad.', style: xmasBody(pal)),
          const SizedBox(height: 14),
          _CodeBox(code: made.code),
          const SizedBox(height: 14),
          XmasButton(
            key: const Key('squad-created-share'),
            label: 'Share the invite',
            icon: Icons.ios_share_rounded,
            onTap: () => shareSquadInvite(context, name: made.name, code: made.code, url: made.inviteUrl),
          ),
          XmasTextButton(label: 'Done', onTap: () => Navigator.pop(context, made)),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('New squad', style: xmasTitle(pal)),
        const SizedBox(height: 6),
        Text('Your own leaderboard with 2–8 friends. You only compete with each other, and the prizes stay in the squad.', style: xmasBody(pal)),
        const SizedBox(height: 16),
        TextField(
          key: const Key('squad-name-field'),
          controller: _name,
          autofocus: true,
          maxLength: SquadLimits.maxName,
          textCapitalization: TextCapitalization.words,
          style: TextStyle(color: pal.ink, fontSize: 16, fontWeight: FontWeight.w600),
          cursorColor: PopPalette.purple,
          decoration: _field(pal, 'Squad name, e.g. Hostel 4B Elves', error: _error),
          onSubmitted: (_) => _create(),
        ),
        const SizedBox(height: 8),
        XmasButton(key: const Key('squad-create'), label: 'Create squad', busy: _busy, onTap: _create),
      ],
    );
  }
}

class _JoinSquadBody extends StatefulWidget {
  final String? initialCode;
  const _JoinSquadBody({this.initialCode});

  @override
  State<_JoinSquadBody> createState() => _JoinSquadBodyState();
}

class _JoinSquadBodyState extends State<_JoinSquadBody> {
  late final _code = TextEditingController(text: widget.initialCode == null ? '' : SquadLimits.normaliseCode(widget.initialCode!));
  String? _error;
  bool _busy = false;
  SquadPreview? _preview;

  @override
  void initState() {
    super.initState();
    if (widget.initialCode != null) _loadPreview();
  }

  Future<void> _loadPreview() async {
    final p = await SquadsService.instance.preview(_code.text);
    if (mounted) setState(() => _preview = p);
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = SquadLimits.normaliseCode(_code.text);
    if (!SquadLimits.codePattern.hasMatch(code)) {
      return setState(() => _error = 'That code looks off. It goes like ELF-7K2Q.');
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await SquadsService.instance.join(code);
    if (!mounted) return;
    if (r.ok) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.pop(context, r.value);
      xmasSnack(messenger, "You're in ${r.value!.name} 🔥 Time to farm.", key: const Key('squad-joined'));
      return;
    }
    setState(() {
      _busy = false;
      _error = r.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    final preview = _preview;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Join a squad', style: xmasTitle(pal)),
        const SizedBox(height: 6),
        Text(
          preview == null
              ? 'Got an invite code? Pop it in.'
              : '${preview.ownerName.isEmpty ? 'Someone' : preview.ownerName} invited you to ${preview.name} · ${preview.members} of ${preview.maxMembers} in it',
          key: const Key('squad-join-preview'),
          style: xmasBody(pal),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('squad-code-field'),
          controller: _code,
          autofocus: widget.initialCode == null,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\- ]')),
            LengthLimitingTextInputFormatter(9),
          ],
          style: TextStyle(color: pal.ink, fontSize: 22, letterSpacing: 3, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay'),
          textAlign: TextAlign.center,
          cursorColor: PopPalette.purple,
          decoration: _field(pal, 'ELF-7K2Q', error: _error),
          onSubmitted: (_) => _join(),
        ),
        const SizedBox(height: 14),
        XmasButton(key: const Key('squad-join'), label: 'Join squad', busy: _busy, onTap: _join),
      ],
    );
  }
}

/// The squad code in a dashed box, tap to copy.
class _CodeBox extends StatelessWidget {
  final String code;
  const _CodeBox({required this.code});

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    return GestureDetector(
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: code));
        if (context.mounted) xmasSnack(ScaffoldMessenger.maybeOf(context), 'Code copied');
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: pal.raised,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Xmas.lilac.withValues(alpha: .7), width: 2),
        ),
        child: Column(
          children: [
            Text(code, key: const Key('squad-code'), style: xmasTitle(pal, size: 26).copyWith(letterSpacing: 2)),
            Text('Tap to copy', style: xmasBody(pal, size: 12)),
          ],
        ),
      ),
    );
  }
}
