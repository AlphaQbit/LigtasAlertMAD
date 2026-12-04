enum LocationSource { gps, manualPin }

/// An immutable selection; a GPS observation is not confirmed until the user agrees.
class ConfirmedLocation {
  factory ConfirmedLocation({
    required double latitude,
    required double longitude,
    required LocationSource source,
    double? accuracyMeters,
  }) {
    if (!latitude.isFinite ||
        latitude.abs() > 90 ||
        !longitude.isFinite ||
        longitude.abs() > 180) {
      throw ArgumentError('Location coordinates must be finite and in range.');
    }
    if (source == LocationSource.manualPin) {
      accuracyMeters = null;
    } else if (accuracyMeters != null &&
        (!accuracyMeters.isFinite || accuracyMeters <= 0)) {
      throw ArgumentError('GPS accuracy must be finite and positive.');
    }
    return ConfirmedLocation._(latitude, longitude, source, accuracyMeters);
  }

  const ConfirmedLocation._(
    this.latitude,
    this.longitude,
    this.source,
    this.accuracyMeters,
  );

  final double latitude;
  final double longitude;
  final LocationSource source;
  final double? accuracyMeters;

  Map<String, Object?> toApiFields() => {
    'latitude': latitude,
    'longitude': longitude,
    'location_source': source == LocationSource.gps ? 'gps' : 'manual_pin',
    'location_accuracy': accuracyMeters,
  };
}
