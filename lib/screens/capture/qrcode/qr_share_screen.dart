/// QR exchange built from real record data.
///
/// A payload is generated only after the operator enters a uid that exists in
/// the offline shards. The envelope carries a SHA-256 checksum so the scanner
/// can detect corruption; it is deliberately not described as encryption.
library;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:fbi_intel/data/offline/fbi_repository.dart';
import 'package:fbi_intel/data/offline/qr_payload.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class QrShareScreen extends StatefulWidget {
  const QrShareScreen({super.key, this.onBack, this.onScanQr});

  final VoidCallback? onBack;
  final VoidCallback? onScanQr;

  @override
  State<QrShareScreen> createState() => _QrShareScreenState();
}

class _QrShareScreenState extends State<QrShareScreen> {
  final TextEditingController _uid = TextEditingController();

  String _payload = '';
  String? _status;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _uid.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    if (_busy) return;
    final uid = int.tryParse(_uid.text.trim());
    if (uid == null || uid <= 0) {
      setState(() => _error = 'Enter a positive record uid.');
      return;
    }
    if (!FbiRepository.ready()) {
      setState(() => _error = 'Connect the real shards first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _status = null;
      _payload = '';
    });
    final result = await FbiRepository.record(uid);
    if (!mounted) return;
    if (result is RepoSuccess<RecordDetail>) {
      final fields = <String, dynamic>{};
      result.value.fields.forEach((key, value) {
        if (key == 'zstd_payload') return;
        if (value.trim().isEmpty) return;
        fields[key] = value;
      });
      if (fields.isEmpty) {
        setState(() {
          _busy = false;
          _error = 'Record $uid has no non-empty fields to share.';
        });
        return;
      }
      setState(() {
        _busy = false;
        _payload = QrPayload.encodeRecord(fields);
        _status = 'QR GENERATED · uid $uid · ${fields.length} field(s)';
      });
    } else if (result is RepoFailure<RecordDetail>) {
      setState(() {
        _busy = false;
        _error = result.message;
      });
    } else {
      setState(() {
        _busy = false;
        _error = 'Engine not initialised.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'QR RECORD EXCHANGE',
              subtitle: 'Air-gapped optical dossier transfer',
              onBack: widget.onBack,
              actions: const [
                TacticalBadge(
                  text: 'SHA-256 VERIFIED',
                  color: FbiColors.accentCyan,
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: FbiSpacing.spaceMd,
                  vertical: 8,
                ),
                children: [
                  TacticalCard(
                    shape: FbiShapes.large,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: <Widget>[
                        Container(
                          width: 190,
                          height: 190,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: FbiShapes.medium,
                          ),
                          child: Center(
                            child: _payload.isEmpty
                                ? const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Icon(
                                          Icons.qr_code_2,
                                          size: 64,
                                          color: Colors.black38,
                                        ),
                                        SizedBox(height: 8),
                                        Text(
                                          'No payload generated',
                                          style: TextStyle(
                                            color: Colors.black54,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : QrImageView(
                                    data: _payload,
                                    size: 170,
                                    backgroundColor: Colors.white,
                                    foregroundColor: Colors.black,
                                    gapless: true,
                                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                                  ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _payload.isEmpty
                              ? 'ENTER A REAL UID'
                              : 'VERIFIED RECORD PAYLOAD',
                          textAlign: TextAlign.center,
                          style: FbiText.titleMedium.copyWith(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _uid,
                          keyboardType: TextInputType.number,
                          style: FbiText.bodyLarge,
                          decoration: const InputDecoration(
                            labelText: 'Record uid',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: TacticalButton(
                                text: 'SCAN QR',
                                icon: Icons.qr_code_scanner,
                                isPrimary: false,
                                onClick: widget.onScanQr ?? () {},
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TacticalButton(
                                text: _busy ? 'GENERATING…' : 'GENERATE',
                                icon: Icons.qr_code,
                                enabled: !_busy,
                                onClick: _generate,
                              ),
                            ),
                          ],
                        ),
                        if (_status != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _status!,
                            style: FbiText.bodySmall.copyWith(
                              color: FbiColors.accentCyan,
                            ),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _error!,
                            style: FbiText.bodySmall.copyWith(
                              color: FbiColors.alertCrimson,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _AssuranceCard(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Assurance {
  const _Assurance({required this.title, required this.detail});

  final String title;
  final String detail;
}

const List<_Assurance> _assurances = <_Assurance>[
  _Assurance(
    title: 'Integrity checked',
    detail: 'The scanner recomputes SHA-256 over the canonical record fields.',
  ),
  _Assurance(
    title: 'Generated on-device',
    detail:
        'The payload comes from the real shard response, never a demo value.',
  ),
  _Assurance(
    title: 'Explicit import',
    detail: 'A scanned record is written to a shard only after operator confirmation.',
  ),
];

class _AssuranceCard extends StatelessWidget {
  const _AssuranceCard();

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'TRANSFER ASSURANCES',
            style: FbiText.titleMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: FbiColors.textPrimary,
            ),
          ),
          for (final assurance in _assurances) ...[
            const SizedBox(height: 10),
            TacticalCard(
              backgroundColor: FbiColors.surfaceElevated,
              shape: FbiShapes.small,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  const Icon(
                    Icons.check_circle,
                    size: 16,
                    color: FbiColors.successGreen,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          assurance.title,
                          style: FbiText.bodyMedium.copyWith(
                            fontWeight: FontWeight.w600,
                            color: FbiColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          assurance.detail,
                          style: FbiText.bodySmall.copyWith(
                            color: FbiColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
