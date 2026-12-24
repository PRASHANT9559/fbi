import 'package:fbi_intel/data/offline/cdr_csv_importer.dart';
import 'package:test/test.dart';

void main() {
  group('CdrCsvImporter', () {
    test('parses a real CDR header with aliases', () {
      const csv =
          'Calling Number,Called Number,Duration,Timestamp,Type\n'
          '9876543210,9123456780,42,2026-01-01T10:00:00,OUT\n'
          '9876543210,9000000001,7,2026-01-01T10:05:00,OUT\n';

      final report = CdrCsvImporter.parse(csv, sourceName: 'cdr.csv');
      expect(report.ok, isTrue);
      expect(report.rows.length, 2);
      expect(report.fromColumn, 'Calling Number');
      expect(report.toColumn, 'Called Number');
      expect(report.durationColumn, 'Duration');
      expect(report.timestampColumn, 'Timestamp');
      expect(report.typeColumn, 'Type');
      expect(report.mappingFallback, isFalse);
      expect(report.rows.first['Called Number'], '9123456780');
    });

    test('falls back to the first two columns and flags it', () {
      const csv = 'Alpha,Beta,Gamma\n1,2,3\n';
      final report = CdrCsvImporter.parse(csv);
      expect(report.ok, isTrue);
      expect(report.mappingFallback, isTrue);
      expect(report.fromColumn, 'Alpha');
      expect(report.toColumn, 'Beta');
    });

    test('normalizes headers with underscores and duplicates', () {
      const csv =
          'from_number,to_number,from_number\n'
          '1,2,3\n';
      final report = CdrCsvImporter.parse(csv);
      expect(report.ok, isTrue);
      expect(report.headers, <String>[
        'from_number',
        'to_number',
        'from_number (2)',
      ]);
      expect(report.fromColumn, 'from_number');
      expect(report.toColumn, 'to_number');
    });

    test('rejects an empty file', () {
      final report = CdrCsvImporter.parse('   ');
      expect(report.ok, isFalse);
      expect(report.error, contains('empty'));
    });

    test('rejects a single-column CSV', () {
      final report = CdrCsvImporter.parse('only\nvalues\n');
      expect(report.ok, isFalse);
      expect(report.error, contains('two columns'));
    });
  });
}
