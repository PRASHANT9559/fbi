/// Reusable CRUD screen for any `ExtensionDomain` (Privacy, Evidence, RBAC,
/// Data Quality, Import Pipeline, Backup & Recovery, or Core Hardening).
/// Backed by `fbi_local.db` via `ExtensionRepository`.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/extension_repository.dart';
import 'package:fbi_intel/data/offline/indian_validators.dart';
import 'package:fbi_intel/data/offline/local_database.dart';
import 'package:fbi_intel/models/governance.dart';
import 'package:fbi_intel/models/schema_extensions.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

class SchemaDomainScreen extends StatefulWidget {
  const SchemaDomainScreen({
    super.key,
    required this.domain,
    this.initialTableKey,
    this.onBack,
    this.repository,
  });

  final ExtensionDomain domain;
  final String? initialTableKey;
  final VoidCallback? onBack;
  final ExtensionRepository? repository;

  @override
  State<SchemaDomainScreen> createState() => _SchemaDomainScreenState();
}

class _SchemaDomainScreenState extends State<SchemaDomainScreen> {
  late final ExtensionRepository _repo;
  late String _selectedKey;
  List<GovRow> _rows = const [];
  final Map<String, String> _form = {};
  final Map<String, TextEditingController> _controllers = {};
  String? _error;
  String? _status;

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? LocalDatabase.extensions();
    _selectedKey = widget.initialTableKey ??
        (widget.domain.tables.isNotEmpty ? widget.domain.tables.first.key : '');
    _loadRows();
  }

  @override
  void didUpdateWidget(covariant SchemaDomainScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.domain.id != widget.domain.id) {
      _selectedKey = widget.initialTableKey ??
          (widget.domain.tables.isNotEmpty ? widget.domain.tables.first.key : '');
      _clearForm();
      _loadRows();
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _clearForm() {
    _form.clear();
    for (final controller in _controllers.values) {
      controller.clear();
    }
    _error = null;
    _status = null;
  }

  TableSpec? get _selectedSpec {
    for (final spec in widget.domain.tables) {
      if (spec.key == _selectedKey) return spec;
    }
    return widget.domain.tables.isEmpty ? null : widget.domain.tables.first;
  }

  Future<void> _loadRows() async {
    if (_selectedKey.isEmpty) return;
    final rows = await _repo.rows(_selectedKey);
    if (!mounted) return;
    setState(() => _rows = rows);
  }

  void _setField(String name, String value) {
    setState(() {
      _form[name] = value;
      _error = null;
      _status = null;
    });
  }

  TextEditingController _controllerFor(FieldSpec field) {
    return _controllers.putIfAbsent(
      field.name,
      () => TextEditingController(text: _form[field.name] ?? ''),
    );
  }

  Future<void> _save() async {
    final spec = _selectedSpec;
    if (spec == null) return;
    final missing = spec.fields
        .where((field) => field.required && (_form[field.name] ?? '').trim().isEmpty)
        .toList();
    if (missing.isNotEmpty) {
      setState(() {
        _error = 'Required: ${missing.map((field) => field.label).join(', ')}';
        _status = null;
      });
      return;
    }
    final ok = await _repo.insert(spec.key, Map.of(_form));
    if (!mounted) return;
    if (ok) {
      setState(() {
        _clearForm();
        _status = 'Saved to ${spec.key}.';
      });
      await _loadRows();
    } else {
      setState(() => _error = 'Insert failed: duplicate unique key or constraint error.');
    }
  }

  Future<void> _delete(GovRow row) async {
    final spec = _selectedSpec;
    if (spec == null) return;
    await _repo.delete(spec.key, row.id);
    if (!mounted) return;
    setState(() => _status = 'Row #${row.id} deleted.');
    await _loadRows();
  }

  Widget _formCard(TableSpec spec) {
    final hasFieldErrors = spec.fields.any(
      (field) => IndianValidators.validate(field.name, _form[field.name] ?? '') != null,
    );
    return TacticalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${spec.title} · ${spec.subtitle}',
            style: FbiText.labelLarge.copyWith(
              color: FbiColors.accentCyan,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          for (final field in spec.fields) ...[
            Text(
              field.label,
              style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
            ),
            if (field.options.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final option in field.options)
                    TacticalChip(
                      text: option,
                      isSelected: (_form[field.name] ?? '') == option,
                      onClick: () => _setField(field.name, option),
                    ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 4),
              TextField(
                controller: _controllerFor(field),
                minLines: field.multiline ? 3 : 1,
                maxLines: field.multiline ? 4 : 1,
                style: FbiText.bodyLarge,
                onChanged: (raw) {
                  var value = raw;
                  if (field.numeric) value = raw.replaceAll(RegExp(r'\D'), '');
                  if (field.decimal) value = raw.replaceAll(RegExp(r'[^\d.]'), '');
                  _setField(field.name, value);
                },
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  isDense: true,
                  errorText: IndianValidators.validate(field.name, _form[field.name] ?? ''),
                  errorStyle: FbiText.bodySmall.copyWith(color: FbiColors.alertCrimson),
                ),
              ),
            ],
            const SizedBox(height: 10),
          ],
          if (_error != null)
            Text(_error!, style: FbiText.bodyMedium.copyWith(color: FbiColors.alertCrimson)),
          if (_status != null)
            Text(_status!, style: FbiText.bodyMedium.copyWith(color: FbiColors.successGreen)),
          const SizedBox(height: 6),
          TacticalButton(
            text: 'SAVE TO ${spec.key.toUpperCase()}',
            icon: Icons.save,
            enabled: !hasFieldErrors,
            expand: true,
            onClick: _save,
          ),
        ],
      ),
    );
  }

  Widget _rowsCard(TableSpec spec) {
    final visible = spec.visibleFields;
    return TacticalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'ROWS (${_rows.length})',
            style: FbiText.labelLarge.copyWith(
              color: FbiColors.accentCyan,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          if (_rows.isEmpty)
            Text(
              'No rows recorded yet.',
              style: FbiText.bodySmall.copyWith(color: FbiColors.textMuted),
            ),
          for (final row in _rows) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: FbiColors.surfaceElevated,
                borderRadius: FbiShapes.small,
                border: Border.all(color: FbiColors.surfaceHighlight),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          visible
                              .map((key) => row.values[key] ?? '')
                              .where((val) => val.trim().isNotEmpty)
                              .join(' · '),
                          style: FbiText.bodyLarge.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          row.values.entries
                              .where((e) => !visible.contains(e.key) && e.value.trim().isNotEmpty)
                              .map((e) => '${e.key}: ${e.value}')
                              .take(4)
                              .join(' · '),
                          style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  TacticalIconButton(
                    icon: Icons.delete,
                    contentDescription: 'Delete row ${row.id}',
                    tint: FbiColors.alertCrimson,
                    onClick: () => _delete(row),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spec = _selectedSpec;
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: widget.domain.title,
              subtitle: widget.domain.subtitle,
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: '${widget.domain.tables.length} TABLES',
                  color: FbiColors.accentCyan,
                ),
              ],
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final table in widget.domain.tables) ...[
                    TacticalChip(
                      text: table.title,
                      isSelected: _selectedKey == table.key,
                      onClick: () {
                        setState(() {
                          _selectedKey = table.key;
                          _clearForm();
                        });
                        _loadRows();
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (spec == null)
              const Expanded(
                child: Center(child: Text('No tables in this domain.', style: FbiText.bodyMedium)),
              )
            else
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _formCard(spec),
                      const SizedBox(height: 14),
                      _rowsCard(spec),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
