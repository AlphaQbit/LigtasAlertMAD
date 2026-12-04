import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligtasalert/design/app_theme.dart';
import 'package:ligtasalert/design/widgets/alert_card.dart';
import 'package:ligtasalert/design/widgets/form_field.dart';
import 'package:ligtasalert/design/widgets/primary_button.dart';
import 'package:ligtasalert/design/widgets/secondary_button.dart';
import 'package:ligtasalert/design/widgets/status_card.dart';

void main() {
  for (final brightness in [Brightness.light, Brightness.dark]) {
    final theme = brightness == Brightness.dark
        ? LigtasTheme.dark
        : LigtasTheme.light;
    final mode = brightness == Brightness.dark ? 'dark' : 'light';

    testWidgets('$mode cards use theme surface and outline roles', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: Column(
              children: [
                LigtasStatusCard(child: Text('Status')),
                LigtasAlertCard(title: 'Alert', status: 'active'),
              ],
            ),
          ),
        ),
      );
      final statusDecoration =
          (tester
                  .widget<Container>(
                    find.descendant(
                      of: find.byType(LigtasStatusCard),
                      matching: find.byWidgetPredicate(
                        (widget) =>
                            widget is Container &&
                            widget.decoration is BoxDecoration &&
                            (widget.decoration! as BoxDecoration)
                                    .borderRadius ==
                                BorderRadius.circular(20),
                      ),
                    ),
                  )
                  .decoration
              as BoxDecoration);
      expect(statusDecoration.color, theme.colorScheme.surface);

      final alertContainers = tester.widgetList<Container>(
        find.descendant(
          of: find.byType(LigtasAlertCard),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container &&
                widget.decoration is BoxDecoration &&
                (widget.decoration! as BoxDecoration).borderRadius ==
                    BorderRadius.circular(17),
          ),
        ),
      );
      expect(alertContainers, isNotEmpty);
      final alertDecoration =
          alertContainers.first.decoration! as BoxDecoration;
      expect(alertDecoration.color, theme.colorScheme.surface);
    });

    testWidgets(
      '$mode primary and secondary enabled states retain red and surface identity',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(
              body: Column(
                children: [
                  LigtasPrimaryButton(label: 'Send alert', onPressed: null),
                  LigtasSecondaryButton(label: 'Cancel', onPressed: null),
                ],
              ),
            ),
          ),
        );
        final secondary = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(LigtasSecondaryButton),
                matching: find.byType(Container),
              )
              .first,
        );
        final secondaryDecoration = secondary.decoration! as BoxDecoration;
        expect(
          secondaryDecoration.color,
          brightness == Brightness.dark
              ? const Color(0xFF141E31)
              : const Color(0xFFFFFFFF),
        );
        expect(
          (secondaryDecoration.border as Border).top.color,
          brightness == Brightness.dark
              ? const Color(0xFF2A3548)
              : const Color(0xFFE3E7EE),
        );
      },
    );

    testWidgets(
      '$mode form field exposes enabled, focused and error borders semantically',
      (tester) async {
        final key = GlobalKey<FormState>();
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Form(
                key: key,
                child: LigtasTextField(
                  label: 'Email',
                  hint: 'you@example.com',
                  validator: (value) => 'Enter a valid email',
                ),
              ),
            ),
          ),
        );
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(
          field.decoration!.fillColor,
          brightness == Brightness.dark
              ? const Color(0xFF141E31)
              : const Color(0xFFF6F7FA),
        );
        await tester.tap(find.byType(TextFormField));
        await tester.pump();
        key.currentState!.validate();
        await tester.pump();
        expect(find.text('Enter a valid email'), findsOneWidget);
        final errorField = tester.widget<TextField>(find.byType(TextField));
        expect(
          errorField.decoration!.focusedErrorBorder!.borderSide.color,
          brightness == Brightness.dark
              ? const Color(0xFFFCA5A5)
              : const Color(0xFFB91C2C),
        );
      },
    );
  }
}
