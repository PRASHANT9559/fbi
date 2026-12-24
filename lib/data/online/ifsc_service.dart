/// Opt-in online IFSC bank branch lookup via the public Razorpay IFSC API.
///
/// Endpoint: https://ifsc.razorpay.com/{IFSC} (free, no API key required).
/// Results are cached locally in `online_enrichment_cache` and labelled
/// with `source = razorpay_ifsc | online_cache | stale_cache`.
library;

import 'dart:async';
import 'dart:convert';

import 'package:fbi_intel/data/offline/indian_validators.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/core/result.dart';

class IfscService {
  IfscService({
    OnlineHttpClient? client,
    OnlineModeService? mode,
  })  : _client = client ?? DefaultOnlineHttpClient(),
        _mode = mode ?? OnlineModeService.instance;

  static final IfscService instance = IfscService();

  static const String endpoint = 'https://ifsc.razorpay.com/';
  static const Duration cacheTtl = Duration(days: 30);

  final OnlineHttpClient _client;
  final OnlineModeService _mode;

  static String _cacheKey(String ifsc) => 'ifsc:$ifsc';

  Future<RepoResult<IfscInfo>> lookup(
    String rawIfsc, {
    bool forceRefresh = false,
  }) async {
    final normalized = IndianValidators.normalize('ifsc_code', rawIfsc);
    if (normalized.isEmpty) {
      return const RepoFailure('Enter an IFSC code first.');
    }
    final invalid = IndianValidators.validate('ifsc_code', normalized);
    if (invalid != null) {
      return RepoFailure(invalid);
    }
    if (!await _mode.isEnabled()) {
      return const RepoFailure(
        'Online enrichment is disabled — enable it in Settings.',
      );
    }

    final key = _cacheKey(normalized);
    if (!forceRefresh) {
      final cached = await _mode.cacheStore.read(key);
      if (cached != null) {
        try {
          final decoded = jsonDecode(cached.payloadJson);
          if (decoded is Map<String, dynamic>) {
            return RepoSuccess(
              IfscInfo.fromJson(
                decoded,
                sourceOverride: cached.source,
                cachedAt: cached.cachedAt,
              ),
            );
          }
        } catch (_) {
          // Corrupted cache entry; fall through to live fetch.
        }
      }
    }

    try {
      final response = await _client.get(Uri.parse('$endpoint$normalized'));
      if (response.statusCode == 404) {
        return RepoFailure('IFSC code $normalized not found in RBI/Razorpay directory.');
      }
      if (response.statusCode != 200) {
        return RepoFailure('IFSC lookup failed (HTTP ${response.statusCode}).');
      }
      final parsed = parseResponse(response.body, requestedIfsc: normalized);
      final now = DateTime.now();
      final withSource = parsed.withSource('razorpay_ifsc', cached: now);
      await _mode.cacheStore.write(
        OnlineCacheEntry(
          cacheKey: key,
          providerId: 'razorpay_ifsc',
          queryValue: normalized,
          payloadJson: jsonEncode(withSource.toJson()),
          source: 'razorpay_ifsc',
          cachedAt: now,
          expiresAt: now.add(cacheTtl),
        ),
      );
      return RepoSuccess(withSource);
    } on TimeoutException {
      return const RepoFailure('IFSC lookup timed out — check connectivity.');
    } catch (error) {
      return RepoFailure('IFSC lookup unavailable: $error');
    }
  }

  static IfscInfo parseResponse(String body, {required String requestedIfsc}) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected IFSC API response');
    }
    final bank = decoded['BANK']?.toString() ?? '';
    final branch = decoded['BRANCH']?.toString() ?? '';
    if (bank.trim().isEmpty && branch.trim().isEmpty) {
      throw const FormatException('IFSC payload missing BANK/BRANCH');
    }
    bool flag(String key) {
      final v = decoded[key];
      if (v is bool) return v;
      return v?.toString().toLowerCase() == 'true';
    }

    return IfscInfo(
      ifsc: decoded['IFSC']?.toString() ?? requestedIfsc,
      bank: bank,
      branch: branch,
      address: decoded['ADDRESS']?.toString() ?? '',
      city: decoded['CITY']?.toString() ?? '',
      district: decoded['DISTRICT']?.toString() ?? '',
      state: decoded['STATE']?.toString() ?? '',
      micr: decoded['MICR']?.toString() ?? '',
      contact: decoded['CONTACT']?.toString() ?? '',
      swift: decoded['SWIFT']?.toString() ?? '',
      upi: flag('UPI'),
      rtgs: flag('RTGS'),
      neft: flag('NEFT'),
      imps: flag('IMPS'),
      source: 'razorpay_ifsc',
    );
  }
}
