/// Shared HTTP transport, opt-in mode gate, and local SQLite cache for all
/// hybrid online services.
///
/// Offline engine remains authoritative. Online lookups are disabled by default
/// and every cached entry keeps its explicit `source` and `cached_at`.
library;

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'package:fbi_intel/data/offline/local_database.dart';
import 'package:fbi_intel/data/online/online_cache_crypto.dart';

class OnlineHttpResponse {
  const OnlineHttpResponse({
    required this.statusCode,
    required this.body,
    this.headers = const {},
  });

  final int statusCode;
  final String body;
  final Map<String, String> headers;
}

/// Injectable HTTP transport so unit tests run offline against real response fixtures.
abstract class OnlineHttpClient {
  Future<OnlineHttpResponse> get(
    Uri url, {
    Map<String, String> headers = const {},
    Duration timeout = const Duration(seconds: 10),
  });
}

class DefaultOnlineHttpClient implements OnlineHttpClient {
  DefaultOnlineHttpClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<OnlineHttpResponse> get(
    Uri url, {
    Map<String, String> headers = const {},
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final mergedHeaders = <String, String>{
      'User-Agent': 'FBI-Intel-Hybrid/1.0',
      'Accept': 'application/json',
      ...headers,
    };
    final response = await _client.get(url, headers: mergedHeaders).timeout(timeout);
    return OnlineHttpResponse(
      statusCode: response.statusCode,
      body: response.body,
      headers: response.headers,
    );
  }
}

class OnlineCacheEntry {
  const OnlineCacheEntry({
    required this.cacheKey,
    required this.providerId,
    required this.queryValue,
    required this.payloadJson,
    required this.source,
    required this.cachedAt,
    this.expiresAt,
    this.isStale = false,
  });

  final String cacheKey;
  final String providerId;
  final String queryValue;
  final String payloadJson;
  final String source;
  final DateTime cachedAt;
  final DateTime? expiresAt;
  final bool isStale;
}

abstract class OnlineCacheStore {
  Future<OnlineCacheEntry?> read(String cacheKey);
  Future<void> write(OnlineCacheEntry entry);
  Future<int> count();
  Future<Map<String, int>> countsByProvider();
  Future<int> clearAll();
}

/// SQLite-backed cache for opt-in online lookups. Subject keys, queries and
/// result payloads are encrypted at rest with a Keystore/Keychain-backed key
/// (see [OnlineCacheCrypto]); if the key is unavailable the lookup is not
/// cached, and plaintext is never written.
class SqliteOnlineCacheStore implements OnlineCacheStore {
  const SqliteOnlineCacheStore();

