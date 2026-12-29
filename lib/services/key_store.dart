import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stockage de la clé de chiffrement de la base locale.
abstract class KeyStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

/// Coffre sécurisé du téléphone (Keystore Android, Keychain iOS).
class SecureKeyStore implements KeyStore {
  const SecureKeyStore({
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) : _storage = storage;

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
}
