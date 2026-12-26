import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// A tiny key-value store for the player's name and scores. The app uses the secure storage plugin that is already part of
/// the build (so no new native code is needed); tests swap in [MemoryKv].
abstract class KvStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class MemoryKv implements KvStore {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
}

class SecureKv implements KvStore {
  SecureKv([FlutterSecureStorage? s]) : _s = s ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;

  // Unreadable or unwritable storage must never crash a game: it just means nothing is remembered.
  @override
  Future<String?> read(String key) async {
    try {
      return await _s.read(key: key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await _s.write(key: key, value: value);
    } catch (_) {}
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _s.delete(key: key);
    } catch (_) {}
  }
}

/// Where the app keeps its data. `main()` leaves the secure store; tests replace it with [MemoryKv].
KvStore kv = SecureKv();
