import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fbi_intel/data/online/api_key_store.dart';
import 'package:fbi_intel/data/online/breach_service.dart';
import 'package:fbi_intel/data/online/crypto_explorer_service.dart';
import 'package:fbi_intel/data/online/geocoding_service.dart';
import 'package:fbi_intel/data/online/ifsc_service.dart';
import 'package:fbi_intel/data/online/network_intel_service.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/data/online/pincode_service.dart';
import 'package:fbi_intel/data/online/profile_enrichment_service.dart';
import 'package:fbi_intel/data/online/provider_catalog.dart';
import 'package:fbi_intel/data/online/username_osint_service.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fbi_intel/core/result.dart';

class _FakeHttpClient implements OnlineHttpClient {
  _FakeHttpClient(this.handler);

  final Future<OnlineHttpResponse> Function(Uri url, Map<String, String> headers) handler;
  int callCount = 0;

  @override
  Future<OnlineHttpResponse> get(
    Uri url, {
    Map<String, String> headers = const {},
    Duration timeout = const Duration(seconds: 10),
  }) {
    callCount++;
    return handler(url, headers);
  }
}

class _FakePincodeClient implements PincodeHttpClient {
  _FakePincodeClient(this.body);

  final String body;

  @override
  Future<String> getText(Uri url) async => body;
}

class _FakeApiKeyStore extends ApiKeyStore {
  _FakeApiKeyStore([Map<String, String>? initial]) : _keys = initial ?? {};

  final Map<String, String> _keys;

  @override
  Future<String?> read(ApiProvider provider) async => _keys[provider.id];

  @override
  Future<void> write(ApiProvider provider, String value) async {
    _keys[provider.id] = value;
  }

  @override
  Future<void> delete(ApiProvider provider) async {
    _keys.remove(provider.id);
  }
}

Future<OnlineModeService> _makeMode({required bool enabled}) async {
  SharedPreferences.setMockInitialValues({'online_enrichment_enabled': enabled});
  final prefs = await SharedPreferences.getInstance();
  return OnlineModeService(
    preferences: prefs,
    cacheStore: InMemoryOnlineCacheStore(),
  );
}

