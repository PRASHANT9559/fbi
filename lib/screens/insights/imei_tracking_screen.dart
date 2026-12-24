/// Demo IMEI hardware apparatus tracker screen ported from Kotlin/Compose.
/// All data shown here is illustrative demo data, not real intelligence.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class _ImeiUsageEntry {
  const _ImeiUsageEntry({
    required this.year,
    required this.msisdn,
    required this.subscriberName,
    required this.status,
    this.isAlert = false,
  });

  final String year;
  final String msisdn;
  final String subscriberName;
  final String status;
  final bool isAlert;
}

class ImeiTrackingScreen extends StatelessWidget {
  const ImeiTrackingScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  static const List<_ImeiUsageEntry> _history = <_ImeiUsageEntry>[
    _ImeiUsageEntry(
      year: '2022',
      msisdn: '9876543210',
      subscriberName: 'Rajesh Kumar',
      status: 'INITIAL REGISTERED USER',
    ),
    _ImeiUsageEntry(
      year: '2023',
      msisdn: '9123456789',
      subscriberName: 'Amit Singh',
      status: 'DIFFERENT SUBSCRIBER IDENTITY',
      isAlert: true,
    ),
    _ImeiUsageEntry(
      year: '2024',
      msisdn: '9555555555',
      subscriberName: 'Unregistered Burner SIM',
      status: 'SUSPECT BURNER SWAP',
      isAlert: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[
      const TacticalCollisionAlert(
        title: 'DEVICE ROTATION / BURNOUT IDENTIFIED',
        message:
            'Physical handset utilized sequentially by 3 distinct subscriber identities across Delhi and UP circles.',
        badgeText: 'SHARED HARDWARE',
        isCrimson: true,
      ),
      TacticalCard(
        borderColor: FbiColors.accentCyan,
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(
              Icons.phone_android,
              size: 32,
              color: FbiColors.accentCyan,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'IMEI: 352670801245892',
                    style: FbiText.titleMedium.copyWith(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                      color: FbiColors.accentCyan,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Model: Samsung Galaxy A14 5G · Dual SIM Capable',
                    style: FbiText.bodySmall.copyWith(
                      color: FbiColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      for (final entry in _history) ...[
        TacticalCard(
          borderColor: entry.isAlert
              ? FbiColors.alertCrimson.withValues(alpha: 0.5)
              : FbiColors.surfaceHighlight,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                          entry.year,
                          style: FbiText.labelSmall.copyWith(
                            color: FbiColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            entry.msisdn,
                            style: FbiText.titleMedium.copyWith(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.bold,
                              color: FbiColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Subscriber: ${entry.subscriberName}',
                      style: FbiText.bodySmall.copyWith(
                        color: FbiColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TacticalBadge(
                text: entry.status,
                color: entry.isAlert ? FbiColors.alertCrimson : FbiColors.successGreen,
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
              title: 'IMEI HARDWARE APPARATUS TRACKER',
              subtitle: 'Handset Hardware Multi-SIM Correlation',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: '3 SUBSCRIBERS LINKED',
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
