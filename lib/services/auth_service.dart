import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../constants.dart';
import 'token_store.dart';

/// The signed-in rescuee, as the backend returns them.
class AuthUser {
  const AuthUser({required this.id, required this.name, required this.email});

  final int id;
  final String name;
  final String email;

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: json['id'] as int,
        name: json['name'] as String? ?? '',
        email: json['email'] as String? ?? '',
      );
}

class AuthResult {
  const AuthResult({required this.user, required this.token});

  final AuthUser user;
  final String token;
}

class AuthException implements Exception {
  AuthException(this.message, {this.statusCode, this.isTemporary = false});

  final String message;
  final int? statusCode;
  final bool isTemporary;

  @override
  String toString() => message;
}

/// Thrown while waiting for the Microsoft browser round-trip. Not an error the
/// rescuee should ever see - the caller just keeps polling.
class AuthPendingException extends AuthException {
  AuthPendingException() : super('pending');
}

/// Talks to the Laravel auth endpoints and keeps the bearer token on disk.
///
/// ponytail: the token always persists, no "remember me" checkbox. A rescuee
/// being logged out mid-emergency because the app restarted is worse than the
/// small risk of a stale token on a shared device, and restoreSession() checks
/// the token against the backend before trusting it anyway.
class AuthService {
  /// A response we could not read. Deliberately vague: it never repeats the
  /// body, the token, or any personal detail back to the rescuee.
  static const _malformedResponse =
      'The rescue service sent a response we could not read. Please try again.';

  /// The service did not answer in time.
  static const _timeoutResponse =
      'The rescue service did not respond in time. Please try again.';

  /// The session could not be saved on this device.
  static const _storageWriteFailed =
      'We could not save your session on this device. Please try again.';

  /// The session could not be removed from this device, but the sign-out
  /// intent is recorded, so the session will not be restored.
  static const _storageClearFailed =
      'Signed out, but this device could not remove the saved session. '
      'It will not be restored.';

  /// The removal and the sign-out intent both failed, so a later launch may
  /// still adopt the credential.
  static const _storageClearUnblocked =
      'Signed out, but this device could not remove the saved session or '
      'block it. Restarting the app may sign you back in.';

  AuthService({
    String? baseUrl,
    http.Client? client,
    TokenStore? store,
    Duration pollInterval = const Duration(seconds: 2),
    int maxPolls = 150,
  })  : baseUrl = baseUrl ?? kApiBase,
        _client = client ?? http.Client(),
        _store = store ?? SecurePrefsTokenStore(const FlutterSecureStorage()),
        _pollInterval = pollInterval,
        _maxPolls = maxPolls;

  final String baseUrl;
  final http.Client _client;
  final TokenStore _store;
  final Duration _pollInterval;
  final int _maxPolls;

  String? _token;
  String? restorationMessage;

  String? get token => _token;
  bool get isSignedIn => _token != null;

  /// Take a token from the backend and remember it across restarts.
  ///
  /// The write is awaited so a sign-in is never reported as successful before
  /// the token is actually on the device. If it cannot be stored, the session
  /// is not adopted either, so the app never shows a signed-in state it
  /// cannot restore.
  Future<void> _adopt(String token) async {
    try {
      await _store.write(token);
    } catch (e) {
      _token = null;
      log('Token could not be stored: $e');
      throw AuthException(_storageWriteFailed);
    }
    _token = token;
    // A fresh session replaces any earlier sign-out that could not finish.
    await _clearSignOutIntent();
  }

  /// Record that the rescuee asked to sign out, before anything is removed.
  /// Returns whether the intent could be stored.
  Future<bool> _markSignOutIntent() async {
    try {
      await _store.writeSignOutPending(true);
      return true;
    } catch (e) {
      log('Sign-out intent could not be stored: $e');
      return false;
    }
  }

  /// Drop a stale sign-out intent. Only called once the stored token is
  /// verifiably gone, so a failure here is logged, not fatal.
  Future<void> _clearSignOutIntent() async {
    try {
      await _store.writeSignOutPending(false);
    } catch (e) {
      log('Sign-out intent could not be cleared: $e');
    }
  }

