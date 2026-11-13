import 'package:flutter_test/flutter_test.dart';

/// Scrolls a finder into view and taps it, waiting for the UI to settle.
///
/// Use this instead of [WidgetTester.tap] when the target widget might be
/// off-screen or when an infinite animation (e.g., CircularProgressIndicator)
/// prevents [pumpAndSettle] from returning on its own.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}