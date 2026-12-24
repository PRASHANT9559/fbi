/// Port of the Kotlin `FamilyRelationshipScreen` — add Indian family
/// relationships (चाचा/चाची/मामा/मामी …) into relation_types and
/// family_relationships through the local repository.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/family_repository.dart';
import 'package:fbi_intel/data/offline/indian_validators.dart';
import 'package:fbi_intel/data/offline/local_database.dart';
import 'package:fbi_intel/models/family.dart';
import 'package:fbi_intel/theme/app_icons.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

class FamilyRelationshipScreen extends StatefulWidget {
  const FamilyRelationshipScreen({
    super.key,
    this.onBack,
    this.repository,
  });

  final VoidCallback? onBack;
  final FamilyRelationshipRepository? repository;

  @override
  State<FamilyRelationshipScreen> createState() => _FamilyRelationshipScreenState();
}

class _FamilyRelationshipScreenState extends State<FamilyRelationshipScreen> {
  late final FamilyRelationshipRepository _repo;

  int _activeTab = 0; // 0 = ADD, 1 = TYPES
  List<RelationTypeItem> _relationTypes = const [];
  List<FamilyRelationItem> _relations = const [];
  int _revision = 0;

  final TextEditingController _subjectUid = TextEditingController();
  final TextEditingController _subjectName = TextEditingController();
  final TextEditingController _typeSearch = TextEditingController();
  final TextEditingController _customLabel = TextEditingController();
  final TextEditingController _relatedUid = TextEditingController();
  final TextEditingController _relatedShardId = TextEditingController();
  final TextEditingController _relativeName = TextEditingController();
  final TextEditingController _relativeMobile = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  final TextEditingController _dataSource = TextEditingController();

  String _selectedCode = 'chacha';
  bool _inDb = true;
  String? _formError;
  String? _formStatus;

