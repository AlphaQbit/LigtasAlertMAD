import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:ligtasalert/models/confirmed_location.dart';
import 'package:ligtasalert/pages/location_picker_page.dart';
import 'package:ligtasalert/services/campus_geofence.dart';
import 'package:ligtasalert/widgets/incident_map.dart';

import 'map_tile_test_utils.dart';

Widget fakeMap(ConfirmedLocation? selected, ValueChanged<LatLng> onSelect) =>
    Column(
      children: [
        Text(selected == null ? 'No marker' : 'Marker ${selected.latitude}'),
        TextButton(
          onPressed: () => onSelect(const LatLng(15.3, 120.6)),
          child: const Text('Tap map'),
        ),
        TextButton(
          onPressed: () => onSelect(const LatLng(15.4, 120.7)),
          child: const Text('Drag pin'),
        ),
      ],
    );

void main() {
  Future<void> open(
    WidgetTester tester, {
    ConfirmedLocation? previous,
    required CampusLocationLookup lookup,
    LocationMapBuilder mapBuilder = fakeMap,
    void Function(ConfirmedLocation?)? onReturn,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                final result = await Navigator.of(context)
                    .push<ConfirmedLocation>(
                      MaterialPageRoute(
                        builder: (_) => LocationPickerPage(
                          initialLocation: previous,
                          lookup: lookup,
                          mapBuilder: mapBuilder,
                        ),
                      ),
                    );
                onReturn?.call(result);
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  testWidgets('campus context has no pin and cannot be confirmed', (
    tester,
  ) async {
    await open(
      tester,
      lookup: CampusLocationLookup(
        load: () async =>
            const CampusGeofenceResult(CampusGeofenceStatus.unknown),
      ),
    );
    expect(find.text('No marker'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(find.textContaining('context only'), findsOneWidget);
  });

  testWidgets('GPS initializes and Confirm returns GPS metadata', (
    tester,
  ) async {
    ConfirmedLocation? returned;
    await open(
      tester,
      lookup: CampusLocationLookup(
        load: () async =>
            classifyCampusLocation(15.25, 120.57, accuracyMeters: 5),
      ),
      onReturn: (value) => returned = value,
    );
    await tester.tap(find.text('Confirm Location'));
    await tester.pumpAndSettle();
    expect(returned!.source, LocationSource.gps);
    expect(returned!.latitude, 15.25);
    expect(returned!.accuracyMeters, 5);
  });

  testWidgets('previous confirmation wins over available GPS', (tester) async {
    final lookup = CampusLocationLookup(
      load: () async => classifyCampusLocation(15.25, 120.57),
    );
    await lookup.read();
    await open(
      tester,
      previous: ConfirmedLocation(
        latitude: 15.1,
        longitude: 120.1,
        source: LocationSource.manualPin,
      ),
      lookup: lookup,
    );
    expect(find.text('Marker 15.1'), findsOneWidget);
  });

  for (final action in ['Tap map', 'Drag pin']) {
    testWidgets('$action clears accuracy and survives late GPS', (
      tester,
    ) async {
      final pending = Completer<CampusGeofenceResult>();
      ConfirmedLocation? returned;
      await open(
        tester,
        lookup: CampusLocationLookup(load: () => pending.future),
        onReturn: (value) => returned = value,
      );
      await tester.tap(find.text(action));
      await tester.pump();
      pending.complete(
        classifyCampusLocation(15.25, 120.57, accuracyMeters: 5),
      );
      await tester.pump();
      await tester.tap(find.text('Confirm Location'));
      await tester.pumpAndSettle();
      expect(returned!.latitude, action == 'Tap map' ? 15.3 : 15.4);
      expect(returned!.source, LocationSource.manualPin);
      expect(returned!.accuracyMeters, isNull);
    });
  }

  for (final back in [false, true]) {
    testWidgets('cancel/back returns no replacement: back=$back', (
      tester,
    ) async {
      var completed = false;
      ConfirmedLocation? returned;
      await open(
        tester,
        previous: ConfirmedLocation(
          latitude: 15.1,
          longitude: 120.1,
          source: LocationSource.gps,
        ),
        lookup: CampusLocationLookup(),
        onReturn: (value) {
          completed = true;
          returned = value;
        },
      );
      await tester.tap(find.text('Tap map'));
      if (back) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.text('Cancel'));
      }
      await tester.pumpAndSettle();
      expect(completed, isTrue);
      expect(returned, isNull);
    });
  }

  testWidgets('GPS failure still permits a manual selection', (tester) async {
    await open(
      tester,
      lookup: CampusLocationLookup(
        load: () async =>
            const CampusGeofenceResult(CampusGeofenceStatus.permissionDenied),
      ),
    );
    await tester.tap(find.text('Tap map'));
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
    expect(find.textContaining('GPS unavailable'), findsOneWidget);
  });

  testWidgets('disposed picker ignores pending GPS', (tester) async {
    final pending = Completer<CampusGeofenceResult>();
    await open(
      tester,
      lookup: CampusLocationLookup(load: () => pending.future),
    );
    await tester.pumpWidget(const SizedBox());
    pending.complete(classifyCampusLocation(15.25, 120.57));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('disposed picker ignores a delayed application selection callback',
      (tester) async {
    ValueChanged<LatLng>? select;
    await open(tester,
      lookup: CampusLocationLookup(load: () async =>
          const CampusGeofenceResult(CampusGeofenceStatus.unknown)),
      mapBuilder: (_, callback) {
        select = callback;
        return const SizedBox();
      },
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    select!(const LatLng(15.3, 120.6));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('unavailable map keeps Cancel and GPS-only confirmation usable', (
    tester,
  ) async {
    await open(
      tester,
      lookup: CampusLocationLookup(
        load: () async => classifyCampusLocation(15.25, 120.57),
      ),
      mapBuilder: (_, _) => const Text('Map unavailable'),
    );
    expect(find.text('Map unavailable'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('actual map tap after denied GPS and tile failure stays a draft until Confirm',
      (tester) async {
    final tiles = ControlledTileProvider();
    ConfirmedLocation? returned;
    var completed = false;
    await open(tester,
      lookup: CampusLocationLookup(load: () async =>
          const CampusGeofenceResult(CampusGeofenceStatus.permissionDenied)),
      mapBuilder: (draft, select) => IncidentMap(
        selection: draft, onSelect: select, tileProvider: tiles),
      onReturn: (value) { returned = value; completed = true; },
    );
    tiles.fail();
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
    expect(find.textContaining('GPS unavailable'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    await tester.tapAt(tester.getCenter(find.byType(FlutterMap)) +
        const Offset(30, -20));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.textContaining('Manual pin (not verified GPS)'), findsOneWidget);
    expect(completed, isFalse);
    await tester.tap(find.text('Confirm Location'));
    await tester.pumpAndSettle();
    expect(completed, isTrue);
    expect(returned!.source, LocationSource.manualPin);
    expect(returned!.accuracyMeters, isNull);
  });

  testWidgets('real marker drag clears GPS accuracy and survives a pending GPS refresh',
      (tester) async {
    final pending = Completer<CampusGeofenceResult>();
    final previous = ConfirmedLocation(latitude: 15.25, longitude: 120.57,
        source: LocationSource.gps, accuracyMeters: 5);
    ConfirmedLocation? returned;
    var completed = false;
    FlutterMap? map;
    final tiles = ControlledTileProvider();
    await open(tester,
      previous: previous,
      lookup: CampusLocationLookup(load: () => pending.future),
      mapBuilder: (draft, select) => IncidentMap(
        selection: draft, onSelect: select, tileProvider: tiles,
        viewBuilder: (value) { map = value; return value; }),
      onReturn: (value) { returned = value; completed = true; },
    );
    expect(find.textContaining('accuracy 5.0 m'), findsOneWidget);
    final center = map!.mapController!.camera.center;
    await tester.tap(find.text('Use current GPS'));
    await tester.pump();
    final grab = tester.getCenter(find.byIcon(Icons.location_pin));
    final gesture = await tester.startGesture(grab);
    await gesture.moveTo(grab + const Offset(30, 15));
    await tester.pump();
    final dragged = tester.widget<MarkerLayer>(find.byType(MarkerLayer))
        .markers.single.point;
    expect(dragged, isNot(const LatLng(15.25, 120.57)));
    expect(find.textContaining('Manual pin (not verified GPS)'), findsOneWidget);
    expect(find.textContaining('accuracy 5.0 m'), findsNothing);
    pending.complete(classifyCampusLocation(15.26, 120.58, accuracyMeters: 3));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.widget<MarkerLayer>(find.byType(MarkerLayer))
        .markers.single.point, dragged);
    expect(map!.mapController!.camera.center, center);
    expect(completed, isFalse);
    await tester.tap(find.text('Confirm Location'));
    await tester.pumpAndSettle();
    expect(completed, isTrue);
    expect(returned!.latitude, dragged.latitude);
    expect(returned!.longitude, dragged.longitude);
    expect(returned!.source, LocationSource.manualPin);
    expect(returned!.accuracyMeters, isNull);
    expect(previous.source, LocationSource.gps);
    expect(previous.accuracyMeters, 5);
    expect(tester.takeException(), isNull);
  });

  for (final back in [false, true]) {
    testWidgets('real marker drag returns no replacement on Cancel/Back: back=$back',
        (tester) async {
      final previous = ConfirmedLocation(latitude: 15.25, longitude: 120.57,
          source: LocationSource.gps, accuracyMeters: 5);
      ConfirmedLocation? returned = previous;
      var completed = false;
      final tiles = ControlledTileProvider();
      await open(tester,
        previous: previous,
        lookup: CampusLocationLookup(load: () async =>
            const CampusGeofenceResult(CampusGeofenceStatus.unknown)),
        mapBuilder: (draft, select) => IncidentMap(
          selection: draft, onSelect: select, tileProvider: tiles),
        onReturn: (value) { returned = value; completed = true; },
      );
      await tester.drag(find.byIcon(Icons.location_pin), const Offset(30, 15));
      await tester.pump();
      expect(find.textContaining('Manual pin (not verified GPS)'), findsOneWidget);
      expect(completed, isFalse);
      if (back) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.text('Cancel'));
      }
      await tester.pumpAndSettle();
      expect(completed, isTrue);
      expect(returned, isNull);
      expect(previous.latitude, 15.25);
      expect(previous.longitude, 120.57);
      expect(previous.source, LocationSource.gps);
      expect(previous.accuracyMeters, 5);
      expect(tester.takeException(), isNull);
    });
  }
}
