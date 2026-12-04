import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../models/confirmed_location.dart';
import '../services/campus_geofence.dart';
import '../widgets/incident_map.dart';

typedef LocationMapBuilder = Widget Function(
  ConfirmedLocation? draft,
  ValueChanged<LatLng> onSelect,
);

class LocationPickerPage extends StatefulWidget {
  const LocationPickerPage({
    super.key,
    required this.lookup,
    this.initialLocation,
    this.mapBuilder,
  });

  final CampusLocationLookup lookup;
  final ConfirmedLocation? initialLocation;
  final LocationMapBuilder? mapBuilder;

  @override
  State<LocationPickerPage> createState() => _LocationPickerPageState();
}

class _LocationPickerPageState extends State<LocationPickerPage> {
  ConfirmedLocation? _draft;
  int _revision = 0;
  int _request = 0;
  bool _locating = false;
  String? _gpsMessage;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialLocation;
    if (_draft == null) _locate();
  }

  Future<void> _locate({bool refresh = false}) async {
    final request = ++_request;
    final revision = _revision;
    setState(() {
      _locating = true;
      _gpsMessage = null;
    });
    final result = await widget.lookup.read(refresh: refresh);
    if (!mounted || request != _request) return;
    setState(() {
      _locating = false;
      if (result.latitude == null || result.longitude == null) {
        _gpsMessage =
            'GPS unavailable. You can still select a pin on the map '
            'or cancel and send an alert without coordinates.';
      } else if (revision == _revision) {
        _draft = ConfirmedLocation(
          latitude: result.latitude!,
          longitude: result.longitude!,
          source: LocationSource.gps,
          accuracyMeters: result.accuracyMeters,
        );
      }
    });
  }

  void _select(LatLng point) {
    if (!mounted) return;
    setState(() {
      _revision++;
      _draft = ConfirmedLocation(
        latitude: point.latitude,
        longitude: point.longitude,
        source: LocationSource.manualPin,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final summary = draft == null
        ? 'Campus center is context only. No incident location selected.'
        : '${draft.source == LocationSource.gps ? 'GPS estimate' : 'Manual pin (not verified GPS)'}: '
              '${draft.latitude.toStringAsFixed(6)}, ${draft.longitude.toStringAsFixed(6)}'
              '${draft.accuracyMeters == null ? '' : ' · accuracy ${draft.accuracyMeters!.toStringAsFixed(1)} m'}';
    return Scaffold(
      appBar: AppBar(title: const Text('Incident location')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child:
                  widget.mapBuilder?.call(draft, _select) ??
                  IncidentMap(selection: draft, onSelect: _select),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(liveRegion: true, child: Text(summary)),
                    const SizedBox(height: 8),
                    const Text(
                      'Tap the map or drag the pin. Moving the camera '
                      'does not select a location. Selection is optional.',
                    ),
                    if (_gpsMessage != null) Text(_gpsMessage!),
                    TextButton.icon(
                      onPressed: _locating
                          ? null
                          : () => _locate(refresh: true),
                      icon: const Icon(Icons.my_location),
                      label: Text(
                        _locating ? 'Getting GPS...' : 'Use current GPS',
                      ),
                    ),
                    FilledButton(
                      onPressed: draft == null
                          ? null
                          : () => Navigator.of(context).pop(draft),
                      child: const Text('Confirm Location'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
