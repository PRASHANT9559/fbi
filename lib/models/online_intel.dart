/// Immutable domain models for opt-in online OSINT & enrichment results.
///
/// Every model carries an explicit `source` label and optional `cachedAt`
/// timestamp so offline shard data and online enrichment are never confused.
library;

import 'package:fbi_intel/models/crypto.dart';
import 'package:fbi_intel/models/pincode.dart';

String _str(Map<String, dynamic> map, String key, [String fallback = '']) =>
    map[key]?.toString() ?? fallback;

bool _boolVal(Map<String, dynamic> map, String key) {
  final v = map[key];
  if (v is bool) return v;
  if (v is num) return v != 0;
  return v?.toString().toLowerCase() == 'true';
}

double? _dblOrNull(Map<String, dynamic> map, String key) {
  final v = map[key];
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '');
}

int _intVal(Map<String, dynamic> map, String key) {
  final v = map[key];
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? 0;
}

List<String> _strList(Map<String, dynamic> map, String key) {
  final raw = map[key];
  if (raw is! List) return const [];
  return raw.map((e) => e.toString()).toList(growable: false);
}

class IfscInfo {
  const IfscInfo({
    required this.ifsc,
    required this.bank,
    required this.branch,
    this.address = '',
    this.city = '',
    this.district = '',
    this.state = '',
    this.micr = '',
    this.contact = '',
    this.swift = '',
    this.upi = false,
    this.rtgs = false,
    this.neft = false,
    this.imps = false,
    this.source = 'razorpay_ifsc',
    this.cachedAt,
  });

  final String ifsc;
  final String bank;
  final String branch;
  final String address;
  final String city;
  final String district;
  final String state;
  final String micr;
  final String contact;
  final String swift;
  final bool upi;
  final bool rtgs;
  final bool neft;
  final bool imps;
  final String source;
  final DateTime? cachedAt;

  IfscInfo withSource(String value, {DateTime? cached}) => IfscInfo(
        ifsc: ifsc,
        bank: bank,
        branch: branch,
        address: address,
        city: city,
        district: district,
        state: state,
        micr: micr,
        contact: contact,
        swift: swift,
        upi: upi,
        rtgs: rtgs,
        neft: neft,
        imps: imps,
        source: value,
        cachedAt: cached ?? cachedAt,
      );

  Map<String, dynamic> toJson() => {
        'ifsc': ifsc,
        'bank': bank,
        'branch': branch,
        'address': address,
        'city': city,
        'district': district,
        'state': state,
        'micr': micr,
        'contact': contact,
        'swift': swift,
        'upi': upi,
        'rtgs': rtgs,
        'neft': neft,
        'imps': imps,
        'source': source,
      };

  static IfscInfo fromJson(
    Map<String, dynamic> json, {
    String? sourceOverride,
    DateTime? cachedAt,
  }) =>
      IfscInfo(
        ifsc: _str(json, 'ifsc'),
        bank: _str(json, 'bank'),
        branch: _str(json, 'branch'),
        address: _str(json, 'address'),
        city: _str(json, 'city'),
        district: _str(json, 'district'),
        state: _str(json, 'state'),
        micr: _str(json, 'micr'),
        contact: _str(json, 'contact'),
        swift: _str(json, 'swift'),
        upi: _boolVal(json, 'upi'),
        rtgs: _boolVal(json, 'rtgs'),
        neft: _boolVal(json, 'neft'),
        imps: _boolVal(json, 'imps'),
        source: sourceOverride ?? _str(json, 'source', 'razorpay_ifsc'),
        cachedAt: cachedAt,
      );
}

class GeoPointResult {
  const GeoPointResult({
    required this.query,
    required this.displayName,
    required this.latitude,
    required this.longitude,
    this.country = 'India',
    this.state = '',
    this.district = '',
    this.source = 'osm_nominatim',
    this.cachedAt,
  });

  final String query;
  final String displayName;
  final double latitude;
  final double longitude;
  final String country;
  final String state;
  final String district;
  final String source;
  final DateTime? cachedAt;

  GeoPointResult withSource(String value, {DateTime? cached}) => GeoPointResult(
        query: query,
        displayName: displayName,
        latitude: latitude,
        longitude: longitude,
        country: country,
        state: state,
        district: district,
        source: value,
        cachedAt: cached ?? cachedAt,
      );

  Map<String, dynamic> toJson() => {
        'query': query,
        'displayName': displayName,
        'latitude': latitude,
        'longitude': longitude,
        'country': country,
        'state': state,
        'district': district,
        'source': source,
      };

