import 'package:fbi_intel/data/offline/duplicate_guard.dart';
import 'package:test/test.dart';

void main() {
  group('DuplicateGuard.searchTerms', () {
    test('reduces mobile numbers to their last ten digits', () {
      final terms = DuplicateGuard.searchTerms(<String, dynamic>{
        'primary_mobile': '+91 98765 43210',
        'alt_mobile': '0091-91234-56789',
      });
      expect(terms, contains('9876543210'));
      expect(terms, contains('9123456789'));
    });

    test('lower-cases PAN and email, strips Aadhaar spacing', () {
      final terms = DuplicateGuard.searchTerms(<String, dynamic>{
        'pan_number': 'abcde1234f',
        'primary_email': 'Ramesh@Example.COM',
        'aadhaar_id': '1234 5678 9012',
      });
      expect(terms, contains('abcde1234f'));
      expect(terms, contains('ramesh@example.com'));
      expect(terms, contains('123456789012'));
    });

    test('ignores blanks and duplicates', () {
      final terms = DuplicateGuard.searchTerms(<String, dynamic>{
        'primary_mobile': '9876543210',
        'alt_mobile': '98765 43210',
        'pan_number': '',
        'primary_email': null,
      });
      expect(terms, <String>['9876543210']);
    });

    test('returns no terms for an empty payload', () {
      expect(DuplicateGuard.searchTerms(<String, dynamic>{}), isEmpty);
    });
  });
}
