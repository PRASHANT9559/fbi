/// Demo SIM-swap / carrier-porting radar screen ported from Kotlin/Compose.
/// All data shown here is illustrative demo data, not real intelligence.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class _SimTimelineEvent {
  const _SimTimelineEvent({
    required this.date,
    required this.subscriber,
    required this.details,
    required this.isAlert,
    required this.badge,
  });

  final String date;
  final String subscriber;
  final String details;
  final bool isAlert;
  final String badge;
}

class SimSwapScreen extends StatelessWidget {
  const SimSwapScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  static const List<_SimTimelineEvent> _history = <_SimTimelineEvent>[
    _SimTimelineEvent(
      date: 'Jan 2022',
      subscriber: 'Rajesh Kumar',
      details: 'Initial CAF activation · Jio Delhi Circle',
      isAlert: false,
      badge: 'ACTIVATION',
    ),
    _SimTimelineEvent(
      date: 'Mar 2022',
      subscriber: 'Raju K.',
      details: 'IMSI Swap · Subscriber name spelling modified in billing record',
      isAlert: true,
      badge: 'NAME ROTATION',
    ),
    _SimTimelineEvent(
      date: 'Jun 2022',
      subscriber: 'Raju K.',
      details: 'MNP Port-out to Airtel · UP East Circle transfer',
      isAlert: true,
      badge: 'CARRIER PORT',
    ),
    _SimTimelineEvent(
      date: 'Sep 2022',
      subscriber: 'Rajesh Sharma',
      details: 'Aadhaar KYC Re-verification · Billing address moved to Mumbai',
      isAlert: true,
      badge: 'KYC SWAP',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[
      const TacticalCollisionAlert(
        title: 'SIM HIJACKING / FRAUDULENT ROTATION DETECTED',
        message:
            '3 identity changes and 2 circle porting events detected within 8 months on MSISDN 9876543210.',
        badgeText: 'HIGH CONFIDENCE SWAP',
        isCrimson: true,
      ),
      TacticalCard(
        borderColor: FbiColors.accentCyan,
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.sim_card, size: 28, color: FbiColors.accentCyan),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MSISDN: +91 9876543210',
                    style: FbiText.titleMedium.copyWith(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                      color: FbiColors.accentCyan,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Current Active IMSI: 404-45-XXXXXXXXX · Current Network: Airtel',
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
      for (final event in _history) ...[
        TacticalCard(
          borderColor: event.isAlert
              ? FbiColors.alertCrimson.withValues(alpha: 0.5)
              : FbiColors.surfaceHighlight,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          event.date,
                          style: FbiText.labelSmall.copyWith(
                            color: FbiColors.accentCyan,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            event.subscriber,
                            style: FbiText.titleMedium.copyWith(
                              fontWeight: FontWeight.bold,
                              color: FbiColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      event.details,
                      style: FbiText.bodySmall.copyWith(
                        color: FbiColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TacticalBadge(
                text: event.badge,
                color: event.isAlert ? FbiColors.alertCrimson : FbiColors.successGreen,
              ),
            ],
          ),
        ),
      ],
    ];

    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'SIM SWAP & CARRIER PORTING RADAR',
              subtitle: 'IMSI Rotation, MNP Transfer & Identity Mutation Sensor',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: 'SWAP CONFIRMED',
                  color: FbiColors.alertCrimson,
                ),
              ],
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: FbiSpacing.spaceMd,
                  vertical: 8,
                ),
                itemCount: sections.length,
                separatorBuilder: (context, index) => const SizedBox(height: 14),
                itemBuilder: (context, index) => sections[index],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
