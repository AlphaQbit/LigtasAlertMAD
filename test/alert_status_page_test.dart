import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ligtasalert/alert_status_page.dart';
import 'package:ligtasalert/constants.dart';
import 'package:ligtasalert/services/alert_api.dart';
import 'package:ligtasalert/models/confirmed_location.dart';

/// Stands in for the Laravel backend so the test drives status changes itself.
class FakeAlertApi extends AlertApi {
  FakeAlertApi(this.status,
      {this.shouldFail = false, this.throwUnexpected = false});

  String status;
  bool shouldFail;

  /// Throws something the page does not expect, like a malformed payload.
  bool throwUnexpected;
  int pollCount = 0;

  @override
  Future<Alert> fetchAlert(int id) async {
    pollCount++;
    if (throwUnexpected) {
      throw StateError('Simulated unexpected failure');
    }
    if (shouldFail) {
      throw AlertApiException('Simulated failure');
    }
    return Alert.fromJson({
      'id': id,
      'user_id': 1,
      'facility': 'MCC MAIN',
      'type': 'Medical',
      'location': 'Room 204',
      'status': status,
      'open': status != kStatusResolved,
      'response_seconds': status == kStatusActive ? null : 12,
    } as Map<String, dynamic>);
  }

  @override
  Future<Alert> sendAlert({
    required String facility,
    required String type,
    required String location,
    String details = '',
    ConfirmedLocation? confirmedLocation,
  }) =>
      throw UnimplementedError();
}

Alert buildAlert({String status = kStatusActive}) => Alert.fromJson({
      'id': 1,
      'user_id': 1,
      'facility': 'MCC MAIN',
      'type': 'Medical',
      'location': 'Room 204',
      'status': status,
      'open': status != kStatusResolved,
    } as Map<String, dynamic>);