  /// Retry the cleanup a previous sign-out could not finish. The stored token
  /// is never read or sent while the intent stands.
  Future<void> _finishPendingSignOut() async {
    _token = null;
    try {
      await _store.clear();
      await _store.writeSignOutPending(false);
      log('Pending sign-out cleanup completed.');
    } catch (e) {
      log('Pending sign-out cleanup failed: $e');
    }
  }

  /// Drop a stored token without letting a storage failure escape: the
  /// rescuee must still end up signed out.
  Future<void> _clearTokenQuietly() async {
    _token = null;
    try {
      await _store.clear();
    } catch (e) {
      log('Token could not be removed: $e');
    }
  }

  /// Read the user out of a response body, rejecting anything that does not
  /// match the [AuthUser] contract.
  AuthUser _authUser(Object? raw) {
    if (raw is! Map) {
      throw AuthException(_malformedResponse);
    }
    final user = Map<String, dynamic>.from(raw);
    if (user['id'] is! int) {
      throw AuthException(_malformedResponse);
    }
    final name = user['name'];
    final email = user['email'];
    if ((name != null && name is! String) || (email != null && email is! String)) {
      throw AuthException(_malformedResponse);
    }
    return AuthUser.fromJson(user);
  }

  /// Validate a complete authentication response before anything is stored.
  ///
  /// Parsing happens first so a malformed response can never leave the
  /// service half signed in.
  AuthResult _authResult(Map<String, dynamic> body) {
    final token = body['token'];
    if (token is! String || token.isEmpty) {
      throw AuthException(_malformedResponse);
    }
    final user = _authUser(body['user']);
    return AuthResult(user: user, token: token);
  }

