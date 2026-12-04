import 'package:geolocator/geolocator.dart';

const double campusLatitude = 15.241652673917553;
const double campusLongitude = 120.56758437427484;
const double campusGeofenceRadius = 150.0;

enum CampusGeofenceStatus {
  inside,
  outside,
  unknown,
  permissionDenied,
  permissionDeniedForever,
  servicesDisabled,
}

class CampusGeofenceResult {
  const CampusGeofenceResult(this.status,
      {this.distanceMeters, this.accuracyMeters, this.latitude, this.longitude});

  final CampusGeofenceStatus status;
  final double? distanceMeters;
  final double? accuracyMeters;
  final double? latitude;
  final double? longitude;
}

CampusGeofenceResult classifyCampusLocation(double? latitude, double? longitude,
    {double? accuracyMeters}) {
  if (latitude == null ||
      longitude == null ||
      !latitude.isFinite ||
      !longitude.isFinite ||
      latitude.abs() > 90 ||
      longitude.abs() > 180) {
    return const CampusGeofenceResult(CampusGeofenceStatus.unknown);
  }

  final distance = Geolocator.distanceBetween(
      campusLatitude, campusLongitude, latitude, longitude);
  if (!distance.isFinite || distance < 0) {
    return const CampusGeofenceResult(CampusGeofenceStatus.unknown);
  }
  return CampusGeofenceResult(
    distance <= campusGeofenceRadius
        ? CampusGeofenceStatus.inside
        : CampusGeofenceStatus.outside,
    distanceMeters: distance,
    latitude: latitude,
    longitude: longitude,
    accuracyMeters:
        accuracyMeters != null && accuracyMeters.isFinite && accuracyMeters > 0
            ? accuracyMeters
            : null,
  );
}

/// Form-scoped, foreground only. A refresh joins an already running request.
class CampusLocationLookup {
  CampusLocationLookup({
    Future<CampusGeofenceResult> Function()? load,
    this._elapsed,
  }) : _load = load ?? checkCampusLocation;

  final Future<CampusGeofenceResult> Function() _load;
  final Duration Function()? _elapsed;
  final _clock = Stopwatch()..start();
  Duration get _elapsedTime => _elapsed?.call() ?? _clock.elapsed;
  Future<CampusGeofenceResult>? _pending;
  CampusGeofenceResult? _observed;
  Duration? _observedAt;

  CampusGeofenceResult? get observation =>
      _observedAt != null &&
          _elapsedTime - _observedAt! < const Duration(seconds: 60)
      ? _observed : null;

  Future<CampusGeofenceResult> read({bool refresh = false}) {
    if (_pending != null) return _pending!;
    final available = observation;
    if (!refresh && available != null) return Future.value(available);
    return _pending = _read();
  }

  Future<CampusGeofenceResult> _read() async {
    try {
      final result = await Future.sync(_load);
      if (result.latitude != null && result.longitude != null) {
        _observed = result;
        _observedAt = _elapsedTime;
      } else {
        _observed = null;
        _observedAt = null;
      }
      return result;
    } catch (_) {
      _observed = null;
      _observedAt = null;
      return const CampusGeofenceResult(CampusGeofenceStatus.unknown);
    } finally {
      _pending = null;
    }
  }
}

/// One user-requested foreground fix; never subscribes to position updates.
Future<CampusGeofenceResult> checkCampusLocation() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const CampusGeofenceResult(CampusGeofenceStatus.servicesDisabled);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      return const CampusGeofenceResult(
          CampusGeofenceStatus.permissionDeniedForever);
    }
    if (permission == LocationPermission.denied) {
      return const CampusGeofenceResult(CampusGeofenceStatus.permissionDenied);
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      return const CampusGeofenceResult(CampusGeofenceStatus.unknown);
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 10)),
    );
    return classifyCampusLocation(position.latitude, position.longitude,
        accuracyMeters: position.accuracy);
  } on LocationServiceDisabledException {
    return const CampusGeofenceResult(CampusGeofenceStatus.servicesDisabled);
  } on PermissionDeniedException {
    return const CampusGeofenceResult(CampusGeofenceStatus.permissionDenied);
  } catch (_) {
    return const CampusGeofenceResult(CampusGeofenceStatus.unknown);
  }
}
