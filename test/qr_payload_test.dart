import 'package:fbi_intel/data/offline/qr_payload.dart';
import 'package:test/test.dart';

void main() {
  group('QrPayload', () {
    test('round-trips a record envelope', () {
      final encoded = QrPayload.encodeRecord(<String, dynamic>{
        'full_name': 'Ramesh Kumar',
        'primary_mobile': '9876543210',
        'pan_number': 'ABCDE1234F',
        'blank': '',
        'missing': null,
      });

      final decoded = QrPayload.decode(encoded);
      expect(decoded.isRecord, isTrue);
      expect(decoded.fields['full_name'], 'Ramesh Kumar');
      expect(decoded.fields['primary_mobile'], '9876543210');
      expect(decoded.fields['pan_number'], 'ABCDE1234F');
      expect(decoded.fields.containsKey('blank'), isFalse);
      expect(decoded.fields.containsKey('missing'), isFalse);
    });

    test('rejects a tampered field', () {
      final encoded = QrPayload.encodeRecord(<String, dynamic>{
        'full_name': 'Ramesh Kumar',
        'primary_mobile': '9876543210',
      });
      final tampered = encoded.replaceFirst('Ramesh Kumar', 'Suresh Kumar');

      final decoded = QrPayload.decode(tampered);
      expect(decoded.isRecord, isFalse);
      expect(decoded.error, contains('checksum'));
    });

    test('round-trips a text envelope', () {
      final decoded = QrPayload.decode(QrPayload.encodeText('Meet at 1800.'));
      expect(decoded.isRecord, isFalse);
      expect(decoded.text, 'Meet at 1800.');
      expect(decoded.error, isNull);
    });

    test('treats plain text QR as unverified text', () {
      final decoded = QrPayload.decode('just some text');
      expect(decoded.isRecord, isFalse);
      expect(decoded.text, 'just some text');
    });

    test('rejects an unsupported version', () {
      final decoded = QrPayload.decode('{"v":2,"t":"text","d":"x","h":"y"}');
      expect(decoded.error, contains('version'));
    });
  });
}
