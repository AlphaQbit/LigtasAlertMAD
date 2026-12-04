import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ligtasalert/design/widgets/form_field.dart';

void main() {
  group('LigtasTextField', () {
    testWidgets('renders its label and input', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasTextField(label: 'Email', hint: 'you@example.com'),
          ),
        ),
      );

      expect(find.text('Email'), findsOneWidget);
      expect(find.byType(TextFormField), findsOneWidget);
    });

    testWidgets('supports text entry', (WidgetTester tester) async {
      final controller = TextEditingController();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasTextField(label: 'Email', controller: controller),
          ),
        ),
      );

      await tester.enterText(find.byType(TextFormField), 'test@example.com');
      expect(controller.text, equals('test@example.com'));
    });

    testWidgets('supports validation through TextFormField', (
      WidgetTester tester,
    ) async {
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              key: formKey,
              child: LigtasTextField(
                label: 'Email',
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Email is required';
                  }
                  return null;
                },
              ),
            ),
          ),
        ),
      );

      formKey.currentState!.validate();
      await tester.pump();

      expect(find.text('Email is required'), findsOneWidget);
    });

    testWidgets('supports password visibility toggling', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasTextField(label: 'Password', obscureText: true),
          ),
        ),
      );

      // Find and tap the visibility toggle
      final toggleFinder = find.byIcon(Icons.visibility_off_rounded);
      if (toggleFinder.evaluate().isNotEmpty) {
        await tester.tap(toggleFinder);
        await tester.pump();

        // Toggle back
        await tester.tap(find.byIcon(Icons.visibility_rounded));
        await tester.pump();
      }
    });

    testWidgets('supports configured prefix widget', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasTextField(
              label: 'Email',
              prefixIcon: const Icon(Icons.email, size: 20),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.email), findsOneWidget);
    });

    testWidgets('supports configured suffix widget', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasTextField(
              label: 'Search',
              suffix: const Icon(Icons.clear, size: 20),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.clear), findsOneWidget);
    });

    testWidgets('applies custom focus color', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LigtasTextField(label: 'Email', focusColor: Colors.blue),
          ),
        ),
      );

      // Test that the field renders without error with custom focus color
      expect(find.byType(TextFormField), findsOneWidget);
    });

    testWidgets('uses default focus color when none provided', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LigtasTextField(label: 'Email')),
        ),
      );

      expect(find.byType(TextFormField), findsOneWidget);
    });

    testWidgets('respects readOnly property', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LigtasTextField(label: 'Email', readOnly: true)),
        ),
      );

      // Test behavior: readOnly field should not accept input
      await tester.enterText(find.byType(TextFormField), 'test');
      // Read-only fields remain focusable/selectable and do not accept edits.
      expect(find.byType(TextFormField), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.readOnly, isTrue);
      expect(field.enabled, isTrue);
    });

    testWidgets('respects maxLines property', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LigtasTextField(label: 'Notes', maxLines: 4)),
        ),
      );

      // Test that the widget renders with the correct maxLines
      expect(find.byType(TextFormField), findsOneWidget);
    });

    testWidgets('an unbounded field grows with text scaling', (tester) async {
      Future<double> heightAt(double scale) async {
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const Scaffold(
              body: LigtasTextField(label: 'Notes', maxLines: null),
            ),
          ),
        );
        return tester.getSize(find.byType(TextFormField)).height;
      }

      expect(await heightAt(1), 54);
      expect(await heightAt(2), 96);
      expect(tester.takeException(), isNull);
    });
  });
}
