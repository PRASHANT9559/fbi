/// Maps an on-device OCR result onto the columns of `indian_user_master`.
///
/// Pure string logic only — no camera, no platform channel, no engine call.
/// Values that cannot be read with certainty (for example a year-only DOB) are
/// left blank instead of being invented; the operator fills them in the form.
library;

import 'package:flutter_ocr_native/flutter_ocr_native.dart';

abstract final class OcrRecordMapper {
  /// Every field the scan form exposes, in display order.
  static const List<String> fields = <String>[
    'full_name',
    'father_name',
    'dob',
    'gender',
    'blood_group',
    'aadhaar_id',
    'pan_number',
    'voter_epic_no',
    'driving_license_no',
    'passport_no',
    'primary_mobile',
    'alt_mobile',
    'primary_email',
    'house_building',
    'street_locality',
    'village_city',
    'district',
    'state',
    'pincode',
  ];

  /// Reads [details] (and the raw OCR text as a fallback) into record fields.
  /// Only non-empty values are returned, so the form is never overwritten with
  /// blank strings.
  static Map<String, String> fromDocument(
    DocumentDetails details,
    String rawText,
  ) {
    final values = <String, String>{};

    void put(String key, String? raw) {
      final value = (raw ?? '').trim();
      if (value.isEmpty || values.containsKey(key)) return;
      values[key] = value;
    }

    put('full_name', details.name);
    put('father_name', details.fatherName);
    put('dob', _normalizeDob(details.dob));
    put('gender', _normalizeGender(details.gender));
    put('blood_group', details.extraFields['Blood Group']);
    put('street_locality', details.address);

    switch (details.docType) {
      case DetectedDocType.aadhaar:
        put('aadhaar_id', _normalizeAadhaar(details.documentNumber));
        break;
      case DetectedDocType.pan:
        put('pan_number', _upper(details.documentNumber));
        break;
      case DetectedDocType.voterId:
        put('voter_epic_no', _upper(details.documentNumber));
        break;
      case DetectedDocType.drivingLicense:
        put('driving_license_no', _upper(details.documentNumber));
        break;
      case DetectedDocType.passport:
        put('passport_no', _upper(details.documentNumber));
        break;
      case DetectedDocType.cheque:
      case DetectedDocType.vehicleReport:
      case DetectedDocType.statementOfAccount:
      case DetectedDocType.loanStatement:
      case DetectedDocType.unknown:
        break;
    }

    // Fallbacks for documents without a structured parser.
    if (details.docType == DetectedDocType.aadhaar ||
        details.docType == DetectedDocType.unknown) {
      put('aadhaar_id', _findAadhaar(rawText));
    }
    if (details.docType == DetectedDocType.pan ||
        details.docType == DetectedDocType.unknown) {
      put('pan_number', _findPan(rawText));
    }

    put('primary_mobile', _findMobile(rawText));
    put('primary_email', _findEmail(rawText));
    put('pincode', _findPincode(details.address ?? ''));
    put('pincode', _findPincode(rawText));

    return values;
  }

  /// Merges [source] into [target] without overwriting a value that is already
  /// present. Used to combine the pages of a multi-page PDF: the first page
  /// that yields a field wins, and later pages fill the blanks.
  static void mergeInto(
    Map<String, String> target,
    Map<String, String> source,
  ) {
    for (final entry in source.entries) {
      final value = entry.value.trim();
      if (value.isEmpty) continue;
      if ((target[entry.key] ?? '').trim().isEmpty) {
        target[entry.key] = value;
      }
    }
  }

  static String _upper(String? raw) => (raw ?? '').trim().toUpperCase();

  static String _normalizeAadhaar(String? raw) {
    final value = (raw ?? '').trim().toUpperCase();
    if (value.isEmpty) return '';
    final compact = value.replaceAll(RegExp(r'[\s-]'), '');
    if (RegExp(r'^[X*]{8}\d{4}$').hasMatch(compact)) {
      return compact.replaceAll('*', 'X');
    }
    return value.replaceAll(RegExp(r'\D'), '');
  }

  /// DD/MM/YYYY and YYYY-MM-DD become the schema's YYYY-MM-DD. Anything less
  /// precise (a bare year, for example) is left blank rather than guessed.
  static String _normalizeDob(String? raw) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) return '';

    final dmy = RegExp(r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})$')
        .firstMatch(value);
    if (dmy != null) {
      final day = dmy.group(1)!.padLeft(2, '0');
      final month = dmy.group(2)!.padLeft(2, '0');
      return '${dmy.group(3)}-$month-$day';
    }

    final ymd = RegExp(r'^(\d{4})[/\-.](\d{1,2})[/\-.](\d{1,2})$')
        .firstMatch(value);
    if (ymd != null) {
      final month = ymd.group(2)!.padLeft(2, '0');
      final day = ymd.group(3)!.padLeft(2, '0');
      return '${ymd.group(1)}-$month-$day';
    }

    return '';
  }

  static String _normalizeGender(String? raw) {
    final value = (raw ?? '').trim().toLowerCase();
    if (value.isEmpty) return '';
    if (value.startsWith('f') ||
        value.contains('female') ||
        value.contains('महिला')) {
      return 'F';
    }
    if (value.startsWith('m') ||
        value.contains('male') ||
        value.contains('पुरुष')) {
      return 'M';
    }
    if (value == 'o' || value.contains('other') || value.contains('trans')) {
      return 'O';
    }
    return '';
  }

  static String? _findAadhaar(String text) {
    final match = RegExp(r'(?:^|[^\d])(\d{4})[\s-]?(\d{4})[\s-]?(\d{4})(?!\d)')
        .firstMatch(text);
    if (match == null) return null;
    return '${match.group(1)}${match.group(2)}${match.group(3)}';
  }

  static String? _findPan(String text) {
    final match = RegExp(r'[A-Z]{5}\d{4}[A-Z]').firstMatch(text.toUpperCase());
    return match?.group(0);
  }

  static String? _findMobile(String text) {
    final match = RegExp(
      r'(?:^|[^\d])(?:\+91[\s-]?|91[\s-]?|0)?([6-9]\d{9})(?!\d)',
    ).firstMatch(text);
    return match?.group(1);
  }

  static String? _findEmail(String text) {
    final match = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}')
        .firstMatch(text);
    return match?.group(0);
  }

  static String? _findPincode(String text) {
    final match = RegExp(r'(?:^|[^\d])([1-9]\d{5})(?!\d)').firstMatch(text);
    return match?.group(1);
  }
}
