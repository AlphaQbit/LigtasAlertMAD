import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ligtasalert/alert_status_page.dart';
import 'package:ligtasalert/design/widgets/primary_button.dart';
import 'package:ligtasalert/design/widgets/secondary_button.dart';
import 'package:ligtasalert/home_page.dart';
import 'package:ligtasalert/services/alert_api.dart';

import 'geofence_test_utils.dart';
import 'test_utils.dart';

void main() {
  late GeolocatorPlatform original;
  late FakeGeolocator gps;

  setUp(() {
    original = GeolocatorPlatform.instance;
    gps = FakeGeolocator();
    GeolocatorPlatform.instance = gps;
  });
  tearDown(() => GeolocatorPlatform.instance = original);

  Future<void> pumpHome(WidgetTester tester,
      {AlertApi? api,
      Size size = const Size(375, 667),
      double scale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: HomePage(api: api),
    ));
  }

  testWidgets('location checking is explicit and does not run on page creation',
      (tester) async {
    await pumpHome(tester);
    expect(find.text('Check campus'), findsOneWidget);
    expect(gps.serviceChecks, 0);
    expect(gps.permissionRequests, 0);
    expect(gps.positionCalls, 0);
    await tapVisible(tester, find.text('Check campus'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Inside campus'), findsOneWidget);
    expect(find.textContaining('GPS estimate'), findsOneWidget);
    expect(gps.positionCalls, 1);
  });

  for (final (label, configure, expected) in <
      (String, void Function(FakeGeolocator), String)>[
    ('outside', (gps) => gps.position = campusPosition(latitude: 15.25),
        'Outside campus'),
    ('denied', (gps) {
      gps.permission = LocationPermission.denied;
      gps.requestedPermission = LocationPermission.denied;
    }, 'Location unavailable'),
    ('permanently denied',
        (gps) => gps.permission = LocationPermission.deniedForever,
        'device settings'),
    ('disabled', (gps) => gps.servicesEnabled = false,
        'Location services are disabled'),
    ('failure', (gps) => gps.failure = StateError('private failure'),
        'Unknown location'),
  ]) {
    testWidgets('$label result is readable without changing manual location',
        (tester) async {
      configure(gps);
      await pumpHome(tester);
      await tester.enterText(find.byType(TextFormField), 'Room 214');
      await tester.pump(const Duration(milliseconds: 350));
      await tapVisible(tester, find.text('Check campus'));
      await tester.pumpAndSettle();
      expect(find.textContaining(expected), findsOneWidget);
      expect(find.textContaining('private failure'), findsNothing);
      expect(tester.widget<TextFormField>(find.byType(TextFormField))
          .controller!.text, 'Room 214');
      expect(tester.widget<DropdownButtonFormField<String>>(
          find.byType(DropdownButtonFormField<String>)).initialValue, 'building-a');
      if (label != 'outside') {
        expect(find.textContaining('Outside campus'), findsNothing);
      }
    });
  }

  testWidgets('a pending check disables only its own action and cannot overlap',
      (tester) async {
    final position = Completer<Position>();
    gps.positionLookup = () => position.future;
    await pumpHome(tester);
    await tester.ensureVisible(find.text('Check campus'));
    final action = tester.widget<LigtasSecondaryButton>(
        find.byWidgetPredicate((w) => w is LigtasSecondaryButton &&
            w.label == 'Check campus')).onPressed!;
    action();
    action();
    await tester.pump();
    expect(find.text('Checking...'), findsOneWidget);
    expect(gps.positionCalls, 1);
    expect(tester.widget<LigtasSecondaryButton>(find.byWidgetPredicate(
        (w) => w is LigtasSecondaryButton &&
            w.label == 'Checking...')).onPressed, isNull);
    position.complete(campusPosition());
    await tester.pumpAndSettle();
    expect(find.textContaining('Inside campus'), findsOneWidget);
    expect(find.text('Check campus'), findsOneWidget);
  });

  testWidgets('a failed recheck clears the previous inside result',
      (tester) async {
    await pumpHome(tester);
    await tapVisible(tester, find.text('Check campus'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Inside campus'), findsOneWidget);
    gps.failure = TimeoutException('private timeout');
    await tapVisible(tester, find.text('Check campus'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unknown location'), findsOneWidget);
    expect(find.textContaining('Inside campus'), findsNothing);
  });

  testWidgets('a late location result cannot update a disposed HomePage',
      (tester) async {
    final position = Completer<Position>();
    gps.positionLookup = () => position.future;
    await pumpHome(tester);
    await tapVisible(tester, find.text('Check campus'));
    await tester.pumpWidget(const SizedBox());
    position.complete(campusPosition());
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Inside campus'), findsNothing);
  });

  for (final pendingGps in [false, true]) {
    for (final hold in [false, true]) {
      testWidgets('alert sends once with unchanged payload: pendingGPS=$pendingGps, hold=$hold',
          (tester) async {
        final position = Completer<Position>();
        if (pendingGps) {
          gps.positionLookup = () => position.future;
        } else {
          gps.position = campusPosition(latitude: 15.25);
        }
        var sends = 0;
        Map<String, dynamic>? payload;
        final response = Completer<http.Response>();
        final api = AlertApi(client: MockClient((request) {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/alerts');
          sends++;
          payload = jsonDecode(request.body) as Map<String, dynamic>;
          return response.future;
        }));
        try {
          await pumpHome(tester, api: api);
          await tester.enterText(find.byType(TextFormField), 'Room 214');
          await tester.pump(const Duration(milliseconds: 350));
          await tapVisible(tester, find.text('Check campus'));
          await tester.pump();
          await tapVisible(tester, find.text('Medical'));
          if (hold) {
            final button = find.byType(LigtasPrimaryButton);
            await tester.ensureVisible(button);
            await tester.pumpAndSettle();
            final gesture = await tester.startGesture(tester.getCenter(button));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 1100));
            await gesture.up();
          } else {
            final send = tester.widget<Semantics>(find.byWidgetPredicate(
                (w) => w is Semantics && w.properties.label == 'Send alert'));
            send.properties.onTap!();
            await tester.pumpAndSettle();
            expect(find.text('Send alert?'), findsOneWidget);
            await tester.tap(find.text('Send'));
          }
          await tester.pump();
          expect(sends, 1, reason: 'Sending must not await the GPS check.');
          expect(payload, {
            'facility': 'MCC MAIN',
            'type': 'Medical',
            'location': 'Room 214',
            'details': '',
          });
          final send = tester.widget<Semantics>(find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.label == 'Send alert'));
          expect(send.properties.onTap, isNull);
          expect(send.properties.onLongPress, isNull);
          response.complete(http.Response(jsonEncode({
            'data': {
              'id': 1, 'user_id': 1, 'facility': 'MCC MAIN',
              'type': 'Medical', 'location': 'Room 214', 'details': '',
              'status': 'active', 'open': true,
            },
          }), 201));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.byType(AlertStatusPage), findsOneWidget);
          await tester.pumpWidget(const SizedBox());
          if (pendingGps) {
            position.complete(campusPosition());
            await tester.pump();
          }
          expect(sends, 1);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox());
          api.close();
        }
      });
    }
  }

  for (final size in [const Size(320, 480), const Size(667, 320)]) {
    testWidgets('geofence result remains reachable at $size with 2x text',
        (tester) async {
      gps.position = campusPosition(latitude: 15.25, accuracy: 100);
      await pumpHome(tester, size: size, scale: 2);
      await tapVisible(tester, find.text('Check campus'));
      await tester.pumpAndSettle();
      final result = find.textContaining('Outside campus');
      await tester.ensureVisible(result);
      await tester.pumpAndSettle();
      expect(result, findsOneWidget);
      expect(find.textContaining('GPS estimate'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
