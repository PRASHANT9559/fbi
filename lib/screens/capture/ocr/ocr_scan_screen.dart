/// Camera → on-device OCR → review → real shard.
///
/// Text comes from `flutter_ocr_native` (ML Kit on Android, Apple Vision on
/// iOS); nothing is invented. A record can only be saved when the Rust engine
/// is connected, because the data lives in the real SQLite shards. Pages of
/// a PDF and frames chosen from the live camera screen use the same pipeline.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_ocr_native/flutter_ocr_native.dart';
import 'package:image_picker/image_picker.dart';

import 'package:fbi_intel/data/offline/draft_store.dart';
import 'package:fbi_intel/data/offline/duplicate_guard.dart';
import 'package:fbi_intel/data/offline/fbi_repository.dart';
import 'package:fbi_intel/data/offline/indian_validators.dart';
import 'package:fbi_intel/data/offline/ocr_record_mapper.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/data/online/pincode_service.dart';
import 'package:fbi_intel/data/offline/scan_handoff.dart';
import 'package:fbi_intel/models/duplicate.dart';
import 'package:fbi_intel/models/pincode.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class OcrScanScreen extends StatefulWidget {
  const OcrScanScreen({
    super.key,
    this.onBack,
    this.onOpenDossier,
    this.onLiveScan,
    this.onOpenDrafts,
  });

  final VoidCallback? onBack;
  final ValueChanged<int>? onOpenDossier;
  final VoidCallback? onLiveScan;
  final VoidCallback? onOpenDrafts;

  @override
  State<OcrScanScreen> createState() => _OcrScanScreenState();
}

class _OcrScanScreenState extends State<OcrScanScreen> {
  static const Set<String> _numericFields = <String>{
    'primary_mobile',
    'alt_mobile',
    'pincode',
    'aadhaar_id',
  };

  static const List<String> _personalFields = <String>[
    'full_name',
    'father_name',
    'dob',
    'gender',
    'blood_group',
  ];

  static const List<String> _idFields = <String>[
    'aadhaar_id',
    'pan_number',
    'voter_epic_no',
    'driving_license_no',
    'passport_no',
  ];

  static const List<String> _contactFields = <String>[
    'primary_mobile',
    'alt_mobile',
    'primary_email',
  ];

  static const List<String> _addressFields = <String>[
    'house_building',
    'street_locality',
    'village_city',
    'district',
    'state',
    'pincode',
  ];

  final OcrReader _reader = OcrReader(validateDocument: false);
  final ImagePicker _picker = ImagePicker();
  late final Map<String, TextEditingController> _controllers = {
    for (final key in OcrRecordMapper.fields) key: TextEditingController(),
  };

  Uint8List? _imageBytes;
  DocumentDetails? _details;
  String? _rawText;
  double? _confidence;
  String? _error;
  String? _status;
  bool _busy = false;
  int? _savedUid;
  int _pdfPages = 0;
  int? _draftId;
  Timer? _pincodeTimer;
  String? _lastAutoPincode;

