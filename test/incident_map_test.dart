import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/link.dart';
import 'package:ligtasalert/models/confirmed_location.dart';
import 'package:ligtasalert/widgets/incident_map.dart';

import 'map_tile_test_utils.dart';

class ThrowingMapChild extends StatelessWidget {
  const ThrowingMapChild({super.key});

  @override
  Widget build(BuildContext context) =>
      throw StateError('intentional descendant build failure');
}

TileCoordinates centerTile(WidgetTester tester) {
  final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
  final camera = map.mapController!.camera;
  final point = camera.projectAtZoom(camera.center);
  final size = map.children.whereType<TileLayer>().single.tileDimension;
  return TileCoordinates(point.dx ~/ size, point.dy ~/ size, camera.zoom.round());
}

TileImage callbackOnlyTile(
  WidgetTester tester,
  RecoverableTileProvider tiles,
) {
  final layer = tester
      .widget<FlutterMap>(find.byType(FlutterMap))
      .children
      .whereType<TileLayer>()
      .single;
  final tile = TileImage(
    vsync: tester,
    coordinates: const TileCoordinates(0, 0, 18),
    imageProvider: tiles.getImage(const TileCoordinates(0, 0, 18), layer),
    onLoadComplete: (_) {},
    onLoadError: layer.errorTileCallback!,
    tileDisplay: const TileDisplay.instantaneous(),
    errorImage: null,
    cancelLoading: Completer<void>(),
  );
  addTearDown(() {
    if (!tile.cancelLoading.isCompleted) tile.dispose();
  });
  tile.load();
  return tile;
}

