import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ligtasalert/design/widgets/alert_card.dart';
import 'package:ligtasalert/design/widgets/status_badge.dart';

void main() {
  group('LigtasAlertCard', () {
    testWidgets('renders its title', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasAlertCard(
              title: 'Fire Alert',
            ),
          ),
        ),
      );

      expect(find.text('Fire Alert'), findsOneWidget);
    });

    testWidgets('renders status badge when status provided', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasAlertCard(
              title: 'Fire Alert',
              status: 'active',
            ),
          ),
        ),
      );

      expect(find.byType(LigtasStatusBadge), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
    });

    testWidgets('renders child content when provided', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasAlertCard(
              title: 'Fire Alert',
              child: const Text('Location: Building A, Room 101'),
            ),
          ),
        ),
      );

      expect(find.text('Location: Building A, Room 101'), findsOneWidget);
    });

    testWidgets('handles all supported statuses', (WidgetTester tester) async {
      const statuses = ['active', 'responding', 'acknowledged', 'resolved'];

      for (final status in statuses) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: LigtasAlertCard(
                title: '$status Alert',
                status: status,
              ),
            ),
          ),
        );

        final badge = tester.widget<LigtasStatusBadge>(find.byType(LigtasStatusBadge));
        expect(badge.status, equals(status));
      }
    });

    testWidgets('does not render status badge when status is null', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasAlertCard(
              title: 'Alert Without Status',
              status: null,
            ),
          ),
        ),
      );

      expect(find.byType(LigtasStatusBadge), findsNothing);
    });

    testWidgets('renders child content below header', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasAlertCard(
              title: 'Fire Alert',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Location: Building A'),
                  const Text('Time: 10:30 AM'),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Location: Building A'), findsOneWidget);
      expect(find.text('Time: 10:30 AM'), findsOneWidget);
    });

    testWidgets('does not overflow with reasonably long content', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasAlertCard(
              title: 'Very Long Alert Title That Should Not Cause Overflow Issues',
              child: const Text(
                'This is a very long piece of content that should not overflow '
                'the alert card because it wraps properly within the column. '
                'The card should handle multi-line content gracefully without '
                'throwing overflow errors or clipping the text unexpectedly.',
              ),
            ),
          ),
        ),
      );

      expect(find.byType(OverflowBox), findsNothing);
      expect(find.textContaining('Very Long Alert Title'), findsOneWidget);
      expect(find.textContaining('multi-line content gracefully'), findsOneWidget);
    });

    testWidgets('supports custom padding', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasAlertCard(
              title: 'Alert',
              padding: const EdgeInsets.all(32),
              child: const Text('Content'),
            ),
          ),
        ),
      );

      // Find the inner container with the specific padding
      final innerContainer = tester.firstWidget<Container>(find.byWidgetPredicate(
        (widget) => widget is Container && widget.padding == const EdgeInsets.all(32),
      ));
      expect(innerContainer.padding, equals(const EdgeInsets.all(32)));
    });

    testWidgets('supports custom radius', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasAlertCard(
              title: 'Alert',
              radius: 30,
            ),
          ),
        ),
      );

      // Find the outer container with the custom radius
      final outerContainer = tester.firstWidget<Container>(find.byWidgetPredicate(
        (widget) => widget is Container && 
          widget.decoration is BoxDecoration && 
          (widget.decoration as BoxDecoration).borderRadius == BorderRadius.circular(30),
      ));
      final decoration = outerContainer.decoration! as BoxDecoration;
      expect(decoration.borderRadius, equals(BorderRadius.circular(30)));
    });

    testWidgets('supports onTap callback', (WidgetTester tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasAlertCard(
              title: 'Alert',
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(LigtasAlertCard));
      await tester.pump();

      expect(tapped, isTrue);
    });

    testWidgets('renders status icon when provided', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasAlertCard(
              title: 'Fire Alert',
              status: 'active',
              statusIcon: const Icon(Icons.local_fire_department, size: 12),
            ),
          ),
        ),
      );

      final badge = tester.widget<LigtasStatusBadge>(find.byType(LigtasStatusBadge));
      expect(badge.icon, isNotNull);
    });
  });
}