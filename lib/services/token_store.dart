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
}

/// The production store. The bearer token is the only thing standing between a
/// rescuee and their alerts, so it goes in the platform keychain (iOS
/// Keychain, Android Keystore, Windows Credential Vault) rather than the
/// plaintext shared preferences a campus phone may share.
class SecurePrefsTokenStore implements TokenStore {
  SecurePrefsTokenStore(this._store);

  final FlutterSecureStorage _store;

  static const _key = 'ligtasalert.auth_token';

  @override
  Future<String?> read() => _store.read(key: _key);

  @override
  Future<void> write(String token) => _store.write(key: _key, value: token);

  @override
  Future<void> clear() => _store.delete(key: _key);
}

/// Test double. Starts empty unless seeded.
class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this._token]);

  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}