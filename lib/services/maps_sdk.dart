import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

Future<void> prepareMaps(VoidCallback onAuthFailure) async {
  if (defaultTargetPlatform != TargetPlatform.android) {
    throw UnsupportedError(
      'Google Maps is unavailable on this platform. Use Chrome or configured Android.',
    );
  }
  final configured = await const MethodChannel('ligtasalert/maps')
      .invokeMethod<bool>('isConfigured');
  if (configured != true) {
    throw StateError('Google Maps is not configured for this Android build.');
  }
}
