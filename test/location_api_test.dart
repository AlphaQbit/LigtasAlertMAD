import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ligtasalert/models/confirmed_location.dart';
import 'package:ligtasalert/services/alert_api.dart';

void main() {
  for (final source in [null, LocationSource.gps, LocationSource.manualPin]) {
    test('optional atomic location serializes $source', () async {
      Map<String, dynamic>? sent;
      final response = Completer<http.Response>();
      final api = AlertApi(
        token: 'test-token',
        client: MockClient((request) {
          expect(request.headers['Authorization'], 'Bearer test-token');
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          return response.future;
        }),
      );
      addTearDown(api.close);
      var confirmed = source == null
          ? null
          : ConfirmedLocation(
              latitude: 15.25,
              longitude: 120.57,
              source: source,
              accuracyMeters: 5,
            );
      final send = api.sendAlert(
        facility: 'MCC MAIN',
        type: 'Medical',
        location: 'Room 214',
        details: 'Help',
        confirmedLocation: confirmed,
      );
      confirmed = null;
      await Future<void>.delayed(Duration.zero);
      expect(sent, {
        'facility': 'MCC MAIN',
        'type': 'Medical',
        'location': 'Room 214',
        'details': 'Help',
        if (source != null) ...{
          'latitude': 15.25,
          'longitude': 120.57,
          'location_source': source == LocationSource.gps
              ? 'gps'
              : 'manual_pin',
          'location_accuracy': source == LocationSource.gps ? 5.0 : null,
        },
      });
      response.complete(http.Response('{"data":{"id":1}}', 201));
      expect((await send).id, 1);
    });
  }
}
