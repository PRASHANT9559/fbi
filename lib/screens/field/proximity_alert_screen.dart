import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

/// DEMO screen: target proximity collision radar.
/// All data below is sample data, not real intelligence.
class ProximityAlertScreen extends StatelessWidget {
  const ProximityAlertScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'TARGET PROXIMITY COLLISION RADAR',
              subtitle: 'Automated Co-Location & Rendezvous Sensing',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: 'COLLISION ALERT',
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
                    title: 'RENDEZVOUS IN PROGRESS (PINCODE 226001)',
                    message:
                        'Suspect Alpha (Delhi) and Suspect Bravo (Lucknow) active concurrently on Hazratganj macro-cell sector.',
                    badgeText: 'COLLISION CONFIRMED',
                    isCrimson: true,
                  ),
                  const SizedBox(height: 14),
                  const _VectorCard(),
                  const SizedBox(height: 14),
                  const _ConditionsCard(),
                  const SizedBox(height: 14),
                  TacticalButton(
                    text: 'Track Live Spatial Proximity on Map',
                    icon: Icons.gps_fixed,
                    onClick: onBack ?? () {},
                    isPrimary: true,
                    expand: true,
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

class _VectorCard extends StatelessWidget {
  const _VectorCard();

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      shape: FbiShapes.medium,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TARGET SPATIAL CONVERGENCE',
            style: FbiText.titleMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: FbiColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          const _VectorRow(
            name: 'Suspect Alpha (Rajesh Kumar)',
            detail: 'Origin: Delhi NCR · Current: Lucknow Tower A-4',
          ),
          const SizedBox(height: 10),
          const _VectorRow(
            name: 'Suspect Bravo (Suresh Sharma)',
            detail: 'Origin: Lucknow · Current: Lucknow Tower A-4',
          ),
        ],
      ),
    );
  }
}

class _VectorRow extends StatelessWidget {
  const _VectorRow({required this.name, required this.detail});

  final String name;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      backgroundColor: FbiColors.surfaceElevated,
      shape: FbiShapes.small,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: FbiText.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: FbiColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  detail,
                  style: FbiText.bodySmall.copyWith(
                    color: FbiColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const TacticalBadge(text: 'ACTIVE', color: FbiColors.accentCyan),
        ],
      ),
    );
  }
}

class _ConditionsCard extends StatelessWidget {
  const _ConditionsCard();

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      shape: FbiShapes.medium,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text('MONITORED PROXIMITY CONDITIONS', style: FbiText.labelSmall),
          SizedBox(height: 8),
          _ProximityConditionRow(
            title: 'Identical Postal Pincode (226001)',
            detail: 'Both devices reporting within 500m radius',
          ),
          SizedBox(height: 8),
          _ProximityConditionRow(
            title: 'Synchronous Cell Handover',
            detail: 'Co-located transition from Sector 1 to Sector 2',
          ),
          SizedBox(height: 8),
          _ProximityConditionRow(
            title: 'Common 3rd Party Drop Location',
            detail: 'Meeting at identified hawala courier premises',
          ),
        ],
      ),
    );
  }
}

class _ProximityConditionRow extends StatelessWidget {
  const _ProximityConditionRow({
    required this.title,
    required this.detail,
    this.isTriggered = true,
  });

  final String title;
  final String detail;
  final bool isTriggered;

  @override
  Widget build(BuildContext context) {
    final statusColor = isTriggered
        ? FbiColors.alertCrimson
        : FbiColors.successGreen;
    return TacticalCard(
      backgroundColor: FbiColors.surfaceElevated,
      borderColor: isTriggered
          ? FbiColors.alertCrimson.withValues(alpha: 0.5)
          : FbiColors.surfaceHighlight,
      shape: FbiShapes.small,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SvgIcon(
            name: 'navigation.svg',
            size: 16,
            color: isTriggered ? FbiColors.alertCrimson : FbiColors.accentCyan,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: FbiText.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: FbiColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  detail,
                  style: FbiText.bodySmall.copyWith(
                    color: FbiColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TacticalBadge(
            text: isTriggered ? 'TRIGGERED' : 'CLEAR',
            color: statusColor,
          ),
        ],
      ),
    );
  }
}
