/// Opt-in breach & credential exposure intelligence:
/// - Keyed HIBP v3 Email Breach API (`hibp_api_key`) when key is configured
/// - Zero-key Email DNS MX / SPF + Gravatar profile verification (`dns_google`)
/// - Zero-key HIBP Pwned Passwords k-anonymity check (`pwnedpasswords`,
///   only the first 5 SHA-1 hex chars leave the device)
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'package:fbi_intel/data/offline/indian_validators.dart';
import 'package:fbi_intel/data/online/api_key_store.dart';
import 'package:fbi_intel/data/online/network_intel_service.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/data/online/provider_catalog.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/core/result.dart';

class BreachService {
  BreachService({
    OnlineHttpClient? client,
    OnlineModeService? mode,
    ApiKeyStore? keyStore,
    NetworkIntelService? networkIntel,
  })  : _client = client ?? DefaultOnlineHttpClient(),
        _mode = mode ?? OnlineModeService.instance,
        _keyStore = keyStore ?? ApiKeyStore.instance,
        _networkIntel = networkIntel ?? NetworkIntelService.instance;

  static final BreachService instance = BreachService();

  static const Duration cacheTtl = Duration(hours: 24);

  final OnlineHttpClient _client;
  final OnlineModeService _mode;
  final ApiKeyStore _keyStore;
  final NetworkIntelService _networkIntel;

  Future<RepoResult<EmailBreachReport>> lookupEmail(
    String rawEmail, {
    bool forceRefresh = false,
  }) async {
    final email = rawEmail.trim().toLowerCase();
    if (email.isEmpty) {
      return const RepoFailure('Enter an email address first.');
    }
    final invalid = IndianValidators.validate('primary_email', email);
    if (invalid != null) {
      return RepoFailure(invalid);
    }
    if (!await _mode.isEnabled()) {
      return const RepoFailure(
        'Online enrichment is disabled — enable it in Settings.',
      );
    }

    final hibpProvider = providerById('hibp');
    final hibpKey =
        hibpProvider == null ? null : await _keyStore.read(hibpProvider);
    final hasKey = hibpKey != null && hibpKey.trim().isNotEmpty;
    final cacheKey = 'breach:$email:${hasKey ? 'hibp' : 'dns'}';

    if (!forceRefresh) {
      final cached = await _mode.cacheStore.read(cacheKey);
      if (cached != null) {
        try {
          final decoded = jsonDecode(cached.payloadJson);
          if (decoded is Map<String, dynamic>) {
            return RepoSuccess(
              EmailBreachReport.fromJson(
                decoded,
                sourceOverride: cached.source,
                cachedAt: cached.cachedAt,
              ),
            );
          }
        } catch (_) {
          // Ignore corrupted cache entry.
        }
      }
    }

    // Always run free MX/SPF/Gravatar check so the user gets genuine email intel even without a paid HIBP key.
    final domainResult = await _networkIntel.inspectEmailDomain(
      email,
      forceRefresh: forceRefresh,
    );
    final domainIntel =
        domainResult is RepoSuccess<EmailDomainIntel> ? domainResult.value : null;

    var breaches = const <BreachRecord>[];
    var hibpChecked = false;
    var hibpNote =
        'HIBP email breach database requires hibp_api_key in Settings → Manage API Keys (free MX/Gravatar check ran).';
    var source = 'dns_google';

    if (hasKey) {
      try {
        final encoded = Uri.encodeComponent(email);
        final uri = Uri.parse(
          'https://haveibeenpwned.com/api/v3/breachedaccount/$encoded?truncateResponse=false',
        );
        final response = await _client.get(
          uri,
          headers: {
            'hibp-api-key': hibpKey.trim(),
            'User-Agent': 'FBI-Intel-Hybrid/1.0',
          },
        );
        if (response.statusCode == 200) {
          breaches = parseHibpBreaches(response.body);
          hibpChecked = true;
          hibpNote = breaches.isEmpty
              ? 'HIBP v3 reported 0 breaches.'
              : 'HIBP v3 found ${breaches.length} breach(es).';
          source = 'hibp_v3';
        } else if (response.statusCode == 404) {
          breaches = const [];
          hibpChecked = true;
          hibpNote = 'HIBP v3 checked: no known breaches found for $email.';
          source = 'hibp_v3';
        } else if (response.statusCode == 401 || response.statusCode == 403) {
          return const RepoFailure(
            'HIBP API key rejected (HTTP 401/403) — verify hibp_api_key in Manage API Keys.',
          );
        } else if (response.statusCode == 429) {
          return const RepoFailure(
            'HIBP rate limit reached (HTTP 429) — retry after a few seconds.',
          );
        } else {
          return RepoFailure('HIBP lookup failed (HTTP ${response.statusCode}).');
        }
      } on TimeoutException {
        return const RepoFailure('HIBP breach lookup timed out.');
      } catch (error) {
        return RepoFailure('HIBP breach lookup unavailable: $error');
      }
    } else if (domainResult is RepoFailure<EmailDomainIntel>) {
      return RepoFailure(domainResult.message);
    }

    final now = DateTime.now();
    final report = EmailBreachReport(
      email: email,
      breaches: breaches,
      domainIntel: domainIntel,
      hibpChecked: hibpChecked,
      hibpNote: hibpNote,
      source: source,
      cachedAt: now,
    );

    await _mode.cacheStore.write(
      OnlineCacheEntry(
        cacheKey: cacheKey,
        providerId: source,
        queryValue: email,
        payloadJson: jsonEncode(report.toJson()),
        source: source,
        cachedAt: now,
        expiresAt: now.add(cacheTtl),
      ),
    );
    return RepoSuccess(report);
  }

