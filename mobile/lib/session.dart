/// Persisted sign-in token.
library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the JWT is kept between launches; replaced by a fake in tests.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

/// Android Keystore / iOS Keychain backed storage: the token is never written
/// to plain preferences or logs.
class SecureTokenStore implements TokenStore {
  static const _key = 'access_token';
  final _storage = const FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}
