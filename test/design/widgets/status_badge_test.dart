import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ligtasalert/design/tokens.dart';
import 'package:ligtasalert/design/widgets/status_badge.dart';

void main() {
  group('LigtasStatusBadge', () {
    testWidgets('renders Active with red background', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusBadge(status: 'active'),
          ),
        ),
      );

      final container = tester.widget<Container>(find.byType(Container));
      expect(container.decoration, isA<BoxDecoration>());
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.color, equals(LigtasColors.statusActive));
      expect(find.text('Active'), findsOneWidget);
    });

    testWidgets('renders Responding with blue background', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusBadge(status: 'responding'),
          ),
        ),
      );

      final container = tester.widget<Container>(find.byType(Container));
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.color, equals(LigtasColors.statusResponding));
      expect(find.text('Responding'), findsOneWidget);
    });

    testWidgets('renders Acknowledged with amber background', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusBadge(status: 'acknowledged'),
          ),
        ),
      );

      final container = tester.widget<Container>(find.byType(Container));
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.color, equals(LigtasColors.statusAcknowledged));
      expect(find.text('Acknowledged'), findsOneWidget);
    });

    testWidgets('renders Resolved with green background', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusBadge(status: 'resolved'),
          ),
        ),
      );

      final container = tester.widget<Container>(find.byType(Container));
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.color, equals(LigtasColors.statusResolved));
      expect(find.text('Resolved'), findsOneWidget);
    });

    testWidgets('handles unexpected status strings gracefully', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusBadge(status: 'unknown_status_xyz'),
          ),
        ),
      );

      final container = tester.widget<Container>(find.byType(Container));
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.color, equals(LigtasColors.lineStrong));
      expect(find.text('unknown_status_xyz'), findsOneWidget);
    });

    testWidgets('does not modify or transform backend status values', (WidgetTester tester) async {
      // The raw status value should be preserved as-is for unknown statuses
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusBadge(status: 'Active'), // wrong case
          ),
        ),
      );

      final container = tester.widget<Container>(find.byType(Container));
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.color, equals(LigtasColors.lineStrong));
      expect(find.text('Active'), findsOneWidget); // preserves original case
    });

    testWidgets('renders icon when provided', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusBadge(
              status: 'active',
              icon: const Icon(Icons.warning, size: 12),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.warning), findsOneWidget);
    });

    testWidgets('uses readable dark text on light-mode status fills', (WidgetTester tester) async {
      // Dark ink maintains contrast on the red, blue, amber and green fills.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusBadge(status: 'active'),
          ),
        ),
      );

      final text = tester.widget<Text>(find.byType(Text));
      expect(text.style?.color, equals(LigtasColors.ink));

      // Unknown status - should have dark text (since background is light grey)
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusBadge(status: 'unknown'),
          ),
        ),
      );

      final unknownText = tester.widget<Text>(find.byType(Text));
      expect(unknownText.style?.color, equals(LigtasColors.textPrimary));
    });
  });
}
