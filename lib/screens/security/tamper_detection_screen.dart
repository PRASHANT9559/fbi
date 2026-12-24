/// Port of the Kotlin/Compose `TamperDetectionScreen`.
///
/// DEMO / STAGING SCREEN: no Play Integrity, root, Frida or debugger detector is
/// connected in this build. The screen asks the native engine for its real
/// tamper-check answer and shows "UNAVAILABLE" with the engine's reason instead
/// of fabricated PASSED/ACTIVE/CLEAN verdicts.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/rust_bridge.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

class _TamperItem {
  const _TamperItem({
    required this.title,
    required this.detail,
    required this.icon,
    required this.color,
    required this.statusBadge,
  });

  final String title;
  final String detail;
  final IconData icon;
  final Color color;
  final String statusBadge;
}

const List<_TamperItem> _protections = <_TamperItem>[
  _TamperItem(
    title: 'Screen Capture Protection',
    detail:
        'Android: FLAG_SECURE is set in MainActivity. iOS/web capture blocking is not implemented.',
    icon: Icons.block,
    color: FbiColors.accentAmber,
    statusBadge: 'PARTIAL',
  ),
  _TamperItem(
    title: 'OS Sandboxing Shield',
    detail:
        'Provided by the mobile OS sandbox only; no additional sandbox verifier is connected.',
    icon: Icons.block,
    color: FbiColors.textSecondary,
    statusBadge: 'UNAVAILABLE',
  ),
  _TamperItem(
    title: 'Debug Wire Disablement',
    detail: 'USB/ADB debugging is not disabled by this app.',
    icon: Icons.block,
    color: FbiColors.textSecondary,
    statusBadge: 'NOT IMPLEMENTED',
  ),
];

const List<_TamperItem> _detections = <_TamperItem>[
  _TamperItem(
    title: 'Kernel / Magisk Root Integrity',
    detail: 'No Play Integrity or root detector is connected in this build.',
    icon: Icons.report_problem_outlined,
    color: FbiColors.textSecondary,
    statusBadge: 'UNAVAILABLE',
  ),
  _TamperItem(
    title: 'Dynamic Instrumentation Probe',
    detail: 'No Frida/Xposed hook scanner is connected in this build.',
    icon: Icons.report_problem_outlined,
    color: FbiColors.textSecondary,
    statusBadge: 'UNAVAILABLE',
  ),
  _TamperItem(
    title: 'Debugger Attachment Tripwire',
    detail: 'No debugger tripwire or auto-lock trigger is implemented in this build.',
    icon: Icons.report_problem_outlined,
    color: FbiColors.textSecondary,
    statusBadge: 'NOT IMPLEMENTED',
  ),
];

class TamperDetectionScreen extends StatefulWidget {
  const TamperDetectionScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  State<TamperDetectionScreen> createState() => _TamperDetectionScreenState();
}

class _TamperDetectionScreenState extends State<TamperDetectionScreen> {
  bool _loading = true;
  String _status = 'UNAVAILABLE';
  String _reason = 'No integrity provider is connected in this build.';

  @override
  void initState() {
    super.initState();
    unawaited(_loadEngineAnswer());
  }

  Future<void> _loadEngineAnswer() async {
    String raw;
    try {
      raw = await RustBridge.instance.tamperCheck();
    } catch (_) {
      raw = '';
    }
    var status = 'UNAVAILABLE';
    var reason = 'No integrity provider is connected in this build.';
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final available = decoded['available'] == true;
        final serverStatus = decoded['status']?.toString().trim() ?? '';
        final serverReason = decoded['reason']?.toString().trim() ?? '';
        final serverError = decoded['error']?.toString().trim() ?? '';
        if (available) {
          status = serverStatus.isEmpty
              ? 'AVAILABLE'
              : serverStatus.toUpperCase();
          reason = serverReason.isNotEmpty
              ? serverReason
              : 'Engine returned an integrity status.';
        } else {
          status = serverStatus.isEmpty
              ? 'UNAVAILABLE'
              : serverStatus.toUpperCase();
          if (serverReason.isNotEmpty) {
            reason = serverReason;
          } else if (serverError.isNotEmpty) {
            reason = serverError;
          }
        }
      }
    } catch (_) {
      // Keep the honest unavailable fallback text.
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _status = status;
      _reason = reason;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'APPLICATION INTEGRITY & ANTI-TAMPER',
              subtitle: 'Staging Screen — No Live Integrity Provider Connected',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: _loading ? 'CHECKING' : _status,
                  color: FbiColors.accentAmber,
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
                  _IntegrityStatusCard(
                    loading: _loading,
                    status: _status,
                    reason: _reason,
                  ),
                  const SizedBox(height: 14),
                  const _TamperSection(
                    title: 'PASSIVE DEFENSE MEASURES (STATUS)',
                    items: _protections,
                  ),
                  const SizedBox(height: 14),
                  const _TamperSection(
                    title: 'ATTACK VECTOR SENSORS — UNAVAILABLE',
                    items: _detections,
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

class _IntegrityStatusCard extends StatelessWidget {
  const _IntegrityStatusCard({
    required this.loading,
    required this.status,
    required this.reason,
  });

  final bool loading;
  final String status;
  final String reason;

  @override
  Widget build(BuildContext context) {
    final accent = FbiColors.accentAmber;
    return TacticalCard(
      borderColor: accent,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            loading ? Icons.hourglass_top : Icons.report_problem_outlined,
            size: 28,
            color: accent,
            semanticLabel: 'Integrity status',
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loading
                      ? 'CHECKING ENGINE INTEGRITY STATUS'
                      : 'INTEGRITY STATUS: $status',
                  style: FbiText.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: FbiColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  loading
                      ? 'Waiting for the native engine answer.'
                      : reason,
                  style: FbiText.bodySmall.copyWith(
                    color: FbiColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TamperSection extends StatelessWidget {
  const _TamperSection({required this.title, required this.items});

  final String title;
  final List<_TamperItem> items;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: FbiText.labelSmall.copyWith(color: FbiColors.textSecondary),
          ),
          for (final item in items) ...[
            const SizedBox(height: 10),
            _TamperRow(item: item),
          ],
        ],
      ),
    );
  }
}

class _TamperRow extends StatelessWidget {
  const _TamperRow({required this.item});

  final _TamperItem item;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      backgroundColor: FbiColors.surfaceElevated,
      shape: FbiShapes.small,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(item.icon, size: 18, color: item.color),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: FbiText.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: FbiColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.detail,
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
          const SizedBox(width: 8),
          TacticalBadge(text: item.statusBadge, color: item.color),
        ],
      ),
    );
  }
}