void main() {
  testWidgets(
    'renderer uses FlutterMap with campus context and no selected marker',
    (tester) async {
      Widget? rendered;
      var selections = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: IncidentMap(
            selection: null,
            onSelect: (_) => selections++,
            tileProvider: ControlledTileProvider(),
            viewBuilder: (map) {
              rendered = map;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();
      expect(rendered, isA<FlutterMap>());
      final map = rendered! as FlutterMap;
      expect(map.options.initialCenter.latitude, 15.241652673917553);
      expect(map.options.initialCenter.longitude, 120.56758437427484);
      expect(map.children.whereType<MarkerLayer>().single.markers, isEmpty);
      expect(
        map.children.whereType<TileLayer>().single.urlTemplate,
        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      );
      expect(selections, 0);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final readyAt in [14999, 15000, 15001]) {
    testWidgets('controller readiness at ${readyAt}ms respects deadline', (
      tester,
    ) async {
      FlutterMap? map;
      var selections = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: IncidentMap(
            selection: null,
            onSelect: (_) => selections++,
            tileProvider: ControlledTileProvider(),
            viewBuilder: (value) {
              map = value;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(Duration(milliseconds: readyAt));
      map!.options.onMapReady!();
      await tester.pump();
      await tester.pump(const Duration(seconds: 16));
      expect(
        find.textContaining('Map unavailable'),
        readyAt < 15000 ? findsNothing : findsOneWidget,
      );
      expect(find.text('Initializing map...'), findsNothing);
      expect(selections, 0);
      await tester.pumpWidget(const SizedBox());
      map!.options.onMapReady!();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'descendant build error is reported by Flutter, not factory catch',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: IncidentMap(
            selection: null,
            onSelect: (_) {},
            tileProvider: ControlledTileProvider(),
            viewBuilder: (_) => const ThrowingMapChild(),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isA<StateError>());
      expect(find.textContaining('Map unavailable'), findsNothing);
      await tester.pump(const Duration(seconds: 15));
      expect(find.textContaining('Map unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'disposed map ignores late tile completion and application callbacks',
    (tester) async {
      FlutterMap? map;
      final tiles = ControlledTileProvider();
      var selections = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: IncidentMap(
            selection: null,
            onSelect: (_) => selections++,
            tileProvider: tiles,
            viewBuilder: (value) {
              map = value;
              return value;
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await tiles.succeed(tester);
      map!.options.onMapReady!();
      map!.options.onTap!(
        const TapPosition(Offset.zero, Offset.zero),
        const LatLng(15.3, 120.6),
      );
      await tester.pump(const Duration(seconds: 16));
      expect(selections, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('late GPS recenters the real controller without selecting', (
    tester,
  ) async {
    FlutterMap? map;
    final tiles = ControlledTileProvider();
    final selection = ValueNotifier<ConfirmedLocation?>(null);
    addTearDown(selection.dispose);
    var selections = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder(
          valueListenable: selection,
          builder: (_, value, _) => IncidentMap(
            selection: value,
            onSelect: (_) => selections++,
            tileProvider: tiles,
            viewBuilder: (value) {
              map = value;
              return value;
            },
          ),
        ),
      ),
    );
    await tester.pump();
    selection.value = ConfirmedLocation(
      latitude: 15.25,
      longitude: 120.57,
      source: LocationSource.gps,
    );
    await tester.pump();
    await tester.pump();
    expect(map!.mapController!.camera.center, const LatLng(15.25, 120.57));
    expect(
      tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers.single.point,
      const LatLng(15.25, 120.57),
    );
    expect(selections, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'application view factory failure falls back with sanitized diagnostics',
    (tester) async {
      final messages = <String>[];
      final originalPrint = debugPrint;
      debugPrint = (message, {wrapWidth}) {
        if (message != null) messages.add(message);
      };
      addTearDown(() => debugPrint = originalPrint);
      var selections = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: IncidentMap(
            selection: null,
            onSelect: (_) => selections++,
            tileProvider: ControlledTileProvider(),
            viewBuilder: (_) => throw StateError(
              'https://example.invalid/?key=NOT_A_REAL_KEY 15.123456 user-private',
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Map unavailable'), findsOneWidget);
      expect(messages, ['Incident map unavailable: view-factory.']);
      expect(selections, 0);
      await tester.pump(const Duration(seconds: 16));
      expect(
        messages,
        hasLength(1),
        reason: 'A terminal failure is reported once.',
      );
      await tester.pumpWidget(const SizedBox());
      debugPrint = originalPrint;
    },
  );

  for (final initial in [false, true]) {
    testWidgets(
      'detached controller operation fails safely: initial=$initial',
      (tester) async {
        FlutterMap? map;
        var selections = 0;
        final location = ConfirmedLocation(
          latitude: 15.25,
          longitude: 120.57,
          source: LocationSource.gps,
        );
        final selection = ValueNotifier<ConfirmedLocation?>(
          initial ? location : null,
        );
        addTearDown(selection.dispose);
        final tiles = ControlledTileProvider();
        final messages = <String>[];
        final originalPrint = debugPrint;
        debugPrint = (message, {wrapWidth}) {
          if (message != null) messages.add(message);
        };
        addTearDown(() => debugPrint = originalPrint);
        await tester.pumpWidget(
          MaterialApp(
            home: ValueListenableBuilder(
              valueListenable: selection,
              builder: (_, value, _) => IncidentMap(
                selection: value,
                onSelect: (_) => selections++,
                tileProvider: tiles,
                viewBuilder: (value) {
                  map = value;
                  return const SizedBox();
                },
              ),
            ),
          ),
        );
        await tester.pump();
        // Characterize an application callback with no attached map, not SDK init.
        map!.options.onMapReady!();
        if (!initial) selection.value = location;
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Map unavailable'), findsOneWidget);
        expect(messages, ['Incident map unavailable: camera-move.']);
        expect(selections, 0);
        await tester.pumpWidget(const SizedBox());
        debugPrint = originalPrint;
      },
    );
  }

  testWidgets(
    'application tile diagnostic is sanitized and tapping remains usable',
    (tester) async {
      final messages = <String>[];
      final originalPrint = debugPrint;
      debugPrint = (message, {wrapWidth}) {
        if (message != null) messages.add(message);
      };
      addTearDown(() => debugPrint = originalPrint);
      final tiles = ControlledTileProvider();
      var selections = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: IncidentMap(
            selection: null,
            onSelect: (_) => selections++,
            tileProvider: tiles,
          ),
        ),
      );
      await tester.pump();
      tiles.fail(
        StateError('https://example.invalid/?key=NOT_A_REAL_KEY user-private'),
      );
      await tester.pumpAndSettle();
      // flutter_map also logs the upstream exception; only app diagnostics are fixed.
      expect(messages.where((message) => message.startsWith('Incident map')), [
        'Incident map tiles unavailable: tile-load.',
      ]);
      expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
      expect(find.byType(FlutterMap), findsOneWidget);
      await tester.tapAt(tester.getCenter(find.byType(FlutterMap)));
      await tester.pump(const Duration(milliseconds: 350));
      expect(selections, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      debugPrint = originalPrint;
    },
  );
  testWidgets('GPS arriving before map creation is centered when ready', (
    tester,
  ) async {
    FlutterMap? map;
    var attach = false;
    final tiles = ControlledTileProvider();
    final selection = ValueNotifier<ConfirmedLocation?>(null);
    addTearDown(selection.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder(
          valueListenable: selection,
          builder: (_, value, _) => IncidentMap(
            selection: value,
            onSelect: (_) {},
            tileProvider: tiles,
            viewBuilder: (value) {
              map = value;
              return attach ? value : const SizedBox();
            },
          ),
        ),
      ),
    );
    await tester.pump();
    selection.value = ConfirmedLocation(
      latitude: 15.25,
      longitude: 120.57,
      source: LocationSource.gps,
    );
    await tester.pump();
    attach = true;
    selection.value = ConfirmedLocation(
      latitude: 15.25,
      longitude: 120.57,
      source: LocationSource.gps,
    );
    await tester.pump();
    expect(map!.mapController!.camera.center, const LatLng(15.25, 120.57));
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('map mounts without Google SDK preparation or a Google key', (
    tester,
  ) async {
    var built = false;
    await tester.pumpWidget(
      MaterialApp(
        home: IncidentMap(
          selection: null,
          onSelect: (_) {},
          tileProvider: ControlledTileProvider(),
          viewBuilder: (map) {
            built = true;
            return map;
          },
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('Loading map tiles...'), findsOneWidget);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    expect(
      find.text('© OpenStreetMap contributors').hitTestable(),
      findsOneWidget,
    );
    expect(
      tester.widget<Link>(find.byType(Link)).uri,
      Uri.https('www.openstreetmap.org', '/copyright'),
    );
    expect(built, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'tile deadline is independent of controller readiness and selection',
    (tester) async {
      final tiles = ControlledTileProvider();
      var selections = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: IncidentMap(
            selection: null,
            onSelect: (_) => selections++,
            tileProvider: tiles,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Initializing map...'), findsNothing);
      expect(find.text('Loading map tiles...'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 14999));
      expect(find.textContaining('Map tiles unavailable'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
      expect(find.byType(FlutterMap), findsOneWidget);
      await tiles.succeed(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Map tiles unavailable'), findsNothing);
      expect(selections, 0);
      expect(find.byType(FlutterMap), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'warning recovers only after all retained tiles succeed and can recur',
    (tester) async {
      final tiles = RecoverableTileProvider();
      final selection = ValueNotifier<ConfirmedLocation?>(null);
      addTearDown(selection.dispose);
      var selections = 0;
      await tester.pumpWidget(MaterialApp(
        home: ValueListenableBuilder(
          valueListenable: selection,
          builder: (_, value, _) => IncidentMap(
            selection: value,
            onSelect: (_) => selections++,
            tileProvider: tiles,
          ),
        ),
      ));
      await tester.pump();
      final mapState = tester.state(find.byType(FlutterMap));
      expect(find.textContaining('Map tiles unavailable'), findsNothing);
      expect(tiles.coordinates.length, greaterThan(1));

      tiles.fail();
      await tester.pumpAndSettle();
      expect(find.textContaining('Map tiles unavailable'), findsOneWidget);

      final first = centerTile(tester);
      await tiles.succeed(tester, only: first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
      selection.value = ConfirmedLocation(
        latitude: 15.241652673917553,
        longitude: 120.56758437427484,
        source: LocationSource.manualPin,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Map tiles unavailable'), findsOneWidget);

      await tiles.succeed(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Map tiles unavailable'), findsNothing);
      expect(tester.state(find.byType(FlutterMap)), same(mapState));
      expect(find.byType(MarkerLayer), findsOneWidget);
      expect(
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers.single.point,
        const LatLng(15.241652673917553, 120.56758437427484),
      );

      await tiles.succeed(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Map tiles unavailable'), findsNothing);
      tiles.fail(only: first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
      await tiles.succeed(tester, only: tiles.coordinates.last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
      await tiles.succeed(tester, only: first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Map tiles unavailable'), findsNothing);
      expect(selections, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('one successful tile cannot clear a deadline with pending tiles', (
    tester,
  ) async {
    final tiles = RecoverableTileProvider();
    await tester.pumpWidget(MaterialApp(
      home: IncidentMap(
        selection: null,
        onSelect: (_) {},
        tileProvider: tiles,
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 15));
    expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
    await tiles.succeed(tester, only: centerTile(tester));
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
    await tiles.succeed(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('queued tile status uses current errors and ignores disposal', (
    tester,
  ) async {
    final tiles = RecoverableTileProvider();
    await tester.pumpWidget(MaterialApp(
      home: IncidentMap(
        selection: null,
        onSelect: (_) {},
        tileProvider: tiles,
      ),
    ));
    await tester.pump();
    final first = centerTile(tester);
    tiles.fail();
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
    await tiles.succeed(tester);
    tiles.fail(only: first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
    tiles.fail(only: first);
    await tiles.succeed(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsNothing);
    tiles.fail(only: first);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('retired failed tiles do not keep a recovered view in warning', (
    tester,
  ) async {
    final tiles = RecoverableTileProvider();
    await tester.pumpWidget(MaterialApp(
      home: IncidentMap(
        selection: null,
        onSelect: (_) {},
        tileProvider: tiles,
      ),
    ));
    await tester.pump();
    tiles.fail();
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    map.mapController!.move(const LatLng(15.26, 120.59), 18);
    await tester.pumpAndSettle();
    await tiles.succeed(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('callback-only buffer errors block recovery until resolved', (
    tester,
  ) async {
    final tiles = RecoverableTileProvider();
    await tester.pumpWidget(MaterialApp(
      home: IncidentMap(
        selection: null,
        onSelect: (_) {},
        tileProvider: tiles,
      ),
    ));
    await tester.pump();
    await tiles.succeed(tester);
    await tester.pumpAndSettle();
    final buffer = callbackOnlyTile(tester, tiles);
    tiles.fail(only: buffer.coordinates);
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
    await tiles.succeed(tester, only: centerTile(tester));
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
    await tiles.succeed(tester, only: buffer.coordinates);
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsNothing);
    tiles.fail(only: buffer.coordinates);
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
    buffer.dispose();
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('callback-only tile notifications request their own frame', (
    tester,
  ) async {
    final tiles = RecoverableTileProvider();
    await tester.pumpWidget(MaterialApp(
      home: IncidentMap(
        selection: null,
        onSelect: (_) {},
        tileProvider: tiles,
      ),
    ));
    await tester.pump();
    await tiles.succeed(tester);
    await tester.pumpAndSettle();
    final buffer = callbackOnlyTile(tester, tiles);
    expect(tester.binding.hasScheduledFrame, isFalse);
    tiles.fail(only: buffer.coordinates);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsOneWidget);
    await tiles.succeed(tester, only: buffer.coordinates);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    expect(find.textContaining('Map tiles unavailable'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('camera panning never selects; an actual map tap selects once', (
    tester,
  ) async {
    FlutterMap? map;
    var selected = 0;
    LatLng? selectedPoint;
    await tester.pumpWidget(
      MaterialApp(
        home: IncidentMap(
          selection: null,
          onSelect: (point) {
            selected++;
            selectedPoint = point;
          },
          tileProvider: ControlledTileProvider(),
          viewBuilder: (value) {
            map = value;
            return value;
          },
        ),
      ),
    );
    await tester.pump();
    map!.mapController!.move(const LatLng(15.3, 120.6), 18);
    await tester.pump();
    expect(selected, 0);
    await tester.tapAt(tester.getCenter(find.byType(FlutterMap)));
    await tester.pump(const Duration(milliseconds: 350));
    expect(selected, 1);
    expect(selectedPoint!.latitude, closeTo(15.3, 0.00001));
    expect(selectedPoint!.longitude, closeTo(120.6, 0.00001));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('selected draft is shown as one marker without promotion', (
    tester,
  ) async {
    LatLng? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: IncidentMap(
          selection: ConfirmedLocation(
            latitude: 15.25,
            longitude: 120.57,
            source: LocationSource.gps,
            accuracyMeters: 5,
          ),
          onSelect: (value) => selected = value,
          tileProvider: ControlledTileProvider(),
        ),
      ),
    );
    await tester.pump();
    final marker = tester
        .widget<MarkerLayer>(find.byType(MarkerLayer))
        .markers
        .single;
    expect(marker.point, const LatLng(15.25, 120.57));
    expect(find.byTooltip('Draft incident location'), findsOneWidget);
    expect(selected, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'successful tiles finish loading without confirming coordinates',
    (tester) async {
      final tiles = ControlledTileProvider();
      var selections = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: IncidentMap(
            selection: null,
            onSelect: (_) => selections++,
            tileProvider: tiles,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Loading map tiles...'), findsOneWidget);
      await tiles.succeed(tester);
      await tester.pumpAndSettle();
      expect(find.text('Loading map tiles...'), findsNothing);
      await tester.pump(const Duration(seconds: 16));
      expect(find.textContaining('Map tiles unavailable'), findsNothing);
      expect(selections, 0);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    for (final view in [
      (zoom: 18.0, rotation: 0.0),
      (zoom: 16.0, rotation: 35.0),
    ]) {
      for (final failedTiles in [false, true]) {
        testWidgets(
          'marker drag updates immediately without panning: $kind $view tilesFailed=$failedTiles',
          (tester) async {
            final selection = ValueNotifier<ConfirmedLocation?>(
              ConfirmedLocation(
                latitude: 15.25,
                longitude: 120.57,
                source: LocationSource.gps,
                accuracyMeters: 5,
              ),
            );
            addTearDown(selection.dispose);
            final updates = <LatLng>[];
            final tiles = ControlledTileProvider();
            FlutterMap? map;
            await tester.pumpWidget(
              MaterialApp(
                home: Padding(
                  padding: const EdgeInsets.fromLTRB(35, 25, 15, 20),
                  child: ValueListenableBuilder(
                    valueListenable: selection,
                    builder: (_, value, _) => IncidentMap(
                      selection: value,
                      tileProvider: tiles,
                      onSelect: (point) {
                        updates.add(point);
                        selection.value = ConfirmedLocation(
                          latitude: point.latitude,
                          longitude: point.longitude,
                          source: LocationSource.manualPin,
                        );
                      },
                      viewBuilder: (value) {
                        map = value;
                        return value;
                      },
                    ),
                  ),
                ),
              ),
            );
            await tester.pump();
            if (failedTiles) {
              tiles.fail();
              await tester.pumpAndSettle();
              expect(
                find.textContaining('Map tiles unavailable'),
                findsOneWidget,
              );
            }
            final controller = map!.mapController!;
            controller.move(const LatLng(15.25, 120.57), view.zoom);
            controller.rotate(view.rotation);
            await tester.pump();
            final camera = controller.camera;
            final initialPoint = tester
                .widget<MarkerLayer>(find.byType(MarkerLayer))
                .markers
                .single
                .point;
            final initialScreenPoint = camera.latLngToScreenOffset(
              initialPoint,
            );
            final grab = tester.getCenter(find.byIcon(Icons.location_pin));
            final gesture = await tester.startGesture(grab, kind: kind);
            const offsets = [Offset(12, 4), Offset(30, 10), Offset(55, 25)];
            for (var i = 0; i < offsets.length; i++) {
              await gesture.moveTo(grab + offsets[i]);
              await tester.pump();
              expect(
                updates,
                hasLength(i + 1),
                reason: 'Each moved pointer position updates the draft before release.',
              );
              final point = tester
                  .widget<MarkerLayer>(find.byType(MarkerLayer))
                  .markers
                  .single
                  .point;
              expect(point, updates.last);
              final screenPoint = camera.latLngToScreenOffset(point);
              expect(
                (screenPoint - initialScreenPoint - offsets[i]).distance,
                lessThan(0.01),
                reason: 'Preserve grab offset, zoom and rotation.',
              );
              expect(controller.camera.center, camera.center);
              expect(controller.camera.zoom, camera.zoom);
              expect(controller.camera.rotation, camera.rotation);
            }
            await gesture.moveTo(grab + offsets.last);
            await tester.pump();
            expect(updates, hasLength(offsets.length));
            await gesture.up();
            await tester.pump(const Duration(milliseconds: 350));
            expect(
              updates,
              hasLength(offsets.length),
              reason:
                  'Release must not emit another drag or map tap selection.',
            );
            expect(controller.camera.center, camera.center);
            expect(selection.value!.source, LocationSource.manualPin);
            expect(selection.value!.accuracyMeters, isNull);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
          },
        );
      }
    }
  }

  testWidgets('a second finger cannot take over or jump a marker drag', (
    tester,
  ) async {
    FlutterMap? map;
    final updates = <LatLng>[];
    await tester.pumpWidget(
      MaterialApp(
        home: IncidentMap(
          selection: ConfirmedLocation(
            latitude: 15.25,
            longitude: 120.57,
            source: LocationSource.manualPin,
          ),
          onSelect: updates.add,
          tileProvider: ControlledTileProvider(),
          viewBuilder: (value) {
            map = value;
            return value;
          },
        ),
      ),
    );
    await tester.pump();
    final controller = map!.mapController!;
    final camera = controller.camera;
    final grab = tester.getCenter(find.byIcon(Icons.location_pin));
    final first = await tester.startGesture(
      grab,
      pointer: 1,
      kind: PointerDeviceKind.touch,
    );
    await first.moveTo(grab + const Offset(10, 5));
    await tester.pump();
    expect(updates, hasLength(1));
    final firstPoint = updates.single;
    final second = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.location_pin)) + const Offset(8, 8),
      pointer: 2,
      kind: PointerDeviceKind.touch,
    );
    await tester.pump();
    await second.moveBy(const Offset(9, 9));
    await tester.pump();
    expect(
      updates,
      hasLength(1),
      reason: 'A second finger must not jump or take over the pin.',
    );
    await first.moveBy(const Offset(12, 6));
    await tester.pump();
    expect(updates, hasLength(2), reason: 'The first finger keeps the drag.');
    expect(
      (camera.latLngToScreenOffset(updates.last) -
              camera.latLngToScreenOffset(firstPoint) -
              const Offset(12, 6))
          .distance,
      lessThan(0.01),
    );
    expect(controller.camera.center, camera.center);
    await first.up();
    await tester.pump();
    await second.up();
    await tester.pump(const Duration(milliseconds: 350));
    expect(updates, hasLength(2));
    expect(controller.camera.center, camera.center);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'disposal during a marker drag ignores subsequent pointer events',
    (tester) async {
      var updates = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: IncidentMap(
            selection: ConfirmedLocation(
              latitude: 15.25,
              longitude: 120.57,
              source: LocationSource.manualPin,
            ),
            onSelect: (_) => updates++,
            tileProvider: ControlledTileProvider(),
          ),
        ),
      );
      await tester.pump();
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.location_pin)),
      );
      await gesture.moveBy(const Offset(10, 5));
      await tester.pump();
      expect(updates, 1);
      final detector = tester.widget<RawGestureDetector>(
        find
            .ancestor(
              of: find.byIcon(Icons.location_pin),
              matching: find.byType(RawGestureDetector),
            )
            .first,
      );
      final factory = detector.gestures.values.single;
      final recognizer = factory.constructor();
      factory.initializer(recognizer);
      final lateStart = (recognizer as PanGestureRecognizer).onStart!;
      final lateUpdate = recognizer.onUpdate!;
      recognizer.dispose();
      await tester.pumpWidget(const SizedBox());
      lateStart(DragStartDetails(globalPosition: const Offset(100, 100)));
      lateUpdate(
        DragUpdateDetails(
          globalPosition: const Offset(120, 110),
          delta: const Offset(20, 10),
        ),
      );
      await gesture.moveBy(const Offset(20, 10));
      await gesture.up();
      await tester.pump(const Duration(seconds: 16));
      expect(updates, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'drag and map tap use the same wrapped coordinate at the date line',
    (tester) async {
      FlutterMap? map;
      final points = <LatLng>[];
      await tester.pumpWidget(
        MaterialApp(
          home: IncidentMap(
            selection: ConfirmedLocation(
              latitude: 0,
              longitude: 179.99,
              source: LocationSource.manualPin,
            ),
            onSelect: points.add,
            tileProvider: ControlledTileProvider(),
            viewBuilder: (value) {
              map = value;
              return value;
            },
          ),
        ),
      );
      await tester.pump();
      final controller = map!.mapController!;
      controller.move(const LatLng(0, 179.99), 8);
      await tester.pump();
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.location_pin)),
      );
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 350));
      expect(points, hasLength(1));
      final dragged = points.single;
      expect(dragged.longitude, inInclusiveRange(-180, 180));
      expect(dragged.longitude, lessThan(0));
      // The pin's geographic anchor is at the map center, below its grab point.
      await tester.tapAt(
        tester.getCenter(find.byType(FlutterMap)) + const Offset(40, 0),
      );
      await tester.pump(const Duration(milliseconds: 350));
      expect(points, hasLength(2));
      expect(points.last.latitude, closeTo(dragged.latitude, 0.000001));
      expect(points.last.longitude, closeTo(dragged.longitude, 0.000001));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('cancelling marker drag leaves ordinary map panning available', (
    tester,
  ) async {
    FlutterMap? map;
    var updates = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: IncidentMap(
          selection: ConfirmedLocation(
            latitude: 15.25,
            longitude: 120.57,
            source: LocationSource.manualPin,
          ),
          onSelect: (_) => updates++,
          tileProvider: ControlledTileProvider(),
          viewBuilder: (value) {
            map = value;
            return value;
          },
        ),
      ),
    );
    await tester.pump();
    final gesture = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.location_pin)),
    );
    await gesture.moveBy(const Offset(10, 5));
    await tester.pump();
    expect(updates, 1);
    await gesture.cancel();
    await tester.pump();
    final center = map!.mapController!.camera.center;
    final rect = tester.getRect(find.byType(FlutterMap));
    await tester.dragFrom(
      rect.topLeft + const Offset(60, 80),
      const Offset(80, 40),
    );
    await tester.pumpAndSettle();
    expect(map!.mapController!.camera.center, isNot(center));
    expect(updates, 1, reason: 'Panning the background is not a selection.');
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
