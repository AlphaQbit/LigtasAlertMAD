import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_shell.dart';
import 'constants.dart';
import 'login_page.dart';
import 'services/auth_service.dart';
import 'design/app_theme.dart';
import 'services/theme_controller.dart';

void main() => runApp(const LigtasApp());

class LigtasApp extends StatefulWidget {
  const LigtasApp({super.key, this.auth, this.themeController});

  /// Injected by tests. The real one reads flutter_secure_storage, which is a
  /// platform channel and does not exist under flutter_test.
  final AuthService? auth;
  final ThemeController? themeController;

  @override
  State<LigtasApp> createState() => _LigtasAppState();
}

class _LigtasAppState extends State<LigtasApp> {
  late final AuthService _auth = widget.auth ?? AuthService();
  late final ThemeController _theme =
      widget.themeController ?? ThemeController();
  bool _themeReady = false;

  /// True while we check for a previous session on startup.
  bool _checking = true;

  /// True once we know whether a usable session exists. Drives which page is
  /// built, so sign-out and restore are the same switch.
  bool _signedIn = false;

  /// The user returned by authentication or session restoration; no extra fetch.
  AuthUser? _user;

  /// Reaches the messenger that [MaterialApp] creates, so a sign-out failure
  /// can be reported to the rescuee after the page has switched.
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    _theme.load().then((_) {
      if (mounted) setState(() => _themeReady = true);
    });
    _restore();
  }

  /// Open straight into the app if the stored token is still good, so a
  /// rescuee mid-emergency is never bounced to the login screen by a restart.
  Future<void> _restore() async {
    AuthUser? user;
    try {
      user = await _auth.restoreSession();
    } catch (e) {
      // A failed restoration must never leave the app on the loading
      // spinner: an unusable session is simply no session.
      log('Session restore failed: $e');
      user = null;
    }

    if (!mounted) return;
    setState(() {
      _signedIn = user != null;
      _user = user;
      _checking = false;
    });
    final message = _auth.restorationMessage;
    if (message != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(message)),
        );
      });
    }
  }

  @override
  void dispose() {
    // Only close what we created. A test-injected fake may not be closeable.
    if (widget.auth == null) _auth.close();
    if (widget.themeController == null) _theme.dispose();
    super.dispose();
  }

  Future<void> _signOut() async {
    if (_checking) return;
    // Block both stale-alert actions and new logins until old-token cleanup ends.
    setState(() => _checking = true);
    try {
      await _auth.logout();
    } on AuthException catch (e) {
      // The local credential could not be removed. The rescuee asked to sign
      // out, so the session is dropped either way - but the failure is
      // reported rather than swallowed, because a credential may remain on
      // the device.
      log('Sign-out could not remove the stored token: $e');
      if (!mounted) return;
      setState(() {
        _signedIn = false;
        _user = null;
        _checking = false;
      });
      _messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: kTextPrimary,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    } catch (e) {
      log('Sign-out failed unexpectedly: $e');
    }

    if (!mounted) return;
    setState(() {
      _signedIn = false;
      _user = null;
      _checking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: _theme,
      child: ListenableBuilder(
        listenable: _theme,
        builder: (context, _) => MaterialApp(
          title: 'LigtasAlert - Rescuee App',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: _messengerKey,
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: Theme.of(context).appBarTheme.systemOverlayStyle!,
            child: child!,
          ),
          theme: LigtasTheme.light,
          darkTheme: LigtasTheme.dark,
          themeMode: _theme.mode,
          // ponytail: one boolean swaps the pages instead of pushing routes.
          // Pushing HomePage on top of login left it stuck there after sign-out,
          // because rebuilding `home:` cannot dismiss a route already on the
          // Navigator stack. A switch has no such asymmetry.
          home: _checking || !_themeReady
              ? Scaffold(body: const Center(child: CircularProgressIndicator()))
              : _signedIn
              ? BottomShell(auth: _auth, user: _user, onSignOut: _signOut)
              : LoginPage(
                  auth: _auth,
                  onLoggedIn: (user) => setState(() {
                    _user = user;
                    _signedIn = true;
                  }),
                ),
        ),
      ),
    );
  }
}
