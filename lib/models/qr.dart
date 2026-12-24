/// Result of decoding and verifying a QR payload.
///
/// A verified record envelope has `kind == 'record'` and no error. The checksum
/// proves integrity, not encryption or identity.
library;

class QrImport {
  const QrImport({
    required this.kind,
    this.fields = const <String, String>{},
    this.text = '',
    this.error,
  });

  /// `record` for a verified record envelope, `text` for any other QR content.
  final String kind;
  final Map<String, String> fields;
  final String text;
  final String? error;

  bool get isRecord => kind == 'record' && error == null;
}
