import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligtasalert/design/app_theme.dart';
import 'package:ligtasalert/design/widgets/campus_header.dart';
import 'package:ligtasalert/design/widgets/form_field.dart';
import 'package:ligtasalert/design/widgets/primary_button.dart';
import 'package:ligtasalert/login_page.dart';
import 'package:ligtasalert/services/auth_service.dart';

import 'login_page_test.dart' show FakeAuthService;

void main() {
  testWidgets('login hides Full name while registration keeps it', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: LigtasTheme.light, home: const LoginPage()),
    );
    expect(find.text('Full name'), findsNothing);

    await tester.ensureVisible(find.text('Create an account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    expect(find.text('Full name'), findsOneWidget);
  });

  testWidgets('login presents the approved campus hero before its form', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: LigtasTheme.light, home: const LoginPage()),
    );
    expect(find.text('MCC SYSTEM'), findsOneWidget);
    expect(find.text('Stay informed.\nRespond together.'), findsOneWidget);
    for (final label in [
      'Real-time alerts',
      'Campus-wide reach',
      'Response team ready',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    final images = tester.widgetList<Image>(find.byType(Image));
    expect(
      images.any(
        (image) =>
            image.image is ResizeImage &&
            ((image.image as ResizeImage).imageProvider as AssetImage)
                    .assetName ==
                'assets/images/school-cover-dark.jpg',
      ),
      isTrue,
    );
    expect(
      images.any(
        (image) =>
            image.image is ResizeImage &&
            ((image.image as ResizeImage).imageProvider as AssetImage)
                    .assetName ==
                'assets/images/ligtasLOGO.png',
      ),
      isTrue,
    );
    expect(
      tester.getRect(find.byType(CampusHeader)).bottom,
      lessThan(tester.getRect(find.text('Welcome back')).top),
    );
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text('Continue with Microsoft'), findsOneWidget);
    expect(find.text('Create an account'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    for (final size in [
      const Size(320, 480),
      const Size(375, 667),
      const Size(430, 932),
      const Size(1024, 768),
    ]) {
      testWidgets(
        'hero and form fit $size in ${dark ? 'dark' : 'light'} mode',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? LigtasTheme.dark : LigtasTheme.light,
              home: const LoginPage(),
            ),
          );
          expect(tester.takeException(), isNull);
          expect(
            tester.getRect(find.byType(CampusHeader)).left,
            greaterThanOrEqualTo(0),
          );
          expect(
            tester.getRect(find.byType(CampusHeader)).right,
            lessThanOrEqualTo(size.width),
          );
          await tester.ensureVisible(find.text('Welcome back'));
          await tester.pumpAndSettle();
          expect(
            tester.getRect(find.text('Welcome back')).bottom,
            lessThanOrEqualTo(size.height),
          );
          for (final label in ['Email', 'Password']) {
            final field = _field(label);
            await tester.ensureVisible(field);
            await tester.pumpAndSettle();
            expect(
              tester.getRect(field).bottom,
              lessThanOrEqualTo(size.height),
            );
            final input = tester.widget<TextField>(
              find.descendant(of: field, matching: find.byType(TextField)),
            );
            expect(
              input.style!.color,
              (dark ? LigtasTheme.dark : LigtasTheme.light)
                  .colorScheme
                  .onSurface,
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'small ${dark ? 'dark' : 'light'} login remains usable with keyboard and 2x text',
      (tester) async {
        const size = Size(320, 480);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
        tester.view.viewInsets = const FakeViewPadding(bottom: 190);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? LigtasTheme.dark : LigtasTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: const LoginPage(),
          ),
        );
        for (final label in ['Email', 'Password']) {
          final field = _field(label);
          await tester.ensureVisible(field);
          await tester.pumpAndSettle();
          await tester.enterText(
            field,
            label == 'Password' ? 'secret123' : 'demo',
          );
          await tester.pumpAndSettle();
          final editable = find.descendant(
            of: field,
            matching: find.byType(EditableText),
          );
          await tester.ensureVisible(editable);
          await tester.pumpAndSettle();
          expect(tester.getRect(editable).top, greaterThanOrEqualTo(24));
          expect(tester.getRect(editable).bottom, lessThanOrEqualTo(290));
        }
        for (final label in [
          'Forgot password?',
          'Log In',
          'Continue with Microsoft',
          'Create an account',
        ]) {
          await tester.ensureVisible(find.text(label));
          await tester.pumpAndSettle();
          expect(find.text(label).hitTestable(), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '${dark ? 'dark' : 'light'} login keeps password, loading and error feedback',
      (tester) async {
        final auth = _PendingAuth();
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? LigtasTheme.dark : LigtasTheme.light,
            home: LoginPage(auth: auth),
          ),
        );
        await tester.enterText(_field('Email'), 'demo@example.invalid');
        await tester.enterText(_field('Password'), 'secret123');
        final toggle = find.byTooltip('Show password');
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        final password = find.descendant(
          of: _field('Password'),
          matching: find.byType(EditableText),
        );
        expect(tester.widget<EditableText>(password).obscureText, isFalse);
        final login = find.text('Log In');
        await tester.ensureVisible(login);
        await tester.pumpAndSettle();
        await tester.tap(login);
        await tester.pump();
        expect(
          tester
              .widget<LigtasPrimaryButton>(find.byType(LigtasPrimaryButton))
              .loading,
          isTrue,
        );
        auth.response.completeError(
          AuthException('Sign-in could not be completed.'),
        );
        await tester.pumpAndSettle();
        expect(find.text('Sign-in could not be completed.'), findsOneWidget);
        expect(
          tester
              .widget<LigtasPrimaryButton>(find.byType(LigtasPrimaryButton))
              .loading,
          isFalse,
        );
      },
    );
  }
}

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is LigtasTextField && widget.label == label,
);

class _PendingAuth extends FakeAuthService {
  final response = Completer<AuthResult>();

  @override
  Future<AuthResult> login(String email, String password) => response.future;
}
