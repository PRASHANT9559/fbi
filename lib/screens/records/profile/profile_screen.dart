/// Port of the Kotlin `ProfileScreen` — real dossier from the Rust engine,
/// validator-backed edit form, consent/export audit through the local
/// governance repository.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';

import 'package:fbi_intel/data/offline/attachment_store.dart';
import 'package:fbi_intel/data/offline/dossier_pdf.dart';
import 'package:fbi_intel/data/offline/fbi_repository.dart';
import 'package:fbi_intel/data/offline/indian_validators.dart';
import 'package:fbi_intel/data/offline/local_database.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/data/online/pincode_service.dart';
import 'package:fbi_intel/data/online/profile_enrichment_service.dart';
import 'package:fbi_intel/models/attachment.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/pincode.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.uid = -1,
    this.name = '',
    this.onBack,
    this.onEdit,
    this.onExport,
    this.onShowGraph,
    this.onShowMap,
    this.onManageRelations,
    this.onOpenGovernance,
  });

  final int uid;
  final String name;
  final VoidCallback? onBack;
  final VoidCallback? onEdit;
  final VoidCallback? onExport;
  final VoidCallback? onShowGraph;
  final VoidCallback? onShowMap;
  final VoidCallback? onManageRelations;
  final VoidCallback? onOpenGovernance;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  RecordDetail? _record;
  String? _error;
  bool _loading = false;
  bool _editing = false;
  bool _enriching = false;
  ProfileEnrichmentReport? _enrichment;
  String? _enrichError;
  String? _notice;
  String? _consentStatus;
  final ImagePicker _picker = ImagePicker();
  List<AttachmentInfo> _attachments = const <AttachmentInfo>[];
  String? _attachmentStatus;
  bool _attaching = false;
  bool _exporting = false;

  final GovernanceRepository _governanceRepo = LocalDatabase.governance();

  @override
  void initState() {
    super.initState();
    _load();
    _loadAttachments();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _record = null;
      _error = null;
      _enrichment = null;
      _enrichError = null;
      _attachments = const <AttachmentInfo>[];
      _attachmentStatus = null;
      _load();
      _loadAttachments();
    }
  }

  Future<void> _load() async {
    if (widget.uid <= 0) {
      setState(
        () => _error = 'No record selected — open a record from Search first',
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await FbiRepository.record(widget.uid);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result is RepoSuccess<RecordDetail>) {
        _record = result.value;
      } else if (result is RepoFailure<RecordDetail>) {
        _error = result.message;
      } else {
        _error = 'DATA UNAVAILABLE — engine not initialised';
      }
    });
    if (result is RepoSuccess<RecordDetail> &&
        await OnlineModeService.instance.isEnabled() &&
        mounted) {
      await _enrichOnline();
    }
  }

  Future<void> _loadAttachments() async {
    if (widget.uid <= 0) return;
    final result = await AttachmentStore.instance.listFor(widget.uid);
    if (!mounted) return;
    if (result is RepoSuccess<List<AttachmentInfo>>) {
      setState(() => _attachments = result.value);
    } else if (result is RepoFailure<List<AttachmentInfo>>) {
      setState(() => _attachmentStatus = result.message);
    }
  }

  Future<void> _attachPhoto(ImageSource source) async {
    if (_attaching) return;
    setState(() {
      _attaching = true;
      _attachmentStatus = null;
    });
    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        maxWidth: 2200,
        imageQuality: 92,
      );
      if (picked == null) {
        if (!mounted) return;
        setState(() => _attaching = false);
        return;
      }
      final bytes = await picked.readAsBytes();
      final result = await AttachmentStore.instance.addPhoto(
        userUid: widget.uid,
        bytes: bytes,
        source: source == ImageSource.camera ? 'camera' : 'gallery',
      );
      if (!mounted) return;
      setState(() {
        _attaching = false;
        if (result is RepoSuccess<AttachmentInfo>) {
          _attachmentStatus =
              'Stored ${result.value.mime} · '
              'SHA-256 ${result.value.sha256.substring(0, 16)}…';
        } else if (result is RepoFailure<AttachmentInfo>) {
          _attachmentStatus = result.message;
        } else {
          _attachmentStatus = 'Local database is not available.';
        }
      });
      if (result is RepoSuccess<AttachmentInfo>) await _loadAttachments();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _attaching = false;
        _attachmentStatus = 'Attach failed: $error';
      });
    }
  }

  Future<void> _deleteAttachment(AttachmentInfo attachment) async {
    final result = await AttachmentStore.instance.delete(attachment);
    if (!mounted) return;
    setState(() {
      if (result is RepoSuccess<bool>) {
        _attachmentStatus = result.value
            ? 'Attachment removed'
            : 'Attachment was already gone';
      } else if (result is RepoFailure<bool>) {
        _attachmentStatus = result.message;
      }
    });
    await _loadAttachments();
  }

  Future<void> _recordConsent(Map<String, String> values) async {
    final ok = await _governanceRepo.insert('consent_records', values);
    if (!mounted) return;
    setState(() {
      _consentStatus = ok
          ? 'Consent recorded for uid ${widget.uid}'
          : 'Could not record consent';
    });
  }

  Future<void> _logExport() async {
    final detail = _record;
    if (detail == null || _exporting) {
      setState(() => _notice = 'Open a real record before exporting.');
      return;
    }
    setState(() {
      _exporting = true;
      _notice = 'GENERATING DOSSIER PDF...';
    });
    try {
      final bytes = await buildDossierPdf(detail, uid: widget.uid);
      final shared = await Printing.sharePdf(
        bytes: bytes,
        filename: 'fbi_dossier_${widget.uid}.pdf',
        subject: 'FBI dossier ${widget.uid}',
      );
      if (!mounted) return;
      if (!shared) {
        setState(() {
          _exporting = false;
          _notice = 'PDF share was cancelled.';
        });
        return;
      }
      final logged = await _governanceRepo.insert('export_audit', {
        'agent_id': 'local',
        'export_type': 'dossier',
        'target_type': 'record',
        'target_id': '${widget.uid}',
      });
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _notice = logged
            ? 'PDF exported; export audit logged'
            : 'PDF exported; audit write failed';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _notice = 'PDF export failed: $error';
      });
    }
  }

  Future<void> _enrichOnline() async {
    final detail = _record;
    if (detail == null || _enriching) return;
    setState(() {
      _enriching = true;
      _enrichError = null;
    });
    final result = await ProfileEnrichmentService.instance.enrichRecord(
      widget.uid,
      detail,
    );
    if (!mounted) return;
    setState(() {
      _enriching = false;
      if (result is RepoSuccess<ProfileEnrichmentReport>) {
        _enrichment = result.value;
      } else if (result is RepoFailure<ProfileEnrichmentReport>) {
        _enrichError = result.message;
      } else {
        _enrichError = 'Online enrichment unavailable.';
      }
    });
  }

  Widget _enrichmentPanel() {
    if (_enriching) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: TacticalLoadingIndicator(
          label: 'ENRICHING FROM ONLINE SOURCES...',
        ),
      );
    }
    if (_enrichError != null) {
      return TacticalCard(
        borderColor: FbiColors.accentAmber,
        padding: const EdgeInsets.all(10),
        child: Text(
          _enrichError!,
          style: FbiText.bodySmall.copyWith(color: FbiColors.accentAmber),
        ),
      );
    }
    final report = _enrichment;
    if (report == null) return const SizedBox.shrink();

    return TacticalCard(
      borderColor: FbiColors.accentCyan,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Expanded(
                child: Text(
                  'ONLINE HYBRID ENRICHMENT',
                  style: FbiText.titleMedium,
                ),
              ),
              TacticalBadge(text: 'NON-SHARD', color: FbiColors.accentCyan),
            ],
          ),
          const SizedBox(height: 6),
          if (report.pincode != null && report.pincode!.primary != null)
            Text(
              'Pincode (${report.pincode!.source}): '
              '${report.pincode!.primary!.district}, ${report.pincode!.primary!.state}',
              style: FbiText.bodySmall.copyWith(color: FbiColors.textPrimary),
            ),
          if (report.geo != null)
            Text(
              'Geo (${report.geo!.source}): '
              '${report.geo!.latitude.toStringAsFixed(4)}, '
              '${report.geo!.longitude.toStringAsFixed(4)} — ${report.geo!.displayName}',
              style: FbiText.bodySmall.copyWith(color: FbiColors.textPrimary),
            ),
          if (report.ifsc != null)
            Text(
              'Bank (${report.ifsc!.source}): '
              '${report.ifsc!.bank} · ${report.ifsc!.branch} '
              '(${report.ifsc!.city}, ${report.ifsc!.state})'
              '${report.ifsc!.upi ? ' · UPI' : ''}',
              style: FbiText.bodySmall.copyWith(color: FbiColors.textPrimary),
            ),
          if (report.ipIntel != null)
            Text(
              'IP (${report.ipIntel!.source}): '
              '${report.ipIntel!.city}, ${report.ipIntel!.country} · '
              '${report.ipIntel!.isp} (${report.ipIntel!.asn})'
              '${report.ipIntel!.isProxy ? ' · PROXY/VPN' : ''}',
              style: FbiText.bodySmall.copyWith(color: FbiColors.textPrimary),
            ),
          if (report.emailReport != null)
            Text(
              'Email (${report.emailReport!.source}): '
              'MX=${report.emailReport!.domainIntel?.hasMx == true ? 'VALID' : 'NONE'}'
              '${report.emailReport!.hibpChecked ? ' · HIBP breaches: ${report.emailReport!.breaches.length}' : ''}',
              style: FbiText.bodySmall.copyWith(color: FbiColors.textPrimary),
            ),
          if (report.usernameReport != null)
            Text(
              'Handle @${report.usernameReport!.handle} (${report.usernameReport!.source}): '
              '${report.usernameReport!.confirmedCount} public profile(s) confirmed',
              style: FbiText.bodySmall.copyWith(color: FbiColors.textPrimary),
            ),
          for (final err in report.errors)
            Text(
              err,
              style: FbiText.bodySmall.copyWith(color: FbiColors.accentAmber),
            ),
        ],
      ),
    );
  }

  Widget _attachmentsPanel() {
    return TacticalCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'PHOTO ATTACHMENTS',
                  style: FbiText.labelLarge.copyWith(
                    color: FbiColors.accentCyan,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TacticalBadge(
                text: '${_attachments.length}',
                color: _attachments.isEmpty
                    ? FbiColors.textMuted
                    : FbiColors.successGreen,
                icon: Icons.photo_camera,
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_attachments.isEmpty)
            Text(
              'No photo attached. Camera/gallery files are copied locally and '
              'stored with their SHA-256.',
              style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
            )
          else
            SizedBox(
              height: 78,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _attachments.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final attachment = _attachments[index];
                  return Tooltip(
                    message: 'SHA-256: ${attachment.sha256}',
                    child: Stack(
                      children: <Widget>[
                        ClipRRect(
                          borderRadius: FbiShapes.small,
                          child: Image.file(
                            File(attachment.filePath),
                            width: 86,
                            height: 78,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) => Container(
                              width: 86,
                              height: 78,
                              color: FbiColors.surfaceHighlight,
                              child: const Icon(
                                Icons.broken_image,
                                color: FbiColors.textMuted,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          child: GestureDetector(
                            onTap: () => _deleteAttachment(attachment),
                            child: Container(
                              color: Colors.black54,
                              child: const Icon(
                                Icons.close,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: TacticalButton(
                  text: _attaching ? 'Saving…' : 'Camera',
                  icon: Icons.camera_alt,
                  enabled: !_attaching,
                  onClick: () => _attachPhoto(ImageSource.camera),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TacticalButton(
                  text: 'Gallery',
                  icon: Icons.photo_library,
                  isPrimary: false,
                  enabled: !_attaching,
                  onClick: () => _attachPhoto(ImageSource.gallery),
                ),
              ),
            ],
          ),
          if (_attachmentStatus != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _attachmentStatus!,
                style: FbiText.bodySmall.copyWith(color: FbiColors.accentCyan),
              ),
            ),
        ],
      ),
    );
  }

  Widget _button(String label, VoidCallback onClick) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: TacticalButton(text: label, isPrimary: false, onClick: onClick),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TacticalHeader(
                title: 'REAL RECORD DOSSIER',
                subtitle: widget.uid > 0
                    ? 'uid = ${widget.uid} · source: SQLite shards'
                    : 'no record selected',
                onBack: widget.onBack,
              ),
              const SizedBox(height: 12),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return Center(
        child: TacticalLoadingIndicator(
          label: 'LOADING DOSSIER...',
          gender: _record?['gender'],
        ),
      );
    }
    if (_error != null) {
      return SingleChildScrollView(
        child: Text(
          _error!,
          style: FbiText.bodyLarge.copyWith(color: FbiColors.alertCrimson),
        ),
      );
    }
    final detail = _record;
    if (detail == null) {
      return SingleChildScrollView(
        child: Text('Nothing to display.', style: FbiText.bodyMedium),
      );
    }

    final fields = detail.fields.entries
        .where(
          (entry) =>
              entry.key != 'zstd_payload' && entry.value.trim().isNotEmpty,
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            TacticalAvatar(gender: detail['gender'], size: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    detail['full_name'].trim().isEmpty
                        ? 'Unnamed record'
                        : detail['full_name'],
                    style: FbiText.titleMedium,
                  ),
                  Text(
                    'gender: ${detail['gender'].isEmpty ? '—' : detail['gender']}',
                    style: FbiText.bodySmall.copyWith(
                      color: FbiColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.builder(
            itemCount: fields.length,
            itemBuilder: (context, index) {
              final entry = fields[index];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.key.replaceAll('_', ' '),
                      style: FbiText.labelSmall.copyWith(
                        color: FbiColors.textSecondary,
                      ),
                    ),
                    Text(entry.value, style: FbiText.bodyMedium),
                  ],
                ),
              );
            },
          ),
        ),
        if (_enriching || _enrichError != null || _enrichment != null) ...[
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 160),
            child: SingleChildScrollView(child: _enrichmentPanel()),
          ),
        ],
        if (widget.uid > 0) ...[
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: SingleChildScrollView(child: _attachmentsPanel()),
          ),
        ],
        if (_editing)
          _EditRecordForm(
            uid: widget.uid,
            detail: detail,
            onDone: (message) async {
              setState(() {
                _notice = message;
                _editing = false;
              });
              if (message.startsWith('Saved')) {
                final refreshed = await FbiRepository.record(widget.uid);
                if (mounted && refreshed is RepoSuccess<RecordDetail>) {
                  setState(() => _record = refreshed.value);
                }
              }
            },
          ),
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              _notice!,
              style: FbiText.bodyMedium.copyWith(color: FbiColors.successGreen),
            ),
          ),
        if (_consentStatus != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              _consentStatus!,
              style: FbiText.bodySmall.copyWith(color: FbiColors.accentCyan),
            ),
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _button(
                'Record consent',
                () => _recordConsent({
                  'user_uid': '${widget.uid}',
                  'lawful_basis': 'explicit',
                  'consent_given': '1',
                  'retention_days': '365',
                }),
              ),
              _button(
                'Request deletion',
                () => _recordConsent({
                  'user_uid': '${widget.uid}',
                  'deletion_requested': '1',
                }),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _button('Edit record', () => setState(() => _editing = true)),
              _button(
                _enriching ? 'Enriching...' : 'Enrich Online',
                _enrichOnline,
              ),
              _button('Edit (legacy)', () {
                widget.onEdit?.call();
                setState(
                  () => _notice = 'Edit action is not connected in this build',
                );
              }),
              _button(_exporting ? 'Exporting…' : 'Export PDF', _logExport),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _button('Graph', () => widget.onShowGraph?.call()),
              _button('Map', () => widget.onShowMap?.call()),
              _button('Relations', () => widget.onManageRelations?.call()),
              _button('Governance', () => widget.onOpenGovernance?.call()),
            ],
          ),
        ),
      ],
    );
  }
}

