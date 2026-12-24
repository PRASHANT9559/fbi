import 'package:fbi_intel/data/offline/ocr_record_mapper.dart';
import 'package:flutter_ocr_native/flutter_ocr_native.dart';
import 'package:test/test.dart';

void main() {
  group('OcrRecordMapper', () {
    test('maps an Aadhaar card onto record columns', () {
      final values = OcrRecordMapper.fromDocument(
        const DocumentDetails(
          docType: DetectedDocType.aadhaar,
          documentNumber: '1234 5678 9012',
          name: 'Ramesh Kumar',
          fatherName: 'Suresh Kumar',
          dob: '12/08/1990',
          gender: 'Male',
          address: '12 MG Road, Delhi 110001',
        ),
        'Aadhaar 1234 5678 9012\nMobile 9876543210\nramesh@example.com',
      );

      expect(values['full_name'], 'Ramesh Kumar');
      expect(values['father_name'], 'Suresh Kumar');
      expect(values['dob'], '1990-08-12');
      expect(values['gender'], 'M');
      expect(values['aadhaar_id'], '123456789012');
      expect(values['pincode'], '110001');
      expect(values['primary_mobile'], '9876543210');
      expect(values['primary_email'], 'ramesh@example.com');
    });

    test('uppercases a PAN and keeps an ISO date', () {
      final values = OcrRecordMapper.fromDocument(
        const DocumentDetails(
          docType: DetectedDocType.pan,
          documentNumber: 'abcde1234f',
          dob: '1990-02-03',
        ),
        'PAN ABCDE1234F',
      );

      expect(values['pan_number'], 'ABCDE1234F');
      expect(values['dob'], '1990-02-03');
    });

    test('never invents a date from a bare year', () {
      final values = OcrRecordMapper.fromDocument(
        const DocumentDetails(docType: DetectedDocType.aadhaar, dob: '1990'),
        'DOB 1990',
      );

      expect(values.containsKey('dob'), isFalse);
    });

    test('sniffs identifiers from an unknown document', () {
      final values = OcrRecordMapper.fromDocument(
        const DocumentDetails(docType: DetectedDocType.unknown),
        'Aadhaar 9876 5432 1098\nMobile: +91 9123456789',
      );

      expect(values['aadhaar_id'], '987654321098');
      expect(values['primary_mobile'], '9123456789');
    });

    test('compacts a masked Aadhaar and normalises gender', () {
      final values = OcrRecordMapper.fromDocument(
        const DocumentDetails(
          docType: DetectedDocType.aadhaar,
          documentNumber: 'XXXX XXXX 1234',
          gender: 'FEMALE',
        ),
        '',
      );

      expect(values['aadhaar_id'], 'XXXXXXXX1234');
      expect(values['gender'], 'F');
    });

    test('merges multi-page results with first non-empty value winning', () {
      final merged = <String, String>{'full_name': 'Ramesh Kumar'};
      OcrRecordMapper.mergeInto(merged, <String, String>{
        'full_name': 'Wrong Name',
        'pan_number': 'ABCDE1234F',
        'primary_mobile': '',
      });
      OcrRecordMapper.mergeInto(merged, <String, String>{
        'pan_number': 'ZZZZZ9999Z',
        'primary_mobile': '9876543210',
      });

      expect(merged['full_name'], 'Ramesh Kumar');
      expect(merged['pan_number'], 'ABCDE1234F');
      expect(merged['primary_mobile'], '9876543210');
    });
  });
}
