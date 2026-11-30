import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Minimal key/value secret storage abstraction (tests use [MemorySecretStore]).
abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureSecretStore implements SecretStore {
  final FlutterSecureStorage _storage;
  SecureSecretStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);
  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class MemorySecretStore implements SecretStore {
  final Map<String, String> values = {};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// 4-digit app PIN, kept in the Android Keystore-backed secure storage.
class PinStore {
  static const _key = 'app_pin';
  final SecretStore store;
  PinStore(this.store);

  static bool isValidPin(String pin) => RegExp(r'^\d{4}$').hasMatch(pin);

  Future<bool> hasPin() async => (await store.read(_key)) != null;

  Future<void> setPin(String pin) {
    if (!isValidPin(pin)) throw ArgumentError('PIN must be exactly 4 digits');
    return store.write(_key, pin);
  }

  Future<bool> verify(String pin) async => (await store.read(_key)) == pin;

  Future<void> clear() => store.delete(_key);
}
