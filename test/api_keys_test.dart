import 'package:fbi_intel/data/online/api_key_store.dart';
import 'package:fbi_intel/data/online/provider_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiProvider catalogue', () {
    test('ids and key names are unique where a key is required', () {
      final ids = apiProviders.map((p) => p.id).toList();
      expect(ids.toSet().length, ids.length);
      final keyNames = apiProviders
          .where((p) => p.needsKey)
          .map((p) => p.keyName)
          .toList();
      expect(keyNames.toSet().length, keyNames.length);
    });

    test('free public providers and ready keyed adapters are marked available', () {
      final wired = apiProviders.where((p) => p.available).map((p) => p.id).toList();
      expect(
        wired,
        containsAll([
          'postal_pincode',
          'razorpay_ifsc',
          'osm_nominatim',
          'ip_dns_osint',
          'public_username_osint',
          'pwned_passwords',
          'crypto_explorers',
          'hibp',
          'google_maps',
          'x_api',
          'etherscan',
          'trongrid',
        ]),
      );
    });

    test('restricted telecom/bank/govt providers remain UI-only until licensed', () {
      for (final id in ['telecom_api', 'gstin_api', 'identity_api', 'upi_psp_api']) {
        expect(providerById(id)?.available, isFalse);
      }
    });

    test('offline ML and public APIs do not ask for a key', () {
      final keyless = apiProviders.where((p) => !p.needsKey).map((p) => p.id).toList();
      expect(
        keyless,
        containsAll([
          'postal_pincode',
          'razorpay_ifsc',
          'osm_nominatim',
          'ip_dns_osint',
          'public_username_osint',
          'pwned_passwords',
          'crypto_explorers',
          'face_ml',
          'ocr_ml',
        ]),
      );
    });

    test('provider lookup works by id', () {
      expect(providerById('hibp')?.label, 'Have I Been Pwned (v3)');
      expect(providerById('razorpay_ifsc')?.needsKey, isFalse);
      expect(providerById('missing'), isNull);
    });
  });

  group('ApiKeyStore.mask', () {
    test('never shows the full key', () {
      final masked = ApiKeyStore.mask('sk_live_1234567890abcdef7f3a');
      expect(masked, isNot(contains('1234567890abcdef')));
      expect(masked, endsWith('7f3a'));
      expect(masked, contains('••••'));
    });

    test('handles empty and short values', () {
      expect(ApiKeyStore.mask(''), '');
      expect(ApiKeyStore.mask('abc'), '••••');
    });
  });
}
