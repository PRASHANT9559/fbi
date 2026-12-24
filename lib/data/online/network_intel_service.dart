/// Opt-in public network & email domain intelligence (zero API keys):
/// - IPv4 Geolocation + ASN + ISP via https://ipwho.is/{ip}
/// - Email domain MX + SPF via Google Public DNS-over-HTTPS (dns.google)
/// - Gravatar public JSON lookup via MD5(email)
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'package:fbi_intel/data/offline/indian_validators.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/core/result.dart';

class NetworkIntelService {
  NetworkIntelService({
    OnlineHttpClient? client,
    OnlineModeService? mode,
  })  : _client = client ?? DefaultOnlineHttpClient(),
        _mode = mode ?? OnlineModeService.instance;

  static final NetworkIntelService instance = NetworkIntelService();

  static const Duration cacheTtl = Duration(hours: 24);

  final OnlineHttpClient _client;
  final OnlineModeService _mode;

  static bool isPrivateOrReservedIpv4(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) return false;
    final a = int.tryParse(parts[0]) ?? -1;
    final b = int.tryParse(parts[1]) ?? -1;
    if (a == 10 || a == 127 || a == 0) return true;
    if (a == 169 && b == 254) return true;
    if (a == 172 && b >= 16 && b <= 31) return true;
    if (a == 192 && b == 168) return true;
    if (a == 100 && b >= 64 && b <= 127) return true;
    if (a >= 224) return true;
    return false;
  }

  Future<RepoResult<IpIntelResult>> lookupIp(
    String rawIp, {
    bool forceRefresh = false,
  }) async {
    final ip = rawIp.trim();
    if (ip.isEmpty) {
      return const RepoFailure('Enter an IPv4 address first.');
    }
    final invalid = IndianValidators.validate('last_known_ip', ip);
    if (invalid != null) {
      return RepoFailure(invalid);
    }
    if (isPrivateOrReservedIpv4(ip)) {
      return RepoFailure('$ip is a private/reserved local IP — no public geolocation.');
    }
    if (!await _mode.isEnabled()) {
      return const RepoFailure(
        'Online enrichment is disabled — enable it in Settings.',
      );
    }

    final key = 'ip:$ip';
    if (!forceRefresh) {
      final cached = await _mode.cacheStore.read(key);
      if (cached != null) {
        try {
          final decoded = jsonDecode(cached.payloadJson);
          if (decoded is Map<String, dynamic>) {
            return RepoSuccess(
              IpIntelResult.fromJson(
                decoded,
                sourceOverride: cached.source,
                cachedAt: cached.cachedAt,
              ),
            );
          }
        } catch (_) {
          // Ignore broken cache.
        }
      }
    }

    try {
      final response = await _client.get(Uri.parse('https://ipwho.is/$ip'));
      if (response.statusCode != 200) {
        return RepoFailure('IP intel lookup failed (HTTP ${response.statusCode}).');
      }
      final parsed = parseIpWhoisResponse(response.body, requestedIp: ip);
      final now = DateTime.now();
      final result = parsed.withSource('ipwho_is', cached: now);
      await _mode.cacheStore.write(
        OnlineCacheEntry(
          cacheKey: key,
          providerId: 'ipwho_is',
          queryValue: ip,
          payloadJson: jsonEncode(result.toJson()),
          source: 'ipwho_is',
          cachedAt: now,
          expiresAt: now.add(cacheTtl),
        ),
      );
      return RepoSuccess(result);
    } on FormatException catch (error) {
      return RepoFailure(error.message);
    } on TimeoutException {
      return const RepoFailure('IP lookup timed out.');
    } catch (error) {
      return RepoFailure('IP lookup unavailable: $error');
    }
  }

  Future<RepoResult<EmailDomainIntel>> inspectEmailDomain(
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

    final atIdx = email.indexOf('@');
    final domain = atIdx >= 0 ? email.substring(atIdx + 1) : '';
    if (domain.isEmpty) {
      return const RepoFailure('Invalid email domain.');
    }

    final key = 'email_dns:$email';
    if (!forceRefresh) {
      final cached = await _mode.cacheStore.read(key);
      if (cached != null) {
        try {
          final decoded = jsonDecode(cached.payloadJson);
          if (decoded is Map<String, dynamic>) {
            return RepoSuccess(
              EmailDomainIntel.fromJson(
                decoded,
                sourceOverride: cached.source,
                cachedAt: cached.cachedAt,
              ),
            );
          }
        } catch (_) {
          // Fall through.
        }
      }
    }

    try {
      final mxFuture = _client.get(
        Uri.https('dns.google', '/resolve', {'name': domain, 'type': 'MX'}),
      );
      final txtFuture = _client.get(
        Uri.https('dns.google', '/resolve', {'name': domain, 'type': 'TXT'}),
      );
      final emailHash = md5.convert(utf8.encode(email)).toString();
      final gravatarFuture = _client.get(
        Uri.parse('https://www.gravatar.com/$emailHash.json'),
      );

      final responses = await Future.wait<OnlineHttpResponse>([
        mxFuture,
        txtFuture,
        gravatarFuture.catchError(
          (_) => const OnlineHttpResponse(statusCode: 404, body: ''),
        ),
      ]);

      final mxResp = responses[0];
      final txtResp = responses[1];
      final gravatarResp = responses[2];

      if (mxResp.statusCode != 200) {
        return RepoFailure('DNS MX query failed (HTTP ${mxResp.statusCode}).');
      }

      final mxHosts = parseDnsMxHosts(mxResp.body);
      final hasSpf =
          txtResp.statusCode == 200 && parseDnsHasSpf(txtResp.body);

      var hasGravatar = false;
      var gravatarName = '';
      var gravatarUrl = '';
      if (gravatarResp.statusCode == 200) {
        final profile = parseGravatarProfile(gravatarResp.body);
        if (profile != null) {
          hasGravatar = true;
          gravatarName = profile.$1;
          gravatarUrl = profile.$2;
        }
      }

      final now = DateTime.now();
      final intel = EmailDomainIntel(
        email: email,
        domain: domain,
        hasMx: mxHosts.isNotEmpty,
        mxHosts: mxHosts,
        hasSpf: hasSpf,
        hasGravatar: hasGravatar,
        gravatarDisplayName: gravatarName,
        gravatarUrl: gravatarUrl,
        source: 'dns_google',
        cachedAt: now,
      );

      await _mode.cacheStore.write(
        OnlineCacheEntry(
          cacheKey: key,
          providerId: 'dns_google',
          queryValue: email,
          payloadJson: jsonEncode(intel.toJson()),
          source: 'dns_google',
          cachedAt: now,
          expiresAt: now.add(cacheTtl),
        ),
      );
      return RepoSuccess(intel);
    } on TimeoutException {
      return const RepoFailure('DNS / email verification timed out.');
    } catch (error) {
      return RepoFailure('DNS / email verification unavailable: $error');
    }
  }

  static IpIntelResult parseIpWhoisResponse(
    String body, {
    required String requestedIp,
  }) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected IP lookup response');
    }
    if (decoded['success'] == false) {
      final msg = decoded['message']?.toString() ?? 'IP lookup failed';
      throw FormatException(msg);
    }
    final conn = decoded['connection'];
    final tz = decoded['timezone'];
    final security = decoded['security'];
    var asn = '';
    var org = '';
    var isp = '';
    if (conn is Map<String, dynamic>) {
      final rawAsn = conn['asn']?.toString() ?? '';
      asn = rawAsn.isEmpty ? '' : 'AS$rawAsn';
      org = conn['org']?.toString() ?? '';
      isp = conn['isp']?.toString() ?? '';
    }
    var tzId = '';
    if (tz is Map<String, dynamic>) {
      tzId = tz['id']?.toString() ?? '';
    }
    bool flag(String key) {
      if (security is Map<String, dynamic>) {
        return security[key] == true;
      }
      return decoded[key] == true;
    }

    return IpIntelResult(
      ip: decoded['ip']?.toString() ?? requestedIp,
      country: decoded['country']?.toString() ?? '',
      countryCode: decoded['country_code']?.toString() ?? '',
      region: decoded['region']?.toString() ?? '',
      city: decoded['city']?.toString() ?? '',
      latitude: (decoded['latitude'] as num?)?.toDouble(),
      longitude: (decoded['longitude'] as num?)?.toDouble(),
      isp: isp,
      org: org,
      asn: asn,
      timezone: tzId,
      isMobile: decoded['is_mobile'] == true || flag('mobile'),
      isProxy: flag('proxy') || flag('vpn') || flag('tor'),
      isHosting: flag('hosting'),
      source: 'ipwho_is',
    );
  }

  static List<String> parseDnsMxHosts(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) return const [];
    final answers = decoded['Answer'] as List<dynamic>? ?? const [];
    final hosts = <String>[];
    for (final ans in answers) {
      if (ans is! Map<String, dynamic>) continue;
      final data = ans['data']?.toString().trim() ?? '';
      if (data.isEmpty) continue;
      final parts = data.split(RegExp(r'\s+'));
      final host = parts.length > 1 ? parts.last : data;
      final cleaned = host.endsWith('.') ? host.substring(0, host.length - 1) : host;
      if (cleaned.isNotEmpty) hosts.add(cleaned);
    }
    return hosts;
  }

  static bool parseDnsHasSpf(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) return false;
    final answers = decoded['Answer'] as List<dynamic>? ?? const [];
    for (final ans in answers) {
      if (ans is! Map<String, dynamic>) continue;
      final data = ans['data']?.toString().toLowerCase() ?? '';
      if (data.contains('v=spf1')) return true;
    }
    return false;
  }

  static (String, String)? parseGravatarProfile(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;
      final entries = decoded['entry'] as List<dynamic>? ?? const [];
      if (entries.isEmpty || entries.first is! Map<String, dynamic>) return null;
      final first = entries.first as Map<String, dynamic>;
      final name = first['displayName']?.toString() ??
          first['preferredUsername']?.toString() ??
          '';
      final url = first['profileUrl']?.toString() ?? '';
      return (name, url);
    } catch (_) {
      return null;
    }
  }
}
