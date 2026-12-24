import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/app_icons.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

/// DEMO screen: perimeter geofence sensors and tripwire conditions.
/// All data below is sample data, not real intelligence.
class GeofenceAlertScreen extends StatelessWidget {
  const GeofenceAlertScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'PERIMETER GEOFENCE SENSORS',
              subtitle: 'Proximity Radar & Geographic Exclusion Tripwires',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: 'RADAR ACTIVE',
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
                    title: 'GEOFENCE BREACH: AMIT KUMAR',
                    message:
                        'Target device located within 1.2 km of Noida Sector 18 Designated Perimeter #3.',
                    badgeText: 'PERIMETER BREACH',
                    isCrimson: true,
                  ),
                  const SizedBox(height: 14),
                  const _ActiveGeofenceCard(),
                  const SizedBox(height: 14),
                  const _RuleTriggersCard(),
                  const SizedBox(height: 14),
                  TacticalButton(
                    text: 'Add Operational Geofence Perimeter',
                    icon: Icons.add_location,
                    onClick: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Geofence perimeter module is not connected in this build.',
                          ),
                        ),
                      );
                    },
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

class _ActiveGeofenceCard extends StatelessWidget {
  const _ActiveGeofenceCard();

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      shape: FbiShapes.medium,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const SvgIcon(
                      name: 'map-pin.svg',
                      size: 20,
                      color: FbiColors.accentCyan,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Noida Sector 18 Commercial Zone',
                        style: FbiText.titleMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: FbiColors.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: TacticalBadge(
                  text: '2 KM RADIUS',
                  color: FbiColors.accentCyan,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '2 Suspect targets concurrently localized within monitoring sector.',
            style: FbiText.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _RuleTriggersCard extends StatelessWidget {
  const _RuleTriggersCard();

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      shape: FbiShapes.medium,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text('AUTOMATED TRIPWIRE CONDITIONS', style: FbiText.labelSmall),
          SizedBox(height: 10),
          _GeofenceConditionRow(
            title: 'Watchlist Target Entry',
            detail: 'Immediate alert on telecom cell ping',
          ),
          SizedBox(height: 10),
          _GeofenceConditionRow(
            title: 'Co-Presence Collision',
            detail:
                'Alert when 2 or more known syndicate nodes enter same sector',
          ),
          SizedBox(height: 10),
          _GeofenceConditionRow(
            title: 'Dwell Time Anomaly',
            detail: 'Flag targets lingering >4 hours in critical transit hubs',
          ),
        ],
      ),
    );
  }
}

class _GeofenceConditionRow extends StatelessWidget {
  const _GeofenceConditionRow({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      backgroundColor: FbiColors.surfaceElevated,
      shape: FbiShapes.small,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SvgIcon(
            name: AppIcons.shield,
            size: 16,
            color: FbiColors.accentCyan,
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
        ],
      ),
    );
  }
}