  @override
  Future<OnlineCacheEntry?> read(String cacheKey) async {
    final db = LocalDatabase.db;
    if (db == null) return null;
    try {
      final crypto = OnlineCacheCrypto.instance;
      final token = await crypto.lookupToken(cacheKey);
      final rows = await db.query(
        'online_enrichment_cache',
        where: 'cache_key = ?',
        whereArgs: [token],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final row = rows.first;
      final queryValue = await crypto.decrypt(
        row['query_value']?.toString() ?? '',
      );
      final payloadJson = await crypto.decrypt(
        row['payload_json']?.toString() ?? '',
      );
      if (queryValue == null || payloadJson == null) return null;
      final cachedAt =
          DateTime.tryParse(row['cached_at']?.toString() ?? '') ??
          DateTime.now();
      final expiresAt = DateTime.tryParse(row['expires_at']?.toString() ?? '');
      final stale = expiresAt != null && DateTime.now().isAfter(expiresAt);
      return OnlineCacheEntry(
        cacheKey: cacheKey,
        providerId: row['provider_id']?.toString() ?? '',
        queryValue: queryValue,
        payloadJson: payloadJson,
        source: stale ? 'stale_cache' : 'online_cache',
        cachedAt: cachedAt,
        expiresAt: expiresAt,
        isStale: stale,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(OnlineCacheEntry entry) async {
    final db = LocalDatabase.db;
    if (db == null) return;
    try {
      final crypto = OnlineCacheCrypto.instance;
      final token = await crypto.lookupToken(entry.cacheKey);
      final encryptedQuery = await crypto.encrypt(entry.queryValue);
      final encryptedPayload = await crypto.encrypt(entry.payloadJson);
      await db.insert(
        'online_enrichment_cache',
        {
          'cache_key': token,
          'provider_id': entry.providerId,
          'query_value': encryptedQuery,
          'payload_json': encryptedPayload,
          'source': entry.source,
          'cached_at': entry.cachedAt.toIso8601String(),
          'expires_at': entry.expiresAt?.toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {
      // Secure storage unavailable: skip caching rather than write plaintext.
    }
  }

  @override
  Future<int> count() async {
    final db = LocalDatabase.db;
    if (db == null) return 0;
    final rows = await db.query('online_enrichment_cache', columns: ['COUNT(*) AS n']);
    return (rows.first['n'] as int?) ?? 0;
  }

  @override
  Future<Map<String, int>> countsByProvider() async {
    final db = LocalDatabase.db;
    if (db == null) return const {};
    final rows = await db.rawQuery(
      'SELECT provider_id, COUNT(*) AS n FROM online_enrichment_cache GROUP BY provider_id',
    );
    final result = <String, int>{};
    for (final row in rows) {
      final key = row['provider_id']?.toString() ?? '';
      if (key.isEmpty) continue;
      result[key] = (row['n'] as int?) ?? 0;
    }
    return result;
  }

  @override
  Future<int> clearAll() async {
    final db = LocalDatabase.db;
    if (db == null) return 0;
    return db.delete('online_enrichment_cache');
  }
}

class InMemoryOnlineCacheStore implements OnlineCacheStore {
  final Map<String, OnlineCacheEntry> _entries = {};

  @override
  Future<OnlineCacheEntry?> read(String cacheKey) async {
    final entry = _entries[cacheKey];
    if (entry == null) return null;
    final stale = entry.expiresAt != null && DateTime.now().isAfter(entry.expiresAt!);
    return OnlineCacheEntry(
      cacheKey: entry.cacheKey,
      providerId: entry.providerId,
      queryValue: entry.queryValue,
      payloadJson: entry.payloadJson,
      source: stale ? 'stale_cache' : 'online_cache',
      cachedAt: entry.cachedAt,
      expiresAt: entry.expiresAt,
      isStale: stale,
    );
  }

  @override
  Future<void> write(OnlineCacheEntry entry) async {
    _entries[entry.cacheKey] = entry;
  }

  @override
  Future<int> count() async => _entries.length;

  @override
  Future<Map<String, int>> countsByProvider() async {
    final counts = <String, int>{};
    for (final entry in _entries.values) {
      counts[entry.providerId] = (counts[entry.providerId] ?? 0) + 1;
    }
    return counts;
  }

  @override
  Future<int> clearAll() async {
    final removed = _entries.length;
    _entries.clear();
    return removed;
  }
}

class OnlineModeService {
  OnlineModeService({
    SharedPreferences? preferences,
    OnlineCacheStore? cacheStore,
  })  : _preferences = preferences,
        cacheStore = cacheStore ?? const SqliteOnlineCacheStore();

  static final OnlineModeService instance = OnlineModeService();

  /// Shares the existing preference key with PincodeService so one Settings
  /// toggle governs all opt-in online enrichment.
  static const enabledPrefKey = 'online_enrichment_enabled';

  final OnlineCacheStore cacheStore;
  SharedPreferences? _preferences;

  Future<SharedPreferences> get _prefs async =>
      _preferences ??= await SharedPreferences.getInstance();

  Future<bool> isEnabled() async => (await _prefs).getBool(enabledPrefKey) ?? false;

  Future<void> setEnabled(bool value) async =>
      (await _prefs).setBool(enabledPrefKey, value);
}