void main() {
  group('IfscService', () {
    const sampleIfscJson = '''
    {
      "MICR": "110002087",
      "BRANCH": "CONNAUGHT PLACE, NEW DELHI",
      "ADDRESS": "CONNAUGHT PLACE, NEW DELHI",
      "STATE": "DELHI",
      "CONTACT": "01123417921",
      "UPI": true,
      "RTGS": true,
      "CITY": "NEW DELHI",
      "DISTRICT": "DELHI",
      "NEFT": true,
      "IMPS": true,
      "SWIFT": "SBININBB104",
      "BANK": "State Bank of India",
      "IFSC": "SBIN0000691"
    }
    ''';

    test('parses Razorpay IFSC JSON cleanly', () {
      final info = IfscService.parseResponse(
        sampleIfscJson,
        requestedIfsc: 'SBIN0000691',
      );
      expect(info.bank, 'State Bank of India');
      expect(info.upi, isTrue);
      expect(info.imps, isTrue);
      expect(info.source, 'razorpay_ifsc');
    });

    test('rejects lookup when online mode is OFF', () async {
      final mode = await _makeMode(enabled: false);
      final client = _FakeHttpClient((url, headers) async {
        throw StateError('Should not call network when disabled');
      });
      final service = IfscService(client: client, mode: mode);
      final res = await service.lookup('SBIN0000691');
      expect(res, isA<RepoFailure<IfscInfo>>());
      expect(client.callCount, 0);
    });

    test('fetches live and caches subsequent lookup', () async {
      final mode = await _makeMode(enabled: true);
      final client = _FakeHttpClient((url, headers) async {
        return const OnlineHttpResponse(statusCode: 200, body: sampleIfscJson);
      });
      final service = IfscService(client: client, mode: mode);

      final first = await service.lookup('sbin0000691');
      expect(first, isA<RepoSuccess<IfscInfo>>());
      expect((first as RepoSuccess<IfscInfo>).value.source, 'razorpay_ifsc');
      expect(client.callCount, 1);

      final second = await service.lookup('SBIN0000691');
      expect(second, isA<RepoSuccess<IfscInfo>>());
      expect((second as RepoSuccess<IfscInfo>).value.source, 'online_cache');
      expect(client.callCount, 1);
    });
  });

  group('GeocodingService', () {
    const nominatimJson = '''
    [{
      "lat": "28.6315",
      "lon": "77.2167",
      "display_name": "Connaught Place, New Delhi, Delhi, India",
      "address": {"state": "Delhi", "state_district": "New Delhi", "country": "India"}
    }]
    ''';

    const googleJson = '''
    {
      "status": "OK",
      "results": [{
        "formatted_address": "Connaught Place, New Delhi, Delhi 110001, India",
        "geometry": {"location": {"lat": 28.6304, "lng": 77.2177}},
        "address_components": [
          {"long_name": "New Delhi", "types": ["locality"]},
          {"long_name": "Delhi", "types": ["administrative_area_level_1"]},
          {"long_name": "India", "types": ["country"]}
        ]
      }]
    }
    ''';

    test('uses free OSM Nominatim when no Google Maps key is saved', () async {
      final mode = await _makeMode(enabled: true);
      final keys = _FakeApiKeyStore();
      final client = _FakeHttpClient((url, _) async {
        expect(url.host, 'nominatim.openstreetmap.org');
        return const OnlineHttpResponse(statusCode: 200, body: nominatimJson);
      });
      final service = GeocodingService(client: client, mode: mode, keyStore: keys);
      final res = await service.geocode('Connaught Place, Delhi');
      expect(res, isA<RepoSuccess<GeoPointResult>>());
      final geo = (res as RepoSuccess<GeoPointResult>).value;
      expect(geo.source, 'osm_nominatim');
      expect(geo.latitude, closeTo(28.6315, 0.001));
    });

    test('uses Google Geocoding when google_maps key is stored', () async {
      final mode = await _makeMode(enabled: true);
      final keys = _FakeApiKeyStore({'google_maps': 'AIzaFakeTestKey'});
      final client = _FakeHttpClient((url, _) async {
        expect(url.host, 'maps.googleapis.com');
        return const OnlineHttpResponse(statusCode: 200, body: googleJson);
      });
      final service = GeocodingService(client: client, mode: mode, keyStore: keys);
      final res = await service.geocode('Connaught Place, Delhi');
      expect(res, isA<RepoSuccess<GeoPointResult>>());
      final geo = (res as RepoSuccess<GeoPointResult>).value;
      expect(geo.source, 'google_geocoding');
      expect(geo.latitude, closeTo(28.6304, 0.001));
    });
  });

  group('NetworkIntelService', () {
    const ipJson = '''
    {
      "ip": "8.8.8.8",
      "success": true,
      "country": "United States",
      "country_code": "US",
      "region": "California",
      "city": "Mountain View",
      "latitude": 37.386,
      "longitude": -122.0838,
      "connection": {"asn": 15169, "org": "Google LLC", "isp": "Google LLC"},
      "timezone": {"id": "America/Los_Angeles"}
    }
    ''';

    test('rejects private RFC1918 IP locally without network call', () async {
      final mode = await _makeMode(enabled: true);
      final client = _FakeHttpClient((url, headers) async {
        throw StateError('Private IP must not hit network');
      });
      final service = NetworkIntelService(client: client, mode: mode);
      final res = await service.lookupIp('192.168.1.50');
      expect(res, isA<RepoFailure<IpIntelResult>>());
      expect(client.callCount, 0);
    });

    test('parses ipwho.is geolocation and ASN', () async {
      final mode = await _makeMode(enabled: true);
      final client = _FakeHttpClient((url, headers) async {
        return const OnlineHttpResponse(statusCode: 200, body: ipJson);
      });
      final service = NetworkIntelService(client: client, mode: mode);
      final res = await service.lookupIp('8.8.8.8');
      expect(res, isA<RepoSuccess<IpIntelResult>>());
      final ip = (res as RepoSuccess<IpIntelResult>).value;
      expect(ip.asn, 'AS15169');
      expect(ip.city, 'Mountain View');
      expect(ip.source, 'ipwho_is');
    });

    test('parses Google DoH MX/SPF and Gravatar', () async {
      final mode = await _makeMode(enabled: true);
      final client = _FakeHttpClient((url, _) async {
        if (url.host == 'dns.google' && url.queryParameters['type'] == 'MX') {
          return const OnlineHttpResponse(
            statusCode: 200,
            body: '{"Answer":[{"data":"5 gmail-smtp-in.l.google.com."}]}',
          );
        }
        if (url.host == 'dns.google' && url.queryParameters['type'] == 'TXT') {
          return const OnlineHttpResponse(
            statusCode: 200,
            body: '{"Answer":[{"data":"\\"v=spf1 redirect=_spf.google.com\\""}]}',
          );
        }
        return const OnlineHttpResponse(
          statusCode: 200,
          body: '{"entry":[{"displayName":"Rajesh K","profileUrl":"https://gravatar.com/rajesh"}]}',
        );
      });
      final service = NetworkIntelService(client: client, mode: mode);
      final res = await service.inspectEmailDomain('rajesh@gmail.com');
      expect(res, isA<RepoSuccess<EmailDomainIntel>>());
      final intel = (res as RepoSuccess<EmailDomainIntel>).value;
      expect(intel.hasMx, isTrue);
      expect(intel.mxHosts.first, 'gmail-smtp-in.l.google.com');
      expect(intel.hasSpf, isTrue);
      expect(intel.hasGravatar, isTrue);
      expect(intel.gravatarDisplayName, 'Rajesh K');
    });
  });

  group('BreachService', () {
    test('runs free MX check when hibp_api_key is absent, and HIBP v3 when present', () async {
      final mode = await _makeMode(enabled: true);
      final netClient = _FakeHttpClient((url, _) async {
        if (url.host == 'dns.google') {
          return const OnlineHttpResponse(
            statusCode: 200,
            body: '{"Answer":[{"data":"10 mx.example.com."}]}',
          );
        }
        return const OnlineHttpResponse(statusCode: 404, body: '');
      });
      final net = NetworkIntelService(client: netClient, mode: mode);
      final hibpClient = _FakeHttpClient((url, headers) async {
        expect(headers['hibp-api-key'], 'hibp_test_key');
        return const OnlineHttpResponse(
          statusCode: 200,
          body: '[{"Name":"ExampleDump","Title":"Example Dump","BreachDate":"2022-05-01","DataClasses":["Emails","Passwords"],"IsVerified":true}]',
        );
      });

      final noKeyStore = _FakeApiKeyStore();
      final noKeyService = BreachService(
        client: hibpClient,
        mode: mode,
        keyStore: noKeyStore,
        networkIntel: net,
      );
      final freeRes = await noKeyService.lookupEmail('user@example.com');
      expect(freeRes, isA<RepoSuccess<EmailBreachReport>>());
      expect((freeRes as RepoSuccess<EmailBreachReport>).value.hibpChecked, isFalse);
      expect(hibpClient.callCount, 0);

      final keyedStore = _FakeApiKeyStore({'hibp': 'hibp_test_key'});
      final keyedService = BreachService(
        client: hibpClient,
        mode: mode,
        keyStore: keyedStore,
        networkIntel: net,
      );
      final keyedRes = await keyedService.lookupEmail('user@example.com');
      expect(keyedRes, isA<RepoSuccess<EmailBreachReport>>());
      final report = (keyedRes as RepoSuccess<EmailBreachReport>).value;
      expect(report.hibpChecked, isTrue);
      expect(report.breaches.single.title, 'Example Dump');
      expect(report.source, 'hibp_v3');
    });

    test('checks PwnedPasswords k-anonymity without sending raw secret', () async {
      final mode = await _makeMode(enabled: true);
      const secret = 'hunter2';
      final sha1Hex = sha1.convert(utf8.encode(secret)).toString().toUpperCase();
      final prefix = sha1Hex.substring(0, 5);
      final suffix = sha1Hex.substring(5);

      final client = _FakeHttpClient((url, _) async {
        expect(url.path, '/range/$prefix');
        return OnlineHttpResponse(
          statusCode: 200,
          body: '00000000000000000000000000000000000:2\n$suffix:4125\n',
        );
      });
      final service = BreachService(client: client, mode: mode);
      final res = await service.checkPasswordExposure(secret);
      expect(res, isA<RepoSuccess<PasswordExposureResult>>());
      final exposure = (res as RepoSuccess<PasswordExposureResult>).value;
      expect(exposure.isPwned, isTrue);
      expect(exposure.occurrences, 4125);
      expect(exposure.source, 'pwnedpasswords');
    });
  });

  group('UsernameOsintService', () {
    test('checks public platforms and respects optional X bearer token', () async {
      final mode = await _makeMode(enabled: true);
      final client = _FakeHttpClient((url, _) async {
        if (url.host == 'api.github.com') {
          return const OnlineHttpResponse(
            statusCode: 200,
            body: '{"login":"rajesh_k","name":"Rajesh","html_url":"https://github.com/rajesh_k","public_repos":5,"followers":12}',
          );
        }
        if (url.host == 'gitlab.com') {
          return const OnlineHttpResponse(statusCode: 200, body: '[]');
        }
        if (url.host == 'www.reddit.com') {
          return const OnlineHttpResponse(statusCode: 404, body: '{}');
        }
        if (url.host == 'keybase.io') {
          return const OnlineHttpResponse(statusCode: 200, body: '{"them":[]}');
        }
        if (url.host == 'hacker-news.firebaseio.com') {
          return const OnlineHttpResponse(statusCode: 200, body: 'null');
        }
        return const OnlineHttpResponse(
          statusCode: 200,
          body: '{"data":{"username":"rajesh_k","name":"Rajesh","public_metrics":{"followers_count":300}}}',
        );
      });

      final service = UsernameOsintService(
        client: client,
        mode: mode,
        keyStore: _FakeApiKeyStore({'x_api': 'x_bearer_123'}),
      );
      final res = await service.correlate('@rajesh_k');
      expect(res, isA<RepoSuccess<UsernameOsintReport>>());
      final report = (res as RepoSuccess<UsernameOsintReport>).value;
      expect(report.confirmedCount, 2); // GitHub + X
      expect(
        report.results.firstWhere((r) => r.platform == 'GitHub').profileUrl,
        'https://github.com/rajesh_k',
      );
      expect(
        report.results.firstWhere((r) => r.platform == 'Twitter / X').followers,
        300,
      );
    });
  });

  group('CryptoExplorerService', () {
    test('parses BTC Blockstream balance, transactions and CoinGecko INR rate', () {
      final rates = CryptoExplorerService.parseCoinGeckoRates(
        '{"bitcoin":{"inr":7500000},"ethereum":{"inr":250000}}',
      );
      expect(rates['BTC'], 7500000);

      final snap = CryptoExplorerService.parseBtcResponse(
        '{"chain_stats":{"funded_txo_sum":150000000,"spent_txo_sum":50000000,"tx_count":2}}',
        '[{"txid":"abc123","vin":[{"prevout":{"scriptpubkey_address":"1Other","value":100000000}}],"vout":[{"scriptpubkey_address":"bc1qtarget000000000000000000","value":100000000}],"status":{"block_time":1700000000}}]',
        address: 'bc1qtarget000000000000000000',
        walletId: 7,
        inrRate: rates['BTC'],
      );
      expect(snap.balance, closeTo(1.0, 0.0001));
      expect(snap.balanceInr, closeTo(7500000, 1));
      expect(snap.recentTransactions.single.direction, 'incoming');
      expect(snap.recentTransactions.single.source, 'blockstream_api');
    });

    test('parses ETH Blockscout address balance and transactions', () {
      final snap = CryptoExplorerService.parseEthResponse(
        '{"coin_balance":"2000000000000000000","transactions_count":"4"}',
        '{"items":[{"hash":"0xtx1","from":{"hash":"0x1111111111111111111111111111111111111111"},"to":{"hash":"0x2222222222222222222222222222222222222222"},"value":"500000000000000000","timestamp":"2026-01-01T00:00:00Z"}]}',
        address: '0x2222222222222222222222222222222222222222',
        walletId: 9,
        inrRate: 250000,
      );
      expect(snap.balance, closeTo(2.0, 0.0001));
      expect(snap.balanceInr, closeTo(500000, 1));
      expect(snap.recentTransactions.single.direction, 'incoming');
      expect(snap.recentTransactions.single.source, 'blockscout_api');
    });

    test('parses Etherscan v2, TronGrid TRX & TRC20/ERC20 USDT snapshots', () {
      final evm = CryptoExplorerService.parseEtherscanResponse(
        '{"status":"1","message":"OK","result":"500000000000000000"}',
        '{"status":"1","result":[{"hash":"0xevmtx","from":"0x1111111111111111111111111111111111111111","to":"0x2222222222222222222222222222222222222222","value":"250000000000000000","timeStamp":"1700000000"}]}',
        chain: 'BNB',
        address: '0x2222222222222222222222222222222222222222',
        walletId: 4,
        inrRate: 50000,
      );
      expect(evm.balance, closeTo(0.5, 0.0001));
      expect(evm.balanceInr, closeTo(25000, 1));
      expect(evm.source, 'etherscan_v2');

      final trx = CryptoExplorerService.parseTronResponse(
        '{"success":true,"data":[{"balance":12500000}]}',
        '{"success":true,"data":[{"txID":"trx1","block_timestamp":1700000000000,"raw_data":{"contract":[{"parameter":{"value":{"amount":2000000,"owner_address":"TA","to_address":"T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb"}}}]}}]}',
        address: 'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
        inrRate: 12,
        source: 'trongrid_keyed',
      );
      expect(trx.balance, closeTo(12.5, 0.0001));
      expect(trx.balanceInr, closeTo(150, 0.1));
      expect(trx.source, 'trongrid_keyed');

      final usdtTrc = CryptoExplorerService.parseTronUsdtResponse(
        '{"success":true,"data":[{"trc20":[{"${CryptoExplorerService.usdtTrc20Contract}":"42500000"}]}]}',
        '{"success":true,"data":[]}',
        address: 'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
        inrRate: 85,
      );
      expect(usdtTrc.balance, closeTo(42.5, 0.0001));
      expect(usdtTrc.unit, 'USDT-TRC20');
      expect(usdtTrc.balanceInr, closeTo(3612.5, 0.1));

      final usdtErc = CryptoExplorerService.parseBlockscoutUsdtResponse(
        '{"items":[{"token":{"address":"${CryptoExplorerService.usdtErc20Contract}"},"value":"10000000"}]}',
        address: '0x2222222222222222222222222222222222222222',
        inrRate: 85,
      );
      expect(usdtErc.balance, closeTo(10.0, 0.0001));
      expect(usdtErc.unit, 'USDT-ERC20');
    });

    test('uses saved API keys for Etherscan and TronGrid inspectWallet calls', () async {
      final mode = await _makeMode(enabled: true);
      final keys = _FakeApiKeyStore({
        'etherscan': 'ETH_TEST_KEY',
        'trongrid': 'TRX_TEST_KEY',
      });
      String? seenEtherscanKey;
      String? seenTronHeader;
      final client = _FakeHttpClient((url, headers) async {
        if (url.host == 'api.etherscan.io') {
          seenEtherscanKey = url.queryParameters['apikey'];
          if (url.queryParameters['action'] == 'balance') {
            return const OnlineHttpResponse(
              statusCode: 200,
              body: '{"status":"1","message":"OK","result":"1000000000000000000"}',
            );
          }
          return const OnlineHttpResponse(statusCode: 200, body: '{"status":"1","result":[]}');
        }
        if (url.host == 'api.trongrid.io') {
          seenTronHeader = headers['TRON-PRO-API-KEY'];
          return const OnlineHttpResponse(
            statusCode: 200,
            body: '{"success":true,"data":[{"balance":5000000}]}',
          );
        }
        if (url.host == 'api.coingecko.com') {
          return const OnlineHttpResponse(
            statusCode: 200,
            body: '{"ethereum":{"inr":250000},"tron":{"inr":12}}',
          );
        }
        return const OnlineHttpResponse(statusCode: 404, body: '{}');
      });

      final service = CryptoExplorerService(client: client, mode: mode, keyStore: keys);
      final ethRes = await service.inspectWallet(
        chain: 'ETH',
        address: '0x2222222222222222222222222222222222222222',
      );
      expect(ethRes, isA<RepoSuccess<CryptoChainSnapshot>>());
      expect(seenEtherscanKey, 'ETH_TEST_KEY');
      expect((ethRes as RepoSuccess<CryptoChainSnapshot>).value.source, 'etherscan_v2');

      final trxRes = await service.inspectWallet(
        chain: 'TRON',
        address: 'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
      );
      expect(trxRes, isA<RepoSuccess<CryptoChainSnapshot>>());
      expect(seenTronHeader, 'TRX_TEST_KEY');
      expect((trxRes as RepoSuccess<CryptoChainSnapshot>).value.source, 'trongrid_keyed');
    });
  });

  group('ProfileEnrichmentService', () {
    test('enriches available identifiers concurrently with source labels', () async {
      final mode = await _makeMode(enabled: true);
      final prefs = await SharedPreferences.getInstance();
      final httpClient = _FakeHttpClient((url, _) async {
        if (url.host == 'ifsc.razorpay.com') {
          return const OnlineHttpResponse(
            statusCode: 200,
            body: '{"BANK":"HDFC Bank","BRANCH":"Saket","CITY":"New Delhi","STATE":"Delhi","IFSC":"HDFC0000123","UPI":true}',
          );
        }
        if (url.host == 'nominatim.openstreetmap.org') {
          return const OnlineHttpResponse(
            statusCode: 200,
            body: '[{"lat":"28.5245","lon":"77.2066","display_name":"Saket, New Delhi"}]',
          );
        }
        if (url.host == 'ipwho.is') {
          return const OnlineHttpResponse(
            statusCode: 200,
            body: '{"ip":"8.8.8.8","success":true,"city":"Delhi","country":"India","connection":{"asn":55836,"isp":"Reliance Jio"}}',
          );
        }
        if (url.host == 'dns.google') {
          return const OnlineHttpResponse(
            statusCode: 200,
            body: '{"Answer":[{"data":"10 mx.example.com."}]}',
          );
        }
        if (url.host == 'api.github.com') {
          return const OnlineHttpResponse(
            statusCode: 200,
            body: '{"login":"rajesh_k","html_url":"https://github.com/rajesh_k","public_repos":1,"followers":2}',
          );
        }
        return const OnlineHttpResponse(statusCode: 404, body: '{}');
      });

      final pinClient = _FakePincodeClient(
        '[{"Status":"Success","Message":"1","PostOffice":[{"Name":"Saket","Description":"","BranchType":"SO","DeliveryStatus":"Delivery","District":"South Delhi","State":"Delhi","Country":"India","Pincode":"110017","Latitude":"28.52","Longitude":"77.21"}]}]',
      );
      final keys = _FakeApiKeyStore();
      final net = NetworkIntelService(client: httpClient, mode: mode);
      final service = ProfileEnrichmentService(
        mode: mode,
        pincode: PincodeService(client: pinClient, preferences: prefs),
        geocoding: GeocodingService(client: httpClient, mode: mode, keyStore: keys),
        ifsc: IfscService(client: httpClient, mode: mode),
        networkIntel: net,
        breach: BreachService(client: httpClient, mode: mode, keyStore: keys, networkIntel: net),
        usernameOsint: UsernameOsintService(client: httpClient, mode: mode, keyStore: keys),
      );

      const detail = RecordDetail({
        'user_uid': '42',
        'pincode': '110017',
        'village_city': 'Saket',
        'state': 'Delhi',
        'ifsc_code': 'HDFC0000123',
        'last_known_ip': '8.8.8.8',
        'primary_email': 'rajesh@example.com',
        'twitter_x_handle': 'rajesh_k',
      });

      final res = await service.enrichRecord(42, detail);
      expect(res, isA<RepoSuccess<ProfileEnrichmentReport>>());
      final report = (res as RepoSuccess<ProfileEnrichmentReport>).value;
      expect(report.hasAnyResult, isTrue);
      expect(report.pincode?.primary?.district, 'South Delhi');
      expect(report.ifsc?.bank, 'HDFC Bank');
      expect(report.geo?.source, 'osm_nominatim');
      expect(report.ipIntel?.isp, 'Reliance Jio');
      expect(report.emailReport?.domainIntel?.hasMx, isTrue);
      expect(report.usernameReport?.confirmedCount, 1);
    });
  });
}
