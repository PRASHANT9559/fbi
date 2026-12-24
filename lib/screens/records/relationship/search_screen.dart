/// Port of the Kotlin `SearchScreen`. Every row comes from the Rust engine;
/// unavailable / failed calls are shown as errors, never as fake records.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/fbi_repository.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/app_icons.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    this.onResultClick,
    this.onScanRecord,
    this.onBatchSearch,
    this.onReverseSearch,
    this.onOnlineOsint,
    this.onGraphView,
    this.onPinToCase,
  });

  final ValueChanged<RecordSummary>? onResultClick;
  final VoidCallback? onScanRecord;
  final VoidCallback? onBatchSearch;
  final VoidCallback? onReverseSearch;
  final VoidCallback? onOnlineOsint;
  final ValueChanged<RecordSummary>? onGraphView;
  final ValueChanged<RecordSummary>? onPinToCase;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _queryController = TextEditingController();
  List<RecordSummary> _results = const [];
  String? _error;
  bool _loading = false;
  bool _searched = false;
  String _filter = 'ALL';

  @override
  void initState() {
    super.initState();
    if (!FbiRepository.ready()) {
      _error = 'DATA UNAVAILABLE — configure the real shard path first';
    }
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  List<RecordSummary> get _visibleResults {
    switch (_filter) {
      case 'MOBILE':
        return _results.where((row) => row.mobile.trim().isNotEmpty).toList();
      case 'PAN':
        return _results.where((row) => row.pan.trim().isNotEmpty).toList();
      case 'NAME':
        return _results.where((row) => row.name.trim().isNotEmpty).toList();
      default:
        return _results;
    }
  }

  Future<void> _search() async {
    final query = _queryController.text.trim();
    if (query.isEmpty) {
      setState(() => _error = 'Enter a query');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await FbiRepository.search(query, limit: 50);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result is RepoSuccess<List<RecordSummary>>) {
        _results = result.value;
        _searched = true;
        _error = null;
      } else if (result is RepoFailure<List<RecordSummary>>) {
        _error = result.message;
      } else {
        _error = 'DATA UNAVAILABLE — engine not initialised';
      }
    });
  }

  Widget _textAction(String label, RecordSummary row, VoidCallback action) {
    return TextButton(
      onPressed: action,
      child: Text(label, style: const TextStyle(color: Color(0xFF80DEEA))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = FbiRepository.ready();
    final visible = _visibleResults;

    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TacticalHeader(
                title: 'FIELD INTELLIGENCE SEARCH',
                subtitle: 'Real SQLite shards · word FTS5 + fuzzy',
                actions: [
                  TacticalBadge(
                    text: ready ? 'ENGINE READY' : 'DATA UNAVAILABLE',
                    color: ready ? FbiColors.successGreen : FbiColors.alertCrimson,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _queryController,
                style: FbiText.bodyLarge,
                decoration: InputDecoration(
                  labelText: 'Mobile number, name or identifier',
                  labelStyle: FbiText.bodyMedium,
                  border: const OutlineInputBorder(),
                  enabledBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: FbiColors.surfaceHighlight),
                  ),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.all(12),
                    child: SvgIcon(name: AppIcons.search, size: 20),
                  ),
                ),
                onSubmitted: (_) => _search(),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                crossAxisSpacing: 8,
                alignment: WrapAlignment.start,
                children: [
                  TacticalButton(text: 'Search real records', onClick: _search),
                  TacticalButton(
                    text: 'Scan & Add',
                    icon: Icons.document_scanner,
                    onClick: () => widget.onScanRecord?.call(),
                  ),
                  TacticalButton(
                    text: 'Batch',
                    isPrimary: false,
                    onClick: () => widget.onBatchSearch?.call(),
                  ),
                  TacticalButton(
                    text: 'Reverse',
                    isPrimary: false,
                    onClick: () => widget.onReverseSearch?.call(),
                  ),
                  TacticalButton(
                    text: 'Online OSINT',
                    icon: Icons.public,
                    isPrimary: false,
                    onClick: () => widget.onOnlineOsint?.call(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    const SvgIcon(name: AppIcons.filter, size: 20),
                    const SizedBox(width: 6),
                    for (final value in ['ALL', 'MOBILE', 'PAN', 'NAME']) ...[
                      TacticalChip(
                        text: value,
                        isSelected: _filter == value,
                        onClick: () => setState(() => _filter = value),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _buildResults(visible),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResults(List<RecordSummary> visible) {
    if (_loading) {
      return const Center(child: TacticalLoadingIndicator(label: 'SEARCHING SHARDS...'));
    }
    if (_error != null) {
      return SingleChildScrollView(
        child: Text(_error!, style: FbiText.bodyLarge.copyWith(color: FbiColors.alertCrimson)),
      );
    }
    if (_searched && visible.isEmpty) {
      return SingleChildScrollView(
        child: Text(
          _results.isEmpty
              ? 'No matching records in the connected shards.'
              : 'No rows match the $_filter filter.',
          style: FbiText.bodyMedium.copyWith(color: FbiColors.textSecondary),
        ),
      );
    }
    if (visible.isEmpty) {
      return const SizedBox.shrink();
    }
    return ListView.builder(
      itemCount: visible.length,
      itemBuilder: (context, index) {
        final row = visible[index];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: TacticalCard(
            onClick: () => widget.onResultClick?.call(row),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.name.trim().isEmpty ? 'Unnamed record' : row.name,
                  style: FbiText.titleMedium,
                ),
                const SizedBox(height: 2),
                Text('UID: ${row.uid}   Mobile: ${row.mobile}', style: FbiText.bodyMedium),
                Text('${row.city}, ${row.state}', style: FbiText.bodyMedium),
                if (row.pan.trim().isNotEmpty)
                  Text('PAN: ${row.pan}', style: FbiText.bodyMedium),
                Row(
                  children: [
                    _textAction('Graph', row, () {
                      final handler = widget.onGraphView ?? widget.onResultClick;
                      handler?.call(row);
                    }),
                    _textAction('Pin to case', row, () {
                      widget.onPinToCase?.call(row);
                    }),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
