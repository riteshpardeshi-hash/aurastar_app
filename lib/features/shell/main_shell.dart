import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/analytics_service.dart';
import '../../core/services/leaderboard_consent_service.dart';
import '../../core/utils/nav_diag.dart';
import '../../shared/widgets/app_bottom_nav.dart';
import '../account/screens/my_account_screen.dart';
import '../challenges/screens/all_general_challenges_screen.dart';
import '../dashboard/dashboard.dart';
import '../leaderboard/leaderboard_screen.dart';
import '../season/festive_overlay.dart';
import 'main_shell_controller.dart';

/// The app's home surface once past auth/onboarding.
///
/// Hosts the four bottom-nav tabs — Home, Search, Leaderboard, Profile — in
/// an [IndexedStack] so all four are built once and kept alive. Switching
/// tabs is then just changing which one is shown: no route push, no
/// `initState` re-run, no re-fetch, and each tab keeps its scroll position.
/// Drill-down screens (challenge detail, video detail, the reels feed,
/// settings, …) still push on the root navigator on top of the shell.
///
/// The switch is unconditional and takes effect on the next frame. An
/// earlier version held on the current tab until the tapped one reported its
/// first payload "ready" (with a 5s timeout fallback) — that made the very
/// first visit to each tab feel frozen for several seconds and swallowed the
/// repeat taps users made in response. Every tab screen already renders its
/// own skeleton/empty/error state while loading, so revealing it straight
/// away is both simpler and better. See ADR 011.
class MainShell extends StatefulWidget {
  final int initialTab;

  const MainShell({super.key, this.initialTab = 0});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const _tabs = [
    AppNavTab.home,
    AppNavTab.search,
    AppNavTab.leaderboard,
    AppNavTab.profile,
  ];

  static const _tabScreenNames = ['home', 'challenges', 'leaderboard', 'profile'];

  static int _instanceSeq = 0;
  final int _instanceId = ++_instanceSeq;

  late int _tab = widget.initialTab;
  StreamSubscription<int>? _selectSub;

  static const _pages = <Widget>[
    Dashboard(embeddedInShell: true),
    AllGeneralChallengesScreen(embeddedInShell: true),
    LeaderboardScreen(embeddedInShell: true),
    MyAccountScreen(embeddedInShell: true),
  ];

  @override
  void initState() {
    super.initState();
    _selectSub = MainShellController.instance.onSelect.listen(_selectTab);
    AnalyticsService().logScreen(_tabScreenNames[_tab]);
    navDiag('MainShell#$_instanceId initState: subscribed, tab=$_tab');
    // Apple 5.1.2 (backend ADR 129): a new account is asked once whether to appear on
    // public leaderboards. A no-op for anyone who already answered (or an older backend).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) LeaderboardConsentService.instance.askIfNeeded(context);
    });
  }

  @override
  void dispose() {
    navDiag('MainShell#$_instanceId dispose: cancelling subscription');
    _selectSub?.cancel();
    super.dispose();
  }

  void _selectTab(int i) {
    navDiag('MainShell#$_instanceId._selectTab($i): current tab=$_tab '
        'mounted=$mounted');
    if (i < 0 || i >= _pages.length || i == _tab) {
      navDiag('  -> ignored (out of range or same tab)');
      return;
    }
    setState(() => _tab = i);
    AnalyticsService().logScreen(_tabScreenNames[i]);
    navDiag('  -> setState: tab is now $i');
  }

  @override
  Widget build(BuildContext context) {
    navDiag('MainShell#$_instanceId build: tab=$_tab '
        'activeTab=${_tabs[_tab]} textScale=${MediaQuery.textScalerOf(context)}');
    // The four tab roots (Home, Search, Leaderboard, Profile) have no
    // in-app back button, and MainShell is normally the only route on the
    // navigator stack (post-login/post-submit flows land here via
    // pushAndRemoveUntil — see ADR 025). With no PopScope, the system back
    // button on any tab fell straight through to the default "no route to
    // pop -> exit the app" behavior, so switching to Search/Leaderboard/
    // Profile and pressing back exited instead of returning to Home, the
    // same way every other bottom-nav app behaves. Only Home itself still
    // exits on back — that part was never broken.
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        navDiag('MainShell#$_instanceId: back pressed on tab=$_tab '
            '-> switching to Home instead of exiting');
        _selectTab(0);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF080810),
        // A plain IndexedStack, switched instantly: all four pages stay
        // mounted, so revealing one is a single frame with no rebuild and no
        // re-fetch. Wrapping this in an AnimatedSwitcher would mount two
        // IndexedStacks over the same page elements mid-transition and lose
        // their state — the point here is that state is never lost.
        // The festive layer (Christmas edition, ADR 049) sits over the tabs only, never over
        // the bottom nav or pushed screens; it takes no taps except on the elf.
        body: FestiveOverlay(
          homeVisible: _tab == 0,
          child: IndexedStack(index: _tab, children: _pages),
        ),
        bottomNavigationBar: AppBottomNav(activeTab: _tabs[_tab]),
      ),
    );
  }
}
