/// Secure storage for third-party API credentials.
///
/// Keys live in Android Keystore-backed encrypted preferences / iOS Keychain —
/// never in SQLite shards, never in logs, never sent to the Rust engine.
library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'provider_catalog.dart';

class ApiKeyStore {
  ApiKeyStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  static final ApiKeyStore instance = ApiKeyStore();

  static const _prefix = 'fbi.api_key.';

  final FlutterSecureStorage _storage;

  String storageKey(ApiProvider provider) => '$_prefix${provider.id}';

  Future<String?> read(ApiProvider provider) =>
      _storage.read(key: storageKey(provider));

  Future<bool> has(ApiProvider provider) async {
    final value = await read(provider);
    return value != null && value.trim().isNotEmpty;
  }

  Future<void> write(ApiProvider provider, String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      await _storage.delete(key: storageKey(provider));
      return;
    }
    await _storage.write(key: storageKey(provider), value: trimmed);
  }

  Future<void> delete(ApiProvider provider) =>
      _storage.delete(key: storageKey(provider));

  /// Short masked preview for the settings list, e.g. "sk••••7f3a".
  static String mask(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.length <= 4) return '••••';
    final head = trimmed.substring(0, trimmed.length >= 8 ? 2 : 1);
    final tail = trimmed.substring(trimmed.length - 4);
    return '$head••••$tail';
  }
}
