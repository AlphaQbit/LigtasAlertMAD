import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligtasalert/home_page.dart';
import 'package:ligtasalert/login_page.dart';
import 'package:ligtasalert/design/widgets/primary_button.dart';

import 'home_page_test.dart' show RecordingAlertApi;
import 'test_utils.dart';

void main() {
  testWidgets(
    'Send Alert exposes tap and hold actions to assistive technology',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final api = RecordingAlertApi();
      try {
        await tester.pumpWidget(MaterialApp(home: HomePage(api: api)));
        await tapVisible(tester, find.text('Medical'));
        final button = find.byType(LigtasPrimaryButton);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        final wrapper = find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.label == 'Send alert',
        );
        final data = tester.getSemantics(wrapper).getSemanticsData();
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        expect(data.hasAction(SemanticsAction.longPress), isTrue);
        expect(api.sentType, isNull);
        await tester.pumpWidget(const SizedBox());
      } finally {
        semantics.dispose();
        api.close();
      }
    },
  );
  testWidgets(
    'form fields retain their accessible labels after entering values',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(const MaterialApp(home: LoginPage()));
        final fields = find.byType(EditableText);
        for (final (index, label, value) in [
          (0, 'Email', 'demo@example.com'),
          (1, 'Password', 'example-password'),
        ]) {
          await tester.enterText(find.byType(TextFormField).at(index), value);
          await tester.pump();
          expect(tester.getSemantics(fields.at(index)).label, contains(label));
        }
      } finally {
        semantics.dispose();
      }
    },
  );

  for (final size in [
    const Size(320, 480),
    const Size(375, 667),
    const Size(430, 932),
    const Size(667, 320),
  ]) {
    for (final login in [true, false]) {
      testWidgets(
        '${login ? 'login' : 'alert'} controls remain reachable with keyboard at $size',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          tester.view.viewInsets = FakeViewPadding(bottom: size.height * .4);
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData.dark(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(2)),
                child: child!,
              ),
              home: login ? const LoginPage() : const HomePage(),
            ),
          );
          final field = find.byType(TextFormField).last;
          await tester.showKeyboard(field);
          await tester.ensureVisible(field);
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
          final action = login
              ? find.text('Continue with Microsoft')
              : find.byType(LigtasPrimaryButton);
          await tester.ensureVisible(action);
          await tester.pump(const Duration(milliseconds: 100));
          final rect = tester.getRect(action);
          expect(rect.top, greaterThanOrEqualTo(0));
          expect(rect.bottom, lessThanOrEqualTo(size.height * .6 + 1));
          expect(tester.takeException(), isNull);
        },
      );
    }
    testWidgets(
      'reset and alert dialog actions remain reachable at $size with 2x text',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        Widget app(Widget page) => MaterialApp(
          theme: ThemeData.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: page,
        );
        await tester.pumpWidget(app(const LoginPage()));
        await tapVisible(tester, find.text('Forgot password?'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Got it').hitTestable(), findsOneWidget);
        await tapVisible(tester, find.text('Got it'));
        final api = RecordingAlertApi();
        await tester.pumpWidget(app(HomePage(api: api)));
        await tapVisible(tester, find.text('Medical'));
        final button = find.byType(LigtasPrimaryButton);
        final send = tester
            .widgetList<Semantics>(
              find.ancestor(of: button, matching: find.byType(Semantics)),
            )
            .firstWhere((widget) => widget.properties.label == 'Send alert');
        send.properties.onTap!();
        await tester.pumpAndSettle();
        // Content clipping also reproduces in HEAD; this gate covers actions only.
        expect(find.text('Cancel').hitTestable(), findsOneWidget);
        expect(find.text('Send').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tapVisible(tester, find.text('Cancel'));
        expect(api.sentType, isNull);
        await tester.pumpWidget(const SizedBox());
        api.close();
      },
    );
  }
}
