/// Hybrid geocoding service:
/// - Uses Google Maps Geocoding API (`google_geocoding`) when `google_maps`
///   API key is stored in `ApiKeyStore`.
/// - Falls back to free OpenStreetMap Nominatim (`osm_nominatim`) with zero key.
library;

import 'dart:async';
import 'dart:convert';

import 'package:fbi_intel/data/online/api_key_store.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/data/online/provider_catalog.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/core/result.dart';

class GeocodingService {
  GeocodingService({
    OnlineHttpClient? client,
    OnlineModeService? mode,
    ApiKeyStore? keyStore,
  })  : _client = client ?? DefaultOnlineHttpClient(),
        _mode = mode ?? OnlineModeService.instance,
        _keyStore = keyStore ?? ApiKeyStore.instance;

  static final GeocodingService instance = GeocodingService();

  static const Duration cacheTtl = Duration(days: 14);

  final OnlineHttpClient _client;
  final OnlineModeService _mode;
  final ApiKeyStore _keyStore;

  static String _cacheKey(String query, String backend) =>
      'geo:$backend:${query.toLowerCase()}';

  Future<RepoResult<GeoPointResult>> geocode(
    String rawQuery, {
    bool forceRefresh = false,
  }) async {
    final query = rawQuery.trim();
    if (query.isEmpty) {
      return const RepoFailure('Enter an address, city or pincode to geocode.');
    }
    if (!await _mode.isEnabled()) {
      return const RepoFailure(
        'Online enrichment is disabled — enable it in Settings.',
      );
    }

    final googleProvider = providerById('google_maps');
    final googleKey =
        googleProvider == null ? null : await _keyStore.read(googleProvider);
    final hasGoogleKey = googleKey != null && googleKey.trim().isNotEmpty;
    final backend = hasGoogleKey ? 'google_geocoding' : 'osm_nominatim';
    final key = _cacheKey(query, backend);

    if (!forceRefresh) {
      final cached = await _mode.cacheStore.read(key);
      if (cached != null) {
        try {
          final decoded = jsonDecode(cached.payloadJson);
          if (decoded is Map<String, dynamic>) {
            return RepoSuccess(
              GeoPointResult.fromJson(
                decoded,
                sourceOverride: cached.source,
                cachedAt: cached.cachedAt,
              ),
            );
          }
        } catch (_) {
          // Ignore malformed cache and fetch live.
        }
      }
    }

    try {
      final GeoPointResult parsed;
      if (hasGoogleKey) {
        final uri = Uri.https('maps.googleapis.com', '/maps/api/geocode/json', {
          'address': query,
          'region': 'in',
          'key': googleKey.trim(),
        });
        final response = await _client.get(uri);
        if (response.statusCode != 200) {
          return RepoFailure('Google Geocoding failed (HTTP ${response.statusCode}).');
        }
        parsed = parseGoogleResponse(response.body, query: query);
      } else {
        final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
          'q': query,
          'format': 'jsonv2',
          'limit': '1',
          'addressdetails': '1',
          'countrycodes': 'in',
        });
        final response = await _client.get(
          uri,
          headers: const {'User-Agent': 'FBI-Intel-Hybrid/1.0 (offline-first-lookup)'},
        );
        if (response.statusCode != 200) {
          return RepoFailure('OSM Nominatim lookup failed (HTTP ${response.statusCode}).');
        }
        parsed = parseNominatimResponse(response.body, query: query);
      }

      final now = DateTime.now();
      final result = parsed.withSource(backend, cached: now);
      await _mode.cacheStore.write(
        OnlineCacheEntry(
          cacheKey: key,
          providerId: backend,
          queryValue: query,
          payloadJson: jsonEncode(result.toJson()),
          source: backend,
          cachedAt: now,
          expiresAt: now.add(cacheTtl),
        ),
      );
      return RepoSuccess(result);
    } on FormatException catch (error) {
      return RepoFailure(error.message);
    } on TimeoutException {
      return const RepoFailure('Geocoding timed out.');
    } catch (error) {
      return RepoFailure('Geocoding unavailable: $error');
    }
  }

  static GeoPointResult parseNominatimResponse(
    String body, {
    required String query,
  }) {
    final decoded = jsonDecode(body);
    if (decoded is! List) {
      throw const FormatException('Unexpected Nominatim response');
    }
    if (decoded.isEmpty) {
      throw FormatException('No map coordinates found for "$query"');
    }
    final first = decoded.first;
    if (first is! Map<String, dynamic>) {
      throw const FormatException('Unexpected Nominatim entry');
    }
    final lat = double.tryParse(first['lat']?.toString() ?? '');
    final lon = double.tryParse(first['lon']?.toString() ?? '');
    if (lat == null || lon == null) {
      throw const FormatException('Nominatim entry missing lat/lon');
    }
    final address = first['address'];
    var state = '';
    var district = '';
    var country = 'India';
    if (address is Map<String, dynamic>) {
      state = address['state']?.toString() ?? '';
      district = address['state_district']?.toString() ??
          address['county']?.toString() ??
          address['city']?.toString() ??
          '';
      country = address['country']?.toString() ?? 'India';
    }
    return GeoPointResult(
      query: query,
      displayName: first['display_name']?.toString() ?? query,
      latitude: lat,
      longitude: lon,
      country: country,
      state: state,
      district: district,
      source: 'osm_nominatim',
    );
  }

  static GeoPointResult parseGoogleResponse(
    String body, {
    required String query,
  }) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected Google Geocoding response');
    }
    final status = decoded['status']?.toString() ?? '';
    if (status == 'ZERO_RESULTS') {
      throw FormatException('No Google Geocoding results for "$query"');
    }
    if (status != 'OK') {
      final errMsg = decoded['error_message']?.toString() ?? status;
      throw FormatException('Google Geocoding error: $errMsg');
    }
    final results = decoded['results'] as List<dynamic>? ?? const [];
    if (results.isEmpty || results.first is! Map<String, dynamic>) {
      throw const FormatException('Google Geocoding returned empty results');
    }
    final first = results.first as Map<String, dynamic>;
    final geometry = first['geometry'] as Map<String, dynamic>? ?? const {};
    final location = geometry['location'] as Map<String, dynamic>? ?? const {};
    final lat = (location['lat'] as num?)?.toDouble();
    final lng = (location['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) {
      throw const FormatException('Google Geocoding missing location coordinates');
    }

    var state = '';
    var district = '';
    var country = 'India';
    final components = first['address_components'] as List<dynamic>? ?? const [];
    for (final item in components) {
      if (item is! Map<String, dynamic>) continue;
      final types = (item['types'] as List<dynamic>? ?? const [])
          .map((t) => t.toString())
          .toSet();
      final name = item['long_name']?.toString() ?? '';
      if (types.contains('administrative_area_level_1')) state = name;
      if (types.contains('administrative_area_level_2') ||
          types.contains('locality')) {
        if (district.isEmpty) district = name;
      }
      if (types.contains('country')) country = name;
    }

    return GeoPointResult(
      query: query,
      displayName: first['formatted_address']?.toString() ?? query,
      latitude: lat,
      longitude: lng,
      country: country,
      state: state,
      district: district,
      source: 'google_geocoding',
    );
  }
}