class _EditRecordForm extends StatefulWidget {
  const _EditRecordForm({
    required this.uid,
    required this.detail,
    required this.onDone,
  });

  final int uid;
  final RecordDetail detail;
  final ValueChanged<String> onDone;

  @override
  State<_EditRecordForm> createState() => _EditRecordFormState();
}

class _EditRecordFormState extends State<_EditRecordForm> {
  static const editableKeys = [
    'full_name',
    'primary_mobile',
    'pan_number',
    'pincode',
    'state',
    'village_city',
  ];

  late final Map<String, TextEditingController> _controllers;
  Timer? _pincodeTimer;
  String? _lastAutoPincode;
  bool _saving = false;
  bool _lookingUp = false;
  String? _lookupStatus;

  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final key in editableKeys)
        key: TextEditingController(text: widget.detail[key]),
    };
    final initialPin = _controllers['pincode']!.text.trim();
    if (IndianValidators.validate('pincode', initialPin) == null) {
      _lastAutoPincode = initialPin;
    }
    _controllers['pincode']!.addListener(_onPincodeChanged);
  }

  void _onPincodeChanged() {
    final pin = _controllers['pincode']!.text.trim();
    if (pin == _lastAutoPincode ||
        IndianValidators.validate('pincode', pin) != null) {
      return;
    }
    _pincodeTimer?.cancel();
    _pincodeTimer = Timer(const Duration(milliseconds: 450), () async {
      if (!mounted || _lookingUp) return;
      if (!await OnlineModeService.instance.isEnabled() || !mounted) return;
      _lastAutoPincode = pin;
      await _lookupPincode();
    });
  }

  @override
  void dispose() {
    _pincodeTimer?.cancel();
    _controllers['pincode']?.removeListener(_onPincodeChanged);
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _errorFor(String key) =>
      IndianValidators.validate(key, _controllers[key]!.text);

  bool get _hasErrors => editableKeys.any((key) => _errorFor(key) != null);

  /// Opt-in online enrichment. Fills geography fields but never saves them.
  Future<void> _lookupPincode() async {
    if (_lookingUp) return;
    final pincode = _controllers['pincode']!.text.trim();
    if (IndianValidators.validate('pincode', pincode) != null) {
      setState(() => _lookupStatus = 'Enter a valid 6-digit pincode first.');
      return;
    }
    setState(() {
      _lookingUp = true;
      _lookupStatus = null;
    });
    final result = await PincodeService.instance.lookup(pincode);
    if (!mounted) return;
    setState(() => _lookingUp = false);
    if (result is RepoSuccess<PincodeLookup>) {
      final office = result.value.primary;
      if (office == null) {
        setState(() => _lookupStatus = 'No post office found for $pincode.');
        return;
      }
      setState(() {
        _controllers['state']!.text = office.state;
        _controllers['village_city']!.text = office.district;
        _lookupStatus =
            'Geography filled from ${result.value.source} — review before saving.';
      });
    } else if (result is RepoFailure<PincodeLookup>) {
      setState(() => _lookupStatus = result.message);
    } else {
      setState(() => _lookupStatus = 'Lookup unavailable.');
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final payload = <String, dynamic>{'user_uid': widget.uid};
    for (final key in editableKeys) {
      payload[key] = IndianValidators.normalize(key, _controllers[key]!.text);
    }
    final result = await FbiRepository.save(payload);
    if (!mounted) return;
    setState(() => _saving = false);
    if (result is RepoSuccess<int>) {
      widget.onDone('Saved record ${result.value} to shard');
    } else if (result is RepoFailure<int>) {
      widget.onDone('Save failed: ${result.message}');
    } else {
      widget.onDone('Save failed: engine not initialised');
    }
  }

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final key in editableKeys) ...[
            if (key == 'pincode')
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controllers[key],
                      style: FbiText.bodyLarge,
                      decoration: InputDecoration(
                        labelText: key.replaceAll('_', ' '),
                        labelStyle: FbiText.bodyMedium,
                        border: const OutlineInputBorder(),
                        errorText: _errorFor(key),
                        errorStyle: FbiText.bodySmall.copyWith(
                          color: FbiColors.alertCrimson,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: TextButton(
                      onPressed: _lookingUp ? null : _lookupPincode,
                      child: Text(
                        _lookingUp ? '...' : 'Lookup',
                        style: const TextStyle(color: Color(0xFF80DEEA)),
                      ),
                    ),
                  ),
                ],
              )
            else
              TextField(
                controller: _controllers[key],
                style: FbiText.bodyLarge,
                decoration: InputDecoration(
                  labelText: key.replaceAll('_', ' '),
                  labelStyle: FbiText.bodyMedium,
                  border: const OutlineInputBorder(),
                  errorText: _errorFor(key),
                  errorStyle: FbiText.bodySmall.copyWith(
                    color: FbiColors.alertCrimson,
                  ),
                ),
              ),
            const SizedBox(height: 8),
          ],
          if (_lookupStatus != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _lookupStatus!,
                style: FbiText.bodySmall.copyWith(color: FbiColors.accentCyan),
              ),
            ),
          TacticalButton(
            text: 'Save to real shard',
            enabled: !_hasErrors && !_saving,
            onClick: _save,
            expand: true,
          ),
        ],
      ),
    );
  }
}
