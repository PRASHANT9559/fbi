/// QR payload codec for air-gapped record exchange.
///
/// The envelope is small enough for one QR code and self-verifying:
///
/// ```json
/// {"v":1,"t":"record","d":{"full_name":"..."},"h":"<sha256 of canonical d>"}
/// ```
///
/// The hash detects a corrupted or edited payload; it is integrity, not
/// encryption. Keep using the encrypted-draft store when confidentiality is
/// required.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../models/qr.dart';

abstract final class QrPayload {
  static const int version = 1;

  static String encodeRecord(Map<String, dynamic> record) {
    final fields = <String, String>{};
    record.forEach((key, value) {
      if (value == null) return;
      final text = value.toString();
      if (text.trim().isEmpty) return;
      fields[key] = text;
    });
    final canonical = _canonical(fields);
    final digest = sha256.convert(utf8.encode(canonical)).toString();
    return jsonEncode(<String, dynamic>{
      'v': version,
      't': 'record',
      'd': jsonDecode(canonical),
      'h': digest,
    });
  }

  static String encodeText(String text) {
    final digest = sha256.convert(utf8.encode(text)).toString();
    return jsonEncode(<String, dynamic>{
      'v': version,
      't': 'text',
      'd': text,
      'h': digest,
    });
  }

  static QrImport decode(String raw) {
    final value = raw.trim();
    if (value.isEmpty) {
      return const QrImport(kind: 'text', error: 'Empty QR payload');
    }

    Object? decoded;
    try {
      decoded = jsonDecode(value);
    } catch (_) {
      return QrImport(kind: 'text', text: value);
    }

    if (decoded is! Map<String, dynamic>) {
      return QrImport(kind: 'text', text: value);
    }
    if (decoded['v'] != version) {
      return const QrImport(kind: 'text', error: 'Unsupported QR version');
    }

    final type = decoded['t']?.toString() ?? '';
    final data = decoded['d'];
    final expected = decoded['h']?.toString() ?? '';

    if (type == 'text') {
      final text = data?.toString() ?? '';
      final digest = sha256.convert(utf8.encode(text)).toString();
      if (!_constantTimeEquals(digest, expected)) {
        return const QrImport(kind: 'text', error: 'QR checksum did not match');
      }
      return QrImport(kind: 'text', text: text);
    }

    if (type != 'record' || data is! Map) {
      return const QrImport(kind: 'text', error: 'Unknown QR payload type');
    }

    final fields = <String, String>{};
    data.forEach((key, value) {
      if (value == null) return;
      final text = value.toString();
      if (text.trim().isEmpty) return;
      fields[key.toString()] = text;
    });
    final canonical = _canonical(fields);
    final digest = sha256.convert(utf8.encode(canonical)).toString();
    if (!_constantTimeEquals(digest, expected)) {
      return const QrImport(kind: 'text', error: 'QR checksum did not match');
    }
    if (fields.isEmpty) {
      return const QrImport(kind: 'text', error: 'QR record is empty');
    }
    return QrImport(kind: 'record', fields: fields);
  }

  static String _canonical(Map<String, String> fields) {
    final keys = fields.keys.toList()..sort();
    return jsonEncode(<String, String>{
      for (final key in keys) key: fields[key]!,
    });
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
