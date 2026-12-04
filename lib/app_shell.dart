import 'package:flutter/material.dart';

import 'account_page.dart';
import 'home_page.dart';
import 'services/alert_api.dart';
import 'services/auth_service.dart';
import 'design/tokens.dart';
import 'design/typography.dart';

/// Persistent bottom navigation for the authenticated app.
///
/// ponytail: the old menu had one action (sign out) behind an icon button, so
/// the app's only two real destinations were the alert screen and the account.
/// A two-item [BottomNavigationBar] replaces the button and the sheet with
/// something a rescuee can find by muscle memory in a hurry.
///
/// [IndexedStack] keeps each tab's state alive when switching: the alert form
/// keeps its selected type and room, and an in-flight send is not restarted.
/// The status page is still pushed on top of the shell as its own route, so
/// its lifecycle, timers and cleanup are unchanged.
class BottomShell extends StatefulWidget {
  const BottomShell({
    super.key,
    required this.auth,
    required this.onSignOut,
    this.api,
    this.user,
  });

  final AuthService auth;
  final VoidCallback onSignOut;
  final AlertApi? api;
  final AuthUser? user;

  @override
  State<BottomShell> createState() => _BottomShellState();
}

class _BottomShellState extends State<BottomShell> {
  // ponytail: a ValueNotifier, not a plain int + setState, so the bar can be
  // driven from a test without mounting a full stateful widget tree.
  final _index = ValueNotifier<int>(0);

  @override
  void dispose() {
    _index.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: ValueListenableBuilder<int>(
        valueListenable: _index,
        builder: (context, index, _) {
          return IndexedStack(
            index: index,
            children: [
              HomePage(
                auth: widget.auth,
                api: widget.api,
                onSignOut: widget.onSignOut,
              ),
              AccountPage(user: widget.user, onSignOut: widget.onSignOut),
            ],
          );
        },
      ),
      bottomNavigationBar: ValueListenableBuilder<int>(
        valueListenable: _index,
        builder: (context, index, _) => BottomShellBar(
          currentIndex: index,
          onSelect: (i) => _index.value = i,
        ),
      ),
    );
  }
}

/// The bar itself, separated so tests can drive it without the shell.
class BottomShellBar extends StatelessWidget {
  const BottomShellBar({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: BottomNavigationBar(
          currentIndex: currentIndex,
          onTap: onSelect,
          backgroundColor: Colors.transparent,
          elevation: 0,
          selectedItemColor: LigtasColors.primary,
          unselectedItemColor: Theme.of(context).colorScheme.onSurfaceVariant,
          selectedLabelStyle: LigtasTypography.badge.copyWith(fontSize: 11),
          unselectedLabelStyle: LigtasTypography.badge.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
          showUnselectedLabels: true,
          type: BottomNavigationBarType.fixed,
          items: [
            BottomNavigationBarItem(
              icon: Icon(Icons.warning_amber_rounded, size: 26),
              activeIcon: Icon(Icons.warning_amber_rounded,
                  size: 26, color: LigtasColors.primary),
              label: 'Alert',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_rounded, size: 26),
              activeIcon: Icon(Icons.person_rounded,
                  size: 26, color: LigtasColors.primary),
              label: 'Account',
            ),
          ],
        ),
      ),
    );
  }
}
