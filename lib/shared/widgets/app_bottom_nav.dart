import '../../core/services/analytics_service.dart';
import 'package:flutter/material.dart';
import '../../core/services/auth_api_service.dart';
import '../../core/utils/nav_diag.dart';
import '../../features/challenges/screens/challenge_reels_screen.dart';
import '../../features/shell/main_shell_controller.dart';
import '../../core/services/profile_avatar_notifier.dart';
import 'avatar_widget.dart';
import 'framed_avatar.dart';
import '../../features/season/festive_overlay.dart' show SantaHatPainter;
import '../../features/season/frames_service.dart';
import '../../features/season/season_config.dart';
import '../../features/season/season_service.dart';

/// Which of [AppBottomNav]'s tabs (if any) corresponds to the screen it's
/// shown on — highlights that tab and makes tapping it a no-op instead of
/// switching to a copy of the screen the user is already on.
enum AppNavTab { home, search, leaderboard, profile }

extension AppNavTabIndex on AppNavTab {
  /// Position in [MainShell]'s `IndexedStack` — must match the order the
  /// shell builds its pages in.
  int get shellIndex => switch (this) {
    AppNavTab.home => 0,
    AppNavTab.search => 1,
    AppNavTab.leaderboard => 2,
    AppNavTab.profile => 3,
  };
}

/// The single pill-shaped bottom nav + floating center action button used
/// on every top-level screen. Previously each screen (Dashboard, the
/// challenges list, the brand challenges list, creator activity) had its
/// own hand-copied version of this that had drifted apart — different
/// labels ("Brand" vs "Brand Challenges"), different icons (`person_rounded`
/// vs `person_outline_rounded`), different navigation methods (`push` vs
/// `pushReplacement` vs `popUntil`) even for the same tab, and one version
/// was a completely different flat-row design with no pill or FAB at all.
/// This widget is now the one source of truth — every screen instantiates
/// it instead of maintaining its own copy.
class AppBottomNav extends StatefulWidget {
  final AppNavTab? activeTab;

  const AppBottomNav({super.key, this.activeTab});

  @override
  State<AppBottomNav> createState() => _AppBottomNavState();
}

class _AppBottomNavState extends State<AppBottomNav> {
  static const _accent = Color(0xFF7B2CBF);

  String _displayName = '';
  String _photoUrl = '';

  @override
  void initState() {
    super.initState();
    profileAvatarNotifier.addListener(_onAvatarChanged);
    _loadProfile();
  }

  @override
  void dispose() {
    profileAvatarNotifier.removeListener(_onAvatarChanged);
    super.dispose();
  }

  void _onAvatarChanged() {
    final url = profileAvatarNotifier.value;
    if (!mounted || url == null) return;
    setState(() => _photoUrl = url);
  }

  Future<void> _loadProfile() async {
    final profile = await AuthApiService().getProfile();
    FramesService.instance.rememberFromProfile(profile);
    if (!mounted || profile == null) return;
    setState(() {
      _displayName =
          (profile['displayName'] as String?)?.trim().isNotEmpty == true
              ? profile['displayName'] as String
              : (profile['profileName'] as String? ??
                  profile['username'] as String? ??
                  '');
      _photoUrl =
          (profile['avatar'] as String? ?? '').isNotEmpty
              ? profile['avatar'] as String
              : profile['profileImageUrl'] as String? ?? '';
    });
  }

  void _switchTab(BuildContext context, AppNavTab tab) {
    navDiag(
      'AppBottomNav._switchTab: tap tab=$tab activeTab=${widget.activeTab} '
      'shellIndex=${tab.shellIndex}',
    );
    if (widget.activeTab == tab) {
      navDiag('  -> early return (already on this tab)');
      return;
    }
    final nav = Navigator.of(context);
    var predicateCalls = 0;
    nav.popUntil((route) {
      predicateCalls++;
      return route.isFirst;
    });
    navDiag(
      '  -> popUntil(isFirst): $predicateCalls predicate call(s), '
      '${predicateCalls - 1} pop(s); canPop now=${nav.canPop()}',
    );
    MainShellController.instance.select(tab.shellIndex);
    navDiag('  -> MainShellController.select(${tab.shellIndex}) returned');
  }

