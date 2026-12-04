import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:ligtasalert/services/campus_geofence.dart';

import 'geofence_test_utils.dart';

void main() {
  late GeolocatorPlatform original;
  late FakeGeolocator gps;

  setUp(() {
    original = GeolocatorPlatform.instance;
    gps = FakeGeolocator();
    GeolocatorPlatform.instance = gps;
  });
  tearDown(() => GeolocatorPlatform.instance = original);

  test('the approved campus center is inside at zero metres', () {
    final result = classifyCampusLocation(15.241652673917553, 120.56758437427484);
    expect(result.status, CampusGeofenceStatus.inside);
    expect(result.distanceMeters, 0);
  });

  // Independent northward fixtures: approximately 100, 200, 149.9 and 150.1 m.
  for (final (latitude, expectedDistance, status) in [
    (15.242550989201672, 100.0, CampusGeofenceStatus.inside),
    (15.243449304485792, 200.0, CampusGeofenceStatus.outside),
    (15.242999248528449, 149.9, CampusGeofenceStatus.inside),
    (15.243001045159016, 150.1, CampusGeofenceStatus.outside),
  ]) {
    test('unrounded coordinate distance $expectedDistance m is $status', () {
      final result = classifyCampusLocation(latitude, 120.56758437427484);
      expect(result.distanceMeters, closeTo(expectedDistance, 0.01));
      expect(result.status, status);
    });
  }

  for (final (distance, status) in [
    (149.999999, CampusGeofenceStatus.inside),
    (150.0, CampusGeofenceStatus.inside),
    (150.000001, CampusGeofenceStatus.outside),
  ]) {
    test('comparison includes exactly 150 m but not $distance beyond it', () {
      gps.distanceOverride = distance;
      final result = classifyCampusLocation(15.24, 120.56);
      expect(result.status, status);
      expect(result.distanceMeters, distance);
    });
  }

  for (final (latitude, longitude) in [
    (null, null),
    (15.24, null),
    (null, 120.56),
    (double.nan, 120.56),
    (15.24, double.infinity),
    (91.0, 120.56),
    (15.24, -181.0),
  ]) {
    test('unavailable or invalid coordinates ($latitude, $longitude) are unknown',
        () {
      final result = classifyCampusLocation(latitude, longitude);
      expect(result.status, CampusGeofenceStatus.unknown);
      expect(result.distanceMeters, isNull);
    });
  }

  test('granted permission performs one bounded current-position lookup', () async {
    final result = await checkCampusLocation();
    expect(result.status, CampusGeofenceStatus.inside);
    expect(result.accuracyMeters, 5);
    expect(gps.positionCalls, 1);
    expect(gps.permissionRequests, 0);
    expect(gps.settings?.timeLimit, const Duration(seconds: 10));
  });

  test('permission can be granted after an explicit request', () async {
    gps.permission = LocationPermission.denied;
    final result = await checkCampusLocation();
    expect(result.status, CampusGeofenceStatus.inside);
    expect(gps.permissionRequests, 1);
    expect(gps.positionCalls, 1);
  });

  test('denied permission never classifies the user as outside', () async {
    gps.permission = LocationPermission.denied;
    gps.requestedPermission = LocationPermission.denied;
    final result = await checkCampusLocation();
    expect(result.status, CampusGeofenceStatus.permissionDenied);
    expect(gps.positionCalls, 0);
  });

  for (final alreadyPermanent in [false, true]) {
    test('permanent denial is handled, alreadyPermanent=$alreadyPermanent',
        () async {
      gps.permission = alreadyPermanent
          ? LocationPermission.deniedForever
          : LocationPermission.denied;
      gps.requestedPermission = LocationPermission.deniedForever;
      final result = await checkCampusLocation();
      expect(result.status, CampusGeofenceStatus.permissionDeniedForever);
      expect(gps.permissionRequests, alreadyPermanent ? 0 : 1);
      expect(gps.positionCalls, 0);
    });
  }

  test('disabled services do not prompt for permission or obtain a position',
      () async {
    gps.servicesEnabled = false;
    final result = await checkCampusLocation();
    expect(result.status, CampusGeofenceStatus.servicesDisabled);
    expect(gps.positionCalls, 0);
    expect(gps.permissionRequests, 0);
  });

  for (final error in [
    TimeoutException('lookup timed out'),
    StateError('private provider failure'),
  ]) {
    test('GPS failure ${error.runtimeType} returns unknown', () async {
      gps.failure = error;
      final result = await checkCampusLocation();
      expect(result.status, CampusGeofenceStatus.unknown);
      expect(result.distanceMeters, isNull);
    });
  }

  test('services disabled during lookup are handled deliberately', () async {
    gps.failure = const LocationServiceDisabledException();
    expect((await checkCampusLocation()).status,
        CampusGeofenceStatus.servicesDisabled);
  });

  test('permission revoked during lookup is unavailable, not outside', () async {
    gps.failure = const PermissionDeniedException('revoked');
    expect((await checkCampusLocation()).status,
        CampusGeofenceStatus.permissionDenied);
  });

  test('unknown permission never attempts a position lookup', () async {
    gps.permission = LocationPermission.unableToDetermine;
    expect((await checkCampusLocation()).status, CampusGeofenceStatus.unknown);
    expect(gps.positionCalls, 0);
  });
}
