import 'package:geolocator/geolocator.dart';

Position campusPosition({
  double latitude = 15.241652673917553,
  double longitude = 120.56758437427484,
  double accuracy = 5,
}) =>
    Position(
      latitude: latitude,
      longitude: longitude,
      timestamp: DateTime.now(),
      accuracy: accuracy,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

class FakeGeolocator extends GeolocatorPlatform {
  bool servicesEnabled = true;
  LocationPermission permission = LocationPermission.whileInUse;
  LocationPermission requestedPermission = LocationPermission.whileInUse;
  Position position = campusPosition();
  Object? failure;
  Future<Position> Function()? positionLookup;
  double? distanceOverride;
  int positionCalls = 0;
  int permissionRequests = 0;
  int serviceChecks = 0;
  LocationSettings? settings;

  @override
  Future<bool> isLocationServiceEnabled() async {
    serviceChecks++;
    return servicesEnabled;
  }

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    permissionRequests++;
    return requestedPermission;
  }

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async {
    positionCalls++;
    settings = locationSettings;
    if (failure != null) throw failure!;
    return positionLookup == null ? position : await positionLookup!();
  }

  @override
  double distanceBetween(double startLatitude, double startLongitude,
          double endLatitude, double endLongitude) =>
      distanceOverride ??
      super.distanceBetween(
          startLatitude, startLongitude, endLatitude, endLongitude);
}
