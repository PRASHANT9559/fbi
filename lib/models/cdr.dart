/// Verified result of parsing a CDR / tower CSV on-device.
///
/// The screen previews these rows before staging them as an encrypted draft.
/// No value is guessed: `mappingFallback` is set when header aliases failed.
library;

class CdrImportReport {
  const CdrImportReport._({
    required this.ok,
    required this.sourceName,
    required this.headers,
    required this.rows,
    required this.fromColumn,
    required this.toColumn,
    required this.durationColumn,
    required this.timestampColumn,
    required this.typeColumn,
    required this.mappingFallback,
    this.error,
  });

  final bool ok;
  final String sourceName;
  final List<String> headers;
  final List<Map<String, String>> rows;
  final String fromColumn;
  final String toColumn;
  final String durationColumn;
  final String timestampColumn;
  final String typeColumn;

  /// True when from/to had to be taken from the first two columns because the
  /// headers did not match a known alias. The UI must surface this.
  final bool mappingFallback;
  final String? error;

  factory CdrImportReport.failure(String sourceName, String error) {
    return CdrImportReport._(
      ok: false,
      sourceName: sourceName,
      headers: const <String>[],
      rows: const <Map<String, String>>[],
      fromColumn: '',
      toColumn: '',
      durationColumn: '',
      timestampColumn: '',
      typeColumn: '',
      mappingFallback: false,
      error: error,
    );
  }
}