  static GeoPointResult fromJson(
    Map<String, dynamic> json, {
    String? sourceOverride,
    DateTime? cachedAt,
  }) =>
      GeoPointResult(
        query: _str(json, 'query'),
        displayName: _str(json, 'displayName'),
        latitude: _dblOrNull(json, 'latitude') ?? 0,
        longitude: _dblOrNull(json, 'longitude') ?? 0,
        country: _str(json, 'country', 'India'),
        state: _str(json, 'state'),
        district: _str(json, 'district'),
        source: sourceOverride ?? _str(json, 'source', 'osm_nominatim'),
        cachedAt: cachedAt,
      );
}

class IpIntelResult {
  const IpIntelResult({
    required this.ip,
    this.country = '',
    this.countryCode = '',
    this.region = '',
    this.city = '',
    this.latitude,
    this.longitude,
    this.isp = '',
    this.org = '',
    this.asn = '',
    this.timezone = '',
    this.isMobile = false,
    this.isProxy = false,
    this.isHosting = false,
    this.source = 'ipwho_is',
    this.cachedAt,
  });

  final String ip;
  final String country;
  final String countryCode;
  final String region;
  final String city;
  final double? latitude;
  final double? longitude;
  final String isp;
  final String org;
  final String asn;
  final String timezone;
  final bool isMobile;
  final bool isProxy;
  final bool isHosting;
  final String source;
  final DateTime? cachedAt;

  IpIntelResult withSource(String value, {DateTime? cached}) => IpIntelResult(
        ip: ip,
        country: country,
        countryCode: countryCode,
        region: region,
        city: city,
        latitude: latitude,
        longitude: longitude,
        isp: isp,
        org: org,
        asn: asn,
        timezone: timezone,
        isMobile: isMobile,
        isProxy: isProxy,
        isHosting: isHosting,
        source: value,
        cachedAt: cached ?? cachedAt,
      );

  Map<String, dynamic> toJson() => {
        'ip': ip,
        'country': country,
        'countryCode': countryCode,
        'region': region,
        'city': city,
        'latitude': latitude,
        'longitude': longitude,
        'isp': isp,
        'org': org,
        'asn': asn,
        'timezone': timezone,
        'isMobile': isMobile,
        'isProxy': isProxy,
        'isHosting': isHosting,
        'source': source,
      };

  static IpIntelResult fromJson(
    Map<String, dynamic> json, {
    String? sourceOverride,
    DateTime? cachedAt,
  }) =>
      IpIntelResult(
        ip: _str(json, 'ip'),
        country: _str(json, 'country'),
        countryCode: _str(json, 'countryCode'),
        region: _str(json, 'region'),
        city: _str(json, 'city'),
        latitude: _dblOrNull(json, 'latitude'),
        longitude: _dblOrNull(json, 'longitude'),
        isp: _str(json, 'isp'),
        org: _str(json, 'org'),
        asn: _str(json, 'asn'),
        timezone: _str(json, 'timezone'),
        isMobile: _boolVal(json, 'isMobile'),
        isProxy: _boolVal(json, 'isProxy'),
        isHosting: _boolVal(json, 'isHosting'),
        source: sourceOverride ?? _str(json, 'source', 'ipwho_is'),
        cachedAt: cachedAt,
      );
}

class EmailDomainIntel {
  const EmailDomainIntel({
    required this.email,
    required this.domain,
    required this.hasMx,
    this.mxHosts = const [],
    this.hasSpf = false,
    this.hasGravatar = false,
    this.gravatarDisplayName = '',
    this.gravatarUrl = '',
    this.source = 'dns_google',
    this.cachedAt,
  });

  final String email;
  final String domain;
  final bool hasMx;
  final List<String> mxHosts;
  final bool hasSpf;
  final bool hasGravatar;
  final String gravatarDisplayName;
  final String gravatarUrl;
  final String source;
  final DateTime? cachedAt;

  EmailDomainIntel withSource(String value, {DateTime? cached}) => EmailDomainIntel(
        email: email,
        domain: domain,
        hasMx: hasMx,
        mxHosts: mxHosts,
        hasSpf: hasSpf,
        hasGravatar: hasGravatar,
        gravatarDisplayName: gravatarDisplayName,
        gravatarUrl: gravatarUrl,
        source: value,
        cachedAt: cached ?? cachedAt,
      );

  Map<String, dynamic> toJson() => {
        'email': email,
        'domain': domain,
        'hasMx': hasMx,
        'mxHosts': mxHosts,
        'hasSpf': hasSpf,
        'hasGravatar': hasGravatar,
        'gravatarDisplayName': gravatarDisplayName,
        'gravatarUrl': gravatarUrl,
        'source': source,
      };

