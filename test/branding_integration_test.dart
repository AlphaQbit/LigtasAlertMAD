import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligtasalert/design/app_theme.dart';
import 'package:ligtasalert/account_page.dart';
import 'package:ligtasalert/alert_status_page.dart';
import 'package:ligtasalert/home_page.dart';
import 'package:ligtasalert/login_page.dart';
import 'package:ligtasalert/design/widgets/branded_background.dart';
import 'package:ligtasalert/design/widgets/campus_header.dart';
import 'package:ligtasalert/services/alert_api.dart';
import 'package:ligtasalert/design/tokens.dart';

void main() {
  testWidgets('facility field keeps readable text with the global dark theme',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: LigtasTheme.dark, home: const HomePage()));
    final dropdown = tester
        .widget<DropdownButton<String>>(find.byType(DropdownButton<String>));
    expect(dropdown.style?.color, LigtasColors.darkTextPrimary);
    expect(dropdown.dropdownColor, LigtasColors.darkFieldBackground);
  });
  final pages = <String, Widget Function()>{
    'login': () => const LoginPage(),
    'alert': () => const HomePage(),
    'account': () => const AccountPage(),
    'status': () => AlertStatusPage(
            alert: Alert.fromJson({
          'id': 1,
          'facility': 'MCC MAIN',
          'type': 'Medical',
          'location': 'Room 214',
          'status': 'active',
          'open': true,
        })),
  };
  for (final size in [
    const Size(320, 480),
    const Size(430, 932),
    const Size(667, 320)
  ]) {
    for (final page in pages.entries) {
      testWidgets('${page.key} integrates one branded viewport at $size',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: page.value(),
        ));
        await tester.runAsync(() async {
          for (final image in tester.widgetList<Image>(find.byType(Image))) {
            await precacheImage(
                image.image, tester.element(find.byType(Image).first));
          }
        });
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(BrandedBackground), findsOneWidget);
        expect(find.byType(CampusHeader), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
