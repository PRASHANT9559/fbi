/// Review and release encrypted local drafts.
///
/// Drafts are decrypted only in memory on this screen. A scanned record can be
/// written to the real shards once the Rust engine is connected; voice notes and
/// staged CDR imports stay local until the operator acts on them.
library;

import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/draft_store.dart';
import 'package:fbi_intel/data/offline/fbi_repository.dart';
import 'package:fbi_intel/models/draft.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class DraftsScreen extends StatefulWidget {
  const DraftsScreen({super.key, this.onBack, this.onOpenRecord});

  final VoidCallback? onBack;
  final ValueChanged<int>? onOpenRecord;

  @override
  State<DraftsScreen> createState() => _DraftsScreenState();
}

class _DraftsScreenState extends State<DraftsScreen> {
  static const Set<String> _recordKinds = <String>{
    'record_scan',
    'pdf_scan',
    'qr_import',
    'record',
  };

  List<DraftSummary> _drafts = const <DraftSummary>[];
  DraftSummary? _selected;
  Map<String, dynamic>? _data;
  String? _error;
  String? _status;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await DraftStore.instance.list();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result is RepoSuccess<List<DraftSummary>>) {
        _drafts = result.value;
      } else if (result is RepoFailure<List<DraftSummary>>) {
        _error = result.message;
      } else {
        _error = 'Local database is not available.';
      }
    });
  }

  Future<void> _open(DraftSummary summary) async {
    setState(() {
      _selected = summary;
      _data = null;
      _status = null;
      _error = null;
      _busy = true;
    });
    final result = await DraftStore.instance.read(summary.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result is RepoSuccess<Map<String, dynamic>>) {
        _data = result.value;
      } else if (result is RepoFailure<Map<String, dynamic>>) {
        _error = result.message;
      } else {
        _error = 'Could not decrypt this draft.';
      }
    });
  }

  Future<void> _delete(DraftSummary summary) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: FbiColors.surfacePrimary,
        title: Text('Delete draft?', style: FbiText.titleMedium),
        content: Text(
          'Delete "${summary.title}" permanently? The encrypted bytes will be '
          'removed from this device.',
          style: FbiText.bodyMedium,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('DELETE'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final result = await DraftStore.instance.delete(summary.id);
    if (!mounted) return;
    if (result is RepoSuccess<bool>) {
      if (_selected?.id == summary.id) {
        setState(() {
          _selected = null;
          _data = null;
        });
      }
      await _load();
    } else if (result is RepoFailure<bool>) {
      setState(() => _error = result.message);
    }
  }

  Future<void> _saveToShard() async {
    final data = _data;
    if (data == null || _busy) return;
    if (!FbiRepository.ready()) {
      setState(() => _error = 'Connect the real shards before saving.');
      return;
    }
    setState(() {
      _busy = true;
      _status = 'SAVING TO REAL SHARD...';
      _error = null;
    });
    final result = await FbiRepository.save(Map<String, dynamic>.from(data));
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result is RepoSuccess<int>) {
        _status = 'SAVED — uid ${result.value}';
      } else if (result is RepoFailure<int>) {
        _status = null;
        _error = 'Save failed: ${result.message}';
      } else {
        _status = null;
        _error = 'Save failed: engine not initialised.';
      }
    });
  }

  bool _isRecord(DraftSummary? summary) =>
      summary != null && _recordKinds.contains(summary.kind);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'ENCRYPTED DRAFTS',
              subtitle: 'AES-256-CBC + HMAC-SHA256 · local only',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: '${_drafts.length} DRAFT(S)',
                  color: FbiColors.accentCyan,
                  icon: Icons.lock_outline,
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(FbiSpacing.spaceMd),
                children: [
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: TacticalLoadingIndicator(
                        label: 'DECRYPTING DRAFT INDEX...',
                      ),
                    ),
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: FbiText.bodyMedium.copyWith(
                        color: FbiColors.alertCrimson,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (!_loading && _drafts.isEmpty)
                    Text(
                      'No drafts yet. Scans, PDF pages, voice notes and staged '
                      'CDR imports can be kept here while the engine is offline.',
                      style: FbiText.bodyMedium.copyWith(
                        color: FbiColors.textSecondary,
                      ),
                    ),
                  for (final draft in _drafts) ...[
                    TacticalCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  draft.title,
                                  style: FbiText.bodyLarge.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              TacticalBadge(
                                text: draft.kind
                                    .replaceAll('_', ' ')
                                    .toUpperCase(),
                                color: FbiColors.accentCyan,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'id ${draft.id} · ${draft.createdAt}',
                            style: FbiText.labelSmall.copyWith(
                              color: FbiColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TacticalButton(
                                  text: 'OPEN',
                                  isPrimary: false,
                                  onClick: () => _open(draft),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TacticalButton(
                                  text: 'DELETE',
                                  isPrimary: false,
                                  isDanger: true,
                                  onClick: () => _delete(draft),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (_selected != null) ...[
                    const SizedBox(height: 6),
                    _selectedCard(),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _selectedCard() {
    final summary = _selected!;
    final data = _data;
    final isRecord = _isRecord(summary);
    return TacticalCard(
      borderColor: FbiColors.accentCyan,
      padding: const EdgeInsets.all(FbiSpacing.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DRAFT ${summary.id} · ${summary.title}',
            style: FbiText.labelLarge.copyWith(color: FbiColors.accentCyan),
          ),
          const SizedBox(height: 8),
          if (_busy)
            const TacticalLoadingIndicator(label: 'DECRYPTING...')
          else if (data == null)
            Text(
              'Nothing to display.',
              style: FbiText.bodyMedium.copyWith(
                color: FbiColors.textSecondary,
              ),
            )
          else if (isRecord) ...[
            for (final entry in data.entries) ...[
              Text(
                entry.key.replaceAll('_', ' '),
                style: FbiText.labelSmall.copyWith(
                  color: FbiColors.textSecondary,
                ),
              ),
              Text(entry.value?.toString() ?? '', style: FbiText.bodyMedium),
              const SizedBox(height: 6),
            ],
            const SizedBox(height: 6),
            TacticalButton(
              text: 'SAVE TO REAL SHARD',
              icon: Icons.save_alt,
              expand: true,
              enabled: FbiRepository.ready() && !_busy,
              onClick: _saveToShard,
            ),
          ] else if (data['text'] != null) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: SingleChildScrollView(
                child: SelectableText(
                  data['text'].toString(),
                  style: FbiText.bodyMedium,
                ),
              ),
            ),
          ] else
            SelectableText(
              const JsonEncoder.withIndent('  ').convert(data),
              style: FbiText.bodySmall.copyWith(
                fontFamily: 'monospace',
                color: FbiColors.textPrimary,
              ),
            ),
          if (_status != null) ...[
            const SizedBox(height: 8),
            Text(
              _status!,
              style: FbiText.bodyMedium.copyWith(color: FbiColors.accentCyan),
            ),
          ],
        ],
      ),
    );
  }
}