  @override
  void initState() {
    super.initState();
    _controllers['pincode']?.addListener(_onPincodeChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pending = ScanHandoff.take();
      if (pending != null && mounted) {
        _recogniseBytes(pending.bytes, note: pending.note);
      }
    });
  }

  void _onPincodeChanged() {
    if (_busy) return;
    final pin = _controllers['pincode']?.text.trim() ?? '';
    if (pin == _lastAutoPincode || !RegExp(r'^[1-9]\d{5}$').hasMatch(pin)) {
      return;
    }
    _pincodeTimer?.cancel();
    _pincodeTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _autoFillPincode(pin);
    });
  }

  Future<void> _autoFillPincode(String rawPin) async {
    final pin = rawPin.trim();
    if (!RegExp(r'^[1-9]\d{5}$').hasMatch(pin) || pin == _lastAutoPincode) {
      return;
    }
    if (!await OnlineModeService.instance.isEnabled() || !mounted) return;
    final stateCtrl = _controllers['state'];
    final districtCtrl = _controllers['district'];
    final cityCtrl = _controllers['village_city'];
    final hasGap = (stateCtrl?.text.trim().isEmpty ?? false) ||
        (districtCtrl?.text.trim().isEmpty ?? false) ||
        (cityCtrl?.text.trim().isEmpty ?? false);
    if (!hasGap) return;

    _lastAutoPincode = pin;
    final res = await PincodeService.instance.lookup(pin);
    if (!mounted || res is! RepoSuccess<PincodeLookup>) return;
    final office = res.value.primary;
    if (office == null) return;
    var filled = 0;
    setState(() {
      if (stateCtrl != null && stateCtrl.text.trim().isEmpty && office.state.isNotEmpty) {
        stateCtrl.text = office.state;
        filled++;
      }
      if (districtCtrl != null &&
          districtCtrl.text.trim().isEmpty &&
          office.district.isNotEmpty) {
        districtCtrl.text = office.district;
        filled++;
      }
      if (cityCtrl != null && cityCtrl.text.trim().isEmpty && office.name.isNotEmpty) {
        cityCtrl.text = office.name;
        filled++;
      }
      if (filled > 0) {
        _status =
            'Auto-filled $filled geography field(s) from ${res.value.source} — review before saving.';
      }
    });
  }

  @override
  void dispose() {
    _pincodeTimer?.cancel();
    _controllers['pincode']?.removeListener(_onPincodeChanged);
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _reader.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    if (source == ImageSource.camera) {
      final proceed = await OcrCaptureInstructions.showAsBottomSheet(
        context,
        title: 'Scan document',
      );
      if (proceed != true || !mounted) return;
    }

    XFile? picked;
    try {
      picked = await _picker.pickImage(source: source, imageQuality: 95);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error =
            'Could not open the '
            '${source == ImageSource.camera ? 'camera' : 'gallery'}: $error';
      });
      return;
    }
    if (picked == null) return;
    final bytes = await File(picked.path).readAsBytes();
    if (!mounted) return;
    await _recogniseBytes(bytes);
  }

  Future<void> _pickPdf() async {
    if (_busy) return;

    PlatformFile? file;
    try {
      file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const <String>['pdf'],
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not open the file picker: $error');
      return;
    }
    if (file == null) return;

    Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'The selected PDF could not be read: $error');
      return;
    }
    if (bytes.isEmpty) {
      if (!mounted) return;
      setState(() => _error = 'The selected PDF is empty.');
      return;
    }
    await _recognisePdf(bytes);
  }

  Future<void> _recognisePdf(Uint8List pdfBytes) async {
    setState(() {
      _busy = true;
      _error = null;
      _status = 'READING PDF PAGES...';
      _savedUid = null;
      _draftId = null;
      _details = null;
      _rawText = null;
      _confidence = null;
      _imageBytes = null;
      _pdfPages = 0;
    });

    try {
      final count = await OcrDocumentSaver.getPdfPageCount(pdfBytes);
      if (count <= 0) {
        throw Exception(
          'This platform could not render the PDF. Use a photo instead.',
        );
      }
      final pages = count > 20 ? 20 : count;
      final merged = <String, String>{};
      final rawParts = <String>[];
      DocumentDetails? firstDetails;
      var confidenceTotal = 0.0;
      var confidenceCount = 0;

      for (var page = 0; page < pages; page++) {
        if (!mounted) return;
        setState(() => _status = 'READING PDF PAGE ${page + 1} / $pages...');
        final result = await _reader.readFromPdf(pdfBytes, page: page);
        final details = DocumentDetails.fromResultSync(result);
        firstDetails ??= details;
        OcrRecordMapper.mergeInto(
          merged,
          OcrRecordMapper.fromDocument(details, result.rawText),
        );
        rawParts.add('--- PAGE ${page + 1} ---\n${result.text}');
        for (final line in result.blocks.expand((block) => block.lines)) {
          final value = line.confidence;
          if (value != null) {
            confidenceTotal += value;
            confidenceCount++;
          }
        }
      }

      if (merged.isEmpty && rawParts.every((part) => part.trim().isEmpty)) {
        throw const EmptyImageException();
      }

      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = null;
        _pdfPages = pages;
        _details = firstDetails;
        _rawText = rawParts.join('\n\n');
        _confidence = confidenceCount == 0
            ? null
            : confidenceTotal / confidenceCount;
        for (final key in OcrRecordMapper.fields) {
          _controllers[key]!.text = merged[key] ?? '';
        }
      });
      await _autoFillPincode(merged['pincode'] ?? '');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = null;
        _error = _cleanError(error);
      });
    }
  }

  Future<void> _recogniseBytes(Uint8List raw, {String? note}) async {
    setState(() {
      _busy = true;
      _error = null;
      _status = 'PREPARING IMAGE...';
      _savedUid = null;
      _draftId = null;
      _details = null;
      _rawText = null;
      _confidence = null;
      _pdfPages = 0;
    });

    try {
      var bytes = await OcrDocumentSaver.correctOrientation(raw);
      if (!mounted) return;

      final cropped = await OcrImageCropper.show(
        context,
        imageBytes: bytes,
        title: 'Crop document',
      );
      if (cropped == null) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _status = null;
        });
        return;
      }
      bytes = cropped;
      if (!mounted) return;

      final quality = OcrIntegrity.checkImageQuality(bytes);
      setState(() {
        _status = quality == null
            ? 'EXTRACTING TEXT...'
            : 'LOW QUALITY — STILL TRYING: $quality';
      });

      var ocrBytes = bytes;
      final blur = await OcrIntegrity.checkBlurriness(bytes);
      if (blur != null) {
        if (!mounted) return;
        setState(() => _status = 'ENHANCING BLURRY IMAGE...');
        ocrBytes = await OcrDocumentSaver.enhanceForOcr(bytes);
      }

      final result = await _reader.readFromBytes(ocrBytes);
      if (result.text.trim().isEmpty) {
        throw const EmptyImageException();
      }

      final details = DocumentDetails.fromResultSync(result);
      final values = OcrRecordMapper.fromDocument(details, result.rawText);
      final confidences = result.blocks
          .expand((block) => block.lines)
          .map((line) => line.confidence)
          .whereType<double>()
          .toList();
      final average = confidences.isEmpty
          ? null
          : confidences.reduce((a, b) => a + b) / confidences.length;

      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = note;
        _imageBytes = bytes;
        _details = details;
        _rawText = result.text;
        _confidence = average;
        for (final key in OcrRecordMapper.fields) {
          _controllers[key]!.text = values[key] ?? '';
        }
      });
      await _autoFillPincode(values['pincode'] ?? '');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = null;
        _error = _cleanError(error);
      });
    }
  }

  String _cleanError(Object error) {
    final text = error.toString();
    const prefix = 'OcrException: ';
    if (text.startsWith(prefix)) return text.substring(prefix.length);
    const exception = 'Exception: ';
    if (text.startsWith(exception)) return text.substring(exception.length);
    return text;
  }

  String? _errorFor(String key) {
    if (key == 'aadhaar_id' &&
        IndianValidators.aadhaarMasked.hasMatch(
          _controllers[key]!.text.trim(),
        )) {
      return null;
    }
    return IndianValidators.validate(key, _controllers[key]!.text);
  }

  bool get _hasErrors =>
      OcrRecordMapper.fields.any((key) => _errorFor(key) != null);

  Map<String, dynamic> _payload() {
    final payload = <String, dynamic>{};
    for (final key in OcrRecordMapper.fields) {
      payload[key] = IndianValidators.normalize(key, _controllers[key]!.text);
    }
    final existingUid = _savedUid;
    if (existingUid != null) payload['user_uid'] = existingUid;
    return payload;
  }

  int _filledCount(Map<String, dynamic> payload) {
    return payload.values
        .where((value) => value.toString().trim().isNotEmpty)
        .length;
  }

  Future<void> _saveDraft() async {
    if (_busy) return;
    final payload = _payload();
    if (_filledCount(payload) == 0) {
      setState(
        () => _error = 'Scan a document or type at least one field first.',
      );
      return;
    }
    final title = (payload['full_name'] ?? '').toString().trim().isNotEmpty
        ? payload['full_name'].toString()
        : (payload['primary_mobile'] ?? '').toString().trim().isNotEmpty
        ? payload['primary_mobile'].toString()
        : 'Scanned record';
    final result = await DraftStore.instance.save(
      kind: _pdfPages > 0 ? 'pdf_scan' : 'record_scan',
      title: title,
      data: payload,
    );
    if (!mounted) return;
    setState(() {
      if (result is RepoSuccess<int>) {
        _draftId = result.value;
        _status = 'DRAFT ENCRYPTED LOCALLY — id ${result.value}';
      } else if (result is RepoFailure<int>) {
        _error = 'Draft failed: ${result.message}';
      } else {
        _error = 'Draft failed: local database is not available.';
      }
    });
  }

  Future<void> _save() async {
    if (_busy) return;

    final payload = _payload();
    if (_filledCount(payload) == 0) {
      setState(
        () => _error = 'Scan a document or type at least one field first.',
      );
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _status = 'CHECKING FOR DUPLICATES...';
    });
    final duplicate = await DuplicateGuard.check(payload);
    if (!mounted) return;

    if (duplicate is RepoFailure<List<DuplicateMatch>>) {
      setState(() {
        _busy = false;
        _status = null;
        _error = 'Duplicate check failed: ${duplicate.message}';
      });
      return;
    }
    if (duplicate is RepoNotReady<List<DuplicateMatch>>) {
      setState(() {
        _busy = false;
        _status = null;
        _error = 'Duplicate check needs the real engine.';
      });
      return;
    }

    final matches = duplicate is RepoSuccess<List<DuplicateMatch>>
        ? duplicate.value
        : const <DuplicateMatch>[];
    if (matches.isNotEmpty) {
      setState(() {
        _busy = false;
        _status = null;
      });
      final decision = await _askAboutDuplicates(matches);
      if (!mounted) return;
      if (decision == 'open') {
        widget.onOpenDossier?.call(matches.first.record.uid);
        return;
      }
      if (decision != 'save') return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _status = 'SAVING TO REAL SHARD...';
    });
    final result = await FbiRepository.save(payload);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = null;
      if (result is RepoSuccess<int>) {
        _savedUid = result.value;
        _status = 'SAVED TO SHARD — uid ${result.value}';
      } else if (result is RepoFailure<int>) {
        _error = 'Save failed: ${result.message}';
      } else {
        _error = 'Save failed: engine not initialised — connect the shards first.';
      }
    });
  }

  Future<String?> _askAboutDuplicates(List<DuplicateMatch> matches) {
    return showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: FbiColors.surfacePrimary,
          title: Text(
            'Possible duplicate',
            style: FbiText.titleMedium.copyWith(color: FbiColors.accentAmber),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${matches.length} existing record(s) matched the identifiers '
                  'you scanned. Open one instead of creating a second entry?',
                  style: FbiText.bodyMedium,
                ),
                const SizedBox(height: 10),
                for (final match in matches.take(3)) ...<Widget>[
                  Text(
                    'uid ${match.record.uid} · '
                    '${match.record.name.isEmpty ? 'unnamed' : match.record.name}'
                    ' · ${match.record.mobile}',
                    style: FbiText.bodySmall.copyWith(
                      color: FbiColors.textPrimary,
                    ),
                  ),
                  Text(
                    'matched on: ${match.matchedOn.join(', ')}',
                    style: FbiText.labelSmall.copyWith(
                      color: FbiColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop('cancel'),
              child: const Text('CANCEL'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop('open'),
              child: const Text('OPEN EXISTING'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop('save'),
              child: const Text('SAVE ANYWAY'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = FbiRepository.ready();
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'SCAN & ADD RECORD',
              subtitle: 'Camera / PDF → on-device OCR → real shard',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: ready ? 'ENGINE READY' : 'ENGINE OFFLINE',
                  color: ready ? FbiColors.successGreen : FbiColors.accentAmber,
                  icon: Icons.document_scanner,
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(FbiSpacing.spaceMd),
                children: [
                  if (!ready) ...[
                    const TacticalCollisionAlert(
                      title: 'Save needs the real engine',
                      message:
                          'Scanning, PDF OCR, editing and encrypted drafts work '
                          'offline. Saving to the shards stays disabled; this '
                          'screen never writes an invented record.',
                      badgeText: 'SCAN / DRAFT ONLY',
                      isCrimson: false,
                    ),
                    const SizedBox(height: 12),
                  ],
                  _captureCard(),
                  const SizedBox(height: 12),
                  if (_busy) ...[
                    TacticalCard(
                      padding: const EdgeInsets.all(FbiSpacing.spaceMd),
                      child: TacticalLoadingIndicator(
                        label: _status ?? 'WORKING...',
                      ),
                    ),
                    const SizedBox(height: 12),
                  ] else if (_status != null) ...[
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
                      style: FbiText.bodyLarge.copyWith(
                        color: FbiColors.alertCrimson,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (_savedUid != null) ...[
                    TacticalCard(
                      borderColor: FbiColors.successGreen,
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Record saved to the real shard.',
                              style: FbiText.bodyMedium,
                            ),
                          ),
                          const SizedBox(width: 8),
                          TacticalButton(
                            text: 'OPEN',
                            isPrimary: false,
                            onClick: () =>
                                widget.onOpenDossier?.call(_savedUid!),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_draftId != null && widget.onOpenDrafts != null) ...[
                    TextButton(
                      onPressed: widget.onOpenDrafts,
                      child: const Text('VIEW ENCRYPTED DRAFTS'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  _formCard(ready: ready),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _captureCard() {
    final details = _details;
    return TacticalCard(
      padding: const EdgeInsets.all(FbiSpacing.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.document_scanner,
                color: FbiColors.accentCyan,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'CAPTURE DOCUMENT',
                  style: FbiText.labelLarge.copyWith(
                    color: FbiColors.accentCyan,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Aadhaar, PAN, voter ID, driving licence, passport, a multi-page PDF '
            'or any printed page. Text is recognised on this device; the photo '
            'never leaves it.',
            style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TacticalButton(
                  text: 'Camera',
                  icon: Icons.camera_alt,
                  enabled: !_busy,
                  onClick: () => _pick(ImageSource.camera),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TacticalButton(
                  text: 'Gallery',
                  icon: Icons.photo_library,
                  isPrimary: false,
                  enabled: !_busy,
                  onClick: () => _pick(ImageSource.gallery),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TacticalButton(
                  text: 'PDF',
                  icon: Icons.picture_as_pdf,
                  isPrimary: false,
                  enabled: !_busy,
                  onClick: _pickPdf,
                ),
              ),
              if (widget.onLiveScan != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: TacticalButton(
                    text: 'Live scan',
                    icon: Icons.videocam,
                    isPrimary: false,
                    enabled: !_busy,
                    onClick: widget.onLiveScan,
                  ),
                ),
              ],
            ],
          ),
          if (_imageBytes != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: FbiShapes.small,
              child: Image.memory(
                _imageBytes!,
                height: 170,
                width: double.infinity,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                TacticalBadge(
                  text: details == null
                      ? 'NO TEXT'
                      : DocumentTypeDetector.label(details.docType),
                  color: FbiColors.accentCyan,
                ),
                if (_confidence != null)
                  TacticalBadge(
                    text: '${(_confidence! * 100).round()}% CONFIDENCE',
                    color: _confidence! >= OcrIntegrity.minConfidence
                        ? FbiColors.successGreen
                        : FbiColors.accentAmber,
                  ),
              ],
            ),
          ],
          if (_pdfPages > 0) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                TacticalBadge(
                  text: '$_pdfPages PDF PAGE(S)',
                  color: FbiColors.accentCyan,
                ),
                if (_confidence != null)
                  TacticalBadge(
                    text: '${(_confidence! * 100).round()}% CONFIDENCE',
                    color: _confidence! >= OcrIntegrity.minConfidence
                        ? FbiColors.successGreen
                        : FbiColors.accentAmber,
                  ),
              ],
            ),
          ],
          if (_rawText != null) ...[
            const SizedBox(height: 4),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              title: Text(
                'RAW OCR TEXT',
                style: FbiText.labelSmall.copyWith(
                  color: FbiColors.textSecondary,
                ),
              ),
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      _rawText!,
                      style: FbiText.bodySmall.copyWith(
                        color: FbiColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _formCard({required bool ready}) {
    return TacticalCard(
      padding: const EdgeInsets.all(FbiSpacing.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'RECORD FIELDS',
            style: FbiText.labelLarge.copyWith(
              color: FbiColors.accentCyan,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Review the OCR output before writing. Fields map 1:1 to '
            'indian_user_master.',
            style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
          ),
          const SizedBox(height: 12),
          ..._section('PERSONAL', _personalFields),
          ..._section('GOVERNMENT IDs', _idFields),
          ..._section('CONTACT', _contactFields),
          ..._section('ADDRESS', _addressFields),
          if (!ready)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Save to shard is disabled until the Rust engine is ready. '
                'Use the encrypted draft button to keep this scan locally.',
                style: FbiText.bodySmall.copyWith(color: FbiColors.accentAmber),
              ),
            ),
          const SizedBox(height: 4),
          TacticalButton(
            text: 'SAVE ENCRYPTED DRAFT',
            icon: Icons.lock_outline,
            isPrimary: false,
            expand: true,
            enabled: !_busy,
            onClick: _saveDraft,
          ),
          const SizedBox(height: 8),
          TacticalButton(
            text: 'SAVE TO REAL SHARD',
            icon: Icons.save_alt,
            expand: true,
            enabled: ready && !_busy && !_hasErrors,
            onClick: _save,
          ),
        ],
      ),
    );
  }

  List<Widget> _section(String title, List<String> keys) {
    return <Widget>[
      Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 6),
        child: Text(
          title,
          style: FbiText.labelSmall.copyWith(color: FbiColors.textMuted),
        ),
      ),
      for (final key in keys) ...[
        TextField(
          controller: _controllers[key],
          style: FbiText.bodyLarge,
          keyboardType: _numericFields.contains(key)
              ? TextInputType.number
              : TextInputType.text,
          textCapitalization: _numericFields.contains(key)
              ? TextCapitalization.none
              : TextCapitalization.words,
          onChanged: (_) => setState(() {}),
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
    ];
  }
}
