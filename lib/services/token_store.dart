import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the bearer token lives between app launches.
///
/// ponytail: an interface with one implementation. Tests use [MemoryTokenStore]
/// so they never touch a platform channel, and swapping in
/// flutter_secure_storage later means writing a new class, not changing
/// AuthService.
abstract class TokenStore {
  Future<String?> read();

  Future<void> write(String token);

  Future<void> clear();

  /// True when a sign-out was requested but the stored token could not be
  /// removed. Checked before a session is restored, so a credential the
  /// rescuee tried to discard can never be adopted again.
  Future<bool> readSignOutPending();

  /// Records or clears that intent. Only a flag is stored here, never the
  /// token itself.
  Future<void> writeSignOutPending(bool pending);
}

/// The production store. The bearer token is the only thing standing between a
/// rescuee and their alerts, so it goes in the platform keychain (iOS
/// Keychain, Android Keystore, Windows Credential Vault) rather than the
/// plaintext shared preferences a campus phone may share.
class SecurePrefsTokenStore implements TokenStore {
  SecurePrefsTokenStore(this._store);

  final FlutterSecureStorage _store;

  static const _key = 'ligtasalert.auth_token';
  static const _signOutKey = 'ligtasalert.sign_out_pending';

  @override
  Future<String?> read() => _store.read(key: _key);

  @override
  Future<void> write(String token) => _store.write(key: _key, value: token);

  @override
  Future<void> clear() => _store.delete(key: _key);

  @override
  Future<bool> readSignOutPending() async =>
      await _store.read(key: _signOutKey) != null;

  @override
  Future<void> writeSignOutPending(bool pending) => pending
      ? _store.write(key: _signOutKey, value: '1')
      : _store.delete(key: _signOutKey);
}

/// Test double. Starts empty unless seeded.
class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this._token]);

  String? _token;

  /// The pending-sign-out flag, exposed so tests can seed and inspect it.
  bool signOutPending = false;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;

  @override
  Future<bool> readSignOutPending() async => signOutPending;

  @override
  Future<void> writeSignOutPending(bool pending) async =>
      signOutPending = pending;
}