void main() {
  /// The status card shows an infinite spinner while the alert is open, so
  /// pumpAndSettle never settles. Everything on this page must use bounded
  /// pumps instead.
  Future<void> pumpBriefly(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// The status page is a scroll view; scroll a target into view before
  /// asserting on it so off-screen-but-present widgets still count.
  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await pumpBriefly(tester);
  }

  Future<void> pumpStatus(WidgetTester tester, AlertApi api,
      {Alert? alert}) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: AlertStatusPage(alert: alert ?? buildAlert(), api: api)),
    );
  }

  testWidgets('shows the sent state and the alert details', (tester) async {
    await pumpStatus(tester, FakeAlertApi(kStatusActive));

    // "Alert Sent" shows in both the app bar and the status card, so assert on
    // the card's own copy plus the alert details instead.
    expect(find.text('Help is on the way. Stay where you are.'), findsOneWidget);
    await scrollTo(tester, find.text('MCC MAIN'));
    expect(find.text('MCC MAIN'), findsOneWidget);
    expect(find.text('Room 204'), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);
  });

  testWidgets('renders without overflow on a small phone', (tester) async {
    await pumpStatus(tester, FakeAlertApi(kStatusActive));
    expect(tester.takeException(), isNull);
  });

  for (final status in [401, 403]) {
    testWidgets('$status stops tracking without discarding the last known alert',
        (tester) async {
      var requests = 0;
      final api = AlertApi(client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/alerts/1');
        requests++;
        return http.Response('{"message":"Denied"}', status);
      }));
      try {
        await pumpStatus(tester, api,
            alert: buildAlert(status: kStatusAcknowledged));
        await tester.pump(const Duration(seconds: 5));
        await tester.pump();
        expect(find.textContaining(status == 401
            ? 'session has expired'
            : 'permission to view this alert'), findsOneWidget);
        expect(find.textContaining('does not cancel your alert'), findsOneWidget);
        expect(find.text('Help Is On The Way'), findsOneWidget);
        expect(find.text('Updating automatically...'), findsNothing);
        expect(find.textContaining('Lost connection'), findsNothing);
        await tester.pump(const Duration(minutes: 5));
        await tester.pump(const Duration(minutes: 5));
        expect(requests, 1);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox());
        api.close();
      }
    });
  }

  for (final serverError in [false, true]) {
    testWidgets('real API backoff recovers after serverError=$serverError',
        (tester) async {
      var requests = 0;
      final api = AlertApi(client: MockClient((_) async {
        requests++;
        if (requests <= 2) {
          if (!serverError) throw http.ClientException('offline');
          return http.Response('{"message":"Unavailable"}', 503);
        }
        return http.Response(jsonEncode({
          'data': {
            'id': 1, 'user_id': 1, 'facility': 'MCC MAIN', 'type': 'Medical',
            'location': 'Room 204', 'details': '', 'status': 'acknowledged',
            'open': true, 'response_seconds': 12,
            'created_at': null, 'acknowledged_at': null, 'resolved_at': null,
          },
        }), 200);
      }));
      try {
        await pumpStatus(tester, api);
        await tester.pump(const Duration(seconds: 5));
        expect(requests, 1);
        await tester.pump(const Duration(seconds: 4));
        expect(requests, 1);
        await tester.pump(const Duration(seconds: 1));
        expect(requests, 2);
        await tester.pump(const Duration(seconds: 9));
        expect(requests, 2);
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(requests, 3);
        expect(find.textContaining('Lost connection'), findsNothing);
        expect(find.text('Help Is On The Way'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        expect(requests, 4);
      } finally {
        await tester.pumpWidget(const SizedBox());
        api.close();
      }
    });
  }

  testWidgets('a late 401 after disposal does not update or restart tracking',
      (tester) async {
    final response = Completer<http.Response>();
    var requests = 0;
    final api = AlertApi(client: MockClient((_) {
      requests++;
      return response.future;
    }));
    try {
      await pumpStatus(tester, api);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpWidget(const SizedBox());
      response.complete(http.Response('{"message":"Unauthenticated"}', 401));
      await tester.pump();
      await tester.pump(const Duration(minutes: 5));
      expect(requests, 1);
      expect(tester.takeException(), isNull);
    } finally {
      api.close();
    }
  });

  // The whole point of the integration: a rescuer acknowledging on the web
  // has to show up on the rescuee's screen without them doing anything.
  testWidgets('reflects a rescuer acknowledgement on the next poll', (tester) async {
    final api = FakeAlertApi(kStatusActive);
    await pumpStatus(tester, api);

    expect(find.text('Help Is On The Way'), findsNothing);

    api.status = kStatusAcknowledged;
    await tester.pump(const Duration(seconds: 5));
    await pumpBriefly(tester);

    expect(find.text('Help Is On The Way'), findsOneWidget);
    expect(find.text('12s'), findsOneWidget);
  });

  testWidgets('shows resolved as the end of the line', (tester) async {
    final api = FakeAlertApi(kStatusResolved);
    await pumpStatus(tester, api);
    await tester.pump(const Duration(seconds: 5));
    await pumpBriefly(tester);

    expect(find.text('Resolved'), findsWidgets);
    expect(find.text('Updating automatically...'), findsNothing);
  });

  group('polling backoff', () {
    testWidgets('first poll occurs after 5-second interval', (tester) async {
      final api = FakeAlertApi(kStatusActive);

      await pumpStatus(tester, api);

      // Advance by 4.9 seconds - should not poll yet
      await tester.pump(const Duration(milliseconds: 4900));
      expect(api.pollCount, 0);

      // Advance by another 100ms - should trigger first poll (at 5s)
      await tester.pump(const Duration(milliseconds: 100));
      expect(api.pollCount, 1);
    });

    testWidgets('consecutive failures retry after 5, 10, 20, 40 and 60 seconds',
        (tester) async {
      final api = FakeAlertApi(kStatusActive);
      api.shouldFail = true;

      await pumpStatus(tester, api);

      // Initial poll at the base 5-second interval.
      await tester.pump(const Duration(seconds: 5));
      expect(api.pollCount, 1);

      // The first failure retries after 5 seconds, not 10.
      await tester.pump(const Duration(seconds: 4));
      expect(api.pollCount, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(api.pollCount, 2);

      // Then 10, 20, 40, and the 60-second cap.
      await tester.pump(const Duration(seconds: 10));
      expect(api.pollCount, 3);

      await tester.pump(const Duration(seconds: 20));
      expect(api.pollCount, 4);

      await tester.pump(const Duration(seconds: 40));
      expect(api.pollCount, 5);

      await tester.pump(const Duration(seconds: 60));
      expect(api.pollCount, 6);

      await tester.pump(const Duration(seconds: 60));
      expect(api.pollCount, 7, reason: 'the delay stays capped at 60 seconds');
    });

    testWidgets('successful poll resets failure counter and delay', (tester) async {
      final api = FakeAlertApi(kStatusActive);
      api.shouldFail = true;

      await pumpStatus(tester, api);

      // First failure at 5s, second at 10s.
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));

      // Now succeed: the third poll lands 10s later, at 20s.
      api.shouldFail = false;
      await tester.pump(const Duration(seconds: 10));
      expect(api.pollCount, 3); // 2 failures + 1 success

      // Next poll should be at the base 5s interval after success.
      await tester.pump(const Duration(seconds: 5));
      expect(api.pollCount, 4);
    });

    testWidgets('an already-resolved alert is never polled', (tester) async {
      final api = FakeAlertApi(kStatusResolved);

      await pumpStatus(tester, api, alert: buildAlert(status: kStatusResolved));

      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 60));

      expect(api.pollCount, 0,
          reason: 'a resolved alert has nothing left to poll for');
      expect(find.text('Updating automatically...'), findsNothing);
    });

    testWidgets('an unexpected poll error is contained and polling continues',
        (tester) async {
      final api = FakeAlertApi(kStatusActive);
      api.throwUnexpected = true;

      await pumpStatus(tester, api);

      await tester.pump(const Duration(seconds: 5));
      expect(api.pollCount, 1);
      expect(tester.takeException(), isNull,
          reason: 'an unexpected error must not escape the timer callback');
      expect(find.textContaining('Lost connection'), findsOneWidget);

      // The backoff policy still applies: the first failure retries after 5s.
      await tester.pump(const Duration(seconds: 4));
      expect(api.pollCount, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(api.pollCount, 2);

      // Recovery clears the warning and the page keeps updating.
      api.throwUnexpected = false;
      await tester.pump(const Duration(seconds: 10));
      expect(api.pollCount, 3);
      expect(find.textContaining('Lost connection'), findsNothing);
      expect(find.text('Updating automatically...'), findsOneWidget,
          reason: 'the claim is only shown while polling is alive');
    });

    testWidgets('polling stops when alert is resolved', (tester) async {
      final api = FakeAlertApi(kStatusActive);

      await pumpStatus(tester, api);

      // First poll - gets active status
      await tester.pump(const Duration(seconds: 5));
      expect(api.pollCount, 1);

      // Mark as resolved - widget will discover this on next poll
      api.status = kStatusResolved;

      // Next poll at base 5s interval - discovers resolved and stops
      await tester.pump(const Duration(seconds: 5));
      expect(api.pollCount, 2); // 2 polls: one active, one resolved

      // Further time advance should not trigger more polls
      await tester.pump(const Duration(seconds: 5));
      expect(api.pollCount, 2); // Still 2, polling stopped after resolved
    });

    testWidgets('disposing cancels pending polling timer', (tester) async {
      final api = FakeAlertApi(kStatusActive);

      await pumpStatus(tester, api);

      // First poll
      await tester.pump(const Duration(seconds: 5));
      expect(api.pollCount, 1);

      // Navigate away (dispose the page)
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));

      // Advance time - timer should be cancelled, no more polls
      await tester.pump(const Duration(seconds: 5));
      expect(api.pollCount, 1); // Still 1, timer was cancelled
    });

    testWidgets('requests do not overlap', (tester) async {
      final api = FakeAlertApi(kStatusActive);

      await pumpStatus(tester, api);

      // Advance time rapidly - timer shouldn't fire multiple times simultaneously
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      // Only one poll should have fired (at 5s)
      await tester.pump(const Duration(seconds: 5));
      expect(api.pollCount, 1);
    });
  });
}
