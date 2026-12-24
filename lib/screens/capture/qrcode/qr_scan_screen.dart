/// QR import for air-gapped record exchange.
///
/// The camera only reads a QR code. The envelope is verified with its SHA-256
/// checksum before any field is shown. A verified record is written to the real
/// shards only when the operator confirms and the Rust engine is connected.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:fbi_intel/data/offline/fbi_repository.dart';
import 'package:fbi_intel/data/offline/qr_payload.dart';
import 'package:fbi_intel/models/qr.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key, this.onBack, this.onOpenRecord});

  final VoidCallback? onBack;
  final ValueChanged<int>? onOpenRecord;

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  late final MobileScannerController _controller = MobileScannerController(
    formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
  );

  QrImport? _result;
  String? _raw;
  String? _error;
  String? _status;
  bool _busy = false;
  bool _handled = false;
  int? _savedUid;

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled) return;
    if (capture.barcodes.isEmpty) return;
    final raw = capture.barcodes.first.rawValue;
    if (raw == null || raw.trim().isEmpty) return;

    _handled = true;
    final parsed = QrPayload.decode(raw);
    setState(() {
      _raw = raw;
      _result = parsed;
      _error = parsed.error;
      _savedUid = null;
      _status = null;
    });
    await _controller.stop();
  }

  Future<void> _scanAgain() async {
    setState(() {
      _handled = false;
      _result = null;
      _raw = null;
      _error = null;
      _status = null;
      _savedUid = null;
    });
    await _controller.start();
  }

  Future<void> _save() async {
    final result = _result;
    if (result == null || !result.isRecord || _busy) return;
    if (!FbiRepository.ready()) {
      setState(() {
        _error = 'Connect the real shards before importing this QR record.';
      });
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: FbiColors.surfacePrimary,
        title: Text(
          'Import QR record?',
          style: FbiText.titleMedium.copyWith(color: FbiColors.accentCyan),
        ),
        content: Text(
          'This will write ${result.fields.length} verified field(s) to the real '
          'shards. Blank fields are not invented.',
          style: FbiText.bodyMedium,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('IMPORT'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busy = true;
      _status = 'IMPORTING QR RECORD...';
      _error = null;
    });
    final saved = await FbiRepository.save(
      Map<String, dynamic>.from(result.fields),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (saved is RepoSuccess<int>) {
        _savedUid = saved.value;
        _status = 'IMPORTED — uid ${saved.value}';
      } else if (saved is RepoFailure<int>) {
        _status = null;
        _error = 'Import failed: ${saved.message}';
      } else {
        _status = null;
        _error = 'Import failed: engine not initialised.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ready = FbiRepository.ready();
    final result = _result;
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'QR RECORD IMPORT',
              subtitle: 'Camera → checksum verify → real shard',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: ready ? 'ENGINE READY' : 'ENGINE OFFLINE',
                  color: ready ? FbiColors.successGreen : FbiColors.accentAmber,
                  icon: Icons.qr_code_scanner,
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(FbiSpacing.spaceMd),
                children: [
                  ClipRRect(
                    borderRadius: FbiShapes.large,
                    child: SizedBox(
                      height: 260,
                      child: MobileScanner(
                        controller: _controller,
                        onDetect: _onDetect,
                        errorBuilder: (context, error) => Container(
                          color: FbiColors.surfacePrimary,
                          padding: const EdgeInsets.all(20),
                          child: Center(
                            child: Text(
                              'Camera unavailable: ${error.errorCode}',
                              textAlign: TextAlign.center,
                              style: FbiText.bodySmall.copyWith(
                                color: FbiColors.accentAmber,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TacticalButton(
                          text: 'SCAN AGAIN',
                          icon: Icons.refresh,
                          isPrimary: false,
                          onClick: _scanAgain,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TacticalButton(
                          text: 'IMPORT RECORD',
                          icon: Icons.save_alt,
                          enabled:
                              ready && !_busy && (result?.isRecord ?? false),
                          onClick: _save,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: FbiText.bodyMedium.copyWith(
                        color: FbiColors.alertCrimson,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (_status != null) ...[
                    Text(
                      _status!,
                      style: FbiText.bodyMedium.copyWith(
                        color: FbiColors.accentCyan,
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
                              'QR record imported into the real shard.',
                              style: FbiText.bodyMedium,
                            ),
                          ),
                          const SizedBox(width: 8),
                          TacticalButton(
                            text: 'OPEN',
                            isPrimary: false,
                            onClick: () =>
                                widget.onOpenRecord?.call(_savedUid!),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (result != null) ...[
                    TacticalCard(
                      padding: const EdgeInsets.all(FbiSpacing.spaceMd),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            result.isRecord
                                ? 'VERIFIED RECORD PAYLOAD'
                                : 'QR PAYLOAD',
                            style: FbiText.labelLarge.copyWith(
                              color: result.isRecord
                                  ? FbiColors.successGreen
                                  : FbiColors.accentAmber,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (result.isRecord)
                            for (final entry in result.fields.entries) ...[
                              Text(
                                entry.key.replaceAll('_', ' '),
                                style: FbiText.labelSmall.copyWith(
                                  color: FbiColors.textSecondary,
                                ),
                              ),
                              Text(entry.value, style: FbiText.bodyMedium),
                              const SizedBox(height: 6),
                            ]
                          else
                            SelectableText(
                              result.text.isEmpty ? (_raw ?? '') : result.text,
                              style: FbiText.bodySmall.copyWith(
                                color: FbiColors.textPrimary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const TacticalCollisionAlert(
                    title: 'Integrity, not secrecy',
                    message:
                        'The QR checksum proves the payload was not corrupted. '
                        'Anyone holding the printed code can read it; use the '
                        'encrypted draft store for confidential data.',
                    badgeText: 'POLICY',
                    isCrimson: false,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
