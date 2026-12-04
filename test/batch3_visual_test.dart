import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligtasalert/design/app_theme.dart';
import 'package:ligtasalert/home_page.dart';
import 'package:ligtasalert/login_page.dart';
import 'package:ligtasalert/design/tokens.dart';
import 'package:ligtasalert/design/widgets/form_field.dart';
import 'package:ligtasalert/design/widgets/primary_button.dart';
import 'package:ligtasalert/design/widgets/secondary_button.dart';
import 'package:ligtasalert/design/widgets/status_card.dart';
import 'package:ligtasalert/alert_status_page.dart';
import 'package:ligtasalert/services/alert_api.dart';

import 'test_utils.dart';
import 'home_page_test.dart' show RecordingAlertApi;

void main() {
  testWidgets(
    'early release still sends nothing and accessible confirmation sends once',
    (tester) async {
      var calls = 0;
      final api = RecordingAlertApi()
        ..onSend = (facility, type, location) async {
          calls++;
          return Alert.fromJson({
            'id': 1,
            'facility': facility,
            'type': type,
            'location': location,
            'status': 'active',
            'open': true,
          });
        };
      await tester.pumpWidget(MaterialApp(home: HomePage(api: api)));
      await tapVisible(tester, find.text('Medical'));
      final button = find.byType(LigtasPrimaryButton);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(tester.getCenter(button));
      await tester.pump(const Duration(milliseconds: 500));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(api.sentType, isNull);
      final semantics = tester
          .widgetList<Semantics>(
            find.ancestor(of: button, matching: find.byType(Semantics)),
          )
          .firstWhere((widget) => widget.properties.label == 'Send alert');
      semantics.properties.onTap!();
      await tester.pumpAndSettle();
      expect(find.text('Send alert?'), findsOneWidget);
      expect(api.sentType, isNull);
      await tester.tap(find.text('Send'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(api.sentFacility, 'MCC MAIN');
      expect(api.sentType, 'Medical');
      expect(api.sentLocation, 'MCC MAIN (exact room not provided)');
      expect(calls, 1);
      expect(find.byType(AlertStatusPage), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      api.close();
    },
  );
  testWidgets('login fields and actions use dark WEB surfaces', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: LigtasTheme.dark, home: const LoginPage()),
    );
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.decoration!.fillColor, LigtasColors.darkFieldBackground);
      expect(field.style!.color, LigtasColors.darkTextPrimary);
    }
    for (final button in tester.widgetList<LigtasSecondaryButton>(
      find.byType(LigtasSecondaryButton),
    )) {
      final surface = tester
          .widgetList<Container>(
            find.descendant(
              of: find.byWidget(button),
              matching: find.byType(Container),
            ),
          )
          .first;
      expect(
        (surface.decoration as BoxDecoration).color,
        LigtasColors.darkFieldBackground,
      );
    }
    final wordmark = tester.widget<Text>(find.text('LigtasAlert'));
    expect(wordmark.textSpan, isNotNull);
  });

  for (final size in [
    const Size(320, 480),
    const Size(375, 667),
    const Size(407, 904),
    const Size(430, 932),
    const Size(667, 320),
  ]) {
    for (final scale in [1.0, 2.0]) {
      for (final login in [true, false]) {
        testWidgets(
          '${login ? 'login' : 'alert'} fits $size at ${scale}x text',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            await tester.pumpWidget(
              MaterialApp(
                theme: LigtasTheme.dark,
                home: MediaQuery(
                  data: MediaQueryData(
                    size: size,
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: login ? const LoginPage() : const HomePage(),
                ),
              ),
            );
            expect(tester.takeException(), isNull);
            if (login) {
              for (final label in [
                'Forgot password?',
                'Continue with Microsoft',
                'Create an account',
              ]) {
                await tester.ensureVisible(find.text(label));
                await tester.pumpAndSettle();
                final paragraph = tester.renderObject<RenderParagraph>(
                  find.text(label),
                );
                expect(paragraph.didExceedMaxLines, isFalse);
                expect(tester.takeException(), isNull);
              }
            } else {
              final dropdown = find.byType(DropdownButtonFormField<String>);
              await tapVisible(tester, dropdown);
              await tapVisible(tester, find.text('MCC MADAPDAP').last);
              await tester.pumpAndSettle();
              final selected = find.descendant(
                of: dropdown,
                matching: find.text('MCC MADAPDAP'),
              );
              expect(selected, findsOneWidget);
              expect(
                tester
                    .renderObject<RenderParagraph>(selected)
                    .didExceedMaxLines,
                isFalse,
              );
              final labelRect = tester.getRect(selected);
              final fieldRect = tester.getRect(dropdown);
              expect(fieldRect.contains(labelRect.topLeft), isTrue);
              expect(
                fieldRect.contains(
                  labelRect.bottomRight - const Offset(.1, .1),
                ),
                isTrue,
              );
              expect(
                tester
                    .widget<DropdownButton<String>>(
                      find.byType(DropdownButton<String>),
                    )
                    .dropdownColor,
                LigtasColors.darkFieldBackground,
              );
              for (final label in [
                'Lockdown',
                'Fire',
                'Medical',
                'Evacuation',
              ]) {
                await tapVisible(tester, find.text(label));
                expect(tester.takeException(), isNull);
              }
              await tester.ensureVisible(find.byType(LigtasPrimaryButton));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
          },
        );
      }
    }
  }

  testWidgets('shared widgets retain light defaults and support dark opt-in', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LigtasTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                LigtasTextField(label: 'Light'),
                LigtasSecondaryButton(label: 'Secondary', onPressed: () {}),
                LigtasStatusCard(child: Text('Card')),
              ],
            ),
          ),
        ),
      ),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration!.fillColor, LigtasColors.fieldBackground);
    expect(field.style!.color, LigtasColors.textPrimary);

    await tester.pumpWidget(
      MaterialApp(
        theme: LigtasTheme.dark,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                LigtasTextField(dark: true, label: 'Dark'),
                LigtasSecondaryButton(
                  dark: true,
                  label: 'Secondary',
                  onPressed: () {},
                ),
                LigtasStatusCard(dark: true, child: Text('Card')),
              ],
            ),
          ),
        ),
      ),
    );
    final darkField = tester.widget<TextField>(find.byType(TextField));
    expect(darkField.decoration!.fillColor, LigtasColors.darkFieldBackground);
    expect(darkField.style!.color, LigtasColors.darkTextPrimary);
    final card = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(LigtasStatusCard),
            matching: find.byType(Container),
          )
          .first,
    );
    expect((card.decoration as BoxDecoration).color, LigtasColors.darkSurface);
  });

  testWidgets('primary loading and secondary labels wrap at large text', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 220,
              child: Column(
                children: [
                  const LigtasPrimaryButton(
                    label: 'SENDING...',
                    loading: true,
                    expand: true,
                  ),
                  LigtasSecondaryButton(
                    label: 'Continue with Microsoft',
                    leading: const Icon(Icons.window),
                    onPressed: () {},
                    expand: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(
      tester
          .renderObject<RenderParagraph>(find.text('Continue with Microsoft'))
          .didExceedMaxLines,
      isFalse,
    );
  });

  testWidgets('hold visual state never enables the primary button callback', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: LigtasPrimaryButton(
            label: 'SEND ALERT',
            enabledAppearance: true,
          ),
        ),
      ),
    );
    await tester.tap(find.text('SEND ALERT'));
    final ink = tester.widget<InkResponse>(find.byType(InkResponse));
    expect(ink.onTap, isNull);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: LigtasPrimaryButton(
            label: 'SEND ALERT',
            enabledAppearance: false,
          ),
        ),
      ),
    );
    final container = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(LigtasPrimaryButton),
            matching: find.byType(Container),
          )
          .first,
    );
    expect((container.decoration as BoxDecoration).gradient, isNull);
  });
}
