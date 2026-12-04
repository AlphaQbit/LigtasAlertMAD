import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ligtasalert/design/tokens.dart';
import 'package:ligtasalert/design/widgets/primary_button.dart';

BoxDecoration _decorationOf(WidgetTester tester) {
  final container = tester.widget<Container>(
    find
        .descendant(
          of: find.byType(LigtasPrimaryButton),
          matching: find.byType(Container),
        )
        .first,
  );
  return container.decoration! as BoxDecoration;
}

void main() {
  group('LigtasPrimaryButton', () {
    testWidgets('renders its label', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasPrimaryButton(label: 'Send Alert', onPressed: () {}),
          ),
        ),
      );

      expect(find.text('Send Alert'), findsOneWidget);
    });

    testWidgets('invokes its callback when enabled', (
      WidgetTester tester,
    ) async {
      bool called = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasPrimaryButton(
              label: 'Send Alert',
              onPressed: () => called = true,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(LigtasPrimaryButton));
      await tester.pump();

      expect(called, isTrue);
    });

    testWidgets(
      'does not invoke its callback when disabled (onPressed is null)',
      (WidgetTester tester) async {
        bool called = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: LigtasPrimaryButton(label: 'Send Alert', onPressed: null),
            ),
          ),
        );

        final buttonFinder = find.byType(LigtasPrimaryButton);
        final inkResponse = tester.widget<InkResponse>(
          find.descendant(of: buttonFinder, matching: find.byType(InkResponse)),
        );

        expect(inkResponse.onTap, isNull);

        await tester.tap(buttonFinder);
        await tester.pump();

        expect(called, isFalse);
        final text = tester.widget<Text>(find.text('Send Alert'));
        expect(text.style!.color, isNot(Colors.white));
      },
    );

    testWidgets('displays its loading indicator', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasPrimaryButton(
              label: 'Send Alert',
              onPressed: () {},
              loading: true,
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Send Alert'), findsOneWidget);
    });

    testWidgets('does not trigger its callback while loading', (
      WidgetTester tester,
    ) async {
      bool called = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasPrimaryButton(
              label: 'Send Alert',
              onPressed: () => called = true,
              loading: true,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(LigtasPrimaryButton));
      await tester.pump();

      expect(called, isFalse);
    });

    testWidgets(
      'paints the enabled fill from enabledAppearance without a callback',
      (WidgetTester tester) async {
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

        final decoration = _decorationOf(tester);
        expect(decoration.gradient, LigtasColors.primaryGradient);
        expect(decoration.color, isNull);
      },
    );

    testWidgets(
      'paints the disabled fill when enabledAppearance is false even with a callback',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: LigtasPrimaryButton(
                label: 'SEND ALERT',
                onPressed: () {},
                enabledAppearance: false,
              ),
            ),
          ),
        );

        final scheme = Theme.of(
          tester.element(find.byType(LigtasPrimaryButton)),
        ).colorScheme;
        final decoration = _decorationOf(tester);
        expect(decoration.gradient, isNull);
        expect(decoration.color, scheme.surfaceContainerHighest);
      },
    );

    testWidgets(
      'keeps the primary fill while loading so the spinner stays visible',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: LigtasPrimaryButton(
                label: 'SENDING...',
                onPressed: () {},
                loading: true,
                enabledAppearance: false,
              ),
            ),
          ),
        );

        expect(_decorationOf(tester).gradient, LigtasColors.primaryGradient);
        final spinner = tester.widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        );
        expect(spinner.color, Colors.white);
      },
    );
  });
}