  static const _fabGap = 64.0;
  static const _fabSize = 56.0;
  static const _pillHeight = 62.0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    navDiag(
      'AppBottomNav.build: activeTab=${widget.activeTab} '
      'size=${mq.size} padding.bottom=${mq.padding.bottom} '
      'viewInsets.bottom=${mq.viewInsets.bottom} textScaler=${mq.textScaler}',
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: SizedBox(
            height: 74,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                // Pill-shaped nav bar
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: _pillHeight,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF111111),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.4),
                          blurRadius: 20,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _navItem(
                            icon: Icons.home_rounded,
                            label: 'Home',
                            active: widget.activeTab == AppNavTab.home,
                            onTap: () => _switchTab(context, AppNavTab.home),
                          ),
                        ),
                        Expanded(
                          child: _navItem(
                            icon: Icons.search_rounded,
                            label: 'Search',
                            active: widget.activeTab == AppNavTab.search,
                            onTap: () => _switchTab(context, AppNavTab.search),
                          ),
                        ),
                        const SizedBox(width: _fabGap),
                        Expanded(
                          child: _navItem(
                            icon: Icons.leaderboard_rounded,
                            label: 'Aura Farmers',
                            active: widget.activeTab == AppNavTab.leaderboard,
                            onTap:
                                () =>
                                    _switchTab(context, AppNavTab.leaderboard),
                          ),
                        ),
                        Expanded(child: _profileNavItem(context)),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        AnalyticsService().logCenterFabClick();
                        navDiag(
                          'AppBottomNav: centre FAB tapped -> push reels',
                        );
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ChallengeReelsScreen(),
                          ),
                        );
                      },
                      child: Container(
                        width: _fabSize,
                        height: _fabSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF0D0020),
                          border: Border.all(
                            color: _accent.withValues(alpha: 0.7),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _accent.withValues(alpha: 0.5),
                              blurRadius: 18,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(13),
                          child: Image.asset(
                            'assets/images/Aura Arena Mono.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _profileNavItem(BuildContext context) {
    final active = widget.activeTab == AppNavTab.profile;
    final initial =
        _displayName.isNotEmpty ? _displayName[0].toUpperCase() : 'U';
    // Client, 26 Nov 2026: icons only, no names under them. The name stays
    // as the tooltip / screen-reader label.
    return Tooltip(
      message: 'Profile',
      child: GestureDetector(
        key: const Key('nav-profile'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _switchTab(context, AppNavTab.profile),
        child: SizedBox(
          height: _pillHeight,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder<String?>(
                valueListenable: FramesService.instance.myFrame,
                builder: (context, frame, avatar) => FramedAvatar(size: 28, frame: frame, child: avatar!),
                child: AvatarWidget(
                  photoUrl: _photoUrl,
                  fallbackText: initial,
                  radius: 14,
                  backgroundColor:
                      active ? _accent.withValues(alpha: 0.30) : Colors.white24,
                  textStyle: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              _activeDot(active),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    return Tooltip(
      message: label,
      child: GestureDetector(
        key: Key('nav-${label.toLowerCase().replaceAll(' ', '-')}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: _pillHeight,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (label == 'Home') _homeIcon(icon, active) else Icon(icon, color: active ? _accent : Colors.white54, size: 25),
              const SizedBox(height: 5),
              _activeDot(active),
            ],
          ),
        ),
      ),
    );
  }

  /// Home's icon, wearing a Santa hat while the season's festive layer is on (ADR 049). The
  /// hat is drawn over the icon and takes no taps; the tab itself is unchanged.
  Widget _homeIcon(IconData icon, bool active) {
    final iconWidget = Icon(icon, color: active ? _accent : Colors.white54, size: 25);
    final service = SeasonService.instance;
    return ValueListenableBuilder<SeasonConfig>(
      valueListenable: service.config,
      builder: (context, season, _) => ValueListenableBuilder<bool>(
        valueListenable: service.festiveEffects,
        builder: (context, on, _) {
          final hat = festiveFlags(
            season: season,
            switchOn: on,
            reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
          ).hat;
          if (!hat) return iconWidget;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              iconWidget,
              const Positioned(
                left: 7,
                top: -9,
                width: 18,
                height: 13,
                child: IgnorePointer(child: CustomPaint(key: Key('nav-home-santa-hat'), painter: SantaHatPainter())),
              ),
            ],
          );
        },
      ),
    );
  }

  // A small glowing dot under the active icon, since there are no labels.
  Widget _activeDot(bool active) => AnimatedContainer(
    duration: const Duration(milliseconds: 180),
    width: active ? 5 : 0,
    height: 5,
    decoration: BoxDecoration(
      color: _accent,
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(color: _accent.withValues(alpha: 0.8), blurRadius: 6),
      ],
    ),
  );
}