  static EmailDomainIntel fromJson(
    Map<String, dynamic> json, {
    String? sourceOverride,
    DateTime? cachedAt,
  }) =>
      EmailDomainIntel(
        email: _str(json, 'email'),
        domain: _str(json, 'domain'),
        hasMx: _boolVal(json, 'hasMx'),
        mxHosts: _strList(json, 'mxHosts'),
        hasSpf: _boolVal(json, 'hasSpf'),
        hasGravatar: _boolVal(json, 'hasGravatar'),
        gravatarDisplayName: _str(json, 'gravatarDisplayName'),
        gravatarUrl: _str(json, 'gravatarUrl'),
        source: sourceOverride ?? _str(json, 'source', 'dns_google'),
        cachedAt: cachedAt,
      );
}

class BreachRecord {
  const BreachRecord({
    required this.name,
    required this.title,
    this.domain = '',
    this.breachDate = '',
    this.pwnCount = 0,
    this.description = '',
    this.dataClasses = const [],
    this.isVerified = false,
    this.isSensitive = false,
    this.source = 'hibp_v3',
  });

  final String name;
  final String title;
  final String domain;
  final String breachDate;
  final int pwnCount;
  final String description;
  final List<String> dataClasses;
  final bool isVerified;
  final bool isSensitive;
  final String source;

  Map<String, dynamic> toJson() => {
        'name': name,
        'title': title,
        'domain': domain,
        'breachDate': breachDate,
        'pwnCount': pwnCount,
        'description': description,
        'dataClasses': dataClasses,
        'isVerified': isVerified,
        'isSensitive': isSensitive,
        'source': source,
      };

  static BreachRecord fromJson(Map<String, dynamic> json) => BreachRecord(
        name: _str(json, 'name'),
        title: _str(json, 'title'),
        domain: _str(json, 'domain'),
        breachDate: _str(json, 'breachDate'),
        pwnCount: _intVal(json, 'pwnCount'),
        description: _str(json, 'description'),
        dataClasses: _strList(json, 'dataClasses'),
        isVerified: _boolVal(json, 'isVerified'),
        isSensitive: _boolVal(json, 'isSensitive'),
        source: _str(json, 'source', 'hibp_v3'),
      );
}

class EmailBreachReport {
  const EmailBreachReport({
    required this.email,
    this.breaches = const [],
    this.domainIntel,
    this.hibpChecked = false,
    this.hibpNote = '',
    this.source = 'hibp_v3',
    this.cachedAt,
  });

  final String email;
  final List<BreachRecord> breaches;
  final EmailDomainIntel? domainIntel;
  final bool hibpChecked;
  final String hibpNote;
  final String source;
  final DateTime? cachedAt;

  EmailBreachReport withSource(String value, {DateTime? cached}) => EmailBreachReport(
        email: email,
        breaches: breaches,
        domainIntel: domainIntel,
        hibpChecked: hibpChecked,
        hibpNote: hibpNote,
        source: value,
        cachedAt: cached ?? cachedAt,
      );

  Map<String, dynamic> toJson() => {
        'email': email,
        'breaches': breaches.map((b) => b.toJson()).toList(growable: false),
        'domainIntel': domainIntel?.toJson(),
        'hibpChecked': hibpChecked,
        'hibpNote': hibpNote,
        'source': source,
      };

  static EmailBreachReport fromJson(
    Map<String, dynamic> json, {
    String? sourceOverride,
    DateTime? cachedAt,
  }) {
    final rawBreaches = json['breaches'] as List<dynamic>? ?? const [];
    final rawDomain = json['domainIntel'];
    return EmailBreachReport(
      email: _str(json, 'email'),
      breaches: rawBreaches
          .whereType<Map<String, dynamic>>()
          .map(BreachRecord.fromJson)
          .toList(growable: false),
      domainIntel: rawDomain is Map<String, dynamic>
          ? EmailDomainIntel.fromJson(rawDomain)
          : null,
      hibpChecked: _boolVal(json, 'hibpChecked'),
      hibpNote: _str(json, 'hibpNote'),
      source: sourceOverride ?? _str(json, 'source', 'hibp_v3'),
      cachedAt: cachedAt,
    );
  }
}

class PasswordExposureResult {
  const PasswordExposureResult({
    required this.hashPrefix,
    required this.isPwned,
    required this.occurrences,
    this.source = 'pwnedpasswords',
  });

  final String hashPrefix;
  final bool isPwned;
  final int occurrences;
  final String source;
}

class PlatformCheckResult {
  const PlatformCheckResult({
    required this.platform,
    required this.handle,
    required this.status,
    this.profileUrl = '',
    this.displayName = '',
    this.bio = '',
    this.followers = 0,
    this.detail = '',
    this.source = '',
  });

  final String platform;
  final String handle;
  /// confirmed | not_found | rate_limited | skipped | error
  final String status;
  final String profileUrl;
  final String displayName;
  final String bio;
  final int followers;
  final String detail;
  final String source;

