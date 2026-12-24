/// Real dossier PDF export.
///
/// Every line in the document comes from [RecordDetail], i.e. from the Rust
/// engine response. Empty columns are omitted instead of being printed as
/// invented values. Export is logged to the local governance audit by the
/// caller.
library;

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../models/record.dart';

Future<Uint8List> buildDossierPdf(
  RecordDetail detail, {
  required int uid,
  String caseName = '',
  String generatedBy = 'local',
}) async {
  final document = pw.Document(
    title: 'FBI dossier $uid',
    author: generatedBy,
    subject: 'Field-Based Intelligence dossier',
    creator: 'FBI Field Intelligence',
  );

  final fields =
      detail.fields.entries
          .where(
            (entry) =>
                entry.key != 'zstd_payload' && entry.value.trim().isNotEmpty,
          )
          .toList()
        ..sort((a, b) => _rank(a.key).compareTo(_rank(b.key)));

  final generatedAt = DateTime.now().toUtc().toIso8601String();

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      header: (context) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 8),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            pw.Text(
              'FBI — FIELD-BASED INTELLIGENCE',
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey800,
              ),
            ),
            pw.Text(
              'CONFIDENTIAL',
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.red700,
              ),
            ),
          ],
        ),
      ),
      footer: (context) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          pw.Text(
            'uid $uid · generated $generatedAt · $generatedBy',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
          pw.Text(
            'page ${context.pageNumber} / ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ],
      ),
      build: (context) => <pw.Widget>[
        pw.SizedBox(height: 6),
        pw.Text(
          detail['full_name'].trim().isEmpty
              ? 'Unnamed record'
              : detail['full_name'],
          style: pw.TextStyle(
            fontSize: 22,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.grey900,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          caseName.trim().isEmpty
              ? 'Dossier uid $uid'
              : 'Dossier uid $uid · case $caseName',
          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 14),
        if (fields.isEmpty)
          pw.Text(
            'No non-empty columns were returned by the engine.',
            style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
          )
        else
          ...fields.map(
            (entry) => pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 4),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.4),
                ),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  pw.SizedBox(
                    width: 150,
                    child: pw.Text(
                      entry.key.replaceAll('_', ' ').toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      entry.value,
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: PdfColors.grey900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        pw.SizedBox(height: 16),
        pw.Container(
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
          ),
          child: pw.Text(
            'Values are reproduced exactly as returned by the offline Rust '
            'engine. Blank or unavailable columns are omitted, never invented. '
            'Handle this document under the applicable data-protection policy.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ),
      ],
    ),
  );

  return document.save();
}

int _rank(String key) {
  const order = <String>[
    'full_name',
    'father_name',
    'mother_name',
    'spouse_name',
    'dob',
    'gender',
    'blood_group',
    'primary_mobile',
    'alt_mobile',
    'primary_email',
    'aadhaar_id',
    'pan_number',
    'voter_epic_no',
    'driving_license_no',
    'passport_no',
    'house_building',
    'street_locality',
    'village_city',
    'district',
    'state',
    'pincode',
  ];
  final index = order.indexOf(key);
  return index < 0 ? order.length + key.hashCode % 1000 : index;
}
