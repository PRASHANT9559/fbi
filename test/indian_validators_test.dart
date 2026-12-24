import 'package:fbi_intel/data/offline/indian_validators.dart';
import 'package:fbi_intel/models/family.dart';
import 'package:fbi_intel/models/governance.dart';
import 'package:test/test.dart';

void main() {
  group('IndianValidators', () {
    test('accepts a valid PAN', () {
      expect(IndianValidators.validate('pan_number', ' abcde1234f '), isNull);
    });

    test('rejects a malformed PAN', () {
      expect(IndianValidators.validate('pan_number', '123456'), isNotNull);
    });

    test('accepts a valid mobile number', () {
      expect(IndianValidators.validate('primary_mobile', '+91 98765 43210'), isNull);
      expect(IndianValidators.validate('primary_mobile', '9876543210'), isNull);
    });

    test('rejects an invalid mobile number', () {
      expect(IndianValidators.validate('primary_mobile', '1234567890'), isNotNull);
    });

    test('normalizes uppercase-only fields', () {
      expect(IndianValidators.normalize('pan_number', 'abcde1234f'), 'ABCDE1234F');
    });

    test('detects identifier types in a free-text value', () {
      expect(IndianValidators.looksLike('ABCDE1234F'), contains('PAN'));
      expect(IndianValidators.looksLike('9876543210'), contains('Mobile'));
    });

    test('validates a date of birth', () {
      expect(IndianValidators.validate('dob', '1990-01-01'), isNull);
      expect(IndianValidators.validate('dob', '1990-13-01'), isNotNull);
    });
  });

  group('seed data', () {
    test('relation types include the reciprocal pairs', () {
      final codes = relationTypeSeeds.map((item) => item.code).toSet();
      expect(codes, containsAll(<String>['chacha', 'chachi', 'mama', 'mami', 'other']));
      expect(codes.length, relationTypeSeeds.length);
    });

    test('governance specs cover TABLE 14-28', () {
      expect(governanceTableSpecs.length, 15);
      expect(
        governanceTableSpecs.map((spec) => spec.key).toSet(),
        containsAll(<String>['data_sources', 'tags', 'consent_records', 'export_audit']),
      );
    });
  });
}