  bool get isConfirmed => status == 'confirmed';

  Map<String, dynamic> toJson() => {
        'platform': platform,
        'handle': handle,
        'status': status,
        'profileUrl': profileUrl,
        'displayName': displayName,
        'bio': bio,
        'followers': followers,
        'detail': detail,
        'source': source,
      };

  static PlatformCheckResult fromJson(Map<String, dynamic> json) => PlatformCheckResult(
        platform: _str(json, 'platform'),
        handle: _str(json, 'handle'),
        status: _str(json, 'status', 'error'),
        profileUrl: _str(json, 'profileUrl'),
        displayName: _str(json, 'displayName'),
        bio: _str(json, 'bio'),
        followers: _intVal(json, 'followers'),
        detail: _str(json, 'detail'),
        source: _str(json, 'source'),
      );
}

class UsernameOsintReport {
  const UsernameOsintReport({
    required this.handle,
    this.results = const [],
    this.source = 'public_osint',
    this.cachedAt,
  });

  final String handle;
  final List<PlatformCheckResult> results;
  final String source;
  final DateTime? cachedAt;

  int get confirmedCount => results.where((r) => r.isConfirmed).length;

  UsernameOsintReport withSource(String value, {DateTime? cached}) => UsernameOsintReport(
        handle: handle,
        results: results,
        source: value,
        cachedAt: cached ?? cachedAt,
      );

  Map<String, dynamic> toJson() => {
        'handle': handle,
        'results': results.map((r) => r.toJson()).toList(growable: false),
        'source': source,
      };

  static UsernameOsintReport fromJson(
    Map<String, dynamic> json, {
    String? sourceOverride,
    DateTime? cachedAt,
  }) {
    final raw = json['results'] as List<dynamic>? ?? const [];
    return UsernameOsintReport(
      handle: _str(json, 'handle'),
      results: raw
          .whereType<Map<String, dynamic>>()
          .map(PlatformCheckResult.fromJson)
          .toList(growable: false),
      source: sourceOverride ?? _str(json, 'source', 'public_osint'),
      cachedAt: cachedAt,
    );
  }
}

class CryptoChainSnapshot {
  const CryptoChainSnapshot({
    required this.chain,
    required this.address,
    required this.balance,
    required this.unit,
    required this.txCount,
    this.totalReceived = 0,
    this.totalSent = 0,
    this.inrRate,
    this.balanceInr,
    this.recentTransactions = const [],
    this.source = 'blockstream_api',
    this.cachedAt,
  });

  final String chain;
  final String address;
  final double balance;
  final String unit;
  final int txCount;
  final double totalReceived;
  final double totalSent;
  final double? inrRate;
  final double? balanceInr;
  final List<CryptoTransaction> recentTransactions;
  final String source;
  final DateTime? cachedAt;

  Map<String, dynamic> toJson() => {
        'chain': chain,
        'address': address,
        'balance': balance,
        'unit': unit,
        'txCount': txCount,
        'totalReceived': totalReceived,
        'totalSent': totalSent,
        'inrRate': inrRate,
        'balanceInr': balanceInr,
        'source': source,
      };

  static CryptoChainSnapshot fromJson(
    Map<String, dynamic> json, {
    String? sourceOverride,
    DateTime? cachedAt,
  }) =>
      CryptoChainSnapshot(
        chain: _str(json, 'chain'),
        address: _str(json, 'address'),
        balance: _dblOrNull(json, 'balance') ?? 0,
        unit: _str(json, 'unit'),
        txCount: _intVal(json, 'txCount'),
        totalReceived: _dblOrNull(json, 'totalReceived') ?? 0,
        totalSent: _dblOrNull(json, 'totalSent') ?? 0,
        inrRate: _dblOrNull(json, 'inrRate'),
        balanceInr: _dblOrNull(json, 'balanceInr'),
        source: sourceOverride ?? _str(json, 'source', 'online_cache'),
        cachedAt: cachedAt,
      );
}

class ProfileEnrichmentReport {
  const ProfileEnrichmentReport({
    required this.uid,
    this.pincode,
    this.geo,
    this.ifsc,
    this.ipIntel,
    this.emailReport,
    this.usernameReport,
    this.errors = const [],
    this.checkedAt,
  });

  final int uid;
  final PincodeLookup? pincode;
  final GeoPointResult? geo;
  final IfscInfo? ifsc;
  final IpIntelResult? ipIntel;
  final EmailBreachReport? emailReport;
  final UsernameOsintReport? usernameReport;
  final List<String> errors;
  final DateTime? checkedAt;

  bool get hasAnyResult =>
      pincode != null ||
      geo != null ||
      ifsc != null ||
      ipIntel != null ||
      emailReport != null ||
      usernameReport != null;
}
