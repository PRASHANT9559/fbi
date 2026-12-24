/// Port of the Kotlin `DataGovernanceScreen` — one screen for the 15
/// governance / quality tables (TABLE 14-28), rendered from TableSpec.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/indian_validators.dart';
import 'package:fbi_intel/data/offline/local_database.dart';
import 'package:fbi_intel/models/governance.dart';
import 'package:fbi_intel/theme/app_icons.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

class DataGovernanceScreen extends StatefulWidget {
  const DataGovernanceScreen({
    super.key,
    this.onBack,
    this.repository,
  });

  final VoidCallback? onBack;
  final GovernanceRepository? repository;

  @override
  State<DataGovernanceScreen> createState() => _DataGovernanceScreenState();
}

class _DataGovernanceScreenState extends State<DataGovernanceScreen> {
  late final GovernanceRepository _repo;
  late final List<TableSpec> _specs;

  String _selectedKey = 'data_sources';
  List<GovRow> _rows = const [];
  final Map<String, String> _form = {};
  final Map<String, TextEditingController> _controllers = {};
  String? _error;
  String? _status;

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? LocalDatabase.governance();
    _specs = _repo.tableSpecs();
    if (_specs.isNotEmpty) _selectedKey = _specs.first.key;
    _loadRows();
  }

  TableSpec? _specFor(String key) {
    for (final spec in _specs) {
      if (spec.key == key) return spec;
    }
    return null;
  }

  TableSpec? get _selectedSpec => _specFor(_selectedKey);

  Future<void> _loadRows() async {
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

  Future<void> _save() async {
    final spec = _selectedSpec;
    if (spec == null) return;
    final missing = spec.fields
        .where((field) => field.required && (_form[field.name] ?? '').trim().isEmpty)
        .toList();
    if (missing.isNotEmpty) {
      setState(() {
        _error = 'Zaroori fields: ${missing.map((field) => field.label).join(', ')}';
        _status = null;
      });
      return;
    }
    final ok = await _repo.insert(_selectedKey, Map.of(_form));
    if (!mounted) return;
    if (ok) {
      setState(() {
        _form.clear();
        for (final controller in _controllers.values) {
          controller.clear();
        }
        _error = null;
        _status = 'Saved to ${spec.key}.';
      });
      await _loadRows();
    } else {
      setState(() => _error = 'Insert fail: duplicate key ya validation error.');
    }
  }

  Future<void> _delete(GovRow row) async {
    await _repo.delete(_selectedKey, row.id);
    if (!mounted) return;
    setState(() => _status = 'Row deleted.');
    await _loadRows();
  }

  Widget _sectionTitle(String text) => Text(
        text,
        style: FbiText.labelLarge.copyWith(
          color: FbiColors.accentCyan,
          fontWeight: FontWeight.bold,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final spec = _selectedSpec;
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'DATA & GOVERNANCE',
              subtitle: '15 tables • TABLE 14-28',
              onBack: widget.onBack,
              actions: const [
                SvgIcon(name: AppIcons.database, size: 28),
                SvgIcon(name: AppIcons.shield, size: 28),
              ],
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final table in _specs) ...[
                    TacticalChip(
                      text: table.title,
                      isSelected: _selectedKey == table.key,
                      onClick: () {
                        setState(() {
                          _selectedKey = table.key;
                          _form.clear();
                          for (final controller in _controllers.values) {
                            controller.clear();
                          }
                          _error = null;
                          _status = null;
                        });
                        _loadRows();
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (spec == null)
              Expanded(
                child: Center(
                  child: Text('No table specs available.', style: FbiText.bodyMedium),
                ),
              )
            else
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _formCard(spec),
                      const SizedBox(height: 16),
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

  Widget _formCard(TableSpec spec) {
    final hasFieldErrors = spec.fields.any(
      (field) => IndianValidators.validate(field.name, _form[field.name] ?? '') != null,
    );
    return TacticalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle('${spec.title}  ·  ${spec.subtitle}'),
          const SizedBox(height: 8),
          if (spec.readOnly)
            Text(
              'Read-only table (system managed).',
              style: FbiText.bodyMedium.copyWith(color: FbiColors.textSecondary),
            )
          else ...[
            for (final field in spec.fields) ...[
              Text(field.label, style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary)),
              if (field.options.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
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
                  minLines: field.multiline ? 4 : 1,
                  maxLines: field.multiline ? 4 : 1,
                  style: FbiText.bodyLarge,
                  onChanged: (raw) {
                    String value = raw;
                    if (field.numeric) value = raw.replaceAll(RegExp(r'\D'), '');
                    if (field.decimal) value = raw.replaceAll(RegExp(r'[^\d.]'), '');
                    _setField(field.name, value);
                  },
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    errorText: IndianValidators.validate(field.name, _form[field.name] ?? ''),
                    errorStyle: FbiText.bodySmall.copyWith(color: FbiColors.alertCrimson),
                  ),
                ),
              ],
              const SizedBox(height: 12),
            ],
            if (_error != null)
              Text(_error!, style: FbiText.bodyMedium.copyWith(color: FbiColors.alertCrimson)),
            if (_status != null)
              Text(_status!, style: FbiText.bodyMedium.copyWith(color: FbiColors.successGreen)),
            const SizedBox(height: 8),
            TacticalButton(
              text: 'SAVE TO ${spec.key.toUpperCase()}',
              icon: Icons.person,
              enabled: !hasFieldErrors,
              expand: true,
              onClick: _save,
            ),
          ],
        ],
      ),
    );
  }

  TextEditingController _controllerFor(FieldSpec field) {
    return _controllers.putIfAbsent(
      field.name,
      () => TextEditingController(text: _form[field.name] ?? ''),
    );
  }

  Widget _rowsCard(TableSpec spec) {
    return TacticalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle('ROWS (${_rows.length})'),
          const SizedBox(height: 8),
          if (_rows.isEmpty)
            Text(
              'Abhi koi row nahi.',
              style: FbiText.bodySmall.copyWith(color: FbiColors.textMuted),
            ),
          for (final row in _rows) ...[
            _rowCard(spec, row),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _rowCard(TableSpec spec, GovRow row) {
    final visible = spec.visibleFields;
    final primary = visible
        .map((key) => row.values[key] ?? '')
        .where((value) => value.trim().isNotEmpty)
        .join('  •  ');
    final detail = row.values.entries
        .where((entry) => !visible.contains(entry.key) && entry.value.trim().isNotEmpty)
        .map((entry) => entry.value)
        .take(4)
        .join('  •  ');
    return Container(
      padding: const EdgeInsets.all(8),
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
                  primary.trim().isEmpty ? 'Row #${row.id}' : primary,
                  style: FbiText.bodyLarge.copyWith(fontWeight: FontWeight.bold),
                ),
                if (detail.isNotEmpty)
                  Text(detail, style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary)),
              ],
            ),
          ),
          if (!spec.readOnly)
            TacticalIconButton(
              icon: Icons.delete,
              contentDescription: 'Delete row ${row.id} from ${spec.key}',
              tint: FbiColors.alertCrimson,
              onClick: () => _delete(row),
            )
          else
            const TacticalBadge(text: 'SYSTEM', color: FbiColors.infoBlue),
        ],
      ),
    );
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }
}
