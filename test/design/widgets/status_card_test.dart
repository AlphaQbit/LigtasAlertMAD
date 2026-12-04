import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ligtasalert/design/tokens.dart';
import 'package:ligtasalert/design/widgets/status_card.dart';

void main() {
  group('LigtasStatusCard', () {
    testWidgets('renders its child content', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusCard(
              child: const Text('Status Content'),
            ),
          ),
        ),
      );

      expect(find.text('Status Content'), findsOneWidget);
    });

    testWidgets('supports a custom accent color', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusCard(
              accent: Colors.blue,
              child: const Text('Status Content'),
            ),
          ),
        ),
      );

      // Find the accent bar container (width 5)
      final accentContainer = tester.widget<Container>(find.byWidgetPredicate(
        (widget) => widget is Container && widget.constraints?.maxWidth == 5,
      ));
      final decoration = accentContainer.decoration! as BoxDecoration;
      expect(decoration.color, equals(Colors.blue));
    });

    testWidgets('uses default accent color when none provided', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusCard(
              child: const Text('Status Content'),
            ),
          ),
        ),
      );

      final accentContainer = tester.widget<Container>(find.byWidgetPredicate(
        (widget) => widget is Container && widget.constraints?.maxWidth == 5,
      ));
      final decoration = accentContainer.decoration! as BoxDecoration;
      expect(decoration.color, equals(LigtasColors.primary));
    });

    testWidgets('does not overflow with reasonably long content', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusCard(
              child: const Text(
                'This is a reasonably long piece of content that should not overflow '
                'the status card because it wraps properly within the expanded child.',
              ),
            ),
          ),
        ),
      );

      expect(find.byType(OverflowBox), findsNothing);
      expect(find.textContaining('reasonably long piece of content'), findsOneWidget);
    });

    testWidgets('supports custom padding', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusCard(
              padding: const EdgeInsets.all(32),
              child: const Text('Content'),
            ),
          ),
        ),
      );

      // The main container - use first widget predicate
      final container = tester.widget<Container>(find.byWidgetPredicate(
        (widget) => widget is Container && widget.padding == const EdgeInsets.all(32),
      ));
      expect(container.padding, equals(const EdgeInsets.all(32)));
    });

    testWidgets('supports custom radius', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusCard(
              radius: 30,
              child: const Text('Content'),
            ),
          ),
        ),
      );

      final container = tester.widget<Container>(find.byWidgetPredicate(
        (widget) => widget is Container && 
          widget.decoration is BoxDecoration && 
          (widget.decoration as BoxDecoration).borderRadius == BorderRadius.circular(30),
      ));
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.borderRadius, equals(BorderRadius.circular(30)));
    });

    testWidgets('supports custom border', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusCard(
              border: Border.all(color: Colors.red, width: 2),
              child: const Text('Content'),
            ),
          ),
        ),
      );

      final container = tester.widget<Container>(find.byWidgetPredicate(
        (widget) => widget is Container && 
          widget.decoration is BoxDecoration && 
          (widget.decoration as BoxDecoration).border == Border.all(color: Colors.red, width: 2),
      ));
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.border, equals(Border.all(color: Colors.red, width: 2)));
    });

    testWidgets('applies shadow', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasStatusCard(
              child: const Text('Content'),
            ),
          ),
        ),
      );

      final container = tester.widget<Container>(find.byWidgetPredicate(
        (widget) => widget is Container && 
          widget.decoration is BoxDecoration && 
          (widget.decoration as BoxDecoration).boxShadow != null &&
          (widget.decoration as BoxDecoration).boxShadow!.isNotEmpty,
      ));
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.boxShadow, isNotEmpty);
      expect(decoration.boxShadow!.first.color, equals(Colors.black.withValues(alpha: 0.05)));
    });

    testWidgets('accent bar follows the rendered content height', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                LigtasStatusCard(child: const Text('One line')),
                LigtasStatusCard(
                  child: const Text(
                    'A much longer piece of content that wraps across several '
                    'lines, so this card is visibly taller than the single-line '
                    'card above it and the accent bar has to grow with it.',
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      final bars = find.byWidgetPredicate(
        (widget) => widget is Container && widget.constraints?.maxWidth == 5,
      );
      final cards = find.byType(LigtasStatusCard);
      expect(bars, findsNWidgets(2));

      final shortBar = tester.getSize(bars.at(0)).height;
      final tallBar = tester.getSize(bars.at(1)).height;
      expect(tallBar, greaterThan(shortBar));

      // The bar spans the stack that wraps the content, so it follows the
      // content's real rendered height rather than a fixed or guessed value.
      for (var i = 0; i < 2; i++) {
        final stack = find
            .descendant(of: cards.at(i), matching: find.byType(Stack))
            .first;
        expect(
          tester.getSize(bars.at(i)).height,
          tester.getSize(stack).height,
        );
      }
    });
  });
}