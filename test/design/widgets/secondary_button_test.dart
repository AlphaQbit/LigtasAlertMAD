import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ligtasalert/design/widgets/secondary_button.dart';

void main() {
  group('LigtasSecondaryButton', () {
    testWidgets('renders its label', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasSecondaryButton(
              label: 'Cancel',
              onPressed: () {},
            ),
          ),
        ),
      );

      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('invokes its callback when enabled', (WidgetTester tester) async {
      bool called = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasSecondaryButton(
              label: 'Cancel',
              onPressed: () => called = true,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(LigtasSecondaryButton));
      await tester.pump();

      expect(called, isTrue);
    });

    testWidgets('does not invoke its callback when disabled (onPressed is null)', (WidgetTester tester) async {
      bool called = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasSecondaryButton(
              label: 'Cancel',
              onPressed: null,
            ),
          ),
        ),
      );

      final buttonFinder = find.byType(LigtasSecondaryButton);
      final inkResponse = tester.widget<InkResponse>(find.descendant(
        of: buttonFinder,
        matching: find.byType(InkResponse),
      ));

      expect(inkResponse.onTap, isNull);

      await tester.tap(buttonFinder);
      await tester.pump();

      expect(called, isFalse);
    });
  });
}