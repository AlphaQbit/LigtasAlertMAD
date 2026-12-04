import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/link.dart';

import '../models/confirmed_location.dart';
import '../services/campus_geofence.dart';

class IncidentMap extends StatefulWidget {
  const IncidentMap({
    super.key,
    required this.selection,
    required this.onSelect,
    this.tileProvider,
    this.viewBuilder,
  });

  final ConfirmedLocation? selection;
  final ValueChanged<LatLng> onSelect;
  final TileProvider? tileProvider;
  final Widget Function(FlutterMap)? viewBuilder;

  @override
  State<IncidentMap> createState() => _IncidentMapState();
}

class _IncidentMapState extends State<IncidentMap> {
  static const _fallback = Center(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: Text(
        'Map unavailable. You can use GPS if '
        'available, or Cancel and send an alert without a map location.',
      ),
    ),
  );

  bool _mapReady = false;
  bool _tilesReady = false;
  bool _tilesFailed = false;
  bool _failed = false;
  bool _tileStatusQueued = false;
  // TileImage equality uses coordinates; replacements need independent lifetimes.
  final _observedTiles = Set<TileImage>.identity();
  Timer? _deadline;
  final _controller = MapController();
  Offset? _dragPointer;
  LatLng? _dragPoint;
  late final _tiles = TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'com.example.ligtasalert',
    tileProvider: widget.tileProvider,
    maxNativeZoom: 19,
    errorTileCallback: (tile, _, _) => _observeTile(tile),
    tileBuilder: (_, child, tile) {
      _observeTile(tile);
      return child;
    },
  );

  void _observeTile(TileImage tile) {
    if (_observedTiles.add(tile)) {
      tile.addListener(_scheduleTileStatus);
      unawaited(tile.cancelLoading.future.then((_) {
        if (!_observedTiles.remove(tile)) return;
        tile.removeListener(_scheduleTileStatus);
        _scheduleTileStatus();
      }));
    }
    _scheduleTileStatus();
  }

  void _scheduleTileStatus() {
    if (!mounted || _failed || _tileStatusQueued) return;
    _tileStatusQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tileStatusQueued = false;
      if (!mounted || _failed) return;
      final tiles = _observedTiles
          .where((tile) => !tile.cancelLoading.isCompleted)
          .toList();
      final hasImage = tiles.any(
        (tile) => tile.imageInfo != null && !tile.loadError,
      );
      // Retained buffer tiles count too: one good tile cannot hide another error.
      final recovered = tiles.isNotEmpty && tiles.every(
        (tile) => tile.imageInfo != null && !tile.loadError,
      );
      if (tiles.any((tile) => tile.loadError)) {
        _tilesUnavailable('tile-load');
      }
      if ((!_tilesReady && hasImage) || (_tilesFailed && recovered)) {
        if (_mapReady) _deadline?.cancel();
        setState(() {
          _tilesReady = _tilesReady || hasImage;
          if (recovered) _tilesFailed = false;
        });
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void initState() {
    super.initState();
    _deadline = Timer(const Duration(seconds: 15), () {
      if (!_mapReady) {
        _unavailable('readiness-timeout');
      } else {
        _tilesUnavailable('tile-timeout');
      }
    });
  }

  void _tilesUnavailable(String category) {
    if (!mounted || _failed || _tilesFailed) return;
    if (_mapReady) _deadline?.cancel();
    setState(() => _tilesFailed = true);
    debugPrint('Incident map tiles unavailable: $category.');
  }

  void _recordFailure(String category) {
    _deadline?.cancel();
    _failed = true;
    // Never include exception values, URLs, coordinates, or user data.
    debugPrint('Incident map unavailable: $category.');
  }

  void _unavailable(String category) {
    if (!mounted || _failed) return;
    setState(() => _recordFailure(category));
  }

  @override
  void didUpdateWidget(covariant IncidentMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selection != widget.selection &&
        widget.selection?.source == LocationSource.gps) {
      _moveCamera();
    }
  }

  void _startMarkerDrag(DragStartDetails details) {
    final selection = widget.selection;
    if (!mounted || !_mapReady || _failed || selection == null) return;
    _dragPointer = details.globalPosition;
    _dragPoint = LatLng(selection.latitude, selection.longitude);
  }

  void _updateMarkerDrag(DragUpdateDetails details) {
    if (!mounted ||
        !_mapReady ||
        _failed ||
        _dragPointer == null ||
        _dragPoint == null) {
      return;
    }
    final delta = details.globalPosition - _dragPointer!;
    _dragPointer = details.globalPosition;
    if (delta == Offset.zero) return;
    final camera = _controller.camera;
    // Global screen deltas preserve the grab offset even when the map is rotated.
    final point = camera.offsetToCrs(
      camera.latLngToScreenOffset(_dragPoint!) + delta,
    );
    if (point == _dragPoint) return;
    _dragPoint = point;
    widget.onSelect(point);
  }

  void _endMarkerDrag() {
    _dragPointer = null;
    _dragPoint = null;
  }

  void _moveCamera() {
    final selection = widget.selection;
    if (!_mapReady || selection == null || _failed) return;
    try {
      _controller.move(
        LatLng(selection.latitude, selection.longitude),
        _controller.camera.zoom,
      );
    } catch (_) {
      _unavailable('camera-move');
    }
  }

  @override
  void dispose() {
    _deadline?.cancel();
    for (final tile in _observedTiles) {
      tile.removeListener(_scheduleTileStatus);
    }
    _observedTiles.clear();
    _endMarkerDrag();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return _fallback;
    }
    final selection = widget.selection;
    final map = FlutterMap(
      mapController: _controller,
      options: MapOptions(
        initialCenter: selection == null
            ? const LatLng(campusLatitude, campusLongitude)
            : LatLng(selection.latitude, selection.longitude),
        initialZoom: 18,
        maxZoom: 20,
        onMapReady: () {
          if (!mounted || _failed) return;
          _mapReady = true;
          if (_tilesReady || _tilesFailed) _deadline?.cancel();
          _moveCamera();
          setState(() {});
        },
        onTap: (_, point) {
          if (mounted && !_failed) widget.onSelect(point);
        },
      ),
      children: [
        _tiles,
        MarkerLayer(
          markers: [
            if (selection != null)
              Marker(
                point: LatLng(selection.latitude, selection.longitude),
                width: 48,
                height: 48,
                alignment: Alignment.topCenter,
                child: RawGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  gestures: {
                    _MarkerPanGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          _MarkerPanGestureRecognizer
                        >(
                          _MarkerPanGestureRecognizer.new,
                          (recognizer) => recognizer
                            ..dragStartBehavior = DragStartBehavior.down
                            ..onStart = _startMarkerDrag
                            ..onUpdate = _updateMarkerDrag
                            ..onCancel = _endMarkerDrag
                            ..onEnd = (_) => _endMarkerDrag(),
                        ),
                  },
                  child: const Tooltip(
                    message: 'Draft incident location',
                    child: Icon(
                      Icons.location_pin,
                      size: 40,
                      color: Colors.red,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
    final Widget view;
    try {
      view = widget.viewBuilder?.call(map) ?? map;
    } catch (_) {
      // Only this factory call is guarded; descendants build later in Flutter.
      _recordFailure('view-factory');
      return _fallback;
    }
    return Column(
      children: [
        if (!_mapReady)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('Initializing map...'),
          ),
        if (_mapReady && !_tilesReady && !_tilesFailed)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('Loading map tiles...'),
          ),
        if (_tilesFailed)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Map tiles unavailable or incomplete. You can still tap the map '
              'to select a location, use GPS, or Cancel.',
            ),
          ),
        Expanded(child: view),
        Link(
          uri: Uri.https('www.openstreetmap.org', '/copyright'),
          builder: (_, followLink) => TextButton(
            onPressed: followLink,
            child: const Text('© OpenStreetMap contributors'),
          ),
        ),
      ],
    );
  }
}

class _MarkerPanGestureRecognizer extends PanGestureRecognizer {
  int? _owner;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    // The first finger owns the drag. Flutter's default latestPointer strategy
    // would otherwise switch fingers mid-drag and jump the pin.
    _owner ??= event.pointer;
    super.addAllowedPointer(event);
  }

  @override
  void addAllowedPointerPanZoom(PointerPanZoomStartEvent event) {
    _owner ??= event.pointer;
    super.addAllowedPointerPanZoom(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _owner &&
        (event is PointerMoveEvent || event is PointerPanZoomUpdateEvent)) {
      // Swallow extra pointers: the pin stays put and the map cannot pan.
      return;
    }
    // Claim marker movement before FlutterMap's ancestor scale/pan recognizer.
    if (event is PointerMoveEvent && event.delta != Offset.zero) {
      resolve(GestureDisposition.accepted);
    }
    super.handleEvent(event);
  }

  @override
  void acceptGesture(int pointer) {
    if (pointer == _owner) super.acceptGesture(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _owner = null;
    super.didStopTrackingLastPointer(pointer);
  }
}
