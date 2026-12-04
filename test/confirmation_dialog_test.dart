import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligtasalert/alert_status_page.dart';
import 'package:ligtasalert/design/widgets/primary_button.dart';
import 'package:ligtasalert/home_page.dart';
import 'package:ligtasalert/main.dart';
import 'package:ligtasalert/services/alert_api.dart';

import 'home_page_test.dart' show FakeAuthService, RecordingAlertApi;
import 'test_utils.dart';

const _longLocation =
    'Second floor science laboratory, beside the east stairwell and accessible '
    'exit, past the library corridor and the student services reception area';

Future<void> _openConfirmation(WidgetTester tester, RecordingAlertApi api,
    {Size size = const Size(375, 667),
    double scale = 1,
    String location = 'Room 214',
    bool insets = false}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(LigtasApp(auth: FakeAuthService()));
  await tester.pump();
  final theme = tester.widget<MaterialApp>(find.byType(MaterialApp)).theme;
  await tester.pumpWidget(MaterialApp(
    theme: theme,
    builder: (context, child) => MediaQuery(
      data:
          MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: HomePage(api: api),
  ));
  await tester.enterText(find.byType(TextFormField), location);
  await tester.pump(const Duration(milliseconds: 350));
  await tapVisible(tester, find.text('Medical'));
  await tester.ensureVisible(find.byType(LigtasPrimaryButton));
  await tester.pumpAndSettle();
  if (insets) {
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 16);
    tester.view.padding = const FakeViewPadding(top: 24);
    tester.view.viewInsets = FakeViewPadding(bottom: size.height * .25);
    await tester.pumpAndSettle();
  }
  final send = tester.widget<Semantics>(find.byWidgetPredicate((widget) =>
      widget is Semantics && widget.properties.label == 'Send alert'));
  send.properties.onTap!();
  await tester.pumpAndSettle();
  expect(api.sentType, isNull, reason: 'Opening must never submit an alert.');
}

void _expectInside(Rect inner, Rect outer) {
  expect(inner.left, greaterThanOrEqualTo(outer.left - 1));
  expect(inner.right, lessThanOrEqualTo(outer.right + 1));
  expect(inner.top, greaterThanOrEqualTo(outer.top - 1));
  expect(inner.bottom, lessThanOrEqualTo(outer.bottom + 1));
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  for (final size in [
    const Size(320, 480),
    const Size(375, 667),
    const Size(430, 932),
    const Size(667, 320),
  ]) {
    for (final scale in [1.0, 2.0]) {
      for (final longText in [false, true]) {
        testWidgets(
            'confirmation text and actions are reachable at $size, ${scale}x, long/insets=$longText',
            (tester) async {
          final api = RecordingAlertApi();
          try {
            final location = longText ? _longLocation : 'Room 214';
            await _openConfirmation(tester, api,
                size: size, scale: scale, location: location, insets: longText);
            final safeBounds = Rect.fromLTRB(0, longText ? 24 : 0, size.width,
                longText ? size.height * .75 : size.height);
            final title = find.text('Send alert?');
            await tester.ensureVisible(title);
            await tester.pumpAndSettle();
            _expectInside(tester.getRect(title), safeBounds);
            final dialogScroll = find.descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(SingleChildScrollView));
            if (dialogScroll.evaluate().isNotEmpty) {
              _expectInside(
                  tester.getRect(title), tester.getRect(dialogScroll));
            }

            final description =
                find.text('Send a Medical alert from MCC MAIN at $location?');
            final paragraph = tester.renderObject<RenderParagraph>(description);
            final boxes = paragraph.getBoxesForSelection(TextSelection(
                baseOffset: 0,
                extentOffset: paragraph.text.toPlainText().length));
            expect(
                boxes.last.bottom, lessThanOrEqualTo(paragraph.size.height + 1),
                reason: 'All lines must be laid out, not clipped: '
                    'last line bottom=${boxes.last.bottom}, '
                    'text height=${paragraph.size.height}.');
            expect(paragraph.didExceedMaxLines, isFalse);
            final textLength = paragraph.text.toPlainText().length;
            final first = paragraph
                .getBoxesForSelection(
                    const TextSelection(baseOffset: 0, extentOffset: 1))
                .first;
            final last = paragraph
                .getBoxesForSelection(TextSelection(
                    baseOffset: textLength - 1, extentOffset: textLength))
                .last;
            for (final (alignment, box) in [(0.0, first), (1.0, last)]) {
              await Scrollable.ensureVisible(tester.element(description),
                  alignment: alignment);
              await tester.pumpAndSettle();
              final scroll = find.ancestor(
                  of: description,
                  matching: find.byType(SingleChildScrollView));
              final visible = scroll.evaluate().isEmpty
                  ? safeBounds
                  : tester.getRect(scroll.first).intersect(safeBounds);
              _expectInside(
                  box.toRect().shift(paragraph.localToGlobal(Offset.zero)),
                  visible);
            }
            for (final label in ['Cancel', 'Send']) {
              final button = find.widgetWithText(TextButton, label);
              _expectInside(tester.getRect(button), safeBounds);
              expect(button.hitTestable(), findsOneWidget);
              expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
              expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
            }
            expect(tester.takeException(), isNull);
            await tester.tap(find.text('Cancel'));
            await tester.pumpAndSettle();
            expect(find.byType(AlertDialog), findsNothing);
            expect(api.sentType, isNull);
          } finally {
            await tester.pumpWidget(const SizedBox());
            api.close();
          }
        });
      }
    }
  }

  for (final back in [false, true]) {
    testWidgets('${back ? 'Back' : 'barrier'} dismissal never submits',
        (tester) async {
      final api = RecordingAlertApi();
      try {
        await _openConfirmation(tester, api);
        if (back) {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tapAt(const Offset(5, 5));
        }
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(api.sentType, isNull);
      } finally {
        await tester.pumpWidget(const SizedBox());
        api.close();
      }
    });
  }

  testWidgets('Send submits once and stays disabled while awaiting the result',
      (tester) async {
    final pending = Completer<Alert>();
    var calls = 0;
    final api = RecordingAlertApi()
      ..onSend = (facility, type, location) {
        calls++;
        return pending.future;
      };
    try {
      await _openConfirmation(tester, api,
          size: const Size(320, 480), scale: 2);
      await tester.tap(find.text('Send'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(calls, 1);
      expect(api.sentFacility, 'MCC MAIN');
      expect(api.sentType, 'Medical');
      expect(api.sentLocation, 'Room 214');
      expect(find.byType(AlertDialog), findsNothing);
      final send = tester.widget<Semantics>(find.byWidgetPredicate((widget) =>
          widget is Semantics && widget.properties.label == 'Send alert'));
      expect(send.properties.enabled, isFalse);
      expect(send.properties.onTap, isNull);
      expect(send.properties.onLongPress, isNull);
      await tester.tapAt(tester.getCenter(find.byType(LigtasPrimaryButton)));
      await tester.pump(const Duration(milliseconds: 1200));
      expect(calls, 1);
      pending.complete(const Alert(
          id: 7,
          userId: 1,
          facility: 'MCC MAIN',
          type: 'Medical',
          location: 'Room 214',
          status: 'active',
          open: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlertStatusPage), findsOneWidget);
      expect(calls, 1);
    } finally {
      await tester.pumpWidget(const SizedBox());
      api.close();
    }
  });
}
