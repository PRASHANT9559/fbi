/// Real CDR / tower-dump CSV import.
///
/// Rows are parsed on-device, mapped only through known header aliases and shown
/// before anything is stored. The Rust engine in this build exposes no CDR
/// import FFI, so the verified rows are staged as an AES-encrypted local draft
/// for review; nothing is presented as if it were written to a shard.
library;

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/cdr_csv_importer.dart';
import 'package:fbi_intel/data/offline/draft_store.dart';
import 'package:fbi_intel/models/cdr.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class CdrAnalysisScreen extends StatefulWidget {
  const CdrAnalysisScreen({super.key, this.onBack, this.onImportCdr});

  final VoidCallback? onBack;
  final VoidCallback? onImportCdr;

  @override
  State<CdrAnalysisScreen> createState() => _CdrAnalysisScreenState();
}

class _CdrAnalysisScreenState extends State<CdrAnalysisScreen> {
  CdrImportReport? _report;
  String? _error;
  String? _status;
  bool _busy = false;
  int? _draftId;

  Future<void> _import() async {
    if (_busy) return;

    PlatformFile? file;
    try {
      file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const <String>['csv', 'txt'],
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not open the file picker: $error');
      return;
    }
    if (file == null) return;

    setState(() {
      _busy = true;
      _error = null;
      _status = null;
      _draftId = null;
    });

    try {
      final bytes = await file.readAsBytes();
      final content = utf8.decode(bytes, allowMalformed: true);
      final report = CdrCsvImporter.parse(content, sourceName: file.name);
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (report.ok) {
          _report = report;
          _status =
              'PARSED ${report.rows.length} ROW(S) · '
              'FROM="${report.fromColumn}" TO="${report.toColumn}"';
        } else {
          _report = null;
          _error = report.error;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not read the file: $error';
      });
    }
  }

  Future<void> _stage() async {
    final report = _report;
    if (report == null || _busy) return;
    setState(() {
      _busy = true;
      _status = 'ENCRYPTING STAGED ROWS...';
      _error = null;
    });
    final result = await DraftStore.instance.save(
      kind: 'cdr_import',
      title: report.sourceName,
      data: <String, dynamic>{
        'source': report.sourceName,
        'mapping': <String, dynamic>{
          'from': report.fromColumn,
          'to': report.toColumn,
          'duration': report.durationColumn,
          'timestamp': report.timestampColumn,
          'type': report.typeColumn,
          'fallback': report.mappingFallback,
        },
        'headers': report.headers,
        'rows': report.rows,
        'imported_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result is RepoSuccess<int>) {
        _draftId = result.value;
        _status = 'STAGED AS ENCRYPTED DRAFT — id ${result.value}';
      } else if (result is RepoFailure<int>) {
        _status = null;
        _error = 'Staging failed: ${result.message}';
      } else {
        _status = null;
        _error = 'Staging failed: local database is not available.';
      }
    });
  }

  void _clear() {
    setState(() {
      _report = null;
      _status = null;
      _error = null;
      _draftId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'CDR / TOWER CSV IMPORT',
              subtitle:
                  'On-device parse · verified mapping · encrypted staging',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: report == null
                      ? 'NO FILE'
                      : '${report.rows.length} ROWS',
                  color: report == null
                      ? FbiColors.textMuted
                      : FbiColors.successGreen,
                  icon: Icons.call,
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: FbiSpacing.spaceMd,
                  vertical: 8,
                ),
                children: <Widget>[
                  TacticalButton(
                    text: 'IMPORT CDR CSV / TOWER DUMP',
                    icon: Icons.file_download,
                    isPrimary: true,
                    expand: true,
                    enabled: !_busy,
                    onClick: _import,
                  ),
                  const SizedBox(height: 10),
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: TacticalLoadingIndicator(label: 'PARSING FILE...'),
                    ),
                  if (_status != null) ...[
                    Text(
                      _status!,
                      style: FbiText.bodyMedium.copyWith(
                        color: FbiColors.accentCyan,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: FbiText.bodyMedium.copyWith(
                        color: FbiColors.alertCrimson,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (report == null)
                    const TacticalCollisionAlert(
                      title: 'No demo numbers',
                      message:
                          'This screen used to show sample contacts. It now shows '
                          'only rows parsed from a file you choose. Import a CSV '
                          'to see real counts and staging controls.',
                      badgeText: 'REAL DATA ONLY',
                      isCrimson: false,
                    )
                  else ...<Widget>[
                    if (report.mappingFallback)
                      const TacticalCollisionAlert(
                        title: 'Column mapping used a fallback',
                        message:
                            'From/To headers were not recognised, so the first two '
                            'columns were used. Verify the preview before staging.',
                        badgeText: 'CHECK MAPPING',
                        isCrimson: true,
                      ),
                    if (report.mappingFallback) const SizedBox(height: 10),
                    _mappingCard(report),
                    const SizedBox(height: 10),
                    _statsCard(report),
                    const SizedBox(height: 10),
                    _previewCard(report),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TacticalButton(
                            text: 'STAGE ENCRYPTED',
                            icon: Icons.lock_outline,
                            enabled: !_busy,
                            onClick: _stage,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TacticalButton(
                            text: 'CLEAR',
                            icon: Icons.close,
                            isPrimary: false,
                            enabled: !_busy,
                            onClick: _clear,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const TacticalCollisionAlert(
                      title: 'Engine import is not exposed',
                      message:
                          'The Rust engine has no CDR import FFI in this build, so '
                          'staged rows are encrypted locally instead of being sent '
                          'to a shard. Review them in Encrypted Drafts.',
                      badgeText: 'STAGED LOCALLY',
                      isCrimson: false,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mappingCard(CdrImportReport report) {
    return TacticalCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'COLUMN MAPPING · ${report.sourceName}',
            style: FbiText.labelLarge.copyWith(color: FbiColors.accentCyan),
          ),
          const SizedBox(height: 6),
          Text(
            'From: ${report.fromColumn}\n'
            'To: ${report.toColumn}\n'
            'Duration: ${report.durationColumn.isEmpty ? '—' : report.durationColumn}\n'
            'Timestamp: ${report.timestampColumn.isEmpty ? '—' : report.timestampColumn}\n'
            'Type: ${report.typeColumn.isEmpty ? '—' : report.typeColumn}',
            style: FbiText.bodySmall.copyWith(color: FbiColors.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _statsCard(CdrImportReport report) {
    final counts = <String, int>{};
    var durationTotal = 0;
    var durationRows = 0;
    for (final row in report.rows) {
      final from = (row[report.fromColumn] ?? '').trim();
      final to = (row[report.toColumn] ?? '').trim();
      if (from.isNotEmpty) counts[from] = (counts[from] ?? 0) + 1;
      if (to.isNotEmpty) counts[to] = (counts[to] ?? 0) + 1;
      if (report.durationColumn.isNotEmpty) {
        final seconds = int.tryParse(
          (row[report.durationColumn] ?? '').replaceAll(RegExp(r'\D'), ''),
        );
        if (seconds != null) {
          durationTotal += seconds;
          durationRows++;
        }
      }
    }
    final top = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return TacticalCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'REAL SUMMARY',
            style: FbiText.labelLarge.copyWith(color: FbiColors.accentCyan),
          ),
          const SizedBox(height: 6),
          Text(
            'Rows: ${report.rows.length} · Unique numbers: ${counts.length} · '
            'Average duration: ${durationRows == 0 ? '—' : '${(durationTotal / durationRows).toStringAsFixed(1)} s'}',
            style: FbiText.bodySmall.copyWith(color: FbiColors.textPrimary),
          ),
          if (top.isNotEmpty) const SizedBox(height: 8),
          for (final entry in top.take(5))
            Text(
              '• ${entry.key}: ${entry.value} interaction(s)',
              style: FbiText.bodySmall.copyWith(color: FbiColors.textPrimary),
            ),
        ],
      ),
    );
  }

  Widget _previewCard(CdrImportReport report) {
    final rows = report.rows.take(25).toList();
    return TacticalCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'PREVIEW · FIRST ${rows.length} OF ${report.rows.length} ROWS',
            style: FbiText.labelLarge.copyWith(color: FbiColors.accentCyan),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 32,
              dataRowMinHeight: 28,
              dataRowMaxHeight: 40,
              columnSpacing: 16,
              columns: <DataColumn>[
                for (final header in report.headers.take(6))
                  DataColumn(
                    label: Text(
                      header,
                      style: FbiText.labelSmall.copyWith(
                        color: FbiColors.textSecondary,
                      ),
                    ),
                  ),
              ],
              rows: <DataRow>[
                for (final row in rows)
                  DataRow(
                    cells: <DataCell>[
                      for (final header in report.headers.take(6))
                        DataCell(
                          Text(
                            row[header] ?? '',
                            style: FbiText.bodySmall.copyWith(
                              color: FbiColors.textPrimary,
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          if (report.headers.length > 6)
            Text(
              '+ ${report.headers.length - 6} more column(s) hidden in preview',
              style: FbiText.labelSmall.copyWith(color: FbiColors.textMuted),
            ),
        ],
      ),
    );
  }
}
