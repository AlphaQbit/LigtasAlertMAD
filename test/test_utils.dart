import 'package:flutter_test/flutter_test.dart';

/// Taps a widget that might be off-screen, then pumps a few frames.
///
/// Use this instead of [WidgetTester.tap] when the target widget might be
/// off-screen or when an infinite animation (e.g., CircularProgressIndicator)
/// prevents [pumpAndSettle] from returning on its own.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 50));
}