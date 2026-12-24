/// Opt-in online enrichment client.
///
/// The offline Rust engine stays authoritative for records, search and graph.
/// This service only answers "what district/state/coordinates does this
/// pincode have?" using the public India Post API, caches the answer locally,
/// and always labels the result with its source. It never fabricates data and
/// never overwrites a shard record without an explicit user action.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'package:fbi_intel/data/offline/indian_validators.dart';
import 'package:fbi_intel/data/offline/local_database.dart';
import 'package:fbi_intel/models/pincode.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/core/result.dart';

/// Injectable so tests can parse real response shapes without a network.
abstract class PincodeHttpClient {
  Future<String> getText(Uri url);
}

class _HttpPincodeClient implements PincodeHttpClient {
  _HttpPincodeClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<String> getText(Uri url) async {
    final response = await _client.get(url).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw StateError('HTTP ${response.statusCode} from pincode service');
    }
    return response.body;
  }
}

class PincodeService {
  PincodeService({PincodeHttpClient? client, SharedPreferences? preferences})
      : _client = client ?? _HttpPincodeClient(),
        _preferences = preferences;

  static final PincodeService instance = PincodeService();

  static const endpoint = 'https://api.postalpincode.in/pincode/';
  static const enabledPrefKey = 'online_enrichment_enabled';
  static const cacheTtl = Duration(days: 7);

  final PincodeHttpClient _client;
  SharedPreferences? _preferences;

  Future<SharedPreferences> get _prefs async =>
      _preferences ??= await SharedPreferences.getInstance();

  /// Online mode is OFF by default. The user must enable it in Settings.
  Future<bool> isEnabled() async => (await _prefs).getBool(enabledPrefKey) ?? false;

  Future<void> setEnabled(bool value) async =>
      (await _prefs).setBool(enabledPrefKey, value);

  Future<int> cachedCount() async {
    final db = LocalDatabase.db;
    if (db == null) return 0;
    final rows = await db.query('pincode_cache', columns: ['COUNT(*) AS n']);
    return (rows.first['n'] as int?) ?? 0;
  }

  Future<int> clearCache() async {
    final db = LocalDatabase.db;
    if (db == null) return 0;
    return db.delete('pincode_cache');
  }

  Future<PincodeLookup?> _readCache(String pincode) async {
    final db = LocalDatabase.db;
    if (db == null) return null;
    final rows = await db.query(
      'pincode_cache',
      where: 'pincode = ?',
      whereArgs: [pincode],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final lookup = PincodeLookup.fromCacheRow(rows.first);
    final at = lookup.cachedAt;
    if (at != null && DateTime.now().difference(at) > cacheTtl) {
      // Still usable, but clearly labelled so nobody mistakes it for live data.
      return lookup.withSource('stale_cache', cached: at);
    }
    return lookup.withSource('pincode_cache', cached: at);
  }

  Future<void> _writeCache(PincodeLookup lookup) async {
    final db = LocalDatabase.db;
    if (db == null) return;
    await db.insert(
      'pincode_cache',
      lookup.toCacheRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<RepoResult<PincodeLookup>> lookup(
    String pincode, {
    bool forceRefresh = false,
  }) async {
    final value = pincode.trim();
    if (value.isEmpty) return const RepoFailure('Enter a pincode first.');
    final invalid = IndianValidators.validate('pincode', value);
    if (invalid != null) return RepoFailure(invalid);
    if (!await isEnabled()) {
      return const RepoFailure(
        'Online enrichment is disabled — enable it in Settings.',
      );
    }

    if (!forceRefresh) {
      final cached = await _readCache(value);
      if (cached != null) return RepoSuccess(cached);
    }

    try {
      final body = await _client.getText(Uri.parse('$endpoint$value'));
      final parsed = parseResponse(body, pincode: value);
      if (!parsed.found) {
        return RepoFailure(
          parsed.message.isEmpty ? 'No post office found for $value' : parsed.message,
        );
      }
      await _writeCache(parsed.withSource('postal_api'));
      return RepoSuccess(parsed.withSource('postal_api'));
    } on TimeoutException {
      return const RepoFailure(
        'Online lookup timed out — cached pincode data can still be used.',
      );
    } catch (error) {
      return RepoFailure('Online lookup unavailable (offline): $error');
    }
  }

  /// Pure parser. Kept static and side-effect free so it is unit-testable.
  static PincodeLookup parseResponse(String body, {required String pincode}) {
    final decoded = jsonDecode(body);
    if (decoded is! List || decoded.isEmpty) {
      throw const FormatException('Unexpected pincode API response');
    }
    final entry = decoded.first;
    if (entry is! Map<String, dynamic>) {
      throw const FormatException('Unexpected pincode API entry');
    }
    final status = entry['Status']?.toString() ?? '';
    final message = entry['Message']?.toString() ?? '';
    final offices = entry['PostOffice'] as List<dynamic>? ?? const [];
    final list = offices.whereType<Map<String, dynamic>>().map((row) {
      return PostOffice(
        name: row['Name']?.toString() ?? '',
        description: row['Description']?.toString() ?? '',
        branchType: row['BranchType']?.toString() ?? '',
        deliveryStatus: row['DeliveryStatus']?.toString() ?? '',
        district: row['District']?.toString() ?? '',
        state: row['State']?.toString() ?? '',
        country: row['Country']?.toString() ?? 'India',
        pincode: row['Pincode']?.toString() ?? pincode,
        latitude: double.tryParse(row['Latitude']?.toString() ?? ''),
        longitude: double.tryParse(row['Longitude']?.toString() ?? ''),
      );
    }).toList(growable: false);

    return PincodeLookup(
      pincode: pincode,
      message: message,
      status: status,
      postOffices: status.toLowerCase() == 'success' ? list : const [],
    );
  }
}
