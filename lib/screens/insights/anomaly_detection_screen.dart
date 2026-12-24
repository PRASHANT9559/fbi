import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

/// Demo-only Anomaly Detection Engine screen, ported from the Kotlin/Compose client.
/// No live detection engine is connected in this build.
void _actOrNotify(BuildContext context, VoidCallback? callback) {
  if (callback != null) {
    callback();
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('This module is not connected in this build.')),
  );
}

class AnomalyDetectionScreen extends StatelessWidget {
  const AnomalyDetectionScreen({
    super.key,
    this.onBack,
    this.onReviewAll,
  });

  final VoidCallback? onBack;
  final VoidCallback? onReviewAll;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'ANOMALY DETECTION ENGINE',
              subtitle: 'Automated Statistical Outlier & Hoarding Detection',
              onBack: onBack,
              actions: [
                TacticalBadge(
                  text: '${_anomalies.length} THREATS',
                  color: FbiColors.alertCrimson,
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
                  const TacticalCollisionAlert(
                    title: 'AUTOMATED ANOMALY RADAR',
                    message:
                        'Rule-engine flagged 4 critical deviations exceeding 3-sigma statistical thresholds.',
                    badgeText: 'HIGH CONFIDENCE',
                    isCrimson: true,
                  ),
                  for (var i = 0; i < _anomalies.length; i++) ...[
                    const SizedBox(height: 12),
                    _AnomalyCard(anomaly: _anomalies[i]),
                  ],
                ],
              ),
            ),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: FbiColors.surfacePrimary,
                border: Border.all(color: FbiColors.surfaceHighlight),
              ),
              padding: const EdgeInsets.all(FbiSpacing.spaceMd),
              child: TacticalButton(
                text: 'Review & Acknowledge All Anomalies',
                icon: Icons.assignment_turned_in,
                expand: true,
                onClick: () => _actOrNotify(context, onReviewAll),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnomalyCard extends StatelessWidget {
  const _AnomalyCard({required this.anomaly});

  final _Anomaly anomaly;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      borderColor: anomaly.severityColor.withValues(alpha: 0.5),
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        anomaly.title,
                        style: FbiText.titleMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: FbiColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TacticalBadge(
                      text: anomaly.severity,
                      color: anomaly.severityColor,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Target: ${anomaly.person}',
                  style: FbiText.bodyMedium.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                    color: FbiColors.accentCyan,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  anomaly.issue,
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

class _Anomaly {
  const _Anomaly({
    required this.title,
    required this.person,
    required this.issue,
    required this.severity,
    required this.severityColor,
  });

  final String title;
  final String person;
  final String issue;
  final String severity;
  final Color severityColor;
}

const _anomalies = <_Anomaly>[
  _Anomaly(
    title: 'Number Hoarding',
    person: 'Ravi Gupta',
    issue: '23 different mobile numbers registered to single Aadhaar',
    severity: 'CRITICAL',
    severityColor: FbiColors.alertCrimson,
  ),
  _Anomaly(
    title: 'Address Impossible',
    person: 'Amit Shah',
    issue: '2 SIMs pinged towers 800km apart within 12 minutes',
    severity: 'HIGH RISK',
    severityColor: FbiColors.accentAmber,
  ),
  _Anomaly(
    title: 'Identity Rotation',
    person: '9876543210',
    issue: 'Subscriber name changed 4 times across circle ports',
    severity: 'CRITICAL',
    severityColor: FbiColors.alertCrimson,
  ),
  _Anomaly(
    title: 'Hub Address Node',
    person: 'B-52, Sector 18 Noida',
    issue: '47 different identity profiles registered at single flat',
    severity: 'WARNING',
    severityColor: FbiColors.accentAmber,
  ),
];
