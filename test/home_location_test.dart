import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:ligtasalert/home_page.dart';
import 'package:ligtasalert/design/widgets/secondary_button.dart';
import 'package:ligtasalert/design/widgets/primary_button.dart';
import 'package:ligtasalert/pages/location_picker_page.dart';
import 'package:ligtasalert/services/campus_geofence.dart';
import 'package:ligtasalert/services/alert_api.dart';
import 'package:ligtasalert/widgets/incident_map.dart';

import 'location_picker_test.dart' show fakeMap;
import 'map_tile_test_utils.dart';
import 'test_utils.dart';

void main() {
  Future<void> pumpHome(
    WidgetTester tester,
    AlertApi api, {
    CampusLocationLookup? lookup,
    LocationMapBuilder map = fakeMap,
  }) => tester.pumpWidget(
    MaterialApp(
      home: HomePage(
        api: api,
        locationLookup:
            lookup ??
            CampusLocationLookup(
              load: () async =>
                  const CampusGeofenceResult(CampusGeofenceStatus.unknown),
            ),
        locationMapBuilder: map,
      ),
    ),
  );

  Future<void> openPicker(WidgetTester tester) async {
    await tapVisible(tester, find.text('Select location'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  Future<void> send(WidgetTester tester, {bool hold = false}) async {
    await tapVisible(tester, find.text('Medical'));
    if (hold) {
      final button = find.byType(LigtasPrimaryButton);
      await tester.ensureVisible(button);
      final gesture = await tester.startGesture(tester.getCenter(button));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1100));
      await gesture.up();
    } else {
      final control = tester.widget<Semantics>(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Send alert',
        ),
      );
      control.properties.onTap!();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send'));
    }
    await tester.pump();
  }

  Future<void> openReview(WidgetTester tester) async {
    final control = tester.widget<Semantics>(find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.label == 'Send alert'));
    control.properties.onTap!();
    await tester.pumpAndSettle();
  }

  for (final back in [false, true]) {
    testWidgets('real wrapper failure preserves draft, replacement and clear: back=$back',
        (tester) async {
      FlutterMap? map;
      late ControlledTileProvider tiles;
      var calls = 0;
      Map<String, dynamic>? payload;
      final api = AlertApi(client: MockClient((request) async {
        calls++;
        payload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{"message":"Controlled rejection"}', 422);
      }));
      addTearDown(api.close);
      await pumpHome(tester, api, map: (draft, select) => IncidentMap(
        selection: draft, onSelect: select,
        tileProvider: tiles,
        viewBuilder: (value) { map = value; return value; },
      ));

      Future<void> openFailingPicker() async {
        tiles = ControlledTileProvider();
        await openPicker(tester);
      }
      Future<void> failMap() async {
        tiles.fail();
        await tester.pump();
        await tester.pump();
        expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
        expect(find.byType(LocationPickerPage), findsOneWidget);
        expect(calls, 0);
      }
      Future<void> dismiss() async {
        if (back) {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tap(find.text('Cancel'));
        }
        await tester.pumpAndSettle();
      }

      // A first draft and map failure must not create Home confirmation.
      await openFailingPicker();
      map!.options.onTap!(const TapPosition(Offset.zero, Offset.zero),
          const LatLng(15.3, 120.6));
      await tester.pump();
      await failMap();
      expect(find.textContaining('Manual pin (not verified GPS): 15.300000'),
          findsOneWidget);
      expect(find.textContaining('Confirmed manual pin'), findsNothing);
      await dismiss();
      expect(find.text('No map location confirmed.'), findsOneWidget);
      expect(calls, 0);

      // Explicit confirmation is still required and usable after failure.
      await openFailingPicker();
      map!.options.onTap!(const TapPosition(Offset.zero, Offset.zero),
          const LatLng(15.3, 120.6));
      await tester.pump();
      await failMap();
      await tester.tap(find.text('Confirm Location'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Confirmed manual pin: 15.300000, 120.600000'),
          findsOneWidget);

      // Replacement failure + Cancel/Back retains the previous value.
      await openFailingPicker();
      map!.options.onTap!(const TapPosition(Offset.zero, Offset.zero),
          const LatLng(15.4, 120.7));
      await tester.pump();
      await failMap();
      await dismiss();
      expect(find.textContaining('Confirmed manual pin: 15.300000, 120.600000'),
          findsOneWidget);
      expect(find.textContaining('Confirmed manual pin: 15.400000'), findsNothing);
      await tapVisible(tester, find.text('Medical'));
      await openReview(tester);
      expect(find.textContaining('Latitude: 15.3'), findsOneWidget);
      expect(find.textContaining('Latitude: 15.4'), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // The same replacement becomes confirmed only on explicit Confirm.
      await openFailingPicker();
      map!.options.onTap!(const TapPosition(Offset.zero, Offset.zero),
          const LatLng(15.4, 120.7));
      await tester.pump();
      await failMap();
      await tester.tap(find.text('Confirm Location'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Confirmed manual pin: 15.400000, 120.700000'),
          findsOneWidget);
      expect(calls, 0);

      await tapVisible(tester, find.text('Clear selected location'));
      await openFailingPicker();
      await failMap();
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull);
      await dismiss();
      expect(find.text('No map location confirmed.'), findsOneWidget);
      expect(find.text('Clear selected location'), findsNothing);
      await send(tester);
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(payload!.keys.toSet(), {'facility', 'type', 'location', 'details'});
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('application factory failure neither navigates nor confirms nor sends',
      (tester) async {
    var calls = 0;
    final api = AlertApi(client: MockClient((_) async {
      calls++;
      return http.Response('{"message":"Controlled rejection"}', 422);
    }));
    addTearDown(api.close);
    await pumpHome(tester, api, map: (draft, select) => IncidentMap(
      selection: draft, onSelect: select,
      tileProvider: ControlledTileProvider(),
      viewBuilder: (_) => throw StateError('injected application factory failure'),
    ));
    await openPicker(tester);
    expect(find.textContaining('Map unavailable'), findsOneWidget);
    expect(find.byType(LocationPickerPage), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    expect(calls, 0);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('No map location confirmed.'), findsOneWidget);
    expect(calls, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('GPS during real wrapper failure requires explicit confirmation',
      (tester) async {
    final pending = Completer<CampusGeofenceResult>();
    final tiles = ControlledTileProvider();
    var calls = 0;
    Map<String, dynamic>? payload;
    final api = AlertApi(client: MockClient((request) async {
      calls++;
      payload = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response('{"message":"Controlled rejection"}', 422);
    }));
    addTearDown(api.close);
    await pumpHome(tester, api,
      lookup: CampusLocationLookup(load: () => pending.future),
      map: (draft, select) => IncidentMap(
        selection: draft, onSelect: select,
        tileProvider: tiles,
      ),
    );
    await openPicker(tester);
    tiles.fail();
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    pending.complete(classifyCampusLocation(15.25, 120.57, accuracyMeters: 5));
    await tester.pump();
    expect(find.textContaining('GPS estimate: 15.250000, 120.570000'),
        findsOneWidget);
    expect(find.textContaining('Confirmed GPS'), findsNothing);
    expect(find.byType(LocationPickerPage), findsOneWidget);
    expect(calls, 0);
    await tester.tap(find.text('Confirm Location'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Confirmed GPS estimate: 15.250000, 120.570000'),
        findsOneWidget);
    expect(calls, 0);
    await send(tester);
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(payload!['latitude'], 15.25);
    expect(payload!['longitude'], 120.57);
    expect(payload!['location_source'], 'gps');
    expect(payload!['location_accuracy'], 5);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('clear preserves the form and omits all coordinate fields',
      (tester) async {
    Map<String, dynamic>? payload;
    var calls = 0;
    final api = AlertApi(client: MockClient((request) async {
      calls++;
      payload = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response('{"message":"Controlled rejection"}', 422);
    }));
    addTearDown(api.close);
    await pumpHome(tester, api);
    expect(find.text('Clear selected location'), findsNothing);
    await openPicker(tester);
    await tester.tap(find.text('Tap map'));
    await tester.pump();
    await tester.tap(find.text('Confirm Location'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MCC MADAPDAP').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Room 309');
    await tester.pump(const Duration(milliseconds: 350));
    await tapVisible(tester, find.text('Fire'));
    expect(find.textContaining('Confirmed manual pin'), findsOneWidget,
      reason: 'Editing incident fields must not silently clear coordinates.');
    final clear = find.text('Clear selected location');
    await tester.ensureVisible(clear);
    final semantics = tester.ensureSemantics();
    expect(tester.getSemantics(clear), isSemantics(
      label: 'Clear selected location', isButton: true, hasTapAction: true));
    semantics.dispose();
    await tapVisible(tester, clear);
    expect(find.byType(LocationPickerPage), findsNothing);
    expect(find.text('No map location confirmed.'), findsOneWidget);
    expect(find.text('Clear selected location'), findsNothing);
    expect(calls, 0, reason: 'Clearing never performs an API request.');
    expect(tester.widget<TextFormField>(find.byType(TextFormField))
        .controller!.text, 'Room 309');
    await openReview(tester);
    expect(find.text('Send a Fire alert from MCC MADAPDAP at Room 309?'),
      findsOneWidget);
    expect(find.text('No coordinates attached.'), findsOneWidget);
    expect(find.textContaining('Latitude:'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await openReview(tester);
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(payload, {
      'facility': 'MCC MADAPDAP', 'type': 'Fire',
      'location': 'Room 309', 'details': '',
    });
    expect(calls, 1);
    await openPicker(tester);
    await tester.tap(find.text('Drag pin'));
    await tester.pump();
    await tester.tap(find.text('Confirm Location'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Confirmed manual pin: 15.400000, 120.700000'),
      findsOneWidget);
    expect(find.text('Clear selected location'), findsOneWidget);
    expect(calls, 1, reason: 'Reselecting also performs no alert request.');
    await tester.pumpWidget(const SizedBox());
  });

  for (final accuracy in <double?>[5.75, null]) {
    testWidgets('review and payload preserve full GPS values: accuracy=$accuracy',
        (tester) async {
      Map<String, dynamic>? payload;
      final api = AlertApi(client: MockClient((request) async {
        payload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{"message":"Controlled rejection"}', 422);
      }));
      addTearDown(api.close);
      await pumpHome(tester, api, lookup: CampusLocationLookup(load: () async =>
        classifyCampusLocation(15.241652673917553, 120.56758437427484,
          accuracyMeters: accuracy)));
      await openPicker(tester);
      await tester.tap(find.text('Confirm Location'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Medical'));
      await openReview(tester);
      expect(find.textContaining('Latitude: 15.241652673917553'), findsOneWidget);
      expect(find.textContaining('Longitude: 120.56758437427484'), findsOneWidget);
      expect(find.textContaining('Source: GPS'), findsOneWidget);
      expect(find.textContaining('Accuracy:'),
        accuracy == null ? findsNothing : findsOneWidget);
      if (accuracy != null) {
        expect(find.textContaining('Accuracy: 5.75 m'), findsOneWidget);
      }
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(payload, isNull);
      await openReview(tester);
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(payload!['latitude'], 15.241652673917553);
      expect(payload!['longitude'], 120.56758437427484);
      expect(payload!['location_source'], 'gps');
      expect(payload!['location_accuracy'], accuracy);
      payload = null;
      await tapVisible(tester, find.text('Clear selected location'));
      await openPicker(tester);
      expect(find.textContaining('GPS estimate:'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await openReview(tester);
      expect(find.text('No coordinates attached.'), findsOneWidget);
      expect(payload, isNull,
        reason: 'Cached GPS and Cancel must not reattach cleared coordinates.');
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(payload!.keys.toSet(), {'facility', 'type', 'location', 'details'});
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('Back preserves confirmation; a confirmed replacement is sent',
      (tester) async {
    Map<String, dynamic>? payload;
    final api = AlertApi(client: MockClient((request) async {
      payload = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response('{"message":"Controlled rejection"}', 422);
    }));
    addTearDown(api.close);
    await pumpHome(tester, api);
    await openPicker(tester);
    await tester.tap(find.text('Tap map'));
    await tester.pump();
    await tester.tap(find.text('Confirm Location'));
    await tester.pumpAndSettle();
    await openPicker(tester);
    await tester.tap(find.text('Drag pin'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Medical'));
    await openReview(tester);
    expect(find.textContaining('Latitude: 15.3'), findsOneWidget);
    expect(find.textContaining('Latitude: 15.4'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(payload, isNull);
    await openPicker(tester);
    await tester.tap(find.text('Drag pin'));
    await tester.pump();
    await tester.tap(find.text('Confirm Location'));
    await tester.pumpAndSettle();
    await openReview(tester);
    expect(find.textContaining('Latitude: 15.4'), findsOneWidget);
    expect(find.textContaining('Longitude: 120.7'), findsOneWidget);
    expect(find.textContaining('Source: Manual pin'), findsOneWidget);
    expect(find.textContaining('Accuracy:'), findsNothing);
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(payload!['latitude'], 15.4);
    expect(payload!['longitude'], 120.7);
    expect(payload!['location_source'], 'manual_pin');
    expect(payload!['location_accuracy'], isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('coordinate review scrolls on a small screen at 2x text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = AlertApi();
    addTearDown(api.close);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
        child: child!),
      home: HomePage(api: api,
        locationLookup: CampusLocationLookup(load: () async =>
          classifyCampusLocation(15.241652673917553, 120.56758437427484,
            accuracyMeters: 5.75)),
        locationMapBuilder: (_, _) => const SizedBox()),
    ));
    await openPicker(tester);
    await tapVisible(tester, find.text('Confirm Location'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Medical'));
    await openReview(tester);
    final summary = find.textContaining('Latitude:');
    await tester.ensureVisible(summary);
    await tester.pumpAndSettle();
    expect(tester.renderObject<RenderParagraph>(summary).didExceedMaxLines,
      isFalse);
    expect(tester.widget<AlertDialog>(find.byType(AlertDialog)).scrollable,
      isTrue);
    for (final label in ['Cancel', 'Send']) {
      expect(find.widgetWithText(TextButton, label).hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });

  for (final hold in [false, true]) {
    testWidgets(
      'confirmed pin survives cancel and snapshots send: hold=$hold',
      (tester) async {
        Map<String, dynamic>? payload;
        var sends = 0;
        final response = Completer<http.Response>();
        final api = AlertApi(
          client: MockClient((request) {
            sends++;
            payload = jsonDecode(request.body) as Map<String, dynamic>;
            return response.future;
          }),
        );
        addTearDown(api.close);
        await pumpHome(tester, api);
        await openPicker(tester);
        await tester.tap(find.text('Tap map'));
        await tester.pump();
        await tester.tap(find.text('Confirm Location'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Confirmed manual pin'), findsOneWidget);
        await openPicker(tester);
        expect(find.text('Marker 15.3'), findsOneWidget);
        await tester.tap(find.text('Drag pin'));
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        await send(tester, hold: hold);
        expect(payload, {
          'facility': 'MCC MAIN',
          'type': 'Medical',
          'location': 'MCC MAIN (exact room not provided)',
          'details': '',
          'latitude': 15.3,
          'longitude': 120.6,
          'location_source': 'manual_pin',
          'location_accuracy': null,
        });
        final control = tester.widget<Semantics>(
          find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == 'Send alert',
          ),
        );
        expect(control.properties.onTap, isNull);
        final pickerAction = tester.widget<LigtasSecondaryButton>(
          find.byWidgetPredicate(
            (w) =>
                w is LigtasSecondaryButton &&
                w.label == 'Select location',
          ),
        );
        expect(pickerAction.onPressed, isNull);
        final clearAction = tester.widget<LigtasSecondaryButton>(
          find.byWidgetPredicate((w) => w is LigtasSecondaryButton &&
            w.label == 'Clear selected location'));
        expect(clearAction.onPressed, isNull);
        expect(sends, 1);
        response.complete(
          http.Response('{"message":"Controlled rejection"}', 422),
        );
        await tester.pumpAndSettle();
        expect(sends, 1);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('unavailable map allows an unchanged text-only send', (
    tester,
  ) async {
    Map<String, dynamic>? payload;
    final api = AlertApi(
      client: MockClient((request) async {
        payload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{"message":"Controlled rejection"}', 422);
      }),
    );
    addTearDown(api.close);
    await pumpHome(tester, api, map: (_, _) => const Text('Map unavailable'));
    await openPicker(tester);
    expect(find.text('Map unavailable'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await send(tester);
    expect(payload!.keys.toSet(), {'facility', 'type', 'location', 'details'});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('opening picker joins active geofence GPS request', (
    tester,
  ) async {
    final pending = Completer<CampusGeofenceResult>();
    var calls = 0;
    final lookup = CampusLocationLookup(
      load: () {
        calls++;
        return pending.future;
      },
    );
    final api = AlertApi();
    addTearDown(api.close);
    await pumpHome(tester, api, lookup: lookup);
    await tapVisible(tester, find.text('Check campus'));
    await openPicker(tester);
    expect(calls, 1);
    pending.complete(classifyCampusLocation(15.25, 120.57));
    await tester.pumpAndSettle();
    expect(find.text('Marker 15.25'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Confirmed GPS'), findsNothing);
  });
}
