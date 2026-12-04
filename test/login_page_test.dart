import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ligtasalert/alert_status_page.dart';
import 'package:ligtasalert/design/app_theme.dart';
import 'package:ligtasalert/services/alert_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligtasalert/home_page.dart';
import 'package:ligtasalert/app_shell.dart';
import 'package:ligtasalert/account_page.dart';
import 'package:ligtasalert/login_page.dart';
import 'package:ligtasalert/main.dart';
import 'package:ligtasalert/services/auth_service.dart';
import 'package:ligtasalert/services/token_store.dart';
import 'package:ligtasalert/design/widgets/primary_button.dart';
import 'package:ligtasalert/design/widgets/secondary_button.dart';
import 'package:ligtasalert/design/widgets/form_field.dart';

import 'test_utils.dart';
import 'auth_service_test.dart' as auth_tests;

class FakeAuthService extends AuthService {
  FakeAuthService({this.failWith, this.succeeds = true});

  final String? failWith;
  final bool succeeds;

  int loginCalls = 0;
  int registerCalls = 0;
  int microsoftCalls = 0;
  String? loginEmail;
  String? registerEmail;

  @override
  Future<AuthResult> login(String email, String password) async {
    loginCalls++;
    loginEmail = email;
    if (failWith != null) throw AuthException(failWith!);

    return AuthResult(
      user: AuthUser(id: 1, name: 'Kyla Flores', email: email),
      token: '1|faketoken',
    );
  }

  @override
  Future<AuthResult> register(
    String name,
    String email,
    String password,
  ) async {
    registerCalls++;
    registerEmail = email;
    if (failWith != null) throw AuthException(failWith!);

    return AuthResult(
      user: AuthUser(id: 2, name: name, email: email),
      token: '1|faketoken',
    );
  }

  @override
  Future<({String url, String state})> microsoftStart() async {
    microsoftCalls++;
    if (failWith != null) throw AuthException(failWith!);

    return (
      url: 'https://login.microsoftonline.com/authorize',
      state: 'state123',
    );
  }

  @override
  Future<AuthResult> microsoftFinish(String state) async {
    if (failWith != null) throw AuthException(failWith!);

    return AuthResult(
      user: const AuthUser(
        id: 3,
        name: 'Kyla Flores',
        email: 'kyla@example.com',
      ),
      token: '1|msftoken',
    );
  }

  @override
  Future<AuthUser?> restoreSession() async => null;

  @override
  Future<void> logout() async {}

  @override
  void close() {}
}

/// A TokenStore whose removal fails, so cleanup failures can be observed
/// through the application shell. The sign-out marker still works, so the
/// app can record that the rescuee asked to sign out.
class _FailingClearStore implements TokenStore {
  String? value;
  bool signOutPending = false;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String token) async => value = token;

  @override
  Future<void> clear() async => throw Exception('Storage clear failed');

  @override
  Future<bool> readSignOutPending() async => signOutPending;

  @override
  Future<void> writeSignOutPending(bool pending) async =>
      signOutPending = pending;
}

/// A service that fails in a way the login screen cannot anticipate, so the
/// generic fallback message can be verified.
class _UnexpectedFailureAuthService extends AuthService {
  @override
  Future<AuthResult> login(String email, String password) async =>
      throw StateError('unexpected internal failure');

  @override
  Future<AuthResult> register(
    String name,
    String email,
    String password,
  ) async => throw StateError('unexpected internal failure');

  @override
  Future<AuthUser?> restoreSession() async => null;

  @override
  Future<void> logout() async {}

  @override
  void close() {}
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  final emailField = find.byWidgetPredicate(
    (w) => w is LigtasTextField && w.label == 'Email',
  );
  final passwordField = find.byWidgetPredicate(
    (w) => w is LigtasTextField && w.label == 'Password',
  );
  final nameField = find.byWidgetPredicate(
    (w) => w is LigtasTextField && w.label == 'Full name',
  );
  final confirmationField = find.byWidgetPredicate(
    (w) => w is LigtasTextField && w.label == 'Confirm Password',
  );