  /// Zero-key privacy-preserving k-anonymity check via api.pwnedpasswords.com.
  Future<RepoResult<PasswordExposureResult>> checkPasswordExposure(
    String secret,
  ) async {
    if (secret.isEmpty) {
      return const RepoFailure('Enter a password or secret string to check.');
    }
    if (!await _mode.isEnabled()) {
      return const RepoFailure(
        'Online enrichment is disabled — enable it in Settings.',
      );
    }

    final digest = sha1.convert(utf8.encode(secret)).toString().toUpperCase();
    final prefix = digest.substring(0, 5);
    final suffix = digest.substring(5);

    try {
      final response = await _client.get(
        Uri.parse('https://api.pwnedpasswords.com/range/$prefix'),
        headers: const {'Add-Padding': 'true', 'Accept': 'text/plain'},
      );
      if (response.statusCode != 200) {
        return RepoFailure(
          'Pwned Passwords range check failed (HTTP ${response.statusCode}).',
        );
      }
      final count = parsePwnedPasswordRange(response.body, suffix: suffix);
      return RepoSuccess(
        PasswordExposureResult(
          hashPrefix: prefix,
          isPwned: count > 0,
          occurrences: count,
          source: 'pwnedpasswords',
        ),
      );
    } on TimeoutException {
      return const RepoFailure('Pwned Passwords check timed out.');
    } catch (error) {
      return RepoFailure('Pwned Passwords check unavailable: $error');
    }
  }

  static List<BreachRecord> parseHibpBreaches(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! List) {
      throw const FormatException('Unexpected HIBP response shape');
    }
    return decoded.whereType<Map<String, dynamic>>().map((item) {
      final rawClasses = item['DataClasses'] as List<dynamic>? ?? const [];
      return BreachRecord(
        name: item['Name']?.toString() ?? '',
        title: item['Title']?.toString() ?? item['Name']?.toString() ?? '',
        domain: item['Domain']?.toString() ?? '',
        breachDate: item['BreachDate']?.toString() ?? '',
        pwnCount: (item['PwnCount'] as num?)?.toInt() ?? 0,
        description: item['Description']?.toString() ?? '',
        dataClasses: rawClasses.map((e) => e.toString()).toList(growable: false),
        isVerified: item['IsVerified'] == true,
        isSensitive: item['IsSensitive'] == true,
        source: 'hibp_v3',
      );
    }).toList(growable: false);
  }

  static int parsePwnedPasswordRange(String body, {required String suffix}) {
    final target = suffix.trim().toUpperCase();
    for (final line in const LineSplitter().convert(body)) {
      final idx = line.indexOf(':');
      if (idx <= 0) continue;
      final candidate = line.substring(0, idx).trim().toUpperCase();
      if (candidate == target) {
        return int.tryParse(line.substring(idx + 1).trim()) ?? 0;
      }
    }
    return 0;
  }
}
