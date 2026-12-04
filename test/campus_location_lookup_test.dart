import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ligtasalert/services/campus_geofence.dart';

void main() {
  test('a backward wall-clock adjustment must not extend cache lifetime',
      () async {
    var wallTime = DateTime(2026, 1, 1, 12);
    var elapsed = Duration.zero;
    var calls = 0;
    final lookup = CampusLocationLookup(
      elapsed: () => elapsed,
      load: () async {
        calls++;
        return classifyCampusLocation(15.25, 120.57);
      },
    );
    await lookup.read();
    // Elapsed time continues forward even when a simulated system clock jumps.
    wallTime = wallTime.subtract(const Duration(hours: 1))
        .add(const Duration(seconds: 60));
    elapsed = const Duration(seconds: 60);
    expect(wallTime.isBefore(DateTime(2026, 1, 1, 12)), isTrue);
    await lookup.read();
    expect(calls, 2, reason: 'An hour-clock rollback must not prolong a fix.');
  });
  test('synchronous lookup failure does not leave a completed in-flight cache',
      () async {
    var calls = 0;
    final lookup = CampusLocationLookup(load: () {
      calls++;
      throw StateError('synchronous failure');
    });
    await lookup.read();
    await lookup.read(refresh: true);
    expect(calls, 2);
  });
  test(
    'successful classification retains coordinates without changing status',
    () {
      final result = classifyCampusLocation(
        15.241652673917553,
        120.56758437427484,
      );
      expect(result.status, CampusGeofenceStatus.inside);
      expect(result.latitude, 15.241652673917553);
      expect(result.longitude, 120.56758437427484);
      expect(result.distanceMeters, 0);
    },
  );
  test('concurrent checks join one request, including refresh', () async {
    final pending = Completer<CampusGeofenceResult>();
    var calls = 0;
    final lookup = CampusLocationLookup(
      load: () {
        calls++;
        return pending.future;
      },
    );
    final first = lookup.read();
    final second = lookup.read(refresh: true);
    expect(calls, 1);
    pending.complete(classifyCampusLocation(15.25, 120.57));
    expect((await first).latitude, 15.25);
    expect(identical(await first, await second), isTrue);
  });
  test(
    'fresh observation is reused, expires, and refresh bypasses it',
    () async {
      var elapsed = Duration.zero;
      var calls = 0;
      final lookup = CampusLocationLookup(
        elapsed: () => elapsed,
        load: () async {
          calls++;
          return classifyCampusLocation(15.25, 120.57);
        },
      );
      await lookup.read();
      await lookup.read();
      expect(calls, 1);
      await lookup.read(refresh: true);
      expect(calls, 2);
      elapsed = const Duration(seconds: 61);
      expect(lookup.observation, isNull);
      await lookup.read();
      expect(calls, 3);
    },
  );
  test('cache reuses before 60 seconds and expires at exactly 60 seconds',
      () async {
    var elapsed = Duration.zero;
    var calls = 0;
    final lookup = CampusLocationLookup(
      elapsed: () => elapsed,
      load: () async {
        calls++;
        return classifyCampusLocation(15.25, 120.57);
      },
    );
    final initial = await lookup.read();
    elapsed = const Duration(seconds: 59, milliseconds: 999);
    expect(identical(await lookup.read(), initial), isTrue);
    expect(calls, 1);
    elapsed = const Duration(seconds: 60);
    expect(lookup.observation, isNull);
    await lookup.read();
    expect(calls, 2);
    elapsed = const Duration(seconds: 121);
    await lookup.read();
    expect(calls, 3);
  });
  for (final expired in [false, true]) {
    test('failed explicit refresh discards the old success: expired=$expired',
        () async {
      var elapsed = Duration.zero;
      var calls = 0;
      final lookup = CampusLocationLookup(
        elapsed: () => elapsed,
        load: () async {
          calls++;
          return calls == 2
              ? const CampusGeofenceResult(CampusGeofenceStatus.unknown)
              : classifyCampusLocation(calls == 1 ? 15.25 : 15.26, 120.57);
        },
      );
      await lookup.read();
      elapsed = Duration(seconds: expired ? 61 : 10);
      final failed = await lookup.read(refresh: true);
      expect(failed.status, CampusGeofenceStatus.unknown);
      expect(lookup.observation, isNull);
      expect((await lookup.read()).latitude, 15.26);
      expect(calls, 3);
    });
  }
  test('failure is non-blocking and is not cached', () async {
    var calls = 0;
    final lookup = CampusLocationLookup(
      load: () async {
        calls++;
        throw StateError('GPS failed');
      },
    );
    expect((await lookup.read()).status, CampusGeofenceStatus.unknown);
    expect(lookup.observation, isNull);
    await lookup.read();
    expect(calls, 2);
  });
}
