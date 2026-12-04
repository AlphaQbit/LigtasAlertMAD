import 'package:flutter/material.dart';

import 'services/auth_service.dart';
import 'services/theme_controller.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'design/spacing.dart';
import 'design/radius.dart';
import 'design/widgets/secondary_button.dart';
import 'design/widgets/branded_background.dart';
import 'design/widgets/campus_header.dart';
import 'design/widgets/status_card.dart';

/// The rescuee's account screen.
///
/// ponytail: this is not a new feature. AuthService already fetches the user's
/// name and email on login and on session restore - it just never showed them
/// anywhere, because the only navigation was a one-item menu that opened sign
/// out. Surfacing the profile here reuses data the app already has rather than
/// inventing a settings screen with toggles nobody asked for.
class AccountPage extends StatefulWidget {
  const AccountPage({super.key, this.user, this.onSignOut});

  /// Null when the page is built before restoreSession resolves; the shell
  /// always passes the real user for an authenticated session.
  final AuthUser? user;

  final VoidCallback? onSignOut;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'Account',
          style: LigtasTypography.displaySmall.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: BrandedBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(bottom: LigtasSpacing.xl),
            child: Column(
              children: [
                const SizedBox(height: LigtasSpacing.l),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: LigtasSpacing.m),
                  child: CampusHeader(
                    subtitle: 'Your account',
                    accentWordmark: true,
                  ),
                ),
                const SizedBox(height: LigtasSpacing.l),
                _buildProfileCard(),
                const SizedBox(height: LigtasSpacing.l),
                _buildAppearance(),
                const SizedBox(height: LigtasSpacing.l),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: LigtasSpacing.m),
                  child: LigtasSecondaryButton(
                    radius: LigtasRadius.control,
                    foreground: Theme.of(context).colorScheme.error,
                    onPressed: widget.onSignOut,
                    label: 'Sign out',
                    leading: const Icon(Icons.logout_rounded, size: 20),
                    expand: true,
                    minHeight: 56,
                  ),
                ),
                const SizedBox(height: LigtasSpacing.xl),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileCard() {
    // The avatar and card title scale with text so a 2x-text rescuee still
    // reads the same card, just larger. Hardcoded 72dp avatar + 36dp icon
    // stayed fixed while the rest of the app scaled, which made the card
    // visually shrink on high-accessibility settings.
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final avatar = (72 * scale).clamp(56.0, 96.0);
    final iconSize = (36 * scale).clamp(28.0, 48.0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: LigtasSpacing.m),
      child: LigtasStatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: avatar,
                height: avatar,
                decoration: BoxDecoration(
                  color: LigtasColors.primary.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.person_rounded,
                  size: iconSize,
                  color: LigtasColors.primary,
                ),
              ),
            ),
            const SizedBox(height: LigtasSpacing.l),
            Text(
              'Your account',
              textAlign: TextAlign.center,
              style: LigtasTypography.displaySmall.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: LigtasSpacing.l),
            const Divider(height: 1),
            const SizedBox(height: LigtasSpacing.l),
            _buildProfileRow(
              Icons.person_outline_rounded,
              'Name',
              widget.user?.name.trim().isNotEmpty == true
                  ? widget.user!.name
                  : 'Name unavailable',
            ),
            const SizedBox(height: LigtasSpacing.m),
            _buildProfileRow(
              Icons.email_outlined,
              'Email',
              widget.user?.email.trim().isNotEmpty == true
                  ? widget.user!.email
                  : 'Email unavailable',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppearance() {
    final theme = ThemeScope.maybeOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: LigtasSpacing.m),
      child: LigtasStatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dark Mode'),
                subtitle: const Text(
                  'Change the application’s appearance between light and dark.',
                ),
                value: Theme.of(context).brightness == Brightness.dark,
                onChanged: theme == null || theme.saving
                    ? null
                    : (dark) async {
                        final saved = await theme.setDark(dark);
                        if (!mounted || saved) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Could not save appearance. Please try again.',
                            ),
                          ),
                        );
                      },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: LigtasSpacing.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
