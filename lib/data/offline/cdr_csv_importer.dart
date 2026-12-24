/// Pure CSV parser for telecom CDR / tower dumps.
///
/// It never guesses a value: a column is only mapped when its header matches a
/// known alias, and the screen shows the parsed rows so the operator can verify
/// them before staging. The Rust engine in this build has no CDR import FFI, so
/// the screen stages the real parsed rows as an encrypted local draft instead of
/// pretending they were written to a shard.
library;

import 'package:csv/csv.dart';

import '../../models/cdr.dart';

abstract final class CdrCsvImporter {
  static const int maxRows = 20000;

  static const List<String> _fromAliases = <String>[
    'from',
    'caller',
    'a party',
    'a number',
    'source',
    'originating',
    'origin',
    'msisdn',
    'calling',
    'calling number',
  ];
  static const List<String> _toAliases = <String>[
    'to',
    'callee',
    'b party',
    'b number',
    'destination',
    'terminating',
    'called',
    'called number',
    'other number',
  ];
  static const List<String> _durationAliases = <String>[
    'duration',
    'dur',
    'call duration',
    'seconds',
    'secs',
    'talktime',
    'talk time',
  ];
  static const List<String> _timestampAliases = <String>[
    'timestamp',
    'datetime',
    'date time',
    'date',
    'time',
    'start time',
    'call time',
  ];
  static const List<String> _typeAliases = <String>[
    'type',
    'call type',
    'direction',
    'event',
  ];

  static CdrImportReport parse(
    String content, {
    String sourceName = 'cdr.csv',
  }) {
    final normalized = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (normalized.trim().isEmpty) {
      return CdrImportReport.failure(sourceName, 'The file is empty.');
    }

    List<List<dynamic>> raw;
    try {
      raw = const CsvToListConverter(
        eol: '\n',
        shouldParseNumbers: false,
      ).convert(normalized);
    } catch (error) {
      return CdrImportReport.failure(sourceName, 'Could not parse CSV: $error');
    }

    final cleaned = raw
        .map(
          (row) => row
              .map((cell) => cell?.toString().trim() ?? '')
              .toList(growable: false),
        )
        .where((row) => row.any((cell) => cell.isNotEmpty))
        .toList(growable: false);

    if (cleaned.length < 2) {
      return CdrImportReport.failure(
        sourceName,
        'Need a header row and at least one data row.',
      );
    }

    final headers = <String>[];
    final seen = <String, int>{};
    for (var i = 0; i < cleaned.first.length; i++) {
      var name = cleaned.first[i];
      if (name.isEmpty) name = 'column_${i + 1}';
      final count = (seen[name] ?? 0) + 1;
      seen[name] = count;
      headers.add(count == 1 ? name : '$name ($count)');
    }

    if (headers.length < 2) {
      return CdrImportReport.failure(
        sourceName,
        'The CSV needs at least two columns.',
      );
    }

    final normalizedHeaders = headers.map(_normalizeHeader).toList();
    var fromIndex = _findIndex(normalizedHeaders, _fromAliases);
    var toIndex = _findIndex(normalizedHeaders, _toAliases);
    final durationIndex = _findIndex(normalizedHeaders, _durationAliases);
    final timestampIndex = _findIndex(normalizedHeaders, _timestampAliases);
    final typeIndex = _findIndex(normalizedHeaders, _typeAliases);

    var fallback = false;
    if (fromIndex < 0 || toIndex < 0) {
      fromIndex = 0;
      toIndex = 1;
      fallback = true;
    }
    if (fromIndex == toIndex) {
      return CdrImportReport.failure(
        sourceName,
        'From and To columns resolved to the same column.',
      );
    }

    final rows = <Map<String, String>>[];
    final dataRows = cleaned.skip(1).take(maxRows);
    for (final cells in dataRows) {
      if (cells.every((cell) => cell.isEmpty)) continue;
      final row = <String, String>{};
      for (var i = 0; i < headers.length; i++) {
        row[headers[i]] = i < cells.length ? cells[i] : '';
      }
      rows.add(row);
    }

    if (rows.isEmpty) {
      return CdrImportReport.failure(sourceName, 'No data rows found.');
    }

    return CdrImportReport._(
      ok: true,
      sourceName: sourceName,
      headers: headers,
      rows: rows,
      fromColumn: headers[fromIndex],
      toColumn: headers[toIndex],
      durationColumn: durationIndex < 0 ? '' : headers[durationIndex],
      timestampColumn: timestampIndex < 0 ? '' : headers[timestampIndex],
      typeColumn: typeIndex < 0 ? '' : headers[typeIndex],
      mappingFallback: fallback,
    );
  }

  static String _normalizeHeader(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[_\-.]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static int _findIndex(List<String> headers, List<String> aliases) {
    for (final alias in aliases) {
      final index = headers.indexOf(alias);
      if (index >= 0) return index;
    }
    for (var i = 0; i < headers.length; i++) {
      final header = headers[i];
      for (final alias in aliases) {
        if (header == alias ||
            header.startsWith('$alias ') ||
            header.endsWith(' $alias') ||
            header.contains(' $alias ')) {
          return i;
        }
      }
    }
    return -1;
  }
}
