import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligtasalert/design/app_theme.dart';
import 'package:ligtasalert/design/tokens.dart';
import 'package:ligtasalert/design/widgets/alert_card.dart';
import 'package:ligtasalert/design/widgets/primary_button.dart';

void main() {
  testWidgets('primary action icon stays white on red in light mode',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: LigtasTheme.light,
      home: Scaffold(
        body: LigtasPrimaryButton(
          label: 'SEND ALERT',
          onPressed: () {},
          leading: const Icon(Icons.warning_amber_rounded),
        ),
      ),
    ));
    final iconContext = tester.element(find.byIcon(Icons.warning_amber_rounded));
    expect(IconTheme.of(iconContext).color, Colors.white);
  });

  testWidgets('explicit light alert card keeps its badge light in a dark app',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: LigtasTheme.dark,
      home: const Scaffold(
        body: LigtasAlertCard(
          title: 'Alert',
          status: 'active',
          dark: false,
        ),
      ),
    ));
    expect(tester.widget<Text>(find.text('Active')).style!.color,
        LigtasColors.ink);
  });
}
