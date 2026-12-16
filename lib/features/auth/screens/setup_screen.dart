import '../../../core/services/founders_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/api_client.dart';
import '../../../core/services/auth_api_service.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../shell/main_shell.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  static const _purple = Color(0xFF7B2CBF);
  static const _bg     = Color(0xFF080810);
  static const _errorRed = Color(0xFFFF6B6B);

  // All start OFF
  bool _cameraOn       = false;
  bool _micOn          = false;
  bool _notifOn        = false;
  bool _galleryOn      = false;
  bool _saving         = false;

  bool get _requiredGranted => _cameraOn && _micOn;

  // Invite code: pre-filled from an invite link the app was opened with
  // (main.dart saves it as `pending_referral_code`), or typed in by hand.
  final _inviteCtrl = TextEditingController();
  String? _inviteError;

  @override
  void initState() {
    super.initState();
    _loadPendingInviteCode();
  }

  @override
  void dispose() {
    _inviteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPendingInviteCode() async {
    await _fillPendingInviteCode();
    // A fresh Android install from the Founding Creator page carries its code in the Play
    // install referrer (ADR 182); fill it in if nothing else did.
    await FoundersLink.readInstallReferrerOnce();
    await _fillPendingInviteCode();
  }

  Future<void> _fillPendingInviteCode() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString('pending_referral_code');
    if (!mounted || code == null || code.isEmpty) return;
    if (_inviteCtrl.text.isNotEmpty) return; // the user already typed one
    setState(() => _inviteCtrl.text = code.toUpperCase());
  }

  Future<void> _finish() async {
    if (!_requiredGranted) return;
    setState(() {
      _saving = true;
      _inviteError = null;
    });
    final prefs = await SharedPreferences.getInstance();

    // The invite code is optional, but a code that doesn't go through is
    // shown, not dropped: the user fixes it, retries, or clears it to skip.
    final code = _inviteCtrl.text.trim();
    // Came through a Founding Creator link (ADR 182): say so with the code, or on its own.
    final source = await FoundersLink.pendingSource();
    if (code.isNotEmpty) {
      final result = await AuthApiService().applyReferralCode(code, source: source);
      if (!result.done) {
        if (!mounted) return;
        setState(() {
          _saving = false;
          _inviteError = result.outcome == ReferralApplyOutcome.failed
              ? "Couldn't apply your invite code right now. Tap Continue to try again, or clear the code to skip."
              : (result.message ?? "That invite code didn't work.");
        });
        return;
      }
    }

    if (source != null) {
      if (code.isEmpty) await FoundersLink.recordSource(source);
      await FoundersLink.clearPendingSource();
    }

    try {
      final uid = await ApiClient().userId;
      await prefs.remove('pending_referral_code');
      // Mark setup complete for this specific user so splash never re-runs onboarding.
      if (uid != null && uid.isNotEmpty) {
        await prefs.setBool('setup_complete_$uid', true);
      }
    } catch (_) {}

    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainShell()),
      (_) => false,
    );
  }

  Widget _inviteCodeField() {
    final hasError = _inviteError != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasError
              ? _errorRed.withValues(alpha: 0.7)
              : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Got an invite code? 👀',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'You and your friend both farm aura. Optional.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('invite-code-field'),
            controller: _inviteCtrl,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            maxLength: 12,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 2,
            ),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
            ],
            onChanged: (_) {
              if (_inviteError != null) setState(() => _inviteError = null);
              setState(() {}); // show / hide the clear button
            },
            decoration: InputDecoration(
              hintText: 'INVITE CODE',
              hintStyle: TextStyle(
                color: Colors.white.withValues(alpha: 0.25),
                letterSpacing: 2,
              ),
              counterText: '',
              filled: true,
              fillColor: Colors.black.withValues(alpha: 0.35),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              suffixIcon: _inviteCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear invite code',
                      icon: const Icon(Icons.close_rounded,
                          color: Colors.white54, size: 20),
                      onPressed: () => setState(() {
                        _inviteCtrl.clear();
                        _inviteError = null;
                      }),
                    ),
            ),
          ),
          if (hasError) ...[
            const SizedBox(height: 8),
            Text(
              _inviteError!,
              key: const Key('invite-code-error'),
              style: const TextStyle(
                color: _errorRed,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _bg,
        body: SafeArea(
          child: Column(
            children: [
              // ── Scrollable body ──────────────────────────────────────────
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Column(
                    children: [
                      const SizedBox(height: 36),

                      // Left-aligned to match the rest of the onboarding
                      // flow (Rules/Trust Setup) instead of this screen's
                      // old one-off centered block.
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ── Title ─────────────────────────────────────────
                          const Text('Permissions', style: AppTextStyles.compactTitle),
                          const SizedBox(height: 10),
                          // Purple underline
                          Container(
                            width: 120,
                            height: 2,
                            decoration: BoxDecoration(
                              color: _purple,
                              borderRadius: BorderRadius.circular(1),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // ── Subtitles ────────────────────────────────────
                          const Text(
                            'Required for Scoring',
                            style: TextStyle(
                              color: Color(0xFF9B59B6),
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'We need this to record challenges and award Aura',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 28),

                      // ── Permission cards ───────────────────────────────────
                      _PermCard(
                        iconAsset: 'assets/images/permissions/Asset 102.png',
                        title: 'Camera',
                        description: 'Required to record challenge videos',
                        required: true,
                        value: _cameraOn,
                        onChanged: (v) => setState(() => _cameraOn = v),
                      ),
                      const SizedBox(height: 12),
                      _PermCard(
                        iconAsset: 'assets/images/permissions/Asset 103.png',
                        title: 'Microphone',
                        description: 'Captures audio for AI scoring accuracy',
                        required: true,
                        value: _micOn,
                        onChanged: (v) => setState(() => _micOn = v),
                      ),
                      const SizedBox(height: 12),
                      _PermCard(
                        iconAsset: 'assets/images/permissions/Asset 104.png',
                        title: 'Notifications',
                        description:
                            'Stay updated on results, rewards, and challenges',
                        required: false,
                        value: _notifOn,
                        onChanged: (v) => setState(() => _notifOn = v),
                      ),
                      const SizedBox(height: 12),
                      _PermCard(
                        iconAsset: 'assets/images/permissions/Asset 105.png',
                        title: 'Gallery Access',
                        description:
                            'Save flex cards to your phone gallery',
                        subDescription:
                            'Flex cards only — your other videos stay private',
                        required: false,
                        value: _galleryOn,
                        onChanged: (v) => setState(() => _galleryOn = v),
                      ),

                      const SizedBox(height: 16),

                      // ── Info note ──────────────────────────────────────────
                      Image.asset(
                        'assets/images/permissions/Asset 110.png',
                        width: double.infinity,
                        fit: BoxFit.fitWidth,
                      ),

                      const SizedBox(height: 20),

                      // ── Invite code ────────────────────────────────────────
                      _inviteCodeField(),

                      const SizedBox(height: 28),

                      // ── Continue button ────────────────────────────────────
                      AnimatedOpacity(
                        opacity: _requiredGranted ? 1.0 : 0.4,
                        duration: const Duration(milliseconds: 250),
                        child: GestureDetector(
                        onTap: (_requiredGranted && !_saving) ? _finish : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: double.infinity,
                          height: 56,
                          decoration: BoxDecoration(
                            gradient: _requiredGranted && !_saving
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFF9B4DCA),
                                      Color(0xFF5A189A),
                                    ],
                                  )
                                : null,
                            color: _requiredGranted && !_saving
                                ? null
                                : Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: _requiredGranted && !_saving
                                ? [
                                    BoxShadow(
                                      color: _purple.withValues(alpha: 0.45),
                                      blurRadius: 20,
                                      offset: const Offset(0, 8),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Center(
                            child: _saving
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : const Text(
                                    'Continue',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      ),  // AnimatedOpacity
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Permission card ────────────────────────────────────────────────────────────

class _PermCard extends StatelessWidget {
  final String iconAsset;
  final String title;
  final String description;
  final String? subDescription;
  final bool required;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _PermCard({
    required this.iconAsset,
    required this.title,
    required this.description,
    this.subDescription,
    required this.required,
    required this.value,
    required this.onChanged,
  });

  static const _purple  = Color(0xFF7B2CBF);
  static const _cardBg  = Color(0xFF0D0A1E);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _purple.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Icon
          Image.asset(iconAsset, width: 44, height: 44),
          const SizedBox(width: 12),

          // Text
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                if (subDescription != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subDescription!,
                    style: TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Badge + toggle column
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Badge
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: required
                      ? const Color(0xFF8B0000).withValues(alpha: 0.80)
                      : Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  required ? 'REQUIRED' : 'OPTIONAL',
                  style: TextStyle(
                    color: required
                        ? const Color(0xFFFF6B6B)
                        : AppColors.textMuted,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(height: 6),

              // Toggle
              Transform.scale(
                scale: 0.85,
                alignment: Alignment.centerRight,
                child: Switch(
                  value: value,
                  onChanged: onChanged,
                  activeColor: Colors.white,
                  activeTrackColor: _purple,
                  inactiveThumbColor: Colors.white.withValues(alpha: 0.50),
                  inactiveTrackColor: Colors.white.withValues(alpha: 0.15),
                  trackOutlineColor:
                      WidgetStateProperty.all(Colors.transparent),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
