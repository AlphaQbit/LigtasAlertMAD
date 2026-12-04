import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'constants.dart';
import 'design/typography.dart';
import 'design/spacing.dart';
import 'design/widgets/primary_button.dart';
import 'design/widgets/secondary_button.dart';
import 'design/widgets/form_field.dart';
import 'design/widgets/branded_background.dart';
import 'design/widgets/campus_header.dart';
import 'services/auth_service.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.onLoggedIn, this.auth, this.openUrl});

  final ValueChanged<AuthUser>? onLoggedIn;
  final AuthService? auth;
  final Future<bool> Function(String url)? openUrl;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  /// Shown when a sign-in fails in a way the app does not recognise. It
  /// carries no detail about what went wrong.
  static const _unexpectedFailure = 'Something went wrong. Please try again.';

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscurePassword = true;
  bool _registering = false;
  bool _busy = false;

  AuthService? _ownedAuth;
  AuthService get _auth => widget.auth ?? (_ownedAuth ??= AuthService());

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    _ownedAuth?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: BrandedBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                LigtasSpacing.m,
                LigtasSpacing.l,
                LigtasSpacing.m,
                LigtasSpacing.xl,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildBranding(),
                    const SizedBox(height: LigtasSpacing.m),
                    _buildFormCard(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBranding() => const CampusHeader(
    accentWordmark: true,
    subtitle: 'MCC SYSTEM',
    content: _LoginHeroContent(),
  );

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: Theme.of(context).brightness == Brightness.dark
                  ? 0.35
                  : 0.05,
            ),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _registering ? 'Create an account' : 'Welcome back',
              style: LigtasTypography.displaySmall.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: LigtasSpacing.l),
            if (_registering) ...[
              LigtasTextField(
                controller: _name,
                label: 'Full name',
                hint: 'Juan Dela Cruz',
                validator: (value) =>
                    (value?.trim().isEmpty ?? true) ? 'Enter your name' : null,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: LigtasSpacing.m),
            ],
            LigtasTextField(
              controller: _email,
              label: 'Email',
              hint: 'you@example.com',
              keyboardType: TextInputType.emailAddress,
              onChanged: (_) => setState(() {}),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return 'Enter your email';
                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
                  return 'Enter a valid email';
                }
                return null;
              },
            ),
            const SizedBox(height: LigtasSpacing.m),
            LigtasTextField(
              controller: _password,
              label: 'Password',
              hint: 'Enter your password',
              obscureText: _obscurePassword,
              onToggleObscure: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              onChanged: (_) => setState(() {}),
              onFieldSubmitted: (_) => _registering ? _register() : _submit(),
              validator: (v) => (v?.length ?? 0) >= 8
                  ? null
                  : 'Password must be 8+ characters',
            ),
            if (_registering) ...[
              const SizedBox(height: LigtasSpacing.m),
              LigtasTextField(
                controller: _confirmation,
                label: 'Confirm Password',
                hint: 'Re-enter your password',
                obscureText: true,
                autocorrect: false,
                onChanged: (_) => setState(() {}),
                onFieldSubmitted: (_) => _register(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Confirm your password';
                  }
                  return value == _password.text
                      ? null
                      : 'Passwords do not match';
                },
              ),
            ],
            const SizedBox(height: LigtasSpacing.s),
            _buildForgotPassword(),
            const SizedBox(height: LigtasSpacing.l),
            LigtasPrimaryButton(
              label: _registering ? 'Create account' : 'Log In',
              onPressed: _registering
                  ? (_canRegister ? _register : null)
                  : (_canSubmit ? _submit : null),
              loading: _busy,
              enabledAppearance:
                  (_registering ? _canRegister : _canSubmit) || _busy,
              expand: true,
            ),
            const SizedBox(height: LigtasSpacing.m),
            LigtasSecondaryButton(
              radius: 14,
              label: 'Continue with Microsoft',
              onPressed: _busy ? null : _microsoftSignIn,
              leading: const _MicrosoftMark(),
              expand: true,
            ),
            const SizedBox(height: LigtasSpacing.m),
            _buildDivider(),
            const SizedBox(height: LigtasSpacing.m),
            LigtasSecondaryButton(
              radius: 14,
              label: _registering ? 'Back to login' : 'Create an account',
              onPressed: _busy
                  ? null
                  : () {
                      setState(() {
                        _registering = !_registering;
                        _confirmation.clear();
                        _formKey.currentState?.reset();
                      });
                    },
              leading: const Icon(Icons.person_add_alt_rounded, size: 20),
              expand: true,
            ),
          ],
        ),
      ),
    );
  }

  bool get _canSubmit =>
      !_busy && _email.text.trim().isNotEmpty && _password.text.isNotEmpty;
  bool get _canRegister =>
      !_busy &&
      _name.text.trim().isNotEmpty &&
      _email.text.trim().isNotEmpty &&
      _password.text.length >= 8 &&
      _confirmation.text.isNotEmpty;

  Widget _buildForgotPassword() => Align(
    alignment: Alignment.centerRight,
    child: TextButton(
      onPressed: _showResetHelp,
      child: const Text('Forgot password?'),
    ),
  );

  Widget _buildDivider() => Row(
    children: [
      const Expanded(child: Divider()),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          'or',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      const Expanded(child: Divider()),
    ],
  );

  void _showResetHelp() => showDialog(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Reset password'),
      content: const Text('Contact your LigtasAlert admin.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d),
          child: const Text('Got it'),
        ),
      ],
    ),
  );

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _auth.login(_email.text.trim(), _password.text);
      if (!mounted) return;
      widget.onLoggedIn?.call(result.user);
    } on AuthException catch (e) {
      if (mounted) showErrorBar(context, e.message);
    } catch (e) {
      // An unexpected failure must not escape as an unhandled error, and it
      // must not leak its details to the rescuee.
      log('Sign-in failed unexpectedly: $e');
      if (mounted) showErrorBar(context, _unexpectedFailure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _register() async {
    if (!_registering ||
        _busy ||
        !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _auth.register(
        _name.text.trim(),
        _email.text.trim(),
        _password.text,
      );
      if (!mounted) return;
      widget.onLoggedIn?.call(result.user);
    } on AuthException catch (e) {
      if (mounted) showErrorBar(context, e.message);
    } catch (e) {
      log('Registration failed unexpectedly: $e');
      if (mounted) showErrorBar(context, _unexpectedFailure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _microsoftSignIn() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final start = await _auth.microsoftStart();
      if (!await (widget.openUrl ?? _openInBrowser)(start.url)) {
        throw AuthException('Could not open browser.');
      }
      final result = await _auth.microsoftFinish(start.state);
      if (!mounted) return;
      _email.text = result.user.email;
      widget.onLoggedIn?.call(result.user);
    } on AuthException catch (e) {
      if (mounted) showErrorBar(context, e.message);
    } catch (e) {
      log('Microsoft sign-in failed unexpectedly: $e');
      if (mounted) showErrorBar(context, _unexpectedFailure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _openInBrowser(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}

class _LoginHeroContent extends StatelessWidget {
  const _LoginHeroContent();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: Text(
          'Stay informed.\nRespond together.',
          semanticsLabel: 'Stay informed. Respond together.',
          style: LigtasTypography.displayMedium.copyWith(
            color: Colors.white,
            fontSize: 28,
            height: 1.08,
          ),
        ),
      ),
      const SizedBox(height: 12),
      const Text(
        'Timely alerts to keep Mabalacat City College '
        'informed, prepared, and connected.',
        style: TextStyle(color: Color(0xFFEEF1F7), fontSize: 12.5, height: 1.5),
      ),
      const SizedBox(height: LigtasSpacing.m),
      Wrap(
        spacing: LigtasSpacing.s,
        runSpacing: LigtasSpacing.s,
        children: [
          for (final (icon, label) in const [
            (Icons.notifications_active_outlined, 'Real-time alerts'),
            (Icons.school_outlined, 'Campus-wide reach'),
            (Icons.verified_user_outlined, 'Response team ready'),
          ])
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0x1AFFFFFF),
                border: Border.all(color: const Color(0x38FFFFFF)),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: Icon(icon, size: 12, color: Colors.white),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      label,
                      textWidthBasis: TextWidthBasis.longestLine,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ],
  );
}

/// Same four-square Microsoft mark used by WEB's sign-in button.
class _MicrosoftMark extends StatelessWidget {
  const _MicrosoftMark();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: 18,
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          for (final color in const [
            Color(0xFFF25022),
            Color(0xFF7FBA00),
            Color(0xFF00A4EF),
            Color(0xFFFFB900),
          ])
            SizedBox.square(dimension: 8, child: ColoredBox(color: color)),
        ],
      ),
    ),
  );
}