  Future<void> pumpAt(
    WidgetTester tester,
    Size size, {
    AuthService? auth,
    ValueChanged<AuthUser>? onLoggedIn,
    ValueChanged<String>? onOpenUrl,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: LoginPage(
          auth: auth,
          onLoggedIn: onLoggedIn,
          openUrl: (url) async {
            onOpenUrl?.call(url);
            return true;
          },
        ),
      ),
    );
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (finder.evaluate().isNotEmpty) return;
    }

    fail('$finder never appeared');
  }

  Future<void> fillCredentials(
    WidgetTester tester, {
    bool register = false,
  }) async {
    if (register) await tapVisible(tester, find.text('Create an account'));
    if (register) await tester.enterText(nameField, 'Kyla Flores');
    await tester.enterText(emailField, 'kyle@campus.edu');
    await tester.enterText(passwordField, 'secret123');
    if (register) await tester.enterText(confirmationField, 'secret123');
    await tester.pump();
  }

  testWidgets('renders without overflow at 360x640', (tester) async {
    await pumpAt(tester, const Size(360, 640));
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders without overflow at 375x667', (tester) async {
    await pumpAt(tester, const Size(375, 667));
    expect(tester.takeException(), isNull);
  });

  testWidgets('log in starts disabled until both fields are filled', (
    tester,
  ) async {
    await pumpAt(tester, const Size(360, 640));

    var button = tester.widget<LigtasPrimaryButton>(
      find.byWidgetPredicate(
        (w) => w is LigtasPrimaryButton && w.label == 'Log In',
      ),
    );
    expect(button.onPressed, isNull);

    await tester.enterText(emailField, 'kyle@campus.edu');
    await tester.pump();

    button = tester.widget<LigtasPrimaryButton>(
      find.byWidgetPredicate(
        (w) => w is LigtasPrimaryButton && w.label == 'Log In',
      ),
    );
    expect(button.onPressed, isNull);

    await tester.enterText(passwordField, 'secret123');
    await tester.pump();

    button = tester.widget<LigtasPrimaryButton>(
      find.byWidgetPredicate(
        (w) => w is LigtasPrimaryButton && w.label == 'Log In',
      ),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('valid credentials call the backend and then onLoggedIn', (
    tester,
  ) async {
    final auth = FakeAuthService();
    var loggedIn = false;

    await pumpAt(
      tester,
      const Size(360, 640),
      auth: auth,
      onLoggedIn: (_) => loggedIn = true,
    );

    await fillCredentials(tester);
    await tapVisible(
      tester,
      find.byWidgetPredicate(
        (w) => w is LigtasPrimaryButton && w.label == 'Log In',
      ),
    );

    expect(auth.loginCalls, 1);
    expect(loggedIn, isTrue);
  });

  testWidgets('a rejected password shows the backend message', (tester) async {
    final auth = FakeAuthService(
      failWith: 'These credentials do not match our records.',
    );
    var loggedIn = false;

    await pumpAt(
      tester,
      const Size(360, 640),
      auth: auth,
      onLoggedIn: (_) => loggedIn = true,
    );

    await fillCredentials(tester);
    await tapVisible(
      tester,
      find.byWidgetPredicate(
        (w) => w is LigtasPrimaryButton && w.label == 'Log In',
      ),
    );

    expect(auth.loginCalls, 1);
    expect(loggedIn, isFalse);
    expect(
      find.text('These credentials do not match our records.'),
      findsOneWidget,
    );
  });

  testWidgets('creating an account posts to register', (tester) async {
    final auth = FakeAuthService();
    var loggedIn = false;

    await pumpAt(
      tester,
      const Size(360, 640),
      auth: auth,
      onLoggedIn: (_) => loggedIn = true,
    );

    await fillCredentials(tester, register: true);
    await tapVisible(tester, find.text('Create account'));

    expect(auth.registerCalls, 1);
    expect(loggedIn, isTrue);
  });

  testWidgets('confirmation is registration-only and switching never submits', (
    tester,
  ) async {
    final auth = FakeAuthService();
    await pumpAt(tester, const Size(375, 667), auth: auth);
    expect(confirmationField, findsNothing);
    expect(find.text('Log In'), findsOneWidget);
    await tapVisible(tester, find.text('Create an account'));
    expect(confirmationField, findsOneWidget);
    expect(
      tester.widget<LigtasTextField>(confirmationField).obscureText,
      isTrue,
    );
    expect(find.text('Log In'), findsNothing);
    await tapVisible(tester, find.text('Back to login'));
    expect(confirmationField, findsNothing);
    expect(find.text('Log In'), findsOneWidget);
    expect(auth.registerCalls, 0);
    expect(auth.loginCalls, 0);
  });

  for (final (confirmation, error) in [
    ('different', 'Passwords do not match'),
    ('', 'Confirm your password'),
  ]) {
    testWidgets('registration rejects confirmation "$confirmation"', (
      tester,
    ) async {
      final auth = FakeAuthService();
      await pumpAt(tester, const Size(375, 667), auth: auth);
      await fillCredentials(tester, register: true);
      await tester.enterText(confirmationField, confirmation);
      await tester.pump();
      expect(tester.state<FormState>(find.byType(Form)).validate(), isFalse);
      await tester.pump();
      expect(find.text(error), findsOneWidget);
      await tapVisible(tester, find.text('Create account'));
      expect(auth.registerCalls, 0);
      expect(auth.loginCalls, 0);
    });
  }

  for (final register in [false, true]) {
    testWidgets(
      'minimum password length is retained for registration=$register',
      (tester) async {
        final auth = FakeAuthService();
        await pumpAt(tester, const Size(375, 667), auth: auth);
        await fillCredentials(tester, register: register);
        await tester.enterText(passwordField, 'short');
        if (register) await tester.enterText(confirmationField, 'short');
        await tester.pump();
        expect(tester.state<FormState>(find.byType(Form)).validate(), isFalse);
        await tester.pump();
        expect(find.text('Password must be 8+ characters'), findsOneWidget);
        await tapVisible(
          tester,
          find.text(register ? 'Create account' : 'Log In'),
        );
        expect(auth.registerCalls, 0);
        expect(auth.loginCalls, 0);
      },
    );
  }

  testWidgets(
    'registration sends matching confirmation and disables actions while busy',
    (tester) async {
      final response = Completer<http.Response>();
      Map<String, dynamic>? payload;
      final built = auth_tests.build(
        handler: (request) {
          expect(request.url.path, '/api/auth/register');
          payload = jsonDecode(request.body) as Map<String, dynamic>;
          return response.future;
        },
      );
      try {
        await pumpAt(tester, const Size(375, 667), auth: built.auth);
        await fillCredentials(tester, register: true);
        await tapVisible(tester, find.text('Create account'));
        expect(payload, {
          'name': 'Kyla Flores',
          'email': 'kyle@campus.edu',
          'password': 'secret123',
          'password_confirmation': 'secret123',
        });
        expect(
          tester
              .widget<LigtasPrimaryButton>(find.byType(LigtasPrimaryButton))
              .loading,
          isTrue,
        );
        expect(
          tester
              .widget<LigtasSecondaryButton>(
                find.byWidgetPredicate(
                  (w) =>
                      w is LigtasSecondaryButton && w.label == 'Back to login',
                ),
              )
              .onPressed,
          isNull,
        );
        response.complete(
          auth_tests.okJson({
            'token': '1|registered',
            'user': {
              'id': 2,
              'name': 'Kyla Flores',
              'email': 'kyle@campus.edu',
            },
          }),
        );
        await tester.pumpAndSettle();
        expect(built.calls, ['POST /api/auth/register']);
        expect(built.auth.isSignedIn, isTrue);
      } finally {
        await tester.pumpWidget(const SizedBox());
        built.auth.close();
      }
    },
  );

  for (final size in [const Size(320, 480), const Size(390, 844), const Size(667, 320)]) {
    testWidgets('registration remains reachable at $size and 2x text', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final auth = FakeAuthService();
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: LoginPage(auth: auth),
        ),
      );
      await fillCredentials(tester, register: true);
      await tester.ensureVisible(confirmationField);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(confirmationField).bottom,
        lessThanOrEqualTo(size.height),
      );
      await tapVisible(tester, find.text('Create account'));
      expect(auth.registerCalls, 1);
      expect(tester.takeException(), isNull);
    });
  }

  /// Measured target device: 24069RA21C, 1220x2712 at 480 dpi → ~407x904
  /// logical. This is narrower than the 430 test size and shorter than 932,
  /// so it is the most constrained production-relevant viewport.
  testWidgets(
    'hero and form fit the measured 407x904 device canvas in light mode',
    (tester) async {
      tester.view.physicalSize = const Size(407, 904);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: LigtasTheme.light,
          home: const LoginPage(),
        ),
      );
      await tester.pumpAndSettle();
      // The hero is a Text.rich span, so assert on the semantics label
      // instead of the raw text data.
      expect(
        find.bySemanticsLabel('Stay informed. Respond together.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  /// Same canvas with the largest supported text scale. The form card uses
  /// a ConstrainedBox(maxWidth: 440), so at 407dp it is already clamped;
  /// the risk is the hero text and the Microsoft button wrapping.
  testWidgets(
    'measured 407x904 canvas stays usable with keyboard and 2x text',
    (tester) async {
      tester.view.physicalSize = const Size(407, 904);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final auth = FakeAuthService();
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(2),
              viewInsets: const EdgeInsets.symmetric(
                horizontal: 0,
                vertical: 240,
              ),
            ),
            child: child!,
          ),
          home: LoginPage(auth: auth),
        ),
      );
      await tester.pumpAndSettle();
      await fillCredentials(tester);
      await tapVisible(tester, find.text('Log In'));
      expect(auth.loginCalls, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('microsoft sign in completes and logs in', (tester) async {
    final auth = FakeAuthService();
    var loggedIn = false;
    AuthUser? authenticatedUser;
    String? openedUrl;

    await pumpAt(
      tester,
      const Size(360, 640),
      auth: auth,
      onLoggedIn: (user) {
        loggedIn = true;
        authenticatedUser = user;
      },
      onOpenUrl: (url) => openedUrl = url,
    );

    await tapVisible(
      tester,
      find.byWidgetPredicate(
        (w) =>
            w is LigtasSecondaryButton && w.label == 'Continue with Microsoft',
      ),
    );

    expect(auth.microsoftCalls, 1);
    expect(openedUrl, 'https://login.microsoftonline.com/authorize');
    expect(loggedIn, isTrue);
    expect(authenticatedUser?.id, 3);
    expect(authenticatedUser?.name, 'Kyla Flores');
    expect(authenticatedUser?.email, 'kyla@example.com');
  });

  testWidgets('failed microsoft sign in shows a message', (tester) async {
    final auth = FakeAuthService(failWith: 'Microsoft sign-in failed.');
    var loggedIn = false;

    await pumpAt(
      tester,
      const Size(360, 640),
      auth: auth,
      onLoggedIn: (_) => loggedIn = true,
    );

    await tapVisible(
      tester,
      find.byWidgetPredicate(
        (w) =>
            w is LigtasSecondaryButton && w.label == 'Continue with Microsoft',
      ),
    );

    expect(loggedIn, isFalse);
    expect(find.text('Microsoft sign-in failed.'), findsOneWidget);
  });

  testWidgets('forgot password explains how to get help', (tester) async {
    await pumpAt(tester, const Size(360, 640));

    await tapVisible(tester, find.text('Forgot password?'));

    expect(find.text('Reset password'), findsOneWidget);
    expect(find.textContaining('LigtasAlert admin'), findsOneWidget);
  });

  testWidgets(
    'invalid email shows a validation error without calling the API',
    (tester) async {
      final auth = FakeAuthService();
      await pumpAt(tester, const Size(360, 640), auth: auth);

      await tester.enterText(emailField, 'not-an-email');
      await tester.enterText(passwordField, 'secret123');
      await tester.pump();

      await tapVisible(
        tester,
        find.byWidgetPredicate(
          (w) => w is LigtasPrimaryButton && w.label == 'Log In',
        ),
      );

      expect(find.text('Enter a valid email'), findsOneWidget);
      expect(auth.loginCalls, 0);
    },
  );

  for (final register in [false, true]) {
    final action = register ? 'Create account' : 'Log In';
    for (final (input, submitted) in [
      ('user@example.com', 'user@example.com'),
      ('user+tag@example.com', 'user+tag@example.com'),
      (' user@example.com ', 'user@example.com'),
    ]) {
      testWidgets('$action accepts "$input" and submits the trimmed email', (
        tester,
      ) async {
        final auth = FakeAuthService();
        var loggedIn = false;
        await pumpAt(
          tester,
          const Size(375, 667),
          auth: auth,
          onLoggedIn: (_) => loggedIn = true,
        );
        await fillCredentials(tester, register: register);
        await tester.enterText(emailField, input);
        await tester.pump();
        await tapVisible(tester, find.text(action));

        expect(auth.loginCalls, register ? 0 : 1);
        expect(auth.registerCalls, register ? 1 : 0);
        expect(register ? auth.registerEmail : auth.loginEmail, submitted);
        expect(loggedIn, isTrue);
      });
    }

    for (final (input, error) in [
      ('', 'Enter your email'),
      ('   ', 'Enter your email'),
      ('@', 'Enter a valid email'),
      ('user@host', 'Enter a valid email'),
      ('@example.com', 'Enter a valid email'),
      ('user@', 'Enter a valid email'),
      ('user@@example.com', 'Enter a valid email'),
      ('user name@example.com', 'Enter a valid email'),
      ('user@example.', 'Enter a valid email'),
    ]) {
      testWidgets('$action rejects "$input" without calling either service', (
        tester,
      ) async {
        final auth = FakeAuthService();
        var loggedIn = false;
        await pumpAt(
          tester,
          const Size(375, 667),
          auth: auth,
          onLoggedIn: (_) => loggedIn = true,
        );
        await fillCredentials(tester, register: register);
        await tester.enterText(emailField, input);
        await tester.pump();
        if (input.trim().isEmpty) {
          final button = tester
              .widget<LigtasPrimaryButton>(
                find.byWidgetPredicate(
                  (w) => w is LigtasPrimaryButton && w.label == action,
                ),
              )
              .onPressed;
          expect(button, isNull);
          // Empty email disables both actions; validate the shared form directly.
          expect(
            tester.state<FormState>(find.byType(Form)).validate(),
            isFalse,
          );
          await tester.pump();
        } else {
          await tapVisible(tester, find.text(action));
        }

        expect(find.text(error), findsOneWidget);
        expect(auth.loginCalls, 0);
        expect(auth.registerCalls, 0);
        expect(loggedIn, isFalse);
      });
    }
  }

  testWidgets('login uses neutral email copy without unsupported promises', (
    tester,
  ) async {
    await pumpAt(tester, const Size(375, 667));
    for (final claim in [
      'Emergency? Use the alert screen without signing in.',
      'Your data stays on campus',
      'Sign in to keep your safety profile and room on file.',
    ]) {
      expect(find.text(claim), findsNothing);
    }
    expect(tester.widget<LigtasTextField>(emailField).hint, 'you@example.com');
    for (final label in [
      'Log In',
      'Create an account',
      'Continue with Microsoft',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });

  for (final register in [false, true]) {
    final endpoint = register ? '/api/auth/register' : '/api/auth/login';
    final action = register ? 'Create account' : 'Log In';
    for (final (user, name, email) in [
      (
        {'id': 41, 'name': 'Returned Rescuee', 'email': 'returned@example.net'},
        'Returned Rescuee',
        'returned@example.net',
      ),
      (
        {'id': 42, 'name': '   ', 'email': 'returned@example.net'},
        'Name unavailable',
        'returned@example.net',
      ),
      (
        {'id': 43, 'name': 'Returned Rescuee'},
        'Returned Rescuee',
        'Email unavailable',
      ),
    ]) {
      testWidgets('$action immediately supplies Account with $user', (
        tester,
      ) async {
        final built = auth_tests.build(
          handler: (request) {
            expect(request.url.path, endpoint);
            return auth_tests.json({'user': user, 'token': '1|fresh'});
          },
        );
        try {
          await tester.pumpWidget(LigtasApp(auth: built.auth));
          await tester.pumpAndSettle();
          await fillCredentials(tester, register: register);
          await tapVisible(tester, find.text(action));
          await tester.pumpAndSettle();
          expect(find.byType(BottomShell), findsOneWidget);
          await tester.tap(find.byIcon(Icons.person_rounded));
          await tester.pumpAndSettle();
          expect(find.text(name), findsOneWidget);
          expect(find.text(email), findsOneWidget);
          expect(find.text('Kyla Flores'), findsNothing);
          expect(find.text('kyle@campus.edu'), findsNothing);
          expect(find.text('Safety profile'), findsNothing);
          expect(find.text('Default room'), findsNothing);
          expect(built.calls, ['POST $endpoint']);
          expect(built.auth.token, '1|fresh');
          expect(await built.store.read(), '1|fresh');
        } finally {
          await tester.pumpWidget(const SizedBox());
          built.auth.close();
        }
      });
    }
  }

  testWidgets(
    'restored session supplies Account without another profile request',
    (tester) async {
      final built = auth_tests.build(
        store: MemoryTokenStore('1|restored'),
        handler: (request) {
          expect(request.headers['Authorization'], 'Bearer 1|restored');
          return auth_tests.json({
            'user': {
              'id': 44,
              'name': 'Restored Rescuee',
              'email': 'restored@example.net',
            },
          });
        },
      );
      try {
        await tester.pumpWidget(LigtasApp(auth: built.auth));
        await tester.pumpAndSettle();
        expect(find.byType(BottomShell), findsOneWidget);
        await tester.tap(find.byIcon(Icons.person_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Restored Rescuee'), findsOneWidget);
        expect(find.text('restored@example.net'), findsOneWidget);
        expect(built.calls, ['GET /api/auth/me']);
      } finally {
        await tester.pumpWidget(const SizedBox());
        built.auth.close();
      }
    },
  );

  testWidgets(
    'logout clears the real session and removes Account before another login',
    (tester) async {
      var loginCount = 0;
      final built = auth_tests.build(
        handler: (request) {
          if (request.url.path == '/api/auth/logout') {
            expect(request.headers['Authorization'], 'Bearer 1|fresh');
            return auth_tests.json({'message': 'Signed out.'});
          }
          expect(request.url.path, '/api/auth/login');
          loginCount++;
          return auth_tests.json({
            'token': '1|fresh',
            'user': loginCount == 1
                ? {
                    'id': 45,
                    'name': 'First Rescuee',
                    'email': 'first@example.net',
                  }
                : {'id': 46},
          });
        },
      );
      try {
        await tester.pumpWidget(LigtasApp(auth: built.auth));
        await tester.pumpAndSettle();
        await fillCredentials(tester);
        await tapVisible(tester, find.text('Log In'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.person_rounded));
        await tester.pumpAndSettle();
        expect(find.text('First Rescuee'), findsOneWidget);
        await tapVisible(tester, find.text('Sign out'));
        await tester.pumpAndSettle();
        expect(built.auth.isSignedIn, isFalse);
        expect(await built.store.read(), isNull);
        expect(find.byType(LoginPage), findsOneWidget);
        expect(find.byType(BottomShell, skipOffstage: false), findsNothing);
        expect(find.byType(AccountPage, skipOffstage: false), findsNothing);
        expect(find.text('First Rescuee', skipOffstage: false), findsNothing);
        expect(
          find.text('first@example.net', skipOffstage: false),
          findsNothing,
        );
        await fillCredentials(tester);
        await tapVisible(tester, find.text('Log In'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.person_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Name unavailable'), findsOneWidget);
        expect(find.text('Email unavailable'), findsOneWidget);
        expect(find.text('First Rescuee', skipOffstage: false), findsNothing);
        expect(built.calls, [
          'POST /api/auth/login',
          'POST /api/auth/logout',
          'POST /api/auth/login',
        ]);
      } finally {
        await tester.pumpWidget(const SizedBox());
        built.auth.close();
      }
    },
  );

  testWidgets('expired tracking returns to sign-in once without resending', (
    tester,
  ) async {
    final logoutResponse = Completer<http.Response>();
    var revocations = 0;
    final built = auth_tests.build(
      store: MemoryTokenStore('1|expired'),
      handler: (request) {
        if (request.url.path == '/api/auth/logout') {
          revocations++;
          return logoutResponse.future;
        }
        expect(request.url.path, '/api/auth/me');
        return auth_tests.json({
          'user': {'id': 1, 'name': 'Kyla', 'email': 'kyla@example.com'},
        });
      },
    );
    var sends = 0;
    var polls = 0;
    final api = AlertApi(
      token: '1|expired',
      client: MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer 1|expired');
        if (request.method == 'POST') {
          sends++;
          return http.Response(
            jsonEncode({
              'data': {
                'id': 77,
                'user_id': 1,
                'facility': 'MCC MAIN',
                'type': 'Medical',
                'location': 'Room 204',
                'details': '',
                'status': 'acknowledged',
                'open': true,
                'response_seconds': 12,
                'created_at': null,
                'acknowledged_at': null,
                'resolved_at': null,
              },
            }),
            201,
          );
        }
        polls++;
        return http.Response('{"message":"Unauthenticated"}', 401);
      }),
    );
    try {
      await tester.pumpWidget(LigtasApp(auth: built.auth));
      await tester.pumpAndSettle();
      final home = tester.widget<HomePage>(find.byType(HomePage));
      Navigator.of(tester.element(find.byType(HomePage))).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              HomePage(auth: built.auth, api: api, onSignOut: home.onSignOut),
        ),
      );
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Medical'));
      final send = tester.widget<Semantics>(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Send alert',
        ),
      );
      send.properties.onTap!();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(AlertStatusPage), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(find.textContaining('session has expired'), findsOneWidget);
      expect(
        built.auth.isSignedIn,
        isTrue,
        reason: 'Keep the last known alert visible until the user leaves.',
      );
      await tester.ensureVisible(find.text('Return to sign-in'));
      await tester.pump();
      final action = tester
          .widget<LigtasSecondaryButton>(
            find.byWidgetPredicate(
              (w) =>
                  w is LigtasSecondaryButton && w.label == 'Return to sign-in',
            ),
          )
          .onPressed!;
      action();
      action();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(revocations, 1);
      expect(
        find.byType(BottomShell, skipOffstage: false),
        findsNothing,
        reason: 'Do not leave an expired shell usable while logout is pending.',
      );
      expect(
        find.byType(LoginPage),
        findsNothing,
        reason: 'Do not accept a new login before old-token cleanup finishes.',
      );
      logoutResponse.complete(auth_tests.okJson({'message': 'Signed out.'}));
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(HomePage, skipOffstage: false), findsNothing);
      expect(find.byType(AlertStatusPage, skipOffstage: false), findsNothing);
      expect(await built.store.read(), isNull);
      expect(await built.store.readSignOutPending(), isFalse);
      expect(built.auth.isSignedIn, isFalse);
      await tester.pump(const Duration(minutes: 5));
      expect(polls, 1);
      expect(sends, 1);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox());
      built.auth.close();
      api.close();
    }
  });

  testWidgets(
    'a failed sign-in shows a readable message and re-enables the form',
    (tester) async {
      final auth = FakeAuthService(
        failWith: 'The rescue service took too long.',
      );
      await pumpAt(tester, const Size(375, 667), auth: auth);
      await fillCredentials(tester);

      await tapVisible(tester, find.text('Log In'));
      await tester.pumpAndSettle();

      expect(find.text('The rescue service took too long.'), findsOneWidget);
      final button = tester.widget<LigtasPrimaryButton>(
        find.byWidgetPredicate(
          (w) => w is LigtasPrimaryButton && w.label == 'Log In',
        ),
      );
      expect(button.onPressed, isNotNull);
    },
  );

  testWidgets('an unexpected sign-in failure shows a generic message', (
    tester,
  ) async {
    final auth = _UnexpectedFailureAuthService();
    await pumpAt(tester, const Size(375, 667), auth: auth);
    await fillCredentials(tester);

    await tapVisible(tester, find.text('Log In'));
    await tester.pumpAndSettle();

    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
    expect(
      tester.takeException(),
      isNull,
      reason: 'the unexpected error must not escape unhandled',
    );
    final button = tester.widget<LigtasPrimaryButton>(
      find.byWidgetPredicate(
        (w) => w is LigtasPrimaryButton && w.label == 'Log In',
      ),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('an unexpected registration failure shows a generic message', (
    tester,
  ) async {
    final auth = _UnexpectedFailureAuthService();
    await pumpAt(tester, const Size(375, 667), auth: auth);
    await fillCredentials(tester, register: true);

    await tapVisible(tester, find.text('Create account'));
    await tester.pumpAndSettle();

    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed sign-in leaves the app on the login screen', (
    tester,
  ) async {
    final auth = FakeAuthService(failWith: 'These credentials do not match.');
    await tester.pumpWidget(LigtasApp(auth: auth));
    await waitFor(tester, emailField);
    await fillCredentials(tester);

    await tapVisible(tester, find.text('Log In'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(BottomShell), findsNothing);
    expect(find.text('These credentials do not match.'), findsOneWidget);
  });

  testWidgets('a failed session restore still reaches the login screen', (
    tester,
  ) async {
    final built = auth_tests.build(
      store: _FailingClearStore()..value = '1|stored',
      handler: (_) async => auth_tests.json({'message': 'Unauthorized.'}, 401),
    );
    try {
      await tester.pumpWidget(LigtasApp(auth: built.auth));
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(BottomShell), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox());
      built.auth.close();
    }
  });

  for (final temporary in [true, false]) {
    testWidgets('restore failure feedback distinguishes temporary=$temporary', (
      tester,
    ) async {
      final store = MemoryTokenStore('1|saved');
      final built = auth_tests.build(
        store: store,
        handler: (_) async => throw (temporary
            ? http.ClientException('private transport details')
            : StateError('private internal details')),
      );
      try {
        await tester.pumpWidget(LigtasApp(auth: built.auth));
        await tester.pumpAndSettle();
        expect(find.byType(LoginPage), findsOneWidget);
        expect(find.byType(BottomShell), findsNothing);
        expect(
          find.textContaining(
            temporary
                ? 'temporarily unavailable'
                : 'could not verify your saved session',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('private'), findsNothing);
        expect(await store.read(), '1|saved');
        expect(built.auth.isSignedIn, isFalse);
      } finally {
        await tester.pumpWidget(const SizedBox());
        built.auth.close();
      }
    });
  }

  testWidgets('a failed sign-out does not leave a stale authenticated shell', (
    tester,
  ) async {
    final built = auth_tests.build(
      store: _FailingClearStore(),
      handler: (request) async {
        if (request.url.path.endsWith('/logout')) {
          return auth_tests.json({'message': 'Signed out.'});
        }
        return auth_tests.json({
          'token': '1|fresh',
          'user': {
            'id': 1,
            'name': 'First Rescuee',
            'email': 'first@example.net',
          },
        });
      },
    );
    try {
      await tester.pumpWidget(LigtasApp(auth: built.auth));
      await tester.pumpAndSettle();
      await fillCredentials(tester);
      await tapVisible(tester, find.text('Log In'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.person_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Sign out'), findsOneWidget);

      await tapVisible(tester, find.text('Sign out'));
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(BottomShell, skipOffstage: false), findsNothing);
      expect(find.text('Sign out'), findsNothing);
    } finally {
      await tester.pumpWidget(const SizedBox());
      built.auth.close();
    }
  });

  testWidgets('a failed sign-out is not undone by the next launch', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = _FailingClearStore();
    final first = auth_tests.build(
      store: store,
      handler: (request) async {
        if (request.url.path.endsWith('/logout')) {
          // The server-side revocation fails too, as in the Phase G repro.
          return auth_tests.json({'message': 'Server error.'}, 500);
        }
        return auth_tests.json({
          'token': '1|sticky',
          'user': {
            'id': 1,
            'name': 'First Rescuee',
            'email': 'first@example.net',
          },
        });
      },
    );
    final second = auth_tests.build(
      store: store,
      handler: (_) async => auth_tests.json({
        'user': {
          'id': 1,
          'name': 'First Rescuee',
          'email': 'first@example.net',
        },
      }),
    );
    try {
      await tester.pumpWidget(LigtasApp(auth: first.auth));
      await tester.pumpAndSettle();
      await fillCredentials(tester);
      await tapVisible(tester, find.text('Log In'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.person_rounded));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sign out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(
        store.signOutPending,
        isTrue,
        reason: 'the sign-out intent must be recorded before the removal',
      );

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(LigtasApp(auth: second.auth));
      await tester.pumpAndSettle();

      expect(
        find.byType(LoginPage),
        findsOneWidget,
        reason: 'a credential pending sign-out must never sign in again',
      );
      expect(find.byType(BottomShell, skipOffstage: false), findsNothing);
      expect(second.calls.where((call) => call.contains('/auth/me')), isEmpty);
      expect(second.auth.isSignedIn, isFalse);
    } finally {
      await tester.pumpWidget(const SizedBox());
      first.auth.close();
      second.auth.close();
    }
  });

  testWidgets('logging in navigates to HomePage', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final auth = FakeAuthService();
    await tester.pumpWidget(LigtasApp(auth: auth));

    await waitFor(tester, emailField);

    await tester.enterText(emailField, 'kyle@campus.edu');
    await tester.enterText(passwordField, 'secret123');
    await tester.pump();

    await tapVisible(
      tester,
      find.byWidgetPredicate(
        (w) => w is LigtasPrimaryButton && w.label == 'Log In',
      ),
    );

    expect(find.byType(HomePage), findsOneWidget);
    expect(emailField, findsNothing);
  });
}