  /// Rehydrate a previous session on startup.
  ///
  /// Verifies the stored token against /api/auth/me rather than trusting it, so
  /// a revoked or expired token drops the rescuee back to the login screen
  /// instead of failing on their first alert. Returns the signed-in user, or
  /// null when there is nothing usable to restore.
  Future<AuthUser?> restoreSession() async {
    _token = null;
    restorationMessage = null;
    final bool signOutPending;
    try {
      signOutPending = await _store.readSignOutPending();
    } catch (e) {
      // Without knowing whether a sign-out is pending, a restore could adopt a
      // credential the rescuee tried to discard. Stay signed out.
      log('Sign-out state could not be read: $e');
      _token = null;

      return null;
    }

    if (signOutPending) {
      // The last sign-out could not remove the token. Finish that cleanup and
      // never look at the token itself.
      await _finishPendingSignOut();

      return null;
    }

    try {
      final saved = await _store.read();
      if (saved == null) return null;

      final body = await _get('/api/auth/me', token: saved);
      final user = _authUser(body['user']);
      _token = saved;

      return user;
    } on AuthException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _clearTokenQuietly();
      } else {
        // Only a confirmed rejection proves the saved credential is invalid.
        restorationMessage = error.isTemporary || (error.statusCode ?? 0) >= 500
            ? 'The rescue service is temporarily unavailable. Your saved session '
                'has been kept. Reopen the app to retry, or sign in.'
            : 'We could not verify your saved session. It has been kept. '
                'Reopen the app to retry, or sign in.';
      }
      return null;
    } catch (_) {
      log('Session restoration failed unexpectedly; saved session retained.');
      restorationMessage = 'We could not verify your saved session. It has been '
          'kept. Reopen the app to retry, or sign in.';
      return null;
    }
  }

  static const _timeout = Duration(seconds: 10);

  static const _headers = {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
  };

  Future<AuthResult> login(String email, String password) async {
    final body = await _post('/api/auth/login', {
      'email': email,
      'password': password,
    });

    final result = _authResult(body);
    await _adopt(result.token);

    return result;
  }

  Future<AuthResult> register(String name, String email, String password) async {
    final body = await _post('/api/auth/register', {
      'name': name,
      'email': email,
      'password': password,
      'password_confirmation': password,
    });

    final result = _authResult(body);
    await _adopt(result.token);

    return result;
  }

  /// Step one of Microsoft sign-in: the URL to open in a browser.
  Future<({String url, String state})> microsoftStart() async {
    final body = await _get('/api/auth/microsoft/start');

    final url = body['url'];
    final state = body['state'];
    if (url is! String || url.isEmpty || state is! String || state.isEmpty) {
      throw AuthException(_malformedResponse);
    }

    return (url: url, state: state);
  }

  /// Step two: poll until the browser callback has delivered a token.
  /// Throws a readable message if the user cancels or it times out.
  Future<AuthResult> microsoftFinish(String state) async {
    // 150 polls x 2s = 5 minutes. The backend caches the state for 10, so
    // polling has to outlast "user picked an account and came back" without
    // giving up while they were still legitimately signing in.
    for (var attempt = 0; attempt < _maxPolls; attempt++) {
      try {
        final body = await _get('/api/auth/microsoft/finish?state=$state');

        final result = _authResult(body);
        await _adopt(result.token);

        return result;
      } on AuthPendingException {
        await Future<void>.delayed(_pollInterval);
      }
    }

    throw AuthException('Microsoft sign-in timed out. Please try again.');
  }

  Future<void> logout() async {
    final token = _token;
    _token = null;

    // The intent is recorded first: if the removal fails, the next launch
    // must still know the rescuee asked to sign out.
    final intentSaved = await _markSignOutIntent();

    // The local removal is attempted next, but a storage failure must not
    // skip the server-side revocation: the bearer token still has to be
    // revoked. The failure is reported afterwards so the caller never
    // believes the credential was removed when it was not.
    Object? removalFailed;
    try {
      await _store.clear();
    } catch (e) {
      removalFailed = e;
      log('Token could not be removed: $e');
    }

    if (token != null) {
      try {
        final response = await _client
            .post(
              Uri.parse('$baseUrl/api/auth/logout'),
              headers: {..._headers, 'Authorization': 'Bearer $token'},
            )
            .timeout(_timeout);

        if (response.statusCode >= 400) {
          log('Server logout failed with status ${response.statusCode}');
        }
      } on TimeoutException {
        log('Server logout timed out');
      } on http.ClientException catch (e) {
        // Signing out locally is what matters; the token expires anyway.
        log('Server logout failed: $e');
      }
    }

    if (removalFailed == null) {
      // The token is gone, so the marker must not outlive it.
      await _clearSignOutIntent();
      return;
    }

    throw AuthException(
        intentSaved ? _storageClearFailed : _storageClearUnblocked);
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    try {
      final response = await _client
          .post(Uri.parse('$baseUrl$path'), headers: _headers, body: jsonEncode(body))
          .timeout(_timeout);

      return _unwrap(response);
    } on TimeoutException {
      throw AuthException(_timeoutResponse, isTemporary: true);
    } on http.ClientException {
      throw AuthException('Cannot reach the rescue service. Check your connection.',
          isTemporary: true);
    }
  }

  Future<Map<String, dynamic>> _get(String path, {String? token}) async {
    try {
      final response = await _client
          .get(
            Uri.parse('$baseUrl$path'),
            headers: token == null
                ? _headers
                : {..._headers, 'Authorization': 'Bearer $token'},
          )
          .timeout(_timeout);

      return _unwrap(response);
    } on TimeoutException {
      throw AuthException(_timeoutResponse, isTemporary: true);
    } on http.ClientException {
      throw AuthException('Cannot reach the rescue service. Check your connection.',
          isTemporary: true);
    }
  }

  Map<String, dynamic> _unwrap(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final Object? decoded;
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        throw AuthException(_malformedResponse);
      }
      if (decoded is! Map<String, dynamic>) {
        throw AuthException(_malformedResponse);
      }
      return decoded;
    }

    throw AuthException(_messageFor(response.statusCode, response.body),
        statusCode: response.statusCode);
  }

  String _messageFor(int statusCode, String body) {
    // The app polls /finish until the callback lands; 404 is the "wait" signal.
    if (statusCode == 404 && body.contains('pending')) {
      throw AuthPendingException();
    }

    if (statusCode == 422) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic> && decoded['errors'] is Map) {
          final first = (decoded['errors'] as Map).values.first;
          if (first is List && first.isNotEmpty) return first.first.toString();
        }
      } on FormatException {
        // Fall through.
      }
    }

    return switch (statusCode) {
      401 => 'These credentials do not match our records.',
      403 => 'You do not have permission to access this resource.',
      404 => 'The requested resource was not found.',
      429 => 'Too many requests. Please try again later.',
      >= 500 => 'The rescue service is having trouble. Try again shortly.',
      _ => 'Sign-in failed (error $statusCode).',
    };
  }

  void close() => _client.close();
}