  final TextEditingController _newCode = TextEditingController();
  final TextEditingController _newLabelHi = TextEditingController();
  final TextEditingController _newLabelEn = TextEditingController();
  final TextEditingController _newReciprocal = TextEditingController();
  String _newCategory = 'blood';
  String? _typeError;
  String? _typeStatus;

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? LocalDatabase.family();
    _loadTypes();
  }

  @override
  void dispose() {
    for (final controller in [
      _subjectUid, _subjectName, _typeSearch, _customLabel, _relatedUid,
      _relatedShardId, _relativeName, _relativeMobile, _notes, _dataSource,
      _newCode, _newLabelHi, _newLabelEn, _newReciprocal,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  int get _subjectUidValue => int.tryParse(_subjectUid.text.trim()) ?? 0;

  Future<void> _loadTypes() async {
    final types = await _repo.relationTypes();
    if (!mounted) return;
    setState(() => _relationTypes = types);
  }

  Future<void> _loadRelations() async {
    final relations = await _repo.relationsFor(_subjectUidValue);
    if (!mounted) return;
    setState(() {
      _relations = relations;
      _revision++;
    });
  }

  RelationTypeItem? _typeFor(String code) {
    for (final type in _relationTypes) {
      if (type.code == code) return type;
    }
    return null;
  }

  static String _label(RelationTypeItem? type, String? custom) {
    if (type?.code == 'other') {
      final value = custom?.trim() ?? '';
      return value.isEmpty ? 'अन्य / Other' : value;
    }
    final hi = type?.labelHi.trim() ?? '';
    if (hi.isNotEmpty) return hi;
    return type?.code ?? '—';
  }

  Future<void> _saveRelation() async {
    final uid = int.tryParse(_subjectUid.text.trim());
    final relatedUid = int.tryParse(_relatedUid.text.trim());
    final relatedShardRaw = _relatedShardId.text.trim();
    final relatedShard = relatedShardRaw.isEmpty ? null : int.tryParse(relatedShardRaw);
    final uidError = IndianValidators.validate('user_uid', _subjectUid.text);
    final mobileError = _relativeMobile.text.trim().isEmpty
        ? null
        : IndianValidators.validate('primary_mobile', _relativeMobile.text);

    String? error;
    if (uid == null || uid <= 0) {
      error = 'Subject user_uid zaroori hai.';
    } else if (_typeFor(_selectedCode) == null) {
      error = 'Pehle relation type add karein.';
    } else if (_selectedCode == 'other' && _customLabel.text.trim().isEmpty) {
      error = "'other' ke liye custom relation name likhna zaroori hai.";
    } else if (_inDb && (relatedUid == null || relatedUid <= 0)) {
      error = 'Related user_uid zaroori hai.';
    } else if (_inDb && relatedShardRaw.isNotEmpty && (relatedShard == null || relatedShard < 1)) {
      error = 'Related shard ID 1 ya usse zyada hona chahiye.';
    } else if (_inDb && relatedUid == uid && relatedShard == null) {
      error = 'Same shard me apna hi UID link nahi ho sakta (cross-shard ho to shard ID daalein).';
    } else if (!_inDb && _relativeName.text.trim().isEmpty) {
      error = 'Relative name zaroori hai.';
    } else if (uidError != null) {
      error = uidError;
    } else if (mobileError != null) {
      error = mobileError;
    }

    if (error != null) {
      setState(() {
        _formError = error;
        _formStatus = null;
      });
      return;
    }

    final label = _label(_typeFor(_selectedCode), _customLabel.text);
    await _repo.addRelation(FamilyRelationItem(
      userUid: uid!,
      relatedUserUid: _inDb ? relatedUid : null,
      relatedShardId: _inDb ? relatedShard : null,
      relationCode: _selectedCode,
      customLabel: _selectedCode == 'other' ? _customLabel.text.trim() : null,
      relativeName: !_inDb ? _relativeName.text.trim() : null,
      relativeMobile: _relativeMobile.text.trim().isEmpty ? null : _relativeMobile.text.trim(),
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      dataSource: _dataSource.text.trim().isEmpty ? null : _dataSource.text.trim(),
    ));
    if (!mounted) return;
    setState(() {
      _formStatus = 'Saved: $label';
      _formError = null;
      _customLabel.clear();
      _relatedShardId.clear();
      _relativeName.clear();
      _relativeMobile.clear();
      _notes.clear();
    });
    await _loadRelations();
  }

  Future<void> _addRelationType() async {
    final reciprocal = _newReciprocal.text.trim();
    String? error;
    if (_newCode.text.trim().isEmpty) {
      error = 'Code zaroori hai.';
    } else if (reciprocal.isNotEmpty && _typeFor(reciprocal) == null) {
      error = "Reciprocal code '$reciprocal' pehle se maujood nahi.";
    }
    if (error != null) {
      setState(() => _typeError = error);
      return;
    }
    final ok = await _repo.addRelationType(RelationTypeItem(
      code: _newCode.text.trim(),
      labelHi: _newLabelHi.text.trim(),
      labelEn: _newLabelEn.text.trim(),
      category: _newCategory,
      reciprocalCode: reciprocal.isEmpty ? null : reciprocal,
    ));
    if (!mounted) return;
    if (ok) {
      setState(() {
        _typeStatus = 'Added: ${_newLabelHi.text.trim().isEmpty ? _newCode.text.trim() : _newLabelHi.text.trim()}';
        _typeError = null;
        _newCode.clear();
        _newLabelHi.clear();
        _newLabelEn.clear();
        _newReciprocal.clear();
      });
      await _loadTypes();
    } else {
      setState(() => _typeError = 'Ye code pehle se hai.');
    }
  }

  Widget _field(String label, TextEditingController controller, {bool digitsOnly = false}) {
    return TextField(
      controller: controller,
      style: FbiText.bodyLarge,
      keyboardType: digitsOnly ? TextInputType.number : TextInputType.text,
      onChanged: digitsOnly
          ? (value) {
              final digits = value.replaceAll(RegExp(r'\D'), '');
              if (digits != value) {
                controller.text = digits;
                controller.selection = TextSelection.fromPosition(
                  TextPosition(offset: digits.length),
                );
              }
              setState(() {});
            }
          : (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: FbiText.bodyMedium,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _sectionTitle(String text) => Text(
        text,
        style: FbiText.labelLarge.copyWith(
          color: FbiColors.accentCyan,
          fontWeight: FontWeight.bold,
        ),
      );

  Widget _errorText(String text) => Text(
        text,
        style: FbiText.bodyMedium.copyWith(color: FbiColors.alertCrimson),
      );

  Widget _statusText(String text) => Text(
        text,
        style: FbiText.bodyMedium.copyWith(color: FbiColors.successGreen),
      );

  Widget _tab(String text, int index) {
    return Expanded(
      child: TacticalChip(
        text: text,
        isSelected: _activeTab == index,
        onClick: () => setState(() => _activeTab = index),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _typeSearch.text.trim().toLowerCase();
    final filtered = _relationTypes.where((type) {
      if (query.isEmpty) return true;
      return type.labelHi.toLowerCase().contains(query) ||
          type.labelEn.toLowerCase().contains(query) ||
          type.code.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'FAMILY RELATIONSHIPS',
              subtitle: 'relation_types + family_relationships',
              onBack: widget.onBack,
              actions: const [
                SvgIcon(name: AppIcons.users, size: 28),
                SvgIcon(name: AppIcons.link, size: 28),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _tab('ADD RELATION', 0),
                  const SizedBox(width: 8),
                  _tab('RELATION TYPES', 1),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_activeTab == 0)
                      _addRelationTab(filtered)
                    else
                      _typesTab(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addRelationTab(List<RelationTypeItem> filtered) {
    final uid = _subjectUidValue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TacticalCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionTitle('1. SUBJECT / लक्ष्य (jiski profile hai)'),
              const SizedBox(height: 8),
              _field('Subject user_uid', _subjectUid, digitsOnly: true),
              const SizedBox(height: 8),
              _field('Subject name (optional)', _subjectName),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TacticalCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionTitle('2. RISHTA / रिश्ता (relation type)'),
              const SizedBox(height: 8),
              _field('Search: चाचा / chacha / mama ...', _typeSearch),
              const SizedBox(height: 8),
              if (filtered.isEmpty)
                Text(
                  "Koi relation nahi mila. 'RELATION TYPES' tab me naya add karein.",
                  style: FbiText.bodyMedium.copyWith(color: FbiColors.accentAmber),
                ),
              for (var start = 0; start < filtered.length; start += 3) ...[
                Row(
                  children: [
                    for (var i = start; i < start + 3 && i < filtered.length; i++) ...[
                      Expanded(
                        child: TacticalChip(
                          text: filtered[i].labelHi.trim().isEmpty ? filtered[i].code : filtered[i].labelHi,
                          isSelected: _selectedCode == filtered[i].code,
                          onClick: () => setState(() {
                            _selectedCode = filtered[i].code;
                            _formError = null;
                          }),
                        ),
                      ),
                      if (i < start + 2 && i + 1 < filtered.length) const SizedBox(width: 8),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
              ],
              if (_selectedCode == 'other') ...[
                const SizedBox(height: 8),
                _field('Custom relation name * (e.g. पड़ोसी, गोद लिया भाई)', _customLabel),
              ] else if (_typeFor(_selectedCode) != null) ...[
                const SizedBox(height: 8),
                Text(
                  '${_typeFor(_selectedCode)!.labelEn}  •  reciprocal → '
                  '${_typeFor(_selectedCode)!.reciprocalCode ?? '—'}',
                  style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        TacticalCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionTitle('3. RELATIVE / संबंधी'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TacticalChip(
                      text: 'IN DATABASE (UID)',
                      isSelected: _inDb,
                      onClick: () => setState(() => _inDb = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TacticalChip(
                      text: 'OUTSIDE DB (NAME)',
                      isSelected: !_inDb,
                      onClick: () => setState(() => _inDb = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_inDb) ...[
                _field('Related user_uid *', _relatedUid, digitsOnly: true),
                const SizedBox(height: 8),
                _field('Related shard ID (optional cross-shard)', _relatedShardId, digitsOnly: true),
              ] else ...[
                _field('Relative name *', _relativeName),
                const SizedBox(height: 8),
                _field('Relative mobile (optional)', _relativeMobile),
              ],
              const SizedBox(height: 8),
              _field('Notes (optional)', _notes),
              const SizedBox(height: 8),
              _field('Data source (optional)', _dataSource),
            ],
          ),
        ),
        if (_formError != null) ...[
          const SizedBox(height: 8),
          _errorText(_formError!),
        ],
        if (_formStatus != null) ...[
          const SizedBox(height: 8),
          _statusText(_formStatus!),
        ],
        const SizedBox(height: 12),
        TacticalButton(
          text: 'SAVE RELATION',
          icon: Icons.person,
          expand: true,
          onClick: _saveRelation,
        ),
        const SizedBox(height: 16),
        TacticalCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionTitle(
                uid > 0
                    ? 'SAVED RELATIONS — UID $uid'
                    : 'SAVED RELATIONS — pehle subject UID daalein',
              ),
              const SizedBox(height: 8),
              if (_relations.isEmpty)
                Text('Abhi koi relation nahi.', style: FbiText.bodySmall.copyWith(color: FbiColors.textMuted)),
              for (final relation in _relations) ...[
                _relationRow(relation),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _relationRow(FamilyRelationItem relation) {
    final label = _label(_typeFor(relation.relationCode), relation.customLabel);
    final shardSuffix = relation.relatedShardId == null ? '' : ' (Shard ${relation.relatedShardId})';
    final target = relation.relativeName ??
        (relation.relatedUserUid == null ? '—' : 'UID ${relation.relatedUserUid}$shardSuffix');
    final mobile = relation.relativeMobile == null ? '' : '  •  ${relation.relativeMobile}';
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
                Text(label, style: FbiText.bodyLarge.copyWith(fontWeight: FontWeight.bold)),
                Text('$target$mobile', style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary)),
              ],
            ),
          ),
          TacticalIconButton(
            icon: Icons.delete,
            contentDescription: 'Delete relation $label',
            tint: FbiColors.alertCrimson,
            onClick: () async {
              await _repo.deleteRelation(relation.relationId);
              if (!mounted) return;
              setState(() => _formStatus = 'Relation deleted.');
              await _loadRelations();
            },
          ),
        ],
      ),
    );
  }

  Widget _typesTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TacticalCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionTitle('NEW RELATION TYPE / नया रिश्ता'),
              const SizedBox(height: 8),
              _field('Code * (e.g. nana)', _newCode),
              const SizedBox(height: 8),
              _field('Hindi label (नाना)', _newLabelHi),
              const SizedBox(height: 8),
              _field('English label', _newLabelEn),
              const SizedBox(height: 8),
              _field('Reciprocal code (optional)', _newReciprocal),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final category in ['blood', 'in-law', 'step', 'other']) ...[
                    Expanded(
                      child: TacticalChip(
                        text: category,
                        isSelected: _newCategory == category,
                        onClick: () => setState(() => _newCategory = category),
                      ),
                    ),
                    if (category != 'other') const SizedBox(width: 8),
                  ],
                ],
              ),
              if (_typeError != null) ...[
                const SizedBox(height: 8),
                _errorText(_typeError!),
              ],
              if (_typeStatus != null) ...[
                const SizedBox(height: 8),
                _statusText(_typeStatus!),
              ],
              const SizedBox(height: 12),
              TacticalButton(
                text: 'ADD RELATION TYPE',
                expand: true,
                onClick: _addRelationType,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TacticalCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionTitle(
                'ALL TYPES (${_relationTypes.length}) — '
                "'other' se bhi koi bhi relation likha ja sakta hai",
              ),
              const SizedBox(height: 8),
              for (final type in _relationTypes) ...[
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${type.labelHi.trim().isEmpty ? type.code : type.labelHi}  ·  ${type.code}',
                            style: FbiText.bodyLarge.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${type.labelEn}  •  reciprocal → ${type.reciprocalCode ?? '—'}',
                            style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    TacticalBadge(
                      text: type.category,
                      color: type.category == 'in-law'
                          ? FbiColors.accentAmber
                          : type.category == 'other'
                              ? FbiColors.infoBlue
                              : FbiColors.successGreen,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
