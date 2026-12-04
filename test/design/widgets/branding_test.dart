import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligtasalert/design/widgets/branded_background.dart';
import 'package:ligtasalert/design/widgets/campus_header.dart';
import 'package:ligtasalert/design/widgets/hazard_border.dart';
import 'package:ligtasalert/design/widgets/radar_decoration.dart';

void main() {
  testWidgets('background and radar preserve child interactions',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: BrandedBackground(
        child: Stack(children: [
          Center(
              child: TextButton(
                  onPressed: () => taps++, child: const Text('Tap'))),
          const Positioned.fill(child: RadarDecoration()),
        ]),
      ),
    ));
    await tester.tap(find.text('Tap'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(tester.takeException(), isNull);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  for (final size in [
    const Size(320, 480),
    const Size(375, 667),
    const Size(430, 932),
    const Size(667, 320)
  ]) {
    testWidgets('branding fits $size with large text and safe insets',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
              size: size,
              padding: const EdgeInsets.only(top: 24, bottom: 16),
              textScaler: TextScaler.linear(2)),
          child: const BrandedBackground(
            child: SingleChildScrollView(
                child: Column(children: [
              CampusHeader(subtitle: 'Report an emergency', prominent: true),
              CampusHeader(subtitle: 'Account'),
              HazardBorder(),
              SizedBox(height: 400, child: RadarDecoration()),
            ])),
          ),
        ),
      ));
      await tester.runAsync(() async {
        for (final image in tester.widgetList<Image>(find.byType(Image))) {
          await precacheImage(
              image.image, tester.element(find.byType(Image).first));
        }
      });
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final images = tester.widgetList<Image>(find.byType(Image));
      expect(images.length, 4);
      expect(images.every((image) => image.excludeFromSemantics), isTrue);
      expect(images.where((image) => image.fit == BoxFit.cover).length, 2);
      expect(images.where((image) => image.fit == BoxFit.contain).length, 2);
      expect(images.every((image) => image.image is ResizeImage), isTrue);
    });
  }
}
