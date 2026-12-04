import 'package:flutter_test/flutter_test.dart';
import 'package:ligtasalert/models/confirmed_location.dart';

void main() {
  test('GPS converts to the four API fields', () {
    final location = ConfirmedLocation(
      latitude: 15.25,
      longitude: 120.57,
      source: LocationSource.gps,
      accuracyMeters: 5,
    );
    expect(location.toApiFields(), {
      'latitude': 15.25,
      'longitude': 120.57,
      'location_source': 'gps',
      'location_accuracy': 5.0,
    });
  });

  test('manual pin always discards GPS accuracy', () {
    final location = ConfirmedLocation(
      latitude: 0,
      longitude: 0,
      source: LocationSource.manualPin,
      accuracyMeters: 5,
    );
    expect(location.accuracyMeters, isNull);
    expect(location.toApiFields()['location_source'], 'manual_pin');
  });

  for (final pair in [
    (-90.1, 0.0),
    (90.1, 0.0),
    (0.0, -180.1),
    (0.0, 180.1),
    (double.nan, 0.0),
    (0.0, double.infinity),
    (double.negativeInfinity, 0.0),
  ]) {
    test('rejects invalid coordinate $pair', () {
      expect(
        () => ConfirmedLocation(
          latitude: pair.$1,
          longitude: pair.$2,
          source: LocationSource.gps,
        ),
        throwsArgumentError,
      );
    });
  }
  for (final accuracy in [0.0, -1.0, double.nan, double.infinity]) {
    test('rejects invalid GPS accuracy $accuracy', () {
      expect(
        () => ConfirmedLocation(
          latitude: 90,
          longitude: -180,
          source: LocationSource.gps,
          accuracyMeters: accuracy,
        ),
        throwsArgumentError,
      );
    });
  }
  test('boundary coordinates and absent accuracy are valid', () {
    expect(
      ConfirmedLocation(
        latitude: -90,
        longitude: 180,
        source: LocationSource.gps,
      ).toApiFields()['location_accuracy'],
      isNull,
    );
  });
}
