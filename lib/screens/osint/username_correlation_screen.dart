/// Hybrid cross-platform username OSINT correlation screen:
/// - Runs real public API checks (GitHub, GitLab, Reddit, Keybase, Hacker News)
/// - Also runs X API v2 when `x_bearer_token` is stored in Manage API Keys
/// - Keeps illustrative sample rows clearly separated below when no live query has run.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/data/online/username_osint_service.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class _DemoPlatform {
  const _DemoPlatform({
    required this.name,
    required this.handle,
    required this.status,
    required this.isConfirmed,
  });

  final String name;
  final String handle;
  final String status;
  final bool isConfirmed;
}

const List<_DemoPlatform> _demoPlatforms = [
  _DemoPlatform(
    name: 'Instagram (Demo Sample)',
    handle: '@rajesh_k85',
    status: 'SAMPLE ONLY',
    isConfirmed: false,
  ),
  _DemoPlatform(
    name: 'GitHub (Demo Sample)',
    handle: 'rajesh_k85',
    status: 'SAMPLE ONLY',
    isConfirmed: false,
  ),
];

class UsernameCorrelationScreen extends StatefulWidget {
  const UsernameCorrelationScreen({super.key, this.onBack, this.initialHandle});

  final VoidCallback? onBack;
  final String? initialHandle;

  @override
  State<UsernameCorrelationScreen> createState() =>
      _UsernameCorrelationScreenState();
}

class _UsernameCorrelationScreenState extends State<UsernameCorrelationScreen> {
  final TextEditingController _handleController = TextEditingController();
  Timer? _autoTimer;
  String? _lastAutoHandle;
  bool _running = false;
  UsernameOsintReport? _report;
  String? _error;

  @override
  void initState() {
    super.initState();
    final seed = widget.initialHandle?.trim() ?? '';
    if (seed.isNotEmpty) {
      _handleController.text = seed;
    }
    _handleController.addListener(_onHandleChanged);
    if (seed.isNotEmpty) {
      _onHandleChanged();
    }
  }

  void _onHandleChanged() {
    final handle = UsernameOsintService.normalizeHandle(_handleController.text);
    if (handle == _lastAutoHandle ||
        !RegExp(r'^[A-Za-z0-9._-]{3,40}$').hasMatch(handle)) {
      return;
    }
    _autoTimer?.cancel();
    _autoTimer = Timer(const Duration(milliseconds: 650), () async {
      if (!mounted || _running) return;
      if (!await OnlineModeService.instance.isEnabled() || !mounted) return;
      _lastAutoHandle = handle;
      await _runOsint();
    });
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _handleController.removeListener(_onHandleChanged);
    _handleController.dispose();
    super.dispose();
  }

  Future<void> _runOsint() async {
    if (_running) return;
    setState(() {
      _running = true;
      _error = null;
    });
    final res = await UsernameOsintService.instance.correlate(
      _handleController.text,
    );
    if (!mounted) return;
    setState(() {
      _running = false;
      if (res is RepoSuccess<UsernameOsintReport>) {
        _report = res.value;
      } else if (res is RepoFailure<UsernameOsintReport>) {
        _error = res.message;
      }
    });
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'confirmed':
        return FbiColors.successGreen;
      case 'rate_limited':
      case 'skipped':
        return FbiColors.accentAmber;
      case 'error':
        return FbiColors.alertCrimson;
      default:
        return FbiColors.textMuted;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'confirmed':
        return 'CONFIRMED';
      case 'not_found':
        return 'NOT FOUND';
      case 'rate_limited':
        return 'RATE LIMITED';
      case 'skipped':
        return 'KEY NEEDED';
      default:
        return 'ERROR';
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final badgeText = report == null
        ? 'LIVE OSINT READY'
        : '${report.confirmedCount}/${report.results.length} CONFIRMED';

    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'DIGITAL FOOTPRINT CORRELATION',
              subtitle: 'Public Username OSINT + Optional X API v2',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: badgeText,
                  color: report != null && report.confirmedCount > 0
                      ? FbiColors.successGreen
                      : FbiColors.accentCyan,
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
                    borderColor: FbiColors.accentCyan,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'LIVE CROSS-PLATFORM OSINT CHECK',
                          style: FbiText.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Queries GitHub, GitLab, Reddit, Keybase and Hacker News '
                          '(zero key), plus X API v2 if x_bearer_token is stored.',
                          style: FbiText.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _handleController,
                          style: FbiText.bodyLarge,
                          decoration: const InputDecoration(
                            labelText: 'Username / handle (e.g. torvalds)',
                            border: OutlineInputBorder(),
                          ),
                          onSubmitted: (_) => _runOsint(),
                        ),
                        const SizedBox(height: 8),
                        TacticalButton(
                          text: _running ? 'CHECKING PLATFORMS...' : 'CHECK ONLINE PLATFORMS',
                          icon: Icons.public,
                          expand: true,
                          onClick: _runOsint,
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _error!,
                            style: FbiText.bodySmall.copyWith(color: FbiColors.accentAmber),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (report != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'RESULTS FOR @${report.handle}',
                            style: FbiText.labelSmall.copyWith(color: FbiColors.accentCyan),
                          ),
                        ),
                        TacticalBadge(text: report.source, color: FbiColors.accentCyan),
                      ],
                    ),
                    for (final item in report.results) ...[
                      const SizedBox(height: 10),
                      TacticalCard(
                        borderColor: item.isConfirmed
                            ? FbiColors.successGreen.withValues(alpha: 0.6)
                            : FbiColors.surfaceHighlight,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${item.platform} (${item.handle})',
                                    style: FbiText.titleMedium,
                                  ),
                                ),
                                TacticalBadge(
                                  text: _statusLabel(item.status),
                                  color: _statusColor(item.status),
                                ),
                              ],
                            ),
                            if (item.displayName.isNotEmpty)
                              Text(
                                'Name: ${item.displayName}',
                                style: FbiText.bodySmall.copyWith(color: FbiColors.textPrimary),
                              ),
                            if (item.detail.isNotEmpty)
                              Text(
                                item.detail,
                                style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
                              ),
                            if (item.profileUrl.isNotEmpty)
                              Text(
                                item.profileUrl,
                                style: FbiText.bodySmall.copyWith(
                                  fontFamily: 'monospace',
                                  color: FbiColors.accentCyan,
                                ),
                              ),
                            const SizedBox(height: 2),
                            Text(
                              'source: ${item.source}',
                              style: FbiText.labelSmall.copyWith(color: FbiColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ] else ...[
                    const SizedBox(height: 16),
                    Text(
                      'ILLUSTRATIVE DEMO SAMPLES (RUN LIVE CHECK ABOVE)',
                      style: FbiText.labelSmall.copyWith(color: FbiColors.textMuted),
                    ),
                    for (final platform in _demoPlatforms) ...[
                      const SizedBox(height: 10),
                      TacticalCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(platform.name, style: FbiText.titleMedium),
                                  Text(
                                    platform.handle,
                                    style: FbiText.bodySmall.copyWith(fontFamily: 'monospace'),
                                  ),
                                ],
                              ),
                            ),
                            TacticalBadge(
                              text: platform.status,
                              color: FbiColors.accentAmber,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
